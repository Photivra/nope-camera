import Foundation
import NopeCore
import SwiftUI
import Testing

@testable import NopeUI

/// The drive strip's words, the lens row's centering (docs/design/BUILD-SPEC.md, 3.1 and 3.5) and
/// the space between the camera's control rows (issue #116; docs/design/finish-1.0.md, 1.2 to 1.4).
struct CameraShellTests {
    @Test func selectedWordFollowsTheModeAndAstro() {
        #expect(DriveWord.selected(mode: .single, isAstroOn: false) == .single)
        #expect(DriveWord.selected(mode: .timer(.tenSeconds), isAstroOn: false) == .timer)
        #expect(DriveWord.selected(mode: .burst, isAstroOn: false) == .burst)
        #expect(DriveWord.selected(mode: .interval, isAstroOn: false) == .interval)
        // The astro helper takes over the shutter whatever the mode; it is a switch in Interval
        // Shooting, so Interval is selected (issue #214).
        #expect(DriveWord.selected(mode: .burst, isAstroOn: true) == .interval)
    }

    @Test func theRowHasNoAstro() {
        #expect(DriveWord.offered() == [.single, .timer, .burst, .interval])
        #expect(DriveWord.offered(offersBracket: true) == [.single, .timer, .burst, .bracket, .interval])
    }

    @Test func eachWordChoosesItsMode() {
        #expect(DriveWord.single.mode(timerDelay: .threeSeconds) == .single)
        #expect(DriveWord.timer.mode(timerDelay: .tenSeconds) == .timer(.tenSeconds))
        #expect(DriveWord.burst.mode(timerDelay: .threeSeconds) == .burst)
        #expect(DriveWord.interval.mode(timerDelay: .threeSeconds) == .interval)
        #expect(Set(DriveWord.allCases.map(\.systemImage)).count == DriveWord.allCases.count)
    }

    @Test func middleIsCenteredWhenTheSidesAllowIt() {
        let frames = CenteredRowLayout.horizontalFrames(widths: (90, 140, 44), width: 370, spacing: 8)
        #expect(frames.middle == 115...255)
        #expect(frames.leading == 0...90)
        #expect(frames.trailing == 326...370)
    }

    @Test func middleMovesAwayFromAWideSide() {
        // A long Manual word: centered, the group would start at 115, inside the 130-point side.
        let frames = CenteredRowLayout.horizontalFrames(widths: (130, 140, 44), width: 370, spacing: 8)
        #expect(frames.middle.lowerBound == 138)
        #expect(frames.middle.upperBound <= frames.trailing.lowerBound - 8)
    }

    @Test func sidesShareWhatIsLeftWhenNothingFits() {
        let frames = CenteredRowLayout.horizontalFrames(widths: (200, 140, 200), width: 370, spacing: 8)
        #expect(frames.middle == 115...255)
        #expect(frames.leading == 0...107)
        #expect(frames.trailing == 263...370)
    }

    /// The spare height, the row gap and the space added above the lens row of each screen size
    /// in docs/design/finish-1.0.md, 1.7, with the safe-area insets measured on the iOS 27.2
    /// Simulators: screen (width, height), insets (top, bottom), spare height, row gap, space
    /// above the lens row.
    static let screenSizes: [(size: CGSize, insets: (top: CGFloat, bottom: CGFloat), spare: CGFloat, gap: CGFloat, top: CGFloat)] = [
        (CGSize(width: 393, height: 852), (59, 34), 3, 2, 0),
        (CGSize(width: 402, height: 874), (62, 34), 10, 4, 0),
        (CGSize(width: 390, height: 844), (47, 34), 11, 5, 0),
        (CGSize(width: 414, height: 896), (48, 34), 30, 9, 7),
        (CGSize(width: 430, height: 932), (59, 34), 34, 9, 7),
        (CGSize(width: 440, height: 956), (62, 34), 41, 11, 9),
        (CGSize(width: 428, height: 926), (47, 34), 42, 12, 10),
    ]

    /// The space between the status line and the shutter row at its smallest, for a screen.
    static func middleSpace(_ size: CGSize, insets: (top: CGFloat, bottom: CGFloat)) -> CGSize {
        CGSize(
            width: size.width,
            height: size.height - insets.top - insets.bottom - CameraLayout.topBarHeight - CameraLayout.shutterRowHeight)
    }

    /// The rows' own height: the 56-point lens row and the 44-point drive strip.
    static let rowsHeight = NopeSize.lensRow + NopeSize.driveRow

