import SwiftUI

/// How the camera screen arranges the picture and its controls (issue #68, "Point budget",
/// "Landscape", "iPad").
///
/// The rule depends only on the space and the text size, so it covers iPhone and iPad in every
/// orientation and window size:
/// - at accessibility text sizes, every window scrolls the bands with a shorter picture
///   (``scrolling``), because only that layout has room for the enlarged manual controls list:
///   the column has no room for it, and offered only the Manual Tools button there;
/// - otherwise, a space taller than wide, on a phone-sized screen, stacks the rows: status line,
///   picture, lens row, drive strip and shutter row (``stacked``);
/// - a space wider than tall, or a full-size iPad window, puts the picture beside a control
///   column on the trailing edge with the shutter centered (``column``).
///
/// The iPhone keeps its interface in portrait, so it uses ``stacked`` in both orientations and
/// turns icons and text upright instead (``UprightUnit``); it meets ``column`` only while a
/// rotated sheet is open over the camera. A window that is regular in both size classes rotates
/// for real, as on iPad: the unfolded inner display of a foldable iPhone (iPhone Duo) is such a
/// window, and the system turns it with the device whatever the app asks, so it uses ``column``
/// (``scrolling`` at accessibility sizes) and nothing turns upright
/// (``isRegularSize(horizontal:vertical:)``). The Duo's outer display is a compact-width iPhone
/// window and stays portrait.
enum CameraLayout: Equatable {
    /// Bands above and below the picture: an iPhone in portrait.
    case stacked

    /// The stacked bands in a scrolling column with a shorter picture, at accessibility text
    /// sizes in every window, so no control is clipped and every manual control is in the
    /// enlarged list (AGENTS.md, "Larger Text").
    case scrolling

    /// The picture beside a trailing control column: iPad, and any window wider than tall.
    case column

    /// The photo's long side divided by its short side. The `.photo` session preset delivers
    /// 4:3 photos, and the viewfinder shows the whole frame (`resizeAspect`), never cropped.
    static var photoAspectRatio: CGFloat { 4.0 / 3.0 }

    /// The status line's height, in points (``NopeSize/statusRow``; issue #68, "Point budget").
    static var topBarHeight: CGFloat { NopeSize.statusRow }

    /// The shutter row's smallest height, in points (``NopeSize/shutterRowMin``; issue #68,
    /// "Point budget").
    static var shutterRowHeight: CGFloat { NopeSize.shutterRowMin }

    /// The picture's height in the scrolling layout, in points (``NopeSize/scrollingPicture``):
    /// enough to frame a shot while the enlarged controls take the rest of the screen.
    static var scrollingPictureHeight: CGFloat { NopeSize.scrollingPicture }

    /// Chooses the arrangement.
    ///
    /// - Parameters:
    ///   - size: The space the camera screen has, inside the safe area.
    ///   - isAccessibilitySize: Whether the text size is one of the accessibility sizes.
    ///   - isRegularSize: Whether both size classes are regular, as in a full-size iPad window.
    ///   - hasSideStrip: Whether the controls stand in a strip beside the safe area
    ///     (``hasSideStrip(trailingInset:)``). `false` by default.
    /// - Returns: The arrangement.
    static func arrangement(
        for size: CGSize, isAccessibilitySize: Bool, isRegularSize: Bool, hasSideStrip: Bool = false
    ) -> CameraLayout {
        // At accessibility sizes every window scrolls: only the scrolling layout has room for
        // the enlarged manual controls list, so every control stays settable.
        if isAccessibilitySize { return .scrolling }
        if size.width > size.height || hasSideStrip { return .column }
        return isRegularSize ? .column : .stacked
    }

    /// Whether the controls stand in the strip the system keeps beside the safe area, with the
    /// picture beside them (the maintainer's decision of 2026-12-29): the strip is at least as
    /// wide as the shutter with 4 points on each side. On the outer display of an iPhone Duo the
    /// system's clock stands at the top of such a strip, 84 points wide in the Simulator, and the
    /// rest of it is empty; Apple's guidance puts an app's controls there ("Designing for iPhone
    /// Duo", Human Interface Guidelines). No other iPhone or iPad has a trailing inset this wide
    /// in a window taller than wide.
    ///
    /// - Parameter trailingInset: The safe area's trailing inset, in points.
    /// - Returns: `true` when the strip holds the controls.
    static func hasSideStrip(trailingInset: CGFloat) -> Bool {
        trailingInset >= sideStripWidth
    }

    /// The width of a strip of controls, in points: the shutter's 76 with 4 on each side, 84, which
    /// is the iPhone Duo's strip beside its safe area. The column of the open iPhone Duo, turned,
    /// is this wide too (the maintainer's decision of 2027-01-02), so its picture has the rest of
    /// the width: it was 120 points, as on an iPad.
    static var sideStripWidth: CGFloat { NopeSize.shutter + 2 * NopeSpace.xxs }

