import NopeCore
import SwiftUI

/// A Settings switch with a long explanation (``SettingLabel``).
///
/// At the standard text sizes the explanation is part of the switch's label, as in every other
/// switch row. At the accessibility sizes the switch takes a large share of the row's width, and
/// a long explanation beside it became a very narrow, very tall column: the Live Activity row was
/// about 1,146 points tall at the largest size, more than the screen, and pushed the rows below
/// it far down. There the explanation goes below the switch, across the row's full width, and
/// the two are combined into one accessibility element, so VoiceOver still reads the name and
/// the explanation as the switch, as at the standard sizes.
///
/// While the row is disabled its name takes the disabled color (``SwiftUICore/View/nopeRowLabel(enabledStyle:)``); the
/// explanation keeps the secondary color, because it is the reason and is not itself
/// unavailable (issue #142; release-1.1.md, 18.1).
struct ExplainedToggle: View {
    /// Whether the setting is on.
    let isOn: Binding<Bool>

    /// The setting's name, also the switch's Voice Control name.
    let title: Text

    /// What the setting does.
    let explanation: Text

    /// The current text size.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Creates the row.
    ///
    /// - Parameters:
    ///   - isOn: Whether the setting is on.
    ///   - title: The setting's name.
    ///   - explanation: What the setting does.
    init(isOn: Binding<Bool>, title: Text, explanation: Text) {
        self.isOn = isOn
        self.title = title
        self.explanation = explanation
    }

    /// The switch, with the explanation in its label or below it.
    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: NopeSpace.xs) {
                Toggle(isOn: isOn) { title.nopeRowLabel() }
                explanation
                    .font(.footnote)
                    .foregroundStyle(CameraStyle.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
            // The name and the explanation, stated: on iOS 26 the combined element took the
            // switch's name alone and left the explanation out (its label was "Live Activity" in
            // `testLiveActivitySwitchAtTheLargestTextSize`, iPhone 17 Pro Simulator, iOS 26.5);
            // iOS 27 combines the two in this order by itself.
            .accessibilityLabel { _ in
                title
                explanation
            }
        } else {
            Toggle(isOn: isOn) {
                // The explanation sets its own secondary color, so only the name takes the
                // disabled color.
                SettingLabel(title: title, explanation: explanation)
                    .nopeRowLabel()
            }
        }
    }
}

/// The one layout of a switch row in a settings page or sheet (issue #261;
/// docs/design/release-1.1-final.md, section 33): the switch at the row's trailing edge,
/// centered on the first line of its label's title, as a value row's value and mark are (issue
/// #220). The system centers its switch on the whole label, so a long explanation under the
/// title moved the switch down: on Settings' root Sign Each File's switch sat lower than Mirror
/// Front Camera's.
///
/// ``NopeForm`` and ``NopeList`` apply it, so every switch of every settings page and sheet
/// follows it (decision 146 (a)). The switch is the toggle style under this one: the system's
/// switch with its label hidden, or the drawn one of ``NightModeSwitchStyle`` in night mode and
/// in a theme, with an empty label. The row is one accessibility element, the switch with the
/// same label (the label beside it is hidden), so VoiceOver, Voice Control and Full Keyboard
/// Access meet the same switch as before.
///
/// At the accessibility sizes the row keeps its structure and centers the switch on the whole
/// label, where the system puts it (design section 33: unchanged there); ``ExplainedToggle``
/// stacks its explanation under the switch there, so the switch is on its title's line. A switch
/// whose label is hidden is drawn by the style under this one, placed by its own view.
struct NopeSwitchRowStyle: ToggleStyle {
    /// Creates the style. It holds no state.
    init() {}

    /// The row: the label, and the switch on its first line.
    ///
    /// - Parameter configuration: The toggle's label and state.
    func makeBody(configuration: Configuration) -> some View {
        NopeSwitchRow(configuration: configuration)
    }

