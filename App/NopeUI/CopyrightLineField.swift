import Foundation
import NopeCore
import SwiftUI

/// The text of the copyright line, under its switch on Details in Each File while that is on.
///
/// Privacy: the text is the person's own. It is stored on the device with the settings and written
/// only into the files saved while the switch is on. The rules (one line, its length, the
/// characters a file can hold) are `CopyrightLine`'s; this view only keeps what is being typed,
/// because the stored line has no space at its end and the next word may follow one.
///
/// While the field is empty, an example line stands under it as selectable text (the maintainer's
/// request of 2026-12-27): touch and hold copies it with the system's own menu, so the person can
/// paste it and put in their name. The app has no clipboard code and never puts the example in the
/// field itself.
struct CopyrightLineField: View {
    /// The settings to show and change.
    let settings: NopeSettings

    /// The text being typed.
    @State private var text: String

    /// Whether the person is typing.
    @FocusState private var isTyping: Bool

    /// Creates the field.
    ///
    /// - Parameter settings: The settings to show and change.
    init(settings: NopeSettings) {
        self.settings = settings
        _text = State(initialValue: settings.metadata.copyrightNotice)
    }

    /// The field, and the example to copy while it is empty.
    var body: some View {
        field
        if Self.showsSample(under: text) {
            sample
        }
    }

    /// The example line, selectable, under a sentence that says how to copy it. The line is its own
    /// element, so that Copy takes the line alone.
    private var sample: some View {
        VStack(alignment: .leading, spacing: NopeSpace.xxs) {
            Text(Self.sampleHint)
                .font(.footnote)
                .foregroundStyle(CameraStyle.secondaryText)
            // Privacy: fixed text with the current year, none of the person's own. The system's
            // menu copies it; the app touches no pasteboard (AGENTS.md, "Prevention first").
            Text(verbatim: Self.sample(inYear: CopyrightNotice.year(of: Date())))
                .textSelection(.enabled)
                .accessibilityIdentifier("settings.details.copyrightLine.sample")
        }
    }

    /// The field, which grows with a long line instead of hiding its start.
    private var field: some View {
        TextField(text: $text, prompt: Self.prompt.foregroundStyle(CameraStyle.secondaryText), axis: .vertical) {
            Text(PrivacySettingsView.title(of: MetadataItem.nameAndCopyright))
        }
        .autocorrectionDisabled()
        .focused($isTyping)
        .submitLabel(.done)
        .accessibilityIdentifier("settings.details.copyrightLine.text")
        .onChange(of: text) { _, typed in
            // Return ends the line: a field that grows would otherwise start a second one.
            if typed.contains(where: \.isNewline) { isTyping = false }
            settings.setCopyrightNotice(typed)
            text = isTyping ? CopyrightLine.limited(typed) : settings.metadata.copyrightNotice
        }
        .onChange(of: isTyping) { _, isTyping in
            if !isTyping { text = settings.metadata.copyrightNotice }
        }
    }

    /// Whether the example to copy shows: only while the field holds nothing, so it never stands
    /// beside the person's own line.
    ///
    /// - Parameter text: The field's text.
    /// - Returns: `true` for an empty field.
    static func showsSample(under text: String) -> Bool {
        text.isEmpty
    }

    /// The sentence above the example to copy.
    static var sampleHint: String {
        String(localized: "To start from the example, touch and hold it, then tap Copy:", bundle: .module, comment: "Shown under the empty text field of Copyright Line on Details in Each File, above an example line the person can touch and hold to copy with the system's own menu, then paste into the field and change. Requested by the maintainer on 2026-12-27; the wording awaits the maintainer's approval.")
    }

    /// The example line a person can copy: what the field's prompt shows, without "Example:", so
    /// that it can be pasted as it is.
    ///
    /// - Parameter year: The current year.
    /// - Returns: "© 2027 Your Name".
    static func sample(inYear year: Int) -> String {
        String(localized: "© \(String(year)) Your Name", bundle: .module, comment: "The example copyright line under the empty text field of Copyright Line on Details in Each File, which the person can touch and hold to copy, then paste into the field and change. The value is the current year, such as 2027. Keep the © sign; translate \"Your Name\". It is never saved by the app itself. Requested by the maintainer on 2026-12-27; the wording awaits the maintainer's approval.")
    }

    /// An example of a line and its usual format, shown while the field is empty. It is never stored:
    /// the app writes only what the person typed (the maintainer's decision of 2026-12-26).
    static var prompt: Text {
        Text(verbatim: example(inYear: CopyrightNotice.year(of: Date())))
    }

    /// The example's words, with the year it is read in: an example that still said last year would
    /// suggest the wrong one. The year is passed as text, so it is never grouped ("2,027").
    ///
    /// - Parameter year: The current year.
    /// - Returns: "Example: © 2027 Your Name".
    static func example(inYear year: Int) -> String {
        String(localized: "Example: © \(String(year)) Your Name", table: "Honesty", bundle: .module, comment: "Example shown in the empty text field under the Copyright Line switch on Details in Each File; it is never saved, and the app fills in nothing itself. The value is the current year, such as 2027. Keep the © sign. Approved by the maintainer, 2026-12-26; the year following the calendar, 2026-12-27. Honesty wording: a fluent speaker must review every translation before release.")
    }
}
