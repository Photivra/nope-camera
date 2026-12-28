import Foundation
@testable import NopeCore
import SwiftUI
import Testing

@testable import NopeUI

/// The tokens in `DesignTokens.swift` match docs/design/tokens.md one to one, by name and value,
/// and the color pairs the design relies on meet WCAG 2.2 contrast.
struct DesignTokensTests {
    /// The repository root, found from this file's path.
    static let repositoryRoot = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent()

    /// The rows of the table under the tokens.md heading that contains `heading`: each row's
    /// backticked name in the first column and the text of the second column.
    static func rows(under heading: String) throws -> [(name: String, value: String)] {
        let text = try String(
            contentsOf: repositoryRoot.appending(path: "docs/design/tokens.md"), encoding: .utf8)
        var inSection = false
        var rows: [(String, String)] = []
        for line in text.split(separator: "\n", omittingEmptySubsequences: false) {
            if line.hasPrefix("## ") {
                inSection = line.contains(heading)
                continue
            }
            guard inSection, line.hasPrefix("| `") else { continue }
            let cells = line.split(separator: "|").map { $0.trimmingCharacters(in: .whitespaces) }
            guard cells.count >= 2, let name = cells[0].split(separator: "`").first else { continue }
            rows.append((String(name), cells[1]))
        }
        return rows
    }

    /// The first number in a cell, such as 36 in "36 high, 40 wide at least".
    static func firstNumber(in cell: String) -> CGFloat? {
        let digits = cell.prefix { $0.isNumber || $0 == "." }
        return Double(digits).map { CGFloat($0) }
    }

    @Test(arguments: [
        ("enum NopeSpace", NopeSpace.all), ("enum NopeRadius", NopeRadius.all), ("enum NopeSize", NopeSize.all),
    ])
    func numericTokensMatchTheDesign(heading: String, tokens: [(name: String, value: CGFloat)]) throws {
        let documented = try Self.rows(under: heading)
        #expect(!documented.isEmpty, "no table under \(heading)")
        #expect(documented.map(\.name) == tokens.map(\.name))
        for row in documented {
            let value = tokens.first { $0.name == row.name }?.value
            #expect(value == Self.firstNumber(in: row.value), "\(row.name)")
        }
    }

    @Test func sizesNamedInTheNotesMatchTheDesign() {
        // tokens.md: "Take Photo (`shutterRing` 4, `shutterDisc` 60)", "(`capsuleLarge` 44 in the
        // Q foot)", "36 high, 40 wide at least".
        #expect(NopeSize.shutterRing == 4)
        #expect(NopeSize.shutterDisc == 60)
        #expect(NopeSize.shutterDisc + 2 * NopeSize.shutterRing <= NopeSize.shutter)
        #expect(NopeSize.shutterDiscHeld == 50)
        #expect(NopeSize.shutterDiscHeld < NopeSize.shutterDisc)
        #expect(NopeSize.capsuleLarge == 44)
        #expect(NopeSize.lensItemMinWidth == 40)
        let names = Set(NopeSize.all.map(\.name))
        for extra in NopeSize.additional {
            #expect(!names.contains(extra.name), "\(extra.name) is listed twice")
        }
    }

    /// The tokens named for one use in 1.1.0's final build (issues #219, #220, #229 and #221),
    /// each documented under its table in tokens.md and not listed twice.
    @Test func namedTokensOutsideTheTablesMatchTheDesign() throws {
        let text = try String(contentsOf: Self.repositoryRoot.appending(path: "docs/design/tokens.md"), encoding: .utf8)
        #expect(NopeSpace.rowLines == 4)
        #expect(NopeSpace.rowTitleToValue == 16)
        #expect(NopeSpace.panelMargin == 64)
        #expect(NopeSpace.lensLines == 2)
        #expect(NopeRadius.lensItemTwoLine == 10)
        #expect(NopeSize.guideOutline == 1.5)
        #expect(NopeSize.noticeLineMaxWidth == NopeSize.pictureStackMaxWidth)
        #expect(NopeFont.readoutValue == NopeFont.tileName.monospacedDigit())
        let tables: [(name: String, value: CGFloat)] = NopeSpace.all + NopeRadius.all + NopeSize.all
        for token in NopeSpace.additional + NopeRadius.additional + NopeSize.additional {
            #expect(!tables.contains { $0.name == token.name }, "\(token.name) is listed twice")
        }
        // The ones added in 1.1.0's final build are named under their tables. (Some older
        // additional sizes are, by their comments, not in tokens.md.)
        let named = NopeSpace.additional + NopeRadius.additional + [(name: "noticeLineMaxWidth", value: NopeSize.noticeLineMaxWidth)]
        for token in named {
            #expect(text.contains("`\(token.name)`"), "\(token.name) isn't in tokens.md")
        }
        // The two lens lines and the gap fill the 36-point item with 3 points above and below
        // (release-1.1-final.md, section 2: lines of 15 and 13 points).
        #expect(15 + NopeSpace.lensLines + 13 + 2 * 3 == NopeSize.lensItem)
    }

    @Test func spacingIsOnTheFourPointGrid() {
        for token in NopeSpace.all {
            #expect(token.value.truncatingRemainder(dividingBy: 4) == 0, "\(token.name)")
        }
        #expect(NopeSpace.all.map(\.value) == NopeSpace.all.map(\.value).sorted())
    }

    @Test func everyTargetIsAtLeastTheMinimum() {
        #expect(NopeSize.minTarget == 44)
        for target in [NopeSize.iconButton, NopeSize.quick, NopeSize.capsuleLarge, NopeSize.shutter, NopeSize.thumbnail] {
            #expect(target >= NopeSize.minTarget)
        }
        #expect(NopeSize.targetGap == NopeSpace.xs)
    }

    @Test func typeTokensMatchTheDesign() throws {
        let documented = try Self.rows(under: "enum NopeFont")
        #expect(documented.map(\.name) == NopeFont.all.map(\.name))
        #expect(NopeFont.status == .subheadline.weight(.semibold))
        #expect(NopeFont.pill == .footnote.weight(.semibold))
        #expect(NopeFont.tileName == .caption.weight(.medium))
        #expect(NopeFont.tileValue == .subheadline.weight(.semibold))
        #expect(NopeFont.readoutMode == .caption2.weight(.bold))
        #expect(NopeFont.dialValue == .body.weight(.semibold).monospacedDigit())
        #expect(NopeFont.lens == .footnote.weight(.semibold).monospacedDigit())
        #expect(NopeFont.q == .title3.weight(.bold))
        #expect(NopeFont.countdown == .system(size: 96, weight: .bold))
        #expect(NopeFont.countdownSize == 96)
        #expect(NopeFont.countdown(size: 120) == .system(size: 120, weight: .bold))
    }

