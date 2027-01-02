import NopeCore
import SwiftUI

// The custom button types of release 1.0.0 (docs/design/tokens.md, "Button types"). Seven types
// cover every button in the app:
//
// | Type          | Swift                                         |
// | ------------- | --------------------------------------------- |
// | Primary       | `ShutterButton` (ShutterButton.swift)         |
// | Icon          | `NopeIconButtonStyle(size:isSelected:prominence:)` |
// | Capsule       | `NopeCapsuleStyle(isSelected:role:size:…)`    |
// | Tile          | `NopeTileStyle(isOn:minHeight:alignment:)`    |
// | Pill and chip | `NopePillStyle(isSelected:isOnPicture:)`, `WarningChip` |
// | Destructive   | `NopeCapsuleStyle(role: .destructive)`        |
// | System        | `.borderedProminent` and plain rows in forms  |
//
// Every custom type has the same states: normal; pressed (70% opacity and 97% scale, opacity only
// with Reduce Motion); selected (filled white with a black label); disabled (the disabled color on
// the dimmed fill, never an opacity; issue #142); night mode (on filled red with a black label,
// off outlined); Increase Contrast (an outline on every unselected control); and a hit target of
// at least 44 × 44 points. Button Shapes needs no change:
// each type already has a shape. Labels use Dynamic Type; a control that can't grow (the icon
// buttons) shows its label in the Large Content Viewer.

/// What a custom control is filled with when it isn't selected.
enum NopeIdleFill: Equatable, Sendable {
    /// ``NopeColor/controlFill``, or ``NopeColor/controlFillNight`` in night mode: buttons on the
    /// camera's black rows.
    case control

    /// ``NopeMaterial/tile``, or ``NopeColor/controlFillNight`` in night mode: tiles and buttons
    /// in panels and dials.
    case tile

    /// ``NopeMaterial/backing``: a pill or chip drawn over the picture.
    case backing

    /// ``NopeMaterial/photoBacking``: a capsule drawn over a saved photo in the Last Photo
    /// viewer, which keeps the backing as it was before issue #250.
    case photoBacking

    /// No fill: the unselected drive words, which sit on the black strip.
    case none

    /// No fill of its own, inside a group drawn with the control fill: the lenses in the lens
    /// group. Enabled it is ``none``; disabled it takes the dimmed fill, because the disabled
    /// color is held to its floor on the dimmed fill and the background, not on the group's
    /// control fill (issue #142; release-1.1.md, 18.1, "a lens").
    case group

    /// Whether the control draws no fill of its own when enabled and not selected.
    var isUnfilled: Bool {
        self == .none || self == .group
    }
}

/// How strongly an unselected button is drawn (release-1.1-final.md, section 2C).
enum NopeControlProminence: Equatable, Sendable {
    /// The full look of every custom control: the fill, and the label in the text color.
    case standard

    /// A filled button that isn't selected, for a button that must read as a button at a glance
    /// but is not a switch that is on (``NopeControlAppearance/prominent(isNightMode:increaseContrast:drawing:)``):
    /// a `#959595` gray with a black label with Standard (7.01:1), white with a black label with
    /// Increase Contrast, the night red with a black label in night mode, and the theme's own
    /// filled pair (the label color with the background's color) in another theme. No outline
    /// in any state. The Controls button in clean view uses it (issue #231, which replaced
    /// 1.1.0's quiet ring of issue #120).
    case filled
}

/// The colors of a custom control in one state, resolved from the tokens. It is plain data, so
/// the rules are tested without drawing.
///
/// Night mode is drawn by `NightModeStyle`, which multiplies everything by pure red: white here is
/// shown as the night red, black stays black, and ``NopeColor/nightOutlineUnderMultiply`` is
/// shown as the night outline.
struct NopeControlAppearance: Equatable {
    /// How a control is filled.
    enum Fill: Equatable {
        /// A solid color.
        case color(Color)
        /// A material over the picture.
        case material(NopeMaterial)
        /// No fill.
        case none
    }

    /// The fill.
    let fill: Fill

    /// The label's primary color: its symbol and main text.
    let label: Color

    /// The label's secondary color, such as for a tile's name.
    let secondaryLabel: Color

    /// The outline, or `nil` for none. Its width is ``outlineWidth``.
    let outline: Color?

    /// The outline's width, in points: ``NopeSize/outline`` (1).
    let outlineWidth: CGFloat

    /// The metal face a skin draws in place of the fill (``onSkin(_:isSelected:idleFill:isDestructive:prominence:isEnabled:)``),
    /// or `nil` for the fill.
    private(set) var face: Face?

    /// A metal face of a skin.
    struct Face: Equatable {
        /// The skin's colors.
        let palette: NopeSkinPalette

        /// Whether the face has the metal's color, else the theme's button fill.
        let isSelected: Bool

        /// Whether the face lies on top of a track, with no gap around it, else it is set into the body.
        let isOnTrack: Bool

        /// Creates a face.
        ///
        /// - Parameters:
        ///   - palette: The skin's colors.
        ///   - isSelected: Whether the face has the metal's color, else the theme's button fill.
        ///   - isOnTrack: Whether the face lies on top of a track.
        init(palette: NopeSkinPalette, isSelected: Bool, isOnTrack: Bool) {
            self.palette = palette
            self.isSelected = isSelected
            self.isOnTrack = isOnTrack
        }
    }

    /// Creates an appearance. Use ``resolve(isSelected:idleFill:isDestructive:prominence:isEnabled:isNightMode:increaseContrast:isOverPicture:)``
    /// to get the one the design gives a state.
    ///
    /// - Parameters:
    ///   - fill: The fill.
    ///   - label: The label's primary color.
    ///   - secondaryLabel: The label's secondary color.
    ///   - outline: The outline, or `nil` for none.
    ///   - outlineWidth: The outline's width, in points. Defaults to ``NopeSize/outline``.
    init(fill: Fill, label: Color, secondaryLabel: Color, outline: Color?, outlineWidth: CGFloat = NopeSize.outline) {
        self.fill = fill
        self.label = label
        self.secondaryLabel = secondaryLabel
        self.outline = outline
        self.outlineWidth = outlineWidth
    }

