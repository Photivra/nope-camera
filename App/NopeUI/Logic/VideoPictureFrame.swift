import Foundation
import NopeCore

// The size of a wide video's picture on an iPhone (issue #439; the maintainer's decision of
// 2026-12-29). App logic under the coverage gate (App/NopeUI/Logic/).

/// The picture of a video that is wider than a photo, in the stacked layout (an iPhone, upright or
/// held sideways): as wide as the screen, from the top of the camera's space, with the lens row over
/// its end and the shutter row under it (issue #439).
///
/// The camera's picture area has the shape of a 4:3 photo, and a 16:9 video shown whole in it took
/// three quarters of the screen's width. Here the area takes the video's own shape instead, so the
/// picture fills the screen's width upright and its height as the iPhone is held sideways, whose
/// camera screen stays upright. An iPhone's open gate, 4224 × 3024, is 1.397:1 and so wider than a
/// photo too: it takes the width as well, and ends above the rows. Photo and a video in an exact 4:3
/// keep the photo area.
enum VideoPictureFrame {
    /// How much longer than 4:3 a recording's shape must be to take the screen's width, as a part of
    /// the ratio: 1%, so a size that is 4:3 but for its rounding to whole pixels keeps the photo area.
    static let widerThanPhotoMargin = 0.01

    /// The size the camera's layout takes as the video's: what is recorded now, or, in Video before
    /// the camera has started in it, what the lens in use is about to record. The camera has no
    /// plan between the change to Video and its start, and a layout that waited for it would show
    /// the photo's area first and then change again (issue #439).
    ///
    /// - Parameters:
    ///   - recorded: The size of what the camera records now (`CameraModel.videoDimensions`), or
    ///     `nil` in Photo and before the camera is ready.
    ///   - isVideoOn: Whether the camera is in Video.
    ///   - planned: The size the lens in use would record now, or `nil` when that isn't known.
    /// - Returns: The size to lay the picture out for, or `nil` to keep the photo's area.
    static func dimensions(recorded: PhotoDimensions?, isVideoOn: Bool, planned: PhotoDimensions?) -> PhotoDimensions? {
        recorded ?? (isVideoOn ? planned : nil)
    }

    /// Whether a recording's picture takes the screen's width: its longer side is more than 4:3 of
    /// its shorter one, as 16:9 is.
    ///
    /// - Parameter dimensions: The recording's size, in pixels, or `nil` outside Video.
    /// - Returns: `false` outside Video, for a size without an area, and for 4:3 or squarer.
    static func fillsWidth(_ dimensions: PhotoDimensions?) -> Bool {
        guard let ratio = longToShort(dimensions) else { return false }
        return ratio > (4.0 / 3.0) * (1 + widerThanPhotoMargin)
    }

    /// The part of the safe area's inset below the camera's space that the shutter row may reach
    /// into: a half, so that the shutter stays clear of the Home indicator in the inset's lower half.
    static let reachIntoBottomInset = 0.5

    /// How far the shutter row may reach below the camera's space, in points.
    ///
    /// - Parameter bottomInset: The safe area's inset below the camera's space, in points: 34 on an
    ///   iPhone with a Home indicator, 0 on one with a Home button.
    /// - Returns: ``reachIntoBottomInset`` of the inset; zero for none.
    static func shutterRowReach(bottomInset: CGFloat) -> CGFloat {
        max(bottomInset, 0) * reachIntoBottomInset
    }

    /// How far a wide video's shutter row may go below the camera's space to even the space
    /// before and after the shutter, in points: the whole inset, so the shutter stands in the
    /// middle of the space between the picture's end and the screen's edge, upright and held
    /// sideways (the maintainer's decisions of 2026-12-30, of the iPhones held sideways: "center
    /// the buttons horizontally in the column beside the frame... frame does not need to
    /// change", then of the iPhones held upright: "center them vertically in the row under the
    /// frames"). With half the inset the shutter was about 8 points from the picture and 22 from
    /// the edge on a 402 point iPhone (read from an iOS 27.2 Simulator picture). The picture's
    /// size still comes from ``shutterRowReach(bottomInset:)``, so it does not change.
    ///
    /// - Parameter bottomInset: The safe area's inset below the camera's space, in points.
    /// - Returns: The furthest the row may go, in points; zero for no inset.
    static func shutterRowCenteringReach(bottomInset: CGFloat) -> CGFloat {
        max(bottomInset, 0)
    }

