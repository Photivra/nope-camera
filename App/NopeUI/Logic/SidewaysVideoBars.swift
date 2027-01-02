import Foundation
import NopeCore

/// The bars beside a video shown whole on an iPhone held sideways (decision V32;
/// docs/design/release-1.3-ux.md, section 8). The camera screen stays upright, so the bars along the
/// picture's long sides are above and below it as the iPhone is held: "REC" and the format go in the
/// one above, the sound meter and the format line's other values in the one below. On one line, nothing of
/// them covers the picture.
enum SidewaysVideoBars {
    /// How deep each bar is.
    ///
    /// - Parameters:
    ///   - dimensions: The recording's size.
    ///   - area: The size of the camera's picture area.
    /// - Returns: The depth, in points; 0 where the video reaches the area's long sides, as open gate
    ///   (4:3) does, or the area has no size yet.
    static func depth(of dimensions: PhotoDimensions, in area: CGSize) -> CGFloat {
        guard area.width > 0, area.height > 0 else { return 0 }
        let picture = FrameGuideGeometry.picture(of: dimensions, areaAspectRatio: area.width / area.height)
        return area.width * picture.x
    }

    /// Whether a line of status fits in a bar: the row's padding, and a pill centered in its target.
    ///
    /// - Parameters:
    ///   - dimensions: The recording's size, or `nil` outside Video.
    ///   - area: The size of the camera's picture area.
    /// - Returns: `true` when the line lies in the bar; `false` keeps the places without bars
    ///   (decision V41).
    static func holdStatus(for dimensions: PhotoDimensions?, in area: CGSize) -> Bool {
        guard let dimensions else { return false }
        return depth(of: dimensions, in: area) >= NopeSpace.xs + (NopeSize.minTarget + NopeSize.pill) / 2
    }
}
