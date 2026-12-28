import SwiftUI

/// The app's own search field, drawn in Night Mode in place of the system's
/// (`docs/design/night-search-field.md`; issues #88 and #98).
///
/// iOS draws the system search field as gray glass outside the app's views, where night mode's
/// red filter (``NightModeStyle``) can't reach it. This field is a plain text field inside the
/// app's views, so the filter covers it like every other row: a capsule at least
/// ``NopeSize/minTarget`` high, black, with a 1-point outline in the outline red at rest and a
/// 2-point outline in the full red and the cursor while it has focus. It draws in white and
/// grays, which the filter shows as reds; place it under ``NightModeStyle``.
///
/// It holds no search logic: it edits a text binding, and the screen that shows it decides what
/// the text finds. Outside Night Mode a screen keeps the system field (``NightSearchable``).
///
/// - Clear Text, a red disc with a black cross, shows while there is text; it empties the field
///   and keeps the keyboard.
/// - Cancel shows while the field has focus or holds text, beside the field, or under it at
///   accessibility text sizes; it empties the field and closes the keyboard. Escape on a
///   hardware keyboard and the VoiceOver escape gesture do the same.
/// - Return (the key reads Search) closes the keyboard and keeps the text.
/// - Autocorrection, suggestions and capitalization are off, so the system keyboard's bar,
///   which isn't red, holds less (decision 6). The keyboard itself is the system's dark one.
struct NightSearchField: View {
    /// The search text.
    @Binding var text: String

    /// The placeholder, "Search".
    let prompt: Text

    /// The field's VoiceOver and Voice Control name, such as "Search Settings".
    let accessibilityName: Text

    /// Whether the field has focus.
    @FocusState private var isFocused: Bool

    /// The text size: Cancel goes under the field at accessibility sizes.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Whether Increase Contrast is on: the outline at rest is the full red too.
    @Environment(\.colorSchemeContrast) private var contrast

    /// Creates the field.
    ///
    /// - Parameters:
    ///   - text: The search text.
    ///   - prompt: The placeholder.
    ///   - accessibilityName: The field's VoiceOver and Voice Control name.
    init(text: Binding<String>, prompt: Text, accessibilityName: Text) {
        _text = text
        self.prompt = prompt
        self.accessibilityName = accessibilityName
    }

    /// The space under the capsule, in points.
    static let spaceBelow: CGFloat = NopeSpace.xs

    /// The field's height at the standard text sizes, in points: the capsule and the space under
    /// it. ``NightSearchable`` keeps this much room above the list until the field is measured.
    ///
    /// The capsule starts where the system field does. That place is read from two screenshots
    /// of one iPhone, build 26 of 1.3.0, with and without Night Mode: the system field's top was
    /// the red field's top less the 8 points this field then kept above itself, and both were as
    /// high. It is an estimate to within a point, not a measurement; the room the system keeps
    /// under its field was not read. `testNightModeMovesNothingAtTheTopOfSettings` measures both
    /// on the Simulator.
    static let standardHeight: CGFloat = NopeSize.minTarget + spaceBelow

    /// Whether Cancel shows: while searching.
    private var showsCancel: Bool {
        isFocused || !text.isEmpty
    }

