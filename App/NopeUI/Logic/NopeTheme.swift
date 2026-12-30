import Foundation
import NopeCore
import Observation

// Appearance themes (issue #138; docs/design/release-1.1.md, section 13): a theme is two colors,
// a background and one color for text and buttons, and every other color of the interface is
// worked out from the two by one pure function, ``NopeThemePalette/init(background:foreground:accent:)``.
// This file and App/NopeUI/DesignTokens.swift are the only places a color value is written
// (scripts/check-architecture.sh, "Color literals").
//
// The themes are Photivra Nope Camera's own, not the package's (decision 209): the package
// stores the chosen theme as an open identifier (`AppearanceIdentifier`) and the person's two
// custom colors (`NopeRGB`), and this file says what each identifier means. Like
// DesignTokens.swift, it is compiled into the NopeUI framework and into the app, the controls
// and the watch app, which read the tokens; it imports only Foundation, Observation and NopeCore.
// It is app logic under the coverage gate (App/NopeUI/Logic/).

/// The fixed colors of the filled warning and Stop marks drawn on every theme but Standard
/// (release-1.1.md, 13.11). They are the same on any background, custom ones included, so the
/// words inside a mark never depend on the theme; its outline is the theme's text color.
public enum NopeMarkColors {
    /// The warning fill, `#FF9F0A`: the amber Standard draws on black, as a fixed sRGB value, so
    /// it does not change with the light appearance.
    public static let warningFill = NopeRGB(hex: 0xFF9F0A)

    /// The Stop fill, `#FF7169`: 1.0.0's `NopeColor.destructive`.
    public static let stopFill = NopeRGB(hex: 0xFF7169)

    /// The words and symbol on either fill, black: 10.22:1 on the warning fill and 7.82:1 on the
    /// Stop fill.
    public static let ink = NopeRGB.black
}

/// An appearance theme: a background and one color for text and buttons (release-1.1.md, 13.3).
///
/// Standard is today's look and the default. It is the one theme with a separate accent, aqua,
/// for verified facts, links, switches and check marks (decision 49); every other theme, and
/// Custom, draws those in the text color. Night Mode is not affected by any theme: while it is
/// on, the interface draws with Standard (``resolved(chosen:isNightMode:)``).
public struct NopeTheme: Hashable, Sendable, Codable {
    /// Which theme this is.
    public enum Identifier: String, CaseIterable, Hashable, Sendable, Codable {
        /// Today's look: black, white and aqua.
        case standard
        /// Pink: a hot pink background with black text. The identifier keeps 1.1.0's name, Hot
        /// Pink, so stored settings, presets and Shortcuts read it with no migration (#298).
        case hotPink
        /// Dark Pink: a near-black pink background with white text (#257).
        case darkHotPink
        /// An earth-tone green background with white text.
        case green
        /// Dark Green: a near-black green background with white text (#257).
        case darkGreen
        /// A deep red background with white text.
        case red
        /// Dark Red: a near-black red background with white text (#257).
        case darkRed
        /// A deep blue background with white text.
        case blue
        /// Dark Blue: a near-black blue background with white text (#257).
        case darkBlue
        /// An orange background with black text.
        case orange
        /// Dark Orange: a near-black orange background with white text (#257).
        case darkOrange
        /// Purple: a purple background with yellow text and buttons. The identifier keeps 1.1.0's
        /// name, Purple and Yellow, so stored settings, presets and Shortcuts read it (#298).
        case purpleAndYellow
        /// Dark Purple: a near-black violet background with yellow text and buttons (#257).
        case darkPurpleAndYellow
        /// A white background with dark gray text.
        case white
        /// A dark neutral gray background with white text.
        case gray
        /// Dark Gray: a near-black neutral background with white text (#257).
        case darkGray
        /// The person's own two colors, drawn exactly as chosen on every screen and not checked
        /// for contrast (decided, 2026-12-23).
        case custom
    }

