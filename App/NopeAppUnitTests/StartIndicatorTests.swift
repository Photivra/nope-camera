import Foundation
import SwiftUI
import Testing

import NopeCore

@testable import NopeUI

/// The launch mark drawn in the app's first frames (docs/design/LAUNCH-SCREEN.md, 5 and 6.3) has
/// the launch image's geometry and colors.
struct StartIndicatorTests {
    /// The mark's square: ``NopeSize/startMark``, 96 points.
    static let square = CGRect(x: 0, y: 0, width: NopeSize.startMark, height: NopeSize.startMark)

    @Test func theMarkIsNinetySixPointsWithTheIconsColors() {
        #expect(NopeSize.startMark == 96)
        #expect(DesignTokensTests.hex(NopeColor.launchBackground) == "#000000FF")
        #expect(DesignTokensTests.hex(NopeColor.mark) == "#EDEDEEFF")
        #expect(DesignTokensTests.hex(NopeColor.markPeriod) == "#40C8E0FF")
    }

    @Test func theMarkHasTheIconsColorsWithStandard() {
        let drawn = (theme: NopeTheme.standard, palette: NopeTheme.standard.palette)
        for ground in StartMark.Ground.allCases {
            let colors = StartMark.colors(on: ground, isNightMode: false, drawing: drawn)
            #expect(colors.letter == NopeColor.mark)
            #expect(colors.period == NopeColor.markPeriod)
        }
    }

    /// The period kept the icon's teal in every theme.
    @Test(arguments: NopeTheme.provided.filter { !$0.isStandard } + [
        .custom(background: NopeRGB(hex: 0xFFEEAA), foreground: NopeRGB(hex: 0x112233)),
        .custom(background: NopeRGB(hex: 0x112233), foreground: NopeRGB(hex: 0xFFEEAA)),
    ])
    func thePeriodFollowsTheTheme(theme: NopeTheme) {
        let drawn = (theme: theme, palette: theme.palette)

        let start = StartMark.colors(on: .theme, isNightMode: false, drawing: drawn)
        #expect(start.letter == NopeColor.swatch(theme.foreground))
        #expect(start.period == NopeColor.swatch(theme.foreground))

        // The cover is black in every theme, so its period is the lighter of the two colors.
        let cover = StartMark.colors(on: .cover, isNightMode: false, drawing: drawn)
        #expect(cover.letter == NopeColor.mark)
        #expect(cover.period == NopeColor.swatch(theme.lighterColor))
        #expect(theme.lighterColor.contrast(with: .black) >= 7, "\(theme)")
    }

    @Test func theCoversPeriodIsTheLighterColor() {
        #expect(NopeTheme.hotPink.lighterColor == NopeTheme.hotPink.background)
        #expect(NopeTheme.purpleAndYellow.lighterColor == NopeTheme.purpleAndYellow.foreground)
    }

    @Test(arguments: StartMark.Ground.allCases)
    func theMarkIsAllWhiteUnderNightModesRed(ground: StartMark.Ground) {
        let colors = StartMark.colors(on: ground, isNightMode: true)
        #expect(colors.letter == NopeColor.nightInk)
        #expect(colors.period == NopeColor.nightInk)
    }

    @Test func theFrameIsSeventyEightByFiftyFourAndCentered() {
        // On the 1024-unit grid the frame runs from 96 to 928 across and 224 to 800 down: at 96
        // points, 78 × 54 points with its center at the square's center.
        let frame = StartMarkShape(part: .frame).path(in: Self.square).boundingRect
        #expect(abs(frame.width - 78) < 0.001)
        #expect(abs(frame.height - 54) < 0.001)
        #expect(abs(frame.midX - 48) < 0.001)
        #expect(abs(frame.midY - 48) < 0.001)
    }

    @Test func theLetterAndThePeriodSitInsideTheFrame() {
        let letter = StartMarkShape(part: .letter).path(in: Self.square).boundingRect
        // n.svg: 352 to 624 across, 368 to 656 down; the arch's top is 504 - 136 = 368.
        #expect(abs(letter.minX - 352 * 96 / 1024) < 0.01)
        #expect(abs(letter.maxX - 624 * 96 / 1024) < 0.01)
        #expect(abs(letter.minY - 368 * 96 / 1024) < 0.01)
        #expect(abs(letter.maxY - 656 * 96 / 1024) < 0.01)
        // The arch is open underneath: the point between the stems under the arch is empty, the
        // stems and the top of the arch are filled.
        let letterPath = StartMarkShape(part: .letter).path(in: Self.square)
        #expect(!letterPath.contains(CGPoint(x: 488 * 96 / 1024, y: 600 * 96 / 1024)))
        #expect(letterPath.contains(CGPoint(x: 384 * 96 / 1024, y: 600 * 96 / 1024)))
        #expect(letterPath.contains(CGPoint(x: 592 * 96 / 1024, y: 600 * 96 / 1024)))
        #expect(letterPath.contains(CGPoint(x: 488 * 96 / 1024, y: 384 * 96 / 1024)))
        let period = StartMarkShape(part: .period).path(in: Self.square).boundingRect
        // A 7.5-point circle at (696, 616), its bottom on the foot of the "n" (656).
        #expect(abs(period.width - 7.5) < 0.001)
        #expect(abs(period.midX - 696 * 96 / 1024) < 0.001)
        #expect(abs(period.midY - 616 * 96 / 1024) < 0.001)
        #expect(abs(period.maxY - letter.maxY) < 0.01)
    }

    @Test func theWordsStartFortyPointsUnderTheMarksCenter() {
        #expect(StartIndicator.wordsTop == 40)
    }

    /// The plate reaches 40 points, the words' height and 16 points of padding below the mark's
    /// center upright, and half its width (at least the mark's) plus the padding when turned a
    /// quarter turn on an iPhone held sideways (LAUNCH-SCREEN.md, 13.2).
    @Test func thePlatesExtentBelowTheCenter() {
        #expect(StartIndicator.plateBottom(wordsHeight: 60) == 40 + 60 + NopeSpace.m)
        #expect(StartIndicator.plateExtent(wordsSize: CGSize(width: 300, height: 60), isSideways: false) == 116)
        #expect(StartIndicator.plateExtent(wordsSize: CGSize(width: 300, height: 60), isSideways: true) == 150 + NopeSpace.m)
        #expect(StartIndicator.plateExtent(wordsSize: CGSize(width: 50, height: 20), isSideways: true) == 48 + NopeSpace.m)
    }

    /// The words and the plate are left out when the plate would come within 12 points
    /// (``NopeSpace/s``) of the pinned row's top edge, and shown where there is no pinned row
    /// (LAUNCH-SCREEN.md, 13.2, decision 10).
    @Test func theWordsGiveWayToThePinnedRow() {
        #expect(NopeSpace.s == 12)
        #expect(StartIndicator.wordsFit(plateExtent: 116, roomBelowCenter: nil))
        #expect(StartIndicator.wordsFit(plateExtent: 116, roomBelowCenter: 128))
        #expect(StartIndicator.wordsFit(plateExtent: 116, roomBelowCenter: 400))
        #expect(!StartIndicator.wordsFit(plateExtent: 116, roomBelowCenter: 127.5))
        #expect(!StartIndicator.wordsFit(plateExtent: 116, roomBelowCenter: 20))
    }
}