    /// The lower edge of the clock's area on the iPhone Duo's outer display, in points, as iOS reports it
    /// (read in the Simulator, 2026-12-29).
    static var sideStripDefaultClockBottom: CGFloat { 174 }

    /// The lower edge of the area at the top of the side strip that the system keeps for its clock, in
    /// points. The camera reads the area from the system
    /// (`GeometryProxy.reservedRegions(kind:options:layoutDirectionBehavior:)`, iOS 27.1).
    ///
    /// - Parameters:
    ///   - regions: The areas the system keeps for itself, in the whole screen's coordinates.
    ///   - width: The whole screen's width, in points: the strip's area ends there.
    /// - Returns: The edge, or `nil` while iOS lists no area there, as while the status bar is hidden.
    static func sideStripClockBottom(regions: [CGRect], width: CGFloat) -> CGFloat? {
        // Half a point for rounding: the clock's area reaches the screen's trailing edge.
        regions.filter { $0.maxX >= width - 0.5 }.map(\.maxY).max()
    }

    /// The areas the system keeps for itself over a view, in the view's coordinates: the camera, and
    /// beside it the clock and the Wi-Fi sign of a closed iPhone Duo. Also those not in use at the
    /// moment, so that the controls stay where they are while the status bar is hidden.
    ///
    /// - Parameter proxy: The view's geometry. It lists only the areas that reach into the view, so the
    ///   view covers the whole screen: inside the safe area the clock's was missing (read in the
    ///   iPhone Duo Simulator, 2026-12-29).
    /// - Returns: The areas; none before iOS 27.1, which has no such list.
    static func reservedRegions(of proxy: GeometryProxy) -> [CGRect] {
        guard #available(iOS 27.1, *) else { return [] }
        return proxy.reservedRegions(kind: .occlusion, options: .includeInactive).map(\.frame)
    }

    /// The shutter's diameter in a side strip, in points: 60, so that it has 12 points to the
    /// picture and to the screen's edge in a strip of 84, and the column's controls fit the
    /// strip's height.
    static var sideStripShutter: CGFloat { 60 }

    /// The smallest shutter of a side strip, in points: 45, the least the maintainer allows a
    /// record button (2026-12-29: "45 pix wide is min").
    static var sideStripSmallestShutter: CGFloat { 45 }

    /// The shutter's diameter in a side strip, in points: 60, or less by what the strip's
    /// controls lack in height at their least space, so that none is cut off. On the closed
    /// iPhone Duo in Video the controls above the shutter needed 136 points and had 132, and the
    /// round Manual Controls button was cut by 4 (iOS 27.2 Simulator).
    ///
    /// - Parameters:
    ///   - hasPause: Whether Pause stands in the strip.
    ///   - stripHeight: The strip's height, in points; zero before it is measured.
    ///   - upperHeight: The height of the controls above the shutter, without the spaces between
    ///     them, in points; zero before it is measured.
    ///   - upperCount: How many controls stand above the shutter.
    ///   - lensesGap: The fixed space between the lenses and Manual Controls, in points; zero without one.
    ///     Where it is more than the least space, the controls need that much more: on the closed iPhone
    ///     Duo with three lenses in Photo the round Manual Controls button was cut by 4 points.
    /// - Returns: The diameter, from 45 to 60 points; 60 before the strip is measured.
    static func sideStripShutter(
        hasPause: Bool, stripHeight: CGFloat, upperHeight: CGFloat, upperCount: Int, lensesGap: CGFloat = 0
    ) -> CGFloat {
        guard stripHeight > 0, upperHeight > 0, upperCount > 0 else { return sideStripShutter }
        // One space after every control above the shutter and after the shutter; the part under
        // it holds its own.
        let spaces = CGFloat(upperCount + 2) * sideStripLeastGap + max(lensesGap - sideStripLeastGap, 0)
        let needed = upperHeight + spaces + sideStripShutter + sideStripLowerHeight(hasPause: hasPause, gap: sideStripLeastGap)
        return min(max(sideStripShutter - max(needed - stripHeight, 0), sideStripSmallestShutter), sideStripShutter)
    }

    /// The height of the column's part under the shutter in a side strip, in points: Last Photo,
    /// the Photo and Video button and Switch Camera, and where Video has a pause, Pause above
    /// them, each `gap` apart (``sideStripGap(hasPause:stripHeight:upperHeight:upperCount:lensesGap:leastLensesGap:most:)``).
    /// It is kept in every state of a mode (ready, recording, controls hidden), so the shutter
    /// never moves there.
    ///
    /// - Parameters:
    ///   - hasPause: Whether Pause stands in the strip (`CameraModel.hasRecordingPause`).
    ///   - gap: The space between the strip's controls, in points.
    /// - Returns: 156 points without Pause at 8 points apart, 196 with it at 4.
    static func sideStripLowerHeight(hasPause: Bool, gap: CGFloat) -> CGFloat {
        let buttons = NopeSize.quick + 2 * (gap + NopeSize.minTarget)
        return hasPause ? buttons + gap + NopeSize.minTarget : buttons
    }