    /// The smallest the shutter gets under a wide video's picture, in points: 45 (the maintainer's
    /// decision of 2026-12-29), one point over the smallest target (AGENTS.md, "Touch targets").
    static let smallestShutter: CGFloat = 45

    /// The room under a picture as wide as the space, in points: down to the lowest place the
    /// shutter row may have (``shutterRowReach(bottomInset:)``). Negative where such a picture would
    /// reach past it; `nil` for a size without an area.
    ///
    /// - Parameters:
    ///   - dimensions: The recording's size, in pixels.
    ///   - space: The camera's space inside the safe area, in points.
    ///   - bottomInset: The safe area's inset below the space, in points.
    private static func roomUnderPicture(_ dimensions: PhotoDimensions, in space: CGSize, bottomInset: CGFloat) -> CGFloat? {
        guard let ratio = longToShort(dimensions) else { return nil }
        return space.height + shutterRowReach(bottomInset: bottomInset) - space.width * ratio
    }

    /// Whether the lens row lies under a wide video's picture and not on its end: where the room
    /// under the picture holds the lens row and the row of the smallest shutter. So the lens row is
    /// wholly on the picture or wholly under it, and the picture's edge doesn't cut through its
    /// buttons, as it did with open gate on a 375 x 667 screen (issue #439).
    ///
    /// - Parameters:
    ///   - dimensions: The recording's size, in pixels.
    ///   - space: The camera's space inside the safe area, in points.
    ///   - bottomInset: The safe area's inset below the space, in points.
    ///   - lensRowHeight: The lens row's height, in points.
    ///   - smallest: The shutter row's height with the shutter at ``smallestShutter``, in points.
    /// - Returns: `false` where the room is too small, and for a size without an area.
    static func lensRowLiesUnderPicture(
        _ dimensions: PhotoDimensions, in space: CGSize, bottomInset: CGFloat, lensRowHeight: CGFloat, smallest: CGFloat
    ) -> Bool {
        guard let room = roomUnderPicture(dimensions, in: space, bottomInset: bottomInset) else { return false }
        return room >= lensRowHeight + smallest
    }

    /// The shutter row's height under a wide video's picture, in points: the largest one where a
    /// picture as wide as the space leaves that much, down to the smallest one where it leaves
    /// less, so the shutter gets smaller before the picture gets narrower (the maintainer's
    /// decision of 2026-12-29: "we can make record button smaller as needed"; issue #439). Where
    /// the lens row lies under the picture too
    /// (``lensRowLiesUnderPicture(_:in:bottomInset:lensRowHeight:smallest:)``), the shutter row has
    /// what the lens row leaves.
    ///
    /// - Parameters:
    ///   - dimensions: The recording's size, in pixels.
    ///   - space: The camera's space inside the safe area, in points.
    ///   - bottomInset: The safe area's inset below the space, in points.
    ///   - lensRowHeight: The lens row's height, in points.
    ///   - largest: The row's height with the shutter at its full size, in points.
    ///   - smallest: The row's height with the shutter at ``smallestShutter``, in points.
    /// - Returns: The height, from `smallest` to `largest`; `largest` for a size without an area.
    static func shutterRowHeight(
        under dimensions: PhotoDimensions, in space: CGSize, bottomInset: CGFloat, lensRowHeight: CGFloat, largest: CGFloat,
        smallest: CGFloat
    ) -> CGFloat {
        guard let room = roomUnderPicture(dimensions, in: space, bottomInset: bottomInset) else { return largest }
        let underPicture = lensRowLiesUnderPicture(
            dimensions, in: space, bottomInset: bottomInset, lensRowHeight: lensRowHeight, smallest: smallest)
        return min(max(underPicture ? room - lensRowHeight : room, smallest), largest)
    }

    /// The shutter's diameter in a shutter row, in points: the row's height less the margin the
    /// full-size shutter has in the largest row, and never under ``smallestShutter``.
    ///
    /// - Parameters:
    ///   - rowHeight: The shutter row's height, in points.
    ///   - largestRowHeight: The row's height with the shutter at its full size, in points.
    ///   - fullDiameter: The shutter's full diameter, in points.
    /// - Returns: The diameter, from ``smallestShutter`` to `fullDiameter`.
    static func shutterDiameter(rowHeight: CGFloat, largestRowHeight: CGFloat, fullDiameter: CGFloat) -> CGFloat {
        min(max(rowHeight - (largestRowHeight - fullDiameter), smallestShutter), fullDiameter)
    }

