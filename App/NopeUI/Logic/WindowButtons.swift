import SwiftUI

/// The corners of the window that iPadOS's window buttons take (the maintainer's decision of 2026-12-31).
///
/// iOS gives the size of each corner content keeps clear of (`GeometryProxy.containerCornerInsets`): the
/// window's rounding on every side, and a larger corner where the buttons are. In full screen and on an
/// iPhone both upper corners are the same, so there are no buttons. iPadOS keeps the side: where the app is
/// right to left and the system isn't, the buttons stand in the trailing corner.
struct WindowButtons: Equatable {
    /// The corner at the leading edge, in points; zero without buttons there.
    var leading = CGSize.zero
    /// The corner at the trailing edge, in points; zero without buttons there.
    var trailing = CGSize.zero

    /// No buttons.
    init() {}

    /// Reads the buttons' corner from the window's two upper corners.
    ///
    /// - Parameters:
    ///   - leadingCorner: The size of the window's upper leading corner, in points.
    ///   - trailingCorner: The size of its upper trailing corner, in points.
    init(leadingCorner: CGSize, trailingCorner: CGSize) {
        if leadingCorner.width > trailingCorner.width {
            leading = leadingCorner
        } else if trailingCorner.width > leadingCorner.width {
            trailing = trailingCorner
        }
    }

    /// The space a line leaves at its ends, so that the buttons cover nothing of it, in points.
    ///
    /// - Parameters:
    ///   - start: The distance from the window's leading edge to the line, in points.
    ///   - end: The distance from the line to the window's trailing edge, in points.
    ///   - top: The distance from the window's upper edge to what the line draws, in points.
    /// - Returns: The space at the leading and at the trailing end; zero where the line is under the corner
    ///   or starts beside it.
    func insets(start: CGFloat, end: CGFloat, top: CGFloat) -> EdgeInsets {
        EdgeInsets(
            top: 0, leading: top < leading.height ? max(leading.width - start, 0) : 0, bottom: 0,
            trailing: top < trailing.height ? max(trailing.width - end, 0) : 0)
    }
}