    /// The least space between the controls of a side strip, in points: 4, so that every control
    /// fits the strip of a closed iPhone Duo with Pause in it (the maintainer's rule of
    /// 2026-12-30 that Pause always shows where a recording can be paused).
    static var sideStripLeastGap: CGFloat { NopeSpace.xxs }

    /// The most space between the controls of a side strip, in points: 16, the widest the
    /// column's controls stand apart anywhere (``columnShutterGap(columnHeight:)``).
    static var sideStripMostGap: CGFloat { NopeSpace.m }

    /// The most space between the controls of a column arranged as a side strip's where it has
    /// more height than a strip, in points: 60, on the open iPhone Duo, turned, so that its
    /// controls fill the column's height evenly and none stands apart from the others. Measured
    /// there in the Simulator (iOS 27.2) with a cap of 40: 407 points for 7 spaces in Photo (58.1
    /// each) and 367 for 8 in Video with Pause (45.9 each, in 16:9 and in open gate).
    static var tallStripMostGap: CGFloat { 60 }

    /// The space between the controls of a side strip, and under the last one, in points: the
    /// strip's free height shared evenly between them, so that no two controls touch where
    /// others have room (the maintainer's request of 2026-12-30: "give them proportional space
    /// between them so they have breathing room"). Every button keeps its 44 point touch area.
    ///
    /// The controls counted are those of the ready camera, in every state: Settings, the lenses,
    /// Manual Controls and Q above the shutter (`upperHeight`, `upperCount`), the shutter, Pause
    /// where Video has one, Last Photo, the Photo and Video button and Switch Camera. So the
    /// space is the same while recording and with the controls hidden, and the shutter stays.
    ///
    /// - Parameters:
    ///   - hasPause: Whether Pause stands in the strip (`CameraModel.hasRecordingPause`).
    ///   - stripHeight: The strip's height under the system's clock, in points; zero before it
    ///     is measured.
    ///   - upperHeight: The heights of the controls above the shutter together, without the
    ///     space between them, in points; zero before they are measured.
    ///   - upperCount: How many controls stand above the shutter.
    ///   - lensesGap: The fixed space between the lenses and Manual Controls, in points, where it
    ///     takes no share of the free height, so that the others are even: in a taller column.
    ///     Zero where it counts as one of the shared spaces, as in a strip.
    ///   - leastLensesGap: The same space in a strip, in points: it counts as one of the shared spaces
    ///     while an even share is at least as much, and is taken off first where a share would be less.
    ///   - most: The most space, in points: 16, or ``tallStripMostGap`` in a taller column.
    /// - Returns: The space, between 4 points and `most`; before the strip is measured, 4 with
    ///   Pause and 8 without.
    static func sideStripGap(
        hasPause: Bool, stripHeight: CGFloat, upperHeight: CGFloat, upperCount: Int, lensesGap: CGFloat = 0,
        leastLensesGap: CGFloat = 0, most: CGFloat = sideStripMostGap
    ) -> CGFloat {
        guard stripHeight > 0, upperHeight > 0, upperCount > 0 else {
            return hasPause ? sideStripLeastGap : NopeSpace.xs
        }
        let lower = sideStripLowerHeight(hasPause: hasPause, gap: 0)
        // One space after every control: between them, and under the last; the lenses' own is
        // taken off first where it is fixed.
        let count = CGFloat(upperCount + 4 + (hasPause ? 1 : 0) - (lensesGap > 0 ? 1 : 0))
        let free = stripHeight - upperHeight - lensesGap - sideStripShutter - lower
        let share = free / count < leastLensesGap ? (free - leastLensesGap) / (count - 1) : free / count
        return min(max(share, sideStripLeastGap), max(most, sideStripLeastGap))
    }

    /// Whether a window is regular in both size classes: a full-size iPad window, or the
    /// unfolded inner display of a foldable iPhone. Such a window rotates with the device, so
    /// the camera uses ``column`` beside the picture and turns nothing upright by itself.
    ///
    /// - Parameters:
    ///   - horizontal: The horizontal size class.
    ///   - vertical: The vertical size class.
    /// - Returns: `true` when both are regular.
    static func isRegularSize(horizontal: UserInterfaceSizeClass?, vertical: UserInterfaceSizeClass?) -> Bool {
        horizontal == .regular && vertical == .regular
    }

    /// Whether the lens row and drive strip must overlay the bottom of the picture, on a dark
    /// backing, because the whole 4:3 picture and the rows don't fit one above the other, as on
    /// a 4.7-inch iPhone or the outer display of an iPhone Duo (issue #68, "Point budget").
    ///
    /// - Parameters:
    ///   - space: The space between the status line and the shutter row.
    ///   - bandsHeight: The height of the lens row and drive strip together.
    /// - Returns: `true` when the bands overlay the picture.
    static func bandsOverlayPicture(in space: CGSize, bandsHeight: CGFloat) -> Bool {
        space.height < pictureHeight(forWidth: space.width) + bandsHeight
    }

