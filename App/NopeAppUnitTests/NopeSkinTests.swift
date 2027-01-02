import Foundation
import NopeCore
import Testing

@testable import NopeUI

/// The skins of the camera screen (issue #449): the rules of `App/NopeUI/Logic/NopeSkin.swift` and
/// the values of `App/NopeUI/Configs/SkinConfig.swift`, for every skin in every theme.
struct NopeSkinTests {
    /// A skin with materials, in a theme.
    struct Case: Sendable, CustomTestStringConvertible {
        /// The skin's name.
        let skin: String
        /// The theme.
        let theme: NopeTheme
        /// The skin's colors in the theme.
        let palette: NopeSkinPalette

        /// The test's name.
        var testDescription: String { "\(skin), \(theme.identifier.rawValue)" }
    }

    /// Every skin with materials in each of the themes.
    static func cases(_ themes: [NopeTheme]) -> [Case] {
        NopeSkin.all.flatMap { skin in
            themes.compactMap { theme in
                skin.materials.map { Case(skin: skin.identifier.rawValue, theme: theme, palette: NopeSkinPalette($0, theme: theme)) }
            }
        }
    }

    /// The materials of Camera Body Look.
    static let body = NopeSkin.cameraBody.materials!

    /// The most and the least a band and a grain together move a color, as opacities of white and
    /// of black. The grain counts at its full strength, which no line of a texture goes past.
    static func reach(_ light: [NopeSkinShade], grain: Double) -> (white: Double, black: Double) {
        let amounts = light.map(\.amount)
        return (1 - (1 - max(amounts.max() ?? 0, 0)) * (1 - grain), 1 - (1 + min(amounts.min() ?? 0, 0)) * (1 - grain))
    }

    /// The lower of a color's contrasts on a ground at both ends of a reach.
    static func worst(_ color: NopeRGB, on ground: NopeRGB, _ reach: (white: Double, black: Double)) -> Double {
        min(
            color.contrast(with: ground.mixed(toward: .white, by: reach.white)),
            color.contrast(with: ground.mixed(toward: .black, by: reach.black)))
    }

    // MARK: The skins

    @Test func theStoredNamesStayTheSame() {
        #expect(NopeSkin.all.map(\.identifier.rawValue) == ["none", "cameraBody"])
        #expect(NopeSkin.flat.materials == nil)
    }

    @Test func aNameThisVersionDoesNotKnowDrawsTheFlatScreen() {
        #expect(NopeSkin.named(.cameraBody) == .cameraBody)
        #expect(NopeSkin.named(.flat) == .flat)
        #expect(NopeSkin.named(NopeSkinIdentifier(rawValue: "wood")) == .flat)
    }

    @Test func nightModeAndIncreaseContrastDrawTheFlatScreen() {
        #expect(NopeSkin.drawn(.cameraBody, isNightMode: false, increaseContrast: false) == .cameraBody)
        #expect(NopeSkin.drawn(.cameraBody, isNightMode: true, increaseContrast: false) == .flat)
        #expect(NopeSkin.drawn(.cameraBody, isNightMode: false, increaseContrast: true) == .flat)
    }

    @Test(arguments: cases(NopeTheme.provided)) func theMetalsCoverEveryTextColor(_ item: Case) {
        let limits = item.palette.materials.metals.map(\.highestTextLuminance)
        #expect(limits == limits.sorted())
        #expect(limits.last == 1)
        #expect(item.palette.ring.count == 3)
    }

    // MARK: Contrast, for every skin and theme

    @Test(arguments: cases(NopeTheme.provided)) func textOnThePlateIsReadable(_ item: Case) {
        let palette = item.palette
        for band in palette.plateLight {
            let reach = Self.reach(band, grain: palette.strength(of: palette.materials.plate))
            #expect(Self.worst(item.theme.foreground, on: palette.body, reach) >= NopeSkinPalette.labelMinimum)
            #expect(Self.worst(item.theme.palette.labelSecondary, on: palette.body, reach) >= NopeThemePalette.secondaryMinimum)
        }
    }

