import NopeCore
import SwiftUI

/// The mark at a Settings row's trailing edge (docs/design/release-1.1.md, section 28; issue
/// #220, section 4).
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

extension View {
    /// The style of every Settings row's mark, from one place (issue #220, finding 3.2): the
    /// footnote size, semibold, in the tertiary color, as the system draws a list's chevron.
    /// The Guide row, About's page rows and the Accessibility page's Shutter Sound row use it
    /// through ``SettingsValueRow``.
    func settingsRowMarkStyle() -> some View {
        font(.footnote.weight(.semibold))
            .foregroundStyle(.tertiary)
    }
}

/// One Settings row with a value: the one alignment rule of every navigation row and choice row
/// (issues #173 and #220; docs/design/release-1.1-final.md, section 4; `BUILD-SPEC.md`, 3.10).
///
/// - The title is at the leading edge. The value and the mark (``SettingsRowMark``) sit on the
///   title's first baseline at the trailing edge, so the mark is centered on the title's first
///   line, not on the row. The value is in the secondary color, never the tint.
/// - The explanation and any note run under the title at the row's full text width, in the
///   footnote size and the secondary color, 4 points apart (``NopeSpace/rowLines``).
/// - Every row's title starts at the same leading edge, and every mark ends at the same trailing
///   edge: the row draws its own mark, so a menu row's mark and a page row's chevron line up.
/// - When the title and the value don't fit side by side (the largest text sizes, long
///   languages, narrow screens), the value moves under the title at the same leading edge; the
///   mark stays on the title's first line. Neither is ever truncated.
/// - When even one word of the title doesn't fit beside the mark ("Accessibility" at the largest
///   size on a 375-point iPhone), the title takes the row's whole width and the mark moves to the
///   trailing edge of the value's line, or of a line of its own. The text may tighten first; a
///   word is broken only when it is wider than the whole row.
///
/// - Disabled (design section 4; issue #142), the title, the value and the mark take the disabled
///   color of a settings row's name (``NopeColor/rowDisabledLabel(isNightMode:increaseContrast:isDark:drawing:)``,
///   through ``NopeRowLabel``), 3:1 or more in normal colors and Night Mode; the explanation and
///   notes keep the secondary color, as in ``ExplainedToggle``. A row that is a button doesn't
///   take the form's fade on top of that (``SettingsRowButtonStyling``).
///
/// VoiceOver reads the row as one element: the title, the value, then the explanation. Voice
/// Control answers to the title alone when there is an explanation.
struct SettingsValueRow: View {
    /// The row's title.
    let title: Text

    /// The title's words, to measure the longest; empty when the title was given as a `Text`,
    /// whose words can't be read.
    let titleWords: [String]

    /// The row's value, or `nil` for a row without one.
    let value: Text?

    /// The mark at the trailing edge.
    let mark: SettingsRowMark

    /// The explanation and notes under the title, in order; empty for none.
    let details: [Text]

    /// Whether VoiceOver reads the value as the element's value, after its label, rather than
    /// as part of the label: as the system's pushed picker did, for the rows that push a page of
    /// choices.
    let readsValueAsValue: Bool

    /// The width of the title's longest word at the current text size, in points; 0 until it has
    /// been measured, or when the words are not known.
    @State private var longestWordWidth: CGFloat = 0

    /// Whether the row is enabled.
    @Environment(\.isEnabled) private var isEnabled

    /// Whether night mode is on.
    @Environment(\.isNightMode) private var isNightMode

    /// Whether Increase Contrast is on.
    @Environment(\.colorSchemeContrast) private var contrast

    /// The light or dark appearance.
    @Environment(\.colorScheme) private var colorScheme

