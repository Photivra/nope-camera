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
    /// above the lens row. The rows reach into the whole bottom inset, so the spare height is
    /// what the space inside the safe area leaves and the inset.
    static let screenSizes: [(size: CGSize, insets: (top: CGFloat, bottom: CGFloat), spare: CGFloat, gap: CGFloat, top: CGFloat)] = [
        (CGSize(width: 393, height: 852), (59, 34), 37, 9, 9),
        (CGSize(width: 402, height: 874), (62, 34), 44, 11, 11),
        (CGSize(width: 390, height: 844), (47, 34), 45, 11, 11),
        (CGSize(width: 414, height: 896), (48, 34), 64, 16, 16),
        (CGSize(width: 430, height: 932), (59, 34), 68, 16, 16),
        (CGSize(width: 440, height: 956), (62, 34), 75, 18, 18),
        (CGSize(width: 428, height: 926), (47, 34), 76, 19, 19),
    ]

    /// The space between the status line and the shutter row at its smallest, for a screen, with
    /// the bottom inset the rows reach into.
    static func middleSpace(_ size: CGSize, insets: (top: CGFloat, bottom: CGFloat)) -> CGSize {
        CGSize(
            width: size.width,
            height: size.height - insets.top - CameraLayout.topBarHeight - CameraLayout.shutterRowHeight)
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
        // The shutter row takes what the two leave: half of the spare height, a quarter above
        // the shutter and a quarter under it. The other two are rounded down, each by less than a
        // point, so half of the rest is less than 2 points more than either (at most 3.99 / 2).
        let rest = spare - screen.gap - screen.top
        #expect(rest / 2 >= screen.gap && rest / 2 - screen.gap < 2, "rest \(rest)")
        // The picture keeps its size: the rows and the gap fit below the whole picture.
        #expect(!CameraLayout.bandsOverlayPicture(in: space, bandsHeight: Self.rowsHeight))
        #expect(CameraLayout.lensRowLift(rowGap: screen.gap) == 0)
    }

    @Test func theSmallestIPhoneHasNoSpareHeight() {
        // 4.7-inch (375 x 667, insets 20 / 0): the rows overlay the picture, so nothing is
        // shared and the lens controls move up instead.
        let space = Self.middleSpace(CGSize(width: 375, height: 667), insets: (20, 0))
        #expect(CameraLayout.bandsOverlayPicture(in: space, bandsHeight: Self.rowsHeight))
        #expect(CameraLayout.spareHeight(in: space, bandsHeight: Self.rowsHeight) == 0)
        #expect(CameraLayout.rowGap(spareHeight: 0) == 0)
        #expect(CameraLayout.lensRowTopGap(spareHeight: 0) == 0)
        #expect(CameraLayout.lensRowLift(rowGap: 0) == 2)
    }

    @Test func theGapTakesTwoPointsThenAQuarterUpToTheCap() {
        #expect(CameraLayout.minimumRowGap == 2)
        #expect(CameraLayout.rowGap(spareHeight: -5) == 0)
        #expect(CameraLayout.rowGap(spareHeight: 0) == 0)
        #expect(CameraLayout.rowGap(spareHeight: 1) == 1)
        #expect(CameraLayout.rowGap(spareHeight: 1.5) == 1)
        #expect(CameraLayout.rowGap(spareHeight: 2) == 2)
        // The first 2 points, until a quarter is more.
        #expect(CameraLayout.rowGap(spareHeight: 8) == 2)
        #expect(CameraLayout.rowGap(spareHeight: 11.9) == 2)
        #expect(CameraLayout.rowGap(spareHeight: 12) == 3)
        #expect(CameraLayout.rowGap(spareHeight: 44) == 11)
        #expect(CameraLayout.rowGap(spareHeight: 75.33) == 18)
        // 96 / 4 = 24, the cap (NopeSpace.l), and never more.
        #expect(CameraLayout.rowGap(spareHeight: 96) == 24)
        #expect(CameraLayout.rowGap(spareHeight: 500) == CameraLayout.maximumRowGap)
        #expect(CameraLayout.maximumRowGap == NopeSpace.l)
    }

    @Test func theLensRowGetsAQuarterOfTheSpareHeightAboveIt() {
        #expect(CameraLayout.lensRowTopGap(spareHeight: -5) == 0)
        #expect(CameraLayout.lensRowTopGap(spareHeight: 0) == 0)
        #expect(CameraLayout.lensRowTopGap(spareHeight: 3) == 0)
        #expect(CameraLayout.lensRowTopGap(spareHeight: 11) == 2)
        #expect(CameraLayout.lensRowTopGap(spareHeight: 44) == 11)
        #expect(CameraLayout.lensRowTopGap(spareHeight: 75.33) == 18)
        // 96 / 4 = 24, the cap (NopeSpace.l), and never more.
        #expect(CameraLayout.lensRowTopGap(spareHeight: 96) == 24)
        #expect(CameraLayout.lensRowTopGap(spareHeight: 500) == CameraLayout.maximumRowGap)
        // As much as the gap under the row once a quarter is over its first 2 points; never
        // more than there is.
        for spare in stride(from: CGFloat(0), through: 120, by: 0.5) {
            let gap = CameraLayout.rowGap(spareHeight: spare)
            let top = CameraLayout.lensRowTopGap(spareHeight: spare)
            #expect(top == (spare >= 8 ? gap : (spare / 4).rounded(.down)), "spare \(spare)")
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

    /// In a low iPad window the part above the shutter takes what its controls need, as far as the
    /// controls under it leave room.
    @Test func aLowColumnGivesTheControlsAboveTheShutterTheirHeight() {
        #expect(CameraLayout.columnLowerControlsHeight(hasPause: false) == 156)
        #expect(CameraLayout.columnLowerControlsHeight(hasPause: true) == 208)
        let low: CGFloat = 606
        let needed = CameraLayout.columnUpperControlsHeight
        #expect(CameraLayout.columnUpperRoom(columnHeight: low) < needed)
        #expect(CameraLayout.columnUpperHeight(columnHeight: low, lensesHeight: 140, hasPause: false) == needed)
        #expect(CameraLayout.columnUpperHeight(columnHeight: low, lensesHeight: 140, hasPause: true) == needed)
        // Halves that hold the controls stay equal, and nothing changes before the lenses are measured.
        #expect(CameraLayout.columnUpperHeight(columnHeight: 635, lensesHeight: 140, hasPause: false) == nil)
        #expect(CameraLayout.columnUpperHeight(columnHeight: low, lensesHeight: 0, hasPause: false) == nil)
        // Much lower: what the controls under the shutter leave, and nothing when they need it all.
        let lower: CGFloat = 480
        let room = 2 * CameraLayout.columnUpperRoom(columnHeight: lower)
        #expect(CameraLayout.columnUpperHeight(columnHeight: lower, lensesHeight: 140, hasPause: false) == room - 156)
        #expect(CameraLayout.columnUpperHeight(columnHeight: 400, lensesHeight: 140, hasPause: true) == nil)
    }

    /// The selected word's shape is as far from the ends of the drive strip's backing as from its top and
    /// bottom.
    @Test func theDriveStripAndTheLensesHaveAnEvenBorder() {
        #expect(DriveStrip.backingInset == 6)
        // A lens: 4 points across the group, and 4 at the group's ends, upright and sideways.
        #expect(LensButton.leastShape(isSideways: false) == CGSize(width: NopeSize.minTarget, height: NopeSize.minTarget - 2 * NopeSpace.xxs))
        #expect(LensButton.leastShape(isSideways: true) == CGSize(width: NopeSize.minTarget - 2 * NopeSpace.xxs, height: NopeSize.minTarget))
        #expect(NopeSize.driveWord + 2 * DriveStrip.backingInset == NopeSize.minTarget)
    }

    /// A lower column still stands its controls as a side strip's, with and without Pause, and a device
    /// with one rear lens needs less. A full-size window never does.
    @Test func aColumnTooLowForItsControlsIsSpacedAsAStrip() {
        func holds(_ height: CGFloat, lenses: Int = 2, pause: Bool = false) -> Bool {
            CameraLayout.columnHoldsControls(columnHeight: height, lensCount: lenses, hasPause: pause)
        }
        #expect(holds(532) && !holds(531))
        #expect(holds(584, pause: true) && !holds(583, pause: true))
        #expect(holds(436, lenses: 0) && !holds(435, lenses: 0))
        #expect(holds(CameraLayout.roomyColumnMinHeight, lenses: 3, pause: true))
        // The strip's spacing at the least height: every control of Photo fits a 437-point column.
        let least = CameraLayout.sideStripShutter(hasPause: false, stripHeight: 437, upperHeight: 220, upperCount: 4)
        #expect(least == CameraLayout.sideStripSmallestShutter)
        let spaces = 6 * CameraLayout.sideStripLeastGap
        #expect(220 + spaces + least + CameraLayout.sideStripLowerHeight(hasPause: false, gap: CameraLayout.sideStripLeastGap) <= 437)
    }

    /// Controls 532 points high in a space of 517 report 517, the space, and not their own height, with which a
    /// column of usual controls always counted as high enough for them.
    @MainActor
    @Test func theOfferedHeightIsNotTheControlsOwn() async {
        final class Heights { var own: CGFloat = 0; var offered: CGFloat = 0 }
        for space: CGFloat in [517, 600] {
            let heights = Heights()
            let controls = Color.clear.frame(width: 84, height: 532)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { heights.own = $0 }
                .onOfferedHeightChange { heights.offered = $0 }
                .frame(width: 834, height: space)
            let window = (NightModeViewfinderTests.FramedWindowMaker() as any NightModeViewfinderTests.FramedWindowMaking).makeWindow(
                frame: CGRect(x: 0, y: 0, width: 834, height: 1210))
            window.rootViewController = UIHostingController(rootView: controls)
            window.makeKeyAndVisible()
            for _ in 0..<5 {
                window.layoutIfNeeded()
                try? await Task.sleep(for: .milliseconds(20))
            }
            #expect(heights.own == 532 && heights.offered == space)
            #expect(CameraLayout.columnHoldsControls(columnHeight: heights.offered, lensCount: 2, hasPause: false) == (space == 600))
            window.isHidden = true
        }
    }

    @Test func aPhoneWindowWiderThanTallHasNoTopBar() {
        func hasNoTopBar(_ size: KeptTopInset.Size, compact: Bool, phone: Bool, top: Double, side: Double) -> Bool {
            SystemBarsModifier.hasNoTopBar(windowSize: size, isCompactHeight: compact, isPhone: phone, topInset: top, sideInset: side)
        }
        let sideways = KeptTopInset.Size(width: 951, height: 669)
        let upright = KeptTopInset.Size(width: 669, height: 951)
        // The iPhone Duo's inner display: regular height either way.
        #expect(hasNoTopBar(sideways, compact: false, phone: true, top: 0, side: 84))
        #expect(!hasNoTopBar(upright, compact: false, phone: true, top: 82, side: 0))
        // An iPad has its status bar above the content in both orientations.
        #expect(!hasNoTopBar(sideways, compact: false, phone: false, top: 24, side: 0))
        // An iPhone held sideways.
        #expect(hasNoTopBar(sideways, compact: true, phone: true, top: 0, side: 0))
        #expect(hasNoTopBar(upright, compact: true, phone: false, top: 24, side: 0))
        // The closed iPhone Duo: taller than wide, with the time and battery beside the content.
        let closed = KeptTopInset.Size(width: 466, height: 678)
        #expect(hasNoTopBar(closed, compact: false, phone: true, top: 0, side: 84))
        // An upright 4.7-inch iPhone before iOS draws its bar: no inset at all, so the bar is still to come.
        #expect(!hasNoTopBar(KeptTopInset.Size(width: 375, height: 667), compact: false, phone: true, top: 0, side: 0))
        // A bar above the content and an inset beside it; and an iPad's window with an inset beside it.
        #expect(!hasNoTopBar(upright, compact: false, phone: true, top: 82, side: 84))
        #expect(!hasNoTopBar(closed, compact: false, phone: false, top: 0, side: 84))
    }

    /// The closed iPhone Duo hides its bar in clean view and Night Mode from the first measurement on, also
    /// after iOS frees the strip beside the content, and shows it again with the controls.
    @Test(arguments: [(true, false), (false, true), (true, true)])
    func theClosedDuoHidesTheBarBesideTheContent(isCleanView: Bool, isNightMode: Bool) {
        let bars = SystemBarsRule.bars(on: .camera, isCleanView: isCleanView, isNightMode: isNightMode)
        let window = KeptTopInset.Size(width: 466, height: 678)
        var top = KeptTopInset(), trailing = KeptTopInset()
        /// Measures as the modifier does.
        func measure(side: Double) {
            trailing.update(windowSize: window, inset: side, isStatusBarHidden: top.hidesStatusBar(bars))
            top.update(
                windowSize: window, inset: 0, isStatusBarHidden: top.hidesStatusBar(bars),
                isCompactHeight: SystemBarsModifier.hasNoTopBar(
                    windowSize: window, isCompactHeight: false, isPhone: true, topInset: 0, sideInset: max(side, trailing.keptInset)))
        }
        measure(side: 84)
        #expect(top.hidesStatusBar(bars))
        for _ in 1...3 {
            measure(side: 0)
            #expect(top.hidesStatusBar(bars), "the bar comes back once its strip is freed")
            #expect(trailing.keptInset == 84)
            #expect(top.keptInset == 0)
        }
        #expect(!top.hidesStatusBar(SystemBarsRule.bars(on: .camera, isCleanView: false, isNightMode: false)))
        #expect(!SystemBarsModifier.showsNightStatus(bars, isStatusBarHidden: true, bandHeight: top.keptInset))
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
                    isCompactHeight: SystemBarsModifier.hasNoTopBar(
                        windowSize: size, isCompactHeight: false, isPhone: true, topInset: inset, sideInset: size == upright ? 0 : 84))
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
