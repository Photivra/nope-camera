import Foundation
import NopeCore
import Testing

@testable import NopeUI

/// The status line's rules (docs/design/BUILD-SPEC.md, 3.2, 3.3 and 3.7): what the format status
/// shows and says, which pills exist, and the thumbnail's badge.
@MainActor
struct StatusLineTests {
    static let raw = CaptureFormat.bayerRAW(pixelFormat: "bgg4")

    @Test func rawShowsTheSealAndTheSavedFormats() {
        #expect(FormatChip.presentation(for: Self.raw, showsProcessedMarker: true) == .raw)
        #expect(FormatChip.presentation(for: Self.raw, showsProcessedMarker: false) == .raw)
        #expect(FormatChip.files(for: Self.raw, savedFormats: [.raw, .heif]) == [.raw, .heif])
        #expect(FormatChip.spokenValue(for: Self.raw, savedFormats: [.raw, .heif]) == "single-frame RAW with a HEIF copy, RAW + HEIF")
    }

    /// The format's name says which files the photo is saved as and how they are made (item 53 of
    /// the 1.1.0 release checks): with RAW off it names the saved file first, and RAW only as the
    /// frame the file came from. A lens without RAW keeps its processing wording.
    @Test(arguments: [
        ([PhotoFormat.raw], "single-frame RAW"),
        ([], "single-frame RAW"),
        ([.raw, .heif], "single-frame RAW with a HEIF copy"),
        ([.raw, .jpeg], "single-frame RAW with a JPEG copy"),
        ([.raw, .heif, .jpeg], "single-frame RAW with HEIF and JPEG copies"),
        ([.heif], "HEIF from one RAW frame"),
        ([.jpeg], "JPEG from one RAW frame"),
        ([.heif, .jpeg], "HEIF and JPEG from one RAW frame"),
    ])
    func theFormatNameNamesTheSavedFiles(formats: [PhotoFormat], name: String) {
        #expect(FormatChip.spokenName(for: Self.raw, savedFormats: formats) == name)
        #expect(FormatChip.spokenValue(for: Self.raw, savedFormats: formats) == "\(name), \(FormatChip.names(of: formats))")
        #expect(FormatChip.spokenName(for: .processedFallback(.heif), savedFormats: formats) == "HEIF with some device processing")
        #expect(FormatChip.spokenName(for: .processedFallback(.jpeg), savedFormats: formats) == "JPEG with some device processing")
    }

    /// The viewfinder's VoiceOver value names the lens and the saved files with RAW off (moved
    /// from the UI test `testFormatNamesTheSavedFileWithRAWOff`, issue #273).
    @Test(arguments: [
        ([PhotoFormat.heif], "Lens: Wide. Format: HEIF from one RAW frame."),
        ([.jpeg], "Lens: Wide. Format: JPEG from one RAW frame."),
        ([.heif, .jpeg], "Lens: Wide. Format: HEIF and JPEG from one RAW frame."),
        ([.raw], "Lens: Wide. Format: single-frame RAW."),
    ])
    func theViewfinderSaysTheLensAndTheFormat(formats: [PhotoFormat], sentence: String) {
        let name = FormatChip.spokenName(for: Self.raw, savedFormats: formats)
        #expect(CameraReadyView.viewfinderSentence(lensName: "Wide", formatName: name) == sentence)
    }

    /// The format sheet says "saved as RAW" only while RAW is chosen (issue #197, decision 65):
    /// with RAW off, the sentence says only the copies are saved.
    @Test(arguments: zip(
        [[.raw], [.raw, .heif], [.raw, .jpeg], [.raw, .heif, .jpeg], [.heif], [.jpeg], [.heif, .jpeg]] as [Set<PhotoFormat>],
        [true, true, true, true, false, false, false]))
    func theFormatSheetSaysRAWOnlyWhileRAWIsChosen(formats: Set<PhotoFormat>, saysRAW: Bool) {
        #expect(FormatChip.savesRAW(formats) == saysRAW)
    }

    @Test func processedShowsTheMarkerOrTheFileButAlwaysSaysProcessed() {
        let heif = CaptureFormat.processedFallback(.heif)
        let jpeg = CaptureFormat.processedFallback(.jpeg)
        #expect(FormatChip.presentation(for: heif, showsProcessedMarker: true) == .processedMarker)
        #expect(FormatChip.presentation(for: heif, showsProcessedMarker: false) == .processedName)
        // The lens saves only its processed file, whatever formats are selected for RAW.
        #expect(FormatChip.files(for: heif, savedFormats: [.raw, .jpeg]) == [.heif])
        #expect(FormatChip.files(for: jpeg, savedFormats: [.raw]) == [.jpeg])
        #expect(FormatChip.spokenValue(for: heif, savedFormats: [.raw]) == "Processed: no RAW on this lens, HEIF")
        #expect(FormatChip.spokenValue(for: jpeg, savedFormats: [.raw]) == "Processed: no RAW on this lens, JPEG")
    }

