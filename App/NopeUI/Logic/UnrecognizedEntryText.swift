import Foundation
import NopeCore

// What the app says about an entry it doesn't recognize in a saved file (the maintainer's decisions
// of 2026-12-30): the note after saving, once for each new entry name, and the line at the top of
// Every Tag. Plain data and text, so a unit test reads them. App logic under the coverage gate
// (App/NopeUI/Logic/).
//
// Privacy rule (AGENTS.md, rule 3, "Anything in a file that could tie it to a person"): an entry
// the app doesn't recognize is saved as iOS wrote it, so the app says that it is there.

/// The words about entries Photivra Nope Camera doesn't recognize in a saved file.
@MainActor
enum UnrecognizedEntryText {
    /// The names of the unrecognized entries in the files of saved photos and videos, each once, in
    /// the order they were read.
    ///
    /// - Parameter photos: The saved photos and videos.
    /// - Returns: The names; empty when every entry is recognized or a file has no details.
    static func names(in photos: [SavedPhoto]) -> [String] {
        var seen: Set<String> = []
        return photos.flatMap { ($0.details?.unrecognizedEntryNames ?? []) + ($0.videoDetails?.unrecognizedEntryNames ?? []) }
            .filter { seen.insert($0).inserted }
    }

    /// The note for photos or videos that were just saved, or `nil` when they hold no entry name
    /// that is new or Note Unrecognized Entries is off.
    ///
    /// Side effect: the new names are remembered in the settings, so each is noted once.
    ///
    /// - Parameters:
    ///   - photos: The photos or videos that were just saved.
    ///   - settings: The settings, which remember the names already noted.
    /// - Returns: The note, such as "1 entry not recognized. Open What's in This Photo to see it."
    static func note(forSaved photos: [SavedPhoto], settings: NopeSettings) -> String? {
        note(names: names(in: photos), isVideo: photos.contains { $0.video != nil }, settings: settings)
    }

    /// The note for entry names read from files that were just saved, or `nil` when none is new
    /// or Note Unrecognized Entries is off.
    ///
    /// Side effect: the new names are remembered in the settings, so each is noted once.
    ///
    /// - Parameters:
    ///   - names: The names of the unrecognized entries.
    ///   - isVideo: Whether a video was saved.
    ///   - settings: The settings, which remember the names already noted.
    /// - Returns: The note for the names that are new.
    static func note(names: [String], isVideo: Bool, settings: NopeSettings) -> String? {
        let new = settings.noteUnrecognizedEntries(names)
        guard !new.isEmpty else { return nil }
        return note(count: new.count, isVideo: isVideo)
    }

    /// The note after saving.
    ///
    /// - Parameters:
    ///   - count: The number of entries noted for the first time.
    ///   - isVideo: Whether a video was saved, so the note names What's in This Video.
    /// - Returns: The note.
    static func note(count: Int, isVideo: Bool) -> String {
        if isVideo {
            return String(
                localized: "\(count) entries not recognized. Open What's in This Video to see them.", table: "Honesty", bundle: .module,
                comment: "Note after a video was saved whose file holds entries the app doesn't recognize, shown once for each new entry. What's in This Video is the name of the app's own screen; use its translation. Must not claim more than the English. The sentence for one entry was approved by the maintainer, 2026-12-30; the sentence for several is awaiting the maintainer's approval.")
        }
        return String(
            localized: "\(count) entries not recognized. Open What's in This Photo to see them.", table: "Honesty", bundle: .module,
            comment: "Note after a photo was saved whose file holds entries the app doesn't recognize, shown once for each new entry. What's in This Photo is the name of the app's own screen; use its translation. Must not claim more than the English. The sentence for one entry was approved by the maintainer, 2026-12-30; the sentence for several is awaiting the maintainer's approval.")
    }

    /// The line at the top of Every Tag for a file that holds unrecognized entries.
    ///
    /// - Parameter count: The number of such entries in the file, at least one.
    /// - Returns: The line.
    static func line(count: Int) -> String {
        String(
            localized: "Photivra Nope Camera doesn't recognize \(count) entries in this file. They were saved as iOS wrote them.", table: "Honesty",
            bundle: .module,
            comment: "Line at the top of the Every Tag page of What's in This Photo and What's in This Video: the file holds entries the app doesn't recognize; they are marked Not recognized in the list. Must not claim more than the English. The sentence for one entry was approved by the maintainer, 2026-12-30; the sentence for several is awaiting the maintainer's approval.")
    }

    /// How many of a file's entries are marked as not recognized.
    ///
    /// - Parameter controls: What decides each entry of the file.
    /// - Returns: The count.
    static func count(in controls: [PhotoDetails.TagEntry.Control]) -> Int {
        controls.count { $0 == .notRecognized }
    }
}