    /// This appearance on the camera's body: a metal face where the flat look has a button's fill, with
    /// a label readable on it. A disabled control, a destructive one, and one without a fill of its own
    /// stay as they are.
    ///
    /// - Parameters:
    ///   - skin: The skin the control is drawn with, or `nil` for the flat look.
    ///   - isSelected: Whether the control is selected or on.
    ///   - idleFill: What the control is filled with when it isn't selected.
    ///   - isDestructive: Whether the label is a destructive action.
    ///   - prominence: How strongly the control is drawn when it isn't selected. A filled one has the
    ///     metal's color.
    ///   - isEnabled: Whether the control is drawn as enabled.
    /// - Returns: The appearance.
    func onSkin(
        _ skin: NopeSkinPalette?, isSelected: Bool, idleFill: NopeIdleFill, isDestructive: Bool = false,
        prominence: NopeControlProminence = .standard, isEnabled: Bool
    ) -> NopeControlAppearance {
        guard let skin, isEnabled else { return self }
        let isMetal = isSelected || prominence == .filled
        guard isMetal || (!isDestructive && (idleFill == .control || idleFill == .tile)) else { return self }
        let engraving = NopeColor.swatch(skin.engraving)
        var appearance = NopeControlAppearance(
            fill: fill, label: isMetal ? engraving : label, secondaryLabel: isMetal ? engraving : secondaryLabel, outline: outline,
            outlineWidth: outlineWidth)
        // A choice without a fill of its own is a word or a lens in a track (issue #449).
        appearance.face = Face(palette: skin, isSelected: isMetal, isOnTrack: idleFill.isUnfilled)
        return appearance
    }

    /// The appearance of a control.
    ///
    /// - Parameters:
    ///   - isSelected: Whether the control is selected or on.
    ///   - idleFill: What the control is filled with when it isn't selected.
    ///   - isDestructive: Whether the label is a destructive action, such as Stop.
    ///   - prominence: How strongly the control is drawn when it isn't selected. Defaults to
    ///     ``NopeControlProminence/standard``; ``NopeControlProminence/filled`` is for the
    ///     Controls button in clean view (``prominent(isNightMode:increaseContrast:drawing:)``).
    ///   - isEnabled: Whether the control is drawn as enabled. Defaults to `true`; `false` gives
    ///     the disabled look (``disabled(isSelected:idleFill:isNightMode:increaseContrast:isOverPicture:)``).
    ///   - isNightMode: Whether night mode is on.
    ///   - increaseContrast: Whether Increase Contrast is on.
    ///   - isOverPicture: Whether the control is drawn on a material over the live picture
    ///     (``NopeSurface/picture``). Defaults to `false`; only the disabled look of words without
    ///     a fill reads it (``disabled(isSelected:idleFill:isNightMode:increaseContrast:isOverPicture:)``).
    /// - Returns: The fill, label colors and outline.
    static func resolve(
        isSelected: Bool, idleFill: NopeIdleFill, isDestructive: Bool = false,
        prominence: NopeControlProminence = .standard, isEnabled: Bool = true, isNightMode: Bool, increaseContrast: Bool,
        isOverPicture: Bool = false
    ) -> NopeControlAppearance {
        if !isEnabled {
            return disabled(
                isSelected: isSelected, idleFill: idleFill, isNightMode: isNightMode, increaseContrast: increaseContrast,
                isOverPicture: isOverPicture)
        }
        if isSelected {
            return filled(isNightMode: isNightMode)
        }
        if prominence == .filled {
            return prominent(isNightMode: isNightMode, increaseContrast: increaseContrast)
        }
        if isNightMode {
            // On is filled and off is outlined; every label is the full night red, because a
            // dimmer red falls below 4.5:1 (docs/design/ACCESSIBILITY.md, "Motion, transparency,
            // contrast").
            let fill: Fill = idleFill.isUnfilled ? .none : .color(NopeColor.controlFillNight)
            return NopeControlAppearance(
                fill: fill, label: NopeColor.label, secondaryLabel: NopeColor.label,
                outline: NopeColor.nightOutlineUnderMultiply)
        }
        let fill: Fill =
            switch idleFill {
            case .control: .color(NopeColor.controlFill)
            case .tile: .material(.tile)
            case .backing: .material(.backing)
            case .photoBacking: .material(.photoBacking)
            case .none, .group: .none
            }
        // A theme other than Standard draws Stop and Delete as a filled mark (13.11).
        if isDestructive, !NopeColor.isStandardTheme { return .stopFilled }
        let label = isDestructive ? NopeColor.destructive : (idleFill.isUnfilled ? NopeColor.stripIdle : NopeColor.label)
        return NopeControlAppearance(
            fill: fill, label: label, secondaryLabel: NopeColor.stripIdle,
            outline: increaseContrast ? NopeColor.labelSecondary : nil)
    }

    /// The look of a disabled control (issue #142; release-1.1.md, 18.1, "Each kind of control,
    /// disabled"). No opacity: the text and symbols take one disabled color
    /// (``NopeColor/disabledLabel(isNightMode:increaseContrast:)``), which keeps 3:1 on what is
    /// behind it, and 4.5:1 with Increase Contrast outside night mode.
    ///
    /// | Control | Fill | Text and symbols | Outline |
    /// | --- | --- | --- | --- |
    /// | Not selected (capsule, icon, lens, tile, pill) | ``NopeColor/disabledFill`` | the disabled color | none; 1 pt in the disabled color with Increase Contrast |
    /// | Selected or on | the disabled color | ``NopeColor/selectedLabel`` (the background) | as above |
    /// | Words without a fill (``NopeIdleFill/none``) | none | the disabled color; over the live picture outside night mode ``NopeColor/disabledLabelHighContrast`` | none |
    /// | A lens in the lens group (``NopeIdleFill/group``) | ``NopeColor/disabledFill`` | the disabled color | as not selected |
    /// | Destructive (Stop) | as not selected | the disabled color, not red | as not selected |
    ///
    /// Night mode uses ``NopeColor/nightDisabledFillUnderMultiply`` and
    /// ``NopeColor/nightDisabledLabelUnderMultiply``. The prominence doesn't change it: a
    /// disabled filled button is drawn as any other button that isn't selected.
    ///
    /// - Parameters:
    ///   - isSelected: Whether the control is selected or on.
    ///   - idleFill: What the control is filled with when it isn't selected; only ``NopeIdleFill/none``
    ///     changes the disabled look, which then has no fill.
    ///   - isNightMode: Whether night mode is on.
    ///   - increaseContrast: Whether Increase Contrast is on.
    ///   - isOverPicture: Whether the control is drawn on a material over the live picture.
    ///     Words without a fill there take the lighter disabled color that Increase Contrast uses,
    ///     outside night mode: the shared backing lets more of a bright scene through, and the
    ///     usual disabled color would fall under 3:1 on it (issue #250; decision 138). Every other
    ///     disabled control has its own opaque fill and is unchanged.
    /// - Returns: The disabled appearance.
    static func disabled(
        isSelected: Bool, idleFill: NopeIdleFill, isNightMode: Bool, increaseContrast: Bool, isOverPicture: Bool = false
    ) -> NopeControlAppearance {
        let isWordOverPicture = isOverPicture && idleFill == .none && !isSelected
        let color = NopeColor.disabledLabel(isNightMode: isNightMode, increaseContrast: increaseContrast || isWordOverPicture)
        let outline = increaseContrast ? color : nil
        if isSelected {
            return NopeControlAppearance(
                fill: .color(color), label: NopeColor.selectedLabel, secondaryLabel: NopeColor.selectedLabel,
                outline: outline)
        }
        if idleFill == .none {
            return NopeControlAppearance(fill: .none, label: color, secondaryLabel: color, outline: nil)
        }
        return NopeControlAppearance(
            fill: .color(NopeColor.disabledFill(isNightMode: isNightMode)), label: color, secondaryLabel: color,
            outline: outline)
    }

