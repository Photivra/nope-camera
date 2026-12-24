import NopeCore
import SwiftUI

/// The reader's own words: the strings of Help that are not in the manual's file
/// (`docs/design/manual-1.1.md`, section 20.2, strings R1 to R22). Titles, summaries, group
/// names, A to Z entries, alternative text and captions come from the file instead.
///
/// Each is a draft for the Honesty review, with a translator comment; R8 is a statement about the
/// network, so it is in the `Honesty` table. The strings of the "?" and Learn More (R3, R23 to
/// R30) are group ML's, in `HelpLink`.
enum ManualText {
    /// The module's bundle, for the resources.
    static let bundle = SettingsText.bundle

    /// R1, "Help": the home page's title (and, with group ML, the Settings and About rows and the
    /// header of Help in Settings search).
    static let help = LocalizedStringResource(
        "Help", bundle: bundle,
        comment: "Title of the app's user manual: its home page, the row that opens it in Settings and About. The word the system uses for help; not \"Manual\", which means Manual Controls in this app.")

    /// R2, "Search Help": the search field's prompt, and the Night Mode field's VoiceOver name.
    static let searchHelp = LocalizedStringResource(
        "Search Help", bundle: bundle,
        comment: "Placeholder of the search field at the top of Help and of its A to Z, and the VoiceOver name of the red search field in Night Mode. Help is the name of the app's user manual.")

    /// R4, "What do you want to do?": the header over the task groups.
    static let whatDoYouWantToDo = LocalizedStringResource(
        "What do you want to do?", bundle: bundle,
        comment: "Help's home page: header above the list of task groups, such as Choose what gets saved.")

    /// R5, "A to Z": the home page's row, the A to Z's title, and a row after no result.
    static let aToZ = LocalizedStringResource(
        "A to Z", bundle: bundle,
        comment: "Title of Help's alphabetical list of every feature and setting, and the row that opens it. Use the usual name of an alphabetical index in the language.")

    /// R6, "Every feature and setting": the A to Z row's second line.
    static let everyFeature = LocalizedStringResource(
        "Every feature and setting", bundle: bundle,
        comment: "Help's home page: second line of the A to Z row, saying what it lists.")

    /// "A short tour of the camera" (string 504 of `docs/design/release-1.1-final.md`; decision
    /// 123): the second line of the Quick Start row. It replaces R7, "The quick tour", which would
    /// repeat the row's name.
    static let shortTour = LocalizedStringResource(
        "A short tour of the camera", bundle: bundle,
        comment: "Help's home page: second line of the Quick Start row, which opens the short guide to the camera. Replaces \"The quick tour\", which would repeat the row's name.")

    /// R8: the foot of the home page, with the app's version. A statement about the network
    /// (claim C4), so it is in the Honesty table.
    ///
    /// - Parameter version: The app's version, such as "1.1.0".
    /// - Returns: The sentence.
    static func foot(version: String) -> LocalizedStringResource {
        LocalizedStringResource(
            "Help is part of the app. It works without a connection. It describes version \(version).", table: "Honesty",
            bundle: bundle,
            comment: "Help's home page, the last line. The placeholder is the app's version number, such as 1.1.0. Must not claim more than the English: Help is inside the app and needs no internet connection; it describes the version that is installed. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0.")
    }

    /// R9, "Related": the header over a topic's related topics.
    static let related = LocalizedStringResource(
        "Help: Related", defaultValue: "Related", bundle: bundle,
        comment: "Header at the foot of a Help topic, above links to other topics on the same subject.")

    /// R10: the button that opens a setting a topic describes.
    ///
    /// - Parameter setting: The setting's name, as Settings shows it.
    /// - Returns: The button's words.
    static func openInSettings(_ setting: String) -> LocalizedStringResource {
        LocalizedStringResource(
            "Open \(setting) in Settings", bundle: bundle,
            comment: "Button at the foot of a Help topic that opens a setting the topic describes. The placeholder is the setting's name as Settings shows it, such as Formats. Settings is the name of the app's settings screen.")
    }

    /// R11: the first row of a topic whose feature this device lacks. The catalog has an iPad
    /// variation ("This iPad doesn't have this feature.").
    static let deviceLacksFeature = LocalizedStringResource(
        "This iPhone doesn't have this feature.", bundle: bundle,
        comment: "First row of a Help topic about a feature this device doesn't have; the topic stays readable. Has an iPad variation: This iPad doesn't have this feature.")

    /// R12: the added line of a group's row or A to Z entry for such a feature. The catalog has
    /// an iPad variation ("Not on this iPad").
    static let notOnThisDevice = LocalizedStringResource(
        "Not on this iPhone", bundle: bundle,
        comment: "Added line under a Help topic or A to Z entry about a feature this device doesn't have. Has an iPad variation: Not on this iPad.")

