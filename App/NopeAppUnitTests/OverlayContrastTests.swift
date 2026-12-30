import Foundation
@testable import NopeCore
import SwiftUI
import Testing

@testable import NopeUI

/// The shared background over the live picture (issue #250; docs/design/release-1.1-final.md,
/// section 25) and Q's solid panel (issue #264, section 36): the token's value in each theme, the
/// cases in which it is solid, and the contrast of the text drawn on it by calculation.
///
/// The calculation mixes the panel color into a uniform white and a uniform black scene at the
/// token's opacity, per sRGB component (`NopeRGB.mixed(toward:by:)`), and leaves out the system
/// material under the panel. That is an assumption: `OverlayContrastUITests` measures the same
/// backgrounds through the real material on the simulated camera's white and black scenes.
struct OverlayContrastTests {
    /// WCAG 2.2's minimum for text (1.4.3).
    static let textMinimum = 4.5

    /// What the manual controls' small text keeps: 7:1, WCAG 2.2's enhanced contrast (1.4.6).
    static let smallTextMinimum = 7.0

    /// The floor of disabled text and symbols (issue #142, decision 51).
    static let disabledMinimum = 3.0

    /// The margin a value below 90% keeps over 4.5:1 for secondary text, as the disabled color's
    /// 3.15:1 keeps over 3:1 (`NopeThemePalette.disabledMinimum`): a measurement from a
    /// screenshot reads a little lower after anti-aliasing.
    static let secondaryMargin = 0.15

    /// The two scenes that bound every scene behind the background.
    static let scenes: [NopeRGB] = [.white, .black]

    /// The text colors drawn over the live picture with Standard: white, the secondary 69% gray
    /// (`#B0B0B0`), the tile names' 83% gray (`#D4D4D4`), and the disabled color over the
    /// picture, `#878787` (``NopeColor/disabledLabelHighContrast``).
    static let standardText: [(name: String, color: NopeRGB, minimum: Double)] = [
        ("label", .white, textMinimum), ("labelSecondary", NopeRGB(hex: 0xB0B0B0), textMinimum),
        ("stripIdle", NopeRGB(hex: 0xD4D4D4), textMinimum),
        ("disabledLabelHighContrast", NopeRGB(hex: 0x878787), disabledMinimum),
    ]

    /// A theme's text colors over the live picture, with their minimums.
    static func text(of palette: NopeThemePalette) -> [(name: String, color: NopeRGB, minimum: Double)] {
        [
            ("label", palette.label, textMinimum), ("labelSecondary", palette.labelSecondary, textMinimum),
            ("stripIdle", palette.stripIdle, textMinimum),
            ("disabledLabelHighContrast", palette.disabledLabelHighContrast, disabledMinimum),
        ]
    }

    /// The lowest contrast of a color on a ground mixed into each scene at an opacity.
    static func worst(_ text: NopeRGB, on ground: NopeRGB, opacity: Double) -> Double {
        scenes.map { text.contrast(with: ground.mixed(toward: $0, by: 1 - opacity)) }.min() ?? 0
    }

    /// The lowest passing value of the shared background in each theme (decision 138): 80% with Standard, 88% with Blue and
    /// White, 90% with the others and Custom; the dark themes of 1.2.0 (issue #257) by the same
    /// rule, 84% to 90%. The rows over the picture take the same value.
    @Test func theSharedTokenHasOneValuePerTheme() {
        let expected: [NopeTheme.Identifier: Double] = [
            .standard: 0.8, .custom: 0.9, .blue: 0.88, .orange: 0.9, .white: 0.88, .hotPink: 0.9, .green: 0.9, .red: 0.9,
            .purpleAndYellow: 0.9, .gray: 0.9, .darkHotPink: 0.84, .darkGreen: 0.86, .darkRed: 0.84, .darkBlue: 0.84,
            .darkOrange: 0.86, .darkPurpleAndYellow: 0.9, .darkGray: 0.86,
        ]
        for identifier in NopeTheme.Identifier.allCases {
            #expect(NopeMaterial.passingDimming(for: identifier) == expected[identifier], "\(identifier)")
            // No theme is drawn more opaque than the value its secondary text is worked out for.
            #expect(NopeMaterial.passingDimming(for: identifier) <= NopeThemePalette.panelBackingOpacity)
        }
        #expect(NopeThemeState.drawn.theme == .standard)
        #expect(NopeMaterial.passingDimming == 0.8)
        // Every theme starts at one value, and it is under no theme's passing one (issue #446).
        #expect(NopeMaterial.defaultOverlayOpacity == 0.9)
        #expect(NopeTheme.Identifier.allCases.allSatisfy { NopeMaterial.passingDimming(for: $0) <= NopeMaterial.defaultOverlayOpacity })
        #expect(NopeMaterial.photoBackingDimming == 0.9)
    }

