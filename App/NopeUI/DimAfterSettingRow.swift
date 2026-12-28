import NopeCore
import SwiftUI

/// The words of the Dim After menu (issue #119, `docs/design/finish-1.0.md`, section 4).
enum DimAfterText {
    /// The name of a choice, as the menu and its value show it: "1 Minute", "2 Minutes",
    /// "5 Minutes", "15 Minutes", "30 Minutes", "45 Minutes", "1 Hour" or "Never" (issue #260).
    /// The minutes and hours are plural strings, so each language counts them its own way.
    ///
    /// - Parameter choice: The choice.
    /// - Returns: Its name.
    static func name(_ choice: DimAfter) -> Text {
        Text(verbatim: string(choice))
    }

    /// The name of a choice as plain text, as the system menu takes it (``name(_:)``).
    ///
    /// - Parameter choice: The choice.
    /// - Returns: Its name, localized.
    static func string(_ choice: DimAfter) -> String {
        switch choice {
        case .oneMinute: minutes(1)
        case .twoMinutes: minutes(2)
        case .fiveMinutes: minutes(5)
        case .fifteenMinutes: minutes(15)
        case .thirtyMinutes: minutes(30)
        case .fortyFiveMinutes: minutes(45)
        case .oneHour: hours(1)
        case .never:
            String(
                localized: LocalizedStringResource(
                    "Dim After: Never", defaultValue: "Never", bundle: SettingsText.bundle,
                    comment: "Dim After menu choice: Keep Screen On never dims the screen by itself (it still dims in Low Power Mode and when the phone is hot). Draft wording for the Honesty review (issue #119)."))
        }
    }

    /// A number of minutes as a menu choice.
    ///
    /// - Parameter count: The minutes.
    private static func minutes(_ count: Int) -> String {
        String(
            localized: "\(count) Minutes", bundle: .module,
            comment: "Dim After menu choice: the screen dims after this many minutes without a touch or photo. The number is a count of minutes, with plural variants.")
    }

    /// A number of hours as a menu choice.
    ///
    /// - Parameter count: The hours.
    private static func hours(_ count: Int) -> String {
        String(
            localized: "\(count) Hours", bundle: .module,
            comment: "Dim After menu choice: the screen dims after this many hours without a touch or photo (1 Hour, issue #260). The number is a count of hours, with plural variants.")
    }

    /// The note under the row, for every choice.
    static let note = LocalizedStringResource(
        "With Keep Screen On, the screen dims after this long without a touch or photo. It doesn't dim while a video records.", bundle: SettingsText.bundle,
        comment: "Note under the Dim After menu in Settings › Screen. It begins with where the setting is used (Keep Screen On, the switch above it; use its translation). While a video is recorded the screen stays on at its brightness, whatever the menu says. Approved by the maintainer, 2026-12-28: the second sentence is new (issue #119).")

    /// The note's addition with Never chosen: what Never costs, and when the screen still dims.
    static let neverNote = LocalizedStringResource(
        "Never uses more battery and can warm the phone. The screen still dims in Low Power Mode and when the phone is hot.",
        table: "Honesty", bundle: SettingsText.bundle,
        comment: "Added to the note under the Dim After menu when Never is chosen. Never is the menu choice; Low Power Mode is Apple's name: use the name iOS shows in this language. The catalog has device variants (phone, iPad, device). \"Hot\" means the device's own heat warning level (serious), not the weather. Must not claim more than the English. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0.")
}

/// The Dim After menu in Settings › Screen, under Keep Screen On (issues #119 and #260): 1 Minute,
/// 2 Minutes (the default), 5, 15, 30 or 45 Minutes, 1 Hour or Never, with its note under it and, with Never, what
/// Never costs. Always shown and usable where Keep Screen On is offered, whether the switch is on
/// or off, so no row appears or disappears when a switch changes. VoiceOver reads the note with
/// the row. Laid out by the one rule of Settings rows (``SettingsChoiceRow``, issues #173 and #220).
struct DimAfterSettingRow: View {
    /// The settings.
    let settings: NopeSettings

    /// Creates the row.
    ///
    /// - Parameter settings: The settings.
    init(settings: NopeSettings) {
        self.settings = settings
    }

    /// The menu with its label and note.
    var body: some View {
        // Learn More, once for Keep Screen On and Dim After, under Dim After
        // (`docs/design/manual-1.1.md`, 20.4).
        VStack(alignment: .leading, spacing: 0) {
            SettingsChoiceRow(
                title: SettingsText.dimAfter,
                selection: Binding(get: { settings.dimAfter }, set: { settings.setDimAfter($0) }), choices: [DimAfter.allCases],
                details: settings.dimAfter == .never ? [DimAfterText.note, DimAfterText.neverNote] : [DimAfterText.note],
                menuName: DimAfterText.string)
            .settingsContainerRow(.dimAfter)
            LearnMoreLink(screen: SettingsID.dimAfter.rawValue)
                .font(.footnote)
        }
        .id(SettingsID.dimAfter)
    }
}