    @Test func colorTokensMatchTheDesign() throws {
        let documented = try Self.rows(under: "enum NopeColor")
        #expect(documented.map(\.name) == NopeColor.all.map(\.name))
        let all = Set(NopeColor.all.map(\.name))
        for extra in NopeColor.additional {
            #expect(!all.contains(extra.name), "\(extra.name) is listed twice")
        }
        #expect(NopeColor.fact == .teal)
        #expect(NopeColor.warning == .orange)
        #expect(Self.hex(NopeColor.controlFill) == "#333333FF")
        #expect(Self.hex(NopeColor.selectedFill) == "#FFFFFFFF")
        #expect(Self.hex(NopeColor.label) == "#FFFFFFFF")
        #expect(Self.hex(NopeColor.night) == "#FF0000FF")
        #expect(Self.hex(NopeColor.nightOutline) == "#B3201AFF")
        #expect(Self.hex(NopeColor.peaking) == "#FF33D9FF")
        #expect(Self.hex(NopeColor.selectedLabel) == "#000000FF")
        #expect(NightStyle.red == NopeColor.night)
        #expect(Self.hex(NopeColor.background) == "#000000FF")
        #expect(Self.hex(NopeColor.panel) == "#000000FF")
        #expect(Self.hex(NopeColor.labelSecondaryLight) == "#66666BFF")
        #expect(Self.hex(NopeColor.labelSecondaryDark) == "#EBEBF599")
        #expect(Self.hex(NopeColor.primaryActionFill) == "#FFFFFFFF")
        #expect(Self.hex(NopeColor.primaryActionLabel) == "#000000FF")
        #expect(Self.hex(NopeColor.primaryActionFill, scheme: .light) == "#000000FF")
        #expect(Self.hex(NopeColor.primaryActionLabel, scheme: .light) == "#FFFFFFFF")
        #expect(Self.hex(NopeColor.disabledLabel) == "#6B6B6BFF")
        #expect(Self.hex(NopeColor.disabledLabelHighContrast) == "#878787FF")
        #expect(Self.hex(NopeColor.disabledFill) == "#141414FF")
        // Zebras and false color (issue #207; design 12.2 and 12.3).
        #expect(Self.hex(NopeColor.zebraLight) == "#F2F2F2FF")
        #expect(Self.hex(NopeColor.zebraDark) == "#1A1A1AFF")
        #expect(Self.hex(NopeColor.bandHighlightsClipped) == "#FF3B30FF")
        #expect(Self.hex(NopeColor.bandNearClipping) == "#FF9500FF")
        #expect(Self.hex(NopeColor.bandBright) == "#FFD60AFF")
        #expect(Self.hex(NopeColor.bandMiddleGray) == "#30D158FF")
        #expect(Self.hex(NopeColor.bandDeepShadows) == "#0A84FFFF")
        #expect(Self.hex(NopeColor.bandShadowsClipped) == "#BF5AF2FF")
    }

    // MARK: - Themes (issue #138, part 1)

    /// With Standard, the theme drawn until the Appearance setting exists, every themed token is
    /// its 1.0.0 value, the system colors included, and the forms, lists, tint and text styles
    /// are left to the system as in 1.0.0.
    @Test func standardDrawsThe1_0_0Values() {
        #expect(NopeThemeState.drawn.theme == .standard)
        #expect(NopeColor.isStandardTheme)
        #expect(NopeColor.fact == .teal)
        #expect(Self.hex(NopeColor.controlFill) == "#333333FF")
        #expect(NopeColor.controlFill == Color(white: 0.2))
        #expect(NopeColor.selectedFill == .white)
        #expect(NopeColor.label == .white)
        #expect(NopeColor.labelSecondary == Color(white: 0.69))
        #expect(NopeColor.stripIdle == Color(white: 0.83))
        #expect(NopeColor.selectedLabel == .black)
        #expect(Self.hex(NopeColor.selectedLabelSecondary) == "#3A3A3CFF")
        #expect(NopeColor.background == .black)
        #expect(NopeColor.panel == .black)
        #expect(NopeColor.hairline == .black)
        #expect(NopeColor.row == nil)
        #expect(NopeColor.page == nil)
        #expect(NopeColor.tint == nil)
        #expect(NopeColor.cameraBackground == NopeColor.launchBackground)
        #expect(NopeMaterial.tileGray == Color(uiColor: .systemGray))
        // With Standard a tile is 1.0.0's 30% system gray over its backing, solid or not.
        #expect(NopeMaterial.tileOverlay(isSolid: false) == Color(uiColor: .systemGray).opacity(0.3))
        #expect(NopeMaterial.tileOverlay(isSolid: true) == Color(uiColor: .systemGray).opacity(0.3))
        #expect(SecondaryText.lightGray == NopeColor.labelSecondaryLight)
        #expect(SecondaryText.darkGray == NopeColor.labelSecondaryDark)
    }

    /// Secondary text in the dark appearance keeps 4.5:1 on black, on the rows of a page and on
    /// those of a dark iPad popover, where `.secondary` measured 3.2:1 (`#79797B` on `#2C2C2E`).
    @Test func darkSecondaryTextHoldsOnEveryDarkRow() {
        var environment = EnvironmentValues()
        environment.colorScheme = .dark
        let text = SecondaryText.darkGray.resolve(in: environment)
        #expect(NopeRGB(hex: 0x79797B).contrast(with: NopeRGB(hex: 0x2C2C2E)) < 4.5)
        for hex: UInt32 in [0x000000, 0x1C1C1E, 0x2C2C2E] {
            let ground = NopeRGB(hex: hex)
            let color = NopeRGB(clampingRed: Double(text.red), green: Double(text.green), blue: Double(text.blue))
            let drawn = color.mixed(toward: ground, by: 1 - Double(text.opacity))
            #expect(drawn.contrast(with: ground) >= 4.5, "\(hex): \(drawn.contrast(with: ground))")
        }
    }