    /// Whether the switch is centered on the label's first line, or on the whole label as the
    /// system centers it: at the accessibility sizes (design section 33, unchanged there) and for
    /// a toggle whose label is hidden.
    ///
    /// - Parameters:
    ///   - labelsHidden: Whether the toggle's label is hidden.
    ///   - isAccessibilitySize: Whether the text size is one of the accessibility sizes.
    /// - Returns: `true` for the switch on the label's first line.
    static func placesSwitchOnFirstLine(labelsHidden: Bool, isAccessibilitySize: Bool) -> Bool {
        !labelsHidden && !isAccessibilitySize
    }

    /// Where the switch's center goes, in points below the top of its label: the center of the
    /// label's first line.
    ///
    /// - Parameters:
    ///   - lineHeight: The height of one line of the label's text, or `nil` before it is
    ///     measured.
    ///   - labelHeight: The label's height.
    /// - Returns: Half a line, or half the label (the system's place) before a line is measured
    ///   or when the label is shorter than a line.
    nonisolated static func switchCenter(lineHeight: CGFloat?, labelHeight: CGFloat) -> CGFloat {
        guard let lineHeight, lineHeight > 0 else { return labelHeight / 2 }
        return min(lineHeight, labelHeight) / 2
    }
}

/// The system switch's size as the app's rows last measured it, kept while the app runs. A row
/// that shows the switch the app draws (``NightModeSwitch``) keeps the room of the system's
/// switch, so a row opened in Night Mode or in a theme needs the size without having shown the
/// system's switch itself. `nil` until a row has measured one.
@MainActor
enum MeasuredSystemSwitch {
    /// The size, in points, or `nil`.
    static var last: CGSize?
}

extension VerticalAlignment {
    /// The center of a switch row's first line (``NopeSwitchRowStyle``).
    private enum NopeSwitchLine: AlignmentID {
        /// A view's center, for a view that doesn't set the alignment.
        ///
        /// - Parameter context: The view's dimensions.
        /// - Returns: The view's vertical center.
        static func defaultValue(in context: ViewDimensions) -> CGFloat {
            context[VerticalAlignment.center]
        }
    }

    /// The center of a switch row's first line, which the switch's center is put on
    /// (``NopeSwitchRowStyle``).
    static let nopeSwitchLine = VerticalAlignment(NopeSwitchLine.self)
}

extension EnvironmentValues {
    /// The words of a switch row's label, for a label with a word as long as "Compensation":
    /// ``NopeSwitchRow`` puts the switch under it where that word doesn't fit beside the switch. None by
    /// default, because a toggle's style can't read its label.
    @Entry var switchRowWords: [String] = []
}

/// The drawing of ``NopeSwitchRowStyle``.
struct NopeSwitchRow: View {
    /// The toggle's label and state.
    let configuration: ToggleStyleConfiguration

    /// Whether the toggle's label is hidden (`labelsHidden()`).
    @Environment(\.labelsVisibility) private var labelsVisibility

    /// The current text size.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Whether night mode is on.
    @Environment(\.isNightMode) private var isNightMode

    /// The height of one line of the label's text in the label's font, measured.
    @State private var lineHeight: CGFloat?

    /// The system switch's size, measured by this row, or `nil` before it is. Only the system's
    /// switch is measured: the drawn one keeps the same room.
    @State private var measuredSwitchSize: CGSize?

    /// The label's words, or none when they aren't known.
    @Environment(\.switchRowWords) private var words

    /// The width of the label's longest word, in points; 0 before it is measured.
    @State private var longestWordWidth: CGFloat = 0

    /// The row's width, in points; 0 before it is measured.
    @State private var rowWidth: CGFloat = 0

    /// The system switch's frame on iOS 27, measured (iPhone 18 Pro Max Simulator, iOS 27.2):
    /// the switch's size until it is measured.
    static let systemSwitchSize = CGSize(width: 63, height: 28)