    /// Which theme this is.
    public let identifier: Identifier

    /// The background: the camera's rows, the viewer and pages.
    public let background: NopeRGB

    /// Text, symbols, the shutter and a selected control's fill.
    public let foreground: NopeRGB

    /// Standard's separate accent for verified facts and system controls, or `nil` when the
    /// accent is ``foreground``.
    public let accent: NopeRGB?

    /// Creates a theme.
    ///
    /// - Parameters:
    ///   - identifier: Which theme it is.
    ///   - background: The background.
    ///   - foreground: The color for text and buttons.
    ///   - accent: A separate accent, Standard's only.
    private init(_ identifier: Identifier, background: NopeRGB, foreground: NopeRGB, accent: NopeRGB? = nil) {
        self.identifier = identifier
        self.background = background
        self.foreground = foreground
        self.accent = accent
    }

    /// The keys a theme is stored under.
    private enum CodingKeys: String, CodingKey {
        /// ``identifier``.
        case identifier
        /// ``background``.
        case background
        /// ``foreground``.
        case foreground
        /// ``accent``.
        case accent
    }

    /// Reads a stored theme. A provided theme is read by its identifier alone and gets the
    /// colors this version of the app gives it, so a stored copy never keeps out-of-date or
    /// altered colors for a provided theme; only Custom reads its stored two colors.
    ///
    /// - Parameter decoder: The decoder.
    /// - Throws: `DecodingError` when the identifier is missing or unknown, or Custom's colors
    ///   are missing.
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let identifier = try container.decode(Identifier.self, forKey: .identifier)
        if let provided = Self.provided(identifier) {
            self = provided
            return
        }
        self.init(
            .custom, background: try container.decode(NopeRGB.self, forKey: .background),
            foreground: try container.decode(NopeRGB.self, forKey: .foreground))
    }

    /// A theme of the person's own two colors. They are kept as given, already 8-bit sRGB
    /// (`NopeRGB.init(clampingRed:green:blue:)` clamps a picked color), and not checked.
    ///
    /// - Parameters:
    ///   - background: The background.
    ///   - foreground: The color for text and buttons.
    /// - Returns: The Custom theme.
    public static func custom(background: NopeRGB, foreground: NopeRGB) -> NopeTheme {
        NopeTheme(.custom, background: background, foreground: foreground)
    }

    /// Standard: black, white text and buttons, and aqua (`#40C8E0`, the system teal in the dark
    /// appearance) as its accent. The default, for new installs and for people who update.
    public static let standard = NopeTheme(
        .standard, background: .black, foreground: .white, accent: NopeRGB(hex: 0x40C8E0))

    /// Pink (1.1.0's Hot Pink): `#FF69B4` with black text.
    public static let hotPink = NopeTheme(.hotPink, background: NopeRGB(hex: 0xFF69B4), foreground: .black)

    /// Green: earth-tone `#46552C` with white text.
    public static let green = NopeTheme(.green, background: NopeRGB(hex: 0x46552C), foreground: .white)

    /// Red: deep `#A3120F` with white text.
    public static let red = NopeTheme(.red, background: NopeRGB(hex: 0xA3120F), foreground: .white)

    /// Blue: deep `#0B3C8C` with white text.
    public static let blue = NopeTheme(.blue, background: NopeRGB(hex: 0x0B3C8C), foreground: .white)

    /// Orange: `#FF8A1F` with black text.
    public static let orange = NopeTheme(.orange, background: NopeRGB(hex: 0xFF8A1F), foreground: .black)

    /// Purple (1.1.0's Purple and Yellow): purple `#3F2378` with yellow `#FFD60A` text and buttons.
    public static let purpleAndYellow = NopeTheme(
        .purpleAndYellow, background: NopeRGB(hex: 0x3F2378), foreground: NopeRGB(hex: 0xFFD60A))

    /// White: `#FFFFFF` with dark gray `#1C1C1E` text.
    public static let white = NopeTheme(.white, background: .white, foreground: NopeRGB(hex: 0x1C1C1E))

    /// Gray: dark neutral `#4A4A4A` with white text.
    public static let gray = NopeTheme(.gray, background: NopeRGB(hex: 0x4A4A4A), foreground: .white)

    // The seven dark themes (issue #257; docs/design/release-1.2.md, 9.1; plan 1.2.0-developer-base.md,
    // 5.10): each the hue of its original, between 1.11:1 and 1.29:1 against black (decision 195),
    // with white text (decision 192), or yellow for Dark Purple. A background this dark has no room
    // to step away from its text, so rows, fills and panels step toward it, as Standard's do.

    /// Dark Pink: `#33051E` with white text.
    public static let darkHotPink = NopeTheme(.darkHotPink, background: NopeRGB(hex: 0x33051E), foreground: .white)

    /// Dark Green: `#141A0A` with white text.
    public static let darkGreen = NopeTheme(.darkGreen, background: NopeRGB(hex: 0x141A0A), foreground: .white)

    /// Dark Red: `#2E0504` with white text.
    public static let darkRed = NopeTheme(.darkRed, background: NopeRGB(hex: 0x2E0504), foreground: .white)

    /// Dark Blue: `#031330` with white text.
    public static let darkBlue = NopeTheme(.darkBlue, background: NopeRGB(hex: 0x031330), foreground: .white)

    /// Dark Orange: `#331A02` with white text.
    public static let darkOrange = NopeTheme(.darkOrange, background: NopeRGB(hex: 0x331A02), foreground: .white)

    /// Dark Purple: `#150A2B` with yellow `#FFD60A` text and buttons.
    public static let darkPurpleAndYellow = NopeTheme(
        .darkPurpleAndYellow, background: NopeRGB(hex: 0x150A2B), foreground: NopeRGB(hex: 0xFFD60A))

    /// Dark Gray: `#1A1A1A` with white text.
    public static let darkGray = NopeTheme(.darkGray, background: NopeRGB(hex: 0x1A1A1A), foreground: .white)

    /// The provided themes, in the order the Appearance sheet lists them: Standard and White,
    /// then each theme with its dark version beside it, so the two columns read as pairs
    /// (decision 193).
    public static let provided: [NopeTheme] = [
        .standard, .white, .hotPink, .darkHotPink, .green, .darkGreen, .red, .darkRed, .blue, .darkBlue, .orange,
        .darkOrange, .purpleAndYellow, .darkPurpleAndYellow, .gray, .darkGray,
    ]

    /// The provided theme with an identifier, or `nil` for ``Identifier/custom``.
    ///
    /// - Parameter identifier: A provided theme's identifier.
    /// - Returns: The theme.
    public static func provided(_ identifier: Identifier) -> NopeTheme? {
        provided.first { $0.identifier == identifier }
    }

    /// Whether this is Standard, which the interface draws with the 1.0.0 colors and the
    /// system's own rows and pages in the dark appearance.
    public var isStandard: Bool { identifier == .standard }

    /// Whether system surfaces (sheets, the keyboard, menus) take the light appearance: when the
    /// text color is the darker of the two (release-1.1.md, 13.3, "What iOS draws").
    public var prefersLightAppearance: Bool {
        foreground.relativeLuminance < background.relativeLuminance
    }

    /// The lighter of the theme's two colors: the one that shows on the privacy cover's black,
    /// where a light theme's own text, such as Pink's black, can't be seen.
    public var lighterColor: NopeRGB {
        prefersLightAppearance ? background : foreground
    }

    /// Every color of the interface, worked out from this theme's colors.
    public var palette: NopeThemePalette {
        NopeThemePalette(background: background, foreground: foreground, accent: accent)
    }

    /// The theme the interface draws with: Standard while Night Mode is on, whatever is chosen,
    /// so Night Mode is red on black exactly as in 1.0.0; otherwise the chosen theme.
    ///
    /// - Parameters:
    ///   - chosen: The person's theme.
    ///   - isNightMode: Whether Night Mode is on.
    /// - Returns: The theme to draw.
    public static func resolved(chosen: NopeTheme, isNightMode: Bool) -> NopeTheme {
        isNightMode ? .standard : chosen
    }
}

