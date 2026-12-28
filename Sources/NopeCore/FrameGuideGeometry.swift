import Foundation

/// A rectangle on an area in unit coordinates: x and width from 0 to 1 of the area's width, y and
/// height from 0 (top) to 1 of its height. An interface scales it to the size it draws the area at.
///
/// Stability: stable since 1.3.
public struct GuideRectangle: Equatable, Sendable {
    /// The left edge, 0 to 1.
    public let x: Double

    /// The top edge, 0 to 1.
    public let y: Double

    /// The width, 0 to 1.
    public let width: Double

    /// The height, 0 to 1.
    public let height: Double

    /// Creates a rectangle.
    ///
    /// - Parameters:
    ///   - x: The left edge.
    ///   - y: The top edge.
    ///   - width: The width.
    ///   - height: The height.
    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    /// The whole area.
    public static let whole = GuideRectangle(x: 0, y: 0, width: 1, height: 1)

    /// The largest rectangle of a shape in the middle of an area.
    ///
    /// - Parameters:
    ///   - aspectRatio: The rectangle's width divided by its height.
    ///   - areaAspectRatio: The area's width divided by its height.
    /// - Returns: The rectangle; ``whole`` when either isn't a number above 0.
    static func centered(aspectRatio: Double, inAreaOf areaAspectRatio: Double) -> GuideRectangle {
        let share = aspectRatio / areaAspectRatio
        guard aspectRatio > 0, areaAspectRatio > 0, share.isFinite, share > 0 else { return .whole }
        // Wider than the area: as wide as it, and less high. Otherwise the other way round.
        let (width, height) = share >= 1 ? (1, 1 / share) : (share, 1)
        return GuideRectangle(x: (1 - width) / 2, y: (1 - height) / 2, width: width, height: height)
    }
}

/// Where a video's picture and its frame guide are on the camera's picture area, so every interface
/// draws them alike (issue #22; docs/design/release-1.3.md, section 4a). Guides are on screen only.
///
/// Stability: stable since 1.3.
///
/// The camera's area has the shape of a 4:3 photo, and a video is shown whole in it, with bars
/// where it doesn't reach (decision V30). What is drawn on the video's picture belongs in
/// ``picture(of:areaAspectRatio:)``, not on the whole area.
public enum FrameGuideGeometry {
    /// Where a video's picture is.
    ///
    /// - Parameters:
    ///   - dimensions: The recording's size, its longer side as width or as height: the picture
    ///     stands or lies as the area does.
    ///   - areaAspectRatio: The area's width divided by its height.
    /// - Returns: The picture's place in the area.
    public static func picture(of dimensions: PhotoDimensions, areaAspectRatio: Double) -> GuideRectangle {
        .centered(aspectRatio: shape(of: dimensions, isLandscape: areaAspectRatio > 1), inAreaOf: areaAspectRatio)
    }

    /// Where a guide is: the largest rectangle of its shape in the middle of the video's picture.
    ///
    /// The ratio is of the video as it is recorded and played. While the area shows the recording
    /// turned by a quarter, as on an iPhone held sideways whose camera screen stays upright, the
    /// guide is turned with it.
    ///
    /// - Parameters:
    ///   - guide: The guide.
    ///   - dimensions: The recording's size.
    ///   - areaAspectRatio: The area's width divided by its height.
    ///   - isTurned: Whether the area shows the recording turned by a quarter
    ///     (``RecordedOrientation/isTurned(areaIsLandscape:)``).
    /// - Returns: The guide's place in the video's picture, or `nil` for no guide. A guide of the
    ///   picture's own shape is ``GuideRectangle/whole``.
    public static func guide(
        _ guide: VideoSettings.FrameGuide, on dimensions: PhotoDimensions, areaAspectRatio: Double, isTurned: Bool
    ) -> GuideRectangle? {
        guide.aspectRatio.map { ratio in
            .centered(
                aspectRatio: isTurned ? 1 / ratio : ratio,
                inAreaOf: shape(of: dimensions, isLandscape: areaAspectRatio > 1))
        }
    }

    /// The safe area of a frame: the box in its middle with a share of its width and height, where
    /// titles and faces stay clear of the edges. The app chooses the share.
    ///
    /// - Parameters:
    ///   - share: The part of the width and of the height, above 0 and up to 1. Any other value gives
    ///     the whole frame.
    ///   - frame: The frame guide's place in the picture, or ``GuideRectangle/whole`` for the picture.
    /// - Returns: The box, on the same area as the frame.
    public static func safeArea(share: Double, of frame: GuideRectangle = .whole) -> GuideRectangle {
        guard share > 0, share < 1 else { return frame }
        let margin = (1 - share) / 2
        return GuideRectangle(
            x: frame.x + margin * frame.width, y: frame.y + margin * frame.height, width: share * frame.width,
            height: share * frame.height)
    }

    /// A video's width divided by its height as it is shown.
    ///
    /// - Parameters:
    ///   - dimensions: The recording's size.
    ///   - isLandscape: Whether it is shown lying down.
    /// - Returns: The ratio, or 0 for a size without one.
    private static func shape(of dimensions: PhotoDimensions, isLandscape: Bool) -> Double {
        let long = Double(max(dimensions.width, dimensions.height))
        let short = Double(min(dimensions.width, dimensions.height))
        guard short > 0 else { return 0 }
        return isLandscape ? long / short : short / long
    }
}

/// Which way a recording lies: as the device is held, until a recording starts and keeps it.
///
/// Stability: stable since 1.3.
///
/// A movie file has one orientation, set as it starts, so turning the device while recording turns
/// the screen but not the file. The frame guide follows the file.
public struct RecordedOrientation: Equatable, Sendable {
    /// Whether the recording is wider than high.
    public private(set) var isLandscape: Bool

    /// Creates an orientation: upright until the first update.
    public init() {
        isLandscape = false
    }

    /// Follows the device, except while recording.
    ///
    /// - Parameters:
    ///   - areaIsLandscape: Whether the camera's picture area is wider than high.
    ///   - isHeldAcross: Whether the device is held a quarter turn from the way the area stands, as
    ///     an iPhone held sideways whose camera screen stays upright.
    ///   - isRecording: Whether a recording is under way.
    public mutating func update(areaIsLandscape: Bool, isHeldAcross: Bool, isRecording: Bool) {
        guard !isRecording else { return }
        isLandscape = areaIsLandscape != isHeldAcross
    }

    /// Whether an area shows the recording turned by a quarter.
    ///
    /// - Parameter areaIsLandscape: Whether the area is wider than high.
    /// - Returns: `true` when one is upright and the other lies down.
    public func isTurned(areaIsLandscape: Bool) -> Bool {
        areaIsLandscape != isLandscape
    }
}