    /// The room a row keeps for its switch, the same for the system's switch and for the one
    /// the app draws, so a label beside it is as wide, breaks its lines at the same words and
    /// makes its row as tall in the normal look, in Night Mode and in every theme. Switching
    /// between them changes the switch and the colors, and moves nothing.
    ///
    /// Until 1.3.0 build 27 the room was each switch's own: 63 points wide beside the drawn
    /// switch and 71 beside the system's, and at least 31 or 28 points high, so texts broke
    /// differently and rows changed height when Night Mode was switched ("Keep Night Mode After
    /// Astro" took three lines in the normal look and two in Night Mode on an iPhone, build 26).
    /// The drawn switch, 3 points taller than the system's, reaches that much into its row's
    /// inset, as it did in the rows with swipe buttons.
    ///
    /// - Parameters:
    ///   - measured: The system switch's size this row measured, or `nil`.
    ///   - remembered: The size another row measured (``MeasuredSystemSwitch``), or `nil`.
    /// - Returns: The system switch's size: this row's, else the remembered one, else
    ///   ``systemSwitchSize``.
    static func switchRoom(measured: CGSize?, remembered: CGSize?) -> CGSize {
        measured ?? remembered ?? systemSwitchSize
    }

    /// The width a row's label leaves free at its trailing end, in points: the switch's room
    /// and the system's 8 points before it, whichever switch is drawn.
    ///
    /// - Parameter switchWidth: The width of the switch's room, in points.
    /// - Returns: The width kept free.
    static func trailingRoom(switchWidth: CGFloat) -> CGFloat {
        switchWidth + NopeSpace.xs
    }

    /// Whether the switch goes under the label: a word of the label is wider than the room beside the
    /// switch, and would be broken there. Only at the accessibility text sizes, and only in a row whose
    /// words are known (``SwiftUICore/EnvironmentValues/switchRowWords``).
    ///
    /// - Parameters:
    ///   - longestWord: The width of the label's longest word, in points; 0 when it isn't known.
    ///   - rowWidth: The row's width, in points; 0 before it is measured.
    ///   - switchWidth: The width of the switch's room, in points.
    ///   - isAccessibilitySize: Whether the text size is one of the accessibility sizes.
    /// - Returns: Whether the switch goes under the label.
    static func putsSwitchBelow(longestWord: CGFloat, rowWidth: CGFloat, switchWidth: CGFloat, isAccessibilitySize: Bool) -> Bool {
        isAccessibilitySize && rowWidth > 0 && longestWord > rowWidth - trailingRoom(switchWidth: switchWidth)
    }

    /// Whether this row's switch goes under its label.
    private var isStacked: Bool {
        Self.putsSwitchBelow(
            longestWord: longestWordWidth, rowWidth: rowWidth, switchWidth: switchSize.width,
            isAccessibilitySize: dynamicTypeSize.isAccessibilitySize)
    }

    /// The room this row keeps for its switch (``switchRoom(measured:remembered:)``).
    private var switchSize: CGSize {
        Self.switchRoom(measured: measuredSwitchSize, remembered: MeasuredSystemSwitch.last)
    }

    /// Creates the row.
    ///
    /// - Parameter configuration: The toggle's label and state.
    init(configuration: ToggleStyleConfiguration) {
        self.configuration = configuration
    }

