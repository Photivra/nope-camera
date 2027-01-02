import Foundation
import NopeCore
import Testing

@testable import NopeUI

/// The size of a wide video's picture on an iPhone, and what lies on its end (issue #439).
struct VideoPictureFrameTests {
    private let wide = PhotoDimensions(width: 3840, height: 2160)
    /// An exact 4:3 size, as a photo's.
    private let openGate = PhotoDimensions(width: 4032, height: 3024)
    /// An iPhone's open gate, 1.397:1 (`VideoResolution`, 4224 × 3024).
    private let iPhoneOpenGate = PhotoDimensions(width: 4224, height: 3024)

    @Test func onlyAShapeWiderThanAPhotoTakesTheWidth() {
        #expect(VideoPictureFrame.fillsWidth(wide))
        #expect(VideoPictureFrame.fillsWidth(PhotoDimensions(width: 2160, height: 3840)), "standing or lying")
        #expect(VideoPictureFrame.fillsWidth(iPhoneOpenGate), "1.397:1 is wider than a photo")
        #expect(!VideoPictureFrame.fillsWidth(openGate))
        #expect(!VideoPictureFrame.fillsWidth(PhotoDimensions(width: 4032, height: 3022)), "4:3 but for its rounding")
        #expect(!VideoPictureFrame.fillsWidth(PhotoDimensions(width: 1080, height: 1080)))
        #expect(!VideoPictureFrame.fillsWidth(nil), "Photo")
        #expect(!VideoPictureFrame.fillsWidth(PhotoDimensions(width: 0, height: 2160)))
        #expect(!VideoPictureFrame.fillsWidth(PhotoDimensions(width: 3840, height: 0)))
    }

    /// The spaces inside the safe area of docs/design/finish-1.0.md, 1.3, each with the inset below
    /// it, the picture of a 16:9 video there and the shutter's diameter under it.
    @Test(arguments: [
        // 440 × 956: the screen's whole width over a full-size shutter.
        (CGSize(width: 440, height: 860), 34.0, CGSize(width: 440, height: 782.22), 76.0),
        // 402 × 874, 393 × 852, 390 × 844, 375 × 812: the whole width over a smaller shutter.
        (CGSize(width: 402, height: 778), 34.0, CGSize(width: 402, height: 714.67), 68.33),
        (CGSize(width: 393, height: 759), 34.0, CGSize(width: 393, height: 698.67), 65.33),
        (CGSize(width: 390, height: 763), 34.0, CGSize(width: 390, height: 693.33), 74.67),
        (CGSize(width: 375, height: 728), 34.0, CGSize(width: 375, height: 666.67), 66.33),
        // 375 × 667, with a Home button: the smallest shutter, and a narrower picture.
        (CGSize(width: 375, height: 647), 0.0, CGSize(width: 331.88, height: 590), 45.0),
    ])
    func theShutterGetsSmallerBeforeThePictureGetsNarrower(space: CGSize, bottomInset: Double, expected: CGSize, diameter: Double) {
        let rowHeight = VideoPictureFrame.shutterRowHeight(
            under: wide, in: space, bottomInset: bottomInset, lensRowHeight: 56, largest: 88, smallest: 57)
        let size = VideoPictureFrame.size(of: wide, in: space, shutterRowHeight: rowHeight, bottomInset: bottomInset)
        #expect(abs(size.width - expected.width) < 0.01)
        #expect(abs(size.height - expected.height) < 0.01)
        #expect(abs(VideoPictureFrame.shutterDiameter(rowHeight: rowHeight, largestRowHeight: 88, fullDiameter: 76) - diameter) < 0.01)
        // The shutter row, moved down, starts at or under the picture's end.
        let drop = VideoPictureFrame.shutterRowLeastDrop(
            pictureHeight: size.height, spaceHeight: space.height, shutterRowHeight: rowHeight, bottomInset: bottomInset)
        #expect(space.height + drop - rowHeight >= size.height - 0.01)
    }