    /// The look of a ``NopeControlProminence/filled`` button that isn't selected: the Controls
    /// button in clean view (release-1.1-final.md, 2C).
    ///
    /// | State | Fill | Label | Outline | Fill on the row; label on the fill |
    /// | --- | --- | --- | --- | --- |
    /// | Standard | ``NopeColor/prominentFill`` (`#959595`) | ``NopeColor/selectedLabel`` (black) | none | 7.01:1; 7.01:1 |
    /// | Increase Contrast | as ``filled(isNightMode:)``: white | black | none | 21:1; 21:1 |
    /// | Night mode, with or without Increase Contrast | as ``filled(isNightMode:)``: white, drawn as the night red | black | none | 5.25:1; 5.25:1 |
    /// | Another theme | the theme's selected fill (F) | the theme's selected label (B) | none | the theme's pair |
    ///
    /// `#959595` is the darkest gray that keeps 7:1 with black (`#949494` is 6.92:1). Night mode
    /// can't take a gray: under the red multiply `#959595` falls to 2.28:1. A theme keeps its own
    /// pair: `#959595` is under 3:1 against the bar of most themes.
    ///
    /// - Parameters:
    ///   - isNightMode: Whether night mode is on.
    ///   - increaseContrast: Whether Increase Contrast is on.
    ///   - drawn: The theme drawn and its palette; the theme drawn now by default.
    /// - Returns: The appearance.
    static func prominent(
        isNightMode: Bool, increaseContrast: Bool,
        drawing drawn: (theme: NopeTheme, palette: NopeThemePalette) = NopeThemeState.drawn
    ) -> NopeControlAppearance {
        if isNightMode || increaseContrast { return filled(isNightMode: isNightMode) }
        let fill = NopeColor.prominentFill(drawing: drawn)
        let label = drawn.theme.isStandard ? NopeColor.selectedLabel : NopeColor.swatch(drawn.palette.selectedLabel)
        return NopeControlAppearance(fill: .color(fill), label: label, secondaryLabel: label, outline: nil)
    }

    /// The filled look: a selected control's, and a ``NopeControlProminence/filled`` button's
    /// in night mode and with Increase Contrast (release-1.1-final.md, 2C).
    ///
    /// | State | Fill | Symbol | Outline |
    /// | --- | --- | --- | --- |
    /// | Normal, and with Increase Contrast | ``NopeColor/selectedFill`` (white with Standard; the label color in a theme) | ``NopeColor/selectedLabel`` (black; the background in a theme) | none |
    /// | Night Mode | white, drawn as the night red | black | none |
    ///
    /// With Standard the symbol on the disc is 21:1, and the disc on the black row 21:1; in night
    /// mode both are 5.25:1. In night mode the theme drawn is Standard, so the night row holds
    /// in every theme.
    ///
    /// - Parameter isNightMode: Whether night mode is on.
    /// - Returns: The filled appearance.
    static func filled(isNightMode: Bool) -> NopeControlAppearance {
        NopeControlAppearance(
            fill: .color(NopeColor.selectedFill), label: NopeColor.selectedLabel,
            secondaryLabel: isNightMode ? NopeColor.selectedLabel : NopeColor.selectedLabelSecondary, outline: nil)
    }
}

/// Draws a ``NopeControlAppearance``'s fill and outline behind content, in a shape.
struct NopeControlBackground<S: InsettableShape>: ViewModifier {
    /// The appearance.
    let appearance: NopeControlAppearance

    /// The shape.
    let shape: S

    /// Creates the background.
    ///
    /// - Parameters:
    ///   - appearance: The appearance.
    ///   - shape: The shape.
    init(appearance: NopeControlAppearance, shape: S) {
        self.appearance = appearance
        self.shape = shape
    }

    /// The content, with the fill behind it and the outline over its edge.
    ///
    /// - Parameter content: The content.
    func body(content: Content) -> some View {
        filled(content)
            .overlay {
                if let outline = appearance.outline {
                    shape.strokeBorder(outline, lineWidth: appearance.outlineWidth)
                }
            }
    }

    /// The content with the fill behind it.
    ///
    /// - Parameter content: The content.
    @ViewBuilder private func filled(_ content: Content) -> some View {
        if let face = appearance.face {
            content.background { SkinFace(palette: face.palette, shape: shape, isSelected: face.isSelected, isOnTrack: face.isOnTrack) }
        } else {
            flat(content)
        }
    }

    /// The content with its flat fill behind it.
    ///
    /// - Parameter content: The content.
    @ViewBuilder private func flat(_ content: Content) -> some View {
        switch appearance.fill {
        // A button that isn't selected follows Overlay Opacity where it lies on the picture itself
        // (issue #446); a selected or disabled one keeps its solid fill.
        case .color(let color) where color == NopeColor.controlFill:
            content.modifier(NopeOnPictureFill(color: color, shape: shape))
        case .color(let color): content.background(color, in: shape)
        case .material(let material): content.nopeBackground(material, in: shape)
        case .none: content
        }
    }
}

/// The press state every custom button shares: 70% opacity and 97% scale while pressed (opacity
/// only with Reduce Motion). A disabled button isn't faded: each style draws it in the disabled
/// colors (``NopeControlAppearance/disabled(isSelected:idleFill:isNightMode:increaseContrast:isOverPicture:)``).
struct NopePressEffect: ViewModifier {
    /// Whether the button is pressed.
    let isPressed: Bool

    /// Whether Reduce Motion is on.
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Creates the effect.
    ///
    /// - Parameter isPressed: Whether the button is pressed.
    init(isPressed: Bool) {
        self.isPressed = isPressed
    }

    /// The content, faded and scaled while pressed.
    ///
    /// - Parameter content: The styled button.
    func body(content: Content) -> some View {
        content
            .opacity(NopeMotion.opacity(isPressed: isPressed))
            .scaleEffect(NopeMotion.scale(isPressed: isPressed, reduceMotion: reduceMotion))
    }
}

/// Whether a custom button is drawn with the enabled look: it is enabled, or it is disabled
/// while ``SwiftUICore/EnvironmentValues/drawsDisabledDimmed`` is off (a lens control during the
/// first moment of a photo, docs/design/lens-while-busy.md), when it keeps its look although it
/// can't be pressed. Each button style reads it and passes it to
/// ``NopeControlAppearance/resolve(isSelected:idleFill:isDestructive:prominence:isEnabled:isNightMode:increaseContrast:isOverPicture:)``.
@propertyWrapper
struct NopeDrawnEnabled: DynamicProperty {
    /// Whether the button is enabled.
    @Environment(\.isEnabled) private var isEnabled