/// Every color of the interface for a theme, worked out from its two colors by one pure function
/// (release-1.1.md, 13.3 and 13.9).
public struct NopeThemePalette: Hashable, Sendable {
    /// The share of the way from the background to the extreme away from the text color for
    /// settings rows, when that step stands apart from the background (``minimumStep``).
    public static let rowStepAway = 0.30

    /// The same share for the fill of unselected buttons.
    public static let fillStepAway = 0.50

    /// The same share for panels over the picture.
    public static let panelStepAway = 0.15

    /// The share toward the text color for rows when a step away has no room: black under light
    /// text or white under dark text. Standard's `#1C1C1C` (the system draws `#1C1C1E`).
    public static let rowStepToward = 0.11

    /// The same share for the fill of unselected buttons: Standard's `#333333`.
    public static let fillStepToward = 0.20

    /// The same share for panels over the picture.
    public static let panelStepToward = 0.06

    /// The share of the way from the row color to the text color for the separators between
    /// rows: Standard's `#373737` on `#1C1C1C` (the system draws `#38383A`).
    public static let separatorShare = 0.12

    /// The contrast a step away must have with the background to be used: 1.12:1.
    public static let minimumStep = 1.12

    /// Where secondary text starts, as a share of the way from the background to the text color:
    /// Standard's 69% gray.
    public static let secondaryShare = 0.69