    /// The picture's size: as wide as the space, in the recording's shape, standing on its shorter
    /// side, from the top of the space; narrower where that would reach into the shutter row, so the
    /// shutter never lies on the picture (the maintainer's decision of 2026-12-29, after a look on an
    /// iPhone; issue #439). The shutter row is taken at its lowest place
    /// (``shutterRowReach(bottomInset:)``).
    ///
    /// - Parameters:
    ///   - dimensions: The recording's size, in pixels.
    ///   - space: The camera's space inside the safe area, in points.
    ///   - shutterRowHeight: The shutter row's height, in points
    ///     (``shutterRowHeight(under:in:bottomInset:lensRowHeight:largest:smallest:)``).
    ///   - bottomInset: The safe area's inset below the space, in points.
    /// - Returns: The size, in points; zero for a size or a space without an area, and where the
    ///   shutter row leaves no room.
    static func size(of dimensions: PhotoDimensions, in space: CGSize, shutterRowHeight: CGFloat, bottomInset: CGFloat) -> CGSize {
        let room = space.height + shutterRowReach(bottomInset: bottomInset) - shutterRowHeight
        guard let ratio = longToShort(dimensions), space.width > 0, room > 0 else { return .zero }
        let width = min(space.width, room / ratio)
        return CGSize(width: width, height: width * ratio)
    }

    /// The least distance below the foot of the camera's space the shutter row is moved, in points,
    /// so that it starts at or under the picture's end, with the lens row above it where that lies
    /// under the picture too: what the rows lack inside the space. Zero where the picture leaves
    /// them their height.
    ///
    /// - Parameters:
    ///   - pictureHeight: The picture's height, from the top of the space, in points
    ///     (``size(of:in:shutterRowHeight:bottomInset:)``).
    ///   - spaceHeight: The height of the camera's space, in points.
    ///   - shutterRowHeight: The shutter row's height, in points.
    ///   - lensRowUnderPicture: The lens row's height where it lies under the picture, in points;
    ///     zero where it lies on the picture's end.
    ///   - bottomInset: The safe area's inset below the space, in points.
    /// - Returns: The distance, from zero to ``shutterRowReach(bottomInset:)``.
    static func shutterRowLeastDrop(
        pictureHeight: CGFloat, spaceHeight: CGFloat, shutterRowHeight: CGFloat, lensRowUnderPicture: CGFloat = 0, bottomInset: CGFloat
    ) -> CGFloat {
        min(max(shutterRowHeight + lensRowUnderPicture - (spaceHeight - pictureHeight), 0), shutterRowReach(bottomInset: bottomInset))
    }

    /// How far below the foot of the camera's space the shutter row is moved, in points, so that
    /// the empty space above the shutter is as large as the empty space under it, down to the
    /// screen's end (the maintainer's decision of 2026-12-30: "even out the space above and below
    /// the controls to be proportional as possible. that would be an overall rule for all views").
    /// The Home indicator's inset counts as empty space under the shutter. What the row gives up
    /// under it is shared by the gaps above it, so the move is `shares / (shares + 1)` of the
    /// difference. It is never less than the rows need to lie under the picture, and never more
    /// than the row may go.
    ///
    /// - Parameters:
    ///   - least: The least move, in points (``shutterRowLeastDrop(pictureHeight:spaceHeight:shutterRowHeight:lensRowUnderPicture:bottomInset:)``).
    ///   - above: The empty space above the shutter without a move, in points: to the lens
    ///     buttons, or to the picture's end where the lens row lies on the picture. Negative where
    ///     the shutter would lie on the picture.
    ///   - below: The empty space under the shutter without a move, down to the screen's end, in points.
    ///   - shares: How many equal gaps above the shutter share what the move adds: one where the
    ///     lens row lies on the picture, three where it lies under it (above the status, above
    ///     the lens buttons and above the shutter).
    ///   - reach: The furthest the row may go, in points (``shutterRowReach(bottomInset:)``).
    /// - Returns: The distance, from `least` to `reach`.
    static func shutterRowDrop(least: CGFloat, above: CGFloat, below: CGFloat, shares: CGFloat, reach: CGFloat) -> CGFloat {
        let even = (below - above) * shares / (shares + 1)
        return min(max(even, least), max(reach, 0))
    }

