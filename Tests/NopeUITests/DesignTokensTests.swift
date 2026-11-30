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
        #expect(Self.hex(NopeColor.labelSecondaryLight) == "#6D6D72FF")
        #expect(Self.hex(NopeColor.primaryActionFill) == "#FFFFFFFF")
        #expect(Self.hex(NopeColor.primaryActionLabel) == "#000000FF")
        #expect(Self.hex(NopeColor.primaryActionFill, scheme: .light) == "#000000FF")
        #expect(Self.hex(NopeColor.primaryActionLabel, scheme: .light) == "#FFFFFFFF")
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
        #expect(NopeColor.separator == nil)
        #expect(NopeColor.cameraBackground == NopeColor.launchBackground)
        #expect(NopeMaterial.rowOverlayOpacity == 0.72)
        #expect(NopeMaterial.tileGray == Color(uiColor: .systemGray))
        // With Standard a tile is 1.0.0's 30% system gray over its backing, solid or not.
        #expect(NopeMaterial.tileOverlay(isSolid: false) == Color(uiColor: .systemGray).opacity(0.3))
        #expect(NopeMaterial.tileOverlay(isSolid: true) == Color(uiColor: .systemGray).opacity(0.3))
        #expect(SecondaryText.lightGray == NopeColor.labelSecondaryLight)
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
        #expect(Self.hex(NopeColor.pictureEmpty) == Self.hex(Color(white: 0.15)))
        #expect(Self.hex(NopeColor.viewfinderPlaceholder) == "#000000FF")
        #expect(Self.hex(NopeColor.privacyCover) == "#000000FF")
        #expect(Self.hex(NopeColor.privacyCoverLabel) == "#FFFFFFFF")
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
                for theme in [NopeTheme.green, .red, .blue, .purpleAndYellow, .gray] {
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
        #expect(NopeMaterial.rowOverlayOpacity == 0.72)
        // Kept at the 0.3.0 value that passed the iPad audit; tokens.md says 86%.
        #expect(NopeMaterial.backingDimming == 0.9)
    }

    @Test(arguments: [false, true])
    func materialsTurnSolidWithReduceTransparencyOrIncreaseContrast(isOn: Bool) {
        for material in [NopeMaterial.backing, .tile] {
            #expect(material.isSolid(reduceTransparency: isOn, increaseContrast: false) == isOn)
            #expect(material.isSolid(reduceTransparency: false, increaseContrast: isOn) == isOn)
        }
        #expect(NopeMaterial.solid.isSolid(reduceTransparency: isOn, increaseContrast: isOn))
        #expect(!NopeMaterial.rowOverlay.isSolid(reduceTransparency: isOn, increaseContrast: isOn))
    }

    @Test func motionTokensMatchTheDesign() throws {
        let documented = try Self.rows(under: "enum NopeMotion")
        #expect(documented.map(\.name) == NopeMotion.all.map(\.name))
        #expect(NopeMotion.panel == .snappy(duration: 0.3))
        #expect(NopeMotion.select == .snappy(duration: 0.2))
        #expect(NopeMotion.fade == .easeInOut(duration: 0.2))
    }

    @Test func reduceMotionCrossfadesAndStopsSliding() {
        #expect(NopeMotion.panel(reduceMotion: false) == NopeMotion.panel)
        #expect(NopeMotion.panel(reduceMotion: true) == .easeInOut(duration: 0.2))
        #expect(NopeMotion.select(reduceMotion: false) == NopeMotion.select)
        #expect(NopeMotion.select(reduceMotion: true) == nil)
        _ = NopeMotion.panelTransition(reduceMotion: true)
        _ = NopeMotion.panelTransition(reduceMotion: false)
    }

    @Test func pressedAndDisabledStates() {
        #expect(NopeMotion.opacity(isPressed: false, isEnabled: true) == 1)
        #expect(NopeMotion.opacity(isPressed: true, isEnabled: true) == 0.7)
        #expect(NopeMotion.opacity(isPressed: false, isEnabled: false) == 0.4)
        #expect(NopeMotion.opacity(isPressed: true, isEnabled: false) == 0.4)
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
        #expect(Self.contrast(NopeColor.label, NopeColor.controlFill) >= 4.5)
        #expect(Self.contrast(NopeColor.labelSecondary, .black) >= 4.5)
        #expect(Self.contrast(NopeColor.labelSecondary, NopeColor.controlFill) >= 4.5)
        #expect(Self.contrast(NopeColor.stripIdle, .black) >= 4.5)
        #expect(Self.contrast(NopeColor.selectedLabel, NopeColor.selectedFill) >= 4.5)
        #expect(Self.contrast(NopeColor.selectedLabelSecondary, NopeColor.selectedFill) >= 4.5)
        #expect(Self.contrast(NopeColor.destructive, NopeColor.controlFill) >= 4.5)
        #expect(Self.contrast(NopeColor.peaking, .black) >= 3)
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

    // MARK: - The quiet Show Controls button (issue #120)

    /// The quiet tokens' values (release-1.1.md, 1.3): `#767676` with Standard, and a 1.5 pt ring.
    @Test func quietTokensMatchTheDesign() {
        #expect(Self.hex(NopeColor.quietControl) == "#767676FF")
        #expect(Self.hex(NopeColor.quietControl, scheme: .light) == "#767676FF")
        #expect(NopeSize.quietOutline == 1.5)
        #expect(NopeSize.quietOutline > NopeSize.outline)
    }

    /// Each quiet color, worked out on black with the WCAG 2.2 formula: at least 3:1 for a symbol
    /// and its ring (1.4.11), and the normal gray at least 4.5:1, so a screenshot keeps a margin
    /// above 3:1 after anti-aliasing. The night colors are drawn under the multiply by pure red.
    @Test func quietColorsMeetContrastOnBlack() {
        let red = NopeColor.night
        let normal = Self.contrast(NopeColor.quietControl, .black)
        #expect(normal >= 4.5)
        #expect((normal * 100).rounded() / 100 == 4.62)
        let night = Self.contrast(NopeColor.nightOutlineUnderMultiply, .black, multiply: red)
        #expect(night >= 3)
        #expect((night * 100).rounded() / 100 == 3.57)
        let nightIncreased = Self.contrast(NopeColor.label, .black, multiply: red)
        #expect(nightIncreased >= 3)
        #expect((nightIncreased * 100).rounded() / 100 == 5.25)
        // Quieter than the standard look's white symbol, which is 21:1.
        #expect(normal < Self.contrast(NopeColor.label, .black))
    }

    /// In every provided theme the quiet color is the palette's secondary text, which is at least
    /// 4.5:1 on the theme's background (release-1.1.md, 1.2, "In a theme"), so the 3:1 floor
    /// holds with the same margin. Measured on screen by group T2, once a theme can be chosen.
    /// The token itself follows a theme: drawn through a store of its own (so the other tests
    /// keep drawing Standard), `quietControl` is the palette's secondary text in every provided
    /// theme other than Standard, `#767676` with Standard, and Standard again in Night Mode.
    @MainActor
    @Test func quietControlReadsTheThemesSecondaryText() {
        let store = NopeThemeState.Store()
        #expect(Self.hex(NopeColor.quietControl(drawing: store.drawn)) == "#767676FF")
        for theme in NopeTheme.provided where !theme.isStandard {
            store.draw(theme, isNightMode: false)
            let palette = theme.palette
            #expect(NopeColor.quietControl(drawing: store.drawn) == NopeColor.swatch(palette.labelSecondary), "\(theme)")
            #expect(Self.hex(NopeColor.quietControl(drawing: store.drawn)) == palette.labelSecondary.description + "FF")
        }
        store.draw(.red, isNightMode: true)
        #expect(Self.hex(NopeColor.quietControl(drawing: store.drawn)) == "#767676FF")
        #expect(NopeThemeState.drawn.theme == .standard)
    }

    @Test(arguments: NopeTheme.provided)
    func quietColorHoldsInEveryTheme(theme: NopeTheme) {
        let palette = theme.palette
        #expect(palette.labelSecondary.contrast(with: palette.background) >= 4.5, "\(theme)")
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

    /// The standard look's outline is 1 point unless a width is given.
    @Test func theOutlineIsOnePointByDefault() {
        let appearance = NopeControlAppearance(fill: .none, label: .white, secondaryLabel: .white, outline: .white)
        #expect(appearance.outlineWidth == NopeSize.outline)
        let increased = NopeControlAppearance.resolve(isSelected: false, idleFill: .control, isNightMode: false, increaseContrast: true)
        #expect(increased.outlineWidth == NopeSize.outline)
    }

    /// The quiet look (issue #120; release-1.1.md, 1.2): no fill, and a 1.5 pt ring and the symbol
    /// in one dim color.
    @Test func quietIsARingAndSymbolInTheQuietGray() {
        let appearance = NopeControlAppearance.resolve(
            isSelected: false, idleFill: .control, prominence: .quiet, isNightMode: false, increaseContrast: false)
        #expect(appearance.fill == .none)
        #expect(appearance.label == NopeColor.quietControl)
        #expect(appearance.secondaryLabel == NopeColor.quietControl)
        #expect(appearance.outline == NopeColor.quietControl)
        #expect(appearance.outlineWidth == NopeSize.quietOutline)
    }

    /// With Increase Contrast the quiet button is the standard look: the control fill, the white
    /// symbol and the 1 pt outline.
    @Test func quietWithIncreaseContrastIsTheStandardLook() {
        let quiet = NopeControlAppearance.resolve(
            isSelected: false, idleFill: .control, prominence: .quiet, isNightMode: false, increaseContrast: true)
        let standard = NopeControlAppearance.resolve(isSelected: false, idleFill: .control, isNightMode: false, increaseContrast: true)
        #expect(quiet == standard)
        #expect(quiet.fill == .color(NopeColor.controlFill))
        #expect(quiet.label == NopeColor.label)
        #expect(quiet.outline == NopeColor.labelSecondary)
        #expect(quiet.outlineWidth == NopeSize.outline)
        #expect(NopeControlAppearance.quiet(isNightMode: false, increaseContrast: true) == nil)
    }

    /// In night mode the fill is dropped and the ring and the eye are the night outline's red
    /// (`#CC0000` under the multiply); with Increase Contrast too, the full night red.
    @Test(arguments: [false, true])
    func quietInNightModeIsRedWithNoFill(increaseContrast: Bool) {
        let appearance = NopeControlAppearance.resolve(
            isSelected: false, idleFill: .control, prominence: .quiet, isNightMode: true, increaseContrast: increaseContrast)
        let color = increaseContrast ? NopeColor.label : NopeColor.nightOutlineUnderMultiply
        #expect(appearance.fill == .none)
        #expect(appearance.label == color)
        #expect(appearance.secondaryLabel == color)
        #expect(appearance.outline == color)
        #expect(appearance.outlineWidth == NopeSize.quietOutline)
    }

    /// Selected wins over prominence, as for every control (Show Controls is never selected).
    @Test(arguments: [false, true], [false, true])
    func selectedIgnoresProminence(isNightMode: Bool, increaseContrast: Bool) {
        let quiet = NopeControlAppearance.resolve(
            isSelected: true, idleFill: .control, prominence: .quiet, isNightMode: isNightMode, increaseContrast: increaseContrast)
        let standard = NopeControlAppearance.resolve(
            isSelected: true, idleFill: .control, isNightMode: isNightMode, increaseContrast: increaseContrast)
        #expect(quiet == standard)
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
        #expect(NopeIconButtonStyle(size: NopeSize.thumbnail, prominence: .quiet).prominence == .quiet)
        let capsule = NopeCapsuleStyle()
        #expect(capsule.size == NopeSize.capsule)
        #expect(!capsule.isSelected)
        #expect(capsule.role == nil)
        #expect(capsule.idleFill == .control)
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
        _ = QuietIncreasedContrastSample(isNightMode: false).body
        _ = QuietIncreasedContrastSample(isNightMode: true).body
    }

    /// Show Controls can be drawn and turns clean view off (its quiet look is measured on screen
    /// by `CleanViewContrastUITests`).
    @Test func showControlsCanBeDrawnAndActs() {
        var opened = false
        let button = ShowControlsButton { opened = true }
        _ = button.body
        button.action()
        #expect(opened)
    }
}
