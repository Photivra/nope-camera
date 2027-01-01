import NopeCore
import SwiftUI

/// The camera screen's colors and backings, one meaning each (issue #68, "Colors").
///
/// - Teal marks a verified fact only, such as the seal on a single-frame RAW.
/// - Amber marks a warning only, always with a symbol and words.
/// - A filled white capsule with bold text marks the selected item.
///
/// There is no yellow. Every state also has a symbol or words, so nothing depends on color
/// alone (AGENTS.md, "Vision settings"). In night mode both teal and amber become the night
/// red (``NightStyle``); the symbols and words still tell them apart.
///
/// The values come from the design tokens (`DesignTokens.swift`, docs/design/tokens.md); sizes
/// and spacing are ``NopeRadius``, ``NopeSize`` and ``NopeSpace``.
enum CameraStyle {
    /// A verified fact, such as the seal on a single-frame RAW: ``NopeColor/fact``, shown as the
    /// night red in night mode.
    static var fact: CameraColor { CameraColor(NopeColor.fact) }

    /// A warning: something that changes what the photo is, or a failure. ``NopeColor/warning``,
    /// shown as the night red in night mode.
    static var warning: CameraColor { CameraColor(NopeColor.warning) }

    /// Secondary text, such as an explanation under a setting: the system's secondary color,
    /// and in night mode the full night red, because a dimmer red falls below 4.5:1 contrast.
    static var secondaryText: SecondaryText { SecondaryText() }

    /// The words of a warning that stand beside its symbol on the page, such as the live aids
    /// panel's note: amber with Standard, as in 1.0.0; the theme's text color in any other
    /// theme, where the symbol carries the warning on its filled square (``WarningMark``;
    /// docs/design/release-1.1.md, 13.11). Night red in night mode. Read in a body, so a theme
    /// change draws it again.
    static var warningWords: CameraColor {
        CameraColor(NopeColor.isStandardTheme ? NopeColor.warning : NopeColor.label)
    }
}

/// A warning symbol as each theme draws it (Appearance, issue #138; docs/design/release-1.1.md,
/// 13.11): with Standard, and in night mode (which draws Standard), amber (``CameraStyle/warning``)
/// exactly as 1.0.0. In any other theme amber on the theme's background can't be relied on (on
/// orange, pink or white), so the symbol is black (``NopeColor/markInk``) on a small rounded
/// square of ``NopeColor/warningFill``, the symbol's size plus ``NopeSpace/xxs`` on each side
/// with a 4 pt corner. Inside a shape already filled as a warning (``WarningFilled``) the symbol
/// is black with no square of its own. The fixed colors read the same on any background, custom
/// ones included.
///
/// A place that drew `.foregroundStyle(CameraStyle.warning)` on a symbol draws `.warningMark()`
/// instead: one line each.
///
/// **Three severities (issue #221; docs/design/release-1.1-final.md, 3.2; decision 92).** The
/// same rules draw each ``NoticeSeverity``'s mark: a warning as above; a failure in
/// ``NopeColor/destructive`` with Standard and on a square of ``NopeColor/stopFill`` in another
/// theme; information in the text color in every theme, with no square, because nothing went
/// wrong and the text color already holds its contrast on the theme's background. With Increase
/// Contrast a square gets a 1-point outline in ``NopeColor/label``. In night mode all three are
/// the night red and their shapes tell them apart. Notices draw their marks with ``NoticeMark``.
struct WarningMark: ViewModifier {
    /// Whether the symbol is a warning; `false` draws it in `otherwise`.
    let isWarning: Bool

    /// The symbol's style when it isn't a warning, and an information mark's style.
    let otherwise: AnyShapeStyle?

    /// The severity whose mark this is: ``NoticeSeverity/warning`` for every warning symbol.
    let severity: NoticeSeverity

    /// Whether the symbol is inside a shape filled as a warning.
    @Environment(\.isInWarningFill) private var isInWarningFill

    /// Whether Increase Contrast is on, for the square's outline.
    @Environment(\.colorSchemeContrast) private var contrast

    /// Whether the gallery draws Increase Contrast's look here.
    @Environment(\.drawsIncreasedContrast) private var drawsIncreasedContrast

    /// The corner of the square behind the symbol: 4 pt (13.11).
    static let squareCorner: CGFloat = 4

    /// Creates the modifier.
    ///
    /// - Parameters:
    ///   - isWarning: Whether the symbol is a warning.
    ///   - otherwise: The symbol's style when it isn't one, and an information mark's style.
    ///     `nil` keeps the inherited foreground style.
    ///   - severity: The severity whose mark this is. Defaults to a warning.
    init(isWarning: Bool = true, otherwise: AnyShapeStyle? = nil, severity: NoticeSeverity = .warning) {
        self.isWarning = isWarning
        self.otherwise = otherwise
        self.severity = severity
    }