    /// The colors no theme changes: warnings and Stop, Night Mode's, focus peaking, the guides on
    /// the picture, the privacy covers and the launch mark.
    @Test func fixedTokens() {
        #expect(Self.hex(NopeColor.nightInk) == "#FFFFFFFF")
        #expect(Self.hex(NopeColor.nightInkDark) == "#000000FF")
        #expect(Self.hex(NopeColor.nightTrackUnderMultiply) == Self.hex(Color(white: 0.3)))
        #expect(Self.hex(NopeColor.unmultiplied) == "#FFFFFFFF")
        #expect(Self.hex(NopeColor.pictureGuide) == "#FFFFFFFF")
        #expect(Self.hex(NopeColor.pictureGuideEdge) == "#000000FF")
        #expect(Self.hex(NopeColor.frameGuide) == "#808080FF")
        #expect(FocusPeakingColor.allCases.map { Self.hex(NopeColor.peaking($0)) }
            == ["#FF33D9FF", "#FF3333FF", "#33FF33FF", "#3385FFFF", "#FFFFFFFF"])
        #expect(Self.hex(NopeColor.pictureEmpty) == Self.hex(Color(white: 0.15)))
        #expect(Self.hex(NopeColor.viewfinderPlaceholder) == "#000000FF")
        #expect(Self.hex(NopeColor.privacyCover) == "#000000FF")
        #expect(NightStyle.controlTint == NopeColor.nightInk)
        #expect(NightStyle.trackTint == NopeColor.nightTrackUnderMultiply)
        #expect(Self.hex(NopeColor.markPeriod) == "#40C8E0FF")
        // The filled warning and Stop marks (release-1.1.md, 13.11), fixed in every appearance.
        for scheme in [ColorScheme.dark, .light] {
            #expect(Self.hex(NopeColor.warningFill, scheme: scheme) == "#FF9F0AFF")
            #expect(Self.hex(NopeColor.stopFill, scheme: scheme) == "#FF7169FF")
            #expect(Self.hex(NopeColor.markInk, scheme: scheme) == "#000000FF")
        }
        #expect(Self.hex(NopeColor.stopFill) == Self.hex(NopeColor.destructive))
    }

    /// A theme's own color, drawn exactly (the Appearance sheet's tiles).
    @Test(arguments: NopeTheme.provided)
    func swatchesDrawTheThemesColors(theme: NopeTheme) {
        #expect(Self.hex(NopeColor.swatch(theme.background)) == theme.background.description + "FF")
        #expect(Self.hex(NopeColor.swatch(theme.foreground)) == theme.foreground.description + "FF")
    }

    /// A theme other than Standard sets the appearance of every screen, light when its text is
    /// the darker color; Standard and Night Mode keep the 1.0.0 rule.
    @Test func themesSetTheScreensAppearance() {
        for appearance in [ScreenAppearance.camera, .system] {
            for system in [ColorScheme.light, .dark, nil] {
                for theme in [NopeTheme.hotPink, .orange, .white] {
                    #expect(appearance.colorScheme(isNightMode: false, system: system, theme: theme) == .light)
                    #expect(appearance.colorScheme(isNightMode: true, system: system, theme: theme) == .dark)
                }
                for theme in [
                    NopeTheme.green, .red, .blue, .purpleAndYellow, .gray, .darkHotPink, .darkGreen, .darkRed, .darkBlue,
                    .darkOrange, .darkPurpleAndYellow, .darkGray,
                ] {
                    #expect(appearance.colorScheme(isNightMode: false, system: system, theme: theme) == .dark)
                }
                #expect(
                    appearance.colorScheme(isNightMode: false, system: system, theme: .standard)
                        == appearance.colorScheme(isNightMode: false, system: system))
            }
        }
        #expect(ScreenAppearance.system.colorScheme(isNightMode: false, system: .light, theme: .standard) == .light)
        #expect(ScreenAppearance.camera.colorScheme(isNightMode: false, system: .light, theme: .standard) == .dark)
    }

    /// The switch (owner's decision, issue #138): the system's with Standard; Night Mode's drawing
    /// in Night Mode, whatever the theme; in another theme the same drawing in the theme's
    /// colors: on a track in the text color with a knob in the background color, off an outline
    /// in the secondary text color with a knob in the text color.
    @Test func switchesAreDrawnInTheThemesColors() {
        #expect(NightModeSwitch.colors(isNightMode: false, theme: .standard) == nil)
        let night = NightModeSwitch.Colors(
            onTrack: NopeColor.nightInk, onKnob: NopeColor.nightInkDark,
            offOutline: NopeColor.nightOutlineUnderMultiply, offKnob: NopeColor.nightInk)
        for theme in NopeTheme.provided {
            #expect(NightModeSwitch.colors(isNightMode: true, theme: theme) == night)
            guard !theme.isStandard else { continue }
            let palette = theme.palette
            let colors = NightModeSwitch.colors(isNightMode: false, theme: theme)
            #expect(Self.hex(colors?.onTrack ?? .clear) == palette.label.description + "FF")
            #expect(Self.hex(colors?.onKnob ?? .clear) == palette.background.description + "FF")
            #expect(Self.hex(colors?.offOutline ?? .clear) == palette.labelSecondary.description + "FF")
            #expect(Self.hex(colors?.offKnob ?? .clear) == palette.label.description + "FF")
            // The knob stands out from the on track, and the off outline from the background.
            #expect(palette.background.contrast(with: palette.label) >= 7)
            #expect(palette.labelSecondary.contrast(with: palette.background) >= 4.5)
        }
    }

    @Test func materialTokensMatchTheDesign() throws {
        let documented = try Self.rows(under: "enum NopeMaterial")
        #expect(documented.map(\.name) == NopeMaterial.allCases.map(\.name))
        #expect(NopeMaterial.tileFillOpacity == 0.3)
        // The shared token over the live picture with Standard (issue #250); the other themes'
        // values and the solid cases are in OverlayContrastTests.
        #expect(NopeMaterial.backingDimming == 0.8)
        #expect(NopeMaterial.rowOverlayOpacity == 0.8)
        #expect(NopeMaterial.photoBackingDimming == 0.9)
    }

    @Test func motionTokensMatchTheDesign() throws {
        let documented = try Self.rows(under: "enum NopeMotion")
        #expect(documented.map(\.name) == NopeMotion.all.map(\.name))
        #expect(NopeMotion.panel == .snappy(duration: 0.3))
        #expect(NopeMotion.select == .snappy(duration: 0.2))
        #expect(NopeMotion.fade == .easeInOut(duration: 0.2))
        #expect(NopeMotion.instant.disablesAnimations)
        #expect(NopeMotion.instant.animation == nil)
    }

    @Test func reduceMotionCrossfadesAndStopsSliding() {
        #expect(NopeMotion.panel(reduceMotion: false) == NopeMotion.panel)
        #expect(NopeMotion.panel(reduceMotion: true) == .easeInOut(duration: 0.2))
        #expect(NopeMotion.select(reduceMotion: false) == NopeMotion.select)
        #expect(NopeMotion.select(reduceMotion: true) == nil)
        _ = NopeMotion.panelTransition(reduceMotion: true)
        _ = NopeMotion.panelTransition(reduceMotion: false)
    }

    /// Pressed fades and scales; disabled is no longer an opacity (issue #142): 0.4 is kept only
    /// as the share of the disabled fill.
    @Test func pressedAndDisabledStates() {
        #expect(NopeMotion.opacity(isPressed: false) == 1)
        #expect(NopeMotion.opacity(isPressed: true) == 0.7)
        #expect(NopeMotion.disabledFillShare == 0.4)
        #expect(NopeMotion.disabledFillShare == NopeThemePalette.disabledFillShare)
        #expect(NopeMotion.scale(isPressed: true, reduceMotion: false) == 0.97)
        #expect(NopeMotion.scale(isPressed: true, reduceMotion: true) == 1)
        #expect(NopeMotion.scale(isPressed: false, reduceMotion: false) == 1)
    }

    @Test func hapticsMatchTheDesign() {
        #expect(NopeHaptic.shutter == .impact)
        #expect(NopeHaptic.saved == .impact(weight: .light))
        #expect(NopeHaptic.notSaved == .error)
        #expect(NopeHaptic.lensChanged == .selection)
        #expect(NopeHaptic.countdownSecond == .impact(weight: .light))
        #expect(NopeHaptic.levelReached == .alignment)
        // The fallback is built and one line away (docs/design/level-haptic.md, section 3).
        #expect(NopeHaptic.levelTap == .alignment)
        #expect(NopeHaptic.LevelTap.alignment.feedback == .alignment)
        #expect(NopeHaptic.LevelTap.rigidFallback.feedback == .impact(flexibility: .rigid, intensity: 0.6))
        #expect(NopeHaptic.LevelTap.rigidFallback.feedback != NopeHaptic.levelReached)
        #expect(NopeHaptic.allAuto == .success)
        #expect(NopeHaptic.driveModeChanged == .selection)
        #expect(NopeHaptic.manualControlsChanged == .selection)
        #expect(NopeHaptic.burstFrame == .impact(weight: .light, intensity: 0.6))
    }

    // MARK: - Contrast (WCAG 2.2: 4.5:1 for text, 1.4.3; 3:1 for symbols and outlines, 1.4.11)

    /// A color's sRGB hex value, resolved in the dark appearance or another.
    static func hex(_ color: Color, scheme: ColorScheme = .dark) -> String {
        var environment = EnvironmentValues()
        environment.colorScheme = scheme
        return color.resolve(in: environment).description
    }

    /// WCAG 2.2 relative luminance of a color resolved in the dark appearance, after multiplying
    /// it by `multiply` (pure red for night mode's `NightModeStyle`, white otherwise).
    static func luminance(_ color: Color, multiply: Color = .white) -> Double {
        var environment = EnvironmentValues()
        environment.colorScheme = .dark
        let resolved = color.resolve(in: environment)
        let filter = multiply.resolve(in: environment)
        return 0.2126 * Double(resolved.linearRed * filter.linearRed)
            + 0.7152 * Double(resolved.linearGreen * filter.linearGreen)
            + 0.0722 * Double(resolved.linearBlue * filter.linearBlue)
    }

    /// The WCAG 2.2 contrast ratio of two colors.
    static func contrast(_ first: Color, _ second: Color, multiply: Color = .white) -> Double {
        let a = luminance(first, multiply: multiply)
        let b = luminance(second, multiply: multiply)
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }

    @Test func textOnTheCameraMeetsContrast() {
        #expect(Self.contrast(NopeColor.label, .black) >= 4.5)
        // The watch's recording screen, both ways round: its words, and Stop.
        #expect(Self.contrast(.white, NopeColor.recordingScreen) >= 6)
        #expect(Self.contrast(NopeColor.label, NopeColor.controlFill) >= 4.5)
        #expect(Self.contrast(NopeColor.labelSecondary, .black) >= 4.5)
        #expect(Self.contrast(NopeColor.labelSecondary, NopeColor.controlFill) >= 4.5)
        #expect(Self.contrast(NopeColor.stripIdle, .black) >= 4.5)
        #expect(Self.contrast(NopeColor.selectedLabel, NopeColor.selectedFill) >= 4.5)
        #expect(Self.contrast(NopeColor.selectedLabelSecondary, NopeColor.selectedFill) >= 4.5)
        #expect(Self.contrast(NopeColor.destructive, NopeColor.controlFill) >= 4.5)
        for color in FocusPeakingColor.allCases {
            #expect(Self.contrast(NopeColor.peaking(color), .black) >= 3, "\(color)")
        }
    }

    @Test func nightModeMeetsContrast() {
        let red = NopeColor.night
        // White is drawn as the night red under the multiply.
        #expect(Self.contrast(.white, .black, multiply: red) >= 4.5)
        #expect(Self.contrast(.white, NopeColor.controlFillNight, multiply: red) >= 4.5)
        #expect(Self.contrast(NopeColor.selectedLabel, NopeColor.selectedFill, multiply: red) >= 4.5)
        #expect(Self.contrast(NopeColor.nightOutlineUnderMultiply, .black, multiply: red) >= 3)
        #expect(Self.contrast(NopeColor.nightOutlineUnderMultiply, NopeColor.controlFillNight, multiply: red) >= 3)
        #expect(Self.contrast(NopeColor.nightOutline, .black) >= 3)
        #expect(Self.contrast(NopeColor.night, .black) >= 4.5)
    }

    // MARK: - Disabled controls (issue #142; release-1.1.md, 18.1; decision 51)

    /// The disabled tokens' values with Standard, equal to Standard's palette, and the night values.
    @Test func disabledTokensMatchTheDesign() {
        #expect(Self.hex(NopeColor.disabledLabel) == "#6B6B6BFF")
        #expect(Self.hex(NopeColor.disabledLabelHighContrast) == "#878787FF")
        #expect(Self.hex(NopeColor.disabledFill) == "#141414FF")
        let palette = NopeTheme.standard.palette
        #expect(Self.hex(NopeColor.disabledLabel) == palette.disabledLabel.description + "FF")
        #expect(Self.hex(NopeColor.disabledLabelHighContrast) == palette.disabledLabelHighContrast.description + "FF")
        #expect(Self.hex(NopeColor.disabledFill) == palette.disabledFill.description + "FF")
        #expect(Self.hex(NopeColor.nightDisabledLabelUnderMultiply) == "#C8C8C8FF")
        #expect(Self.hex(NopeColor.nightDisabledFillUnderMultiply) == "#080808FF")
        // The night fill is the night control fill (#141414 under the multiply) at the same share.
        #expect((Double(0x14) * NopeMotion.disabledFillShare).rounded() == 8)
        // The same in the light appearance: fixed values, not system colors.
        #expect(Self.hex(NopeColor.disabledLabel, scheme: .light) == "#6B6B6BFF")
    }

    /// Which color each mode and setting picks.
    @Test func disabledColorForEachMode() {
        #expect(NopeColor.disabledLabel(isNightMode: false, increaseContrast: false) == NopeColor.disabledLabel)
        #expect(NopeColor.disabledLabel(isNightMode: false, increaseContrast: true) == NopeColor.disabledLabelHighContrast)
        #expect(NopeColor.disabledLabel(isNightMode: true, increaseContrast: false) == NopeColor.nightDisabledLabelUnderMultiply)
        #expect(NopeColor.disabledLabel(isNightMode: true, increaseContrast: true) == NopeColor.nightDisabledLabelUnderMultiply)
        #expect(NopeColor.disabledFill(isNightMode: false) == NopeColor.disabledFill)
        #expect(NopeColor.disabledFill(isNightMode: true) == NopeColor.nightDisabledFillUnderMultiply)
    }

    /// The design's ratios, worked out with the WCAG 2.2 formula: 3:1 or more on black, on a row
    /// and on the dimmed fill (4.5:1 with Increase Contrast), and in night mode under the red
    /// multiply on black, the night row and the night dimmed fill; and disabled stays dimmer than
    /// enabled in both modes.
    @Test func disabledColorsMeetTheirFloor() {
        func rounded(_ value: Double) -> Double { (value * 100).rounded() / 100 }
        let row = Color(.sRGB, white: 0x1C / 255)
        #expect(rounded(Self.contrast(NopeColor.disabledLabel, .black)) == 3.94)
        #expect(rounded(Self.contrast(NopeColor.disabledLabel, row)) == 3.20)
        #expect(rounded(Self.contrast(NopeColor.disabledLabel, NopeColor.disabledFill)) == 3.46)
        #expect(rounded(Self.contrast(NopeColor.disabledLabelHighContrast, .black)) == 5.85)
        #expect(rounded(Self.contrast(NopeColor.disabledLabelHighContrast, row)) == 4.74)
        #expect(rounded(Self.contrast(NopeColor.disabledLabelHighContrast, NopeColor.disabledFill)) == 5.13)
        let red = NopeColor.night
        let night = NopeColor.nightDisabledLabelUnderMultiply
        #expect(rounded(Self.contrast(night, .black, multiply: red)) == 3.46)
        #expect(rounded(Self.contrast(night, NopeColor.nightRowUnderMultiply, multiply: red)) == 3.29)
        #expect(rounded(Self.contrast(night, NopeColor.nightDisabledFillUnderMultiply, multiply: red)) == 3.42)
        for ground in [Color.black, NopeColor.nightRowUnderMultiply, NopeColor.nightDisabledFillUnderMultiply] {
            #expect(Self.contrast(night, ground, multiply: red) >= 3)
        }
        // Dimmer than enabled: white (21:1) and the full night red (5.25:1).
        #expect(Self.contrast(NopeColor.disabledLabelHighContrast, .black) < Self.contrast(NopeColor.labelSecondary, .black))
        #expect(Self.contrast(night, .black, multiply: red) < Self.contrast(NopeColor.nightInk, .black, multiply: red))
        // A selected control that is disabled: the background color on the disabled color.
        #expect(rounded(Self.contrast(NopeColor.selectedLabel, NopeColor.disabledLabel)) == 3.94)
        #expect(Self.contrast(NopeColor.nightInkDark, night, multiply: red) >= 3)
    }

    /// The disabled tokens follow a theme: drawn through a store of their own, each is the
    /// palette's value; Standard again in night mode.
    @MainActor
    @Test func disabledTokensReadTheTheme() {
        let store = NopeThemeState.Store()
        for theme in NopeTheme.provided where !theme.isStandard {
            store.draw(theme, isNightMode: false)
            let palette = store.drawn.palette
            #expect(palette.disabledLabel == theme.palette.disabledLabel)
            #expect(NopeColor.swatch(palette.disabledLabel) != NopeColor.disabledLabel, "\(theme)")
        }
        store.draw(.hotPink, isNightMode: true)
        #expect(store.drawn.palette.disabledLabel.description == "#6B6B6B")
    }
}

