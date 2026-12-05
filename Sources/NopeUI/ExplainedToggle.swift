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
/// While the row is disabled its name takes the disabled color (``View/nopeRowLabel()``); the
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