    /// Whether a disabled button is drawn with the disabled look.
    @Environment(\.drawsDisabledDimmed) private var drawsDisabledDimmed

    /// Creates the property. It holds no state of its own.
    init() {}

    /// Whether the button is drawn with the enabled look.
    var wrappedValue: Bool {
        Self.isDrawnEnabled(isEnabled: isEnabled, drawsDisabledDimmed: drawsDisabledDimmed)
    }

    /// The rule, for the tests.
    ///
    /// - Parameters:
    ///   - isEnabled: Whether the button is enabled.
    ///   - drawsDisabledDimmed: Whether a disabled button is drawn with the disabled look.
    /// - Returns: `true` unless the button is disabled and drawn so.
    static func isDrawnEnabled(isEnabled: Bool, drawsDisabledDimmed: Bool) -> Bool {
        isEnabled || !drawsDisabledDimmed
    }
}

/// A round symbol button: 44 points across by default, 52 for Q (docs/design/tokens.md, "Icon").
///
/// Use it for Switch Camera, Q, minus and plus, close and More. Selected (Q while its panel is
/// open) is filled white with a black symbol. ``NopeControlProminence/filled`` draws a button
/// that isn't selected in the filled look (``NopeControlAppearance/prominent(isNightMode:increaseContrast:drawing:)``);
/// no icon button uses it since the Controls button in clean view became a capsule. The
/// button can't grow with the text size, so its label is shown in the Large Content Viewer; give
/// the button an accessibility label.
///
/// ```swift
/// Button(action: toggleQuickMenu) {
///     Text(verbatim: "Q").font(NopeFont.q)
/// }
/// .buttonStyle(NopeIconButtonStyle(size: NopeSize.quick, isSelected: isOpen))
/// ```
struct NopeIconButtonStyle: ButtonStyle {
    /// The diameter, in points.
    let size: CGFloat

    /// Whether the button is selected.
    let isSelected: Bool

    /// The corner radius of a rounded square, or `nil` for the circle. Open Photos in the Last
    /// Photo spot is the thumbnail's rounded square (docs/design/device-feedback-1.0.md,
    /// section 1); every other icon button is round.
    let cornerRadius: CGFloat?

    /// What the button is filled with when it isn't selected: the control fill on the black
    /// rows, or the tile fill on a hint over the picture.
    let idleFill: NopeIdleFill

    /// How strongly the button is drawn when it isn't selected: ``NopeControlProminence/standard``
    /// for every icon button the app draws.
    let prominence: NopeControlProminence

    /// Whether night mode is on.
    @Environment(\.isNightMode) private var isNightMode

    /// Whether Increase Contrast is on.
    @Environment(\.colorSchemeContrast) private var contrast

    /// Whether the button is drawn with the enabled look (``NopeDrawnEnabled``).
    @NopeDrawnEnabled private var isDrawnEnabled

    /// The skin the button is drawn with, on the camera's body.
    @ControlSkin private var skin

    /// Creates the style.
    ///
    /// - Parameters:
    ///   - size: The diameter, in points: ``NopeSize/iconButton`` (44) by default, ``NopeSize/quick``
    ///     (52) for Q. The hit target is never smaller than ``NopeSize/minTarget``.
    ///   - isSelected: Whether the button is selected, as Q is while its panel is open.
    ///   - cornerRadius: The corner radius of a rounded square, or `nil` for the circle.
    ///   - idleFill: The fill when not selected. Defaults to the control fill.
    ///   - prominence: How strongly the button is drawn when not selected. Defaults to
    ///     ``NopeControlProminence/standard``. ``NopeControlProminence/filled`` draws the
    ///     filled look without the selected trait.
    init(
        size: CGFloat = NopeSize.iconButton, isSelected: Bool = false, cornerRadius: CGFloat? = nil,
        idleFill: NopeIdleFill = .control, prominence: NopeControlProminence = .standard
    ) {
        self.size = size
        self.isSelected = isSelected
        self.cornerRadius = cornerRadius
        self.idleFill = idleFill
        self.prominence = prominence
    }

    /// The button's shape: a circle is a rounded square with half its side as the radius.
    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: cornerRadius ?? size / 2)
    }

    /// The styled button.
    ///
    /// - Parameter configuration: The button's label and press state.
    func makeBody(configuration: Configuration) -> some View {
        let appearance = NopeControlAppearance.resolve(
            isSelected: isSelected, idleFill: idleFill, isDestructive: configuration.role == .destructive,
            prominence: prominence, isEnabled: isDrawnEnabled, isNightMode: isNightMode,
            increaseContrast: contrast == .increased)
            .onSkin(skin, isSelected: isSelected, idleFill: idleFill, isDestructive: configuration.role == .destructive, prominence: prominence,
                isEnabled: isDrawnEnabled)
        configuration.label
            .foregroundStyle(appearance.label)
            .environment(\.nopeSecondaryLabel, appearance.secondaryLabel)
            .frame(width: size, height: size)
            .modifier(NopeControlBackground(appearance: appearance, shape: shape))
            .nopeHitTarget()
            .contentShape(.hoverEffect, shape)
            .hoverEffect(.highlight)
            .modifier(NopePressEffect(isPressed: configuration.isPressed))
            .accessibilityShowsLargeContentViewer()
    }
}

extension View {
    /// Keeps the title 3 symbol of a ``NopeIconButtonStyle`` button inside its circle: the circle
    /// can't grow with the text size, so the symbol grows up to XXXL, and the Large Content Viewer
    /// shows the button at the larger sizes. Without it the gear was larger than its 44-point
    /// circle at the largest text size (issue #416).
    func iconButtonSymbolSize() -> some View {
        dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }
}

/// A capsule button with a symbol and words (docs/design/tokens.md, "Capsule", "Toggle" and
/// "Destructive").
///
/// - Secondary: Manual Controls, card buttons, Auto on a dial, Try Again.
/// - Selectable (`isSelected`): filled white with a black label when on; Manual Controls,
///   lenses, drive words, the Compare view buttons.
/// - Destructive (`role: .destructive`, or a `Button(role: .destructive)`): the red label of Stop,
///   Stop Burst and Stop Frames.
/// - Filled (`prominence: .filled`): the Controls button in clean view, a `#959595` gray with a
///   black label with Standard (``NopeControlAppearance/prominent(isNightMode:increaseContrast:drawing:)``).
///
/// It is ``NopeSize/capsule`` (36 points) high with a 44-point target; ``NopeSize/capsuleLarge``
/// in the Q panel's foot. The label is ``NopeFont/status``, or ``NopeFont/pill`` when compact; a
/// font set on the label itself wins, as for the lens labels (``NopeFont/lens``).
///
/// ```swift
/// Button(action: stop) { Label(stopTitle, systemImage: "stop.fill") }
///     .buttonStyle(NopeCapsuleStyle(role: .destructive))
/// ```
struct NopeCapsuleStyle: ButtonStyle {
    /// Whether the button is selected or on.
    let isSelected: Bool

