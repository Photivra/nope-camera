import Foundation
import Observation
import Testing

import NopeCore

@testable import NopeUI

/// Photivra Nope Camera's appearance themes (issue #138, part 1; docs/design/release-1.1.md,
/// section 13; app logic since decision 209, `App/NopeUI/Logic/NopeTheme.swift`): the
/// provided themes' values, the contrast rule every provided theme passes, Standard's palette
/// against the 1.0.0 tokens, the stepping rule at black, at white and in between, custom colors
/// clamped to sRGB and round-tripped, and Night Mode resolving to Standard for every theme.
struct NopeThemeTests {
    /// The provided themes other than Standard, and Custom.
    static let themes = NopeTheme.provided + [NopeTheme.custom(background: NopeRGB(hex: 0x123456), foreground: .white)]

    // MARK: The provided themes

    @Test func theProvidedThemesAreTheDecidedOnesInOrder() {
        // Standard and White, then each theme beside its dark version (1.2.0, decision 193).
        #expect(NopeTheme.provided.map(\.identifier) == [
            .standard, .white, .hotPink, .darkHotPink, .green, .darkGreen, .red, .darkRed, .blue, .darkBlue, .orange,
            .darkOrange, .purpleAndYellow, .darkPurpleAndYellow, .gray, .darkGray,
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
        // The dark themes (issue #257; docs/design/release-1.2.md, 9.1).
        (.darkHotPink, "#33051E", "#FFFFFF"), (.darkGreen, "#141A0A", "#FFFFFF"), (.darkRed, "#2E0504", "#FFFFFF"),
        (.darkBlue, "#031330", "#FFFFFF"), (.darkOrange, "#331A02", "#FFFFFF"),
        (.darkPurpleAndYellow, "#150A2B", "#FFD60A"), (.darkGray, "#1A1A1A", "#FFFFFF"),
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
        for ground in palette.secondaryGrounds {
            #expect(palette.labelSecondary.contrast(with: ground) >= 4.5, "\(theme.identifier): secondary on \(ground)")
        }
        #expect(palette.stripIdle.contrast(with: palette.background) >= 4.5, "\(theme.identifier): idle words")
        #expect(palette.selectedLabel.contrast(with: palette.selectedFill) >= 7, "\(theme.identifier): selected")
        #expect(
            palette.selectedLabelSecondary.contrast(with: palette.selectedFill) >= 4.5,
            "\(theme.identifier): selected secondary")
        #expect(palette.accent.contrast(with: palette.background) >= 7, "\(theme.identifier): accent")
    }

    /// The ratios the design lists for each theme (release-1.1.md, 13.4), to two decimals: text on
    /// the background, on rows and on buttons, the least of secondary text on the background and
    /// on rows, and the least of secondary text on every color it is drawn on (the button fill
    /// and the backing at its worst over white and over black included).
    @Test(arguments: [
        (NopeTheme.standard, 21.00, 17.04, 12.63, 7.86, 5.83), (.hotPink, 7.93, 10.47, 12.79, 4.94, 4.61),
        (.green, 8.09, 11.69, 14.85, 5.04, 4.57), (.red, 7.92, 11.81, 14.99, 4.54, 4.54),
        (.blue, 10.30, 13.84, 16.38, 5.76, 5.09), (.orange, 8.91, 11.41, 13.54, 5.29, 4.86),
        (.purpleAndYellow, 8.63, 10.89, 12.26, 5.43, 4.59), (.white, 17.01, 13.63, 11.25, 5.60, 4.62),
        (.gray, 8.86, 12.45, 15.33, 5.24, 4.62),
        // The dark themes: plan 1.2.0-developer-base.md, 5.10.
        (.darkHotPink, 17.78, 13.59, 9.99, 6.67, 4.90), (.darkGreen, 17.77, 12.99, 9.42, 6.49, 4.71),
        (.darkRed, 18.43, 14.18, 10.42, 6.88, 5.06), (.darkBlue, 18.43, 13.77, 10.12, 6.76, 4.97),
        (.darkOrange, 16.29, 11.83, 8.63, 6.18, 4.51), (.darkPurpleAndYellow, 13.40, 10.96, 8.53, 5.89, 4.58),
        (.darkGray, 17.40, 12.63, 9.15, 6.37, 4.61),
    ])
    func theRatiosOfTheDesign(
        theme: NopeTheme, onBackground: Double, onRows: Double, onButtons: Double, secondary: Double,
        secondaryEverywhere: Double
    ) {
        let palette = theme.palette
        func rounded(_ value: Double) -> Double { (value * 100).rounded() / 100 }
        #expect(rounded(palette.label.contrast(with: palette.background)) == onBackground)
        #expect(rounded(palette.label.contrast(with: palette.row)) == onRows)
        #expect(rounded(palette.label.contrast(with: palette.controlFill)) == onButtons)
        let least = min(
            palette.labelSecondary.contrast(with: palette.background), palette.labelSecondary.contrast(with: palette.row))
        #expect(rounded(least) == secondary)
        let everywhere = palette.secondaryGrounds.map { palette.labelSecondary.contrast(with: $0) }.min() ?? 0
        #expect(rounded(everywhere) == secondaryEverywhere)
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
        // 0.12 of the way to the text color; not drawn, since Standard keeps the system's separator.
        #expect(palette.separator.description == "#373737")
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

    /// The dark themes (issue #257; plan 1.2.0-developer-base.md, 5.10): each is between 1.11:1
    /// and 1.29:1 against black (decision 195); none has room to step away from its text, so
    /// rows, fills and panels step toward it, as Standard's do, and rows stand 1.22:1 to 1.38:1
    /// from the background. Dark Purple's rows, mixed toward yellow, are the muted `#2F2027`.
    @Test(arguments: [
        (NopeTheme.darkHotPink, "#492037"), (.darkGreen, "#2E3325"), (.darkRed, "#452020"), (.darkBlue, "#1F2D47"),
        (.darkOrange, "#49331E"), (.darkPurpleAndYellow, "#2F2027"), (.darkGray, "#333333"),
    ])
    func darkThemesStepTowardTheirText(theme: NopeTheme, row: String) {
        let black = theme.background.contrast(with: .black)
        #expect(black >= 1.11 && black <= 1.29, "\(theme.identifier): \(black) against black")
        let away = theme.background.mixed(toward: .black, by: NopeThemePalette.rowStepAway)
        #expect(away.contrast(with: theme.background) < NopeThemePalette.minimumStep)
        let palette = theme.palette
        #expect(palette.row.description == row, "\(theme.identifier)")
        #expect(palette.row == theme.background.mixed(toward: theme.foreground, by: NopeThemePalette.rowStepToward))
        #expect(palette.controlFill == theme.background.mixed(toward: theme.foreground, by: NopeThemePalette.fillStepToward))
        #expect(palette.panel == theme.background.mixed(toward: theme.foreground, by: NopeThemePalette.panelStepToward))
        let step = palette.row.contrast(with: theme.background)
        #expect(step >= 1.22 && step <= 1.38, "\(theme.identifier): rows at \(step)")
        #expect(!theme.prefersLightAppearance)
        #expect(theme.accent == nil)
    }

    @Test func secondaryTextIsRaisedUntilItKeepsItsContrast() {
        // Red needs 0.71 of the way to white for 4.5:1 on its rows; the others keep 0.69.
        let red = NopeTheme.red
        #expect(red.palette.labelSecondary == red.background.mixed(toward: red.foreground, by: 0.71))
        let below = red.background.mixed(toward: red.foreground, by: 0.70)
        #expect(min(below.contrast(with: red.background), below.contrast(with: red.palette.row)) < 4.5)
        // Green, White and Purple and Yellow are raised for the button fill and the backing over
        // the picture: 0.71, 0.73 and 0.75. The others keep 0.69.
        for (theme, share) in [
            (NopeTheme.green, 0.71), (.white, 0.73), (.purpleAndYellow, 0.75), (.standard, 0.69), (.hotPink, 0.69),
            (.blue, 0.69), (.orange, 0.69), (.gray, 0.69),
            // The dark themes: Dark Orange and Dark Purple are raised for the backing over the
            // picture.
            (.darkHotPink, 0.69), (.darkGreen, 0.69), (.darkRed, 0.69), (.darkBlue, 0.69), (.darkOrange, 0.70),
            (.darkPurpleAndYellow, 0.72), (.darkGray, 0.69),
        ] {
            let palette = theme.palette
            #expect(palette.labelSecondary == theme.background.mixed(toward: theme.foreground, by: share))
            guard share > 0.69 else { continue }
            let one = theme.background.mixed(toward: theme.foreground, by: share - 0.01)
            #expect(palette.secondaryGrounds.contains { one.contrast(with: $0) < 4.5 }, "\(theme.identifier)")
        }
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

    /// Two colors too close to read are drawn exactly as chosen, never in black or white instead
    /// (the maintainer's decision of 2026-12-23): the theme drawn, and every color of its palette
    /// that is the text color.
    @Test(arguments: [(0x2B3A17, 0x000000), (0x808080, 0x808080), (0xFFFFFF, 0xFFFF00)] as [(UInt32, UInt32)])
    func customColorsAreNeverReplaced(background: UInt32, foreground: UInt32) {
        let chosen = NopeTheme.custom(background: NopeRGB(hex: background), foreground: NopeRGB(hex: foreground))
        let drawn = NopeTheme.resolved(chosen: chosen, isNightMode: false)
        #expect(drawn == chosen)
        #expect(drawn.palette.background == NopeRGB(hex: background))
        for color in [drawn.palette.label, drawn.palette.accent, drawn.palette.selectedFill] {
            #expect(color == NopeRGB(hex: foreground))
        }
    }

    // MARK: Colors

    /// A stored provided theme is read by its identifier: its stored colors are ignored, so it
    /// always has this version's colors. Custom keeps its stored colors; a stored Custom without
    /// them, or an unknown identifier, is an error.
    @Test func aStoredProvidedThemeTakesItsCurrentColors() throws {
        let decoder = JSONDecoder()
        let altered = Data(
            #"{"identifier":"hotPink","background":{"red":1,"green":2,"blue":3},"foreground":{"red":4,"green":5,"blue":6}}"#
                .utf8)
        #expect(try decoder.decode(NopeTheme.self, from: altered) == .hotPink)
        let bare = Data(#"{"identifier":"standard"}"#.utf8)
        #expect(try decoder.decode(NopeTheme.self, from: bare) == .standard)
        let custom = Data(
            #"{"identifier":"custom","background":{"red":1,"green":2,"blue":3},"foreground":{"red":4,"green":5,"blue":6},"accent":{"red":7,"green":8,"blue":9}}"#
                .utf8)
        let decoded = try decoder.decode(NopeTheme.self, from: custom)
        #expect(decoded == .custom(background: NopeRGB(red: 1, green: 2, blue: 3), foreground: NopeRGB(red: 4, green: 5, blue: 6)))
        #expect(decoded.accent == nil)
        #expect(throws: DecodingError.self) { try decoder.decode(NopeTheme.self, from: Data(#"{"identifier":"custom"}"#.utf8)) }
        #expect(throws: DecodingError.self) { try decoder.decode(NopeTheme.self, from: Data(#"{"identifier":"teal"}"#.utf8)) }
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

    // MARK: Separators, the filled marks and readable ink (release-1.1.md, 13.11 and 13.12)

    /// Separators are the text color mixed 0.12 into the row color, in every theme and Custom.
    @Test(arguments: NopeThemeTests.themes)
    func separatorsAreTheTextColorMixedIntoTheRows(theme: NopeTheme) {
        let palette = theme.palette
        #expect(palette.separator == palette.row.mixed(toward: palette.label, by: 0.12))
        #expect(palette.separator != palette.row || palette.row == palette.label)
    }

    @Test func theFilledMarksHaveTheirFixedColorsAndContrast() {
        func rounded(_ value: Double) -> Double { (value * 100).rounded() / 100 }
        #expect(NopeMarkColors.warningFill.description == "#FF9F0A")
        #expect(NopeMarkColors.stopFill.description == "#FF7169")
        #expect(NopeMarkColors.ink == .black)
        #expect(rounded(NopeMarkColors.ink.contrast(with: NopeMarkColors.warningFill)) == 10.22)
        #expect(rounded(NopeMarkColors.ink.contrast(with: NopeMarkColors.stopFill)) == 7.82)
    }

    /// Black or white, whichever has more contrast: never under 4.58:1, whatever the color.
    @Test func readableInkIsBlackOrWhiteWhicheverHasMoreContrast() {
        #expect(NopeRGB.white.readableInk == .black)
        #expect(NopeRGB.black.readableInk == .white)
        #expect(NopeRGB(hex: 0x767676).readableInk == .black)  // 4.62:1 against white's 4.54:1
        #expect(NopeRGB(hex: 0x757575).readableInk == .white)  // 4.60:1 against black's 4.56:1
        #expect(NopeTheme.hotPink.background.readableInk == .black)
        #expect(NopeTheme.blue.background.readableInk == .white)
        var least = 21.0
        for red in stride(from: 0, through: 255, by: 15) {
            for green in stride(from: 0, through: 255, by: 15) {
                for blue in stride(from: 0, through: 255, by: 15) {
                    let color = NopeRGB(red: UInt8(red), green: UInt8(green), blue: UInt8(blue))
                    let ink = color.readableInk
                    let other: NopeRGB = ink == .black ? .white : .black
                    #expect(color.contrast(with: ink) >= color.contrast(with: other))
                    least = min(least, color.contrast(with: ink))
                }
            }
        }
        for gray in 0...255 {
            let color = NopeRGB(red: UInt8(gray), green: UInt8(gray), blue: UInt8(gray))
            least = min(least, color.contrast(with: color.readableInk))
        }
        #expect(least >= 4.58)
    }

    // MARK: Night Mode

    @Test(arguments: NopeThemeTests.themes)
    func nightModeResolvesToStandard(theme: NopeTheme) {
        #expect(NopeTheme.resolved(chosen: theme, isNightMode: true) == .standard)
        #expect(NopeTheme.resolved(chosen: theme, isNightMode: false) == theme)
    }

    @MainActor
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

    // MARK: Disabled controls (issue #142; release-1.1.md, 18.1; decision 51)

    /// The design's table for each provided theme: the dimmed fill, the disabled color and its
    /// share, and the Increase Contrast color and its share.
    @Test(arguments: [
        (NopeTheme.standard, "#141414", "#6B6B6B", "#878787"), (.hotPink, "#FF87C3", "#7D3358", "#54233B"),
        (.green, "#384423", "#9DA58F", "#C2C7B9"), (.red, "#830E0C", "#D69493", "#E5BDBC"),
        (.blue, "#093070", "#7490BD", "#9DB1D1"), (.orange, "#FFA14C", "#804510", "#59300B"),
        (.purpleAndYellow, "#331C60", "#9F7C41", "#C29D2D"), (.white, "#EDEDED", "#808081", "#656566"),
        (.gray, "#3B3B3B", "#9B9B9B", "#BCBCBC"),
        (.darkHotPink, "#431930", "#8D7381", "#A7949E"), (.darkGreen, "#272C1E", "#7B7F76", "#9A9D96"),
        (.darkRed, "#3F1918", "#8A7372", "#A39191"), (.darkBlue, "#172640", "#727B8B", "#9097A4"),
        (.darkOrange, "#432C16", "#918376", "#ABA197"), (.darkPurpleAndYellow, "#281A28", "#886E1B", "#A88B16"),
        (.darkGray, "#2C2C2C", "#7F7F7F", "#9D9D9D"),
    ])
    func theDisabledColorsOfTheDesign(theme: NopeTheme, fill: String, label: String, highContrast: String) {
        let palette = theme.palette
        #expect(palette.disabledFill.description == fill, "\(theme.identifier)")
        #expect(palette.disabledLabel.description == label, "\(theme.identifier)")
        #expect(palette.disabledLabelHighContrast.description == highContrast, "\(theme.identifier)")
    }

    /// The ratios the design lists, to two decimals: the disabled color on the background, on
    /// rows and on the dimmed fill, then the same for the Increase Contrast color.
    @Test(arguments: [
        (NopeTheme.standard, [3.94, 3.20, 3.46], [5.85, 4.74, 5.13]),
        (.hotPink, [3.19, 4.21, 3.82], [4.72, 6.23, 5.66]), (.green, [3.16, 4.57, 4.07], [4.69, 6.77, 6.02]),
        (.red, [3.21, 4.79, 4.19], [4.65, 6.94, 6.07]), (.blue, [3.17, 4.26, 3.88], [4.73, 6.35, 5.78]),
        (.orange, [3.21, 4.11, 3.77], [4.81, 6.16, 5.64]),
        (.purpleAndYellow, [3.15, 3.98, 3.68], [4.73, 5.97, 5.53]),
        (.white, [3.95, 3.16, 3.37], [5.82, 4.67, 4.97]), (.gray, [3.19, 4.48, 4.03], [4.67, 6.56, 5.90]),
        (.darkHotPink, [4.15, 3.17, 3.45], [6.24, 4.77, 5.19]), (.darkGreen, [4.35, 3.18, 3.51], [6.46, 4.72, 5.21]),
        (.darkRed, [4.19, 3.23, 3.50], [6.16, 4.74, 5.15]), (.darkBlue, [4.32, 3.23, 3.55], [6.27, 4.69, 5.15]),
        (.darkOrange, [4.43, 3.22, 3.55], [6.42, 4.66, 5.14]),
        (.darkPurpleAndYellow, [3.87, 3.16, 3.38], [5.74, 4.69, 5.02]),
        (.darkGray, [4.35, 3.16, 3.49], [6.42, 4.66, 5.15]),
    ])
    func theDisabledRatiosOfTheDesign(theme: NopeTheme, normal: [Double], increased: [Double]) {
        let palette = theme.palette
        let grounds = [palette.background, palette.row, palette.disabledFill]
        func rounded(_ value: Double) -> Double { (value * 100).rounded() / 100 }
        #expect(grounds.map { rounded(palette.disabledLabel.contrast(with: $0)) } == normal, "\(theme.identifier)")
        #expect(
            grounds.map { rounded(palette.disabledLabelHighContrast.contrast(with: $0)) } == increased,
            "\(theme.identifier)")
    }

    /// The floors with their margin, held in every provided theme: 3.15:1, and 4.65:1 with
    /// Increase Contrast, on the background, on rows and on the dimmed fill. A selected control
    /// that is disabled is filled with the disabled color under the background color, which has
    /// the same ratio.
    @Test(arguments: NopeTheme.provided)
    func everyProvidedThemeKeepsTheDisabledFloor(theme: NopeTheme) {
        let palette = theme.palette
        for ground in [palette.background, palette.row, palette.disabledFill] {
            #expect(palette.disabledLabel.contrast(with: ground) >= NopeThemePalette.disabledMinimum, "\(theme.identifier)")
            #expect(
                palette.disabledLabelHighContrast.contrast(with: ground) >= NopeThemePalette.disabledHighContrastMinimum,
                "\(theme.identifier)")
        }
        #expect(palette.selectedLabel.contrast(with: palette.disabledLabel) >= NopeThemePalette.disabledMinimum)
        // Disabled stays dimmer than enabled text.
        #expect(palette.disabledLabel.contrast(with: palette.background) < palette.label.contrast(with: palette.background))
        #expect(
            palette.disabledLabelHighContrast.contrast(with: palette.background)
                < palette.label.contrast(with: palette.background))
    }

    /// The constants of the design: the fill's share and the two floors with their margin.
    @Test func theDisabledConstants() {
        #expect(NopeThemePalette.disabledFillShare == 0.40)
        #expect(NopeThemePalette.disabledMinimum == 3.15)
        #expect(NopeThemePalette.disabledHighContrastMinimum == 4.65)
    }

    /// Two custom colors too close for any share to reach the floor: the share ends at 1.00,
    /// the text color itself (release-1.1.md, 18.1; custom colors are not checked).
    @Test func customColorsTooCloseEndAtTheTextColor() {
        let gray = NopeRGB(hex: 0x777777)
        let near = NopeRGB(hex: 0x787878)
        let palette = NopeTheme.custom(background: gray, foreground: near).palette
        #expect(palette.disabledLabel == near)
        #expect(palette.disabledLabelHighContrast == near)
        #expect(
            NopeThemePalette.smallestShare(from: gray, toward: near, on: [gray], keeping: NopeThemePalette.disabledMinimum)
                == 100)
        // A share of 0 when the background itself keeps the floor on every ground.
        #expect(NopeThemePalette.smallestShare(from: .white, toward: .black, on: [.black], keeping: 3) == 0)
    }

    // MARK: Redrawing without rebuilding (release-1.1.md, 13.12, item 1)

    /// Whether an observation's change handler ran. Set from the handler, which may run on
    /// another thread.
    final class Fired: @unchecked Sendable {
        /// Guards `value`.
        private let lock = NSLock()

        /// Whether it fired.
        private var value = false

        /// Records that the handler ran.
        func fire() { lock.withLock { value = true } }

        /// Whether the handler ran.
        var didFire: Bool { lock.withLock { value } }
    }

    /// Reads the store's drawn theme inside an observation, as a SwiftUI body reading a token
    /// does, then runs `change`.
    ///
    /// - Parameters:
    ///   - store: The store.
    ///   - change: What to do after the tracked read.
    /// - Returns: Whether the tracked read was invalidated.
    @MainActor
    static func invalidates(_ store: NopeThemeState.Store, _ change: () -> Void) -> Bool {
        let fired = Fired()
        withObservationTracking {
            _ = store.drawn
        } onChange: {
            fired.fire()
        }
        change()
        return fired.didFire
    }

    /// A tracked read of the drawn theme is invalidated when the drawn theme changes, and only
    /// then, so a view that reads a token is drawn again in the new colors without a new identity.
    /// The test uses a store of its own, so the other tests keep drawing Standard.
    @MainActor
    @Test func aThemeChangeInvalidatesATrackedRead() {
        let store = NopeThemeState.Store()
        #expect(store.drawn.theme == .standard)
        #expect(Self.invalidates(store) { store.draw(.hotPink, isNightMode: false) })
        #expect(store.drawn.theme == .hotPink)
        #expect(store.drawn.palette == NopeTheme.hotPink.palette)
        // The same theme again changes nothing, so nothing is drawn again.
        #expect(!Self.invalidates(store) { store.draw(.hotPink, isNightMode: false) })
        // Night Mode draws Standard: a change.
        #expect(Self.invalidates(store) { store.draw(.hotPink, isNightMode: true) })
        #expect(store.drawn.theme == .standard)
        // Another theme chosen while Night Mode is on still draws Standard: no change.
        #expect(!Self.invalidates(store) { store.draw(.white, isNightMode: true) })
        #expect(Self.invalidates(store) { store.draw(.white, isNightMode: false) })
        #expect(store.drawn.theme == .white)
    }

    @Test func theTokensReadTheSharedStore() {
        #expect(NopeThemeState.shared.drawn == NopeThemeState.drawn)
    }
}

