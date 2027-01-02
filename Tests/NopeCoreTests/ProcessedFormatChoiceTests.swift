import Foundation
import Testing

@_spi(NopeInternals) @testable import NopeCore

/// The file of a lens without Bayer RAW follows the person's formats (the maintainer's decision of
/// 2026-12-31): JPEG chosen without HEIF saves a JPEG. The camera is prepared for one file format, so
/// it restarts where the choice changes it, and waits while a photo or a series is taken.
@MainActor
struct ProcessedFormatChoiceTests {
    /// A lens without Bayer RAW, with a value in every field a copy must keep.
    nonisolated static let processed = Lens(
        id: "wide", kind: .wide, bayerRAWFormat: nil, magnification: 1, isoRange: 50...6400, exposureDurationRange: 0.0001...1,
        aperture: .fixed(1.8), maxBracketedPhotoCount: 5,
        photoDimensions: [PhotoDimensions(width: 4032, height: 3024)], manualControls: ManualFixtures.full,
        equivalentFocalLength: 24, flashModes: [.off, .on], hasTorch: true, distortionCorrection: .turnedOff,
        minimumFocusDistance: 150, reportsStabilization: true, reportsFlicker: true, display: .outer,
        addedFormats: [AddedPhotoFormat(id: "added", container: .raw, mayMergeFrames: false)!])
    /// A lens with Bayer RAW.
    nonisolated static let raw = Lens(id: "ultra", kind: .ultraWide, bayerRAWFormat: "bgg4")

    /// Selects exactly these formats.
    static func choose(_ formats: Set<PhotoFormat>, in settings: inout SaveSettings) {
        for format in formats { settings.setFormat(format, isSelected: true) }
        for format in PhotoFormat.allCases where !formats.contains(format) { settings.setFormat(format, isSelected: false) }
    }

    /// A started camera on the lens without RAW.
    func makeCamera() async -> LensWhileBusyTests.Camera {
        await LensWhileBusyTests().makeCamera(GatedLensBackend(lenses: [Self.processed, Self.raw]))
    }

    // MARK: - The rule

    /// Every choice of formats with the file it gives.
    nonisolated static let choices: [(formats: Set<PhotoFormat>, file: ProcessedFallback)] = [
        ([.raw], .heif), ([.heif], .heif), ([.jpeg], .jpeg), ([.raw, .jpeg], .jpeg), ([.raw, .heif], .heif),
        ([.heif, .jpeg], .heif), ([.raw, .heif, .jpeg], .heif),
    ]

    @Test(arguments: choices)
    func theFileIsTheOneChosen(formats: Set<PhotoFormat>, expected: ProcessedFallback) {
        #expect(Self.processed.processedFormat(choosing: formats) == expected)
        #expect(Self.processed.choosing(formats).processedFallback == expected)
        // A lens that offers no HEIF saves its JPEG whatever is chosen.
        let jpegOnly = Lens(id: "front", kind: .front, bayerRAWFormat: nil, processedFallback: .jpeg)
        #expect(jpegOnly.choosing(formats) == jpegOnly)
    }

    @Test func theCopyDiffersOnlyInTheFormat() {
        let chosen = Self.processed.choosing([.jpeg])
        #expect(chosen != Self.processed)
        var described = "", expected = ""
        dump(chosen, to: &described)
        dump(Self.processed, to: &expected)
        #expect(described == expected.replacingOccurrences(of: "NopeCore.ProcessedFallback.heif", with: "NopeCore.ProcessedFallback.jpeg"))
        #expect(Self.processed.choosing([.raw]) == Self.processed)
    }

    /// The lens above has a value of its own in every field, so a field added to ``Lens`` later fails here
    /// until it is given one, and then in the test before until the copy keeps it.
    @Test func theLensUsedHasAValueInEveryField() {
        let plain = Lens(id: "plain", kind: .ultraWide, bayerRAWFormat: nil)
        for (field, unset) in zip(Mirror(reflecting: Self.processed).children, Mirror(reflecting: plain).children) {
            // No Bayer RAW, and the format the choice changes.
            guard let name = field.label, !["bayerRAWFormat", "processedFallback"].contains(name) else { continue }
            #expect(String(describing: field.value) != String(describing: unset.value), "\(name) has its default")
        }
    }

    @Test func theStorageEstimateFollowsTheChoice() {
        var settings = SaveSettings()
        Self.choose([.heif], in: &settings)
        let heif = PhotoSizeEstimate.bytes(for: Self.processed, settings: settings)
        Self.choose([.jpeg], in: &settings)
        let jpeg = PhotoSizeEstimate.bytes(for: Self.processed, settings: settings)
        let pixels = 4032.0 * 3024.0
        #expect(heif == Int64(pixels * PhotoSizeEstimate.heifBytesPerPixel + PhotoSizeEstimate.fileOverheadBytes))
        #expect(jpeg == Int64(pixels * PhotoSizeEstimate.jpegBytesPerPixel + PhotoSizeEstimate.fileOverheadBytes))
    }