    /// The button's role; `.destructive` gives the red label.
    let role: ButtonRole?

    /// The visible height, in points.
    let size: CGFloat

    /// Whether the button is a small capsule: ``NopeFont/pill`` and ``NopeSpace/s`` padding.
    let isCompact: Bool

    /// What the button is filled with when it isn't selected.
    let idleFill: NopeIdleFill

    /// The space on each side of the label set by the caller, or `nil` for the style's own.
    let labelPadding: CGFloat?

    /// How strongly the button is drawn when it isn't selected: ``NopeControlProminence/filled``
    /// for the Controls button in clean view, ``NopeControlProminence/standard`` otherwise.
    let prominence: NopeControlProminence

    /// Whether night mode is on.
    @Environment(\.isNightMode) private var isNightMode

    /// Whether Increase Contrast is on.
    @Environment(\.colorSchemeContrast) private var contrast

    /// Whether the button is drawn with the enabled look (``NopeDrawnEnabled``).
    @NopeDrawnEnabled private var isDrawnEnabled

    /// The skin the button is drawn with, on the camera's body.
    @ControlSkin private var skin

    /// Creates the style.
    ///
    /// - Parameters:
    ///   - isSelected: Whether the button is selected or on.
    ///   - role: The button's role; `.destructive` gives the red label. A `Button(role:)` role
    ///     does the same.
    ///   - size: The visible height in points: ``NopeSize/capsule`` (36) by default,
    ///     ``NopeSize/capsuleLarge`` (44) in the Q panel's foot, ``NopeSize/driveWord`` (32) for
    ///     drive words, ``NopeSize/lensItem`` (36) for a lens. The hit target is at least 44.
    ///   - isCompact: Whether the button is a small capsule, with the pill font and less padding.
    ///   - idleFill: What the button is filled with when not selected: ``NopeIdleFill/control`` on
    ///     the black rows, ``NopeIdleFill/tile`` in panels and dials, ``NopeIdleFill/none`` for
    ///     drive words.
    ///   - labelPadding: The space on each side of the label, in points, or `nil` for
    ///     ``NopeSpace/m`` (``NopeSpace/s`` when compact). A lens uses ``NopeSpace/xxs``
    ///     (docs/design/screens/camera-auto: 4 points each side, at least 40 wide).
    ///   - prominence: How strongly the button is drawn when not selected. Defaults to
    ///     ``NopeControlProminence/standard``; ``NopeControlProminence/filled`` is the Controls
    ///     button in clean view (``NopeControlAppearance/prominent(isNightMode:increaseContrast:drawing:)``).
    init(
        isSelected: Bool = false, role: ButtonRole? = nil, size: CGFloat = NopeSize.capsule,
        isCompact: Bool = false, idleFill: NopeIdleFill = .control, labelPadding: CGFloat? = nil,
        prominence: NopeControlProminence = .standard
    ) {
        self.isSelected = isSelected
        self.role = role
        self.size = size
        self.isCompact = isCompact
        self.idleFill = idleFill
        self.labelPadding = labelPadding
        self.prominence = prominence
    }

    /// The space on each side of the label, in points.
    var horizontalPadding: CGFloat {
        labelPadding ?? (isCompact ? NopeSpace.s : NopeSpace.m)
    }

    /// The styled button.
    ///
    /// - Parameter configuration: The button's label and press state.
    func makeBody(configuration: Configuration) -> some View {
        let appearance = NopeControlAppearance.resolve(
            isSelected: isSelected, idleFill: idleFill,
            isDestructive: role == .destructive || configuration.role == .destructive,
            prominence: prominence, isEnabled: isDrawnEnabled, isNightMode: isNightMode,
            increaseContrast: contrast == .increased)
            .onSkin(
                skin, isSelected: isSelected, idleFill: idleFill,
                isDestructive: role == .destructive || configuration.role == .destructive, prominence: prominence, isEnabled: isDrawnEnabled)
        configuration.label
            .font(isCompact ? NopeFont.pill : NopeFont.status)
            .foregroundStyle(appearance.label)
            .environment(\.nopeSecondaryLabel, appearance.secondaryLabel)
            .padding(.horizontal, horizontalPadding)
            .frame(minHeight: size)
            .modifier(NopeControlBackground(appearance: appearance, shape: Capsule()))
            .nopeHitTarget()
            .contentShape(.hoverEffect, .capsule)
            .hoverEffect(.highlight)
            .modifier(NopePressEffect(isPressed: configuration.isPressed))
    }
}

/// A plain button for a row or a control drawn by the app, such as a format's row in Photo
/// Format or Night Mode's switch: no fill or decoration, 70% opacity while pressed, and, unlike
/// `.plain`, never faded when disabled. A disabled row says so through its colors instead: its
/// name in the disabled color (``SwiftUICore/View/nopeRowLabel(enabledStyle:)``), never an opacity (issue #142).
struct NopeRowButtonStyle: ButtonStyle {
    /// Creates the style. It holds no state.
    init() {}

    /// The label as it is, faded only while pressed.
    ///
    /// - Parameter configuration: The button's label and press state.
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(NopeMotion.opacity(isPressed: configuration.isPressed))
    }
}

/// A tile: a name over a symbol and value, in a rounded rectangle (docs/design/tokens.md, "Tile").
/// Use it for the Q tiles and the manual readouts; ``NopeTileLabel`` lays out a tile's content.
///
/// Off, it is a 30% gray over the backing (``NopeMaterial/tile``); on, filled white with a black
/// label. The label's foreground style is the value's color; the name's color is in the
/// environment, as `nopeSecondaryLabel`.
///
/// ```swift
/// Button(action: toggleGrid) {
///     NopeTileLabel(name: gridTitle, value: gridValue, systemImage: "grid")
/// }
/// .buttonStyle(NopeTileStyle(isOn: isGridOn))
/// ```
struct NopeTileStyle: ButtonStyle {
    /// Whether the tile is on.
    let isOn: Bool

    /// The smallest height, in points.
    let minHeight: CGFloat

    /// Where the content sits inside the tile.
    let alignment: Alignment

    /// Whether night mode is on.
    @Environment(\.isNightMode) private var isNightMode

    /// Whether Increase Contrast is on.
    @Environment(\.colorSchemeContrast) private var contrast

    /// Whether the button is drawn with the enabled look (``NopeDrawnEnabled``).
    @NopeDrawnEnabled private var isDrawnEnabled

    /// The skin the button is drawn with, on the camera's body.
    @ControlSkin private var skin

    /// Creates the style.
    ///
    /// - Parameters:
    ///   - isOn: Whether the tile is on.
    ///   - minHeight: The smallest height in points: ``NopeSize/tileMin`` (56) for a Q tile,
    ///     ``NopeSize/readout`` (48) for a manual readout. The tile grows when its name wraps.
    ///   - alignment: Where the content sits: leading for a Q tile, centered for a readout.
    init(isOn: Bool, minHeight: CGFloat = NopeSize.tileMin, alignment: Alignment = .leading) {
        self.isOn = isOn
        self.minHeight = minHeight
        self.alignment = alignment
    }

