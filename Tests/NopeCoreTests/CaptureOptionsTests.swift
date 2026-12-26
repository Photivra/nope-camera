import Foundation
import Testing

@testable import NopeCore

/// The app's capture options (decision 211, items A1 to A6 and A8 to A11): the values they hold,
/// the combination Apple refuses, the one named value, and the capture preference through the
/// format, the request, the model and the saved file. NopeCapture's tests map each field to
/// AVFoundation (`CapturePolicyTests`, `LensCatalogTests`).
struct CaptureOptionsTests {
    static let wideRAW = Lens(id: "wide", kind: .wide, bayerRAWFormat: "bgg4")
    static let teleJPEG = Lens(id: "tele", kind: .telephoto, bayerRAWFormat: nil, processedFallback: .jpeg)

    // MARK: - The values

    /// `leastProcessing` is exactly 1.1.0's capture, written out in the fixture.
    @Test func leastProcessingIs110sCapture() {
        let options = CaptureOptions.leastProcessing
        #expect(options == TestConfiguration.capture)
        #expect(options.raw.zeroShutterLag)
        #expect(options.raw.responsiveCapture)
        #expect(options.processed.qualityPrioritization == .speed)
        #expect(!options.processed.zeroShutterLag)
        #expect(!options.processed.responsiveCapture)
        #expect(!options.processed.fastCapturePrioritization)
        #expect(!options.processed.constantColor)
        #expect(!options.processed.contentAwareDistortionCorrection)
        #expect(!options.stabilizesBrackets)
        #expect(options.preferredBayerFormats.isEmpty)
        #expect(options.processedContainer == .heifWhereAvailable)
        #expect(options.preference == .bayerRAWWhereAvailable)
    }

    /// Every field keeps the value it is given; the package adds none.
    @Test func theOptionsKeepTheValuesTheyAreGiven() {
        let options = TestConfiguration.secondCapture
        #expect(!options.raw.zeroShutterLag)
        #expect(!options.raw.responsiveCapture)
        #expect(options.processed.qualityPrioritization == .quality)
        #expect(options.processed.zeroShutterLag)
        #expect(options.processed.responsiveCapture)
        #expect(options.processed.fastCapturePrioritization)
        #expect(options.processed.constantColor)
        #expect(options.processed.contentAwareDistortionCorrection)
        #expect(options.stabilizesBrackets)
        #expect(options.preferredBayerFormats == ["bgg4"])
        #expect(options.processedContainer == .jpeg)
        #expect(options.preference == .processedAlways)
        #expect(options.frontLenses == .uncroppedOnly)
        #expect(options != .leastProcessing)
        var changed = options
        changed.raw = CaptureOptions.leastProcessing.raw
        changed.processed = CaptureOptions.leastProcessing.processed
        changed.stabilizesBrackets = false
        changed.preferredBayerFormats = []
        changed.processedContainer = .heifWhereAvailable
        changed.preference = .bayerRAWWhereAvailable
        changed.frontLenses = .everyChoice
        #expect(changed == .leastProcessing)
    }

    @Test func eachChoiceHasItsCases() {
        #expect(CaptureQuality.allCases == [.speed, .balanced, .quality])
        #expect(ProcessedContainerPreference.allCases == [.heifWhereAvailable, .jpeg])
        #expect(CapturePreference.allCases == [.bayerRAWWhereAvailable, .processedAlways])
    }

    // MARK: - Item A3: responsive capture needs zero shutter lag

    /// Responsive capture without zero shutter lag is refused when the value is made, on both
    /// paths ("Responsive capture is only supported when zero shutter lag is enabled",
    /// `AVCapturePhotoOutput.h`); every other combination is made.
    @Test(arguments: [false, true], [false, true])
    func responsiveCaptureNeedsZeroShutterLag(zeroShutterLag: Bool, responsiveCapture: Bool) {
        let refused = responsiveCapture && !zeroShutterLag
        let raw = RAWSessionOptions(zeroShutterLag: zeroShutterLag, responsiveCapture: responsiveCapture)
        #expect((raw == nil) == refused)
        #expect(raw?.zeroShutterLag ?? zeroShutterLag == zeroShutterLag)
        #expect(raw?.responsiveCapture ?? responsiveCapture == responsiveCapture)
        let processed = ProcessedCaptureOptions(
            qualityPrioritization: .balanced, zeroShutterLag: zeroShutterLag, responsiveCapture: responsiveCapture,
            fastCapturePrioritization: false, constantColor: false, contentAwareDistortionCorrection: false,
            compressionQuality: .maximum)
        #expect((processed == nil) == refused)
        #expect(processed?.qualityPrioritization ?? .balanced == .balanced)
        #expect(processed?.compressionQuality ?? .maximum == .maximum)
        #expect(CaptureOptions.allowsResponsiveCapture(responsiveCapture, zeroShutterLag: zeroShutterLag) == !refused)
    }

