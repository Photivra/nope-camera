import NopeCore
import SwiftUI

/// The text of the copyright line, under its switch on Details in Each File while that is on.
///
/// Privacy: the text is the person's own. It is stored on the device with the settings and written
/// only into the files saved while the switch is on. The rules (one line, its length, the
/// characters a file can hold) are `CopyrightLine`'s; this view only keeps what is being typed,
/// because the stored line has no space at its end and the next word may follow one.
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

    /// The field, which grows with a long line instead of hiding its start.
    var body: some View {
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
        String(localized: "Example: © \(String(year)) Your Name", table: "Honesty", bundle: .module, comment: "Example shown in the empty text field under the Copyright Line switch on Details in Each File; it is never saved, and the app fills in nothing itself. The value is the current year, such as 2027. Keep the © sign. The maintainer approved \"Example: © 2026 Your Name\" on 2026-12-26; the year following the calendar awaits the maintainer's approval. Honesty wording: a fluent speaker must review every translation before release.")
    }
}
