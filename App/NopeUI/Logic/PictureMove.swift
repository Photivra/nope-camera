import Foundation

// Moving a zoomed picture without a drag (WCAG 2.2, 2.5.7 Dragging Movements): the photo viewer
// and the compare view offer each direction as a named accessibility action, so VoiceOver, Voice
// Control, Switch Control and a keyboard can reach every part of a zoomed picture. App logic under
// the coverage gate (App/NopeUI/Logic/).

/// A direction in which a zoomed picture moves by one step.
///
/// The directions are the screen's own, not leading and trailing: a photo is never mirrored for a
/// right-to-left language.
enum PictureMove: CaseIterable, Equatable {
    /// The picture moves up, showing more of its lower part.
    case up

    /// The picture moves down, showing more of its upper part.
    case down

    /// The picture moves left, showing more of its right part.
    case left

    /// The picture moves right, showing more of its left part.
    case right

    /// The share of the page a step moves the picture by: a quarter, so that each step keeps three
    /// quarters of what was shown in view.
    static let pageShare: CGFloat = 0.25

    /// The movement of one step.
    ///
    /// - Parameter page: The size of the area the picture is shown in, in points.
    /// - Returns: The movement, in points; positive is right and down.
    func translation(page: CGSize) -> CGSize {
        switch self {
        case .up: CGSize(width: 0, height: -page.height * Self.pageShare)
        case .down: CGSize(width: 0, height: page.height * Self.pageShare)
        case .left: CGSize(width: -page.width * Self.pageShare, height: 0)
        case .right: CGSize(width: page.width * Self.pageShare, height: 0)
        }
    }

    /// The offset of a picture that fills its page at scale 1, after one step, kept so that the
    /// picture's edge never comes inside the page.
    ///
    /// - Parameters:
    ///   - offset: The picture's offset from the center now, in points.
    ///   - page: The page's size, in points.
    ///   - scale: The picture's scale; 1 fits the page.
    /// - Returns: The new offset, in points.
    func moved(_ offset: CGSize, page: CGSize, scale: CGFloat) -> CGSize {
        let step = translation(page: page)
        let limitX = max(0, page.width * (scale - 1) / 2)
        let limitY = max(0, page.height * (scale - 1) / 2)
        return CGSize(
            width: min(max(offset.width + step.width, -limitX), limitX),
            height: min(max(offset.height + step.height, -limitY), limitY))
    }
}