    /// The styled tile.
    ///
    /// - Parameter configuration: The tile's label and press state.
    func makeBody(configuration: Configuration) -> some View {
        let appearance = NopeControlAppearance.resolve(
            isSelected: isOn, idleFill: .tile, isEnabled: isDrawnEnabled, isNightMode: isNightMode,
            increaseContrast: contrast == .increased)
            .onSkin(skin, isSelected: isOn, idleFill: .tile, isEnabled: isDrawnEnabled)
        let shape = RoundedRectangle(cornerRadius: NopeRadius.small)
        configuration.label
            .foregroundStyle(appearance.label)
            .environment(\.nopeSecondaryLabel, appearance.secondaryLabel)
            .padding(.vertical, NopeSpace.xs)
            .padding(.leading, alignment.horizontal == .leading ? NopeSpace.s : NopeSpace.xs)
            .padding(.trailing, NopeSpace.xs)
            .frame(maxWidth: .infinity, minHeight: minHeight, alignment: alignment)
            .modifier(NopeControlBackground(appearance: appearance, shape: shape))
            .nopeHitTarget()
            .contentShape(.hoverEffect, shape)
            .hoverEffect(.highlight)
            .modifier(NopePressEffect(isPressed: configuration.isPressed))
    }
}

extension EnvironmentValues {
    /// The color of secondary text inside a custom button, such as a tile's name,
    /// for the button's state: set by the button styles from
    /// ``NopeControlAppearance/secondaryLabel``. A view inside the button's label reads it; the
    /// hierarchical `.secondary` style would instead fade the primary color, which the
    /// accessibility audit reported as low contrast on a selected tile.
    @Entry var nopeSecondaryLabel: Color = NopeColor.stripIdle
}

/// A tile's content: the name on top (``NopeFont/tileName``, up to two lines, in the secondary
/// style), then the symbol and the value (``NopeFont/tileValue``). Inside a button, VoiceOver
/// reads the name, then the value ("Grid, Thirds").
struct NopeTileLabel: View {
    /// The tile's name, such as "Grid".
    let name: Text

    /// The tile's value, such as "Thirds" or "Off".
    let value: Text

    /// The SF Symbol before the value, or `nil` for none.
    let systemImage: String?

    /// The color of the name, set by the button style for its state.
    @Environment(\.nopeSecondaryLabel) private var secondaryLabel

    /// Creates a tile's content.
    ///
    /// - Parameters:
    ///   - name: The tile's name.
    ///   - value: The tile's value.
    ///   - systemImage: The SF Symbol before the value, or `nil` for none.
    init(name: Text, value: Text, systemImage: String? = nil) {
        self.name = name
        self.value = value
        self.systemImage = systemImage
    }

    /// The name over the symbol and value.
    var body: some View {
        VStack(alignment: .leading, spacing: NopeSpace.xxs) {
            name
                .font(NopeFont.tileName)
                .foregroundStyle(secondaryLabel)
            HStack(spacing: NopeSpace.xxs) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .accessibilityHidden(true)
                }
                value
            }
            .font(NopeFont.tileValue)
        }
    }
}

/// A pill: a small capsule for a changed setting (docs/design/tokens.md, "Pill").
///
/// It is ``NopeSize/pill`` (28 points) high with a 44-point target, in ``NopeFont/pill``, with
/// ``NopeSpace/xxs`` between symbol and text. Over the picture (the column layout, a sideways
/// iPhone) it has the backing, so its contrast doesn't depend on the scene.
struct NopePillStyle: ButtonStyle {
    /// Whether the pill is selected.
    let isSelected: Bool

    /// Whether the pill is drawn over the picture.
    let isOnPicture: Bool

    /// Creates the style.
    ///
    /// - Parameters:
    ///   - isSelected: Whether the pill is selected.
    ///   - isOnPicture: Whether the pill is drawn over the picture, where it gets the backing
    ///     (``NopeMaterial/backing``) instead of ``NopeColor/controlFill``.
    init(isSelected: Bool = false, isOnPicture: Bool = false) {
        self.isSelected = isSelected
        self.isOnPicture = isOnPicture
    }

    /// The styled pill.
    ///
    /// - Parameter configuration: The pill's label and press state.
    func makeBody(configuration: Configuration) -> some View {
        NopePillLook(
            label: configuration.label, isPressed: configuration.isPressed, isSelected: isSelected, isOnPicture: isOnPicture)
    }
}

/// A pill's look around its label, shared by ``NopePillStyle`` and the pill that is held
/// (``HoldToUnlockPillStyle``).
struct NopePillLook<Content: View>: View {
    /// The symbol and title.
    let label: Content

    /// Whether the pill is pressed.
    let isPressed: Bool

    /// Whether the pill is selected.
    let isSelected: Bool

    /// Whether the pill is drawn over the picture.
    let isOnPicture: Bool

    /// Whether night mode is on.
    @Environment(\.isNightMode) private var isNightMode

    /// Whether Increase Contrast is on.
    @Environment(\.colorSchemeContrast) private var contrast

    /// Whether the button is drawn with the enabled look (``NopeDrawnEnabled``).
    @NopeDrawnEnabled private var isDrawnEnabled

    /// The skin the button is drawn with, on the camera's body.
    @ControlSkin private var skin

    /// Creates the look.
    ///
    /// - Parameters:
    ///   - label: The symbol and title.
    ///   - isPressed: Whether the pill is pressed.
    ///   - isSelected: Whether the pill is selected.
    ///   - isOnPicture: Whether the pill is drawn over the picture.
    init(label: Content, isPressed: Bool, isSelected: Bool, isOnPicture: Bool) {
        self.label = label
        self.isPressed = isPressed
        self.isSelected = isSelected
        self.isOnPicture = isOnPicture
    }

    /// The styled pill.
    var body: some View {
        let appearance = NopeControlAppearance.resolve(
            isSelected: isSelected, idleFill: isOnPicture ? .backing : .control, isEnabled: isDrawnEnabled,
            isNightMode: isNightMode, increaseContrast: contrast == .increased)
            .onSkin(skin, isSelected: isSelected, idleFill: isOnPicture ? .backing : .control, isEnabled: isDrawnEnabled)
        label
            .labelStyle(NopePillLabelStyle())
            .font(NopeFont.pill)
            .foregroundStyle(appearance.label)
            .environment(\.nopeSecondaryLabel, appearance.secondaryLabel)
            .padding(.horizontal, NopeSpace.s)
            .frame(minHeight: NopeSize.pill)
            .modifier(NopeControlBackground(appearance: appearance, shape: Capsule()))
            .nopeHitTarget()
            .contentShape(.hoverEffect, .capsule)
            .hoverEffect(.highlight)
            .modifier(NopePressEffect(isPressed: isPressed))
    }
}