    /// How far the lens row and drive strip reach up over the picture when they overlay it, in
    /// points; zero when they are below it. The picture is as wide as the space, or shorter
    /// when the space is too short for the whole picture, and the rows sit at the space's
    /// bottom.
    ///
    /// - Parameters:
    ///   - space: The space between the status line and the shutter row.
    ///   - bandsHeight: The height of the lens row and drive strip together.
    /// - Returns: The height of the picture under the rows, in points.
    static func rowsOverPicture(in space: CGSize, bandsHeight: CGFloat) -> CGFloat {
        guard bandsOverlayPicture(in: space, bandsHeight: bandsHeight) else { return 0 }
        let picture = min(pictureHeight(forWidth: space.width), space.height)
        return max(picture - (space.height - bandsHeight), 0)
    }

    /// The space above and below the lens row's controls, in points: half of what the 56-point
    /// row (``NopeSize/lensRow``) leaves around a 44-point control (``NopeSize/minTarget``), so
    /// 6 points between the picture's lower edge and the lens row, and between the lens row and
    /// the drive strip, as in the design (docs/design/screens/camera-auto: picture to 639, lens
    /// group 645 to 689, strip from 695). The row grows rather than lose this gap when its
    /// controls are taller, as with larger text. A screen with spare height adds to both
    /// (``lensRowTopGap(spareHeight:)``, ``rowGap(spareHeight:)``).
    static var lensRowInset: CGFloat {
        (NopeSize.lensRow - NopeSize.minTarget) / 2
    }

    /// The height left in the stacked layout once the status line, the whole 4:3 picture, the
    /// lens row, the drive strip and the shutter row at its smallest have their place, in points
    /// (docs/design/finish-1.0.md, 1.2, "Spare height"); zero when the rows overlay the picture
    /// (``bandsOverlayPicture(in:bandsHeight:)``) or nothing is left.
    ///
    /// `bandsHeight` must be the rows' own height, without the gap ``rowGap(spareHeight:)``
    /// puts between them and the space ``lensRowTopGap(spareHeight:)`` puts above them, or they
    /// would feed back into the height they are worked out from.
    ///
    /// - Parameters:
    ///   - space: The space between the status line and the shutter row at its smallest.
    ///   - bandsHeight: The height of the lens row and drive strip together, without the gap.
    /// - Returns: The spare height, in points.
    static func spareHeight(in space: CGSize, bandsHeight: CGFloat) -> CGFloat {
        guard !bandsOverlayPicture(in: space, bandsHeight: bandsHeight) else { return 0 }
        return max(space.height - pictureHeight(forWidth: space.width) - bandsHeight, 0)
    }

    /// The smallest gap between the lens row and the drive strip, in points: what the lens row's
    /// own 6 points below its controls (``lensRowInset``) lack of the 8 points between two
    /// targets (``NopeSize/targetGap``), so 2 points.
    static var minimumRowGap: CGFloat {
        max(NopeSize.targetGap - lensRowInset, 0)
    }

    /// The largest gap between the lens row and the drive strip, and the most the spare height
    /// adds above the lens row, in points (``NopeSpace/l``, docs/design/finish-1.0.md, 1.2).
    static var maximumRowGap: CGFloat { NopeSpace.l }

    /// The gap the spare height adds between the lens row and the drive strip, in points: a
    /// quarter of it, as much as it adds above the lens row
    /// (``lensRowTopGap(spareHeight:)``) and as each half of the rest adds above and under the
    /// shutter, so the picture, the lens controls, the drive strip, the shutter and the screen's
    /// edge stand evenly apart (the maintainer's decisions of 2026-12-30: "even out the space
    /// above and below the controls to be proportional as possible", then of the button rows
    /// upright and the columns sideways, "keep the spacing around the button columns
    /// proportional"). Before, the picture's end, the lens controls, the strip, the shutter and
    /// the screen's edge stood 12, 14, 13 and 29 points apart on a 402 x 874 point iPhone and
    /// 20, 22, 20 and 37 on a 440 x 956 point one (iOS 27.2 Simulator).
    ///
    /// The first 2 points of the spare height (``minimumRowGap``) still go here, which bring the
    /// lens controls 8 points from the drive strip's targets. Rounded down to a whole point, and
    /// never more than 24 points (``maximumRowGap``). The picture keeps its size.
    ///
    /// - Parameter spareHeight: The spare height (``spareHeight(in:bandsHeight:)``), in points.
    /// - Returns: The gap, in whole points; zero when there is no spare height.
    static func rowGap(spareHeight: CGFloat) -> CGFloat {
        guard spareHeight > 0 else { return 0 }
        let first = min(spareHeight, minimumRowGap)
        return min(max(first, spareHeight / 4).rounded(.down), maximumRowGap)
    }