    // MARK: - The camera

    /// A choice made before the camera starts is used by its first start.
    @Test func aChoiceBeforeTheStartIsUsedAtOnce() async {
        let backend = GatedLensBackend(lenses: [Self.processed])
        let model = CameraModel(
            driveOptions: .test, timingOptions: .test, backend: backend, saver: CameraModelTests.saver(), sleep: { _ in },
            deviceStatusReader: FakeStatusReader(bytes: nil))
        Self.choose([.jpeg], in: &model.saveSettings)
        #expect(model.requestedFormats == [.jpeg])
        #expect(model.formatChoiceWait == nil)
        await model.send(.start)
        #expect(await backend.startFormats == [.processedFallback(.jpeg)])
    }

    @Test func aChoiceRestartsTheCameraAndThePhotoIsAJPEG() async throws {
        let camera = await makeCamera()
        let model = camera.model
        #expect(model.captureFormat == .processedFallback(.heif))
        Self.choose([.jpeg], in: &model.saveSettings)
        await model.formatChoiceWait?.value
        #expect(model.captureFormat == .processedFallback(.jpeg))
        #expect(await camera.backend.startFormats == [.processedFallback(.heif), .processedFallback(.jpeg)])
        await model.send(.capture)
        if case .failed(let error) = model.captureStatus { Issue.record("the photo failed: \(error)") }
        #expect(await camera.backend.shotFormats == [.processedFallback(.jpeg)])
        // HEIF beside it is one HEIF again; RAW beside that changes nothing.
        model.saveSettings.setFormat(.heif, isSelected: true)
        await model.formatChoiceWait?.value
        model.saveSettings.setFormat(.raw, isSelected: true)
        #expect(model.formatChoiceWait == nil)
        #expect(await camera.backend.startFormats.map(\.isProcessedFallback) == [true, true, true])
        #expect(model.captureFormat == .processedFallback(.heif))
    }

    /// A lens with RAW is asked for RAW whatever is chosen, and the choice is used when the camera
    /// changes to the lens without it.
    @Test func aLensWithRAWDoesNotRestart() async {
        let camera = await makeCamera()
        let model = camera.model
        await model.send(.selectLens(Self.raw.id))
        let starts = await camera.backend.startFormats.count
        Self.choose([.jpeg], in: &model.saveSettings)
        #expect(model.formatChoiceWait == nil)
        #expect(await camera.backend.startFormats.count == starts)
        #expect(model.captureFormat == .bayerRAW(pixelFormat: "bgg4"))
        await model.send(.selectLens(Self.processed.id))
        #expect(await camera.backend.startFormats.last == .processedFallback(.jpeg))
    }

    /// While a photo is taken the choice waits, and one that is taken back meanwhile restarts nothing.
    @Test(arguments: [false, true])
    func aChoiceWhileAPhotoIsTakenWaits(isTakenBack: Bool) async {
        let seen = Seen()
        let camera = await LensWhileBusyTests().whileBusy(.capturing, lenses: [Self.processed]) { model in
            Self.choose([.jpeg], in: &model.saveSettings)
            seen.wait = model.formatChoiceWait
            seen.format = model.captureFormat
            if isTakenBack { Self.choose([.heif], in: &model.saveSettings) }
        }
        #expect(seen.wait != nil)
        #expect(seen.format == .processedFallback(.heif))
        await seen.wait?.value
        #expect(camera.model.formatChoiceWait == nil)
        #expect(await camera.backend.shotFormats == [.processedFallback(.heif)])
        let starts: [CaptureFormat] = isTakenBack
            ? [.processedFallback(.heif)] : [.processedFallback(.heif), .processedFallback(.jpeg)]
        #expect(await camera.backend.startFormats == starts)
        #expect(camera.model.captureFormat == starts.last)
    }

    /// Further choices while the first one waits start no second wait: the newest one is used, once.
    @Test func theNewestWaitingChoiceIsUsedOnce() async {
        let seen = Seen()
        let camera = await LensWhileBusyTests().whileBusy(.capturing, lenses: [Self.processed]) { model in
            Self.choose([.jpeg], in: &model.saveSettings)
            seen.wait = model.formatChoiceWait
            Self.choose([.raw, .jpeg], in: &model.saveSettings)
            #expect(model.formatChoiceWait == seen.wait)
        }
        #expect(seen.wait != nil)
        await seen.wait?.value
        #expect(camera.model.requestedFormats == [.raw, .jpeg])
        #expect(await camera.backend.startFormats == [.processedFallback(.heif), .processedFallback(.jpeg)])
    }

    /// What a test keeps from inside a busy state.
    @MainActor final class Seen {
        var wait: Task<Void, Never>?
        var format: CaptureFormat?
    }
}
