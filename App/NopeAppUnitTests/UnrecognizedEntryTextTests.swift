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

    @Test func theLineCountsTheEntries() {
        #expect(
            UnrecognizedEntryText.line(count: 1)
                == "Photivra Nope Camera doesn't recognize 1 entry in this file. It was saved as iOS wrote it.")
        #expect(
            UnrecognizedEntryText.line(count: 2)
                == "Photivra Nope Camera doesn't recognize 2 entries in this file. They were saved as iOS wrote them.")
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