/// The disabled row names drawn on the system's own rows with Standard (#142, option (a)).
struct SystemRowDisabledLabelTests {
    /// Each appearance and setting gives the worked-out color.
    @Test(arguments: [
        (false, false, 0x878787), (false, true, 0x666666), (true, false, 0x787878), (true, true, 0xA1A1A1),
    ] as [(Bool, Bool, UInt32)])
    func theValues(isDark: Bool, increaseContrast: Bool, hex: UInt32) {
        #expect(NopeThemePalette.systemRowDisabledLabel(isDark: isDark, increaseContrast: increaseContrast) == NopeRGB(hex: hex))
    }

    /// Every value keeps its floor, with the margin, on every one of the system's grounds.
    @Test(arguments: [false, true], [false, true])
    func theFloorsHold(isDark: Bool, increaseContrast: Bool) {
        let color = NopeThemePalette.systemRowDisabledLabel(isDark: isDark, increaseContrast: increaseContrast)
        let floor = increaseContrast ? NopeThemePalette.disabledHighContrastMinimum : NopeThemePalette.disabledMinimum
        let grounds = NopeThemePalette.systemRowGrounds(isDark: isDark, increaseContrast: increaseContrast)
        for ground in grounds {
            #expect(color.contrast(with: ground) >= floor)
        }
    }