    @Test(arguments: screenSizes.indices)
    func eachScreenSizeGetsTheDesignsGap(index: Int) {
        let screen = Self.screenSizes[index]
        let space = Self.middleSpace(screen.size, insets: screen.insets)
        let spare = CameraLayout.spareHeight(in: space, bandsHeight: Self.rowsHeight)
        #expect(spare.rounded(.down) == screen.spare.rounded(.down) || spare.rounded(.up) == screen.spare, "spare \(spare)")
        #expect(CameraLayout.rowGap(spareHeight: spare) == screen.gap)
        #expect(CameraLayout.lensRowTopGap(spareHeight: spare) == screen.top)
        // The shutter row takes what the two leave: at least half of the spare height.
        #expect(spare - screen.gap - screen.top >= (spare - CameraLayout.minimumRowGap) / 2)
        // The picture keeps its size: the rows and the gap fit below the whole picture.
        #expect(!CameraLayout.bandsOverlayPicture(in: space, bandsHeight: Self.rowsHeight))
        #expect(CameraLayout.lensRowLift(rowGap: screen.gap) == 0)
    }

    @Test func theSmallestIPhonesHaveNoSpareHeight() {
        // 4.7-inch (375 × 667, insets 20 / 0) and 5.4-inch (375 × 812, insets 50 / 34): the rows
        // overlay the picture, so nothing is shared and the lens controls move up instead.
        for (size, insets) in [(CGSize(width: 375, height: 667), (CGFloat(20), CGFloat(0))), (CGSize(width: 375, height: 812), (50, 34))] {
            let space = Self.middleSpace(size, insets: insets)
            #expect(CameraLayout.bandsOverlayPicture(in: space, bandsHeight: Self.rowsHeight))
            #expect(CameraLayout.spareHeight(in: space, bandsHeight: Self.rowsHeight) == 0)
            #expect(CameraLayout.rowGap(spareHeight: 0) == 0)
            #expect(CameraLayout.lensRowTopGap(spareHeight: 0) == 0)
            #expect(CameraLayout.lensRowLift(rowGap: 0) == 2)
        }
    }

    @Test func theGapTakesTwoPointsThenAThirdOrAQuarterUpToTheCap() {
        #expect(CameraLayout.minimumRowGap == 2)
        #expect(CameraLayout.roomyStackedSpareHeight == NopeSpace.l)
        #expect(CameraLayout.rowShare(spareHeight: 0) == CGFloat(1) / 3)
        #expect(CameraLayout.rowShare(spareHeight: 23.9) == CGFloat(1) / 3)
        #expect(CameraLayout.rowShare(spareHeight: 24) == 0.25)
        #expect(CameraLayout.rowGap(spareHeight: -5) == 0)
        #expect(CameraLayout.rowGap(spareHeight: 0) == 0)
        #expect(CameraLayout.rowGap(spareHeight: 1) == 1)
        #expect(CameraLayout.rowGap(spareHeight: 1.5) == 1)
        #expect(CameraLayout.rowGap(spareHeight: 2) == 2)
        // Less than 24 spare points: a third of the rest, as before.
        #expect(CameraLayout.rowGap(spareHeight: 4.9) == 2)
        #expect(CameraLayout.rowGap(spareHeight: 5) == 3)
        #expect(CameraLayout.rowGap(spareHeight: 23.9) == 9)
        // From 24: a quarter, with another quarter above the lens row.
        #expect(CameraLayout.rowGap(spareHeight: 24) == 7)
        #expect(CameraLayout.rowGap(spareHeight: 41.33) == 11)
        // 2 + (90 - 2) / 4 = 24, the cap (NopeSpace.l), and never more.
        #expect(CameraLayout.rowGap(spareHeight: 90) == 24)
        #expect(CameraLayout.rowGap(spareHeight: 500) == CameraLayout.maximumRowGap)
        #expect(CameraLayout.maximumRowGap == NopeSpace.l)
    }