    /// Creates the row with a title whose words are known, so a one-word title wider than its
    /// line moves the mark off its line instead of being broken.
    ///
    /// - Parameters:
    ///   - title: The row's title.
    ///   - value: The row's value, or `nil`.
    ///   - mark: The mark at the trailing edge.
    ///   - details: The explanation and notes under the title.
    ///   - readsValueAsValue: Whether VoiceOver reads the value as the element's value.
    init(
        title: LocalizedStringResource, value: Text?, mark: SettingsRowMark, details: [Text] = [], readsValueAsValue: Bool = false
    ) {
        self.title = Text(title)
        self.titleWords = String(localized: title).split(whereSeparator: \.isWhitespace).map(String.init)
        self.value = value
        self.mark = mark
        self.details = details
        self.readsValueAsValue = readsValueAsValue
    }

    /// Creates the row.
    ///
    /// - Parameters:
    ///   - title: The row's title.
    ///   - value: The row's value, or `nil`.
    ///   - mark: The mark at the trailing edge.
    ///   - details: The explanation and notes under the title.
    ///   - readsValueAsValue: Whether VoiceOver reads the value as the element's value.
    init(title: Text, value: Text?, mark: SettingsRowMark, details: [Text] = [], readsValueAsValue: Bool = false) {
        self.title = title
        self.titleWords = []
        self.value = value
        self.mark = mark
        self.details = details
        self.readsValueAsValue = readsValueAsValue
    }

    /// The color of the title, the value and the mark while the row is disabled, or `nil` while
    /// it is enabled (``NopeRowLabel/color(isEnabled:isNightMode:increaseContrast:isDark:)``).
    private var disabledColor: Color? {
        NopeRowLabel.color(
            isEnabled: isEnabled, isNightMode: isNightMode, increaseContrast: contrast == .increased,
            isDark: colorScheme == .dark)
    }

    /// The value's style: the secondary color, or the disabled color.
    private var valueStyle: AnyShapeStyle {
        disabledColor.map { AnyShapeStyle($0) } ?? AnyShapeStyle(CameraStyle.secondaryText)
    }

    /// The title, in the disabled color while the row is disabled.
    private var styledTitle: some View {
        title.nopeRowLabel()
    }

    /// The title line, then the details.
    var body: some View {
        VStack(alignment: .leading, spacing: NopeSpace.rowLines) {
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
        .background { wordMeasure }
        .accessibilityElement(children: .combine)
        .modifier(SettingsRowAccessibilityValue(value: readsValueAsValue ? value : nil))
        // Voice Control answers to the title alone, not to the longer label with the details.
        .accessibilityInputLabels([title], isEnabled: !details.isEmpty)
    }

    /// The title with the value beside it on its first baseline; the value under it when both
    /// don't fit on one line; or the title alone on its line when a word of it doesn't fit beside
    /// the mark.
    ///
    /// `ViewThatFits` takes the first layout whose ideal width fits. The stacked layout states the
    /// longest word's width as its title's ideal width, so it is taken whenever each word fits
    /// beside the mark, however many lines the title wraps to; the title's own frame keeps that
    /// width, so the text never has to break a word there.
    private var titleAndValue: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: NopeSpace.xs) {
                styledTitle
                    .fixedSize()
                Spacer(minLength: NopeSpace.rowTitleToValue)
                if let value {
                    value
                        .foregroundStyle(valueStyle)
                        .fixedSize()
                        .accessibilityHidden(readsValueAsValue)
                }
                markImage
            }
            VStack(alignment: .leading, spacing: NopeSpace.rowLines) {
                HStack(alignment: .firstTextBaseline, spacing: NopeSpace.xs) {
                    styledTitle
                        .allowsTightening(true)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(minWidth: longestWordWidth, idealWidth: longestWordWidth, maxWidth: .infinity, alignment: .leading)
                    markImage
                }
                stackedValue
            }
            VStack(alignment: .leading, spacing: NopeSpace.rowLines) {
                styledTitle
                    .allowsTightening(true)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(minWidth: 0, idealWidth: 0, maxWidth: .infinity, alignment: .leading)
                HStack(alignment: .firstTextBaseline, spacing: NopeSpace.xs) {
                    stackedValue
                    Spacer(minLength: 0)
                    markImage
                }
            }
        }
    }

    /// The value under the title, wrapping at the row's width. Its ideal width is stated as none,
    /// so a long value never decides between the stacked layouts.
    @ViewBuilder private var stackedValue: some View {
        if let value {
            value
                .foregroundStyle(valueStyle)
                .fixedSize(horizontal: false, vertical: true)
                .frame(minWidth: 0, idealWidth: 0, maxWidth: .infinity, alignment: .leading)
                .accessibilityHidden(readsValueAsValue)
        }
    }

    /// The title's words laid out unseen, each on a line of its own in the title's font: the
    /// stack is as wide as the longest word (``longestWordWidth``), at every text size.
    private var wordMeasure: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(titleWords.indices, id: \.self) { index in
                Text(verbatim: titleWords[index])
                    .fixedSize()
            }
        }
        .fixedSize()
        .hidden()
        .accessibilityHidden(true)
        .onGeometryChange(for: CGFloat.self, of: \.size.width) { width in
            longestWordWidth = width
        }
    }

    /// The mark, drawn as the system draws a list's chevron (``SwiftUICore/View/settingsRowMarkStyle()``).
    /// A symbol carries its own baseline, so on the title's first baseline it is centered on the
    /// title's first line. Disabled, it takes the disabled color in place of the tertiary one.
    @ViewBuilder private var markImage: some View {
        if let systemImage = mark.systemImage {
            if let disabledColor {
                Image(systemName: systemImage)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(disabledColor)
                    .accessibilityHidden(true)
            } else {
                Image(systemName: systemImage)
                    .settingsRowMarkStyle()
                    .accessibilityHidden(true)
            }
        }
    }
}

