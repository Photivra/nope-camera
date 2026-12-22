import NopeCore
import SwiftUI

extension QuickControls {
    /// Appearance (issue #138; docs/design/release-1.1.md, 13.5 and 13.10): the one tile 1.1.0
    /// adds to Q, always last. A button tile like Presets: a tap closes Q and opens the
    /// Appearance sheet. It is never on and never disabled (a theme doesn't touch the camera).
    /// The tile shows its symbol and name and no value, so every tile of Q keeps one height in
    /// every theme (decision 69); VoiceOver reads the chosen theme's name as its value, and Q's
    /// list at the accessibility text sizes shows it. Left out in the Lock Screen camera, where
    /// the theme of its settings copy applies (``CameraControlContext/showsAppearance``).
    ///
    /// - Parameter context: The model and settings.
    static func appearance(_ context: CameraControlContext) -> QuickControlItem? {
        guard let isShown = context.showsAppearance else { return nil }
        var item = QuickControlItem(
            id: "appearance", title: AppearanceText.title, systemImage: "paintpalette",
            kind: .button { isShown.wrappedValue = true },
            value: Text(AppearanceText.name(of: context.settings.themeIdentifier)))
        item.showsValueInTile = false
        item.hint = AppearanceText.hint
        return item
    }
}

/// The measures of the theme tiles (docs/design/release-1.1.md, 13.10).
enum ThemeTileMetrics {
    /// A tile's least height: 60 pt.
    static let minimumHeight: CGFloat = 60

    /// The disc at the trailing side that holds the check mark: 22 pt.
    static let disc: CGFloat = 22

    /// The current theme's outline: 3 pt, drawn 3 pt outside the tile.
    static let selectedOutline: CGFloat = 3

    /// A tile's own outline: 1 pt, 2 pt with Increase Contrast.
    static let outline: CGFloat = 1

    /// A tile's own outline with Increase Contrast.
    static let outlineHighContrast: CGFloat = 2

    /// The share of the way from a tile's background to its text color for its own outline: half
    /// and half, so a tile is bounded even where its background equals the sheet's.
    static let outlineShare = 0.5

    /// The columns: two, or one at the accessibility text sizes.
    ///
    /// - Parameter isAccessibilitySize: Whether the text size is an accessibility size.
    /// - Returns: The number of columns.
    static func columns(isAccessibilitySize: Bool) -> Int {
        isAccessibilitySize ? 1 : 2
    }

    /// The tiles in the sheet's order, reading across from the leading side: the sixteen provided
    /// themes, then Custom.
    static let order: [NopeTheme.Identifier] = NopeTheme.provided.map(\.identifier) + [.custom]
}

/// The seventeen theme tiles in two columns (one at the accessibility text sizes), in the design's
/// order, mirrored right to left by the layout.
struct ThemeTileGrid: View {
    /// The person's settings.
    let settings: NopeSettings

    /// The text size, for the number of columns.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Creates the grid.
    ///
    /// - Parameter settings: The person's settings.
    init(settings: NopeSettings) {
        self.settings = settings
    }

    /// The grid.
    var body: some View {
        let columns = ThemeTileMetrics.columns(isAccessibilitySize: dynamicTypeSize.isAccessibilitySize)
        let rows = stride(from: 0, to: ThemeTileMetrics.order.count, by: columns).map {
            Array(ThemeTileMetrics.order[$0..<min($0 + columns, ThemeTileMetrics.order.count)])
        }
        Grid(horizontalSpacing: NopeSpace.s, verticalSpacing: NopeSpace.s) {
            ForEach(rows, id: \.self) { row in
                GridRow {
                    ForEach(row, id: \.self) { identifier in
                        ThemeTile(
                            identifier: identifier, theme: theme(identifier), isSelected: settings.themeIdentifier == identifier
                        ) {
                            // A tap on the current theme does nothing.
                            guard settings.themeIdentifier != identifier else { return }
                            settings.setTheme(identifier)
                        }
                    }
                }
            }
        }
        .padding(.vertical, ThemeTileMetrics.selectedOutline * 2)
    }

    /// A tile's theme: a provided theme, or Custom with the stored colors.
    ///
    /// - Parameter identifier: The tile's theme.
    /// - Returns: The theme.
    private func theme(_ identifier: NopeTheme.Identifier) -> NopeTheme {
        NopeTheme.provided(identifier)
            ?? .custom(background: settings.customColors.background, foreground: settings.customColors.foreground)
    }
}