    /// The symbol in its severity's look for the theme drawn now.
    ///
    /// - Parameter content: The symbol.
    func body(content: Content) -> some View {
        if !isWarning || severity.markFill == nil {
            content.foregroundStyle(otherwise ?? AnyShapeStyle(.foreground))
        } else if isInWarningFill {
            content.foregroundStyle(NopeColor.markInk)
        } else if NopeColor.isStandardTheme {
            content.foregroundStyle(CameraColor(severity.color))
        } else {
            let square = RoundedRectangle(cornerRadius: Self.squareCorner)
            content
                .foregroundStyle(NopeColor.markInk)
                .padding(NopeSpace.xxs)
                .background(severity.markFill ?? NopeColor.warningFill, in: square)
                .overlay {
                    if NoticeContrast.isIncreased(contrast, drawsIncreased: drawsIncreasedContrast) {
                        square.strokeBorder(NopeColor.label, lineWidth: NopeSize.outline)
                    }
                }
        }
    }
}

/// A warning with its own shape as each theme draws it (docs/design/release-1.1.md, 13.11): the
/// warning chip, the format status's Processed marker. With Standard, and in night mode, the
/// look the place gives (`standard`), as 1.0.0. In any other theme the shape is filled with
/// ``NopeColor/warningFill``, its words and symbol are black (``NopeColor/markInk``) and its
/// outline is the theme's text color, 1.5 pt (``NopeSize/warningOutline``).
struct WarningFilled<S: InsettableShape>: ViewModifier {
    /// The shape.
    let shape: S

    /// The look with Standard and in night mode, and whenever ``isWarning`` is `false`.
    let standard: NopeControlAppearance

    /// Whether the content is a warning now; `false` keeps ``standard`` in every theme.
    let isWarning: Bool

    /// Creates the modifier.
    ///
    /// - Parameters:
    ///   - shape: The shape.
    ///   - standard: The look with Standard and in night mode.
    ///   - isWarning: Whether the content is a warning now.
    init(shape: S, standard: NopeControlAppearance, isWarning: Bool = true) {
        self.shape = shape
        self.standard = standard
        self.isWarning = isWarning
    }

    /// The content in its shape.
    ///
    /// - Parameter content: The content.
    func body(content: Content) -> some View {
        let isFilled = isWarning && !NopeColor.isStandardTheme
        let appearance = isFilled ? NopeControlAppearance.warningFilled : standard
        content
            .foregroundStyle(appearance.label)
            .environment(\.isInWarningFill, isFilled)
            .modifier(NopeControlBackground(appearance: appearance, shape: shape))
    }
}

extension NopeControlAppearance {
    /// A warning drawn as a filled mark in a theme other than Standard (13.11): the warning fill,
    /// black words and symbol, and a 1.5 pt outline in the theme's text color.
    static var warningFilled: NopeControlAppearance {
        NopeControlAppearance(
            fill: .color(NopeColor.warningFill), label: NopeColor.markInk, secondaryLabel: NopeColor.markInk,
            outline: NopeColor.label, outlineWidth: NopeSize.warningOutline)
    }

    /// A destructive button (Stop, Delete) drawn as a filled mark in a theme other than Standard
    /// (13.11): the Stop fill, a black label, and a 1.5 pt outline in the theme's text color.
    static var stopFilled: NopeControlAppearance {
        NopeControlAppearance(
            fill: .color(NopeColor.stopFill), label: NopeColor.markInk, secondaryLabel: NopeColor.markInk,
            outline: NopeColor.label, outlineWidth: NopeSize.warningOutline)
    }
}

extension View {
    /// Draws a warning symbol as the theme needs: amber with Standard and in night mode, black on
    /// a small amber square in any other theme (``WarningMark``).
    func warningMark() -> some View {
        modifier(WarningMark())
    }

    /// Draws a symbol as a warning when `isWarning`, and in `otherwise` when it isn't
    /// (``WarningMark``), for a symbol whose meaning changes, such as a summary row's.
    ///
    /// - Parameters:
    ///   - isWarning: Whether the symbol is a warning.
    ///   - otherwise: Its style when it isn't.
    func warningMark(when isWarning: Bool, otherwise: AnyShapeStyle) -> some View {
        modifier(WarningMark(isWarning: isWarning, otherwise: otherwise))
    }

    /// Draws a warning's own shape as the theme needs: `standard` with Standard and in night
    /// mode, filled with the warning fill in any other theme (``WarningFilled``).
    ///
    /// - Parameters:
    ///   - shape: The shape.
    ///   - standard: The look with Standard and in night mode, and while it isn't a warning.
    ///   - isWarning: Whether the content is a warning now. Defaults to `true`.
    func warningFilled<S: InsettableShape>(
        in shape: S, standard: NopeControlAppearance, when isWarning: Bool = true
    ) -> some View {
        modifier(WarningFilled(shape: shape, standard: standard, isWarning: isWarning))
    }
}

extension EnvironmentValues {
    /// Whether Settings and the format details open as popovers where the window has room: `true`
    /// where the app runs on iPad, for which ``SystemBarsModifier`` reads it too. `false` by
    /// default, so on iPhone they are sheets on every display. The unfolded iPhone Duo has iPad's
    /// regular width, and there Settings' popover showed only a strip at the screen's lower edge
    /// (iPhone Duo Simulator, iOS 27.2). The app and the Lock Screen camera set it, because this
    /// module doesn't read the kind of device.
    @Entry public var offersPopovers = false