/// Gives a ``SettingsValueRow`` its value as its VoiceOver value, or nothing.
struct SettingsRowAccessibilityValue: ViewModifier {
    /// The value, or `nil` to leave the element's value as it is.
    let value: Text?

    /// Creates the modifier.
    ///
    /// - Parameter value: The value, or `nil` to leave the element's value as it is.
    init(value: Text?) {
        self.value = value
    }

    /// The content, with the value.
    ///
    /// - Parameter content: The row.
    func body(content: Content) -> some View {
        if let value {
            content.accessibilityValue(value)
        } else {
            content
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
            SettingsValueRow(title: SettingsText.rowTitle(of: page), value: value, mark: .chevron, details: note.map { [$0] } ?? [])
        }
        .foregroundStyle(.primary)
        .modifier(SettingsRowButtonStyling())
        // On the button too, the element Voice Control acts on: with a note, its name stays the
        // title alone. A row whose title another row shows too also answers to a name of its own
        // (``SettingsText/voiceControlNames(of:)``). Any other row without a note keeps the system's
        // input labels.
        .accessibilityInputLabels(
            SettingsText.voiceControlNames(of: page).map { Text($0) },
            isEnabled: note != nil || SettingsText.voiceControlNames(of: page).count > 1)
        .settingsRow(page.id)
    }
}

/// The button style of a Settings row that is a button (``SettingsPageRow``, a page row of
/// ``SettingsChoiceRow``): the form's own while enabled; while disabled ``NopeRowButtonStyle``,
/// because a `Form` draws a disabled button's label faded on top of the color it is given (1.79:1
/// measured on Continue, ``NopeRowActionButton``), and the row draws its own disabled color
/// (``SettingsValueRow``).
struct SettingsRowButtonStyling: ViewModifier {
    /// Whether the row is enabled.
    @Environment(\.isEnabled) private var isEnabled

    /// Creates the modifier.
    init() {}

    /// The button, with the row's style while disabled.
    ///
    /// - Parameter content: The row's button.
    func body(content: Content) -> some View {
        if isEnabled {
            content
        } else {
            content.buttonStyle(NopeRowButtonStyle())
        }
    }
}