    /// R13: the place line of an A to Z entry that is a word the app doesn't use.
    ///
    /// - Parameter topic: The title of the topic it leads to.
    /// - Returns: The line.
    static func see(_ topic: String) -> LocalizedStringResource {
        LocalizedStringResource(
            "See \(topic)", bundle: bundle,
            comment: "Help's A to Z: the second line of an entry that is a word the app doesn't use, such as DNG; the placeholder is the title of the topic it opens.")
    }

    /// R14, "Help Topics": the header over the topics a search found.
    static let helpTopics = LocalizedStringResource(
        "Help Topics", bundle: bundle,
        comment: "Search in Help: header above the topics that match. Help is the name of the app's user manual.")

    /// R15: the announcement after typing stops, with the number of results. The catalog has
    /// the plural variants ("1 result").
    ///
    /// - Parameter count: The number of topics and settings found, at least 1.
    /// - Returns: The announcement.
    static func results(_ count: Int) -> LocalizedStringResource {
        LocalizedStringResource(
            "\(count) results", bundle: bundle,
            comment: "VoiceOver announcement in Help once typing in its search field stops: how many topics and settings were found. Plural: 1 result, 2 results.")
    }

    /// R15, its "none" form: the announcement when a search finds nothing.
    static let noResults = LocalizedStringResource(
        "Help search: No results", defaultValue: "No results", bundle: bundle,
        comment: "VoiceOver announcement in Help once typing in its search field stops and nothing was found.")

    /// R16: the no-result state's title, in the capitals of the system's own empty search state.
    ///
    /// - Parameter query: The search text.
    /// - Returns: The title.
    static func noResultsFor(_ query: String) -> LocalizedStringResource {
        LocalizedStringResource(
            "No Results for “\(query)”", bundle: bundle,
            comment: "Search in Help found nothing: the title, with the search text in quotation marks. Title capitals, as the system's own empty search state.")
    }

    /// R17: the line under the no-result title.
    static let checkSpelling = LocalizedStringResource(
        "Check the spelling, or look in the A to Z.", bundle: bundle,
        comment: "Search in Help found nothing: the line under the title. A to Z is the name of Help's alphabetical list; use its translation.")

    /// R18: what VoiceOver reads before a step's text.
    ///
    /// - Parameters:
    ///   - number: The step's number, from 1.
    ///   - count: The number of steps.
    /// - Returns: The words.
    static func step(_ number: Int, of count: Int) -> LocalizedStringResource {
        LocalizedStringResource(
            "Step \(number) of \(count)", bundle: bundle,
            comment: "VoiceOver, before the text of a numbered step in a Help topic: the step's number and how many steps there are.")
    }

    /// R18 with the step's first sentence: what VoiceOver reads for a step, such as "Step 2 of 5,
    /// Tap the format.".
    ///
    /// - Parameters:
    ///   - step: R18, such as "Step 2 of 5".
    ///   - text: The step's first sentence.
    /// - Returns: The words.
    static func spokenStep(_ step: String, _ text: String) -> LocalizedStringResource {
        LocalizedStringResource(
            "Help step: %1$@, %2$@", defaultValue: "\(step), \(text)", bundle: bundle,
            comment: "VoiceOver, a numbered step in a Help topic: the first placeholder says which step (Step 2 of 5), the second is the step's text.")
    }

    /// R19, "All Help Topics": the last row of a topic opened from "?" or Learn More.
    static let allHelpTopics = LocalizedStringResource(
        "All Help Topics", bundle: bundle,
        comment: "Last row of a Help topic opened from a page's Help button: opens Help's home page. Help is the name of the app's user manual.")

    /// R20: the title when the manual's file can't be read.
    static let couldNotOpen = LocalizedStringResource(
        "Help Couldn't Be Opened", bundle: bundle,
        comment: "Shown in place of Help when its bundled file can't be read. Help is the name of the app's user manual.")

    /// R21: the line under R20. It names the site in words; the app opens no link by itself.
    static let updateOrReadOnline = LocalizedStringResource(
        "Update the app, or read the same topics at nope.photivra.com/help.", bundle: bundle,
        comment: "Under Help Couldn't Be Opened. The address is written as text, not a link; keep it unchanged.")

    /// R22: the VoiceOver hint of a picture.
    static let showsPictureLarger = LocalizedStringResource(
        "Shows the picture larger.", bundle: bundle,
        comment: "VoiceOver hint of a picture in a Help topic: a tap opens it full screen.")
}