    /// The field with Cancel beside or under it.
    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .trailing, spacing: NopeSpace.xs) {
                    field
                    if showsCancel { cancelButton }
                }
            } else {
                HStack(spacing: NopeSpace.s) {
                    field
                    if showsCancel { cancelButton }
                }
            }
        }
        .animation(NopeMotion.fade, value: showsCancel)
        .animation(NopeMotion.fade, value: text.isEmpty)
        .padding(.horizontal, NopeSpace.m)
        // No space above it: the system field it stands for starts at the navigation bar's lower
        // edge, so the field keeps its place when Night Mode is switched (see ``standardHeight``).
        .padding(.bottom, Self.spaceBelow)
        // Black behind it and up under the navigation bar, so rows don't show through while the
        // list scrolls under it.
        .background(NopeColor.nightBackground)
        .onKeyPress(.escape) {
            guard showsCancel else { return .ignored }
            cancel()
            return .handled
        }
    }

    /// The capsule: the magnifying glass, the text and Clear Text.
    private var field: some View {
        HStack(spacing: NopeSpace.xs) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(NopeColor.label)
                .accessibilityHidden(true)
            TextField(text: $text, prompt: prompt.foregroundStyle(NopeColor.label)) {
                accessibilityName
            }
            .focused($isFocused)
            .foregroundStyle(NopeColor.label)
            .submitLabel(.search)
            .onSubmit { isFocused = false }
            .autocorrectionDisabled()
            .textInputAutocapitalization(.never)
            .accessibilityLabel(accessibilityName)
            .accessibilityInputLabels([prompt, accessibilityName])
            .accessibilityAddTraits(.isSearchField)
            .accessibilityAction(.escape) { cancel() }
            .accessibilityIdentifier("nightSearchField")
            if !text.isEmpty {
                clearButton
                    .transition(.opacity)
            }
        }
        .font(.body)
        .padding(.leading, NopeSpace.m)
        .padding(.trailing, text.isEmpty ? NopeSpace.m : 0)
        .frame(maxWidth: .infinity, minHeight: NopeSize.minTarget)
        .background(NopeColor.nightBackground, in: Capsule())
        .overlay {
            // Inward, so the focus outline moves nothing.
            Capsule()
                .strokeBorder(outlineColor, lineWidth: isFocused ? NopeSize.focusOutline : NopeSize.outline)
        }
        .contentShape(Capsule())
        .onTapGesture { isFocused = true }
    }

    /// The outline: the full red (white before the filter) with focus or Increase Contrast,
    /// otherwise the outline red.
    private var outlineColor: Color {
        isFocused || contrast == .increased ? NopeColor.label : NopeColor.nightOutlineUnderMultiply
    }

    /// Clear Text: empties the field, and keeps the focus and the keyboard.
    private var clearButton: some View {
        Button {
            text = ""
            // The field keeps the focus, so the keyboard stays: set again after the tap, which
            // can end editing as the button goes away with the text.
            isFocused = true
            Task { @MainActor in isFocused = true }
        } label: {
            // A black cross on a disc in the full red.
            Image(systemName: "xmark.circle.fill")
                .symbolRenderingMode(.palette)
                .foregroundStyle(NopeColor.selectedLabel, NopeColor.label)
                .frame(minWidth: NopeSize.minTarget, minHeight: NopeSize.minTarget)
                .contentShape(.rect)
        }
        .buttonStyle(NightSearchButtonStyle())
        .accessibilityLabel(Text("Clear text", bundle: .module, comment: "VoiceOver and Voice Control name of the button in the Night Mode search field that empties it. Use the name iOS gives the same button in its search fields (issue #88)."))
        .accessibilityIdentifier("nightSearchField.clear")
    }

    /// Cancel: empties the field and closes the keyboard.
    private var cancelButton: some View {
        Button(action: cancel) {
            Text("Cancel", bundle: .module, comment: "Button beside the Night Mode search field: ends the search and closes the keyboard. Use the word iOS shows beside its own search fields (issue #88).")
                .font(.body)
                .foregroundStyle(NopeColor.label)
                .frame(minHeight: NopeSize.minTarget)
                .contentShape(.rect)
        }
        .buttonStyle(NightSearchButtonStyle())
        .accessibilityIdentifier("nightSearchField.cancel")
        .transition(.opacity)
    }

    /// Ends the search.
    private func cancel() {
        text = ""
        isFocused = false
    }
}

/// The press state of Clear Text and Cancel: 70% opacity, as every custom button
/// (``NopeMotion/pressedOpacity``).
struct NightSearchButtonStyle: ButtonStyle {
    /// Creates the style. It holds no state.
    init() {}

    /// The label, dimmed while pressed.
    ///
    /// - Parameter configuration: The button's label and state.
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? NopeMotion.pressedOpacity : 1)
    }
}

/// A screen's search: the system field (`searchable`) outside Night Mode, and
/// ``NightSearchField`` under the navigation bar in it (issues #88 and #98). The text is the
/// same binding in both, so switching Night Mode keeps the search; the keyboard closes, because
/// the field that had focus goes away.
///
/// The screen's list is one view in both modes, so switching Night Mode while the screen shows
/// changes the field and the colors and nothing else: the list is not built again, and it keeps
/// its scroll position and its rows' state. Until 1.3.0 build 27 the list was the content of
/// `searchable` outside Night Mode and of a stack under the red field in it, two different views
/// to SwiftUI: every switch built the whole list again, at its top, and all its rows moved.
///
/// - The system field is attached to a view of no size beside the list, not to the list, so
///   taking it away takes nothing else with it.
/// - The red field lies over the top of the list, in an overlay, and the list keeps as much room
///   above its rows as the field is high (`safeAreaPadding`), as it does for the system field in
///   the navigation bar. The list's own frame is the same in both modes. The field is not in a
///   safe area inset of the list: there it was built again when the results replaced the list at
///   the first letter, and the keyboard closed.
///
/// Not run yet (written without a Mac): that `searchable` on the view beside the list puts the
/// field in the navigation bar as it did on the list, and that the scroll view keeps its rows in
/// place while the room above them passes from the system field to the red one.
/// `NightModeLayoutUITests` checks both.
struct NightSearchable: ViewModifier {
    /// The search text.
    @Binding var text: String