/// The states of the custom button types, resolved from the tokens.
struct NopeControlAppearanceTests {
    @Test(arguments: [NopeIdleFill.control, .tile, .backing, .none], [false, true])
    func selectedIsFilledWhiteWithABlackLabel(idleFill: NopeIdleFill, isNightMode: Bool) {
        let appearance = NopeControlAppearance.resolve(
            isSelected: true, idleFill: idleFill, isNightMode: isNightMode, increaseContrast: true)
        #expect(appearance.fill == .color(NopeColor.selectedFill))
        #expect(appearance.label == NopeColor.selectedLabel)
        #expect(appearance.secondaryLabel == (isNightMode ? NopeColor.selectedLabel : NopeColor.selectedLabelSecondary))
        #expect(appearance.outline == nil)
    }

    @Test func unselectedFillsFollowTheirPlace() {
        func fill(_ idleFill: NopeIdleFill) -> NopeControlAppearance.Fill {
            NopeControlAppearance.resolve(isSelected: false, idleFill: idleFill, isNightMode: false, increaseContrast: false)
                .fill
        }
        #expect(fill(.control) == .color(NopeColor.controlFill))
        #expect(fill(.tile) == .material(.tile))
        #expect(fill(.backing) == .material(.backing))
        #expect(fill(.none) == .none)
    }