    // MARK: - The processed photo's compression

    /// The processed options keep the compression the app passes, and the named value keeps the
    /// camera's own, as the package always did.
    @Test(arguments: CompressionQuality.allCases)
    func theProcessedOptionsKeepTheirCompression(compression: CompressionQuality) {
        let processed = ProcessedCaptureOptions(
            qualityPrioritization: .speed, zeroShutterLag: false, responsiveCapture: false,
            fastCapturePrioritization: false, constantColor: false, contentAwareDistortionCorrection: false,
            compressionQuality: compression)
        #expect(processed?.compressionQuality == compression)
        #expect(CaptureOptions.leastProcessing.processed.compressionQuality == .systemDefault)
    }

    // MARK: - Item A11: the capture preference

    /// With RAW where available a lens with Bayer RAW captures it and a lens without it its
    /// processed photo, as in 1.1.0; with processed always every lens gives its processed photo.
    @Test func thePreferenceChoosesTheFormat() {
        #expect(CaptureFormat(for: Self.wideRAW, preference: .bayerRAWWhereAvailable) == .bayerRAW(pixelFormat: "bgg4"))
        #expect(CaptureFormat(for: Self.teleJPEG, preference: .bayerRAWWhereAvailable) == .processedFallback(.jpeg))
        #expect(CaptureFormat(for: Self.wideRAW, preference: .processedAlways) == .processedFallback(.heif))
        #expect(CaptureFormat(for: Self.teleJPEG, preference: .processedAlways) == .processedFallback(.jpeg))
    }

    /// Only a processed photo from a lens that has Bayer RAW is processed by choice; with the
    /// app's RAW where available, no lens ever gives one (decision 211, question 9).
    @Test func onlyAProcessedPhotoFromARAWLensIsProcessedByChoice() {
        for preference in CapturePreference.allCases {
            for lens in [Self.wideRAW, Self.teleJPEG] {
                let format = CaptureFormat(for: lens, preference: preference)
                #expect(format.isProcessedByChoice(on: lens) == (preference == .processedAlways && lens == Self.wideRAW))
            }
        }
        for lens in [Self.wideRAW, Self.teleJPEG] {
            let format = CaptureFormat(for: lens, preference: TestConfiguration.capture.preference)
            #expect(!format.isProcessedByChoice(on: lens))
        }
    }

    @Test func aRequestTakesThePreference() {
        #expect(CaptureRequest(lens: Self.wideRAW, preference: .bayerRAWWhereAvailable).format == .bayerRAW(pixelFormat: "bgg4"))
        #expect(CaptureRequest(lens: Self.wideRAW, preference: .processedAlways).format == .processedFallback(.heif))
    }

    /// A captured photo says it was processed by choice only when it isn't Bayer RAW.
    @Test func aCapturedPhotoIsProcessedByChoiceOnlyWhenProcessed() {
        func photo(_ format: CaptureFormat, byChoice: Bool) -> CapturedPhoto {
            CapturedPhoto(
                data: Data([1]), format: format, lensID: "wide", dimensions: PhotoDimensions(width: 4, height: 3),
                exposureDuration: nil, iso: nil, isProcessedByChoice: byChoice, mayMergeFrames: false)
        }
        #expect(photo(.processedFallback(.heif), byChoice: true).isProcessedByChoice)
        #expect(!photo(.processedFallback(.heif), byChoice: false).isProcessedByChoice)
        #expect(!photo(.bayerRAW(pixelFormat: "bgg4"), byChoice: true).isProcessedByChoice)
    }

    /// A captured photo may merge frames only when it isn't Bayer RAW (decision 211, question 9).
    @Test func aCapturedPhotoMayMergeFramesOnlyWhenProcessed() {
        func photo(_ format: CaptureFormat, mayMergeFrames: Bool) -> CapturedPhoto {
            CapturedPhoto(
                data: Data([1]), format: format, lensID: "wide", dimensions: PhotoDimensions(width: 4, height: 3),
                exposureDuration: nil, iso: nil, isProcessedByChoice: false, mayMergeFrames: mayMergeFrames)
        }
        #expect(photo(.processedFallback(.heif), mayMergeFrames: true).mayMergeFrames)
        #expect(!photo(.processedFallback(.heif), mayMergeFrames: false).mayMergeFrames)
        #expect(!photo(.bayerRAW(pixelFormat: "bgg4"), mayMergeFrames: true).mayMergeFrames)
    }