/// One theme in the Appearance sheet, drawn in its own two colors so the list reads the same
/// whatever colors the app has (docs/design/release-1.1.md, 13.10, "The theme tiles").
///
/// Its fill is the theme's background and its name is in the theme's text color, wrapping
/// between words. The Custom tile can be any two colors, so its name is black or white,
/// whichever has more contrast with its background (`NopeRGB.readableInk`), and a disc in its
/// text color with a ring in the name's color shows the second color. The current theme has a
/// 3 pt outline 3 pt outside the tile, a check mark on the disc and the selected trait. VoiceOver
/// reads the name, as a button.
struct ThemeTile: View {
    /// Which theme the tile is.
    let identifier: NopeTheme.Identifier

    /// The theme's two colors.
    let theme: NopeTheme

    /// Whether it is the chosen theme.
    let isSelected: Bool

    /// Chooses it.
    let choose: () -> Void

    /// Whether Increase Contrast is on, for the 2 pt outline.
    @Environment(\.colorSchemeContrast) private var contrast

    /// Whether Night Mode is on, for the selected outline.
    @Environment(\.isNightMode) private var isNightMode

    /// Creates a tile.
    ///
    /// - Parameters:
    ///   - identifier: Which theme.
    ///   - theme: Its two colors.
    ///   - isSelected: Whether it is the chosen theme.
    ///   - choose: Chooses it.
    init(identifier: NopeTheme.Identifier, theme: NopeTheme, isSelected: Bool, choose: @escaping () -> Void) {
        self.identifier = identifier
        self.theme = theme
        self.isSelected = isSelected
        self.choose = choose
    }

    /// Whether this is the Custom tile, whose colors can be anything.
    private var isCustom: Bool { identifier == .custom }

    /// The name's color: the text color, or for Custom black or white.
    private var nameColor: NopeRGB {
        isCustom ? theme.background.readableInk : theme.foreground
    }

    /// The tile's own outline color: its two colors mixed, or with Increase Contrast its text
    /// color.
    private var outlineColor: NopeRGB {
        contrast == .increased
            ? nameColor : theme.background.mixed(toward: theme.foreground, by: ThemeTileMetrics.outlineShare)
    }

    /// The tile.
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: NopeRadius.small)
        Button(action: choose) {
            HStack(alignment: .center, spacing: NopeSpace.s) {
                Text(AppearanceText.name(of: identifier))
                    .font(NopeFont.tileValue)
                    .foregroundStyle(NopeColor.swatch(nameColor))
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if isSelected || isCustom {
                    disc
                }
            }
            .padding(NopeSpace.s)
            .frame(maxWidth: .infinity, minHeight: ThemeTileMetrics.minimumHeight, maxHeight: .infinity)
            .background(NopeColor.swatch(theme.background), in: shape)
            .overlay {
                shape.strokeBorder(
                    NopeColor.swatch(outlineColor),
                    lineWidth: contrast == .increased ? ThemeTileMetrics.outlineHighContrast : ThemeTileMetrics.outline)
            }
            .overlay {
                if isSelected {
                    RoundedRectangle(cornerRadius: NopeRadius.small + ThemeTileMetrics.selectedOutline * 1.5)
                        .strokeBorder(selectedOutlineColor, lineWidth: ThemeTileMetrics.selectedOutline)
                        .padding(-ThemeTileMetrics.selectedOutline * 2)
                }
            }
            .contentShape(shape)
        }
        .buttonStyle(NopeRowButtonStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(AppearanceText.name(of: identifier)))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier("appearance.theme.\(identifier.rawValue)")
    }

    /// The selected outline's color: the name's color, or in Night Mode the night ink. The
    /// outline is drawn outside the tile, on the page, and Night Mode's red multiply turns a
    /// dark name color (White's black, for example) into black on its black page, so the
    /// current theme had no visible outline there; the night ink shows as the full night red.
    private var selectedOutlineColor: Color {
        isNightMode ? NopeColor.nightInk : NopeColor.swatch(nameColor)
    }

    /// The disc at the trailing side: the text color, holding the check mark on the current
    /// theme. On the Custom tile it is always shown, with a 1 pt ring in the name's color, so the
    /// second color shows even when the two are alike.
    private var disc: some View {
        let fill = isCustom ? theme.foreground : nameColor
        return Circle()
            .fill(NopeColor.swatch(fill))
            .overlay {
                if isCustom {
                    Circle().strokeBorder(NopeColor.swatch(nameColor), lineWidth: ThemeTileMetrics.outline)
                }
            }
            .overlay {
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(NopeColor.swatch(isCustom ? fill.readableInk : theme.background))
                        // The mark stays inside the disc, which can't grow (``ThemeTileMetrics/disc``);
                        // the tile's name and its selected trait carry the choice at larger sizes.
                        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                }
            }
            .frame(width: ThemeTileMetrics.disc, height: ThemeTileMetrics.disc)
            .accessibilityHidden(true)
    }
}