    /// The grounds are the system's colors, which Increase Contrast changes: a lighter row in the
    /// dark appearance and a darker page in the light one.
    @Test func theGrounds() {
        #expect(NopeThemePalette.systemRowGroundsLight == [.white, NopeRGB(hex: 0xF2F2F7)])
        #expect(NopeThemePalette.systemRowGroundsDark == [.black, NopeRGB(hex: 0x1C1C1E), NopeRGB(hex: 0x2C2C2E)])
        #expect(NopeThemePalette.systemRowGroundsLightHighContrast == [.white, NopeRGB(hex: 0xEBEBF0)])
        #expect(
            NopeThemePalette.systemRowGroundsDarkHighContrast == [.black, NopeRGB(hex: 0x242426), NopeRGB(hex: 0x363638)])
        #expect(NopeThemePalette.systemRowGrounds(isDark: false, increaseContrast: false) == NopeThemePalette.systemRowGroundsLight)
        #expect(
            NopeThemePalette.systemRowGrounds(isDark: false, increaseContrast: true)
                == NopeThemePalette.systemRowGroundsLightHighContrast)
        #expect(NopeThemePalette.systemRowGrounds(isDark: true, increaseContrast: false) == NopeThemePalette.systemRowGroundsDark)
        #expect(
            NopeThemePalette.systemRowGrounds(isDark: true, increaseContrast: true)
                == NopeThemePalette.systemRowGroundsDarkHighContrast)
    }

    /// The colors worked out on the grounds without Increase Contrast fall short on a sheet's
    /// row with it (`#363638`), which is why the setting has grounds of its own.
    @Test func increaseContrastNeedsItsOwnGrounds() {
        #expect(NopeRGB(hex: 0x969696).contrast(with: NopeRGB(hex: 0x363638)) < 4.5)
        #expect(
            NopeThemePalette.systemRowDisabledLabel(isDark: true, increaseContrast: true)
                .contrast(with: NopeRGB(hex: 0x363638)) >= NopeThemePalette.disabledHighContrastMinimum)
    }
}