    /// Whether the view is presented in a popover (Settings and the format details on iPad), set
    /// by ``AdaptivePresentation``.
    @Entry var isPresentedInPopover = false
}

/// Presents content as a popover in a regular-width window on iPad and as a sheet otherwise
/// (iPhone, unfolded too), as issue #68 asks ("popovers instead of sheets" on iPad). On iPhone it
/// is a real sheet rather than a popover adapted to one: in the adapted form the accessibility
/// audit reported form headers and footers as not following Dynamic Type.
///
/// With `prefersSheet` (night mode) it is a sheet on iPad too: the iPad popover is translucent
/// glass whatever its presentation background, so the picture and the system's colors showed
/// through night mode's red on black. The style is chosen when the content opens and kept
/// while it is open, so turning night mode off inside it, rotating, resizing or folding doesn't
/// close it. With `switchesToSheet` (Settings), turning night mode on inside an open popover
/// moves the content to the sheet at once (owner decision of 2026-11-17, issue #74): the content
/// keeps its place when its state lives outside it (`SettingsNavigation`).
struct AdaptivePresentation<Presented: View>: ViewModifier {
    /// How the content is shown.
    enum Style {
        /// A popover (iPad).
        case popover
        /// A sheet.
        case sheet
    }

    /// Whether the content is shown.
    @Binding var isPresented: Bool

    /// Whether a sheet is wanted in a regular-width window too.
    let prefersSheet: Bool

    /// Whether an open popover becomes the sheet when `prefersSheet` turns on.
    let switchesToSheet: Bool

    /// The presented content.
    let presented: () -> Presented

    /// The window's horizontal size class.
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    /// Whether popovers are offered: on iPad (``SwiftUICore/EnvironmentValues/offersPopovers``).
    @Environment(\.offersPopovers) private var offersPopovers

    /// The style chosen when the content opened, or `nil` while it is closed.
    @State private var openStyle: Style?

    /// Creates the modifier.
    ///
    /// - Parameters:
    ///   - isPresented: Whether the content is shown.
    ///   - prefersSheet: Whether a sheet is wanted in a regular-width window too.
    ///   - switchesToSheet: Whether an open popover becomes the sheet when `prefersSheet` turns on.
    ///   - presented: The presented content.
    init(
        isPresented: Binding<Bool>, prefersSheet: Bool, switchesToSheet: Bool = false,
        presented: @escaping () -> Presented
    ) {
        _isPresented = isPresented
        self.prefersSheet = prefersSheet
        self.switchesToSheet = switchesToSheet
        self.presented = presented
    }

    /// The style for the current window and preference.
    private var currentStyle: Style {
        Self.style(isRegularWidth: horizontalSizeClass == .regular, offersPopovers: offersPopovers, prefersSheet: prefersSheet)
    }

    /// The style for a window and a preference.
    ///
    /// - Parameters:
    ///   - isRegularWidth: Whether the window's width class is regular.
    ///   - offersPopovers: Whether popovers are offered, on iPad.
    ///   - prefersSheet: Whether a sheet is wanted in a regular-width window too.
    /// - Returns: A popover only where all three allow it.
    static func style(isRegularWidth: Bool, offersPopovers: Bool, prefersSheet: Bool) -> Style {
        isRegularWidth && offersPopovers && !prefersSheet ? .popover : .sheet
    }

    /// Attaches the popover and the sheet; only the chosen one is ever shown.
    ///
    /// - Parameter content: The presenting view.
    func body(content: Content) -> some View {
        content
            .popover(isPresented: shown(as: .popover)) { presented().drawsSkin(false).environment(\.isPresentedInPopover, true) }
            .sheet(isPresented: shown(as: .sheet)) { presented().drawsSkin(false) }
            .onChange(of: isPresented, initial: true) { _, isOpen in openStyle = isOpen ? currentStyle : nil }
            .onChange(of: prefersSheet) { _, wantsSheet in
                guard switchesToSheet, wantsSheet, isPresented, openStyle == .popover else { return }
                openStyle = .sheet
            }
    }

    /// Whether the content is shown in the style.
    ///
    /// - Parameter style: A style.
    /// - Returns: A binding that is `true` while the content is shown in that style.
    private func shown(as style: Style) -> Binding<Bool> {
        Binding {
            isPresented && (openStyle ?? currentStyle) == style
        } set: { isOpen in
            // Only the style in use closes the content: the popover the switch to the sheet
            // dismisses must not close it.
            if !isOpen, (openStyle ?? currentStyle) == style { isPresented = false }
        }
    }
}

extension View {
    /// Presents content as a popover on iPad and as a sheet on iPhone, or as a sheet on both
    /// with `prefersSheet`.
    ///
    /// - Parameters:
    ///   - isPresented: Whether the content is shown.
    ///   - prefersSheet: Whether a sheet is wanted on iPad too, as in night mode.
    ///   - switchesToSheet: Whether an open popover becomes the sheet when `prefersSheet` turns on.
    ///   - content: The presented content.
    func adaptivePresentation<Presented: View>(
        isPresented: Binding<Bool>, prefersSheet: Bool = false, switchesToSheet: Bool = false,
        @ViewBuilder content: @escaping () -> Presented
    ) -> some View {
        modifier(
            AdaptivePresentation(
                isPresented: isPresented, prefersSheet: prefersSheet, switchesToSheet: switchesToSheet, presented: content))
    }
}