/// A pill's label: the symbol and the title, ``NopeSpace/xxs`` apart.
struct NopePillLabelStyle: LabelStyle {
    /// Creates the style. It holds no state.
    init() {}

    /// The symbol, then the title.
    ///
    /// - Parameter configuration: The label's icon and title.
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: NopeSpace.xxs) {
            configuration.icon
            configuration.title
        }
    }
}

#if DEBUG
/// Debug builds only: every custom button type in each of its states, on the camera's black, for
/// review and for the UI tests' accessibility audits (docs/design/BUILD-SPEC.md, section 8,
/// chunk 0). The app shows it instead of the camera when launched with `-NopeButtonGallery`;
/// `-NopeButtonGallery.night YES` draws it in night mode. Its words are fixed English sample
/// labels, not interface text.
public struct NopeButtonGallery: View {
    /// Whether the gallery is in night mode.
    let isNightMode: Bool

    /// The person's text size.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Creates the gallery.
    ///
    /// - Parameter isNightMode: Whether to draw it in night mode.
    public init(isNightMode: Bool = false) {
        self.isNightMode = isNightMode
    }

    /// The button types, one section each.
    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: NopeSpace.l) {
                section("Tile") {
                    // Three across as in the Q panel, or one column at accessibility text sizes,
                    // where the camera shows Q as a list.
                    flow(sideBySide: true) {
                        Button {} label: { NopeTileLabel(name: Text(verbatim: "Grid"), value: Text(verbatim: "Off"), systemImage: "grid") }
                            .buttonStyle(NopeTileStyle(isOn: false))
                        Button {} label: { NopeTileLabel(name: Text(verbatim: "Grid"), value: Text(verbatim: "Thirds"), systemImage: "grid") }
                            .buttonStyle(NopeTileStyle(isOn: true))
                        Button {} label: { NopeTileLabel(name: Text(verbatim: "Close-Up"), value: Text(verbatim: "Off")) }
                            .buttonStyle(NopeTileStyle(isOn: false))
                            .disabled(true)
                    }
                    // A tile that is on and can't be changed now (issue #142).
                    flow(sideBySide: true) {
                        Button {} label: { NopeTileLabel(name: Text(verbatim: "Level"), value: Text(verbatim: "On"), systemImage: "level") }
                            .buttonStyle(NopeTileStyle(isOn: true))
                            .disabled(true)
                    }
                    flow(sideBySide: true) {
                        readout(.automatic, label: "ISO", value: "100", isOpen: false)
                        readout(.set, label: nil, value: "1/250 s", isOpen: true)
                    }
                }
                section("Pill") {
                    flow {
                        Button {} label: { Label { Text(verbatim: "25%") } icon: { Image(systemName: "flashlight.on.fill") } }
                            .buttonStyle(NopePillStyle())
                        Button {} label: { Label { Text(verbatim: "Close-Up") } icon: { Image(systemName: "camera.macro") } }
                            .buttonStyle(NopePillStyle(isOnPicture: true))
                    }
                }
                section("Icon") {
                    HStack(spacing: NopeSize.targetGap) {
                        Button {} label: { Image(systemName: "arrow.triangle.2.circlepath.camera") }
                            .buttonStyle(NopeIconButtonStyle())
                            .accessibilityLabel(Text(verbatim: "Switch Camera"))
                        Button {} label: { Text(verbatim: "Q").font(NopeFont.q) }
                            .buttonStyle(NopeIconButtonStyle(size: NopeSize.quick))
                            .accessibilityLabel(Text(verbatim: "Quick Menu closed"))
                        Button {} label: { Text(verbatim: "Q").font(NopeFont.q) }
                            .buttonStyle(NopeIconButtonStyle(size: NopeSize.quick, isSelected: true))
                            .accessibilityLabel(Text(verbatim: "Quick Menu open"))
                        Button {} label: { Image(systemName: "plus") }
                            .buttonStyle(NopeIconButtonStyle())
                            .disabled(true)
                            .accessibilityLabel(Text(verbatim: "Increase, disabled"))
                    }
                }
                section("Show Controls") {
                    // The camera's own button in clean view (issue #231), and its Increase Contrast
                    // look, which the UI tests can't turn on: the system setting has no launch
                    // argument.
                    HStack(spacing: NopeSize.targetGap) {
                        ShowControlsButton {}
                        Button {} label: { FilledIncreasedContrastSample(isNightMode: isNightMode) }
                            .buttonStyle(.plain)
                            .accessibilityLabel(Text(verbatim: "Show Controls, Increase Contrast"))
                    }
                }
                section("Capsule") {
                    flow {
                        Button {} label: { Label { Text(verbatim: "Auto") } icon: { Image(systemName: "slider.horizontal.3") } }
                            .buttonStyle(NopeCapsuleStyle())
                        Button {} label: { Label { Text(verbatim: "Manual") } icon: { Image(systemName: "slider.horizontal.3") } }
                            .buttonStyle(NopeCapsuleStyle(isSelected: true))
                        Button {} label: { Text(verbatim: "Interval Settings") }
                            .buttonStyle(NopeCapsuleStyle(isCompact: true))
                        Button {} label: { Text(verbatim: "Stop") }
                            .buttonStyle(NopeCapsuleStyle(role: .destructive))
                        Button {} label: { Text(verbatim: "Try Again (disabled)") }
                            .buttonStyle(NopeCapsuleStyle())
                            .disabled(true)
                        Button {} label: { Text(verbatim: "Stop (disabled)") }
                            .buttonStyle(NopeCapsuleStyle(role: .destructive))
                            .disabled(true)
                        Button {} label: { Label { Text(verbatim: "Manual (disabled)") } icon: { Image(systemName: "slider.horizontal.3") } }
                            .buttonStyle(NopeCapsuleStyle(isSelected: true))
                            .disabled(true)
                        Button {} label: { Text(verbatim: "Settings") }
                            .buttonStyle(NopeCapsuleStyle(size: NopeSize.capsuleLarge, idleFill: .tile))
                    }
                }
                section("Drive words") {
                    flow {
                        ForEach(["Single", "Timer", "Burst", "Interval", "Astro"], id: \.self) { word in
                            Button {} label: { Text(verbatim: word) }
                                .buttonStyle(
                                    NopeCapsuleStyle(isSelected: word == "Timer", size: NopeSize.driveWord, idleFill: .none))
                        }
                    }
                }
                section("Drive words while busy") {
                    // The words that aren't selected while a series runs (issue #142).
                    flow {
                        ForEach(["Photo", "Bracket", "Series"], id: \.self) { word in
                            Button {} label: { Text(verbatim: word) }
                                .buttonStyle(
                                    NopeCapsuleStyle(isSelected: word == "Series", size: NopeSize.driveWord, idleFill: .none))
                                .disabled(word != "Series")
                        }
                    }
                }
                section("Disabled shutter and switches") {
                    flow {
                        ShutterButton(isEnabled: false) {}
                        Toggle(isOn: .constant(false)) { Text(verbatim: "Exposure Lock (disabled)").nopeRowLabel() }
                            .disabled(true)
                        Toggle(isOn: .constant(true)) { Text(verbatim: "Focus Lock (disabled)").nopeRowLabel() }
                            .disabled(true)
                    }
                }
                section("Disabled, Increase Contrast") {
                    // The system setting has no launch argument, so the UI tests measure these
                    // samples, drawn with the appearance Increase Contrast gives (issue #142).
                    flow {
                        ForEach(DisabledIncreasedContrastSample.Kind.allCases, id: \.self) { kind in
                            DisabledIncreasedContrastSample(kind: kind, isNightMode: isNightMode)
                        }
                    }
                }
                section("Lenses") {
                    HStack(spacing: NopeSpace.xxs) {
                        ForEach(["0.6×", "1×", "2×", "5×"], id: \.self) { lens in
                            Button {} label: { Text(verbatim: lens).font(NopeFont.lens).frame(minWidth: NopeSize.lensItemMinWidth) }
                                .buttonStyle(
                                    NopeCapsuleStyle(isSelected: lens == "1×", size: NopeSize.lensItem, isCompact: true))
                                // A lens without RAW, or during a series (issue #142).
                                .disabled(lens == "2×")
                        }
                    }
                }
            }
            .padding(NopeSpace.m)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .foregroundStyle(NopeColor.label)
        .background(NopeColor.background)
        .environment(
            \.colorScheme,
            ScreenAppearance.colorScheme(isNightMode: false, theme: NopeThemeState.drawn.theme))
        .nightModeStyle(isNightMode)
    }

    /// One titled section.
    ///
    /// - Parameters:
    ///   - title: The section's title.
    ///   - content: The buttons.
    private func section(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: NopeSpace.xs) {
            Text(verbatim: title)
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            content()
        }
    }

    /// Buttons side by side or stacked: side by side only when asked and below the accessibility
    /// text sizes.
    ///
    /// It doesn't use `ViewThatFits`: in the accessibility audit, a row that switched between its
    /// two forms while the audit enlarged the text was reported as "Dynamic Type font sizes are
    /// partially unsupported". A tile fills its width, so `ViewThatFits` also chose the row for
    /// tiles whose values then broke inside a word.
    ///
    /// - Parameters:
    ///   - sideBySide: Whether the buttons go side by side below accessibility text sizes.
    ///   - content: The buttons.
    @ViewBuilder private func flow(sideBySide: Bool = false, @ViewBuilder content: () -> some View) -> some View {
        if sideBySide && !dynamicTypeSize.isAccessibilitySize {
            HStack(spacing: NopeSpace.xs, content: content)
        } else {
            VStack(alignment: .leading, spacing: NopeSpace.xs, content: content)
        }
    }

    /// A manual control of the row.
    ///
    /// - Parameters:
    ///   - look: How the control looks.
    ///   - label: The small name before the value, or `nil`.
    ///   - value: The value.
    ///   - isOpen: Whether its dial is open.
    private func readout(_ look: ManualControlLook, label: String?, value: String, isOpen: Bool) -> some View {
        Button {} label: {
            ManualControlValue(look: look, label: label, text: ReadoutText(value: value), widest: ReadoutText(value: value))
        }
        .buttonStyle(ManualControlStyle(look: look, isOpen: isOpen, isDimmed: false))
    }
}