    /// Where idle drive words and tile names start: Standard's 83% gray.
    public static let idleShare = 0.83

    /// Where a tile's name on a selected tile starts, as a share of the way from the selected
    /// label (the background) to the selected fill (the text color).
    public static let selectedSecondaryShare = 0.23

    /// The contrast secondary text keeps on every color it is drawn on (``secondaryGrounds``):
    /// 4.5:1 (WCAG 2.2, 1.4.3).
    public static let secondaryMinimum = 4.5

    /// The opacity of the panel color over the picture that a theme's secondary text is worked
    /// out against: 90%, the highest value of the shared backing over the live picture in any
    /// theme (`NopeMaterial.passingDimming(for:)` in DesignTokens.swift, issue #250). The rest is
    /// the scene, so the worst cases are the panel at 90% over white and over black. Custom colors
    /// are drawn at this value; a provided theme drawn at a lower value is checked at its own value
    /// (`OverlayContrastTests`).
    public static let panelBackingOpacity = 0.9

    /// Every color secondary text is drawn on: the background, rows, the fill of buttons, and
    /// the two worst cases of the backing over the picture (the panel at ``panelBackingOpacity``
    /// over white and over black), each mixed per sRGB component.
    ///
    /// - Parameters:
    ///   - background: The background.
    ///   - row: The rows of settings pages.
    ///   - controlFill: The fill of unselected buttons.
    ///   - panel: The panel color over the picture.
    /// - Returns: The colors, in that order.
    public static func secondaryGrounds(
        background: NopeRGB, row: NopeRGB, controlFill: NopeRGB, panel: NopeRGB
    ) -> [NopeRGB] {
        let scene = 1 - panelBackingOpacity
        return [
            background, row, controlFill, panel.mixed(toward: .white, by: scene), panel.mixed(toward: .black, by: scene),
        ]
    }

    /// The share of the way from the background to the fill of unselected buttons for the fill
    /// of a disabled control: 0.40, 1.0.0's disabled opacity kept as a share of the fill
    /// (release-1.1.md, 18.1). Standard's `#141414`.
    public static let disabledFillShare = 0.40