    /// The label with the switch on its first line, or centered on the label at the
    /// accessibility sizes; a toggle with its label hidden as the style under this one draws it.
    /// One structure at every text size: a row that changed structure as the size crossed into
    /// the accessibility sizes lost its place in the accessibility audit's size changes.
    var body: some View {
        if labelsVisibility != .hidden {
            let lineHeight =
                NopeSwitchRowStyle.placesSwitchOnFirstLine(
                    labelsHidden: false, isAccessibilitySize: dynamicTypeSize.isAccessibilitySize)
                ? self.lineHeight : nil
            // The label keeps the system's width in every look: the system switch's width and
            // the system's 8 points before it (``switchRoom(measured:remembered:)``). It is at
            // least as tall as the system's switch, centered there as in the system's row, and
            // the switch lies over its trailing end, so the switch never makes the row taller
            // than the system's: centered on a first line shorter than itself, and the drawn
            // switch always, it reaches a few points above the label, into the row's inset (a
            // view stacked right above a switch row would be overlapped by as much; none is).
            label
                .alignmentGuide(.nopeSwitchLine) { dimensions in
                    NopeSwitchRowStyle.switchCenter(lineHeight: lineHeight, labelHeight: dimensions.height)
                }
                .padding(.trailing, isStacked ? 0 : Self.trailingRoom(switchWidth: switchSize.width))
                .padding(.bottom, isStacked ? switchSize.height + NopeSpace.xs : 0)
                .frame(minHeight: switchSize.height, alignment: .leading)
                .onGeometryChange(for: CGFloat.self, of: \.size.width) { rowWidth = $0 }
                .overlay(alignment: Alignment(horizontal: .trailing, vertical: isStacked ? .bottom : .nopeSwitchLine)) {
                    switchControl
                        .alignmentGuide(.nopeSwitchLine) { dimensions in dimensions[VerticalAlignment.center] }
                }
                .background { rowTarget }
                .modifier(SwitchRowElement(isDrawnSwitch: isDrawnSwitch, configuration: configuration))
        } else {
            Toggle(configuration)
        }
    }

    /// The switch alone: the system's, drawn by the style under this one with its label hidden,
    /// or night mode's and a theme's (``NightModeSwitchStyle``) with no label. The drawn switch
    /// draws its label even when hidden, and at the switch's width that label runs far below the
    /// row, so it gets none. It is given the room of the system's switch, with its track at the
    /// trailing end, so its row is laid out as with the system's switch. Only the system's
    /// switch is measured, and remembered for the rows that open with the drawn one.
    @ViewBuilder private var switchControl: some View {
        if isDrawnSwitch {
            Toggle(isOn: configuration.$isOn) { EmptyView() }
                .toggleStyle(NightModeSwitchStyle())
                .frame(
                    width: Self.trailingRoom(switchWidth: switchSize.width), height: switchSize.height,
                    alignment: .trailing)
        } else {
            Toggle(configuration).labelsHidden().fixedSize()
                .onGeometryChange(for: CGSize.self, of: \.size) { size in
                    measuredSwitchSize = size
                    MeasuredSystemSwitch.last = size
                }
        }
    }

    /// Whether the switch is drawn by the app (``NightModeSwitch``): in night mode and in a theme
    /// other than Standard.
    private var isDrawnSwitch: Bool {
        NightModeSwitch.colors(isNightMode: isNightMode, theme: NopeThemeState.drawn.theme) != nil
    }

    /// The label at the row's leading edge, with one line of text measured behind it. A tap on
    /// it turns the switch, so the whole row is the switch's target (design section 33, "Touch
    /// target: the whole row"), as the drawn switch's row was (``NightModeSwitch``). It is not
    /// an accessibility element of its own: the switch carries the same label.
    private var label: some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            configuration.label
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(alignment: .topLeading) { lineMeasure }
                .background(alignment: .topLeading) { wordMeasure }
                // With the system's switch the label's colors are the caller's, as in the
                // system's row; the drawn switch's row draws its name in the disabled color
                // itself, as NightModeSwitch does.
                .modifier(DrawnSwitchRowLabel(isDrawnSwitch: isDrawnSwitch))
                .contentShape(.rect)
        }
        // Not `.plain`, which fades a disabled button: the disabled colors replace that.
        .buttonStyle(SwitchRowLabelButtonStyle())
        .accessibilityHidden(true)
    }

    /// The rest of the row, behind the label and the switch: above and below the switch, where
    /// the system's switch stood when it was centered on the whole label, a tap turns the switch
    /// too. Not an accessibility element.
    private var rowTarget: some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            Color.clear.contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityHidden(true)
    }

    /// The label's words, unseen, each on a line of its own in the label's font: as wide as the longest
    /// (``longestWordWidth``).
    private var wordMeasure: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(words.indices, id: \.self) { Text(verbatim: words[$0]).fixedSize() }
        }
        .fixedSize()
        .hidden()
        .accessibilityHidden(true)
        .onGeometryChange(for: CGFloat.self, of: \.size.width) { longestWordWidth = $0 }
    }

    /// One line of text in the label's font, unseen: its height is ``lineHeight``.
    private var lineMeasure: some View {
        Text(verbatim: "X")
            .fixedSize()
            .hidden()
            .accessibilityHidden(true)
            .onGeometryChange(for: CGFloat.self, of: \.size.height) { height in
                lineHeight = height
            }
    }
}