/// ``ShowControlsButton`` as Increase Contrast draws it, in the gallery: the letter in a circle of
/// ``NopeSize/thumbnail`` with the appearance ``NopeControlAppearance/resolve(isSelected:idleFill:isDestructive:prominence:isEnabled:isNightMode:increaseContrast:isOverPicture:)``
/// gives the filled prominence with Increase Contrast (white with a black label; the night red
/// in night mode), drawn by ``NopeControlBackground`` as ``NopeIconButtonStyle`` draws it. No ring
/// is added.
struct FilledIncreasedContrastSample: View {
    /// Whether the gallery is in night mode.
    let isNightMode: Bool

    /// Creates the sample.
    ///
    /// - Parameter isNightMode: Whether the gallery is in night mode.
    init(isNightMode: Bool) {
        self.isNightMode = isNightMode
    }

    /// The letter in its circle.
    var body: some View {
        let appearance = NopeControlAppearance.resolve(
            isSelected: false, idleFill: .control, prominence: .filled, isNightMode: isNightMode, increaseContrast: true)
        Text(verbatim: "C")
            .font(NopeFont.q)
            .foregroundStyle(appearance.label)
            .frame(width: NopeSize.thumbnail, height: NopeSize.thumbnail)
            .modifier(NopeControlBackground(appearance: appearance, shape: Circle()))
            .contentShape(Circle())
    }
}

/// A disabled control as Increase Contrast draws it, in the gallery (issue #142): the appearance
/// ``NopeControlAppearance/disabled(isSelected:idleFill:isNightMode:increaseContrast:isOverPicture:)`` gives
/// with Increase Contrast, drawn by ``NopeControlBackground`` as the styles draw it. A disabled
/// button each, so the UI tests measure it as a disabled control.
struct DisabledIncreasedContrastSample: View {
    /// Which kind of control the sample is.
    enum Kind: String, CaseIterable, Hashable {
        /// A capsule that isn't selected.
        case capsule = "Capsule"
        /// A capsule that is selected or on.
        case selected = "Selected"
        /// A drive word without a fill.
        case word = "Word"
        /// A destructive capsule, such as Stop.
        case destructive = "Stop"
    }

    /// Which kind of control the sample is.
    let kind: Kind

    /// Whether the gallery is in night mode.
    let isNightMode: Bool

    /// Creates the sample.
    ///
    /// - Parameters:
    ///   - kind: Which kind of control.
    ///   - isNightMode: Whether the gallery is in night mode.
    init(kind: Kind, isNightMode: Bool) {
        self.kind = kind
        self.isNightMode = isNightMode
    }

    /// The appearance the sample draws.
    var appearance: NopeControlAppearance {
        NopeControlAppearance.resolve(
            isSelected: kind == .selected, idleFill: kind == .word ? .none : .control, isDestructive: kind == .destructive,
            isEnabled: false, isNightMode: isNightMode, increaseContrast: true)
    }

    /// The sample's words in its capsule.
    var body: some View {
        let appearance = appearance
        Button {} label: {
            Text(verbatim: "\(kind.rawValue), Increase Contrast")
                .font(NopeFont.status)
                .foregroundStyle(appearance.label)
                .padding(.horizontal, NopeSpace.m)
                .frame(minHeight: NopeSize.capsule)
                .modifier(NopeControlBackground(appearance: appearance, shape: Capsule()))
        }
        .buttonStyle(NopeRowButtonStyle())
        .disabled(true)
        .accessibilityIdentifier("disabledIncreasedContrast.\(kind.rawValue)")
    }
}
#endif