    /// The contrast the disabled color keeps on the background, on rows and on the disabled
    /// fill: 3.15:1, the decided 3:1 floor with a margin of 0.15, so that a measurement from a
    /// screenshot, which reads a little lower after anti-aliasing, still passes (release-1.1.md,
    /// 18.1; decision 51).
    public static let disabledMinimum = 3.15

    /// The same with Increase Contrast, outside Night Mode: 4.65:1, the 4.5:1 floor with the
    /// same margin.
    public static let disabledHighContrastMinimum = 4.65

    /// The smallest share of the way from the background to the text color, in hundredths, at
    /// which the mixed color keeps `minimum` on every ground; 100, the text color itself, when no
    /// share reaches it (two custom colors too close to each other, which are not checked).
    ///
    /// - Parameters:
    ///   - background: The background.
    ///   - foreground: The text color.
    ///   - grounds: Every color the mixed color is drawn on.
    ///   - minimum: The contrast to keep on each, 1 to 21.
    /// - Returns: The share, 0 to 100.
    static func smallestShare(
        from background: NopeRGB, toward foreground: NopeRGB, on grounds: [NopeRGB], keeping minimum: Double
    ) -> Int {
        var share = 0
        while share < 100 {
            let color = background.mixed(toward: foreground, by: Double(share) / 100)
            if grounds.allSatisfy({ color.contrast(with: $0) >= minimum }) { break }
            share += 1
        }
        return share
    }

    /// The colors the system draws a settings page's rows on, and the rows, in the light
    /// appearance: `#FFFFFF` and `#F2F2F7`. With Standard outside night mode the app keeps the
    /// system's rows (release-1.1.md, 18.1; owner decision on #142, option (a)).
    public static let systemRowGroundsLight = [NopeRGB.white, NopeRGB(hex: 0xF2F2F7)]

    /// The same in the dark appearance: black, and the rows of a page (`#1C1C1E`) and of a sheet
    /// (`#2C2C2E`).
    public static let systemRowGroundsDark = [NopeRGB.black, NopeRGB(hex: 0x1C1C1E), NopeRGB(hex: 0x2C2C2E)]

    /// The light appearance's grounds with Increase Contrast, which changes the system's page:
    /// `#FFFFFF` and `#EBEBF0`.
    public static let systemRowGroundsLightHighContrast = [NopeRGB.white, NopeRGB(hex: 0xEBEBF0)]

    /// The dark appearance's grounds with Increase Contrast, which lightens the system's rows:
    /// black, and the rows of a page (`#242426`) and of a sheet (`#363638`).
    public static let systemRowGroundsDarkHighContrast = [NopeRGB.black, NopeRGB(hex: 0x242426), NopeRGB(hex: 0x363638)]

    /// The system's grounds for an appearance and setting: the page and the rows of a settings
    /// page or sheet as iOS draws them (`systemGroupedBackground` and
    /// `secondarySystemGroupedBackground`, at the base and the elevated level). A unit test of
    /// the interface module resolves the system's colors and holds them to these lists.
    ///
    /// - Parameters:
    ///   - isDark: Whether the dark appearance is drawn.
    ///   - increaseContrast: Whether Increase Contrast is on.
    /// - Returns: The grounds.
    public static func systemRowGrounds(isDark: Bool, increaseContrast: Bool) -> [NopeRGB] {
        switch (isDark, increaseContrast) {
        case (false, false): systemRowGroundsLight
        case (false, true): systemRowGroundsLightHighContrast
        case (true, false): systemRowGroundsDark
        case (true, true): systemRowGroundsDarkHighContrast
        }
    }

