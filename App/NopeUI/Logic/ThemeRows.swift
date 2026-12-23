import NopeCore

/// One row of the Appearance sheet's themes: a color's name, and a swatch for the theme and for
/// its dark version.
///
/// ``rows(isAccessibilitySize:)`` gives the rows. Each swatch is a button; at the accessibility
/// text sizes, where every row has one theme, the whole row is.
struct ThemeRow: Hashable, Sendable {
    /// The theme whose name the row shows.
    let name: NopeTheme.Identifier

    /// The theme in the Color column, or `nil` for a theme that has only a dark look (Standard).
    let color: NopeTheme.Identifier?

    /// The theme in the Dark column, or `nil` for a theme with no dark version (White).
    let dark: NopeTheme.Identifier?

    /// Creates a row.
    ///
    /// - Parameters:
    ///   - name: The theme whose name the row shows.
    ///   - color: The theme in the Color column, or `nil`.
    ///   - dark: The theme in the Dark column, or `nil`.
    init(name: NopeTheme.Identifier, color: NopeTheme.Identifier?, dark: NopeTheme.Identifier?) {
        self.name = name
        self.color = color
        self.dark = dark
    }

    /// The row's only theme, or `nil` when it has two.
    var onlyTheme: NopeTheme.Identifier? {
        guard color == nil || dark == nil else { return nil }
        return color ?? dark
    }

    /// The row's themes, from the leading side.
    var themes: [NopeTheme.Identifier] { [color, dark].compactMap(\.self) }

    /// The rows of the sixteen provided themes: Standard, White, then one row for each color with
    /// its dark version beside it (decision 193).
    /// ``NopeTheme/provided`` lists them in that order, two by two.
    private static let paired: [ThemeRow] = {
        let colors = NopeTheme.provided.map(\.identifier).dropFirst(2)
        return [
            ThemeRow(name: .standard, color: nil, dark: .standard),
            ThemeRow(name: NopeTheme.Identifier.white, color: NopeTheme.Identifier.white, dark: nil),
        ]
            + stride(from: colors.startIndex, to: colors.endIndex, by: 2).map {
                ThemeRow(name: colors[$0], color: colors[$0], dark: colors[$0 + 1])
            }
    }()

    /// The rows of the provided themes, in the sheet's order. Custom has a row of its own, above
    /// its two colors.
    ///
    /// - Parameter isAccessibilitySize: Whether the text size is an accessibility size: each theme
    ///   then has its own row under its full name, as two swatches leave the name no room.
    /// - Returns: The rows.
    static func rows(isAccessibilitySize: Bool) -> [ThemeRow] {
        guard isAccessibilitySize else { return paired }
        return paired.flatMap(\.themes).map { ThemeRow(name: $0, color: nil, dark: $0) }
    }

    /// The color of the sheet's names: the theme's text color, or black or white, whichever has
    /// more contrast with the rows, when two custom colors are too close to read (under 4.5:1,
    /// WCAG 2.2, 1.4.3), so another theme can always be found.
    ///
    /// - Parameter palette: The palette of the theme drawn.
    /// - Returns: The color.
    static func nameInk(in palette: NopeThemePalette) -> NopeRGB {
        palette.label.contrast(with: palette.row) >= NopeThemePalette.secondaryMinimum ? palette.label : palette.row.readableInk
    }
}
