import Foundation
import NopeCore
import Testing

@testable import NopeUI

/// What the app says about an entry it doesn't recognize in a saved file (the maintainer's
/// decisions of 2026-12-30): the note after saving, once for each new name, the line at the top of
/// Every Tag, the chip on the camera, and the configuration that keeps such entries.
@MainActor
struct UnrecognizedEntryTextTests {
    /// Settings on a store of their own, with Photivra Nope Camera's configuration.
    private func settings() -> NopeSettings {
        NopeSettings(store: InMemorySettingsStore(), configuration: .app)
    }

    @Test func theNoteCountsTheNewNamesAndNamesTheScreen() {
        #expect(UnrecognizedEntryText.note(count: 1, isVideo: false) == "1 entry not recognized. Open What's in This Photo to see it.")
        #expect(UnrecognizedEntryText.note(count: 2, isVideo: false) == "2 entries not recognized. Open What's in This Photo to see them.")
        #expect(UnrecognizedEntryText.note(count: 1, isVideo: true) == "1 entry not recognized. Open What's in This Video to see it.")
        #expect(UnrecognizedEntryText.note(count: 3, isVideo: true) == "3 entries not recognized. Open What's in This Video to see them.")
    }

    @Test func eachNameIsNotedOnce() {
        let settings = settings()
        #expect(UnrecognizedEntryText.note(names: [], isVideo: false, settings: settings) == nil)
        #expect(
            UnrecognizedEntryText.note(names: ["csgm"], isVideo: true, settings: settings)
                == UnrecognizedEntryText.note(count: 1, isVideo: true))
        #expect(UnrecognizedEntryText.note(names: ["csgm"], isVideo: true, settings: settings) == nil)
        #expect(
            UnrecognizedEntryText.note(names: ["csgm", "0xA499", "0xA49A"], isVideo: false, settings: settings)
                == UnrecognizedEntryText.note(count: 2, isVideo: false))
    }

    @Test func nothingIsNotedWhileTheSwitchIsOff() {
        let settings = settings()
        #expect(settings.notesUnrecognizedEntries)
        settings.setNotesUnrecognizedEntries(false)
        #expect(UnrecognizedEntryText.note(names: ["csgm"], isVideo: true, settings: settings) == nil)
        settings.setNotesUnrecognizedEntries(true)
        #expect(UnrecognizedEntryText.note(names: ["csgm"], isVideo: true, settings: settings) != nil)
    }

    @Test func aSavedPhotoWithoutDetailsHasNoNames() {
        let photo = SavedPhoto(formats: [.raw], isProcessedFallback: false, signature: .signed, metadata: [:])
        #expect(UnrecognizedEntryText.names(in: [photo, photo]).isEmpty)
        #expect(UnrecognizedEntryText.note(forSaved: [photo], settings: settings()) == nil)
    }

    /// Photos and videos are read alike: each unrecognized name once, in order, and no other entry.
    @Test func theNamesComeFromPhotosAndVideos() throws {
        func entry(_ name: String, _ control: PhotoDetails.TagEntry.Control) -> PhotoDetails.TagEntry {
            PhotoDetails.TagEntry(id: name, name: name, place: .exif, value: .text("1"), tagNumber: nil, control: control, isIdentifying: false)
        }
        let file = PhotoDetails.File(
            format: .heif, byteCount: 1, pixelWidth: 4032, pixelHeight: 3024, bitDepth: nil, colorFilterPattern: nil, blackLevels: [],
            whiteLevels: [], storesLensCorrections: false, processing: .none, contentCredentials: nil, contents: [],
            entries: [entry("Orientation", .alwaysSaved), entry("0xA499", .notRecognized)])
        let photo = SavedPhoto(
            formats: [.heif], isProcessedFallback: false, signature: .signed, metadata: [:], details: PhotoDetailsTextTests.details([file]))
        let details = VideoFactsTests.details(entries: [
            VideoDetails.Entry(id: 0, name: "csgm", place: .metadata, value: nil, control: .notRecognized),
            VideoDetails.Entry(id: 1, name: "author", place: .metadata, value: "A", control: .alwaysSaved),
            VideoDetails.Entry(id: 2, name: "0xA499", place: .metadata, value: nil, control: .notRecognized),
        ])
        let video = SavedPhoto(
            video: VideoFactsTests.recording(
                try VideoFactsTests.plan(), contents: RecordingContents(preview: nil, thumbnail: nil, details: details)))
        #expect(UnrecognizedEntryText.names(in: [photo]) == ["0xA499"])
        #expect(UnrecognizedEntryText.names(in: [photo, video]) == ["0xA499", "csgm"])
        #expect(UnrecognizedEntryText.note(forSaved: [photo], settings: settings()) == UnrecognizedEntryText.note(count: 1, isVideo: false))
        #expect(UnrecognizedEntryText.note(forSaved: [video], settings: settings()) == UnrecognizedEntryText.note(count: 2, isVideo: true))
    }

    @Test func theLineCountsTheEntries() {
        #expect(
            UnrecognizedEntryText.line(count: 1)
                == "Photivra Nope Camera doesn't recognize 1 entry in this file. It was saved as iOS wrote it.")
        #expect(
            UnrecognizedEntryText.line(count: 2)
                == "Photivra Nope Camera doesn't recognize 2 entries in this file. They were saved as iOS wrote them.")
    }

    /// The share summary lists the entries that stay in a copy.
    @Test func theShareSummaryListsTheNames() {
        #expect(UnrecognizedEntryText.list(of: ["csgm"]) == "csgm")
        #expect(UnrecognizedEntryText.list(of: ["csgm", "0xA499"]) == "csgm, 0xA499")
    }

    @Test func theNamesOfAFilesUnrecognizedEntriesComeOnceInFileOrder() {
        let names = UnrecognizedEntryText.names(of: [
            ("ftyp", .alwaysSaved), ("csgm", .notRecognized), ("Location", .setting(.location)), ("0xA499", .notRecognized),
            ("csgm", .notRecognized), ("C2PA", .signature),
        ])
        #expect(names == ["csgm", "0xA499"])
        #expect(UnrecognizedEntryText.names(of: []).isEmpty)
    }

    @Test func theSharedTextHoldsTheNamesAndTheSystemVersionOnly() {
        let system = OperatingSystemVersion(majorVersion: 27, minorVersion: 3, patchVersion: 1)
        #expect(
            UnrecognizedEntryText.shareText(names: ["csgm"], system: system) == "Photivra Nope Camera didn't recognize: csgm. iOS 27.3.1.")
        #expect(
            UnrecognizedEntryText.shareText(names: ["csgm", "0xA499"], system: system)
                == "Photivra Nope Camera didn't recognize: csgm, 0xA499. iOS 27.3.1.")
        #expect(UnrecognizedEntryText.shareText(names: ["csgm"]).hasPrefix("Photivra Nope Camera didn't recognize: csgm. iOS "))
    }

    @Test func theChipShowsOnlyWithANote() {
        #expect(CameraWarnings.unrecognizedEntries(note: nil) == nil)
        let chip = CameraWarnings.unrecognizedEntries(note: "1 entry not recognized. Open What's in This Photo to see it.")
        #expect(chip?.id == "unrecognized" && chip?.title == "Not recognized" && chip?.severity == .information)
        #expect(chip?.explanation == "1 entry not recognized. Open What's in This Photo to see it.")
    }

    @Test func everyTagSaysWhatItCannotShow() {
        #expect(
            UnrecognizedEntryText.notRead
                == "Photivra Nope Camera reads a file's entries and structure. It doesn't read inside the picture and sound data itself.")
    }
}