    /// How much further from the picture's edge than the overlay's own margin the bottom stack,
    /// with the manual readouts lowest, is held sideways on a wide video, in points: so that it is
    /// as far from that edge as the lens buttons are from the picture's end, and both keep the same
    /// room from the red frame of a recording (the maintainer's decision of 2026-12-29, made for
    /// the sound meter's row, which was the stack's lowest until 2027-01-02).
    ///
    /// - Parameters:
    ///   - lensButtonGap: The lens buttons' distance from the picture's end, in points.
    ///   - overlayMargin: The margin the stack already has from the picture's edge, in points.
    /// - Returns: The lift; zero where the stack's own margin is as much or more.
    static func bottomStackLift(lensButtonGap: CGFloat, overlayMargin: CGFloat) -> CGFloat {
        max(lensButtonGap - overlayMargin, 0)
    }

    /// The height that decides whether the rows of the column layout fit beside its picture, in points:
    /// the taller of the two, and at least a target's 44 points, which each row has with the controls
    /// shown. With Start in Clean View neither row is measured yet, and without the least height the
    /// picture moved once they showed (21 points on the open iPhone Duo, turned; iOS 27.2 Simulator).
    ///
    /// - Parameters:
    ///   - above: The measured height of the status above the picture, or zero before it is measured.
    ///   - under: The measured height of the row under the picture, or zero before it is measured.
    /// - Returns: The height, in points.
    static func outsideRowHeight(above: CGFloat, under: CGFloat) -> CGFloat {
        max(NopeSize.minTarget, above, under)
    }

    /// Whether a part of Video's status lies beside the picture and not on it: where the space
    /// between the picture and the edge of the camera's safe space holds it with a margin from the
    /// picture, as above and under the picture of an iPad held upright (the maintainer's decision of
    /// 2026-12-29). A rule about the room, so the part goes back onto the picture in a smaller
    /// window or where it is taller.
    ///
    /// - Parameters:
    ///   - height: The part's measured height, in points; zero before it is measured.
    ///   - space: The space beside the picture, in points.
    ///   - margin: The space kept between the part and the picture.
    /// - Returns: `false` where there is no such space, or it is too small.
    static func liesOutsidePicture(height: CGFloat, space: CGFloat, margin: CGFloat) -> Bool {
        space > 0 && space >= height + margin
    }

    /// The empty space a wide video's picture leaves between itself and the lens row under it, in
    /// points: the picture is moved down by it, to the lens row, and the space opens above the
    /// picture for Video's status (the maintainer's request of 2026-12-30: with open gate there was
    /// "a lot of dead space above the controls"). The lens row and the shutter row stay where they
    /// are.
    ///
    /// - Parameters:
    ///   - pictureHeight: The picture's height, in points.
    ///   - spaceHeight: The height of the camera's space, in points.
    ///   - lensRowHeight: The lens row's height, in points.
    ///   - shutterRowHeight: The shutter row's height, in points.
    ///   - lensRowUnderPicture: Whether the lens row lies under the picture; on its end there is
    ///     no such space.
    /// - Returns: The space, zero where the rows leave none.
    static func spaceAbovePicture(
        pictureHeight: CGFloat, spaceHeight: CGFloat, lensRowHeight: CGFloat, shutterRowHeight: CGFloat, lensRowUnderPicture: Bool
    ) -> CGFloat {
        guard lensRowUnderPicture else { return 0 }
        return max(spaceHeight - pictureHeight - lensRowHeight - shutterRowHeight, 0)
    }

    /// How far the lens row is raised from the shutter row where it lies under a wide video's
    /// picture, in points: its share of the empty space, so that the black beyond the picture's
    /// far end, the black between the picture and the lens buttons and the black between the
    /// lens buttons and the shutter are the same, where the lens row sat on the shutter row with
    /// all the space on the picture's sides (the maintainer's request of 2026-12-30: "as space
    /// allows rows can get more proportional breathing room on all layouts"). The picture's
    /// place follows from the space the rise leaves
    /// (``pictureDrop(space:rowsHeight:lensButtonInset:)``).
    ///
    /// - Parameters:
    ///   - space: The empty space the picture and the rows leave
    ///     (``spaceAbovePicture(pictureHeight:spaceHeight:lensRowHeight:shutterRowHeight:lensRowUnderPicture:)``).
    ///   - rowsHeight: The height the status's rows above the picture take.
    ///   - lensButtonInset: How far inside their row the lens buttons begin, in points.
    ///   - shutterGap: The black between the lens buttons and the shutter before any rise, in
    ///     points.
    /// - Returns: The rise, from zero to the whole space.
    static func lensRowRise(space: CGFloat, rowsHeight: CGFloat, lensButtonInset: CGFloat, shutterGap: CGFloat) -> CGFloat {
        let share = (space - rowsHeight + lensButtonInset + shutterGap) / 3
        return min(max(share - shutterGap, 0), max(space, 0))
    }

