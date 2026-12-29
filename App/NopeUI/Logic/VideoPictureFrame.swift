import Foundation
import NopeCore

// The size of a wide video's picture on an iPhone (issue #439; the maintainer's decision of
// 2026-12-29). App logic under the coverage gate (App/NopeUI/Logic/).

/// The picture of a video that is wider than a photo, in the stacked layout (an iPhone, upright or
/// held sideways): as wide as the screen, from the top of the camera's space, with the lens row and
/// the shutter row over its end (issue #439).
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

    /// The picture's size: the space's width and the height the recording's shape gives it, standing
    /// on its shorter side; or, in a space too short for that, the space's height and the width that
    /// goes with it, as on a 4.7-inch iPhone.
    ///
    /// - Parameters:
    ///   - dimensions: The recording's size, in pixels.
    ///   - space: The camera's space inside the safe area, in points.
    /// - Returns: The size, in points; zero for a size or a space without an area.
    static func size(of dimensions: PhotoDimensions, in space: CGSize) -> CGSize {
        guard let ratio = longToShort(dimensions), space.width > 0, space.height > 0 else { return .zero }
        let width = min(space.width, space.height / ratio)
        return CGSize(width: width, height: width * ratio)
    }

    /// How far the rows at the foot of the camera's space reach up over the picture, in points: the
    /// lens row and the shutter row, or the shutter row alone in clean view. What is drawn on the
    /// picture's lower edge stops above them.
    ///
    /// - Parameters:
    ///   - pictureHeight: The picture's height, from the top of the space, in points.
    ///   - spaceHeight: The height of the camera's space, in points.
    ///   - rowsHeight: The height of the rows above the shutter row, in points.
    ///   - shutterRowHeight: The shutter row's height, in points.
    /// - Returns: The height of the picture under the rows, in points; zero where the picture ends
    ///   above them.
    static func rowsOverPicture(pictureHeight: CGFloat, spaceHeight: CGFloat, rowsHeight: CGFloat, shutterRowHeight: CGFloat) -> CGFloat {
        max(pictureHeight - (spaceHeight - shutterRowHeight - rowsHeight), 0)
    }

    /// Whether the shutter row lies on the picture's end, where the shutter gets a backing of its own
    /// (AGENTS.md, "Vision settings": a control over the viewfinder has a solid backing).
    ///
    /// - Parameters:
    ///   - pictureHeight: The picture's height, from the top of the space, in points.
    ///   - spaceHeight: The height of the camera's space, in points.
    ///   - shutterRowHeight: The shutter row's height, in points.
    /// - Returns: `true` when the picture reaches into the shutter row.
    static func shutterRowLiesOnPicture(pictureHeight: CGFloat, spaceHeight: CGFloat, shutterRowHeight: CGFloat) -> Bool {
        rowsOverPicture(pictureHeight: pictureHeight, spaceHeight: spaceHeight, rowsHeight: 0, shutterRowHeight: shutterRowHeight) > 0
    }

    /// A size's longer side divided by its shorter one, or `nil` for no size or one without an area.
    ///
    /// - Parameter dimensions: The size, in pixels.
    private static func longToShort(_ dimensions: PhotoDimensions?) -> Double? {
        guard let dimensions, dimensions.width > 0, dimensions.height > 0 else { return nil }
        return Double(max(dimensions.width, dimensions.height)) / Double(min(dimensions.width, dimensions.height))
    }
}