/// The button style of a switch row's label (``NopeSwitchRow``) and of the switch the app draws
/// (``NightModeSwitch``): the label as it is, pressed or not. The system's switch rows don't fade
/// while pressed, so these don't either; the switch's own animation shows the change. A disabled
/// label keeps the caller's colors, as with ``NopeRowButtonStyle``, which fades a pressed label
/// and is kept for rows that act.
struct SwitchRowLabelButtonStyle: ButtonStyle {
    /// Creates the style. It holds no state.
    init() {}

    /// The label, unchanged.
    ///
    /// - Parameter configuration: The button's label and press state.
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
    }
}

/// The accessibility element of a switch row (``NopeSwitchRow``), the same as before the row's
/// layout changed. With the system's switch, the row is that switch, named by its label (the label
/// beside it is hidden), so VoiceOver, Voice Control and the UI tests meet the system switch and
/// its own element inside it; an `accessibilityRepresentation` there gave the inner switch an
/// empty frame. With the switch the app draws, the row is the system switch the drawn one stands
/// for, as ``NightModeSwitch``'s row was; combining the drawn switch's own representation gave
/// the row a frame far taller than the row.
private struct SwitchRowElement: ViewModifier {
    /// Whether the switch is drawn by the app.
    let isDrawnSwitch: Bool

    /// The toggle's label and state.
    let configuration: ToggleStyleConfiguration

    /// The row as one switch element.
    ///
    /// - Parameter content: The row.
    func body(content: Content) -> some View {
        if isDrawnSwitch {
            // NightModeSwitch's own element, as its row had before: the system switch's style
            // here put a second switch, with an empty frame, inside the row's element.
            content.accessibilityRepresentation {
                Toggle(isOn: configuration.$isOn) { configuration.label }
                    .toggleStyle(NightModeSwitchStyle())
            }
        } else {
            content.accessibilityElement(children: .combine)
        }
    }
}

/// The name of a switch row in the disabled color while disabled, only where the switch is drawn
/// by the app (``NopeSwitchRow``), as ``NightModeSwitch`` draws its row.
private struct DrawnSwitchRowLabel: ViewModifier {
    /// Whether the switch is drawn by the app.
    let isDrawnSwitch: Bool

    /// The label, with ``NopeRowLabel`` where the switch is drawn by the app.
    ///
    /// - Parameter content: The label.
    func body(content: Content) -> some View {
        if isDrawnSwitch {
            content.nopeRowLabel()
        } else {
            content
        }
    }
}

/// The name of a row in a settings page or sheet that the system draws (a `Toggle`, `Picker` or
/// `Button` in a `Form`), in the disabled color while the row is disabled (issue #142;
/// release-1.1.md, 18.1, "Each kind of control, disabled"). The row, the system's switch, its
/// menu arrows and chevron keep the system's drawing; only the name, and a symbol the app draws
/// in the row such as a format's checkmark, change. Enabled, the name keeps the color it
/// inherits, or the style it is given.
struct NopeRowLabel: ViewModifier {
    /// The style while the row is enabled, or `nil` to keep the inherited one.
    let enabledStyle: AnyShapeStyle?