    /// A file may merge frames only when the camera processed it.
    @Test func aFileMayMergeFramesOnlyWhenTheCameraProcessedIt() {
        #expect(PhotoFile(format: .heif, data: Data(), isProcessedByDevice: true, mayMergeFrames: true).mayMergeFrames)
        #expect(!PhotoFile(format: .heif, data: Data(), isProcessedByDevice: true).mayMergeFrames)
        #expect(!PhotoFile(format: .raw, data: Data(), mayMergeFrames: true).mayMergeFrames)
    }

    /// A file is processed by choice only when the camera processed it.
    @Test func aFileIsProcessedByChoiceOnlyWhenTheCameraProcessedIt() {
        #expect(PhotoFile(format: .heif, data: Data(), isProcessedByDevice: true, isProcessedByChoice: true).isProcessedByChoice)
        #expect(!PhotoFile(format: .heif, data: Data(), isProcessedByDevice: true).isProcessedByChoice)
        #expect(!PhotoFile(format: .heif, data: Data(), isProcessedByChoice: true).isProcessedByChoice)
        #expect(!PhotoFile(format: .heif, data: Data()).isProcessedByChoice)
    }

    // MARK: - Through the model

    /// The model chooses the format by the backend's preference: with processed always it shows
    /// and asks for the processed photo on a lens with Bayer RAW, and the saved file says it was
    /// processed by choice.
    @Test @MainActor func theModelFollowsTheBackendsPreference() async {
        let library = FakeLibrary()
        let backend = ScriptedBackend(
            capabilities: DeviceCapabilities(lenses: [Self.wideRAW]), capturePreference: .processedAlways)
        let model = await CameraModelTests.runningModel(backend, saver: CameraModelTests.saver(library: library))
        #expect(model.captureFormat == .processedFallback(.heif))
        #expect(await backend.startRequests.last?.format == .processedFallback(.heif))
        await model.send(.capture)
        #expect(await backend.captureRequests.first?.format == .processedFallback(.heif))
        #expect(await library.added.first?.first?.primary.isProcessedByDevice == true)
        #expect(await library.added.first?.first?.primary.isProcessedByChoice == true)
    }

    /// With 1.1.0's preference the same lens captures Bayer RAW, and nothing is processed by
    /// choice.
    @Test @MainActor func theModelCapturesRAWWithTheAppsPreference() async {
        let library = FakeLibrary()
        let backend = ScriptedBackend(
            capabilities: DeviceCapabilities(lenses: [Self.wideRAW]),
            capturePreference: TestConfiguration.capture.preference)
        let model = await CameraModelTests.runningModel(backend, saver: CameraModelTests.saver(library: library))
        #expect(model.captureFormat == .bayerRAW(pixelFormat: "bgg4"))
        await model.send(.capture)
        #expect(await backend.captureRequests.first?.format == .bayerRAW(pixelFormat: "bgg4"))
        let files = await library.added.flatMap { $0.flatMap { [$0.primary] + ($0.alternate.map { [$0] } ?? []) } }
        #expect(!files.isEmpty)
        #expect(files.allSatisfy { !$0.isProcessedByChoice })
    }

    /// The simulated backend reports its preference and marks a processed photo from a RAW lens.
    @Test func theSimulatedBackendFollowsItsPreference() async throws {
        let backend = SimulatedCaptureBackend(permission: .authorized, capturePreference: .processedAlways)
        #expect(backend.capturePreference == .processedAlways)
        let request = CaptureRequest(lens: Self.wideRAW, preference: backend.capturePreference)
        let processed = try await backend.capturePhoto(request)
        #expect(processed.isProcessedByChoice)
        let bracket = try await backend.captureBracket(request, frames: [BracketFrame(iso: 100, exposureDuration: 0.01)])
        #expect(bracket.count == 1)
        #expect(bracket.first?.isProcessedByChoice == true)
        let raw = CaptureRequest(lens: Self.wideRAW, preference: .bayerRAWWhereAvailable)
        let rawPhoto = try await backend.capturePhoto(raw)
        #expect(!rawPhoto.isProcessedByChoice)
    }
}