    @Test func onlyAScreenWithRoomGetsSpaceAboveTheLensRow() {
        #expect(CameraLayout.lensRowTopGap(spareHeight: -5) == 0)
        #expect(CameraLayout.lensRowTopGap(spareHeight: 0) == 0)
        // The 6.1 to 6.3-inch iPhones (3 to 11 spare points) keep the lens row where it was.
        #expect(CameraLayout.lensRowTopGap(spareHeight: 3) == 0)
        #expect(CameraLayout.lensRowTopGap(spareHeight: 11) == 0)
        #expect(CameraLayout.lensRowTopGap(spareHeight: 23.9) == 0)
        #expect(CameraLayout.lensRowTopGap(spareHeight: 24) == 5)
        #expect(CameraLayout.lensRowTopGap(spareHeight: 30) == 7)
        #expect(CameraLayout.lensRowTopGap(spareHeight: 41.33) == 9)
        // (98 - 2) / 4 = 24, the cap (NopeSpace.l), and never more.
        #expect(CameraLayout.lensRowTopGap(spareHeight: 98) == 24)
        #expect(CameraLayout.lensRowTopGap(spareHeight: 500) == CameraLayout.maximumRowGap)
        // With room, always 2 points less than the gap under the row until the gap reaches its
        // cap; never where the lens controls move up instead; never more than there is.
        for spare in stride(from: CGFloat(0), through: 90, by: 0.5) {
            let gap = CameraLayout.rowGap(spareHeight: spare)
            let top = CameraLayout.lensRowTopGap(spareHeight: spare)
            #expect(top == (spare >= 24 ? gap - CameraLayout.minimumRowGap : 0), "spare \(spare)")
            #expect(top == 0 || CameraLayout.lensRowLift(rowGap: gap) == 0, "spare \(spare)")
            #expect(top + gap <= spare, "spare \(spare)")
        }
    }

    @Test func theLensControlsAlwaysKeepTheTargetGap() {
        for gap in [CGFloat(0), 1, 2, 3, 15, 24] {
            let lift = CameraLayout.lensRowLift(rowGap: gap)
            // The lens row's inset below its controls, the gap and the lift: at least 8 points.
            #expect(CameraLayout.lensRowInset + gap + lift >= NopeSize.targetGap)
            #expect(lift >= 0 && lift <= CameraLayout.minimumRowGap)
        }
        #expect(CameraLayout.lensRowLift(rowGap: 1) == 1)
    }

    @Test func theShutterStaysEightPointsBelowTheStrip() {
        // At its smallest the row is 88 points: 4 points above the contents put the 76-point
        // shutter 8 below the strip and 4 above the row's lower edge.
        #expect(CameraLayout.shutterRowTopPadding(shutterRowHeight: 88) == 4)
        #expect(CameraLayout.shutterRowTopPadding(shutterRowHeight: 89) == 2 * 1.5)
        #expect(CameraLayout.shutterRowTopPadding(shutterRowHeight: 92) == 0)
        #expect(CameraLayout.shutterRowTopPadding(shutterRowHeight: 114) == 0)
        // Never more than the row leaves around the shutter.
        #expect(CameraLayout.shutterRowTopPadding(shutterRowHeight: 78) == 2)
        // From its smallest height (NopeSize.shutterRowMin) up.
        for height in stride(from: CameraLayout.shutterRowHeight, through: 120, by: 0.5) {
            let padding = CameraLayout.shutterRowTopPadding(shutterRowHeight: height)
            let above = padding + (height - padding - NopeSize.shutter) / 2
            #expect(above >= NopeSize.targetGap - 0.001, "row \(height)")
        }
    }

    @Test func theColumnGivesTheShutterRoomWhenTall() {
        #expect(CameraLayout.columnShutterGap(columnHeight: 1032) == NopeSpace.m)
        #expect(CameraLayout.roomyColumnMinHeight == 644)
        #expect(CameraLayout.columnShutterGap(columnHeight: 644) == NopeSpace.m)
        #expect(CameraLayout.columnShutterGap(columnHeight: 643) == NopeSpace.xs)
        #expect(CameraLayout.columnShutterGap(columnHeight: 0) == NopeSpace.xs)
    }

    @Test func theColumnsUpperControlsFitOnTheDuosInnerDisplay() {
        #expect(CameraLayout.columnUpperControlsHeight == 252)
        // The iPhone Duo's inner display held like a book: 635 points inside the safe area
        // (iOS 27.2 Simulator).
        #expect(CameraLayout.columnShutterGap(columnHeight: 635) == NopeSpace.xs)
        #expect(CameraLayout.columnUpperRoom(columnHeight: 635) == 255.5)
        #expect(CameraLayout.columnUpperRoom(columnHeight: 635) >= CameraLayout.columnUpperControlsHeight)
        // From there up they always fit, also where the gap grows to 16.
        for height in stride(from: 635, through: 1400, by: 1) {
            #expect(CameraLayout.columnUpperRoom(columnHeight: CGFloat(height)) >= CameraLayout.columnUpperControlsHeight, "column \(height)")
        }
        // With the 82 points an upright window's status area takes they would not.
        #expect(CameraLayout.columnUpperRoom(columnHeight: 553) < CameraLayout.columnUpperControlsHeight)
        #expect(CameraLayout.columnUpperRoom(columnHeight: 0) == 0)
    }