    /// With Standard, every text color over the picture keeps its minimum on the panel at 80% and
    /// on the rows at 80%, over white and over black; secondary text with the margin.
    @Test func standardTextHoldsAtEightyPercent() {
        let opacity = NopeMaterial.passingDimming(for: .standard)
        for (name, color, minimum) in Self.standardText {
            let ratio = Self.worst(color, on: .black, opacity: opacity)
            #expect(ratio >= minimum + (name == "labelSecondary" ? Self.secondaryMargin : 0), "\(name): \(ratio)")
        }
        // The disabled color Standard draws elsewhere (#6B6B6B) would not hold over the picture at
        // 80%: why disabled words over the picture take the lighter gray.
        #expect(Self.worst(NopeRGB(hex: 0x6B6B6B), on: .black, opacity: opacity) < Self.disabledMinimum)
    }

    /// In each provided theme other than Standard, every text color over the picture keeps its
    /// minimum on the panel at the theme's value, over white and over black, and every color the
    /// rows over the picture draw text in keeps it on the background at that value. The rows draw
    /// no secondary text: their names are in the tile names' color, and the secondary color is
    /// only an outline with Increase Contrast, when the rows are solid.
    @Test(arguments: NopeTheme.provided.filter { !$0.isStandard })
    func themeTextHoldsAtItsValue(theme: NopeTheme) {
        let palette = theme.palette
        let opacity = NopeMaterial.passingDimming(for: theme.identifier)
        for (name, color, minimum) in Self.text(of: palette) {
            let onPanel = Self.worst(color, on: palette.panel, opacity: opacity)
            #expect(onPanel >= minimum, "\(theme.identifier) \(name) on the panel: \(onPanel)")
            // A tile on the picture: the theme's control fill at 30% over the panel at the
            // theme's value; tiles draw names in the tile names' color and values in the text color.
            if name == "label" || name == "stripIdle" {
                for scene in Self.scenes {
                    let tile = palette.controlFill.mixed(
                        toward: palette.panel.mixed(toward: scene, by: 1 - opacity), by: 1 - NopeMaterial.tileFillOpacity)
                    let onTile = color.contrast(with: tile)
                    #expect(onTile >= minimum, "\(theme.identifier) \(name) on a tile: \(onTile)")
                }
            }
            guard name != "labelSecondary" else { continue }
            let onRow = Self.worst(color, on: palette.background, opacity: opacity)
            #expect(onRow >= minimum, "\(theme.identifier) \(name) on the rows: \(onRow)")
        }
    }