    @Test func unselectedLabels() {
        let plain = NopeControlAppearance.resolve(isSelected: false, idleFill: .control, isNightMode: false, increaseContrast: false)
        #expect(plain.label == NopeColor.label)
        #expect(plain.secondaryLabel == NopeColor.stripIdle)
        #expect(plain.outline == nil)
        let word = NopeControlAppearance.resolve(isSelected: false, idleFill: .none, isNightMode: false, increaseContrast: false)
        #expect(word.label == NopeColor.stripIdle)
        let stop = NopeControlAppearance.resolve(
            isSelected: false, idleFill: .control, isDestructive: true, isNightMode: false, increaseContrast: false)
        #expect(stop.label == NopeColor.destructive)
    }

    @Test func increaseContrastOutlinesUnselectedControls() {
        let appearance = NopeControlAppearance.resolve(isSelected: false, idleFill: .tile, isNightMode: false, increaseContrast: true)
        #expect(appearance.outline == NopeColor.labelSecondary)
    }

    @Test(arguments: [NopeIdleFill.control, .tile, .backing, .none], [false, true])
    func nightModeOutlinesOffControlsInRed(idleFill: NopeIdleFill, isDestructive: Bool) {
        let appearance = NopeControlAppearance.resolve(
            isSelected: false, idleFill: idleFill, isDestructive: isDestructive, isNightMode: true, increaseContrast: false)
        #expect(appearance.fill == (idleFill == .none ? .none : .color(NopeColor.controlFillNight)))
        #expect(appearance.label == NopeColor.label)
        #expect(appearance.secondaryLabel == NopeColor.label)
        #expect(appearance.outline == NopeColor.nightOutlineUnderMultiply)
        #expect(appearance.outlineWidth == NopeSize.outline)
    }

    // MARK: Disabled (issue #142; release-1.1.md, 18.1, "Each kind of control, disabled")

    /// Not selected: the dimmed fill and the disabled color, for every fill but words, which
    /// have none; with Increase Contrast a 1 pt outline in the disabled color. In every mode.
    @Test(arguments: [NopeIdleFill.control, .tile, .backing, .group], [false, true])
    func disabledIsTheDisabledColorOnTheDimmedFill(idleFill: NopeIdleFill, isNightMode: Bool) {
        for increaseContrast in [false, true] {
            let appearance = NopeControlAppearance.resolve(
                isSelected: false, idleFill: idleFill, isEnabled: false, isNightMode: isNightMode,
                increaseContrast: increaseContrast)
            let color = NopeColor.disabledLabel(isNightMode: isNightMode, increaseContrast: increaseContrast)
            #expect(appearance.fill == .color(NopeColor.disabledFill(isNightMode: isNightMode)))
            #expect(appearance.label == color)
            #expect(appearance.secondaryLabel == color)
            #expect(appearance.outline == (increaseContrast ? color : nil))
            #expect(appearance.outlineWidth == NopeSize.outline)
        }
    }

