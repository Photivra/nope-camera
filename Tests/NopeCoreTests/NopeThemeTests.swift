import Foundation
import Testing

@testable import NopeCore

/// The appearance themes (issue #138, part 1; docs/design/release-1.1.md, section 13): the
/// provided themes' values, the contrast rule every provided theme passes, Standard's palette
/// against the 1.0.0 tokens, the stepping rule at black, at white and in between, custom colors
/// clamped to sRGB and round-tripped, and Night Mode resolving to Standard for every theme.
struct NopeThemeTests {
    /// The provided themes other than Standard, and Custom.
    static let themes = NopeTheme.provided + [NopeTheme.custom(background: NopeRGB(hex: 0x123456), foreground: .white)]

    // MARK: The provided themes

    @Test func theProvidedThemesAreTheDecidedOnesInOrder() {
        #expect(NopeTheme.provided.map(\.identifier) == [
            .standard, .hotPink, .green, .red, .blue, .orange, .purpleAndYellow, .white, .gray,
        ])
        #expect(NopeTheme.Identifier.allCases.count == NopeTheme.provided.count + 1)
        #expect(NopeTheme.provided(.custom) == nil)
        for theme in NopeTheme.provided {
            #expect(NopeTheme.provided(theme.identifier) == theme)
        }
    }

    /// The two colors of each provided theme (decision 50, release-1.1.md, 13.4).
    @Test(arguments: [
        (NopeTheme.standard, "#000000", "#FFFFFF"), (.hotPink, "#FF69B4", "#000000"), (.green, "#46552C", "#FFFFFF"),
        (.red, "#A3120F", "#FFFFFF"), (.blue, "#0B3C8C", "#FFFFFF"), (.orange, "#FF8A1F", "#000000"),
        (.purpleAndYellow, "#3F2378", "#FFD60A"), (.white, "#FFFFFF", "#1C1C1E"), (.gray, "#4A4A4A", "#FFFFFF"),
    ])
    func theProvidedColors(theme: NopeTheme, background: String, foreground: String) {
        #expect(theme.background.description == background)
        #expect(theme.foreground.description == foreground)
    }

    @Test func onlyStandardHasASeparateAccent() {
        #expect(NopeTheme.standard.accent?.description == "#40C8E0")
        #expect(NopeTheme.standard.palette.accent.description == "#40C8E0")
        for theme in Self.themes where !theme.isStandard {
            #expect(theme.accent == nil)
            #expect(theme.palette.accent == theme.foreground)
        }
    }

    /// The rule of release-1.1.md, 13.4, held for every provided theme: changing a theme's value
    /// to one that does not pass fails here.
    @Test(arguments: NopeTheme.provided)
    func everyProvidedThemePassesTheContrastRule(theme: NopeTheme) {
        let palette = theme.palette
        let text = palette.label
        #expect(text.contrast(with: palette.background) >= 7, "\(theme.identifier): text on the background")
        #expect(text.contrast(with: palette.row) >= 7, "\(theme.identifier): text on rows")
        #expect(text.contrast(with: palette.controlFill) >= 4.5, "\(theme.identifier): text on buttons")
        #expect(palette.labelSecondary.contrast(with: palette.background) >= 4.5, "\(theme.identifier): secondary")
        #expect(palette.labelSecondary.contrast(with: palette.row) >= 4.5, "\(theme.identifier): secondary on rows")
        #expect(palette.stripIdle.contrast(with: palette.background) >= 4.5, "\(theme.identifier): idle words")
        #expect(palette.selectedLabel.contrast(with: palette.selectedFill) >= 7, "\(theme.identifier): selected")
        #expect(
            palette.selectedLabelSecondary.contrast(with: palette.selectedFill) >= 4.5,
            "\(theme.identifier): selected secondary")
        #expect(palette.accent.contrast(with: palette.background) >= 7, "\(theme.identifier): accent")
    }

    /// The ratios the design lists for each theme (release-1.1.md, 13.4), to two decimals: text on
    /// the background, on rows and on buttons, and the least of secondary text on the background
    /// and on rows.
    @Test(arguments: [
        (NopeTheme.standard, 21.00, 17.04, 12.63, 7.86), (.hotPink, 7.93, 10.47, 12.79, 4.94),
        (.green, 8.09, 11.69, 14.85, 4.85), (.red, 7.92, 11.81, 14.99, 4.54), (.blue, 10.30, 13.84, 16.38, 5.76),
        (.orange, 8.91, 11.41, 13.54, 5.29), (.purpleAndYellow, 8.63, 10.89, 12.26, 4.83),
        (.white, 17.01, 13.63, 11.25, 4.88), (.gray, 8.86, 12.45, 15.33, 5.24),
    ])
    func theRatiosOfTheDesign(theme: NopeTheme, onBackground: Double, onRows: Double, onButtons: Double, secondary: Double) {
        let palette = theme.palette
        func rounded(_ value: Double) -> Double { (value * 100).rounded() / 100 }
        #expect(rounded(palette.label.contrast(with: palette.background)) == onBackground)
        #expect(rounded(palette.label.contrast(with: palette.row)) == onRows)
        #expect(rounded(palette.label.contrast(with: palette.controlFill)) == onButtons)
        let least = min(
            palette.labelSecondary.contrast(with: palette.background), palette.labelSecondary.contrast(with: palette.row))
        #expect(rounded(least) == secondary)
    }

    // MARK: Standard

    /// Standard's palette against the 1.0.0 token values (DesignTokens.swift, tokens.md), token
    /// by token. Two 1.0.0 values are system-tinted grays the function's neutral mixing doesn't
    /// make: the system's rows (`#1C1C1E`, which Standard keeps drawing) and a selected tile's
    /// name (`#3A3A3C`, which Standard keeps drawing); the palette is within 2 of each in every
    /// component.
    @Test func standardsPaletteIsTheTokensOf1_0_0() {
        let palette = NopeTheme.standard.palette
        #expect(palette.background.description == "#000000")  // launchBackground, the camera's black
        #expect(palette.label.description == "#FFFFFF")  // label
        #expect(palette.selectedFill.description == "#FFFFFF")  // selectedFill
        #expect(palette.selectedLabel.description == "#000000")  // selectedLabel
        #expect(palette.controlFill.description == "#333333")  // controlFill, Color(white: 0.2)
        #expect(palette.labelSecondary.description == "#B0B0B0")  // labelSecondary, Color(white: 0.69)
        #expect(palette.stripIdle.description == "#D4D4D4")  // stripIdle, Color(white: 0.83)
        #expect(palette.accent.description == "#40C8E0")  // fact, the system teal in the dark appearance
        #expect(Self.isClose(palette.row, NopeRGB(hex: 0x1C1C1E)))
        #expect(palette.row.description == "#1C1C1C")
        #expect(Self.isClose(palette.selectedLabelSecondary, NopeRGB(hex: 0x3A3A3C)))
        #expect(!NopeTheme.standard.prefersLightAppearance)
        #expect(NopeTheme.standard.isStandard)
    }

    /// Whether two colors are within 2 of each other in every component.
    static func isClose(_ a: NopeRGB, _ b: NopeRGB) -> Bool {
        abs(Int(a.red) - Int(b.red)) <= 2 && abs(Int(a.green) - Int(b.green)) <= 2 && abs(Int(a.blue) - Int(b.blue)) <= 2
    }

    // MARK: The stepping rule

    @Test func atBlackUnderLightTextRowsStepTowardTheText() {
        // Black can't step darker: rows, fills and panels step toward white, as 1.0.0 does.
        let palette = NopeThemePalette(background: .black, foreground: .white)
        #expect(palette.row == NopeRGB.black.mixed(toward: .white, by: 0.11))
        #expect(palette.controlFill == NopeRGB.black.mixed(toward: .white, by: 0.20))
        #expect(palette.panel == NopeRGB.black.mixed(toward: .white, by: 0.06))
    }

    @Test func atWhiteUnderDarkTextRowsStepTowardTheText() {
        let text = NopeRGB(hex: 0x1C1C1E)
        let palette = NopeThemePalette(background: .white, foreground: text)
        #expect(palette.row == NopeRGB.white.mixed(toward: text, by: 0.11))
        #expect(palette.controlFill == NopeRGB.white.mixed(toward: text, by: 0.20))
        #expect(palette.panel == NopeRGB.white.mixed(toward: text, by: 0.06))
        #expect(NopeTheme.white.prefersLightAppearance)
    }

    @Test func inBetweenRowsStepAwayFromTheText() {
        // Hot pink under black text: lighter, toward white.
        let pink = NopeTheme.hotPink.palette
        #expect(pink.row == NopeTheme.hotPink.background.mixed(toward: .white, by: 0.30))
        #expect(pink.controlFill == NopeTheme.hotPink.background.mixed(toward: .white, by: 0.50))
        #expect(pink.panel == NopeTheme.hotPink.background.mixed(toward: .white, by: 0.15))
        #expect(NopeTheme.hotPink.prefersLightAppearance)
        // Blue under white text: darker, toward black.
        let blue = NopeTheme.blue.palette
        #expect(blue.row == NopeTheme.blue.background.mixed(toward: .black, by: 0.30))
        #expect(blue.controlFill == NopeTheme.blue.background.mixed(toward: .black, by: 0.50))
        #expect(blue.panel == NopeTheme.blue.background.mixed(toward: .black, by: 0.15))
        #expect(!NopeTheme.blue.prefersLightAppearance)
    }

    @Test func secondaryTextIsRaisedUntilItKeepsItsContrast() {
        // Red needs 0.71 of the way to white for 4.5:1 on its rows; the others keep 0.69.
        let red = NopeTheme.red
        #expect(red.palette.labelSecondary == red.background.mixed(toward: red.foreground, by: 0.71))
        let below = red.background.mixed(toward: red.foreground, by: 0.70)
        #expect(min(below.contrast(with: red.background), below.contrast(with: red.palette.row)) < 4.5)
        let green = NopeTheme.green
        #expect(green.palette.labelSecondary == green.background.mixed(toward: green.foreground, by: 0.69))
        // Idle words are never fainter than secondary text.
        for theme in NopeTheme.provided {
            #expect(
                theme.palette.stripIdle.contrast(with: theme.background)
                    >= theme.palette.labelSecondary.contrast(with: theme.background))
        }
    }

    @Test func customColorsPassThroughTheSameFunction() {
        let theme = NopeTheme.custom(background: NopeRGB(hex: 0x808080), foreground: NopeRGB(hex: 0x7F7F7F))
        // Not checked (decided): nearly the same gray is kept as given.
        #expect(theme.identifier == .custom)
        #expect(theme.palette == NopeThemePalette(background: theme.background, foreground: theme.foreground))
        #expect(theme.palette.labelSecondary == theme.foreground)  // raised all the way, and still kept
        let same = NopeTheme.custom(background: .black, foreground: .black)
        #expect(same.palette.label == .black)
    }

    // MARK: Colors

    @Test func pickedColorsAreClampedToSRGB() {
        #expect(NopeRGB(clampingRed: 1.2, green: -0.1, blue: 0.5) == NopeRGB(red: 255, green: 0, blue: 128))
        #expect(NopeRGB(clampingRed: .nan, green: .infinity, blue: -.infinity) == NopeRGB(red: 0, green: 255, blue: 0))
        #expect(NopeRGB(clampingRed: 0x40 / 255, green: 0xC8 / 255, blue: 0xE0 / 255) == NopeRGB(hex: 0x40C8E0))
        #expect(NopeRGB(hex: 0xFF40C8E0) == NopeRGB(hex: 0x40C8E0))
    }

    @Test func colorsAndThemesRoundTrip() throws {
        for theme in Self.themes {
            let data = try JSONEncoder().encode(theme)
            #expect(try JSONDecoder().decode(NopeTheme.self, from: data) == theme)
            let picked = NopeRGB(
                clampingRed: theme.foreground.components.red, green: theme.foreground.components.green,
                blue: theme.foreground.components.blue)
            #expect(picked == theme.foreground)
        }
    }

    @Test func theWCAGFormulasFixedPoints() {
        #expect(abs(NopeRGB.white.contrast(with: .black) - 21) < 1e-9)
        #expect(abs(NopeRGB.black.contrast(with: .black) - 1) < 1e-9)
        #expect(abs(NopeRGB(hex: 0xFF0000).relativeLuminance - 0.2126) < 0.0001)
        #expect(NopeRGB(hex: 0x40C8E0).contrast(with: .black) > 10.5)
        #expect(NopeRGB.black.mixed(toward: .white, by: 0.5) == NopeRGB(hex: 0x808080))
        #expect(NopeRGB.black.mixed(toward: .white, by: 2) == .white)
    }

    // MARK: Night Mode

    @Test(arguments: NopeThemeTests.themes)
    func nightModeResolvesToStandard(theme: NopeTheme) {
        #expect(NopeTheme.resolved(chosen: theme, isNightMode: true) == .standard)
        #expect(NopeTheme.resolved(chosen: theme, isNightMode: false) == theme)
    }

    @Test func theDrawnThemeIsStandardUntilAThemeIsChosen() {
        #expect(NopeThemeState.drawn.theme == .standard)
        #expect(NopeThemeState.drawn.palette == NopeTheme.standard.palette)
        // Choosing a theme in Night Mode still draws Standard. Other tests read the drawn theme,
        // so this test never draws anything but Standard.
        NopeThemeState.draw(.hotPink, isNightMode: true)
        #expect(NopeThemeState.drawn.theme == .standard)
        NopeThemeState.draw(.standard, isNightMode: false)
        #expect(NopeThemeState.drawn.theme == .standard)
    }
}