    /// The night field's VoiceOver and Voice Control name.
    let accessibilityName: Text

    /// The system field's placement.
    let placement: SearchFieldPlacement

    /// The system field's placeholder, or `nil` for the system's own.
    let systemPrompt: Text?

    /// Whether night mode is on.
    @Environment(\.isNightMode) private var isNightMode

    /// The red field's height, measured: the room the list keeps above its rows in Night Mode.
    @State private var nightFieldHeight = NightSearchField.standardHeight

    /// "Search": the night field's placeholder, and its name where the page's system field has
    /// no name of its own (Every Tag).
    static var prompt: Text {
        Text("Search", bundle: .module, comment: "Placeholder of the Night Mode search field, and its VoiceOver name on the Every Tag page. Use the word iOS shows in its own search fields (issues #88 and #98).")
    }

    /// Creates the modifier.
    ///
    /// - Parameters:
    ///   - text: The search text.
    ///   - accessibilityName: The night field's VoiceOver and Voice Control name.
    ///   - placement: The system field's placement.
    ///   - systemPrompt: The system field's placeholder, or `nil` for the system's own.
    init(text: Binding<String>, accessibilityName: Text, placement: SearchFieldPlacement, systemPrompt: Text? = nil) {
        _text = text
        self.accessibilityName = accessibilityName
        self.placement = placement
        self.systemPrompt = systemPrompt
    }

    /// The room the list keeps above its rows for the red field, in points.
    ///
    /// - Parameters:
    ///   - isNightMode: Whether night mode is on.
    ///   - fieldHeight: The red field's height, in points.
    /// - Returns: The field's height in Night Mode, and none outside it, where the navigation
    ///   bar holds the system field.
    nonisolated static func roomAboveList(isNightMode: Bool, fieldHeight: CGFloat) -> CGFloat {
        isNightMode ? max(fieldHeight, 0) : 0
    }

    /// The content with the field for the mode.
    ///
    /// - Parameter content: The screen's list.
    func body(content: Content) -> some View {
        // A stack, so the list and the results that replace it are one view to the overlay: the
        // red field is not built again when one takes the other's place.
        ZStack {
            if !isNightMode {
                // The system field's host: no size, nothing to see or to read.
                Color.clear
                    .frame(width: 0, height: 0)
                    .accessibilityHidden(true)
                    .searchable(text: $text, placement: placement, prompt: systemPrompt)
            }
            content
                // Dragging the results closes the keyboard, as with the system field.
                .scrollDismissesKeyboard(isNightMode ? .interactively : .automatic)
                .safeAreaPadding(.top, Self.roomAboveList(isNightMode: isNightMode, fieldHeight: nightFieldHeight))
        }
        .overlay(alignment: .top) {
            if isNightMode {
                NightSearchField(text: $text, prompt: Self.prompt, accessibilityName: accessibilityName)
                    .onGeometryChange(for: CGFloat.self, of: \.size.height) { height in
                        nightFieldHeight = height
                    }
            }
        }
        // The field takes the other's place at once: nothing slides or fades into place.
        .transaction(value: isNightMode) { $0.disablesAnimations = true }
    }
}

extension View {
    /// Search with the system field, or with the red ``NightSearchField`` in Night Mode
    /// (``NightSearchable``).
    ///
    /// - Parameters:
    ///   - text: The search text.
    ///   - accessibilityName: The night field's VoiceOver and Voice Control name.
    ///   - placement: The system field's placement; automatic by default.
    ///   - systemPrompt: The system field's placeholder, or `nil` for the system's own.
    func nightSearchable(
        text: Binding<String>, accessibilityName: Text, placement: SearchFieldPlacement = .automatic,
        systemPrompt: Text? = nil
    ) -> some View {
        modifier(
            NightSearchable(
                text: text, accessibilityName: accessibilityName, placement: placement, systemPrompt: systemPrompt))
    }
}