    @Test func theShutterRowKeepsItsFullHeightForASizeWithoutAnArea() {
        let none = PhotoDimensions(width: 0, height: 0)
        #expect(VideoPictureFrame.shutterRowHeight(
            under: none, in: CGSize(width: 440, height: 860), bottomInset: 34, lensRowHeight: 56, largest: 88, smallest: 57) == 88)
        #expect(!VideoPictureFrame.lensRowLiesUnderPicture(none, in: CGSize(width: 440, height: 860), bottomInset: 34, lensRowHeight: 56, smallest: 57))
    }

    @Test func theShutterIsNeverUnderItsSmallestOrOverItsFullSize() {
        #expect(VideoPictureFrame.smallestShutter == 45)
        #expect(VideoPictureFrame.shutterDiameter(rowHeight: 40, largestRowHeight: 88, fullDiameter: 76) == 45)
        #expect(VideoPictureFrame.shutterDiameter(rowHeight: 120, largestRowHeight: 88, fullDiameter: 76) == 76)
    }

    /// With the full-size shutter's row the picture gives way instead.
    @Test func aRowThatKeepsItsHeightMakesThePictureNarrower() {
        let size = VideoPictureFrame.size(of: wide, in: CGSize(width: 402, height: 778), shutterRowHeight: 88, bottomInset: 34)
        #expect(abs(size.width - 397.69) < 0.01)
        #expect(abs(size.height - 707) < 0.01)
    }

    @Test func aSizeOrASpaceWithoutAnAreaGivesNoPicture() {
        let space = CGSize(width: 440, height: 860)
        #expect(VideoPictureFrame.size(of: PhotoDimensions(width: 0, height: 0), in: space, shutterRowHeight: 88, bottomInset: 34) == .zero)
        #expect(VideoPictureFrame.size(of: wide, in: CGSize(width: 0, height: 860), shutterRowHeight: 88, bottomInset: 34) == .zero)
        #expect(VideoPictureFrame.size(of: wide, in: CGSize(width: 440, height: 0), shutterRowHeight: 88, bottomInset: 34) == .zero)
        #expect(VideoPictureFrame.size(of: wide, in: CGSize(width: 440, height: 88), shutterRowHeight: 88, bottomInset: 0) == .zero)
    }

    @Test func theShutterRowReachesIntoHalfOfTheInsetBelow() {
        #expect(VideoPictureFrame.shutterRowReach(bottomInset: 34) == 17)
        #expect(VideoPictureFrame.shutterRowReach(bottomInset: 0) == 0)
        #expect(VideoPictureFrame.shutterRowReach(bottomInset: -4) == 0)
        // To center the shutter under the picture, the row may take the whole inset.
        #expect(VideoPictureFrame.shutterRowCenteringReach(bottomInset: 34) == 34)
        #expect(VideoPictureFrame.shutterRowCenteringReach(bottomInset: -4) == 0)
    }

    @Test func theShutterRowGoesDownAtLeastByWhatThePictureNeeds() {
        // 440 × 956: the picture leaves 77.78 points; 10.22 are missing.
        let drop = VideoPictureFrame.shutterRowLeastDrop(pictureHeight: 782.22, spaceHeight: 860, shutterRowHeight: 88, bottomInset: 34)
        #expect(abs(drop - 10.22) < 0.01)
        // A picture that takes all the room: the row is at its lowest.
        #expect(VideoPictureFrame.shutterRowLeastDrop(pictureHeight: 707, spaceHeight: 778, shutterRowHeight: 88, bottomInset: 34) == 17)
        // Open gate ends far above the row.
        #expect(VideoPictureFrame.shutterRowLeastDrop(pictureHeight: 614.6, spaceHeight: 860, shutterRowHeight: 88, bottomInset: 34) == 0)
        // No inset: nowhere to go.
        #expect(VideoPictureFrame.shutterRowLeastDrop(pictureHeight: 559, spaceHeight: 647, shutterRowHeight: 88, bottomInset: 0) == 0)
    }

    @Test func theShutterRowEvensTheSpaceAboveAndUnderTheShutter() {
        // The lens row on the picture: 6 points above the shutter and 40 under it meet at 23.
        #expect(VideoPictureFrame.shutterRowDrop(least: 0, above: 6, below: 40, shares: 1, reach: 17) == 17)
        #expect(VideoPictureFrame.shutterRowDrop(least: 0, above: 20, below: 40, shares: 1, reach: 17) == 10)
        // The lens row under the picture: three gaps of 22.5 points share the move, 40 under the shutter.
        let drop = VideoPictureFrame.shutterRowDrop(least: 0, above: 22.5, below: 40, shares: 3, reach: 17)
        #expect(abs(drop - 13.125) < 0.001)
        #expect(abs((22.5 + drop / 3) - (40 - drop)) < 0.001)
        // More above than under: nothing moves up.
        #expect(VideoPictureFrame.shutterRowDrop(least: 0, above: 50, below: 40, shares: 3, reach: 17) == 0)
        // Never less than the picture needs, never more than the row may go.
        #expect(VideoPictureFrame.shutterRowDrop(least: 12, above: 38, below: 40, shares: 1, reach: 17) == 12)
        #expect(VideoPictureFrame.shutterRowDrop(least: 0, above: -4, below: 40, shares: 1, reach: 0) == 0)
        #expect(VideoPictureFrame.shutterRowDrop(least: 0, above: -4, below: 40, shares: 1, reach: -1) == 0)
    }

    @Test func theLensRowReachesUpOverThePicturesEnd() {
        // 440 × 956: the shutter row starts 13.61 points lower, at 785.61, under a 56-point lens row.
        let covered = VideoPictureFrame.rowsOverPicture(pictureHeight: 782.22, spaceHeight: 873.61, rowsHeight: 56, shutterRowHeight: 88)
        #expect(abs(covered - 52.61) < 0.01)
        // Clean view: no lens row, and the shutter row is under the picture.
        #expect(VideoPictureFrame.rowsOverPicture(pictureHeight: 782.22, spaceHeight: 873.61, rowsHeight: 0, shutterRowHeight: 88) == 0)
        // A 4:3 height ends above the rows.
        #expect(VideoPictureFrame.rowsOverPicture(pictureHeight: 586.67, spaceHeight: 860, rowsHeight: 56, shutterRowHeight: 88) == 0)
    }

    @Test("The layout takes the recorded size, or in Video the size the lens is about to record")
    func layoutDimensions() {
        #expect(VideoPictureFrame.dimensions(recorded: wide, isVideoOn: true, planned: openGate) == wide)
        #expect(VideoPictureFrame.dimensions(recorded: nil, isVideoOn: true, planned: wide) == wide)
        #expect(VideoPictureFrame.dimensions(recorded: nil, isVideoOn: true, planned: nil) == nil)
        #expect(VideoPictureFrame.dimensions(recorded: nil, isVideoOn: false, planned: wide) == nil)
    }

    @Test func anIPhonesOpenGateIsAsWideAsTheScreenToo() {
        let size = VideoPictureFrame.size(of: iPhoneOpenGate, in: CGSize(width: 440, height: 860), shutterRowHeight: 88, bottomInset: 34)
        #expect(size.width == 440)
        #expect(abs(size.height - 614.6) < 0.1)
        // It ends above the lens row and the shutter row.
        #expect(VideoPictureFrame.rowsOverPicture(pictureHeight: size.height, spaceHeight: 860, rowsHeight: 56, shutterRowHeight: 88) == 0)
    }

    /// Open gate on a 375 × 667 screen: the picture leaves 123.5 points, which hold the lens row and a
    /// smaller shutter's row, so the picture's edge doesn't cut through the lens buttons.
    @Test func theLensRowGoesUnderThePictureWhereASmallerShutterMakesRoom() {
        let space = CGSize(width: 375, height: 647)
        #expect(VideoPictureFrame.lensRowLiesUnderPicture(iPhoneOpenGate, in: space, bottomInset: 0, lensRowHeight: 56, smallest: 57))
        let rowHeight = VideoPictureFrame.shutterRowHeight(
            under: iPhoneOpenGate, in: space, bottomInset: 0, lensRowHeight: 56, largest: 88, smallest: 57)
        #expect(abs(rowHeight - 67.2) < 0.1)
        #expect(abs(VideoPictureFrame.shutterDiameter(rowHeight: rowHeight, largestRowHeight: 88, fullDiameter: 76) - 55.2) < 0.1)
        let size = VideoPictureFrame.size(of: iPhoneOpenGate, in: space, shutterRowHeight: rowHeight, bottomInset: 0)
        #expect(size.width == 375)
        // Nothing lies on the picture's end.
        #expect(VideoPictureFrame.rowsOverPicture(pictureHeight: size.height, spaceHeight: 647, rowsHeight: 56, shutterRowHeight: rowHeight) < 0.01)
    }

    /// 16:9 on the same screen leaves no room for both: the lens row stays on the picture's end.
    @Test func theLensRowStaysOnThePictureWhereThereIsNoRoomUnderIt() {
        let space = CGSize(width: 375, height: 647)
        #expect(!VideoPictureFrame.lensRowLiesUnderPicture(wide, in: space, bottomInset: 0, lensRowHeight: 56, smallest: 57))
        // With much room under it, as open gate on a large iPhone has, the shutter keeps its full row.
        let large = CGSize(width: 440, height: 860)
        #expect(VideoPictureFrame.lensRowLiesUnderPicture(iPhoneOpenGate, in: large, bottomInset: 34, lensRowHeight: 56, smallest: 57))
        #expect(VideoPictureFrame.shutterRowHeight(under: iPhoneOpenGate, in: large, bottomInset: 34, lensRowHeight: 56, largest: 88, smallest: 57) == 88)
    }

    @Test func theRowsGoDownTogetherWhereTheLensRowIsUnderThePicture() {
        // The picture leaves 130 points inside the space for a 56-point lens row and an 88-point shutter row.
        let drop = VideoPictureFrame.shutterRowLeastDrop(
            pictureHeight: 730, spaceHeight: 860, shutterRowHeight: 88, lensRowUnderPicture: 56, bottomInset: 34)
        #expect(drop == 14)
        // The same picture with the lens row on its end: the shutter row has room.
        #expect(VideoPictureFrame.shutterRowLeastDrop(pictureHeight: 730, spaceHeight: 860, shutterRowHeight: 88, bottomInset: 34) == 0)
    }

    /// The lens buttons are as far above the picture's end as Last Photo and Q are below it.
    @Test func theLensRowIsAsFarFromThePicturesEndAsTheButtonsBesideTheShutter() {
        // 375 × 812: the shutter row (78.3) starts at the picture's end; Q (52) is 13.2 under it.
        let mini = VideoPictureFrame.lensRowLift(
            pictureHeight: 666.67, spaceHeight: 728, shutterRowHeight: 78.33, shutterRowDrop: 17, sideButton: 52, lensRowInset: 6, smallestGap: 8)
        #expect(abs(mini - 7.17) < 0.01)
        // 440 × 956: the row starts 3.4 under the picture's end; Q is 21.4 under it, the lens buttons were 2.6 over it.
        let large = VideoPictureFrame.lensRowLift(
            pictureHeight: 782.22, spaceHeight: 860, shutterRowHeight: 88, shutterRowDrop: 13.61, sideButton: 52, lensRowInset: 6, smallestGap: 8)
        #expect(abs(large - 18.78) < 0.01)
        // 375 × 667: the smallest row leaves Q 2.5 points; the lens buttons keep 8 from the picture's
        // end, so a recording's red frame has clear picture between itself and them.
        #expect(VideoPictureFrame.lensRowLift(
            pictureHeight: 590, spaceHeight: 647, shutterRowHeight: 57, shutterRowDrop: 0, sideButton: 52, lensRowInset: 6, smallestGap: 8) == 2)
        // A row with more space of its own than either gap is not lifted.
        #expect(VideoPictureFrame.lensRowLift(
            pictureHeight: 590, spaceHeight: 647, shutterRowHeight: 57, shutterRowDrop: 0, sideButton: 52, lensRowInset: 12, smallestGap: 8) == 0)
    }

    /// An iPad held upright has about 100 points above and under the picture; held sideways none.
    @Test func theStatusLiesBesideThePictureOnlyWhereTheSpaceHoldsIt() {
        #expect(VideoPictureFrame.liesOutsidePicture(height: 80, space: 100, margin: 8))
        #expect(VideoPictureFrame.liesOutsidePicture(height: 92, space: 100, margin: 8))
        #expect(!VideoPictureFrame.liesOutsidePicture(height: 93, space: 100, margin: 8))
        // Before it is measured, in any space at all; never without space.
        #expect(VideoPictureFrame.liesOutsidePicture(height: 0, space: 8, margin: 8))
        #expect(!VideoPictureFrame.liesOutsidePicture(height: 0, space: 0, margin: 8))
    }

    @Test func aVideosRatioIsItsLongSideOverItsShortSide() {
        let sixteenToNine: CGFloat = 16.0 / 9.0
        #expect(VideoPictureFrame.longToShortRatio(wide) == sixteenToNine)
        #expect(VideoPictureFrame.longToShortRatio(nil) == nil)
    }

    /// The open iPhone Duo, turned: 51.5 points above the picture and a 44 point row.
    @Test func theGapBesideThePictureIsWhatTheSpaceLeavesUpToTheMargin() {
        #expect(VideoPictureFrame.gapOutsidePicture(height: 44, space: 51.5, largest: 8) == 3.75)
        #expect(VideoPictureFrame.gapOutsidePicture(height: 44, space: 100, largest: 8) == 8)
        #expect(VideoPictureFrame.gapOutsidePicture(height: 44, space: 40, largest: 8) == 0)
    }

    /// Open gate on a 440 x 956 iPhone: 860 points of space, a picture of 615, rows of 56 and 88.
    @Test func thePictureLeavesSpaceOnlyWithTheLensRowUnderIt() {
        #expect(
            VideoPictureFrame.spaceAbovePicture(
                pictureHeight: 615, spaceHeight: 860, lensRowHeight: 56, shutterRowHeight: 88, lensRowUnderPicture: true) == 101)
        #expect(
            VideoPictureFrame.spaceAbovePicture(
                pictureHeight: 615, spaceHeight: 860, lensRowHeight: 56, shutterRowHeight: 88, lensRowUnderPicture: false) == 0)
        #expect(
            VideoPictureFrame.spaceAbovePicture(
                pictureHeight: 800, spaceHeight: 860, lensRowHeight: 56, shutterRowHeight: 88, lensRowUnderPicture: true) == 0)
    }

    /// 440 points wide, upright: 101 points of space and a 52 point status row with its gap, so
    /// 27.5 points of black above the status and 27.5 from the picture to the lens buttons, which
    /// begin 6 points inside their row.
    @Test func uprightTheSpaceAboveAndUnderThePictureIsShared() {
        #expect(VideoPictureFrame.pictureDrop(space: 101, rowsHeight: 52, lensButtonInset: 6) == 79.5)
        // Never past the lens row.
        #expect(VideoPictureFrame.pictureDrop(space: 54, rowsHeight: 52, lensButtonInset: 6) == 54)
        #expect(VideoPictureFrame.pictureDrop(space: 40, rowsHeight: 52, lensButtonInset: 6) == 40)
        #expect(VideoPictureFrame.pictureDrop(space: 0, rowsHeight: 0, lensButtonInset: 6) == 0)
    }

    /// 440 points wide: 101 points of space, lens buttons 6 points inside their row and 12
    /// points from the shutter. Upright with a 52 point status row: (101 − 52 + 6 + 12) / 3, so
    /// 22⅓ points of black three times and the lens row 10⅓ higher; the picture then drops
    /// 74⅓ points.
    @Test func theLensRowTakesItsShareOfTheEmptySpace() {
        let upright = VideoPictureFrame.lensRowRise(
            space: 101, rowsHeight: 52, lensButtonInset: 6, shutterGap: 12)
        #expect(abs(upright - 31.0 / 3) < 0.001)
        let drop = VideoPictureFrame.pictureDrop(
            space: 101 - upright, rowsHeight: 52, lensButtonInset: 6)
        #expect(abs((drop - 52) - 67.0 / 3) < 0.001)
        #expect(abs((101 - upright - drop + 6) - 67.0 / 3) < 0.001)
        // Too little space to share: the row stays on the shutter row.
        #expect(VideoPictureFrame.lensRowRise(space: 10, rowsHeight: 0, lensButtonInset: 6, shutterGap: 12) == 0)
        // Never more than the space.
        #expect(VideoPictureFrame.lensRowRise(space: 20, rowsHeight: 0, lensButtonInset: 90, shutterGap: 0) == 20)
        #expect(VideoPictureFrame.lensRowRise(space: -4, rowsHeight: 0, lensButtonInset: 6, shutterGap: 12) == 0)
    }

    @Test func theRowsAboveThePictureTakeTheirHeightsAndGaps() {
        #expect(VideoPictureFrame.heightOfRowsAbovePicture(heights: [44, 30], count: 0, gap: 8) == 0)
        #expect(VideoPictureFrame.heightOfRowsAbovePicture(heights: [44, 30], count: 1, gap: 8) == 52)
        #expect(VideoPictureFrame.heightOfRowsAbovePicture(heights: [44, 30], count: 2, gap: 8) == 90)
        #expect(VideoPictureFrame.heightOfRowsAbovePicture(heights: [44, 30], count: 3, gap: 8) == 90)
        #expect(VideoPictureFrame.heightOfRowsAbovePicture(heights: [44, 30], count: -1, gap: 8) == 0)
    }

    /// An iPad mini's space beside the column, by the Simulator's measurements of 2026-12-30:
    /// about 636 × 1089 points upright and 1029 × 700 sideways.
    @Test func aColumnVideoTakesTheWholeSpaceOnlyWhereItIsNoSmaller() {
        let upright = CGSize(width: 636, height: 1089)
        // 16:9 upright: 848 points tall in the photo's area, 977 with 56 points of room.
        #expect(VideoPictureFrame.columnVideoTakesWholeSpace(area: upright, photoRatio: 3.0 / 4, videoRatio: 9.0 / 16, room: 56))
        // With 121 points of room it would be 847 points tall: smaller.
        #expect(!VideoPictureFrame.columnVideoTakesWholeSpace(area: upright, photoRatio: 3.0 / 4, videoRatio: 9.0 / 16, room: 121))
        let sideways = CGSize(width: 1029, height: 700)
        // Open gate sideways is 668 points tall in the photo's area and 588 with the room: smaller.
        #expect(!VideoPictureFrame.columnVideoTakesWholeSpace(area: sideways, photoRatio: 4.0 / 3, videoRatio: 1.397, room: 56))
        // 16:9 sideways is 525 points tall in the photo's area and 579 with the room.
        #expect(VideoPictureFrame.columnVideoTakesWholeSpace(area: sideways, photoRatio: 4.0 / 3, videoRatio: 16.0 / 9, room: 56))
        // A negative room counts as none: open gate then has the whole height.
        #expect(VideoPictureFrame.columnVideoTakesWholeSpace(area: sideways, photoRatio: 4.0 / 3, videoRatio: 1.397, room: -5))
        // Nothing measured yet.
        #expect(!VideoPictureFrame.columnVideoTakesWholeSpace(area: .zero, photoRatio: 0.75, videoRatio: 0.5625, room: 56))
        #expect(!VideoPictureFrame.columnVideoTakesWholeSpace(area: CGSize(width: 10, height: 0), photoRatio: 0.75, videoRatio: 0.5625, room: 0))
        #expect(!VideoPictureFrame.columnVideoTakesWholeSpace(area: upright, photoRatio: 0, videoRatio: 0.5625, room: 56))
        #expect(!VideoPictureFrame.columnVideoTakesWholeSpace(area: upright, photoRatio: 0.75, videoRatio: 0, room: 56))
    }

    /// An iPad's column: 22 points more on the controls' side, so 11 toward them. A photo on a
    /// 440 point wide iPhone held sideways: 106 points at the far end and 14 at the lens row, with
    /// the status line's 44 points free.
    @Test func theColumnsButtonsStandMidwayBetweenThePictureAndTheScreensEdge() {
        // A 13-inch iPad: the picture fills its area and is moved 11 points toward the controls,
        // so the column moves 5.5 points away from it (6, in whole points).
        #expect(VideoPictureFrame.columnControlsShift(areaWidth: 1278, pictureWidth: 1278, pictureShift: 11, pictureIsLeading: false) == -6)
        // An 11-inch iPad: 23.5 points free on each side of the picture; the column moves 6 toward it.
        #expect(VideoPictureFrame.columnControlsShift(areaWidth: 1112, pictureWidth: 1065, pictureShift: 11, pictureIsLeading: false) == 6)
        // An iPhone Duo: the picture is at the leading edge, so all 100 free points are on the
        // controls' side and the column moves 50 toward the picture; a picture that fills, none.
        #expect(VideoPictureFrame.columnControlsShift(areaWidth: 600, pictureWidth: 500, pictureShift: 0, pictureIsLeading: true) == 50)
        #expect(VideoPictureFrame.columnControlsShift(areaWidth: 600, pictureWidth: 600, pictureShift: 0, pictureIsLeading: true) == 0)
        // A picture wider than its area counts as filling it.
        #expect(VideoPictureFrame.columnControlsShift(areaWidth: 600, pictureWidth: 640, pictureShift: 0, pictureIsLeading: false) == 0)
        // Before the picture or its area is measured: no move.
        #expect(VideoPictureFrame.columnControlsShift(areaWidth: 0, pictureWidth: 500, pictureShift: 11, pictureIsLeading: false) == 0)
        #expect(VideoPictureFrame.columnControlsShift(areaWidth: 600, pictureWidth: 0, pictureShift: 11, pictureIsLeading: false) == 0)
    }

    @Test func theAidsKeepClearOfTheWholeSideWithQsPanel() {
        // An iPad mini: the panel ends 13 points before the picture does.
        let picture = CGRect(x: 11, y: 155, width: 636, height: 848)
        let panel = CGRect(x: 262, y: 170.5, width: 372, height: 360.5)
        #expect(VideoPictureFrame.panelInset(picture: picture, panel: panel, isRightToLeft: false) == 385)
        let mirrored = CGRect(x: 109, y: 155, width: 636, height: 848)
        let mirroredPanel = CGRect(x: 122, y: 170.5, width: 372, height: 360.5)
        #expect(VideoPictureFrame.panelInset(picture: mirrored, panel: mirroredPanel, isRightToLeft: true) == 385)
        // A panel that starts before the picture covers all of it; one beside or only touching it, none.
        #expect(VideoPictureFrame.panelInset(picture: picture, panel: CGRect(x: 0, y: 160, width: 640, height: 300), isRightToLeft: false) == 636)
        #expect(VideoPictureFrame.panelInset(picture: picture, panel: CGRect(x: 700, y: 160, width: 100, height: 300), isRightToLeft: false) == 0)
        #expect(VideoPictureFrame.panelInset(picture: picture, panel: CGRect(x: 647, y: 160, width: 100, height: 300), isRightToLeft: false) == 0)
        #expect(VideoPictureFrame.panelInset(picture: picture, panel: CGRect(x: 262, y: 55, width: 372, height: 100), isRightToLeft: false) == 0)
    }

    @Test func thePictureMovesHalfTheDifferenceTowardTheLargerSpace() {
        #expect(VideoPictureFrame.centeringShift(larger: 22, smaller: 0, limit: 22) == 11)
        #expect(VideoPictureFrame.centeringShift(larger: 106, smaller: 14, limit: 44) == 44)
        #expect(VideoPictureFrame.centeringShift(larger: 64, smaller: 0, limit: 44) == 32)
        #expect(VideoPictureFrame.centeringShift(larger: 10, smaller: 30, limit: 44) == 0)
        #expect(VideoPictureFrame.centeringShift(larger: 30, smaller: 10, limit: -1) == 0)
    }

    @Test func asManyStatusRowsLieAboveThePictureAsTheSpaceHolds() {
        // 8 + 44 + 8 + 30 + 8 = 98.
        #expect(VideoPictureFrame.rowsAbovePicture(heights: [44, 30], space: 101, gap: 8, margin: 8) == 2)
        #expect(VideoPictureFrame.rowsAbovePicture(heights: [44, 30], space: 98, gap: 8, margin: 8) == 2)
        // 94 points (a 430 point wide iPhone): the second row would have 4 points above it.
        #expect(VideoPictureFrame.rowsAbovePicture(heights: [44, 30], space: 94, gap: 8, margin: 8) == 1)
        #expect(VideoPictureFrame.rowsAbovePicture(heights: [44, 30], space: 60, gap: 8, margin: 8) == 1)
        #expect(VideoPictureFrame.rowsAbovePicture(heights: [44, 30], space: 59, gap: 8, margin: 8) == 0)
        #expect(VideoPictureFrame.rowsAbovePicture(heights: [44, 30], space: 0, gap: 8, margin: 8) == 0)
        // Not measured yet: tried above first, where the gaps and the margin leave any room.
        #expect(VideoPictureFrame.rowsAbovePicture(heights: [0, 0], space: 30, gap: 8, margin: 8) == 2)
        #expect(VideoPictureFrame.rowsAbovePicture(heights: [0, 0], space: 10, gap: 8, margin: 8) == 0)
    }

    /// The closed iPhone Duo: 382 points beside the strip, 644 inside the safe area, 34 under it.
    @Test func aStripVideoAsTallAsTheSafeAreaHasTheInset() {
        func reach(_ width: CGFloat, _ height: CGFloat, _ ratio: CGFloat, _ inset: CGFloat) -> CGFloat {
            VideoPictureFrame.stripVideoReach(areaWidth: width, safeHeight: height, videoRatio: ratio, bottomInset: inset)
        }
        // 16:9 upright is 679 points tall at the space's width: taller than the safe area.
        #expect(reach(382, 644, 9.0 / 16, 34) == 34)
        // Open gate (533 points) and a photo (509) are as wide as the space first.
        #expect(reach(382, 644, 1 / 1.397, 34) == 0)
        #expect(reach(382, 644, 3.0 / 4, 34) == 0)
        // Exactly as tall as the safe area: nothing to gain.
        #expect(reach(360, 640, 9.0 / 16, 34) == 0)
        #expect(reach(382, 644, 9.0 / 16, 0) == 0)
        #expect(reach(0, 644, 9.0 / 16, 34) == 0)
        #expect(reach(382, 0, 9.0 / 16, 34) == 0)
        #expect(reach(382, 644, 0, 34) == 0)
    }

    /// A space beside the column about the size of an 11-inch iPad's: 736 × 1166 points upright and
    /// 1112 × 790 sideways (round numbers, not the measured ones).
    @Test func aColumnVideoKeepsNoRoomWhereItWouldBeSmaller() {
        let upright = CGSize(width: 736, height: 1166)
        // 16:9 upright would be 1308 points tall at the space's width: the height stops it, so the
        // room would only make it smaller.
        #expect(VideoPictureFrame.columnVideoRoom(area: upright, videoRatio: 9.0 / 16, room: 56) == 0)
        // Open gate upright is 1028 points tall at the space's width, and 1054 are left with the room.
        #expect(VideoPictureFrame.columnVideoRoom(area: upright, videoRatio: 1 / 1.397, room: 56) == 56)
        // With taller rows the room would cost it height.
        #expect(VideoPictureFrame.columnVideoRoom(area: upright, videoRatio: 1 / 1.397, room: 70) == 0)
        // 16:9 sideways is 625.5 points tall at the space's width, and 678 are left with the room.
        let sideways = CGSize(width: 1112, height: 790)
        #expect(VideoPictureFrame.columnVideoRoom(area: sideways, videoRatio: 16.0 / 9, room: 56) == 56)
        // Exactly as tall as what the room leaves: the room costs nothing, so it stays.
        #expect(VideoPictureFrame.columnVideoRoom(area: CGSize(width: 800, height: 562), videoRatio: 16.0 / 9, room: 56) == 56)
        // No room asked for, a negative one, and nothing measured yet.
        #expect(VideoPictureFrame.columnVideoRoom(area: upright, videoRatio: 9.0 / 16, room: 0) == 0)
        #expect(VideoPictureFrame.columnVideoRoom(area: upright, videoRatio: 9.0 / 16, room: -5) == 0)
        #expect(VideoPictureFrame.columnVideoRoom(area: .zero, videoRatio: 9.0 / 16, room: 56) == 56)
        #expect(VideoPictureFrame.columnVideoRoom(area: CGSize(width: 10, height: 0), videoRatio: 9.0 / 16, room: 56) == 56)
        #expect(VideoPictureFrame.columnVideoRoom(area: upright, videoRatio: 0, room: 56) == 56)
        // Without the room the video has the whole space and is 656 points wide.
        #expect(VideoPictureFrame.columnVideoTakesWholeSpace(area: upright, photoRatio: 3.0 / 4, videoRatio: 9.0 / 16, room: 0))
        #expect(
            VideoPictureFrame.columnPictureLimit(area: upright, photoRatio: 3.0 / 4, room: 0, takesWholeSpace: true)
                == CGSize(width: 736, height: 1166))
    }

    /// The space beside the column on the open iPhone Duo, turned: 549 × 835 points.
    @Test func theColumnPictureStaysInAPhotosAreaOrTheSpaceBesideItsRows() {
        let area = CGSize(width: 549, height: 835)
        #expect(
            VideoPictureFrame.columnPictureLimit(area: area, photoRatio: 3.0 / 4, room: 56, takesWholeSpace: false)
                == CGSize(width: 549, height: 732))
        #expect(
            VideoPictureFrame.columnPictureLimit(area: area, photoRatio: 3.0 / 4, room: 56, takesWholeSpace: true)
                == CGSize(width: 549, height: 723))
        // A space too flat for a photo as wide as it.
        #expect(
            VideoPictureFrame.columnPictureLimit(
                area: CGSize(width: 1038, height: 600), photoRatio: 4.0 / 3, room: 56, takesWholeSpace: false)
                == CGSize(width: 800, height: 600))
        // Rows taller than the space leave none; a space not measured yet sets no limit.
        #expect(VideoPictureFrame.columnPictureLimit(area: area, photoRatio: 3.0 / 4, room: 500, takesWholeSpace: true).height == 0)
        #expect(VideoPictureFrame.columnPictureLimit(area: .zero, photoRatio: 3.0 / 4, room: 56, takesWholeSpace: true).height == .infinity)
    }

    @Test func aRoundingErrorIsNoNewFrame() {
        // Measured on an 11-inch iPad held sideways, where the two took turns without end.
        let frame = CGRect(x: 34.66666666666674, y: -5.684341886080802e-14, width: 1042.6666666666665, height: 781.9999999999998)
        let next = CGRect(x: 34.66666666666674, y: -1.1368683772161603e-13, width: 1042.6666666666665, height: 781.9999999999999)
        #expect(!VideoPictureFrame.isNewFrame(next, after: frame))
        #expect(!VideoPictureFrame.isNewFrame(frame, after: frame))
        // A third of a point, a pixel on an iPhone, on each edge and side.
        #expect(VideoPictureFrame.isNewFrame(frame.offsetBy(dx: 1.0 / 3, dy: 0), after: frame))
        #expect(VideoPictureFrame.isNewFrame(frame.offsetBy(dx: 0, dy: -1.0 / 3), after: frame))
        #expect(VideoPictureFrame.isNewFrame(CGRect(x: frame.minX, y: frame.minY, width: 1043, height: frame.height), after: frame))
        #expect(VideoPictureFrame.isNewFrame(CGRect(x: frame.minX, y: frame.minY, width: frame.width, height: 781), after: frame))
    }

    @Test func theBottomStackIsAsFarFromTheEdgeAsTheLensButtons() {
        #expect(abs(VideoPictureFrame.bottomStackLift(lensButtonGap: 21.4, overlayMargin: 8) - 13.4) < 0.01)
        #expect(VideoPictureFrame.bottomStackLift(lensButtonGap: 8, overlayMargin: 8) == 0)
        #expect(VideoPictureFrame.bottomStackLift(lensButtonGap: 0, overlayMargin: 8) == 0)
    }

    /// The rows beside the column's picture count as 44 points until they are measured, and as the taller
    /// of the two from then on.
    @Test func theRowsBesideTheColumnsPictureHaveATargetsHeightBeforeTheyAreMeasured() {
        #expect(VideoPictureFrame.outsideRowHeight(above: 0, under: 0) == 44)
        #expect(VideoPictureFrame.outsideRowHeight(above: 28, under: 44) == 44)
        #expect(VideoPictureFrame.outsideRowHeight(above: 61, under: 44) == 61)
        #expect(VideoPictureFrame.outsideRowHeight(above: 44, under: 53.5) == 53.5)
    }
}
