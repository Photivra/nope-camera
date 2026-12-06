import NopeCore
import SwiftUI

/// The mark at a Settings row's trailing edge (docs/design/release-1.1.md, section 28).
enum SettingsRowMark: Equatable {
    /// No mark: a value that can't be changed here, such as Shutter Sound's "Always On".
    case none

    /// The chevron of a row that opens a page.
    case chevron

    /// The up and down chevrons of a row that opens a menu of choices.
    case menu

    /// The SF Symbol, or `nil` for ``none``.
    var systemImage: String? {
        switch self {
        case .none: nil
        case .chevron: "chevron.forward"
        case .menu: "chevron.up.chevron.down"
        }
    }
}

/// One Settings row with a value: the one alignment rule of every navigation row and choice row
/// (issue #173; docs/design/release-1.1.md, section 28; figure `release-1.1/settings-rows.html`).
///
/// - The title is at the leading edge. The value and the mark (``SettingsRowMark``) sit on the
///   title's first baseline at the trailing edge, so the chevron is centered on the title's
///   first line, not on the row.
/// - The explanation and any note run under the title at the row's full text width, in the
///   footnote size and the secondary color.
/// - Every row's title starts at the same leading edge, and every mark ends at the same trailing
///   edge: the row draws its own mark, so a menu row's mark and a page row's chevron line up.
/// - When the title and the value don't fit side by side (the largest text sizes, long
///   languages), the value moves under the title, leading-aligned, as the system does; the mark
///   stays on the title's first line. Neither is ever truncated.
///
/// VoiceOver reads the row as one element: the title, the value, then the explanation. Voice
/// Control answers to the title alone when there is an explanation.
struct SettingsValueRow: View {
    /// The row's title.
    let title: Text

    /// The row's value, or `nil` for a row without one.
    let value: Text?

    /// The mark at the trailing edge.
    let mark: SettingsRowMark

    /// The explanation and notes under the title, in order; empty for none.
    let details: [Text]

    /// Creates the row.
    ///
    /// - Parameters:
    ///   - title: The row's title.
    ///   - value: The row's value, or `nil`.
    ///   - mark: The mark at the trailing edge.
    ///   - details: The explanation and notes under the title.
    init(title: Text, value: Text?, mark: SettingsRowMark, details: [Text] = []) {
        self.title = title
        self.value = value
        self.mark = mark
        self.details = details
    }

    /// The title line, then the details.
    var body: some View {
        VStack(alignment: .leading, spacing: NopeSpace.xxs) {
            titleAndValue
            ForEach(details.indices, id: \.self) { index in
                details[index]
                    .font(.footnote)
                    .foregroundStyle(CameraStyle.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        // Voice Control answers to the title alone, not to the longer label with the details.
        .accessibilityInputLabels([title], isEnabled: !details.isEmpty)
    }

    /// The title with the value beside it on its first baseline, or the value under it when both
    /// don't fit on one line; the mark on the title's first line in both.
    private var titleAndValue: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: NopeSpace.xs) {
                title
                    .fixedSize()
                Spacer(minLength: NopeSpace.m)
                if let value {
                    value
                        .foregroundStyle(CameraStyle.secondaryText)
                        .fixedSize()
                }
                markImage
            }
            VStack(alignment: .leading, spacing: NopeSpace.xxs) {
                HStack(alignment: .firstTextBaseline, spacing: NopeSpace.xs) {
                    title
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: NopeSpace.xs)
                    markImage
                }
                if let value {
                    value
                        .foregroundStyle(CameraStyle.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    /// The mark, drawn as the system draws a list's chevron: small, semibold and tertiary. A
    /// symbol carries its own baseline, so on the title's first baseline it is centered on the
    /// title's first line.
    @ViewBuilder private var markImage: some View {
        if let systemImage = mark.systemImage {
            Image(systemName: systemImage)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
        }
    }
}

/// A Settings row that opens a page: a ``SettingsValueRow`` with the chevron, as a button that
/// pushes the page. It replaces the system's navigation link, whose chevron is centered on the
/// whole row (docs/design/release-1.1.md, section 28).
struct SettingsPageRow: View {
    /// The page it opens.
    let page: SettingsPage

    /// The row's value, or `nil`.
    let value: Text?

    /// The explanation or note under the title, or `nil`.
    let note: Text?

    /// The navigation that pushes the page.
    @Environment(SettingsNavigation.self) private var navigation

    /// Creates the row.
    ///
    /// - Parameters:
    ///   - page: The page it opens.
    ///   - value: The row's value, or `nil`.
    ///   - note: The explanation or note under the title, or `nil`.
    init(page: SettingsPage, value: Text?, note: Text? = nil) {
        self.page = page
        self.value = value
        self.note = note
    }

    /// The row as a button.
    var body: some View {
        Button {
            navigation.path.append(page)
        } label: {
            SettingsValueRow(
                title: Text(SettingsText.title(of: page.id)), value: value, mark: .chevron, details: note.map { [$0] } ?? [])
        }
        .foregroundStyle(.primary)
        // On the button too, the element Voice Control acts on: with a note, its name stays the
        // title alone. A row without a note keeps the system's input labels.
        .accessibilityInputLabels([Text(SettingsText.title(of: page.id))], isEnabled: note != nil)
        .settingsRow(page.id)
    }
}

/// A Settings row with a choice (Pinch, Dim After): a menu of the choices on the trailing side,
/// its value on the title's first baseline and its mark at the same trailing edge as a page
/// row's chevron (docs/design/release-1.1.md, section 28). The whole row opens the menu; the
/// menu holds a picker, so the choice in use has the system's checkmark. The choices and their
/// words are the setting's own.
///
/// It has the system's button trait and opens the menu with a double tap.
struct SettingsMenuRow<Choice: Hashable>: View {
    /// The row's title.
    let title: Text

    /// The choice in use.
    let selection: Binding<Choice>

    /// The choices, in menu order.
    let choices: [Choice]

    /// A choice's name, as the menu and the row's value show it.
    let name: (Choice) -> Text

    /// The explanation and notes under the title.
    let details: [Text]

    /// The row's stable identifier.
    let id: SettingsID

    /// Creates the row.
    ///
    /// - Parameters:
    ///   - title: The row's title.
    ///   - selection: The choice in use.
    ///   - choices: The choices, in menu order.
    ///   - details: The explanation and notes under the title.
    ///   - id: The row's stable identifier.
    ///   - name: A choice's name.
    init(
        title: Text, selection: Binding<Choice>, choices: [Choice], details: [Text], id: SettingsID,
        name: @escaping (Choice) -> Text
    ) {
        self.title = title
        self.selection = selection
        self.choices = choices
        self.details = details
        self.id = id
        self.name = name
    }

    /// The menu with the row as its label.
    var body: some View {
        Menu {
            Picker(selection: selection) {
                ForEach(choices, id: \.self) { choice in
                    name(choice).tag(choice)
                }
            } label: {
                title
            }
            .pickerStyle(.inline)
        } label: {
            SettingsValueRow(title: title, value: name(selection.wrappedValue), mark: .menu, details: details)
                // A menu's label is sized to its content and centers its lines (iPad, at the
                // largest text sizes): spread it across the row and keep the lines leading, so the
                // mark ends at the chevrons' edge.
                .multilineTextAlignment(.leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .foregroundStyle(.primary)
        .accessibilityInputLabels([title])
        .settingsContainerRow(id)
    }
}