extension View {
    /// Turns off the soft fade iOS 26 and later draw where scrolling content meets the screen's
    /// edges, so text scrolled under the status bar keeps its contrast (the iPad audit reported
    /// faded text at the top of the scrolling camera layout).
    func hardScrollEdges() -> some View {
        scrollEdgeEffectStyle(.hard, for: .all)
    }

    /// Ends scrolling content at the top of its room in Night Mode. The system draws a backing for
    /// scrolled content only under its own status bar, which Night Mode hides, so the content ran
    /// through Night Mode's own time and battery (``NightStatusIndicator``).
    func endsBelowNightStatus() -> some View {
        modifier(EndsBelowNightStatus())
    }
}

/// Cuts what is above a view's top edge while Night Mode is on (``SwiftUICore/View/endsBelowNightStatus()``).
/// One shape for both states, so a change of Night Mode keeps the scroll position.
private struct EndsBelowNightStatus: ViewModifier {
    /// Whether night mode is on.
    @Environment(\.isNightMode) private var isNightMode

    /// The content, cut at its top edge in Night Mode.
    ///
    /// - Parameter content: The scrolling content.
    func body(content: Content) -> some View {
        content.clipShape(BelowTopEdge(isCut: isNightMode))
    }
}

/// Everything around a view, or only what is below its top edge.
struct BelowTopEdge: Shape {
    /// Whether what is above the top edge is left out.
    let isCut: Bool

    /// Creates the shape.
    ///
    /// - Parameter isCut: Whether what is above the top edge is left out.
    init(isCut: Bool) {
        self.isCut = isCut
    }

    /// The shape: further out than any screen on the sides that aren't cut.
    ///
    /// - Parameter rect: The view's bounds.
    /// - Returns: The path.
    nonisolated func path(in rect: CGRect) -> Path {
        let around = rect.insetBy(dx: -10_000, dy: -10_000)
        guard isCut else { return Path(around) }
        return Path(CGRect(x: around.minX, y: rect.minY, width: around.width, height: around.maxY - rect.minY))
    }
}

/// A camera color that becomes night mode's red (issue #61): teal and amber have too little red
/// to show after ``NightModeStyle`` keeps only the red channel, so in night mode they resolve
/// to white, which turns into the full night red.
struct CameraColor: ShapeStyle {
    /// The color outside night mode.
    let color: Color

    /// Creates a camera color.
    ///
    /// - Parameter color: The color outside night mode.
    init(_ color: Color) {
        self.color = color
    }

    /// The color for the environment: white in night mode (shown as red), otherwise ``color``.
    ///
    /// - Parameter environment: The view's environment.
    func resolve(in environment: EnvironmentValues) -> Color {
        environment.isNightMode ? NopeColor.nightInk : color
    }
}

/// Night mode's look (issue #61): red on black, with no white, blue or yellow light, to keep
/// eyes used to the dark.
///
/// ``NightModeStyle`` multiplies everything the app draws by pure red, so white becomes red,
/// grays become darker reds and black stays black. Pure sRGB red on black has a contrast of
/// 5.25:1 (WCAG 2.2 relative luminance 0.2126), above the 4.5:1 text minimum, so every text
/// style is drawn at the full red: secondary and tertiary text are drawn like primary text,
/// because a dimmer red would fall below 4.5:1.
///
/// The app never changes the screen's brightness; people dim it with the device's own controls.
enum NightStyle {
    /// The one color of night mode: pure sRGB red.
    static var red: Color { NopeColor.night }

    /// The tint of system controls in night mode, before the multiply: white, shown as the full
    /// night red. Tinted text and icons (a back button, a picker's checkmark, a button in a list)
    /// need it: a mid gray showed as about `#800000`, under 2:1 against black and the dark red
    /// rows, below WCAG 2.2's 3:1 for icons (1.4.11) and 4.5:1 for text (1.4.3).
    static var controlTint: Color { NopeColor.nightInk }

    /// The tint of a switch's track and a slider's filled track in night mode, before the
    /// multiply: a dark gray, shown as a dark red, so the knob or thumb (white, shown as the full
    /// red) stands out from the track by at least 3:1 (WCAG 2.2, 1.4.11). Applied by
    /// ``NightModeSwitchStyle`` and `nightModeTrackTint()`.
    static var trackTint: Color { NopeColor.nightTrackUnderMultiply }
}

/// The switch in night mode: on is a filled track with a dark knob, off is an outlined track
/// with a red knob (`docs/design/BUILD-SPEC.md`, 3.10, "Night mode"), so on and off differ by
/// more than the knob's side, as the 0.3.0 night-mode finding asked. In a theme other than
/// Standard it is drawn the same way in the theme's colors (owner's decision, issue #138): on is
/// a track in the text color with a knob in the background color, off is an outlined track with
/// a knob in the text color. With Standard outside night mode it is the system's switch,
/// unchanged. ``NightModeStyle`` applies it; a toggle with its own style
/// keeps that style.
struct NightModeSwitchStyle: ToggleStyle {
    /// Creates the style. It holds no state.
    init() {}