    /// The name of a disabled settings row with Standard outside night mode, drawn on the
    /// system's own rows: the page's background mixed toward the text color (black toward white
    /// in the dark appearance, white toward black in the light one) by the smallest share that
    /// keeps ``disabledMinimum``, or ``disabledHighContrastMinimum`` with Increase Contrast, on
    /// every one of the system's grounds for that appearance and setting
    /// (``systemRowGrounds(isDark:increaseContrast:)``). Light `#878787` (Increase Contrast
    /// `#666666`), dark `#787878` (`#A1A1A1`). The camera and every other theme keep the
    /// palette's disabled colors.
    ///
    /// - Parameters:
    ///   - isDark: Whether the dark appearance is drawn.
    ///   - increaseContrast: Whether Increase Contrast is on.
    /// - Returns: The color.
    public static func systemRowDisabledLabel(isDark: Bool, increaseContrast: Bool) -> NopeRGB {
        let background: NopeRGB = isDark ? .black : .white
        let foreground: NopeRGB = isDark ? .white : .black
        let share = smallestShare(
            from: background, toward: foreground, on: systemRowGrounds(isDark: isDark, increaseContrast: increaseContrast),
            keeping: increaseContrast ? disabledHighContrastMinimum : disabledMinimum)
        return background.mixed(toward: foreground, by: Double(share) / 100)
    }

    /// The colors secondary text is drawn on in this palette (``secondaryGrounds``).
    public var secondaryGrounds: [NopeRGB] {
        Self.secondaryGrounds(background: background, row: row, controlFill: controlFill, panel: panel)
    }

    /// The background: the camera's rows, the viewer and pages.
    public let background: NopeRGB

    /// Text and symbols, the shutter, and outlines added by Increase Contrast.
    public let label: NopeRGB

    /// Verified facts, links, switches and check marks: Standard's aqua, otherwise ``label``.
    public let accent: NopeRGB

    /// The rows of settings pages.
    public let row: NopeRGB

    /// The text color mixed into ``row``: kept in the palette, not drawn. Settings pages and lists
    /// use the system's separator, which is translucent and follows the row
    /// (`NightModeRowBackground`): a separator tint isn't kept up to date by the list.
    public let separator: NopeRGB

    /// The fill of unselected buttons.
    public let controlFill: NopeRGB

    /// Panels drawn over the picture, solid.
    public let panel: NopeRGB

    /// Secondary text.
    public let labelSecondary: NopeRGB

    /// Unselected drive words and tile names.
    public let stripIdle: NopeRGB

    /// The fill of a selected or on control: the text color.
    public let selectedFill: NopeRGB

    /// The label on ``selectedFill``: the background.
    public let selectedLabel: NopeRGB

    /// A tile's name on a selected tile.
    public let selectedLabelSecondary: NopeRGB

    /// The fill of a disabled control: the background mixed ``disabledFillShare`` toward
    /// ``controlFill``.
    public let disabledFill: NopeRGB

    /// The text and symbols of a disabled control: the background mixed toward the text color by
    /// the smallest share that keeps ``disabledMinimum`` on the background, on rows and on
    /// ``disabledFill``. A selected control that is disabled is filled with it.
    public let disabledLabel: NopeRGB

    /// ``disabledLabel`` with Increase Contrast: the smallest share that keeps
    /// ``disabledHighContrastMinimum`` on the same three colors.
    public let disabledLabelHighContrast: NopeRGB