/// The words the choice rows share.
enum SettingsChoiceText {
    /// "Opens the choices.": the VoiceOver hint of a row that opens a menu (string 421).
    static let opensChoices = LocalizedStringResource(
        "Opens the choices.", bundle: SettingsText.bundle,
        comment: "Hint of a Settings row that opens a menu of choices.")
}

/// A Settings row with a choice: a ``SettingsValueRow`` that opens a menu of the choices or
/// pushes a page of them (issue #220, section 5; docs/design/release-1.1-final.md, section 4).
/// Every row of the issue's table uses it: Dim After, Pinch, the five Files rows of HEIF and
/// JPEG Copies, Paired with RAW, Photo Size, Interval's Start Delay, and the pickers of the
/// Astro, Bracket and Focus Bracket sheets (issue #240).
///
/// - **Menu** (``init(title:selection:choices:dimmed:details:menuName:)``), for up to about five short
///   choices that need no explanation of their own. The row is drawn as an ordinary view and a
///   clear system menu button covers it as the target (``SettingsMenuButton``), so the row stays
///   drawn while the menu is open, and the menu opens from the value at the trailing edge. Step
///   S1 of the plan tried a clear SwiftUI `Menu` first: the row stayed drawn, but a menu over the
///   whole row opened centered on it, and one over the trailing half alone left the title
///   without a target (iPhone 18 Pro Simulator, iOS 27.2; `SettingsMenuOpenUITests`). So the
///   design's fallback is used. The choice in use has the system's checkmark. The system button
///   is also the row's one accessibility element, with the title, the value and the notes as its
///   label and the hint "Opens the choices." (see ``SettingsMenuButton`` for what is verified).
/// - **Page**
///   (``init(title:selection:choices:details:page:name:)-(LocalizedStringResource,_,_,_,_,_)``),
///   for longer lists, choices with explanations of their own, and rows whose open menu would be
///   drawn bright in Night Mode (the system draws an open menu outside the app's views, where the
///   night filter can't reach it). The row looks the same apart from its mark; the page is ``SettingsChoicePage``.
///
/// The choices are listed in ``choices``' order, in groups set apart by a divider: System
/// Default after the compression levels (issue #241, decision 127).
struct SettingsChoiceRow<Choice: Hashable>: View {
    /// How a page row's page is pushed.
    enum Page {
        /// By the form that holds the row, while the binding is `true`
        /// (``SwiftUICore/View/settingsChoicePage(isPresented:title:selection:choices:name:notes:)``).
        case pushedByForm(isPresented: Binding<Bool>)

        /// By the row itself, with these notes under the choices: for a row in a section that is
        /// shared between forms (the camera's sheets), where the form isn't the row's to change.
        case pushedByRow(notes: [Text])
    }

    /// How the row offers its choices.
    private enum Kind {
        /// A menu on the row, with each choice's name as plain text, as a system menu takes it,
        /// the explanation and notes as resources, for the button's accessibility label, and the
        /// choices that can't be chosen now.
        case menu(name: (Choice) -> String, details: [LocalizedStringResource], dimmed: Set<Choice>)

        /// A pushed page.
        case page(Page)
    }

    /// Whether the row's own page is shown (``Page/pushedByRow(notes:)``).
    @State private var showsOwnPage = false

    /// The row's title.
    let title: Text

    /// The row's title as a resource, whose words ``SettingsValueRow`` measures, or `nil` for a
    /// title given as text (a lens's name).
    let titleResource: LocalizedStringResource?

    /// The choice in use.
    let selection: Binding<Choice>

    /// The choices in the order shown, in groups set apart by a divider.
    let choices: [[Choice]]

    /// A choice's name, as the page and the row's value show it.
    let name: (Choice) -> Text

    /// The explanation and notes under the title.
    let details: [Text]