    /// The toggle: ``NightModeSwitch``, which draws the system's switch with Standard outside
    /// night mode.
    ///
    /// - Parameter configuration: The toggle's label and state.
    func makeBody(configuration: Configuration) -> some View {
        NightModeSwitch(configuration: configuration)
    }
}

/// The drawing of ``NightModeSwitchStyle``. Night mode multiplies everything by pure red
/// (``NightModeStyle``), so it draws in white and grays: white shows as the full night red.
/// It is a button that VoiceOver, Voice Control and Switch Control see as the system switch
/// (`accessibilityRepresentation`).
struct NightModeSwitch: View {
    /// The toggle's label and state.
    let configuration: ToggleStyleConfiguration

    /// Whether night mode is on.
    @Environment(\.isNightMode) private var isNightMode

    /// Whether the switch can be changed.
    @Environment(\.isEnabled) private var isEnabled

    /// Whether Increase Contrast is on.
    @Environment(\.colorSchemeContrast) private var contrast

    /// Whether Reduce Motion is on: the knob then moves without animation.
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The track's size: 51 × 31 points, UIKit's long-standing `UISwitch` size. The system switch
    /// on iOS 27 is 63 × 28 points (measured on the iPhone 18 Pro Max Simulator, iOS 27.2;
    /// ``NopeSwitchRow``), so this track is 12 points narrower and 3 points taller than it. It
    /// is drawn at the trailing end of the system switch's room, so nothing beside it moves.
    static let trackSize = CGSize(width: 51, height: 31)

    /// The space between the knob and the track's edge.
    static let knobInset: CGFloat = 2

    /// Creates the switch.
    ///
    /// - Parameter configuration: The toggle's label and state.
    init(configuration: ToggleStyleConfiguration) {
        self.configuration = configuration
    }

    /// The colors of a switch drawn by the app, or `nil` for the system's switch.
    struct Colors: Equatable {
        /// The track's fill when on.
        let onTrack: Color

        /// The knob when on.
        let onKnob: Color

        /// The track's outline when off.
        let offOutline: Color

        /// The knob when off.
        let offKnob: Color

        /// Creates a switch's colors.
        ///
        /// - Parameters:
        ///   - onTrack: The track's fill when on.
        ///   - onKnob: The knob when on.
        ///   - offOutline: The track's outline when off.
        ///   - offKnob: The knob when off.
        init(onTrack: Color, onKnob: Color, offOutline: Color, offKnob: Color) {
            self.onTrack = onTrack
            self.onKnob = onKnob
            self.offOutline = offOutline
            self.offKnob = offKnob
        }
    }

    /// The colors of a disabled switch drawn by the app (issue #142; release-1.1.md, 18.1): the
    /// track filled with the disabled fill, and the track's outline, the knob and the label in the
    /// disabled color, on or off; in night mode the night values under the red multiply, in a
    /// theme the palette's. No opacity. `nil` with Standard outside night mode, where the
    /// system's switch keeps the system's disabled drawing.
    ///
    /// - Parameters:
    ///   - isNightMode: Whether night mode is on.
    ///   - theme: The theme drawn now.
    ///   - increaseContrast: Whether Increase Contrast is on.
    /// - Returns: The track's fill, the disabled color, or `nil` for the system's switch.
    static func disabledColors(
        isNightMode: Bool, theme: NopeTheme, increaseContrast: Bool
    ) -> (fill: Color, label: Color)? {
        if isNightMode {
            return (NopeColor.nightDisabledFillUnderMultiply, NopeColor.nightDisabledLabelUnderMultiply)
        }
        guard !theme.isStandard else { return nil }
        let palette = theme.palette
        let label = increaseContrast ? palette.disabledLabelHighContrast : palette.disabledLabel
        return (NopeColor.swatch(palette.disabledFill), NopeColor.swatch(label))
    }

    /// The colors to draw a switch with: night mode's whites and grays under the red multiply;
    /// in a theme other than Standard, the theme's own colors (on: the text color with a knob in
    /// the background color; off: an outline in the secondary text color, 4.5:1 or more on the
    /// background in every provided theme, with a knob in the text color); with Standard, `nil`,
    /// the system's switch.
    ///
    /// - Parameters:
    ///   - isNightMode: Whether night mode is on.
    ///   - theme: The theme drawn now.
    /// - Returns: The colors, or `nil` for the system's switch.
    static func colors(isNightMode: Bool, theme: NopeTheme) -> Colors? {
        if isNightMode {
            return Colors(
                onTrack: NopeColor.nightInk, onKnob: NopeColor.nightInkDark,
                offOutline: NopeColor.nightOutlineUnderMultiply, offKnob: NopeColor.nightInk)
        }
        guard !theme.isStandard else { return nil }
        let palette = theme.palette
        return Colors(
            onTrack: NopeColor.swatch(palette.label), onKnob: NopeColor.swatch(palette.background),
            offOutline: NopeColor.swatch(palette.labelSecondary), offKnob: NopeColor.swatch(palette.label))
    }