    /// Works out the palette of two colors.
    ///
    /// Rows, fills and panels step the background away from the text color (lighter under dark
    /// text, darker under light text), so text keeps its contrast on them; a background with no
    /// room to step away steps toward the text color instead, as 1.0.0 does. Secondary text and
    /// idle words are the text color mixed toward the background, raised in steps of 0.01 until
    /// secondary text keeps 4.5:1 on the background, rows, button fills and the backing over the picture.
    /// The disabled colors are worked out the same way, from 0, until they keep 3.15:1 (4.65:1
    /// with Increase Contrast) on the background, rows and the disabled fill (release-1.1.md, 18.1).
    ///
    /// - Parameters:
    ///   - background: The background.
    ///   - foreground: The color for text and buttons.
    ///   - accent: A separate accent, or `nil` for the text color.
    public init(background: NopeRGB, foreground: NopeRGB, accent: NopeRGB? = nil) {
        self.background = background
        label = foreground
        self.accent = accent ?? foreground
        selectedFill = foreground
        selectedLabel = background

        let away: NopeRGB = foreground.relativeLuminance > background.relativeLuminance ? .black : .white
        let stepAway = background.mixed(toward: away, by: Self.rowStepAway)
        if stepAway.contrast(with: background) >= Self.minimumStep {
            row = stepAway
            controlFill = background.mixed(toward: away, by: Self.fillStepAway)
            panel = background.mixed(toward: away, by: Self.panelStepAway)
        } else {
            row = background.mixed(toward: foreground, by: Self.rowStepToward)
            controlFill = background.mixed(toward: foreground, by: Self.fillStepToward)
            panel = background.mixed(toward: foreground, by: Self.panelStepToward)
        }

        separator = row.mixed(toward: foreground, by: Self.separatorShare)

        // Shares in hundredths, so the steps are exact.
        let grounds = Self.secondaryGrounds(background: background, row: row, controlFill: controlFill, panel: panel)
        var secondary = Int((Self.secondaryShare * 100).rounded())
        while secondary < 100 {
            let color = background.mixed(toward: foreground, by: Double(secondary) / 100)
            if grounds.allSatisfy({ color.contrast(with: $0) >= Self.secondaryMinimum }) { break }
            secondary += 1
        }
        labelSecondary = background.mixed(toward: foreground, by: Double(secondary) / 100)
        let idle = max(Int((Self.idleShare * 100).rounded()), secondary)
        stripIdle = background.mixed(toward: foreground, by: Double(idle) / 100)

        var selectedSecondary = Int((Self.selectedSecondaryShare * 100).rounded())
        while selectedSecondary > 0,
            background.mixed(toward: foreground, by: Double(selectedSecondary) / 100).contrast(with: foreground)
                < Self.secondaryMinimum
        {
            selectedSecondary -= 1
        }
        selectedLabelSecondary = background.mixed(toward: foreground, by: Double(selectedSecondary) / 100)

        disabledFill = background.mixed(toward: controlFill, by: Self.disabledFillShare)
        let disabledGrounds = [background, row, disabledFill]
        let disabled = Self.smallestShare(
            from: background, toward: foreground, on: disabledGrounds, keeping: Self.disabledMinimum)
        disabledLabel = background.mixed(toward: foreground, by: Double(disabled) / 100)
        let highContrast = Self.smallestShare(
            from: background, toward: foreground, on: disabledGrounds, keeping: Self.disabledHighContrastMinimum)
        disabledLabelHighContrast = background.mixed(toward: foreground, by: Double(highContrast) / 100)
    }
}

/// The theme the interface draws with now (``NopeTheme/resolved(chosen:isNightMode:)``), read by
/// the design tokens (`NopeColor` in App/NopeUI/DesignTokens.swift).
///
/// The drawn theme is observable (`Observation`): a SwiftUI view whose body reads a color token
/// reads ``drawn`` through it, so it is drawn again when the theme changes, with no change of the
/// view's identity. An open sheet, clean view, an open dial and the camera session stay as they
/// were (release-1.1.md, 13.10 and 13.12, item 1).
///
/// In 1.1.0's first part only Standard is drawn: nothing in the app sets another theme, so every
/// screen draws exactly as 1.0.0 does. The setting that chooses a theme calls
/// ``draw(_:isNightMode:)`` whenever it or Night Mode changes.
public enum NopeThemeState {
    /// The one store the tokens read.
    static let shared = Store()

    /// The theme drawn now and its palette, worked out once when the theme is set. Reading it
    /// inside an observation (a SwiftUI body, `withObservationTracking`) tracks it.
    public static var drawn: (theme: NopeTheme, palette: NopeThemePalette) {
        shared.drawn
    }