    /// Video's format line lies on the grip itself on an upright iPhone.
    @Test(arguments: cases(NopeTheme.provided)) func textOnTheGripIsReadable(_ item: Case) {
        let palette = item.palette
        let reach = Self.reach([], grain: palette.strength(of: palette.materials.grip))
        #expect(Self.worst(item.theme.foreground, on: palette.gripBody, reach) >= NopeSkinPalette.labelMinimum)
        #expect(Self.worst(item.theme.palette.labelSecondary, on: palette.gripBody, reach) >= NopeThemePalette.secondaryMinimum)
    }

    @Test(arguments: cases(NopeTheme.provided)) func aLabelOnMetalIsReadable(_ item: Case) {
        let palette = item.palette
        let reach = Self.reach(palette.materials.selectedLight, grain: palette.strength(of: palette.materials.metalGrain))
        #expect(max(reach.white, reach.black) <= palette.materials.metalRange.value(isTextLight: palette.isTextLight))
        #expect(Self.worst(palette.engraving, on: palette.metal, reach) >= NopeSkinPalette.labelMinimum)
    }

    @Test(arguments: cases(NopeTheme.provided)) func aLabelOnAButtonThatIsNotSelectedIsReadable(_ item: Case) {
        let palette = item.palette
        let grain = palette.strength(of: palette.materials.metalGrain) * palette.materials.idleGrainShare
        #expect(Self.worst(item.theme.foreground, on: palette.idle, Self.reach(palette.materials.idleLight, grain: grain)) >= 7)
    }

    @Test(arguments: cases(NopeTheme.provided)) func wordsInAWellAreReadable(_ item: Case) {
        let palette = item.palette
        let grain = palette.strength(of: palette.materials.grip) * (1 - palette.well.fillShare)
        #expect(Self.worst(item.theme.palette.stripIdle, on: palette.wellGround, Self.reach([], grain: grain)) >= 4.5)
    }

    /// A control's face stands apart from what is around it: 3:1 (WCAG 2.2, 1.4.11).
    @Test(arguments: cases(NopeTheme.provided)) func metalStandsApartFromTheBodyAndTheWell(_ item: Case) {
        #expect(item.palette.metal.contrast(with: item.palette.body) >= 3)
        #expect(item.palette.metal.contrast(with: item.palette.gripBody) >= 3)
        #expect(item.palette.metal.contrast(with: item.palette.wellGround) >= 3)
    }

    // MARK: The rules

    @Test func theTextColorChoosesTheMetal() {
        func metal(_ theme: NopeTheme) -> NopeRGB { NopeSkinPalette(Self.body, theme: theme).metal }
        #expect(metal(.standard) == NopeRGB(hex: 0xD6D9DD))
        #expect(metal(.white) == NopeRGB(hex: 0x333336))
        #expect(metal(.hotPink) == NopeRGB(hex: 0x29292B))
        #expect(metal(.purpleAndYellow) == NopeRGB(hex: 0xEDC233))
    }

    @Test func standardHasItsOwnBodyAndOtherThemesTheirBackground() {
        #expect(NopeSkinPalette(Self.body, theme: .standard).body == NopeRGB(hex: 0x0B0B0B))
        #expect(NopeSkinPalette(Self.body, theme: .blue).body == NopeTheme.blue.background)
        // Red's secondary text has no room for the grain: its body is a little darker.
        let red = NopeSkinPalette(Self.body, theme: .red).body
        #expect(red.contrast(with: NopeTheme.red.background) > 1)
        #expect(red.contrast(with: NopeTheme.red.background) < 1.15)
    }

    @Test func aButtonThatIsNotSelectedHasTheThemesFillWhereItsLabelStaysReadable() {
        #expect(NopeSkinPalette(Self.body, theme: .standard).idle == NopeRGB(hex: 0x333333))
        let fill = NopeTheme.darkPurpleAndYellow.palette.controlFill
        let idle = NopeSkinPalette(Self.body, theme: .darkPurpleAndYellow).idle
        #expect(idle.relativeLuminance < fill.relativeLuminance)
        #expect(idle.contrast(with: fill) < 1.2)
    }

