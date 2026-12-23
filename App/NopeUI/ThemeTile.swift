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

/// The measures of the Appearance sheet's rows and swatches.
enum ThemeSwatchMetrics {
    /// A row's least height: 46 pt, so that every theme and Custom's colors fit one screen of a
    /// large iPhone, and above the 44 pt target.
    static let rowHeight: CGFloat = 46

    /// The width of a swatch's column, which is its button's width: 72 pt.
    static let column: CGFloat = 72

    /// A swatch's width: 62 pt, which leaves the current theme's outline room in its column.
    static let width: CGFloat = 62

    /// A swatch's height: 30 pt.
    static let height: CGFloat = 30

    /// The well that shows one of the two custom colors: 26 pt.
    static let well: CGFloat = 26

    /// The current theme's outline: 3 pt.
    static let selectedOutline: CGFloat = 3

    /// The gap between a swatch and the current theme's outline: 2 pt.
    static let selectedGap: CGFloat = 2

    /// A swatch's own outline: 1 pt, 2 pt with Increase Contrast.
    static let outline: CGFloat = 1

    /// A swatch's own outline with Increase Contrast.
    static let outlineHighContrast: CGFloat = 2

    /// The share of the way from a swatch's background to its text color for its own outline:
    /// half and half, so a swatch is bounded even where its background equals the row's.
    static let outlineShare = 0.5
}

/// A row of the Appearance sheet for one color: its name, then a swatch for the theme and one
/// for its dark version, each in its column.
///
/// Every theme is one tap on its swatch, a button named with the theme's full name ("Dark Pink").
/// The row's name is an element of its own for VoiceOver: hidden, the accessibility audit
/// reported it as text on the screen that no element holds. At the accessibility text sizes a row
/// has one theme (``ThemeRow/rows(isAccessibilitySize:)``) and is a button as a whole.
struct ThemeRowView: View {
    /// The row.
    let row: ThemeRow

    /// The person's settings.
    let settings: NopeSettings

    /// The text size: at the accessibility sizes the whole row is the button.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Creates the row.
    ///
    /// - Parameters:
    ///   - row: The row.
    ///   - settings: The person's settings.
    init(row: ThemeRow, settings: NopeSettings) {
        self.row = row
        self.settings = settings
    }

    /// The row.
    var body: some View {
        if dynamicTypeSize.isAccessibilitySize, let only = row.onlyTheme {
            ThemeButton(identifier: only, settings: settings) { swatch in
                HStack(spacing: 0) {
                    name
                    swatch
                }
            }
        } else {
            HStack(spacing: 0) {
                name
                column(row.color)
                column(row.dark)
            }
        }
    }

    /// A column of the row: a theme's swatch, or its empty place.
    ///
    /// - Parameter identifier: The theme, or `nil` when the row has none in this column.
    @ViewBuilder private func column(_ identifier: NopeTheme.Identifier?) -> some View {
        if let identifier {
            ThemeButton(identifier: identifier, settings: settings) { $0 }
        } else {
            Color.clear
                .frame(width: ThemeSwatchMetrics.column, height: 1)
                .accessibilityHidden(true)
        }
    }