    /// Whether the row opens a menu or a page.
    private let kind: Kind

    /// Creates a row that opens a menu.
    ///
    /// - Parameters:
    ///   - title: The row's title.
    ///   - selection: The choice in use.
    ///   - choices: The choices in the order shown, in groups set apart by a divider; one group
    ///     for none.
    ///   - dimmed: The choices shown that can't be chosen now; a detail says why. Defaults to none.
    ///   - details: The explanation and notes under the title, as resources: the system button
    ///     that is the row's accessibility element takes its label as plain text.
    ///   - menuName: A choice's name, localized: the menu's item and the row's value.
    init(
        title: LocalizedStringResource, selection: Binding<Choice>, choices: [[Choice]], dimmed: Set<Choice> = [],
        details: [LocalizedStringResource] = [], menuName: @escaping (Choice) -> String
    ) {
        self.title = Text(title)
        self.titleResource = title
        self.selection = selection
        self.choices = choices
        self.details = details.map { Text($0) }
        self.kind = .menu(name: menuName, details: details, dimmed: dimmed)
        self.name = { Text(verbatim: menuName($0)) }
    }

    /// Creates a row that pushes a page of its choices.
    ///
    /// - Parameters:
    ///   - title: The row's title.
    ///   - selection: The choice in use.
    ///   - choices: The choices in the order shown, in groups set apart by a divider.
    ///   - details: The explanation and notes under the title.
    ///   - page: Who pushes the page.
    ///   - name: A choice's name.
    init(
        title: LocalizedStringResource, selection: Binding<Choice>, choices: [[Choice]], details: [Text] = [], page: Page,
        name: @escaping (Choice) -> Text
    ) {
        self.title = Text(title)
        self.titleResource = title
        self.selection = selection
        self.choices = choices
        self.details = details
        self.kind = .page(page)
        self.name = name
    }

    /// Creates a row that pushes a page of its choices, with a title given as text, such as a
    /// lens's name.
    ///
    /// - Parameters:
    ///   - title: The row's title.
    ///   - selection: The choice in use.
    ///   - choices: The choices in the order shown, in groups set apart by a divider.
    ///   - details: The explanation and notes under the title.
    ///   - page: Who pushes the page.
    ///   - name: A choice's name.
    init(
        title: Text, selection: Binding<Choice>, choices: [[Choice]], details: [Text] = [], page: Page,
        name: @escaping (Choice) -> Text
    ) {
        self.title = title
        self.titleResource = nil
        self.selection = selection
        self.choices = choices
        self.details = details
        self.kind = .page(page)
        self.name = name
    }

    /// The row, with its menu or as the button that pushes its page.
    var body: some View {
        switch kind {
        case .menu(let menuName, let detailResources, let dimmed): menuRow(menuName, details: detailResources, dimmed: dimmed)
        case .page(.pushedByForm(let isPresented)): pageRow(isPresented)
        case .page(.pushedByRow(let notes)):
            pageRow($showsOwnPage)
                .navigationDestination(isPresented: $showsOwnPage) {
                    SettingsChoicePage(title: title, selection: selection, choices: choices, name: name, notes: notes)
                        .nightBarBack()
                }
        }
    }