    @Test func aPhoneWindowWiderThanTallHasNoTopBar() {
        let sideways = KeptTopInset.Size(width: 951, height: 669)
        let upright = KeptTopInset.Size(width: 669, height: 951)
        // The iPhone Duo's inner display: regular height either way.
        #expect(SystemBarsModifier.hasNoTopBar(windowSize: sideways, isCompactHeight: false, isPhone: true))
        #expect(!SystemBarsModifier.hasNoTopBar(windowSize: upright, isCompactHeight: false, isPhone: true))
        // An iPad has its status bar above the content in both orientations.
        #expect(!SystemBarsModifier.hasNoTopBar(windowSize: sideways, isCompactHeight: false, isPhone: false))
        // An iPhone held sideways.
        #expect(SystemBarsModifier.hasNoTopBar(windowSize: sideways, isCompactHeight: true, isPhone: true))
        #expect(SystemBarsModifier.hasNoTopBar(windowSize: upright, isCompactHeight: true, isPhone: false))
    }

    @Test func theDuosUprightStatusAreaIsNotKeptAfterATurn() {
        let night = SystemBarsRule.bars(on: .camera, isCleanView: false, isNightMode: true)
        let plain = SystemBarsRule.bars(on: .camera, isCleanView: false, isNightMode: false)
        // The iPhone Duo's windows and top insets (iOS 27.2 Simulator).
        let upright = KeptTopInset.Size(width: 669, height: 951)
        let sideways = KeptTopInset.Size(width: 951, height: 669)
        let closed = KeptTopInset.Size(width: 466, height: 678)
        for bars in [plain, night] {
            let borrows = KeptTopInset.borrows(for: bars)
            var kept = KeptTopInset()
            func measure(_ size: KeptTopInset.Size, inset: Double) {
                kept.update(
                    windowSize: size, inset: inset, isStatusBarHidden: kept.hidesStatusBar(bars),
                    isCompactHeight: SystemBarsModifier.hasNoTopBar(windowSize: size, isCompactHeight: false, isPhone: true))
            }
            measure(upright, inset: 82)
            #expect(kept.keptInset(borrowing: borrows) == 82)
            // Turned: measured once more with the upright inset, then with its own.
            measure(sideways, inset: 82)
            measure(sideways, inset: 0)
            #expect(kept.keptInset(borrowing: borrows) == 0)
            #expect(kept.extraInset(borrowing: borrows) == 0)
            #expect(kept.hidesStatusBar(bars) == bars.hidesStatusBar)
            // Turned back: the upright inset at once, also before the system gives it back.
            measure(upright, inset: 0)
            #expect(kept.keptInset(borrowing: borrows) == 82)
            measure(upright, inset: 82)
            #expect(kept.keptInset(borrowing: borrows) == 82)
            #expect(kept.extraInset(borrowing: borrows) == 0)
            // Folded while sideways, and opened again: the sideways window still keeps nothing.
            measure(sideways, inset: 0)
            measure(closed, inset: 0)
            measure(sideways, inset: 0)
            #expect(kept.keptInset(borrowing: borrows) == 0)
        }
    }

    @Test func nightStatusNeedsABandAboveTheContent() {
        let night = SystemBarsRule.bars(on: .camera, isCleanView: false, isNightMode: true)
        let clean = SystemBarsRule.bars(on: .camera, isCleanView: true, isNightMode: false)
        #expect(SystemBarsModifier.showsNightStatus(night, isStatusBarHidden: true, bandHeight: 24))
        #expect(!SystemBarsModifier.showsNightStatus(night, isStatusBarHidden: true, bandHeight: 0))
        #expect(!SystemBarsModifier.showsNightStatus(night, isStatusBarHidden: false, bandHeight: 24))
        #expect(!SystemBarsModifier.showsNightStatus(clean, isStatusBarHidden: true, bandHeight: 24))
    }

    /// Outside the ready camera, the Settings button keeps its margin from the top edge where the
    /// window has no status bar above (the iPhone Duo closed or held sideways), and stays where it
    /// was under one (20 points is the smallest: a 4.7-inch iPhone).
    @Test func settingsButtonKeepsItsMarginWithoutAStatusBar() {
        #expect(CameraScreen<EmptyView>.settingsButtonTopRoom(topInset: 0) == NopeSpace.m)
        #expect(CameraScreen<EmptyView>.settingsButtonTopRoom(topInset: 20) == 0)
        #expect(CameraScreen<EmptyView>.settingsButtonTopRoom(topInset: 82) == 0)
    }
}