    /// How far a wide video's picture is moved down from the top of the camera's space, in points.
    /// Upright the status's rows lie above the picture and the lens row under it, and the space
    /// they leave is shared: as much black above the first row as between the picture and the
    /// lens buttons, so the picture isn't pressed against the lens row under a band of empty
    /// space (the maintainer's request of 2026-12-30: "even the spacing out"). Held sideways the
    /// status lies on the picture, which keeps its place: it doesn't move when the iPhone is turned
    /// (the maintainer's decision of 2027-01-02, in place of a centered place of its own held
    /// sideways).
    ///
    /// - Parameters:
    ///   - space: The space above the picture when it stands on the lens row
    ///     (``spaceAbovePicture(pictureHeight:spaceHeight:lensRowHeight:shutterRowHeight:lensRowUnderPicture:)``).
    ///   - rowsHeight: The height the status's rows above the picture take with their gaps, down
    ///     to the picture (``heightOfRowsAbovePicture(heights:count:gap:)``).
    ///   - lensButtonInset: How far inside their row the lens buttons begin, in points: black the
    ///     eye adds to the lens row's side (6 points measured in the Simulator, where the black
    ///     was that much wider on that side without it).
    /// - Returns: The drop that leaves as much black on both sides, never more than the whole
    ///   space, where the picture stands on the lens row.
    static func pictureDrop(space: CGFloat, rowsHeight: CGFloat, lensButtonInset: CGFloat) -> CGFloat {
        min((space + rowsHeight + lensButtonInset) / 2, space)
    }

    /// The height the status's rows above a wide video's picture take, in points: each row with
    /// the gap under it, down to the picture.
    ///
    /// - Parameters:
    ///   - heights: The rows' measured heights from the top, in points.
    ///   - count: How many of them lie above the picture
    ///     (``rowsAbovePicture(heights:space:gap:margin:)``).
    ///   - gap: The gap between rows, and from the last row to the picture, in points.
    /// - Returns: The height, zero when no row lies above the picture.
    static func heightOfRowsAbovePicture(heights: [CGFloat], count: Int, gap: CGFloat) -> CGFloat {
        heights.prefix(max(count, 0)).reduce(0) { $0 + $1 + gap }
    }

    /// Whether a video beside the column of controls is given its own shape in all the space,
    /// with room kept above and under it for its status and its format line, and not fitted
    /// inside a photo's area: only where that doesn't make it smaller (the maintainer's
    /// decisions of 2026-12-30: "there is room for the frame to be bigger", and of centering and
    /// moving labels, "don't do it at the cost of a smaller frame"). Measured in the Simulator
    /// before this rule: an iPad mini held upright went from 477 × 848 to 559 × 994 points with
    /// the room, and held sideways with open gate from 939 × 672 down to 827 × 592.
    ///
    /// - Parameters:
    ///   - area: The space beside the column, in points.
    ///   - photoRatio: A photo's shape as the space lies, width to height.
    ///   - videoRatio: The video's shape lying the same way, width to height.
    ///   - room: The room kept above the picture, and the same under it, in points.
    /// - Returns: Whether the video is at least as tall with the room as fitted in a photo's
    ///   area; false before the area or a shape is known.
    static func columnVideoTakesWholeSpace(area: CGSize, photoRatio: CGFloat, videoRatio: CGFloat, room: CGFloat) -> Bool {
        guard area.width > 0, area.height > 0, photoRatio > 0, videoRatio > 0 else { return false }
        let photoHeight = min(area.height, area.width / photoRatio)
        let inPhotoArea = min(photoHeight, min(area.width, photoHeight * photoRatio) / videoRatio)
        let withRoom = min(area.height - 2 * max(room, 0), area.width / videoRatio)
        return withRoom >= inPhotoArea
    }