    /// Sets the theme to draw: the chosen theme, or Standard in Night Mode. Views that read a
    /// token are drawn again only when the drawn theme changes. Called on the main actor, where
    /// SwiftUI draws; readers on any thread take the lock.
    ///
    /// - Parameters:
    ///   - chosen: The person's theme.
    ///   - isNightMode: Whether Night Mode is on.
    @MainActor
    public static func draw(_ chosen: NopeTheme, isNightMode: Bool) {
        shared.draw(chosen, isNightMode: isNightMode)
    }

    /// The drawn theme and its palette, behind a lock because the tokens are read from any
    /// thread, with observation done by hand so that each read and write is both locked and
    /// tracked. Internal, so the tests can use a store of their own and never change what the
    /// rest of the tests draw.
    final class Store: Observable, @unchecked Sendable {
        /// Tracks reads of ``drawn`` and tells observers of a change. It is thread-safe itself.
        private let registrar = ObservationRegistrar()

        /// Guards `value`.
        private let lock = NSLock()

        /// The theme drawn now, with its palette. Read and written under `lock` only.
        private var value = (theme: NopeTheme.standard, palette: NopeTheme.standard.palette)

        /// Creates a store that draws Standard.
        init() {}

        /// The theme drawn now and its palette; a tracked read.
        var drawn: (theme: NopeTheme, palette: NopeThemePalette) {
            registrar.access(self, keyPath: \.drawn)
            return lock.withLock { value }
        }

        /// Sets the theme to draw, and tells observers only when it changes.
        ///
        /// - Parameters:
        ///   - chosen: The person's theme.
        ///   - isNightMode: Whether Night Mode is on.
        @MainActor
        func draw(_ chosen: NopeTheme, isNightMode: Bool) {
            let theme = NopeTheme.resolved(chosen: chosen, isNightMode: isNightMode)
            guard lock.withLock({ value.theme }) != theme else { return }
            let palette = theme.palette
            registrar.withMutation(of: self, keyPath: \.drawn) {
                lock.withLock { value = (theme, palette) }
            }
        }
    }
}

extension NopeTheme.Identifier {
    /// The identifier the settings store for this theme: the same string as 1.1.0 stored, so an
    /// update keeps the chosen theme, and the Lock Screen camera's copy and every saved preset
    /// read as before.
    public var appearance: AppearanceIdentifier {
        AppearanceIdentifier(rawValue: rawValue)
    }

    /// The theme a stored identifier names.
    ///
    /// - Parameter appearance: The stored identifier, or `nil` when none is stored.
    /// - Returns: The theme it names; Standard for `nil` or an identifier this version doesn't
    ///   know, such as a later version's theme.
    public static func named(_ appearance: AppearanceIdentifier?) -> NopeTheme.Identifier {
        appearance.flatMap { NopeTheme.Identifier(rawValue: $0.rawValue) } ?? .standard
    }
}

extension NopeSettings {
    /// The chosen theme's identifier: the stored appearance read as one of this app's themes
    /// (``NopeTheme/Identifier/named(_:)``), Standard when none is stored or it is unknown.
    public var themeIdentifier: NopeTheme.Identifier {
        NopeTheme.Identifier.named(appearance)
    }

    /// The theme the person chose, with its colors: a provided theme, or Custom with
    /// `NopeSettings.customColors`. The interface draws ``NopeTheme/resolved(chosen:isNightMode:)``
    /// of it (``NopeThemeState/draw(_:isNightMode:)``).
    public var theme: NopeTheme {
        NopeTheme.provided(themeIdentifier)
            ?? .custom(background: customColors.background, foreground: customColors.foreground)
    }

    /// Chooses one of this app's themes, and saves the change: stores its identifier
    /// (`NopeSettings.setAppearance(_:)`).
    ///
    /// - Parameter identifier: A provided theme, or Custom.
    public func setTheme(_ identifier: NopeTheme.Identifier) {
        setAppearance(identifier.appearance)
    }
}