    /// The color's name.
    private var name: some View {
        Text(AppearanceText.name(of: row.name))
            .appearanceName()
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The button that chooses a theme, around its swatch.
struct ThemeButton<Label: View>: View {
    /// Which theme.
    let identifier: NopeTheme.Identifier

    /// The person's settings.
    let settings: NopeSettings

    /// What the button shows, given the theme's swatch.
    let label: (ThemeSwatch) -> Label

    /// Creates the button.
    ///
    /// - Parameters:
    ///   - identifier: Which theme.
    ///   - settings: The person's settings.
    ///   - label: What the button shows, given the theme's swatch.
    init(identifier: NopeTheme.Identifier, settings: NopeSettings, @ViewBuilder label: @escaping (ThemeSwatch) -> Label) {
        self.identifier = identifier
        self.settings = settings
        self.label = label
    }

    /// The button. A tap on the current theme does nothing.
    var body: some View {
        let isSelected = settings.themeIdentifier == identifier
        let theme =
            NopeTheme.provided(identifier)
            ?? .custom(background: settings.customColors.background, foreground: settings.customColors.foreground)
        Button {
            guard !isSelected else { return }
            settings.setTheme(identifier)
        } label: {
            label(ThemeSwatch(theme: theme, isSelected: isSelected))
                .frame(minHeight: ThemeSwatchMetrics.rowHeight)
                .contentShape(.rect)
        }
        .buttonStyle(NopeRowButtonStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(AppearanceText.name(of: identifier)))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier("appearance.theme.\(identifier.rawValue)")
    }
}

/// A theme drawn in its own two colors, so the list reads the same whatever colors the app has:
/// a capsule in the theme's background with sample letters in its text color.
///
/// Custom can be any two colors, so its letters are black or white, whichever has more contrast
/// (`NopeRGB.readableInk`); its two colors are in the rows under it. The current theme has a
/// check mark in place of the letters and an outline around the capsule.
struct ThemeSwatch: View {
    /// The theme.
    let theme: NopeTheme

    /// Whether it is the chosen theme.
    let isSelected: Bool

    /// Whether Increase Contrast is on, for the 2 pt outline.
    @Environment(\.colorSchemeContrast) private var contrast

    /// Whether Night Mode is on, for the selected outline.
    @Environment(\.isNightMode) private var isNightMode

    /// Creates a swatch.
    ///
    /// - Parameters:
    ///   - theme: The theme.
    ///   - isSelected: Whether it is the chosen theme.
    init(theme: NopeTheme, isSelected: Bool) {
        self.theme = theme
        self.isSelected = isSelected
    }

    /// The letters' color: the text color, or for Custom black or white.
    private var ink: NopeRGB {
        theme.identifier == .custom ? theme.background.readableInk : theme.foreground
    }

    /// The swatch's own outline color: its two colors mixed, or with Increase Contrast its
    /// letters' color.
    private var outlineColor: NopeRGB {
        contrast == .increased ? ink : theme.background.mixed(toward: theme.foreground, by: ThemeSwatchMetrics.outlineShare)
    }

    /// The swatch, in its column.
    var body: some View {
        // Sample letters as a symbol, which the system draws in the reader's own script.
        Image(systemName: isSelected ? "checkmark" : "textformat")
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(NopeColor.swatch(ink))
            // The capsule can't grow; the row's name carries the theme at larger sizes.
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .frame(width: ThemeSwatchMetrics.width, height: ThemeSwatchMetrics.height)
            .background(NopeColor.swatch(theme.background), in: .capsule)
            .overlay {
                Capsule().strokeBorder(
                    NopeColor.swatch(outlineColor),
                    lineWidth: contrast == .increased ? ThemeSwatchMetrics.outlineHighContrast : ThemeSwatchMetrics.outline)
            }
            .overlay {
                if isSelected {
                    Capsule()
                        .strokeBorder(selectedOutlineColor, lineWidth: ThemeSwatchMetrics.selectedOutline)
                        .padding(-(ThemeSwatchMetrics.selectedOutline + ThemeSwatchMetrics.selectedGap))
                }
            }
            .frame(width: ThemeSwatchMetrics.column)
            .accessibilityHidden(true)
    }

    /// The current theme's outline, drawn on the row: the color of the row's name, or in Night
    /// Mode the night ink, which the red multiply shows as the full night red.
    private var selectedOutlineColor: AnyShapeStyle {
        isNightMode ? AnyShapeStyle(NopeColor.nightInk) : NopeColor.appearanceName
    }
}

extension NopeColor {
    /// The color of names in the Appearance sheet: the system's label color with Standard, which
    /// follows the light or dark setting; otherwise ``ThemeRow/nameInk(in:)``.
    static var appearanceName: AnyShapeStyle {
        let drawn = NopeThemeState.drawn
        return drawn.theme.isStandard ? AnyShapeStyle(.primary) : AnyShapeStyle(swatch(ThemeRow.nameInk(in: drawn.palette)))
    }
}

extension View {
    /// Draws a name of the Appearance sheet so that it can be read under any two custom colors;
    /// in the disabled color while its row is disabled.
    func appearanceName() -> some View {
        nopeRowLabel(enabledStyle: NopeColor.appearanceName)
    }

    /// The Appearance sheet's row measures: its least height and the swatches near the row's
    /// trailing edge.
    func appearanceRow() -> some View {
        frame(minHeight: ThemeSwatchMetrics.rowHeight)
            .listRowInsets(.vertical, 0)
            .listRowInsets(.trailing, NopeSpace.xs)
    }
}