    /// The small text of the manual controls (a readout's "A" and "M", the meter scale's word and
    /// numbers, the dial's range line, notes and meter) and of the mode cards is in the text color and keeps 7:1,
    /// the least at which a finding of the accessibility audit is set aside (WCAG 2.2, 1.4.6), in
    /// every provided theme: on the panel and on a tile over a white and a black scene, and on an
    /// open readout, filled with the text color. The secondary text and the tile names' color
    /// don't, which is why this text doesn't take them (the maintainer's decision of 2026-12-26).
    @Test(arguments: NopeTheme.provided)
    func theManualControlsSmallTextHoldsSevenToOne(theme: NopeTheme) {
        let palette = theme.palette
        let opacity = NopeMaterial.passingDimming(for: theme.identifier)
        // Standard draws a black panel and the system gray's tiles (`standardTilesHold`).
        let panel = theme.isStandard ? NopeRGB.black : palette.panel
        let tileGray = theme.isStandard ? NopeRGB(hex: 0x8E8E93) : palette.controlFill
        for scene in Self.scenes {
            let backing = panel.mixed(toward: scene, by: 1 - opacity)
            let tile = tileGray.mixed(toward: backing, by: 1 - NopeMaterial.tileFillOpacity)
            #expect(palette.label.contrast(with: backing) >= Self.smallTextMinimum, "\(theme.identifier) on the panel")
            #expect(palette.label.contrast(with: tile) >= Self.smallTextMinimum, "\(theme.identifier) on a tile")
        }
        #expect(palette.selectedLabel.contrast(with: palette.selectedFill) >= Self.smallTextMinimum, "\(theme.identifier) open")
        #expect(Self.worst(palette.labelSecondary, on: panel, opacity: opacity) < Self.smallTextMinimum)
    }

    /// A button that lies on the picture itself, as a wide video's lens buttons do: its label, in the
    /// text color, keeps 4.5:1 on its fill at the lowest value without the text's edge, and so at
    /// the default too (issue #446).
    @Test(arguments: NopeTheme.provided)
    func buttonsOnThePictureHold(theme: NopeTheme) {
        let palette = theme.palette
        let ratio = Self.worst(palette.label, on: palette.controlFill, opacity: NopeMaterial.passingDimming(for: theme.identifier))
        #expect(ratio >= Self.textMinimum, "\(theme.identifier): \(ratio)")
    }

    /// The meter scale's line marks the match in the accent color, a symbol that keeps 3:1 on the
    /// panel in every provided theme; Standard's teal, resolved in the dark appearance, too.
    @Test(arguments: NopeTheme.provided.filter { !$0.isStandard })
    func theMeterLinesAccentHolds(theme: NopeTheme) {
        let palette = theme.palette
        let ratio = Self.worst(palette.accent, on: palette.panel, opacity: NopeMaterial.passingDimming(for: theme.identifier))
        #expect(ratio >= Self.disabledMinimum, "\(theme.identifier): \(ratio)")
    }

    /// Standard's meter line: the teal of ``NopeColor/fact`` on the black panel at 80% over each
    /// scene keeps 3:1.
    @Test func standardMeterLineHolds() {
        let teal = DesignTokensTests.luminance(NopeColor.fact)
        for scene in Self.scenes {
            let ground = NopeRGB.black.mixed(toward: scene, by: 1 - NopeMaterial.passingDimming(for: .standard))
            let ratio = (max(teal, ground.relativeLuminance) + 0.05) / (min(teal, ground.relativeLuminance) + 0.05)
            #expect(ratio >= Self.disabledMinimum, "teal over \(scene): \(ratio)")
        }
    }

    /// Standard's tiles on the picture: white values and names in the tile names' gray on the
    /// system gray (`#8E8E93`, an assumption: the dark appearance's value) at 30% over the panel
    /// at 80%.
    @Test func standardTilesHold() {
        let opacity = NopeMaterial.passingDimming(for: .standard)
        for scene in Self.scenes {
            let tile = NopeRGB(hex: 0x8E8E93).mixed(
                toward: NopeRGB.black.mixed(toward: scene, by: 1 - opacity), by: 1 - NopeMaterial.tileFillOpacity)
            #expect(NopeRGB.white.contrast(with: tile) >= Self.textMinimum)
            #expect(NopeRGB(hex: 0xD4D4D4).contrast(with: tile) >= Self.textMinimum)
        }
    }

    /// A notice line on the live picture takes the shared token; on a saved photo in the viewer,
    /// the backing as it was; on a page, none.
    @Test func noticeLinesTakeTheirPlacesMaterial() {
        #expect(NoticeLine.Placement.page.material == nil)
        #expect(NoticeLine.Placement.picture.material == .backing)
        #expect(NoticeLine.Placement.photo.material == .photoBacking)
    }