    /// A format an app adds to the package, which Photivra Nope Camera has none of: only its files
    /// are named, never "single-frame", "one RAW frame" or "Processed: no RAW on this lens".
    @Test func anAddedFormatIsNamedByItsFilesOnly() throws {
        let dng = CaptureFormat.added(try #require(AddedPhotoFormat(id: "example-dng", container: .raw, mayMergeFrames: true)))
        let heif = CaptureFormat.added(try #require(AddedPhotoFormat(id: "example-heif", container: .heif, mayMergeFrames: false)))
        #expect(FormatChip.files(for: dng, savedFormats: [.raw, .heif]) == [.raw, .heif])
        #expect(FormatChip.files(for: heif, savedFormats: [.raw, .jpeg]) == [.heif])
        #expect(FormatChip.spokenName(for: dng, savedFormats: [.raw, .heif]) == "RAW + HEIF")
        #expect(FormatChip.spokenName(for: heif, savedFormats: [.raw]) == "HEIF")
        #expect(FormatChip.spokenValue(for: dng, savedFormats: [.heif, .jpeg]) == "HEIF + JPEG")
        #expect(FormatChip.spokenValue(for: heif, savedFormats: [.raw]) == "HEIF")
        for text in [FormatChip.spokenValue(for: dng, savedFormats: [.raw]), FormatChip.spokenName(for: heif, savedFormats: [.raw])] {
            #expect(!text.contains("single-frame") && !text.contains("frame") && !text.contains("Processed"))
        }
    }

    @Test func cleanViewKeepsOnlyTheMarker() {
        let heif = CaptureFormat.processedFallback(.heif)
        for showsMarker in [true, false] {
            #expect(FormatChip.isShown(for: Self.raw, showsControls: true, showsProcessedMarker: showsMarker))
            #expect(!FormatChip.isShown(for: Self.raw, showsControls: false, showsProcessedMarker: showsMarker))
            #expect(FormatChip.isShown(for: heif, showsControls: true, showsProcessedMarker: showsMarker))
        }
        #expect(FormatChip.isShown(for: heif, showsControls: false, showsProcessedMarker: true))
        #expect(!FormatChip.isShown(for: heif, showsControls: false, showsProcessedMarker: false))
    }

    @Test func thumbnailBadgeOnlyForASignatureOrAFailure() {
        func photo(_ signature: SignatureStatus) -> SavedPhoto {
            SavedPhoto(formats: [.raw], isProcessedFallback: false, signature: signature, metadata: [:])
        }
        #expect(ThumbnailSlot.badge(for: []) == nil)
        #expect(ThumbnailSlot.badge(for: [photo(.signed), photo(.signed)]) == .signed)
        // Signing off by choice is not a warning (owner decision, 2026-11-17).
        #expect(ThumbnailSlot.badge(for: [photo(.unsigned(.turnedOff))]) == nil)
        #expect(ThumbnailSlot.badge(for: [photo(.unsigned(.failed))]) == .notSigned)
        #expect(ThumbnailSlot.badge(for: [photo(.unsigned(.signedFileFailedCheck))]) == .notSigned)
        #expect(ThumbnailSlot.badge(for: [photo(.unsigned(.unavailable))]) == .notSigned)
        #expect(ThumbnailSlot.badge(for: [photo(.signed), photo(.unsigned(.failed))]) == .notSigned)
    }

    @Test func noPillRepeatsTheManualControlsButtonOrTheDriveStrip() async {
        let store = MemoryDefaults(name: "StatusLineTests.pills")
        store.removePersistentDomain(forName: "StatusLineTests.pills")
        let model = CameraModel(driveOptions: DriveConfig.options, timingOptions: TimingConfig.options, backend: SimulatedCaptureBackend(permission: .authorized, capturePreference: .bayerRAWWhereAvailable))
        let context = CameraControlContext(model: model, settings: NopeSettings(defaults: store))
        await model.send(.start)
        await model.send(.manual(.setEnabled(true)))
        await model.send(.drive(.setMode(.burst)))
        #expect(model.manual.isEnabled)
        #expect(model.drive.mode == .burst)
        let ids = StatePills.current(context).map(\.id)
        #expect(!ids.contains("manual") && !ids.contains("drive") && !ids.contains("astro"))
    }
}
