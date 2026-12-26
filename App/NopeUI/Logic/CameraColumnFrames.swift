import Foundation

/// Where the picture and the control column go in the column layout (iPad, wide windows;
/// docs/design/BUILD-SPEC.md, 3.11): the picture is as large as its shape allows and touches as
/// many of the window's edges as it can, and the column takes all the width the picture leaves.
///
/// Frames are measured from the leading top corner of the space inside the safe area, in points.
struct CameraColumnFrames: Equatable {
    /// The picture. In a window wider than tall its lower edge is the window's, so it reaches
    /// below the space by the Home indicator's inset.
    let picture: CGRect

    /// The space beside the column, inside the safe area and as wide as the picture: Q's panel
    /// opens in it.
    let pictureSide: CGRect

    /// The control column, inside the safe area.
    let column: CGRect

    /// Works the frames out.
    ///
    /// The picture stays under the status bar, so the clock and the battery are never on it. In a
    /// window taller than wide the picture can't fill the height, so it is centered as before.
    ///
    /// - Parameters:
    ///   - space: The size of the space inside the safe area.
    ///   - bottomInset: The safe area's inset under the space (the Home indicator's); 0 without one.
    ///   - columnWidth: The least width the column's controls need.
    ///   - aspectRatio: The picture's width divided by its height.
    init(space: CGSize, bottomInset: CGFloat, columnWidth: CGFloat, aspectRatio: CGFloat) {
        let isWide = space.width > space.height
        let height = space.height + (isWide ? bottomInset : 0)
        let width = min(max(space.width - columnWidth, 0), height * aspectRatio)
        let pictureHeight = width / aspectRatio
        let top = isWide ? height - pictureHeight : (height - pictureHeight) / 2
        picture = CGRect(x: 0, y: top, width: width, height: pictureHeight)
        pictureSide = CGRect(x: 0, y: 0, width: width, height: space.height)
        column = CGRect(x: width, y: 0, width: space.width - width, height: space.height)
    }

    /// How far the picture reaches below the space inside the safe area, which what is drawn over
    /// it keeps clear of, so no control is under the Home indicator.
    ///
    /// - Parameters:
    ///   - picture: The picture's frame, measured from the space's top.
    ///   - spaceHeight: The height of the space inside the safe area.
    /// - Returns: The distance, in points; 0 when the picture ends inside the space.
    static func reachBelow(picture: CGRect, spaceHeight: CGFloat) -> CGFloat {
        max(picture.maxY - spaceHeight, 0)
    }
}