    /// The system switch, or the drawn one.
    var body: some View {
        let theme = NopeThemeState.drawn.theme
        if let colors = Self.colors(isNightMode: isNightMode, theme: theme) {
            let disabled =
                isEnabled
                ? nil
                : Self.disabledColors(isNightMode: isNightMode, theme: theme, increaseContrast: contrast == .increased)
            Button {
                configuration.isOn.toggle()
            } label: {
                // The room of the system's switch, with the track at its trailing end and the
                // system's 8 points before it: the label is as wide and the row as tall as with
                // the system's switch, so switching Night Mode or the theme moves nothing
                // (``NopeSwitchRow/switchRoom(measured:remembered:)``). The track, taller than
                // that room, reaches 1.5 points past it above and below.
                let room = NopeSwitchRow.switchRoom(measured: nil, remembered: MeasuredSystemSwitch.last)
                HStack(spacing: NopeSpace.xs) {
                    configuration.label
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .nopeRowLabel()
                    track(colors, disabled: disabled)
                        .frame(width: room.width, height: room.height, alignment: .trailing)
                }
                .contentShape(.rect)
            }
            // Not `.plain`, which fades a disabled button: the disabled colors replace that. No
            // fade while pressed either, as the system's switch rows.
            .buttonStyle(SwitchRowLabelButtonStyle())
            .accessibilityRepresentation {
                Toggle(isOn: configuration.$isOn) { configuration.label }
            }
        } else {
            Toggle(configuration)
        }
    }

    /// The track and knob: filled with a knob in the other color when on, outlined when off.
    /// Disabled, the track is filled with the disabled fill and its outline and the knob are in
    /// the disabled color, on or off; only the knob's side tells on from off.
    ///
    /// - Parameters:
    ///   - colors: The colors to draw with.
    ///   - disabled: The disabled fill and color, or `nil` while the switch is enabled.
    private func track(_ colors: Colors, disabled: (fill: Color, label: Color)?) -> some View {
        let isOn = configuration.isOn
        let knob = Self.trackSize.height - Self.knobInset * 2
        let trackFill = disabled?.fill ?? (isOn ? colors.onTrack : Color.clear)
        let outline = disabled?.label ?? colors.offOutline
        let knobFill = disabled?.label ?? (isOn ? colors.onKnob : colors.offKnob)
        return ZStack(alignment: isOn ? .trailing : .leading) {
            Capsule()
                .fill(trackFill)
            Capsule()
                .strokeBorder(outline, lineWidth: NopeSize.warningOutline)
                .opacity(isOn && disabled == nil ? 0 : 1)
            Circle()
                .fill(knobFill)
                .frame(width: knob, height: knob)
                .padding(Self.knobInset)
        }
        .frame(width: Self.trackSize.width, height: Self.trackSize.height)
        .animation(reduceMotion ? nil : NopeMotion.select, value: isOn)
        .accessibilityHidden(true)
    }
}

/// Puts ``NightStyle/trackTint`` on a control's track in night mode.
struct NightModeTrackTint: ViewModifier {
    /// Whether night mode is on.
    @Environment(\.isNightMode) private var isNightMode

    /// Creates the modifier. It holds no state.
    init() {}

    /// The control, with the track tint in night mode.
    ///
    /// - Parameter content: The control.
    func body(content: Content) -> some View {
        content.tint(isNightMode ? NightStyle.trackTint : nil)
    }
}

/// A side of a stepper: − or +.
enum StepperSide: Hashable, CaseIterable {
    /// −, on the leading side.
    case decrement
    /// +, on the trailing side.
    case increment

    /// The SF Symbol of the side's sign.
    var symbolName: String {
        switch self {
        case .decrement: "minus"
        case .increment: "plus"
        }
    }

    /// The sides that can't be used at a value.
    ///
    /// - Parameters:
    ///   - value: The stepper's value.
    ///   - range: The values it steps through.
    /// - Returns: − at the lowest value, + at the highest, otherwise neither.
    static func unavailable(at value: Int, in range: ClosedRange<Int>) -> Set<StepperSide> {
        var sides: Set<StepperSide> = []
        if value <= range.lowerBound { sides.insert(.decrement) }
        if value >= range.upperBound { sides.insert(.increment) }
        return sides
    }
}

/// The colors of a system stepper in night mode and in a theme.
///
/// SwiftUI draws − and + in the primary text style and fills the shape behind them with the
/// secondary one, whatever the tint is. Night mode draws every text style in the full red, so the
/// signs could not be seen there, and in a theme they were faint on the secondary text color.
///
/// An unavailable side's sign and the shape behind it are both drawn in the tertiary style
/// (iOS 27.2), so one solid color hides the sign, whichever it is. The whole shape is drawn in it,
/// so it takes the disabled fill only while a side is unavailable, and the sign is drawn over it here in the disabled color (AGENTS.md, "Vision settings": at
/// least 3:1). The system's stepper stays under it for touch, VoiceOver and Voice Control.
struct StepperColors: ViewModifier {
    /// The sides that can't be used now.
    let unavailable: Set<StepperSide>

