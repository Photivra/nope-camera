import Foundation
import NopeCore

// The words of the alert about a video that still holds a detail the app normally leaves out and
// couldn't remove (the maintainer's decisions of 2026-12-30). Plain text, so a unit test reads it.
// App logic under the coverage gate (App/NopeUI/Logic/).
//
// Privacy rule (AGENTS.md, rule 3, "Anything in a file that could tie it to a person"): such a
// video is saved only when the person, told what it holds, says so.

/// The words of the "Keep This Video?" alert.
@MainActor
enum HeldRecordingText {
    /// The alert's title.
    static var title: String {
        String(
            localized: "Keep This Video?", table: "Honesty", bundle: .module,
            comment: "Title of the alert shown after recording when the video still holds a detail the app normally leaves out and couldn't remove. Must not claim more than the English. Approved by the maintainer, 2026-12-30.")
    }

    /// The button that saves the video as it is.
    static var keep: String {
        String(
            localized: "Keep Video", table: "Honesty", bundle: .module,
            comment: "Button of the Keep This Video? alert: saves the video as it is, with the detail in it. Must not claim more than the English. Approved by the maintainer, 2026-12-30.")
    }

    /// The button that deletes the video.
    static var delete: String {
        String(
            localized: "Delete Video", table: "Honesty", bundle: .module,
            comment: "Button of the Keep This Video? alert: deletes the video that was just recorded. Must not claim more than the English. Approved by the maintainer, 2026-12-30.")
    }

    /// The name of a detail: its switch's title, or the entry's own name in the file.
    ///
    /// - Parameter detail: The detail.
    /// - Returns: The name, such as "Location" or `com.apple.quicktime.content.identifier`.
    static func name(of detail: HeldDetail) -> String {
        switch detail {
        case .setting(let item): String(localized: PrivacySettingsView.title(of: item))
        case .entry(let name): name
        }
    }

    /// The alert's message, naming what the video holds.
    ///
    /// - Parameter details: What the video holds, at least one.
    /// - Returns: The message, such as "It holds Location, which Photivra Nope Camera normally
    ///   leaves out, and it couldn't be removed."
    static func message(for details: [HeldDetail]) -> String {
        let names = details.map(name(of:)).formatted(.list(type: .and))
        return String(
            localized: "It holds \(names), which Photivra Nope Camera normally leaves out, and it couldn't be removed.", table: "Honesty",
            bundle: .module,
            comment: "Message of the Keep This Video? alert. The placeholder is the name of a detail, or a list of them, such as \"Location\" or \"Location and Date and Time Taken\": the titles of the app's own switches on Details in Each File, or an entry's own name in the file. Keep \"Photivra Nope Camera\" unchanged. Must not claim more than the English. Approved by the maintainer, 2026-12-30.")
    }
}