    /// The space the spare height adds between the picture and the lens row, in points, on top of
    /// the row's own 6 points (``lensRowInset``): a quarter of it, as much as the gap under the
    /// lens row gets (``rowGap(spareHeight:)``), on every screen with spare height (the
    /// maintainer's decisions of 2026-12-30; before, only from 24 spare points, the maintainer's
    /// decision of 2026-12-28). Rounded down to a whole point, and never more than 24 points
    /// (``maximumRowGap``). The picture keeps its size.
    ///
    /// - Parameter spareHeight: The spare height (``spareHeight(in:bandsHeight:)``), in points.
    /// - Returns: The added space, in whole points; zero without spare height.
    static func lensRowTopGap(spareHeight: CGFloat) -> CGFloat {
        guard spareHeight > 0 else { return 0 }
        return min((spareHeight / 4).rounded(.down), maximumRowGap)
    }

    /// How far the lens row's controls move up, toward the picture, so they stay 8 points from
    /// the drive strip's targets when the spare height gives less than 2 points of gap
    /// (``minimumRowGap``), in points: the 2 points on a screen where the rows overlay the
    /// picture (a 4.7 or 5.4-inch iPhone). The rows take no more height than before, so the
    /// picture is covered no further; the controls are then 4 points below the rows' top edge.
    ///
    /// - Parameter rowGap: The gap from ``rowGap(spareHeight:)``, in points.
    /// - Returns: The points taken from above the lens row's controls, from 0 to 2.
    static func lensRowLift(rowGap: CGFloat) -> CGFloat {
        max(minimumRowGap - rowGap, 0)
    }

    /// The space the shutter row's contents move down by, in points, so the shutter stays 8
    /// points (``NopeSize/targetGap``) below the drive strip's targets when the row is too short
    /// to center the shutter with 8 points above it: 4 points in a row at its smallest, 88
    /// points (``NopeSize/shutterRowMin``), which leaves the shutter 8 points below the strip
    /// and 4 above the safe area's lower edge. Zero once the row is 92 points or taller.
    ///
    /// - Parameter shutterRowHeight: The shutter row's height, in points.
    /// - Returns: The space added above the row's contents, in points.
    static func shutterRowTopPadding(shutterRowHeight: CGFloat) -> CGFloat {
        let roomAbove = NopeSize.targetGap - (shutterRowHeight - NopeSize.shutter) / 2
        return min(max(2 * roomAbove, 0), shutterRowHeight - NopeSize.shutter)
    }

    /// The smallest height of the column layout at which Q, the shutter and Last Photo get 16
    /// points around the shutter instead of 8, in points (docs/design/finish-1.0.md, 1.4): 644,
    /// the height at which the controls above the shutter (``columnUpperControlsHeight``) still
    /// fit with 16. A full-screen iPad window is taller in both orientations and keeps 16; a
    /// shorter window, such as the iPhone Duo's inner display held like a book (635 points inside
    /// the safe area, iOS 27.2 Simulator), has 8, or Manual Controls would be cut off.
    static var roomyColumnMinHeight: CGFloat {
        2 * (columnUpperControlsHeight + NopeSpace.m) + NopeSize.shutter + 2 * NopeSpace.m
    }

    /// The height of the controls above the shutter in the column layout at the default text size
    /// with two lenses, in points: Settings, the two lenses, Manual Controls and Q, 8 points
    /// (``NopeSpace/xs``) apart, so 252.
    static var columnUpperControlsHeight: CGFloat {
        NopeSize.iconButton + 3 * NopeSize.minTarget + NopeSize.quick + 3 * NopeSpace.xs
    }

    /// The height the column layout has above the shutter for its controls, in points: half of
    /// what the shutter and the column's 16-point padding leave, without the gap at the shutter
    /// (``columnShutterGap(columnHeight:)``).
    ///
    /// - Parameter columnHeight: The column's height, in points.
    /// - Returns: The height, in points, never negative.
    static func columnUpperRoom(columnHeight: CGFloat) -> CGFloat {
        let half = (columnHeight - 2 * NopeSpace.m - NopeSize.shutter) / 2
        return max(half - columnShutterGap(columnHeight: columnHeight), 0)
    }

    /// The height of the controls under the shutter in the column layout, in points: Last Photo, the
    /// Photo and Video button and Switch Camera, 8 points (``NopeSpace/xs``) apart, and Pause above
    /// them where Video has one: 156, or 208 with Pause.
    ///
    /// - Parameter hasPause: Whether Pause stands in the column (`CameraModel.hasRecordingPause`).
    static func columnLowerControlsHeight(hasPause: Bool) -> CGFloat {
        let buttons = NopeSize.thumbnail + 2 * (NopeSpace.xs + NopeSize.iconButton)
        return hasPause ? buttons + NopeSpace.xs + NopeSize.iconButton : buttons
    }