    @Test func thePlateMovesTowardTheTextAsFarAsContrastAllowsAndAwayForTheRest() {
        for theme in NopeTheme.provided {
            let palette = NopeSkinPalette(Self.body, theme: theme)
            #expect(abs(palette.plateTowardText + palette.plateAwayFromText - Self.body.plateRange) < 1e-9)
        }
        let standard = NopeSkinPalette(Self.body, theme: .standard)
        #expect(standard.plateAwayFromText == 0)
        // Lighter under light text, darker under dark text.
        #expect(standard.plateLight[0].map(\.amount).max() == standard.plateTowardText)
        #expect(NopeSkinPalette(Self.body, theme: .white).plateLight[0].allSatisfy { $0.amount <= 0 })
    }

    @Test func customColorsAreDrawnAsChosen() {
        let theme = NopeTheme.custom(background: NopeRGB(hex: 0x808080), foreground: NopeRGB(hex: 0x909090))
        let palette = NopeSkinPalette(Self.body, theme: theme)
        #expect(palette.body == theme.background)
        #expect(palette.gripBody == theme.background)
        #expect(palette.metal == theme.foreground)
        #expect(palette.engraving == theme.background)
        #expect(palette.ring.count == 3)
        #expect(palette.plateTowardText == 0)
    }

    @Test func aLabelMovesAwayFromItsMetalOnlyAsFarAsItMust() {
        let steel = NopeRGB(hex: 0xD6D9DD)
        #expect(NopeSkinPalette.engraving(.black, on: steel, range: 0.16) == .black)
        let blue = NopeTheme.blue.background
        #expect(NopeSkinPalette.engraving(blue, on: steel, range: 0.16).relativeLuminance < blue.relativeLuminance)
        let pink = NopeTheme.hotPink.background
        #expect(NopeSkinPalette.engraving(pink, on: NopeRGB(hex: 0x29292B), range: 0.16).relativeLuminance > pink.relativeLuminance)
        // No color reaches 7:1 on a middle gray: the label ends at black.
        #expect(NopeSkinPalette.engraving(NopeRGB(hex: 0x101010), on: NopeRGB(hex: 0x808080), range: 0.16) == .black)
    }

    @Test func theMarkIsPartOfTheSkin() {
        #expect(NopeSkinPalette(Self.body, theme: .standard).mark == Self.body.mark?.lightText)
        #expect(NopeSkinPalette(Self.body, theme: .white).mark == Self.body.mark?.darkText)
        var plain = Self.body
        plain.mark = nil
        #expect(NopeSkinPalette(plain, theme: .white).mark == nil)
    }

    @Test func eachThemeTakesItsSideOfAPair() {
        let light = NopeSkinPalette(Self.body, theme: .standard)
        let dark = NopeSkinPalette(Self.body, theme: .white)
        #expect(light.recess == Self.body.recess.lightText)
        #expect(dark.recess == Self.body.recess.darkText)
        #expect(light.shadow == Self.body.shadow.lightText)
        #expect(dark.shadow == Self.body.shadow.darkText)
        #expect(light.edge == Self.body.edge.lightText)
        #expect(dark.edge == Self.body.edge.darkText)
        #expect(light.well == Self.body.well.lightText)
        #expect(dark.well == Self.body.well.darkText)
    }

    @Test func aWellCanBeLighterThanTheBody() {
        var materials = Self.body
        let raised = NopeSkinWell(margin: 1, amount: 0.5, innerShade: 0, innerShadeOffset: 0, innerShadeBlur: 0, lightAmount: 0, fillShare: 0)
        materials.well = NopeSkinPair(lightText: raised, darkText: raised)
        let palette = NopeSkinPalette(materials, theme: .blue)
        #expect(palette.wellGround == palette.gripBody.mixed(toward: .white, by: 0.5))
    }

    @Test(arguments: [(0.67, 3.0, 2.0 / 3), (0.67, 2.0, 0.5), (1.0, 3.0, 1.0), (0.1, 2.0, 0.5)])
    func aHairlineIsWholePixelsAndAtLeastOne(_ length: Double, _ scale: Double, _ drawn: Double) {
        #expect(NopeSkinPixels.length(length, scale: scale) == drawn)
    }

    @Test func aPlaceIsOnAPixelsEdge() {
        #expect(NopeSkinPixels.place(10.2, scale: 3) == 31.0 / 3)
        #expect(NopeSkinPixels.place(10.2, scale: 2) == 10)
    }
}