    /// Each theme's value is the most transparent in steps of 2 below 90% at which its secondary
    /// text keeps 4.5:1 with the margin; a theme with no such value keeps 90%, today's value,
    /// for which its secondary text is worked out to 4.5:1 (decision 138: "otherwise the most
    /// transparent value at which they do").
    @Test(arguments: NopeTheme.provided.filter { !$0.isStandard })
    func eachThemeTakesItsMostTransparentPassingValue(theme: NopeTheme) {
        let palette = theme.palette
        let opacity = NopeMaterial.passingDimming(for: theme.identifier)
        let secondary = { Self.worst(palette.labelSecondary, on: palette.panel, opacity: $0) }
        let wanted = Self.textMinimum + Self.secondaryMargin
        if opacity < NopeThemePalette.panelBackingOpacity {
            #expect(secondary(opacity) >= wanted, "\(theme.identifier) at \(opacity): \(secondary(opacity))")
        } else {
            #expect(secondary(opacity) >= Self.textMinimum, "\(theme.identifier) at \(opacity): \(secondary(opacity))")
        }
        #expect(secondary(opacity - 0.02) < wanted, "\(theme.identifier) holds at \(opacity - 0.02) too")
    }

    /// The theme colors `OverlayContrastUITests` measures against are the palettes' own (that
    /// target can't import NopeCore, so it lists them).
    @Test func theUITestsListTheThemesColors() {
        let purple = NopeTheme.purpleAndYellow.palette
        #expect(purple.panel == NopeRGB(hex: 0x361E66))
        #expect(purple.label == NopeRGB(hex: 0xFFD60A))
        #expect(purple.labelSecondary == NopeRGB(hex: 0xCFA926))
        #expect(purple.stripIdle == NopeRGB(hex: 0xDEB81D))
        #expect(purple.disabledLabelHighContrast == NopeRGB(hex: 0xC29D2D))
        let blue = NopeTheme.blue.palette
        #expect(blue.panel == NopeRGB(hex: 0x093377))
        #expect(blue.label == NopeRGB(hex: 0xFFFFFF))
        #expect(blue.labelSecondary == NopeRGB(hex: 0xB3C3DB))
        #expect(blue.stripIdle == NopeRGB(hex: 0xD6DEEB))
        #expect(blue.disabledLabelHighContrast == NopeRGB(hex: 0x9DB1D1))
        let white = NopeTheme.white.palette
        #expect(white.panel == NopeRGB(hex: 0xF1F1F2))
        #expect(white.label == NopeRGB(hex: 0x1C1C1E))
        #expect(white.labelSecondary == NopeRGB(hex: 0x59595B))
        #expect(white.stripIdle == NopeRGB(hex: 0x434344))
        #expect(white.disabledLabelHighContrast == NopeRGB(hex: 0x656566))
        let pink = NopeTheme.hotPink.palette
        #expect(pink.panel == NopeRGB(hex: 0xFF80BF))
        #expect(pink.label == NopeRGB(hex: 0x000000))
        #expect(pink.labelSecondary == NopeRGB(hex: 0x4F2138))
        #expect(pink.stripIdle == NopeRGB(hex: 0x2B121F))
        #expect(pink.disabledLabelHighContrast == NopeRGB(hex: 0x54233B))
    }