    /// The least height of the column's part above the shutter, in points, where half the column is
    /// too low for its controls, as in a low iPad window: in one of 834 × 619 points the lenses and
    /// Manual Controls had 125.5 points of the 140 they need, and Manual Controls was cut off
    /// (iPadOS 27.2 Simulator). What the controls under the shutter need stays theirs.
    ///
    /// - Parameters:
    ///   - columnHeight: The column's height, in points.
    ///   - lensesHeight: The height of the lenses and Manual Controls, in points; 0 before it is
    ///     measured.
    ///   - hasPause: Whether Pause stands in the column.
    /// - Returns: The height, or `nil` where the two halves are equal: the controls fit, or the
    ///   part under the shutter has nothing to give.
    static func columnUpperHeight(columnHeight: CGFloat, lensesHeight: CGFloat, hasPause: Bool) -> CGFloat? {
        let half = columnUpperRoom(columnHeight: columnHeight)
        let needed = NopeSize.iconButton + lensesHeight + NopeSize.quick + 2 * NopeSpace.xs
        let most = 2 * half - columnLowerControlsHeight(hasPause: hasPause)
        let height = min(needed, most)
        return lensesHeight > 0 && height > half ? height : nil
    }

    /// Whether the column holds every control at its usual size at the default text size: 532 points
    /// with two lenses, and 584 with Pause. In a lower iPad window Manual Controls was cut off, by a
    /// third at 590 points in Video and by half at 530 in Photo (iPadOS 27.2 Simulator), so the
    /// controls there stand as in a side strip: closer together, with a smaller Q and shutter.
    ///
    /// It counts the lenses and doesn't measure them, because their measured height depends on the
    /// answer.
    ///
    /// - Parameters:
    ///   - columnHeight: The column's height, in points.
    ///   - lensCount: How many lens buttons the column shows.
    ///   - hasPause: Whether Pause stands in the column (`CameraModel.hasRecordingPause`).
    static func columnHoldsControls(columnHeight: CGFloat, lensCount: Int, hasPause: Bool) -> Bool {
        let lenses = lensCount > 0 ? CGFloat(lensCount) * NopeSize.minTarget + NopeSpace.xs : 0
        let upper = NopeSize.iconButton + lenses + NopeSize.minTarget + NopeSize.quick + 2 * NopeSpace.xs
        let shutter = NopeSize.shutter + 2 * columnShutterGap(columnHeight: columnHeight)
        // A roomy column is taller than this in any case, so its wider gap never decides.
        return columnHeight >= 2 * NopeSpace.m + upper + shutter + columnLowerControlsHeight(hasPause: hasPause)
    }

    /// The gap above and below the shutter in the column layout, in points (issue #116;
    /// docs/design/finish-1.0.md, 1.4): 16 (``NopeSpace/m``) when the column is at least
    /// ``roomyColumnMinHeight`` tall, otherwise 8 (``NopeSpace/xs``). The column sits beside the
    /// picture, so the gap costs the picture nothing.
    ///
    /// - Parameter columnHeight: The column's height, in points: the window's, inside the safe
    ///   area.
    /// - Returns: The gap, in points.
    static func columnShutterGap(columnHeight: CGFloat) -> CGFloat {
        columnHeight >= roomyColumnMinHeight ? NopeSpace.m : NopeSpace.xs
    }

    /// The height of the whole portrait 4:3 picture at a width.
    ///
    /// - Parameter width: The picture's width, in points.
    /// - Returns: The height, in points.
    static func pictureHeight(forWidth width: CGFloat) -> CGFloat {
        width * photoAspectRatio
    }

    /// The picture's width divided by its height in a space: portrait (3:4) when the space is
    /// taller than wide, otherwise landscape (4:3), because the preview turns with the
    /// interface.
    ///
    /// - Parameter size: The window's size.
    static func pictureAspectRatio(in size: CGSize) -> CGFloat {
        size.height > size.width ? 1 / photoAspectRatio : photoAspectRatio
    }