    /// The room kept above a video's picture beside the column of controls, and the same under
    /// it, for its status and its format line, in points: none where the room would make the
    /// picture smaller, because the video is as tall as the space before it is as wide (16:9 on an
    /// iPad held upright). There the picture has the whole height and the status and the format
    /// line lie on it (the maintainer's decision of 2027-01-02: the column with the record button
    /// stays beside the picture, "the other borders are optional. And other controls can be
    /// overlays"; it replaces the decision of 2026-12-30 that kept those rows off such a picture).
    /// A video that is as wide as the space first keeps the room, which costs it nothing (16:9 on
    /// an iPad held sideways).
    ///
    /// Measured in the iOS 27.2 Simulator, a 16:9 video upright with the room and without it: iPad
    /// mini 556 × 989 and 619 × 1101 points, 11-inch iPad Pro 586 × 1041 and 649 × 1153, 13-inch
    /// 684 × 1216 and 742 × 1319. Open gate upright on the 13-inch iPad is as tall as the space with
    /// the room too, so it goes from 871 × 1216 to 912 × 1274; on the smaller iPads it is as wide
    /// as the space first and keeps the room.
    ///
    /// - Parameters:
    ///   - area: The space beside the column, in points.
    ///   - videoRatio: The video's shape as the space lies, width to height.
    ///   - room: The room the status and the format line need above and under the picture, in
    ///     points.
    /// - Returns: `room`, or zero where the picture would be smaller with it; `room` before the
    ///   area or the shape is known.
    static func columnVideoRoom(area: CGSize, videoRatio: CGFloat, room: CGFloat) -> CGFloat {
        guard area.width > 0, area.height > 0, videoRatio > 0, room > 0 else { return max(room, 0) }
        return area.width / videoRatio > area.height - 2 * room ? 0 : room
    }

    /// How far a video's picture beside a side strip reaches into the Home indicator's inset, in
    /// points: the whole inset where the video is as tall as the safe area, so it has the screen's
    /// height and the indicator lies on it, and none where it is as wide as the space first (the
    /// maintainer's decision of 2027-01-02, of a 16:9 video on the closed iPhone Duo: 362 × 644
    /// points measured in the iOS 27.2 Simulator, about 381 × 678 worked out with the inset's 34).
    /// A photo and an open gate video there are as wide as the space and stay clear of it.
    ///
    /// - Parameters:
    ///   - areaWidth: The width of the space beside the strip, in points.
    ///   - safeHeight: The safe area's height, in points.
    ///   - videoRatio: The video's width to its height, as it lies on the screen.
    ///   - bottomInset: The safe area's inset below the camera's space, in points.
    /// - Returns: The inset, or zero where the picture doesn't grow by it or a value is not positive.
    static func stripVideoReach(areaWidth: CGFloat, safeHeight: CGFloat, videoRatio: CGFloat, bottomInset: CGFloat) -> CGFloat {
        guard areaWidth > 0, safeHeight > 0, videoRatio > 0, bottomInset > 0 else { return 0 }
        return areaWidth / videoRatio > safeHeight ? bottomInset : 0
    }

    /// How far the picture is moved toward the side with more empty space, in points, so that
    /// the space on both sides of it looks the same (the maintainer's request of 2026-12-30:
    /// "Where possible in photo and video mode try to keep dead space on either side of the frame
    /// proportionally sized"). The controls and the picture's size stay as they are.
    ///
    /// - Parameters:
    ///   - larger: The empty space on the side the picture moves toward, in points.
    ///   - smaller: The empty space on the other side, in points.
    ///   - limit: The furthest the picture may move, in points: the room that is really free.
    /// - Returns: Half the difference, from zero to `limit`.
    static func centeringShift(larger: CGFloat, smaller: CGFloat, limit: CGFloat) -> CGFloat {
        min(max((larger - smaller) / 2, 0), max(limit, 0))
    }

    /// How far the column of controls is moved sideways, in points, so that its buttons stand in
    /// the middle of the space between the picture's edge and the screen's edge (the maintainer's
    /// decision of 2026-12-30, of every iPad view: "i want the buttons centered in the column they
    /// are in beside the frame. frame locations are fine", then the same of every iPhone Duo
    /// view). The picture stays where it is.
    ///
    /// A picture centered in its area and then moved toward the controls by `pictureShift` has
    /// its edge `(areaWidth - pictureWidth) / 2 - pictureShift` from the column; one at the
    /// area's leading edge, `areaWidth - pictureWidth - pictureShift`. The column moves by half
    /// of that toward the picture, or away from it where the picture reaches into the column's
    /// own margin.
    ///
    /// - Parameters:
    ///   - areaWidth: The width of the space beside the column, in points.
    ///   - pictureWidth: The picture's width, in points.
    ///   - pictureShift: How far the picture is moved toward the controls, in points.
    ///   - pictureIsLeading: Whether the picture is at the area's leading edge (an iPhone Duo)
    ///     rather than centered in it (an iPad).
    /// - Returns: The move in whole points: positive toward the picture, negative away from it;
    ///   zero before the picture is measured.
    static func columnControlsShift(
        areaWidth: CGFloat, pictureWidth: CGFloat, pictureShift: CGFloat, pictureIsLeading: Bool
    ) -> CGFloat {
        guard areaWidth > 0, pictureWidth > 0 else { return 0 }
        let free = max(areaWidth - pictureWidth, 0)
        return (((pictureIsLeading ? free : free / 2) - pictureShift) / 2).rounded()
    }