    /// Whether the row is enabled.
    @Environment(\.isEnabled) private var isEnabled

    /// Whether night mode is on.
    @Environment(\.isNightMode) private var isNightMode

    /// Whether Increase Contrast is on.
    @Environment(\.colorSchemeContrast) private var contrast

    /// The light or dark appearance.
    @Environment(\.colorScheme) private var colorScheme

    /// Creates the modifier.
    ///
    /// - Parameter enabledStyle: The style while the row is enabled, or `nil` to keep the
    ///   inherited one.
    init(enabledStyle: AnyShapeStyle? = nil) {
        self.enabledStyle = enabledStyle
    }

    /// The color of a disabled row's name, or `nil` while the row is enabled.
    ///
    /// - Parameters:
    ///   - isEnabled: Whether the row is enabled.
    ///   - isNightMode: Whether night mode is on.
    ///   - increaseContrast: Whether Increase Contrast is on.
    ///   - isDark: Whether the dark appearance is drawn.
    /// - Returns: ``NopeColor/rowDisabledLabel(isNightMode:increaseContrast:isDark:drawing:)``
    ///   when disabled.
    static func color(isEnabled: Bool, isNightMode: Bool, increaseContrast: Bool, isDark: Bool) -> Color? {
        isEnabled
            ? nil
            : NopeColor.rowDisabledLabel(isNightMode: isNightMode, increaseContrast: increaseContrast, isDark: isDark)
    }

    /// The name, in the disabled color while the row is disabled.
    ///
    /// - Parameter content: The row's name.
    func body(content: Content) -> some View {
        if let color = Self.color(
            isEnabled: isEnabled, isNightMode: isNightMode, increaseContrast: contrast == .increased,
            isDark: colorScheme == .dark)
        {
            content.foregroundStyle(color)
        } else if let enabledStyle {
            content.foregroundStyle(enabledStyle)
        } else {
            content
        }
    }
}

/// A row that is a button in a settings page or sheet and can be disabled, such as Start in
/// the Interval sheet or Continue in the share step.
///
/// While it can be used it is the form's own button, unchanged. While it can't, its name takes
/// the disabled color (issue #142) with ``NopeRowButtonStyle``: a `Form` draws a disabled
/// button's name faded on top of whatever color it is given (Continue measured 1.79:1 on its
/// row on the iPhone 18 Pro Simulator, iOS 27.2, with the disabled color set and the form's own
/// button style), so the disabled row doesn't use the form's style.
struct NopeRowActionButton<Label: View>: View {
    /// Whether the row can be used.
    private let isEnabled: Bool

    /// What the row does.
    private let action: () -> Void

    /// The row's name.
    private let label: Label

    /// Creates the row.
    ///
    /// - Parameters:
    ///   - isEnabled: Whether the row can be used.
    ///   - action: What the row does.
    ///   - label: The row's name.
    init(isEnabled: Bool, action: @escaping () -> Void, @ViewBuilder label: () -> Label) {
        self.isEnabled = isEnabled
        self.action = action
        self.label = label()
    }

    /// The form's button while enabled; the name in the disabled color, not faded, otherwise.
    var body: some View {
        if isEnabled {
            Button(action: action) { label }
        } else {
            Button(action: action) {
                label
                    .nopeRowLabel()
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(NopeRowButtonStyle())
            .disabled(true)
        }
    }
}

extension View {
    /// Draws this settings row's name in the disabled color while the row is disabled
    /// (``NopeRowLabel``). Put it on the name only: a text inside it that sets its own color,
    /// such as an explanation in the secondary color, keeps that color.
    ///
    /// - Parameter enabledStyle: The style while the row is enabled, such as `.tint` for a
    ///   checkmark, or `nil` to keep the inherited one.
    /// - Returns: The view.
    func nopeRowLabel(enabledStyle: AnyShapeStyle? = nil) -> some View {
        modifier(NopeRowLabel(enabledStyle: enabledStyle))
    }
}
