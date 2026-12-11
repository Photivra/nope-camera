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
/// title moved the switch down: on Settings' root Sign Each Photo's switch sat lower than Mirror
/// Front Camera's.
///
/// ``NopeForm`` and ``NopeList`` apply it, so every switch of every settings page and sheet
/// follows it (decision 146 (a)). The switch is the toggle style under this one: the system's
/// switch, or the drawn one of ``NightModeSwitchStyle`` in night mode and in a theme, with its
/// label hidden. The row keeps one accessibility element, the system's switch with the same
/// label (`accessibilityRepresentation`), so VoiceOver, Voice Control and Full Keyboard Access
/// meet the same switch as before.
///
/// Unchanged: a switch whose label is hidden (it is placed by its own view), and every switch at
/// the accessibility sizes, where ``ExplainedToggle`` stacks its explanation under the switch and
/// the switch is already on its title's line (design section 33).
struct NopeSwitchRowStyle: ToggleStyle {
    /// Creates the style. It holds no state.
    init() {}

    /// The row: the label, and the switch on its first line.
    ///
    /// - Parameter configuration: The toggle's label and state.
    func makeBody(configuration: Configuration) -> some View {
        NopeSwitchRow(configuration: configuration)
    }

    /// Whether a switch takes this layout, or is drawn by the style under this one as before.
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

extension VerticalAlignment {
    /// The center of a switch row's first line (``NopeSwitchRowStyle``).
    private enum NopeSwitchLine: AlignmentID {
        static func defaultValue(in context: ViewDimensions) -> CGFloat {
            context[VerticalAlignment.center]
        }
    }

    /// The center of a switch row's first line, which the switch's center is put on
    /// (``NopeSwitchRowStyle``).
    static let nopeSwitchLine = VerticalAlignment(NopeSwitchLine.self)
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

    /// Creates the row.
    ///
    /// - Parameter configuration: The toggle's label and state.
    init(configuration: ToggleStyleConfiguration) {
        self.configuration = configuration
    }

    /// The label with the switch on its first line, or the toggle as the style under this one
    /// draws it.
    var body: some View {
        if NopeSwitchRowStyle.placesSwitchOnFirstLine(
            labelsHidden: labelsVisibility == .hidden, isAccessibilitySize: dynamicTypeSize.isAccessibilitySize)
        {
            let lineHeight = lineHeight
            HStack(alignment: .nopeSwitchLine, spacing: NopeSpace.s) {
                label
                    .alignmentGuide(.nopeSwitchLine) { dimensions in
                        NopeSwitchRowStyle.switchCenter(lineHeight: lineHeight, labelHeight: dimensions.height)
                    }
                // The style under this one draws the switch alone: the system's, or night
                // mode's and a theme's (NightModeSwitchStyle).
                Toggle(configuration)
                    .labelsHidden()
                    .fixedSize()
                    .alignmentGuide(.nopeSwitchLine) { dimensions in dimensions[VerticalAlignment.center] }
            }
            .accessibilityRepresentation {
                Toggle(isOn: configuration.$isOn) { configuration.label }
                    .toggleStyle(.switch)
            }
        } else {
            Toggle(configuration)
        }
    }

    /// The label at the row's leading edge, with one line of text measured behind it. In night
    /// mode and in a theme, where the switch is drawn by the app, a tap on the label turns the
    /// switch, as a tap anywhere on the drawn switch's row did (``NightModeSwitch``).
    @ViewBuilder private var label: some View {
        let measured = configuration.label
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(alignment: .topLeading) { lineMeasure }
        if NightModeSwitch.colors(isNightMode: isNightMode, theme: NopeThemeState.drawn.theme) != nil {
            Button {
                configuration.isOn.toggle()
            } label: {
                measured
                    .nopeRowLabel()
                    .contentShape(.rect)
            }
            .buttonStyle(NopeRowButtonStyle())
        } else {
            measured
        }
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