    /// How much of a picture beside the column of controls its aids and pills keep clear of while
    /// Q's panel lies over it: from the panel's leading edge to the picture's trailing edge. The
    /// panel can end before the picture does, and what is left there is too narrow for an aid, so
    /// the width the panel covers alone was too little (on an iPad mini the histogram lay 5 points
    /// under the panel; iOS 27.2 Simulator).
    ///
    /// - Parameters:
    ///   - picture: The picture's frame, in points.
    ///   - panel: The panel's frame, in the same space.
    ///   - isRightToLeft: Whether the layout runs right to left, so the panel is at the left.
    /// - Returns: The width in points, at most the picture's; zero where the panel doesn't reach
    ///   the picture.
    static func panelInset(picture: CGRect, panel: CGRect, isRightToLeft: Bool) -> CGFloat {
        let covered = picture.intersection(panel)
        guard !covered.isNull, covered.width > 0, covered.height > 0 else { return 0 }
        return isRightToLeft ? covered.maxX - picture.minX : picture.maxX - covered.minX
    }

    /// The largest size a picture beside the column of controls may have, in points: a photo's
    /// area as large as the space allows, or all the space less the room for a video's rows.
    ///
    /// - Parameters:
    ///   - area: The space beside the column, in points.
    ///   - photoRatio: A photo's shape as the space lies, width to height.
    ///   - room: The room kept above a video's picture, and the same under it, in points.
    ///   - takesWholeSpace: Whether the video has all the space
    ///     (``columnVideoTakesWholeSpace(area:photoRatio:videoRatio:room:)``).
    /// - Returns: The size, without a limit before the space is measured.
    static func columnPictureLimit(area: CGSize, photoRatio: CGFloat, room: CGFloat, takesWholeSpace: Bool) -> CGSize {
        guard area.width > 0, area.height > 0, photoRatio > 0 else {
            return CGSize(width: CGFloat.infinity, height: .infinity)
        }
        if takesWholeSpace { return CGSize(width: area.width, height: max(area.height - 2 * max(room, 0), 0)) }
        let height = min(area.height, area.width / photoRatio)
        return CGSize(width: height * photoRatio, height: height)
    }

    /// Whether a measured frame of the picture differs from the last one by more than a rounding
    /// error. The picture's height decides how far it is moved, and moving it changes the last
    /// digits of the next measurement: on an 11-inch iPad held sideways, with the controls
    /// hidden in Photo, the height went back and forth between 781.9999999999998 and
    /// 781.9999999999999 points without end, and the app hung (seen in the Simulator).
    ///
    /// - Parameters:
    ///   - frame: The frame measured now, in points.
    ///   - last: The frame that is in use, in points.
    /// - Returns: Whether an edge or a side differs by at least a hundredth of a point, far less
    ///   than a pixel.
    static func isNewFrame(_ frame: CGRect, after last: CGRect) -> Bool {
        let differences = [
            frame.minX - last.minX, frame.minY - last.minY, frame.width - last.width, frame.height - last.height,
        ]
        return differences.contains { abs($0) >= 0.01 }
    }

    /// How many of the status's rows lie above a wide video's picture, counted from the first: as
    /// many as the space holds with the gap between them and to the picture, and a margin left
    /// free at the space's far edge, so that no row is squeezed in (the maintainer's request of
    /// 2026-12-30: "have some breathing room"). A row not measured yet counts as fitting where
    /// there is any room beyond the gap and the margin, so it is tried there first.
    ///
    /// - Parameters:
    ///   - heights: The rows' measured heights from the top, in points.
    ///   - space: The space above the picture, in points.
    ///   - gap: The gap between rows, and from the last row to the picture, in points.
    ///   - margin: The space left free above the first row, in points.
    /// - Returns: The number of rows above the picture, from zero to `heights.count`.
    static func rowsAbovePicture(heights: [CGFloat], space: CGFloat, gap: CGFloat, margin: CGFloat) -> Int {
        guard space > 0 else { return 0 }
        var used = margin
        var count = 0
        for height in heights {
            used += height + gap
            guard used <= space else { break }
            count += 1
        }
        return count
    }