    /// Selected or on and disabled: filled with the disabled color, the label in the background
    /// color.
    @Test(arguments: [NopeIdleFill.control, .tile, .backing, .none], [false, true])
    func disabledSelectedIsFilledWithTheDisabledColor(idleFill: NopeIdleFill, isNightMode: Bool) {
        for increaseContrast in [false, true] {
            let appearance = NopeControlAppearance.resolve(
                isSelected: true, idleFill: idleFill, isEnabled: false, isNightMode: isNightMode,
                increaseContrast: increaseContrast)
            let color = NopeColor.disabledLabel(isNightMode: isNightMode, increaseContrast: increaseContrast)
            #expect(appearance.fill == .color(color))
            #expect(appearance.label == NopeColor.selectedLabel)
            #expect(appearance.secondaryLabel == NopeColor.selectedLabel)
            #expect(appearance.outline == (increaseContrast ? color : nil))
        }
    }

    /// A lens in the lens group is drawn as a word when enabled: no fill of its own, the idle
    /// words' color, and in night mode the red outline.
    @Test(arguments: [false, true])
    func anEnabledLensInTheGroupIsAWord(isNightMode: Bool) {
        let lens = NopeControlAppearance.resolve(isSelected: false, idleFill: .group, isNightMode: isNightMode, increaseContrast: false)
        let word = NopeControlAppearance.resolve(isSelected: false, idleFill: .none, isNightMode: isNightMode, increaseContrast: false)
        #expect(lens == word)
        #expect(lens.fill == .none)
        #expect(NopeIdleFill.group.isUnfilled)
        #expect(NopeIdleFill.none.isUnfilled)
        #expect(!NopeIdleFill.control.isUnfilled)
    }

    /// Words without a fill: the disabled color, no fill and no outline, even with Increase
    /// Contrast.
    @Test(arguments: [false, true], [false, true])
    func disabledWordsHaveNoFill(isNightMode: Bool, increaseContrast: Bool) {
        let appearance = NopeControlAppearance.resolve(
            isSelected: false, idleFill: .none, isEnabled: false, isNightMode: isNightMode, increaseContrast: increaseContrast)
        #expect(appearance.fill == .none)
        #expect(appearance.label == NopeColor.disabledLabel(isNightMode: isNightMode, increaseContrast: increaseContrast))
        #expect(appearance.outline == nil)
    }

    /// A destructive button that can't be used is not red, and a filled one is drawn as any other.
    @Test(arguments: [false, true], [false, true])
    func disabledIgnoresRoleAndProminence(isNightMode: Bool, increaseContrast: Bool) {
        let plain = NopeControlAppearance.resolve(
            isSelected: false, idleFill: .control, isEnabled: false, isNightMode: isNightMode, increaseContrast: increaseContrast)
        let stop = NopeControlAppearance.resolve(
            isSelected: false, idleFill: .control, isDestructive: true, isEnabled: false, isNightMode: isNightMode,
            increaseContrast: increaseContrast)
        let filled = NopeControlAppearance.resolve(
            isSelected: false, idleFill: .control, prominence: .filled, isEnabled: false, isNightMode: isNightMode,
            increaseContrast: increaseContrast)
        #expect(stop == plain)
        #expect(filled == plain)
        #expect(stop.label != NopeColor.destructive)
    }

    /// Enabled is the default, the look of every state before issue #142.
    @Test(arguments: [NopeIdleFill.control, .tile, .backing, .none], [false, true])
    func enabledIsTheDefault(idleFill: NopeIdleFill, isSelected: Bool) {
        for isNightMode in [false, true] {
            let explicit = NopeControlAppearance.resolve(
                isSelected: isSelected, idleFill: idleFill, isEnabled: true, isNightMode: isNightMode, increaseContrast: false)
            let implicit = NopeControlAppearance.resolve(
                isSelected: isSelected, idleFill: idleFill, isNightMode: isNightMode, increaseContrast: false)
            #expect(explicit == implicit)
        }
    }

    /// A lens control during the first moment of a photo is disabled but drawn as enabled; any
    /// other disabled button is drawn disabled.
    @Test func theLensDelayKeepsTheEnabledLook() {
        #expect(NopeDrawnEnabled.isDrawnEnabled(isEnabled: true, drawsDisabledDimmed: true))
        #expect(NopeDrawnEnabled.isDrawnEnabled(isEnabled: true, drawsDisabledDimmed: false))
        #expect(NopeDrawnEnabled.isDrawnEnabled(isEnabled: false, drawsDisabledDimmed: false))
        #expect(!NopeDrawnEnabled.isDrawnEnabled(isEnabled: false, drawsDisabledDimmed: true))
    }