    /// Where the Last Photo viewer puts Close so that its frame is Last Photo's frame on the
    /// camera, to the point (issue #143; docs/design/release-1.1.md, section 17): opening the
    /// viewer and closing it are one tap in one place.
    ///
    /// Last Photo's frame is the one the camera laid out (``LastPhotoFrameHolder``), so this follows the
    /// camera's own rules for the shutter row and the column in every window, text size and
    /// direction, with nothing worked out twice:
    /// - ``stacked``: the viewer's row of actions takes the height that centers it on Last Photo,
    ///   from Last Photo's middle to the bottom of the safe area and the same again above it, as
    ///   the camera's shutter row centers Last Photo in itself; Close is as far from the leading
    ///   edge as Last Photo. The camera's row reaches into the Home indicator's inset, so where
    ///   Last Photo leaves less than half a shutter row above the safe area's bottom, this row
    ///   reaches into the inset too, by what is missing and at most the whole inset.
    /// - ``column``: the viewer's column is as wide as the camera's, centered on Last Photo, and
    ///   Close is as far from the top as Last Photo, below the column's other actions.
    /// - ``scrolling``: full-width rows on both screens; the rule doesn't apply (`nil`).
    ///
    /// Where the camera's controls stand in the strip beside the safe area
    /// (``hasSideStrip(trailingInset:)``: the iPhone Duo closed, and open like a book), Last Photo
    /// is in that strip, outside the viewer's frame. Close then stands alone in the strip, on Last
    /// Photo's frame (``ViewerClosePlacement/strip(top:edgeInset:)``), and the viewer's row or
    /// column keeps its own places without Close: the strip, 84 points wide under the system's
    /// clock on that display, has no room for the facts and the named actions.
    ///
    /// - Parameters:
    ///   - lastPhoto: Last Photo's frame on the camera, in the window's coordinates.
    ///   - container: The viewer's frame inside the safe area, in the window's coordinates.
    ///   - layout: The viewer's arrangement.
    ///   - bottomInset: The safe area's inset below the viewer, in points.
    ///   - trailingInset: The safe area's inset beside the viewer's trailing edge, in points. 0 by
    ///     default.
    ///   - isRightToLeft: Whether the layout runs right to left, where leading is the right edge.
    /// - Returns: Close's place, or `nil` when the rule doesn't apply or the frame doesn't fit the
    ///   arrangement (a frame from another window size, measured before the camera laid itself
    ///   out again); the viewer then keeps its own places.
    static func viewerClosePlacement(
        lastPhoto: CGRect, in container: CGRect, bottomInset: CGFloat, trailingInset: CGFloat = 0, layout: CameraLayout,
        isRightToLeft: Bool
    ) -> ViewerClosePlacement? {
        // Half a point of slack for the frames' rounding to pixels.
        let slack: CGFloat = 0.5
        if layout != .scrolling, hasSideStrip(trailingInset: trailingInset), !lastPhoto.isEmpty, container.width > 0, container.height > 0 {
            // The strip beside the safe area, down to the screen's lower edge, as the camera's.
            let strip = CGRect(
                x: isRightToLeft ? container.minX - trailingInset : container.maxX, y: container.minY, width: trailingInset,
                height: container.height + max(bottomInset, 0))
            if strip.insetBy(dx: -slack, dy: -slack).contains(lastPhoto) {
                let edgeInset = isRightToLeft ? lastPhoto.minX - strip.minX : strip.maxX - lastPhoto.maxX
                return .strip(top: lastPhoto.minY - container.minY, edgeInset: max(edgeInset, 0))
            }
        }
        // Only the stacked rows reach into the inset below.
        var space = container
        if layout == .stacked { space.size.height += max(bottomInset, 0) }
        guard !lastPhoto.isEmpty, container.width > 0, container.height > 0,
            space.insetBy(dx: -slack, dy: -slack).contains(lastPhoto)
        else { return nil }
        switch layout {
        case .scrolling:
            return nil
        case .stacked:
            let leading = isRightToLeft ? container.maxX - lastPhoto.maxX : lastPhoto.minX - container.minX
            let below = container.maxY - lastPhoto.midY
            let reach = min(max(NopeSize.shutterRowMin / 2 - below, 0), max(bottomInset, 0))
            let rowHeight = 2 * (below + reach)
            guard leading <= container.width / 2, lastPhoto.midY > container.midY, rowHeight >= lastPhoto.height else { return nil }
            return .stacked(leadingInset: max(leading, 0), rowHeight: rowHeight, reach: reach)
        case .column:
            let width = 2 * (isRightToLeft ? lastPhoto.midX - container.minX : container.maxX - lastPhoto.midX)
            guard width >= lastPhoto.width, width <= container.width / 2 else { return nil }
            return .column(width: width, closeTop: lastPhoto.minY - container.minY)
        }
    }
}

/// Where the Last Photo viewer puts Close (``CameraLayout/viewerClosePlacement(lastPhoto:in:bottomInset:trailingInset:layout:isRightToLeft:)``).
enum ViewerClosePlacement: Equatable {
    /// The stacked row: Close this far from the leading edge, in a row this tall, centered on
    /// Close, whose lower edge is this far (`reach`) below the safe area. In points.
    case stacked(leadingInset: CGFloat, rowHeight: CGFloat, reach: CGFloat)

    /// The trailing column: this wide, with Close's top edge this far below the top of the safe
    /// area. In points.
    case column(width: CGFloat, closeTop: CGFloat)

    /// The strip beside the safe area (``CameraLayout/hasSideStrip(trailingInset:)``): Close alone,
    /// its top edge this far (`top`) below the top of the safe area and its outer edge this far
    /// (`edgeInset`) from the screen's trailing edge. In points.
    case strip(top: CGFloat, edgeInset: CGFloat)
}