    /// The drawn row under a clear system menu button that covers it (``SettingsMenuButton``).
    /// The drawn row is hidden from assistive technologies; the button is the row's element.
    ///
    /// - Parameters:
    ///   - menuName: A choice's name in the menu.
    ///   - details: The explanation and notes, for the button's label.
    ///   - dimmed: The choices that can't be chosen now.
    private func menuRow(
        _ menuName: @escaping (Choice) -> String, details: [LocalizedStringResource], dimmed: Set<Choice>
    ) -> some View {
        drawnRow(mark: .menu)
            .accessibilityHidden(true)
            .overlay {
                SettingsMenuButton(
                    selection: selection, choices: choices, dimmed: dimmed, name: menuName,
                    accessibility: titleResource.map { title in
                        SettingsMenuButton<Choice>.Accessibility(
                            title: String(localized: title), details: details.map { String(localized: $0) },
                            hint: String(localized: SettingsChoiceText.opensChoices))
                    })
            }
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The row as a button that pushes its page.
    ///
    /// - Parameter isPresented: Whether the page is shown.
    private func pageRow(_ isPresented: Binding<Bool>) -> some View {
        Button {
            isPresented.wrappedValue = true
        } label: {
            drawnRow(mark: .chevron)
        }
        .foregroundStyle(.primary)
        .modifier(SettingsRowButtonStyling())
        .accessibilityInputLabels([title], isEnabled: !details.isEmpty)
    }

    /// The row as drawn.
    ///
    /// - Parameter mark: The mark at the trailing edge; a page row's value is read as its value.
    private func drawnRow(mark: SettingsRowMark) -> some View {
        Group {
            if let titleResource {
                SettingsValueRow(
                    title: titleResource, value: name(selection.wrappedValue), mark: mark, details: details,
                    readsValueAsValue: mark == .chevron)
            } else {
                SettingsValueRow(
                    title: title, value: name(selection.wrappedValue), mark: mark, details: details, readsValueAsValue: mark == .chevron)
            }
        }
        .foregroundStyle(.primary)
            // Leading lines at every size, as in a menu's label at the largest text sizes.
        .multilineTextAlignment(.leading)
    }
}

/// A group of choices with a checkmark on the one in use (issue #220, finding 3.1): an inline
/// picker that always hides its label, so the label is never drawn as a first row that looks
/// like a choice. A heading, where one is wanted, is the section's header. Used by When Sharing,
/// Fast Shutter, Grid Style, HEIF and JPEG Look, Ask First and ``SettingsChoicePage``.
struct SettingsChoiceGroup<Choice: Hashable, Label: View>: View {
    /// The group's name, for VoiceOver and Voice Control only.
    let title: Text

    /// The choice in use.
    let selection: Binding<Choice>

    /// The choices, in the order shown.
    let choices: [Choice]

    /// A choice's row.
    let label: (Choice) -> Label

    /// Creates the group.
    ///
    /// - Parameters:
    ///   - title: The group's name, never drawn.
    ///   - selection: The choice in use.
    ///   - choices: The choices, in the order shown.
    ///   - label: A choice's row.
    init(title: Text, selection: Binding<Choice>, choices: [Choice], @ViewBuilder label: @escaping (Choice) -> Label) {
        self.title = title
        self.selection = selection
        self.choices = choices
        self.label = label
    }

    /// The inline picker, its label hidden.
    var body: some View {
        Picker(selection: selection) {
            ForEach(choices, id: \.self) { choice in
                label(choice).tag(choice)
            }
        } label: {
            title
        }
        .pickerStyle(.inline)
        .labelsHidden()
    }
}

/// The page a ``SettingsChoiceRow`` pushes: its choices in ``SettingsChoiceGroup``s, one section
/// per group, then its notes as rows of their own so they follow Dynamic Type. Choosing goes back
/// to the row, as the system's pushed picker did.
struct SettingsChoicePage<Choice: Hashable>: View {
    /// The page's title: the row's title.
    let title: Text

    /// The choice in use.
    let selection: Binding<Choice>

    /// The choices in the order shown, in groups.
    let choices: [[Choice]]

    /// A choice's name.
    let name: (Choice) -> Text

    /// The notes under the choices.
    let notes: [Text]

    /// Goes back to the row.
    @Environment(\.dismiss) private var dismiss

    /// Creates the page.
    ///
    /// - Parameters:
    ///   - title: The page's title: the row's title.
    ///   - selection: The choice in use.
    ///   - choices: The choices in the order shown, in groups.
    ///   - name: A choice's name.
    ///   - notes: The notes under the choices.
    init(title: Text, selection: Binding<Choice>, choices: [[Choice]], name: @escaping (Choice) -> Text, notes: [Text]) {
        self.title = title
        self.selection = selection
        self.choices = choices
        self.name = name
        self.notes = notes
    }