    /// A settings row's name: the disabled color while disabled, its own color otherwise. With
    /// Standard outside night mode the pair worked out on the system's rows (#142, option (a)).
    @Test func aDisabledRowsNameTakesTheDisabledColor() {
        #expect(NopeThemeState.drawn.theme == .standard)
        #expect(NopeRowLabel.color(isEnabled: true, isNightMode: false, increaseContrast: true, isDark: true) == nil)
        for (isDark, increaseContrast, hex) in [
            (false, false, 0x878787), (false, true, 0x666666), (true, false, 0x787878), (true, true, 0xA1A1A1),
        ] as [(Bool, Bool, UInt32)] {
            #expect(
                NopeRowLabel.color(isEnabled: false, isNightMode: false, increaseContrast: increaseContrast, isDark: isDark)
                    == NopeColor.swatch(NopeRGB(hex: hex)))
        }
        #expect(
            NopeRowLabel.color(isEnabled: false, isNightMode: true, increaseContrast: true, isDark: false)
                == NopeColor.nightDisabledLabelUnderMultiply)
    }

    /// In a theme other than Standard, and in night mode, a row's name takes the disabled color
    /// of the camera, whatever the appearance.
    @Test func aDisabledRowInAThemeTakesThePalettesColor() {
        let theme = (theme: NopeTheme.hotPink, palette: NopeTheme.hotPink.palette)
        for isDark in [false, true] {
            #expect(
                NopeColor.rowDisabledLabel(isNightMode: false, increaseContrast: false, isDark: isDark, drawing: theme)
                    == NopeColor.swatch(theme.palette.disabledLabel))
            #expect(
                NopeColor.rowDisabledLabel(isNightMode: false, increaseContrast: true, isDark: isDark, drawing: theme)
                    == NopeColor.swatch(theme.palette.disabledLabelHighContrast))
            #expect(
                NopeColor.rowDisabledLabel(isNightMode: true, increaseContrast: false, isDark: isDark)
                    == NopeColor.nightDisabledLabelUnderMultiply)
        }
    }

    /// The switch the app draws, disabled: in night mode the night values, in a theme the
    /// palette's, and the system's own drawing with Standard outside night mode.
    @Test func aDisabledSwitchTakesTheDisabledColors() {
        let night = NightModeSwitch.disabledColors(isNightMode: true, theme: .hotPink, increaseContrast: true)
        #expect(night?.fill == NopeColor.nightDisabledFillUnderMultiply)
        #expect(night?.label == NopeColor.nightDisabledLabelUnderMultiply)
        #expect(NightModeSwitch.disabledColors(isNightMode: false, theme: .standard, increaseContrast: false) == nil)
        let palette = NopeTheme.green.palette
        let green = NightModeSwitch.disabledColors(isNightMode: false, theme: .green, increaseContrast: false)
        #expect(green?.fill == NopeColor.swatch(palette.disabledFill))
        #expect(green?.label == NopeColor.swatch(palette.disabledLabel))
        let greenIncreased = NightModeSwitch.disabledColors(isNightMode: false, theme: .green, increaseContrast: true)
        #expect(greenIncreased?.label == NopeColor.swatch(palette.disabledLabelHighContrast))
    }

    /// The standard look's outline is 1 point unless a width is given.
    @Test func theOutlineIsOnePointByDefault() {
        let appearance = NopeControlAppearance(fill: .none, label: .white, secondaryLabel: .white, outline: .white)
        #expect(appearance.outlineWidth == NopeSize.outline)
        let increased = NopeControlAppearance.resolve(isSelected: false, idleFill: .control, isNightMode: false, increaseContrast: true)
        #expect(increased.outlineWidth == NopeSize.outline)
    }

    /// The Controls button's gray (issue #231; release-1.1-final.md, 2C): `#959595` with
    /// Standard, the darkest gray that keeps 7:1 with its black label. One step darker,
    /// `#949494`, is under 7:1, so the test fails if the gray is darkened.
    @Test func prominentFillIsTheDarkestGrayAtSevenToOne() {
        #expect(NopeThemeState.drawn.theme == .standard)
        #expect(DesignTokensTests.hex(NopeColor.prominentFill) == "#959595FF")
        let black = NopeRGB(hex: 0x000000)
        #expect(NopeRGB(hex: 0x959595).contrast(with: black) >= 7.0)
        #expect(NopeRGB(hex: 0x949494).contrast(with: black) < 7.0)
        let label = DesignTokensTests.contrast(NopeColor.prominentFill, NopeColor.selectedLabel)
        #expect(label >= 7.0, "the black label on the gray: \(label)")
        let row = DesignTokensTests.contrast(NopeColor.prominentFill, NopeColor.background)
        #expect(row >= 7.0, "the gray on the black row: \(row)")
    }

    /// With Standard, outside night mode and without Increase Contrast, a filled button that
    /// isn't selected is the gray with a black label and no outline.
    @Test(arguments: [NopeIdleFill.control, .tile, .backing, .none, .group])
    func filledWithStandardIsGrayWithABlackLabel(idleFill: NopeIdleFill) {
        #expect(NopeThemeState.drawn.theme == .standard)
        let appearance = NopeControlAppearance.resolve(
            isSelected: false, idleFill: idleFill, prominence: .filled, isNightMode: false, increaseContrast: false)
        #expect(appearance.fill == .color(NopeColor.prominentFill))
        #expect(appearance.label == NopeColor.selectedLabel)
        #expect(appearance.label == .black)
        #expect(appearance.secondaryLabel == NopeColor.selectedLabel)
        #expect(appearance.outline == nil, "no outline")
        #expect(appearance == NopeControlAppearance.prominent(isNightMode: false, increaseContrast: false))
        #expect(appearance != NopeControlAppearance.filled(isNightMode: false))
    }

    /// With Increase Contrast the filled button is the selected look: white with a black label
    /// (21:1), no outline.
    @Test func filledWithIncreaseContrastIsWhiteWithABlackLabel() {
        #expect(NopeThemeState.drawn.theme == .standard)
        let appearance = NopeControlAppearance.resolve(
            isSelected: false, idleFill: .control, prominence: .filled, isNightMode: false, increaseContrast: true)
        #expect(appearance == NopeControlAppearance.filled(isNightMode: false))
        #expect(appearance.fill == .color(.white))
        #expect(appearance.label == .black)
        #expect(appearance.outline == nil)
    }

    /// In night mode the fill is white under the multiply, drawn as the night red, with a black
    /// label and no outline (decision 118), with or without Increase Contrast: a gray would fall
    /// to 2.28:1 under the red.
    @Test(arguments: [false, true])
    func filledInNightModeIsARedFillWithABlackLabel(increaseContrast: Bool) {
        let appearance = NopeControlAppearance.resolve(
            isSelected: false, idleFill: .control, prominence: .filled, isNightMode: true, increaseContrast: increaseContrast)
        #expect(appearance.fill == .color(NopeColor.selectedFill))
        #expect(appearance.label == NopeColor.selectedLabel)
        #expect(appearance.secondaryLabel == NopeColor.selectedLabel)
        #expect(appearance.outline == nil)
        #expect(appearance == NopeControlAppearance.filled(isNightMode: true))
        let gray = DesignTokensTests.contrast(NopeColor.prominentFill, NopeColor.selectedLabel, multiply: NopeColor.night)
        #expect(gray < 4.5, "why night mode keeps the red: \(gray)")
    }

    /// A selected control is the selected look whatever its prominence; a filled button that
    /// isn't selected is never the standard look, and is the selected look in night mode and
    /// with Increase Contrast.
    @Test(arguments: [NopeIdleFill.control, .tile, .backing, .none, .group], [false, true])
    func selectedStaysSelectedWithEitherProminence(idleFill: NopeIdleFill, isNightMode: Bool) {
        for increaseContrast in [false, true] {
            let filled = NopeControlAppearance.resolve(
                isSelected: false, idleFill: idleFill, prominence: .filled, isNightMode: isNightMode,
                increaseContrast: increaseContrast)
            let selected = NopeControlAppearance.resolve(
                isSelected: true, idleFill: idleFill, isNightMode: isNightMode, increaseContrast: increaseContrast)
            let standard = NopeControlAppearance.resolve(
                isSelected: false, idleFill: idleFill, isNightMode: isNightMode, increaseContrast: increaseContrast)
            let selectedFilled = NopeControlAppearance.resolve(
                isSelected: true, idleFill: idleFill, prominence: .filled, isNightMode: isNightMode,
                increaseContrast: increaseContrast)
            #expect(selectedFilled == selected)
            #expect(selected == NopeControlAppearance.filled(isNightMode: isNightMode))
            #expect(filled != standard)
            #expect(
                filled == NopeControlAppearance.prominent(isNightMode: isNightMode, increaseContrast: increaseContrast))
            #expect((filled == selected) == (isNightMode || increaseContrast))
            #expect(filled.outlineWidth == NopeSize.outline)
        }
    }

    /// A disabled filled button keeps the disabled look.
    @Test(arguments: [false, true], [false, true])
    func aDisabledFilledButtonKeepsTheDisabledLook(isNightMode: Bool, increaseContrast: Bool) {
        let appearance = NopeControlAppearance.resolve(
            isSelected: false, idleFill: .control, prominence: .filled, isEnabled: false, isNightMode: isNightMode,
            increaseContrast: increaseContrast)
        #expect(
            appearance
                == NopeControlAppearance.disabled(
                    isSelected: false, idleFill: .control, isNightMode: isNightMode, increaseContrast: increaseContrast))
    }

    /// A destructive role doesn't turn the filled look red.
    @Test func filledIgnoresTheDestructiveRole() {
        let appearance = NopeControlAppearance.resolve(
            isSelected: false, idleFill: .control, isDestructive: true, prominence: .filled, isNightMode: false,
            increaseContrast: false)
        #expect(appearance == NopeControlAppearance.prominent(isNightMode: false, increaseContrast: false))
    }

    /// In each provided theme other than Standard the filled button keeps the theme's own pair
    /// (the owner's choice for 1.1): the selected fill with the selected label, no outline; the
    /// fill at least 3:1 against the theme's background and row (1.4.11) and the label at least
    /// 7:1 on the fill, worked out with the WCAG 2.2 formula. With Standard: the gray at 7:1
    /// both ways, and 5.25:1 in night mode.
    @Test(arguments: NopeTheme.provided)
    func filledHoldsItsContrastInEveryTheme(theme: NopeTheme) {
        let palette = theme.palette
        let drawn = (theme: theme, palette: palette)
        let appearance = NopeControlAppearance.prominent(isNightMode: false, increaseContrast: false, drawing: drawn)
        #expect(appearance.outline == nil)
        guard !theme.isStandard else {
            #expect(appearance.fill == .color(NopeColor.prominentFill(drawing: drawn)))
            #expect(DesignTokensTests.hex(NopeColor.prominentFill(drawing: drawn)) == "#959595FF")
            #expect(appearance.label == NopeColor.selectedLabel)
            let night = DesignTokensTests.contrast(NopeColor.selectedFill, NopeColor.selectedLabel, multiply: NopeColor.night)
            #expect((night * 100).rounded() / 100 == 5.25)
            #expect(DesignTokensTests.contrast(NopeColor.selectedFill, NopeColor.background, multiply: NopeColor.night) == night)
            return
        }
        #expect(appearance.fill == .color(NopeColor.swatch(palette.selectedFill)), "\(theme)")
        #expect(appearance.label == NopeColor.swatch(palette.selectedLabel), "\(theme)")
        #expect(appearance.secondaryLabel == NopeColor.swatch(palette.selectedLabel), "\(theme)")
        #expect(palette.selectedFill.contrast(with: palette.selectedLabel) >= 7, "label on fill, \(theme)")
        #expect(palette.selectedFill.contrast(with: palette.background) >= 3, "fill on background, \(theme)")
        #expect(palette.selectedFill.contrast(with: palette.row) >= 3, "fill on row, \(theme)")
    }

    /// No other button changes: the default prominence is standard, the 1.0.0 look in every state.
    @Test(arguments: [NopeIdleFill.control, .tile, .backing, .none], [false, true])
    func standardProminenceIsTheDefault(idleFill: NopeIdleFill, isNightMode: Bool) {
        for increaseContrast in [false, true] {
            let explicit = NopeControlAppearance.resolve(
                isSelected: false, idleFill: idleFill, prominence: .standard, isNightMode: isNightMode,
                increaseContrast: increaseContrast)
            let implicit = NopeControlAppearance.resolve(
                isSelected: false, idleFill: idleFill, isNightMode: isNightMode, increaseContrast: increaseContrast)
            #expect(explicit == implicit)
        }
    }
}