/// Last Photo's frame on the camera, in the window's coordinates, for the viewer's Close
/// (``CameraLayout/viewerClosePlacement(lastPhoto:in:bottomInset:trailingInset:layout:isRightToLeft:)``). ``ThumbnailSlot``
/// sets it; only the viewer reads it.
///
/// An object, not a preference or view state, so a new frame redraws the viewer and nothing
/// else: the camera isn't laid out again for it.
@MainActor
@Observable
final class LastPhotoFrameHolder {
    /// The frame, or `nil` before the camera has laid out Last Photo.
    var frame: CGRect?

    /// Creates a holder with no frame.
    init() {}
}

/// Lays out three views in a row with the middle one centered on the row, the first at the
/// leading edge and the last at the trailing edge: the lens row, whose lens group sits on the
/// same center line as the shutter (docs/design/BUILD-SPEC.md, 3.1). When a side is too wide to
/// leave the middle centered, the middle moves toward the other side just enough to keep the
/// spacing; it never overlaps a side. Right to left, the row mirrors.
struct CenteredRowLayout: Layout {
    /// The smallest space between neighbors, in points.
    let spacing: CGFloat

    /// Creates the layout.
    ///
    /// - Parameter spacing: The smallest space between neighbors, in points.
    init(spacing: CGFloat) {
        self.spacing = spacing
    }

    /// The row's size: the proposed width, or the three widths and spacing when none is
    /// proposed; the tallest view's height.
    ///
    /// - Parameters:
    ///   - proposal: The proposed size.
    ///   - subviews: The three views.
    ///   - cache: Unused.
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        let natural = sizes.map(\.width).reduce(0, +) + spacing * CGFloat(max(sizes.count - 1, 0))
        return CGSize(width: proposal.width ?? natural, height: sizes.map(\.height).max() ?? 0)
    }

    /// Places the views.
    ///
    /// - Parameters:
    ///   - bounds: The row's frame.
    ///   - proposal: The proposed size.
    ///   - subviews: The three views.
    ///   - cache: Unused.
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard subviews.count == 3 else {
            for subview in subviews { subview.place(at: CGPoint(x: bounds.midX, y: bounds.midY), anchor: .center, proposal: .unspecified) }
            return
        }
        let widths = subviews.map { $0.sizeThatFits(.unspecified).width }
        let frames = Self.horizontalFrames(widths: (widths[0], widths[1], widths[2]), width: bounds.width, spacing: spacing)
        for (index, frame) in [frames.leading, frames.middle, frames.trailing].enumerated() {
            // A view with room for its natural width gets no width proposal at all: proposing
            // that width again can come back a fraction of a point short and cut its text.
            let width = frame.upperBound - frame.lowerBound
            subviews[index].place(
                at: CGPoint(x: bounds.minX + frame.lowerBound, y: bounds.midY), anchor: .leading,
                proposal: width >= widths[index] ? .unspecified : ProposedViewSize(width: width, height: nil))
        }
    }

    /// Where each of three views goes along the row, from the row's leading edge.
    ///
    /// The middle view is centered when the sides allow it, otherwise moved toward the narrower
    /// side to keep `spacing` from the wider one. When the three don't fit at all, the middle
    /// keeps its width and the sides share what is left equally.
    ///
    /// - Parameters:
    ///   - widths: The natural widths of the leading, middle and trailing views, in points.
    ///   - width: The row's width, in points.
    ///   - spacing: The smallest space between neighbors, in points.
    /// - Returns: The start and end of each view, in points from the leading edge.
    static func horizontalFrames(
        widths: (leading: CGFloat, middle: CGFloat, trailing: CGFloat), width: CGFloat, spacing: CGFloat
    ) -> (leading: ClosedRange<CGFloat>, middle: ClosedRange<CGFloat>, trailing: ClosedRange<CGFloat>) {
        let needed = widths.leading + widths.middle + widths.trailing + 2 * spacing
        guard needed <= width else {
            let side = max((width - widths.middle - 2 * spacing) / 2, 0)
            let middleStart = side + spacing
            return (0...side, middleStart...(middleStart + widths.middle), (width - side)...width)
        }
        let lowest = widths.leading + spacing
        let highest = width - widths.trailing - spacing - widths.middle
        let middleStart = min(max((width - widths.middle) / 2, lowest), highest)
        return (
            0...widths.leading, middleStart...(middleStart + widths.middle), (width - widths.trailing)...width
        )
    }
}

extension View {
    /// Reports the height this view is offered, also where its content is higher: `onGeometryChange` on
    /// the content itself reports the content's own height there. The content stays centered, as it is
    /// in a space too low for it.
    ///
    /// - Parameter action: Called with the height, in points, at first and at each change.
    func onOfferedHeightChange(_ action: @escaping (CGFloat) -> Void) -> some View {
        frame(minHeight: 0, maxHeight: .infinity)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { action($0) }
    }
}