    /// The form.
    var body: some View {
        NopeForm {
            ForEach(choices.indices, id: \.self) { group in
                Section {
                    SettingsChoiceGroup(
                        title: title,
                        selection: Binding(
                            get: { selection.wrappedValue },
                            set: { choice in
                                selection.wrappedValue = choice
                                dismiss()
                            }),
                        choices: choices[group]
                    ) { choice in
                        name(choice)
                    }
                }
            }
            if !notes.isEmpty {
                Section {
                    ForEach(notes.indices, id: \.self) { index in
                        notes[index]
                            .font(.footnote)
                            .foregroundStyle(CameraStyle.secondaryText)
                    }
                }
            }
        }
        .navigationTitle(title)
    }
}

extension View {
    /// Pushes a ``SettingsChoicePage`` while `isPresented` is `true`. Put it on the form that holds
    /// the ``SettingsChoiceRow``, not on the row: a navigation destination inside a lazy list may
    /// be dropped when its row scrolls away.
    ///
    /// - Parameters:
    ///   - isPresented: Whether the page is shown; the row sets it.
    ///   - title: The row's title.
    ///   - selection: The choice in use.
    ///   - choices: The choices in the order shown, in groups.
    ///   - name: A choice's name.
    ///   - notes: The notes under the choices.
    func settingsChoicePage<Choice: Hashable>(
        isPresented: Binding<Bool>, title: LocalizedStringResource, selection: Binding<Choice>, choices: [[Choice]],
        name: @escaping (Choice) -> Text, notes: [Text] = []
    ) -> some View {
        navigationDestination(isPresented: isPresented) {
            SettingsChoicePage(title: Text(title), selection: selection, choices: choices, name: name, notes: notes)
                .nightBarBack()
        }
    }
}

/// The target of a menu row: a clear system button over the whole drawn row that opens the
/// row's menu from the value at the trailing edge (docs/design/release-1.1-final.md, section 4,
/// the fallback of step S1). The button has no title or image, so the system has nothing of the
/// row to lift into the open menu, and the row stays drawn.
///
/// The button is also the row's one accessibility element, so assistive technologies act on the
/// same control a touch does: its label is the title, the value and the notes, in the order
/// drawn; its hint is "Opens the choices." (string 421); Voice Control answers to the title; and
/// while the row is disabled it has the not-enabled trait. A system button whose menu is its
/// primary action presents that menu when it is activated, which is how VoiceOver, Voice Control,
/// Switch Control and Full Keyboard Access act on a button.
///
/// Verified by the UI tests (iPhone 18 Pro Simulator, iOS 27.2; `SettingsMenuOpenUITests`): the
/// row holds this one button, with that label, and a tap on it opens the menu. Not verified
/// there, and in the device check instead (docs/TESTING.md, handed to integration): that
/// VoiceOver's double tap and Voice Control's "Tap" with the title open the menu, since a UI
/// test can't activate an element the way an assistive technology does; and that VoiceOver
/// skips the drawn row, since the UI tests' tree also lists elements hidden from VoiceOver.
struct SettingsMenuButton<Choice: Hashable>: UIViewRepresentable {
    /// What assistive technologies are told about the row.
    struct Accessibility {
        /// The row's title, also its Voice Control name.
        let title: String

        /// The explanation and notes, in order.
        let details: [String]

        /// The hint: "Opens the choices.".
        let hint: String

        /// Creates the description.
        ///
        /// - Parameters:
        ///   - title: The row's title, also its Voice Control name.
        ///   - details: The explanation and notes, in order.
        ///   - hint: The hint.
        init(title: String, details: [String], hint: String) {
            self.title = title
            self.details = details
            self.hint = hint
        }
    }