/// The button styles and the deprecated 0.3.0 styles can be created with their defaults.
@MainActor
struct NopeButtonStylesTests {
    @Test func stylesHaveTheDesignDefaults() {
        #expect(NopeIconButtonStyle().size == NopeSize.iconButton)
        #expect(!NopeIconButtonStyle().isSelected)
        #expect(NopeIconButtonStyle().prominence == .standard)
        #expect(NopeIconButtonStyle(size: NopeSize.thumbnail, prominence: .filled).prominence == .filled)
        let capsule = NopeCapsuleStyle()
        #expect(capsule.size == NopeSize.capsule)
        #expect(!capsule.isSelected)
        #expect(capsule.role == nil)
        #expect(capsule.idleFill == .control)
        // Every capsule but the Controls button in clean view keeps the standard prominence.
        #expect(capsule.prominence == .standard)
        let controls = NopeCapsuleStyle(size: NopeSize.capsuleLarge, labelPadding: NopeSpace.s, prominence: .filled)
        #expect(controls.prominence == .filled)
        #expect(controls.size == NopeSize.capsuleLarge)
        #expect(controls.horizontalPadding == NopeSpace.s)
        #expect(capsule.horizontalPadding == NopeSpace.m)
        #expect(NopeCapsuleStyle(isCompact: true).horizontalPadding == NopeSpace.s)
        // A lens: 4 points each side, as in the design's lens group.
        #expect(NopeCapsuleStyle(isCompact: true, labelPadding: NopeSpace.xxs).horizontalPadding == NopeSpace.xxs)
        #expect(NopeTileStyle(isOn: true).minHeight == NopeSize.tileMin)
        #expect(NopeTileStyle(isOn: true).alignment == .leading)
        #expect(!NopePillStyle().isSelected)
        #expect(!NopePillStyle().isOnPicture)
    }

    @Test func cameraColorsForwardToTheTokens() {
        #expect(CameraStyle.fact.color == NopeColor.fact)
        #expect(CameraStyle.warning.color == NopeColor.warning)
    }

    @Test func galleryCanBeCreated() {
        _ = NopeButtonGallery()
        _ = NopeButtonGallery(isNightMode: true).body
        _ = FilledIncreasedContrastSample(isNightMode: false).body
        _ = FilledIncreasedContrastSample(isNightMode: true).body
        for kind in DisabledIncreasedContrastSample.Kind.allCases {
            for isNightMode in [false, true] {
                let sample = DisabledIncreasedContrastSample(kind: kind, isNightMode: isNightMode)
                _ = sample.body
                #expect(sample.appearance.label != NopeColor.label)
            }
        }
        _ = NopeRowButtonStyle()
    }

    /// The Controls button can be drawn and turns clean view off (its look is measured on screen
    /// by `CleanViewContrastUITests`). Its word grows up to XXXL upright and up to Large while
    /// the iPhone is sideways.
    @Test func showControlsCanBeDrawnAndActs() {
        var opened = false
        let button = ShowControlsButton { opened = true }
        _ = button.body
        button.action()
        #expect(opened)
        #expect(ShowControlsButton.largestTextSize(isSideways: false) == .xxxLarge)
        #expect(ShowControlsButton.largestTextSize(isSideways: true) == .large)
    }
}