    /// The backing, the tile's backing and the rows over the picture are solid with Reduce
    /// Transparency, with Increase Contrast and in Night Mode (decision 140); Q's panel and the
    /// banner are always solid; the viewer's and Compare's backing keeps the rule it had.
    @Test(arguments: [false, true], [false, true])
    func materialsTurnSolid(reduceTransparency: Bool, increaseContrast: Bool) {
        for isNightMode in [false, true] {
            let any = reduceTransparency || increaseContrast || isNightMode
            for material in [NopeMaterial.backing, .tile, .rowOverlay] {
                #expect(
                    material.isSolid(
                        reduceTransparency: reduceTransparency, increaseContrast: increaseContrast, isNightMode: isNightMode)
                        == any)
            }
            #expect(
                NopeMaterial.solid.isSolid(
                    reduceTransparency: reduceTransparency, increaseContrast: increaseContrast, isNightMode: isNightMode))
            #expect(
                NopeMaterial.photoBacking.isSolid(
                    reduceTransparency: reduceTransparency, increaseContrast: increaseContrast, isNightMode: isNightMode)
                    == (reduceTransparency || increaseContrast))
        }
    }

    /// What each material tells its content it is drawn on: Q's solid panel is ``NopeSurface/solid``,
    /// the backgrounds over the picture ``NopeSurface/picture``; a tile and the viewer's backing
    /// leave the surface they are on.
    @Test func materialsSetTheSurface() {
        #expect(NopeMaterial.solid.surface == .solid)
        #expect(NopeMaterial.backing.surface == .picture)
        #expect(NopeMaterial.rowOverlay.surface == .picture)
        #expect(NopeMaterial.tile.surface == nil)
        #expect(NopeMaterial.photoBacking.surface == nil)
        #expect(EnvironmentValues().nopeSurface == .page)
        #expect(!EnvironmentValues().isNightMode)
    }

    /// Disabled words without a fill take the lighter disabled color over the live picture,
    /// outside Night Mode; everywhere else, and every other disabled control, is unchanged.
    @Test func disabledWordsOverThePictureTakeTheLighterGray() {
        func label(_ appearance: NopeControlAppearance) -> String { DesignTokensTests.hex(appearance.label) }
        let over = NopeControlAppearance.resolve(
            isSelected: false, idleFill: .none, isEnabled: false, isNightMode: false, increaseContrast: false,
            isOverPicture: true)
        #expect(label(over) == DesignTokensTests.hex(NopeColor.disabledLabelHighContrast))
        #expect(label(over) == "#878787FF")
        let page = NopeControlAppearance.resolve(
            isSelected: false, idleFill: .none, isEnabled: false, isNightMode: false, increaseContrast: false)
        #expect(label(page) == DesignTokensTests.hex(NopeColor.disabledLabel))
        let night = NopeControlAppearance.resolve(
            isSelected: false, idleFill: .none, isEnabled: false, isNightMode: true, increaseContrast: false,
            isOverPicture: true)
        #expect(label(night) == DesignTokensTests.hex(NopeColor.nightDisabledLabelUnderMultiply))
        // A filled control over the picture keeps its own opaque fill and the usual color.
        let tile = NopeControlAppearance.resolve(
            isSelected: false, idleFill: .tile, isEnabled: false, isNightMode: false, increaseContrast: false,
            isOverPicture: true)
        #expect(label(tile) == DesignTokensTests.hex(NopeColor.disabledLabel))
        // A selected word keeps the selected look.
        let selected = NopeControlAppearance.resolve(
            isSelected: true, idleFill: .none, isEnabled: false, isNightMode: false, increaseContrast: false,
            isOverPicture: true)
        #expect(label(selected) == DesignTokensTests.hex(NopeColor.selectedLabel))
        #expect(selected.fill == .color(NopeColor.disabledLabel))
    }

    /// The viewer's capsules keep the backing as it was (``NopeMaterial/photoBacking``).
    @Test func theViewersCapsulesKeepTheirBacking() {
        let appearance = NopeControlAppearance.resolve(
            isSelected: false, idleFill: .photoBacking, isNightMode: false, increaseContrast: false)
        #expect(appearance.fill == .material(.photoBacking))
        #expect(!NopeIdleFill.photoBacking.isUnfilled)
    }

    /// Secondary text inside a tile on the picture is the tile names' gray, not the 69% gray,
    /// which would fall under 4.5:1 on a bare tile at 80% (3.8:1 by calculation).
    @Test func tilesOnThePictureUseTheTileNamesGray() {
        let appearance = NopeControlAppearance.resolve(
            isSelected: false, idleFill: .tile, isNightMode: false, increaseContrast: false)
        #expect(DesignTokensTests.hex(appearance.secondaryLabel) == DesignTokensTests.hex(NopeColor.stripIdle))
        #expect(DesignTokensTests.hex(EnvironmentValues().nopeSecondaryLabel) == DesignTokensTests.hex(NopeColor.stripIdle))
    }
}
