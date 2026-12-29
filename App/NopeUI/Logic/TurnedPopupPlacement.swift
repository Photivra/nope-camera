import Foundation

/// Where a menu or an explanation drawn upright on an iPhone held sideways goes
/// (``TurnedPopupLayout``). The camera's window stays in portrait there, and so does everything the
/// system presents from it, so the app draws these itself.
///
/// The popup goes on the side of its button that has more room, above or below, and lines up with
/// the button's nearer end, as a system menu does. It never leaves the bounds: one too tall for that
/// side covers its button instead.
enum TurnedPopupPlacement {
    /// The popup's frame.
    ///
    /// - Parameters:
    ///   - size: The popup's natural size, in points.
    ///   - anchor: The button's frame.
    ///   - bounds: The space the popup may use, in the same coordinates as `anchor`.
    ///   - gap: The space between the button and the popup, in points.
    /// - Returns: The frame, inside `bounds` and no larger than it.
    static func frame(size: CGSize, anchor: CGRect, in bounds: CGRect, gap: CGFloat) -> CGRect {
        let width = min(size.width, bounds.width)
        let height = min(size.height, bounds.height)
        let isAbove = anchor.minY - bounds.minY > bounds.maxY - anchor.maxY
        let y = isAbove ? anchor.minY - gap - height : anchor.maxY + gap
        let x = anchor.midX > bounds.midX ? anchor.maxX - width : anchor.minX
        return CGRect(
            x: min(max(x, bounds.minX), bounds.maxX - width),
            y: min(max(y, bounds.minY), bounds.maxY - height),
            width: width, height: height)
    }
}