    /// The gap between the picture and a part of the status that lies beside it, in points: the
    /// usual margin, or in a tighter space half of what the part leaves, so that it has as much
    /// room toward the picture as toward the screen's edge and isn't pressed against either (the
    /// maintainer's request of 2026-12-30: "have some breathing room").
    ///
    /// - Parameters:
    ///   - height: The part's measured height, in points.
    ///   - space: The space beside the picture, in points.
    ///   - largest: The usual margin, in points.
    /// - Returns: The gap, from zero to `largest`.
    static func gapOutsidePicture(height: CGFloat, space: CGFloat, largest: CGFloat) -> CGFloat {
        min(max((space - height) / 2, 0), largest)
    }

    /// How far the lens row is lifted on a wide video's picture, in points, so that its buttons
    /// are as far above the picture's end as the buttons beside the shutter (Last Photo and Q) are
    /// below it, and the two rows look balanced around that edge (the maintainer's decision of
    /// 2026-12-29: "match the spacing from the edge of the frame as the record button row").
    ///
    /// - Parameters:
    ///   - pictureHeight: The picture's height, from the top of the space, in points.
    ///   - spaceHeight: The height of the camera's space, in points.
    ///   - shutterRowHeight: The shutter row's height, in points.
    ///   - shutterRowDrop: How far the shutter row is moved below the foot of the space, in points
    ///     (``shutterRowDrop(least:above:below:shares:reach:)``).
    ///   - sideButton: The height of the buttons beside the shutter, in points.
    ///   - lensRowInset: The space the lens row already has under its buttons, in points.
    ///   - smallestGap: The least the lens buttons keep from the picture's end, in points: what
    ///     every control on the picture keeps from its edges, so the red frame of a recording, drawn
    ///     inside that edge, has clear picture between itself and the buttons (the maintainer's
    ///     decision of 2026-12-29: "a little breathing room from tally border").
    /// - Returns: The lift; zero where the lens row's own space is already as much or more.
    static func lensRowLift(
        pictureHeight: CGFloat, spaceHeight: CGFloat, shutterRowHeight: CGFloat, shutterRowDrop: CGFloat, sideButton: CGFloat,
        lensRowInset: CGFloat, smallestGap: CGFloat
    ) -> CGFloat {
        // How far under the picture's end the shutter row starts.
        let under = max(spaceHeight + shutterRowDrop - shutterRowHeight - pictureHeight, 0)
        let sideButtonGap = under + (shutterRowHeight - sideButton) / 2
        return max(max(sideButtonGap, smallestGap) - (lensRowInset - under), 0)
    }

    /// How far the rows at the foot of the camera's space reach up over the picture, in points: the
    /// lens row, which lies above the shutter row. What is drawn on the picture's lower edge stops
    /// above it. The shutter row itself is never on the picture.
    ///
    /// - Parameters:
    ///   - pictureHeight: The picture's height, from the top of the space, in points.
    ///   - spaceHeight: The height of the camera's space, in points, with how far the shutter row is
    ///     moved below it (``shutterRowDrop(least:above:below:shares:reach:)``).
    ///   - rowsHeight: The height of the rows above the shutter row, in points.
    ///   - shutterRowHeight: The shutter row's height, in points.
    /// - Returns: The height of the picture under the rows, in points; zero where the picture ends
    ///   above them.
    static func rowsOverPicture(pictureHeight: CGFloat, spaceHeight: CGFloat, rowsHeight: CGFloat, shutterRowHeight: CGFloat) -> CGFloat {
        max(pictureHeight - (spaceHeight - shutterRowHeight - rowsHeight), 0)
    }

    /// A video's long side divided by its short side, as a length in the layout.
    ///
    /// - Parameter dimensions: The video's size, or `nil` when it isn't known.
    /// - Returns: The ratio, or `nil` for an unknown size or one without an area.
    static func longToShortRatio(_ dimensions: PhotoDimensions?) -> CGFloat? {
        longToShort(dimensions).map { CGFloat($0) }
    }

    /// A size's longer side divided by its shorter one.
    ///
    /// - Parameter dimensions: The size, in pixels.
    /// - Returns: The ratio, or `nil` for no size or one without an area.
    private static func longToShort(_ dimensions: PhotoDimensions?) -> Double? {
        guard let dimensions, dimensions.width > 0, dimensions.height > 0 else { return nil }
        return Double(max(dimensions.width, dimensions.height)) / Double(min(dimensions.width, dimensions.height))
    }
}