    /// The choice in use.
    let selection: Binding<Choice>

    /// The choices in the order shown, in groups set apart by a divider.
    let choices: [[Choice]]

    /// The choices the menu shows dimmed.
    let dimmed: Set<Choice>

    /// A choice's name in the menu.
    let name: (Choice) -> String

    /// What assistive technologies are told, or `nil` to leave the button hidden from them.
    let accessibility: Accessibility?

    /// Creates the button.
    ///
    /// - Parameters:
    ///   - selection: The choice in use.
    ///   - choices: The choices in the order shown, in groups set apart by a divider.
    ///   - dimmed: The choices the menu shows dimmed. Defaults to none.
    ///   - name: A choice's name in the menu.
    ///   - accessibility: What assistive technologies are told, or `nil` to leave the button
    ///     hidden from them.
    init(
        selection: Binding<Choice>, choices: [[Choice]], dimmed: Set<Choice> = [], name: @escaping (Choice) -> String,
        accessibility: Accessibility?
    ) {
        self.selection = selection
        self.choices = choices
        self.dimmed = dimmed
        self.name = name
        self.accessibility = accessibility
    }

    /// Makes the button.
    ///
    /// - Parameter context: The representable's context.
    /// - Returns: The button.
    func makeUIView(context: Context) -> TrailingMenuButton {
        let button = TrailingMenuButton(type: .custom)
        button.showsMenuAsPrimaryAction = true
        button.menu = menu()
        describe(button)
        return button
    }

    /// Gives the button the current choices and the choice in use.
    ///
    /// - Parameters:
    ///   - button: The button.
    ///   - context: The representable's context.
    func updateUIView(_ button: TrailingMenuButton, context: Context) {
        button.menu = menu()
        button.isEnabled = context.environment.isEnabled
        button.isRightToLeft = context.environment.layoutDirection == .rightToLeft
        describe(button)
    }

    /// Makes the button the row's accessibility element, with the row's words, or hides it.
    ///
    /// - Parameter button: The button.
    private func describe(_ button: TrailingMenuButton) {
        guard let accessibility else {
            button.isAccessibilityElement = false
            button.accessibilityElementsHidden = true
            return
        }
        button.isAccessibilityElement = true
        button.accessibilityElementsHidden = false
        button.accessibilityLabel = ([accessibility.title, name(selection.wrappedValue)] + accessibility.details)
            .joined(separator: ", ")
        button.accessibilityHint = accessibility.hint
        button.accessibilityUserInputLabels = [accessibility.title]
    }

    /// The menu: one inline group per group of choices, which the system sets apart with a
    /// divider, and the system's checkmark on the choice in use.
    func menu() -> UIMenu {
        let selected = selection.wrappedValue
        let groups = choices.map { group in
            UIMenu(
                options: .displayInline,
                children: group.map { choice in
                    UIAction(
                        title: name(choice), attributes: dimmed.contains(choice) ? .disabled : [],
                        state: choice == selected ? .on : .off
                    ) { _ in
                        selection.wrappedValue = choice
                    }
                })
        }
        return UIMenu(children: groups)
    }

    /// The system button, with its menu attached at the row's trailing edge rather than at its
    /// middle.
    final class TrailingMenuButton: UIButton {
        /// Whether the row is laid out right to left, so its trailing edge is on the left.
        var isRightToLeft = false

        /// The point the menu attaches to: the trailing edge of the row's first line, where the
        /// value and the mark are.
        ///
        /// - Parameter configuration: The menu's configuration.
        /// - Returns: The point, in the button's coordinates.
        override func menuAttachmentPoint(for configuration: UIContextMenuConfiguration) -> CGPoint {
            // About one 44-point line down: the first line of a row that wraps.
            CGPoint(x: isRightToLeft ? bounds.minX : bounds.maxX, y: bounds.minY + min(bounds.height, NopeSize.minTarget) / 2)
        }
    }
}
