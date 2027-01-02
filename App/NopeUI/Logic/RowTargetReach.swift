import Foundation

// The size of a list row's 44-point target (AGENTS.md, "Touch targets"; issues #234 and #262).
// App logic under the coverage gate (App/NopeUI/Logic/).

/// How far a row's 44-point target reaches past the row's content.
///
/// The target reaches into the row's own padding instead of adding to it, so the row keeps the height
/// of the list's other rows (docs/design/release-1.1-final.md, 34).
enum RowTargetReach {
    /// How far the target reaches above and below the content: half of what it is taller than the
    /// content, or nothing when the content is 44 points high or more.
    ///
    /// - Parameter contentHeight: The content's height as drawn, in points.
    /// - Returns: The reach above, and the same below, in points.
    static func reach(contentHeight: CGFloat) -> CGFloat {
        max(0, NopeSize.minTarget - contentHeight) / 2
    }
}