    /// Whether night mode is on.
    @Environment(\.isNightMode) private var isNightMode

    /// Whether Increase Contrast is on.
    @Environment(\.colorSchemeContrast) private var contrast

    /// Creates the modifier.
    ///
    /// - Parameter unavailable: The sides that can't be used now.
    init(unavailable: Set<StepperSide>) {
        self.unavailable = unavailable
    }

    /// The color behind − and +.
    ///
    /// - Parameters:
    ///   - isNightMode: Whether night mode is on.
    ///   - theme: The theme drawn now.
    /// - Returns: The color, or `nil` for the system's gray.
    static func fill(isNightMode: Bool, theme: NopeTheme) -> Color? {
        if isNightMode { return NightStyle.trackTint }
        return theme.isStandard ? nil : NopeColor.swatch(theme.palette.controlFill)
    }

    /// The colors of an unavailable side.
    ///
    /// - Parameters:
    ///   - isNightMode: Whether night mode is on.
    ///   - theme: The theme drawn now.
    ///   - increaseContrast: Whether Increase Contrast is on.
    /// - Returns: The color behind the sign and the sign's, or `nil` for the system's drawing.
    static func unavailableColors(
        isNightMode: Bool, theme: NopeTheme, increaseContrast: Bool
    ) -> (fill: Color, label: Color)? {
        NightModeSwitch.disabledColors(isNightMode: isNightMode, theme: theme, increaseContrast: increaseContrast)
    }

    /// The stepper with its colors. The view's structure is the same in every mode, as
    /// ``NightModeStyle``'s is; with Standard the styles are the ones it already has.
    ///
    /// - Parameter content: The stepper.
    func body(content: Content) -> some View {
        let theme = NopeThemeState.drawn.theme
        let fill = Self.fill(isNightMode: isNightMode, theme: theme).map { AnyShapeStyle($0) }
        let colors = unavailable.isEmpty
            ? nil
            : Self.unavailableColors(isNightMode: isNightMode, theme: theme, increaseContrast: contrast == .increased)
        content
            .foregroundStyle(
                isNightMode ? AnyShapeStyle(NopeColor.nightInk) : NopeColor.primaryStyle,
                fill ?? AnyShapeStyle(SecondaryText()),
                colors.map { AnyShapeStyle($0.fill) } ?? fill ?? NopeColor.tertiaryStyle)
            .overlay(alignment: .trailing) {
                if let colors {
                    UnavailableStepperSigns(sides: unavailable, color: colors.label)
                }
            }
    }
}

/// The signs of a stepper's unavailable sides, each in the middle of its half (``StepperColors``).
/// They only draw: touches reach the system's stepper under them, and VoiceOver reads that one.
struct UnavailableStepperSigns: View {
    /// The sides to draw.
    let sides: Set<StepperSide>

    /// The signs' color.
    let color: Color

    /// The signs' font: with 16 points, medium, − measures 13.3 × 2.0 points and + 13.3 × 13.3, as
    /// the system draws its own on iPhone (iOS 27.2). Fixed, because the system's signs and the
    /// shape behind them keep their size at every text size.
    static let signFont = Font.system(size: 16, weight: .medium)

    /// Creates the signs.
    ///
    /// - Parameters:
    ///   - sides: The sides to draw.
    ///   - color: The signs' color.
    init(sides: Set<StepperSide>, color: Color) {
        self.sides = sides
        self.color = color
    }

    /// The signs over a hidden stepper without a label, which gives the size of the system's own.
    var body: some View {
        Stepper {
            EmptyView()
        } onIncrement: {
        } onDecrement: {
        }
        .labelsHidden()
        .hidden()
        .overlay {
            HStack(spacing: 0) {
                ForEach(StepperSide.allCases, id: \.self) { side in
                    Image(systemName: side.symbolName)
                        .font(Self.signFont)
                        .opacity(sides.contains(side) ? 1 : 0)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .foregroundStyle(color)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

extension View {
    /// Keeps − and + of a system stepper visible in night mode and in every theme
    /// (``StepperColors``).
    ///
    /// - Parameter unavailable: The sides that can't be used now, for a stepper whose value has
    ///   limits. Defaults to neither.
    func nopeStepperColors(unavailable: Set<StepperSide> = []) -> some View {
        modifier(StepperColors(unavailable: unavailable))
    }

    /// Draws a switch's or slider's filled track in night mode's dark red
    /// (``NightStyle/trackTint``), so its knob or thumb stays visible on it.
    func nightModeTrackTint() -> some View {
        modifier(NightModeTrackTint())
    }
}

extension EnvironmentValues {
    /// Whether the view is inside a shape filled as a warning (``WarningFilled``), so a warning
    /// symbol in it is black with no square of its own (``WarningMark``).
    @Entry var isInWarningFill = false
}

/// Draws a view in night mode's red on black when night mode is on, and leaves it unchanged
/// otherwise (issue #61).
///
/// The view's structure stays the same in both modes, so switching keeps each view's state.
/// System menus, alerts and the keyboard are drawn by the system outside the app's views and keep
/// the dark appearance night mode asks for; the system's Color Filters (red tint) cover them too.
struct NightModeStyle: ViewModifier {
    /// Whether night mode is on.
    let isOn: Bool

    /// Creates the style.
    ///
    /// - Parameter isOn: Whether night mode is on.
    init(isOn: Bool) {
        self.isOn = isOn
    }

    /// The view, in red on black when night mode is on.
    ///
    /// - Parameter content: The view.
    func body(content: Content) -> some View {
        content
            // The secondary level, used by section headers among others, is the darker gray of
            // ``SecondaryText`` in the light appearance: the system's lighter gray failed the
            // contrast audit there (the Live Aids header at the largest text size).
            .foregroundStyle(
                isOn ? AnyShapeStyle(NopeColor.nightInk) : NopeColor.primaryStyle,
                isOn ? AnyShapeStyle(NopeColor.nightInk) : AnyShapeStyle(SecondaryText()),
                isOn ? AnyShapeStyle(NopeColor.nightInk) : NopeColor.tertiaryStyle)
            .tint(isOn ? NightStyle.controlTint : NopeColor.tint)
            .toggleStyle(NightModeSwitchStyle())
            .environment(\.isNightMode, isOn)
            .colorMultiply(isOn ? NightStyle.red : NopeColor.unmultiplied)
    }
}

extension View {
    /// Draws the view in night mode's red on black while `isOn` is `true`.
    ///
    /// - Parameter isOn: Whether night mode is on.
    func nightModeStyle(_ isOn: Bool) -> some View {
        modifier(NightModeStyle(isOn: isOn))
    }

    /// Draws a sheet's page in night mode's red on black while `isOn` is `true`, and hides the
    /// system's status bar with it.
    ///
    /// On most iPhones the screen under a sheet decides about the status bar, so what the sheet
    /// asks for changes nothing. On the iPhone Duo's cover display the system puts the time and
    /// battery beside the page and asks the sheet: without this they showed there in white
    /// (iOS 27.2 Simulator).
    ///
    /// - Parameter isOn: Whether night mode is on.
    func nightSheetStyle(_ isOn: Bool) -> some View {
        nightModeStyle(isOn).statusBarHidden(isOn)
    }

    /// Draws a page that covers the whole camera in night mode's red on black while `isOn` is
    /// `true`, and hides what the system draws over it: the status bar, as
    /// ``nightSheetStyle(_:)`` does, and the Home indicator and iPad's window controls. A cover
    /// decides about them itself, so Manual Tools and Compare showed the system's white time and
    /// battery (issue #414).
    ///
    /// - Parameter isOn: Whether night mode is on.
    func nightCoverStyle(_ isOn: Bool) -> some View {
        nightSheetStyle(isOn).persistentSystemOverlays(isOn ? .hidden : .automatic)
    }
}

/// The style of secondary text: the system's secondary label color in the dark appearance, a
/// darker gray in the light one, and white in night mode (shown as the full night red by ``NightModeStyle``). See
/// ``CameraStyle/secondaryText``.
///
/// In the light appearance the accessibility audit reported footnote-sized explanations in the
/// system's secondary gray as low contrast ("Contrast nearly passed") on Settings' white rows, so
/// light uses ``lightGray``, as the design does (docs/design/settings.html). In the dark one the
/// hierarchical style `.secondary` measured 3.2:1 in the iPad Settings popover (Show Processed
/// Marker's explanation), so dark uses ``darkGray``, which is the same in every container.
struct SecondaryText: ShapeStyle {
    /// Secondary text in the light appearance (#66666B): 5.7:1 on white, 5.1:1 on the grouped
    /// background (#F2F2F7) and 5.0:1 on the iPad Settings popover (#F0F0F0), above WCAG 2.2's
    /// 4.5:1 for body text. The earlier #6D6D72 measured 4.52:1 on that popover.
    static var lightGray: Color { NopeColor.labelSecondaryLight }

    /// Secondary text in the dark appearance: the system's secondary label color, at least 5.3:1 on
    /// black, the rows and a popover's rows.
    static var darkGray: Color { NopeColor.labelSecondaryDark }

    /// The theme's secondary text, or `nil` with Standard. Read when the style is made, inside
    /// the body that makes it, so the read is tracked and a theme change draws that body again;
    /// a read inside ``resolve(in:)`` would not be tracked.
    private let themed: Color? = NopeColor.isStandardTheme ? nil : NopeColor.labelSecondary

    /// Creates the style, reading the theme drawn now.
    init() {}

    /// The style for the environment.
    ///
    /// - Parameter environment: The view's environment.
    func resolve(in environment: EnvironmentValues) -> AnyShapeStyle {
        if environment.isNightMode { return AnyShapeStyle(NopeColor.nightInk) }
        if let themed { return AnyShapeStyle(themed) }
        return AnyShapeStyle(environment.colorScheme == .light ? Self.lightGray : Self.darkGray)
    }
}
