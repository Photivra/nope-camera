import Foundation

// The struck "RAW" that stands for "No RAW" where the words can't keep their inset (issue #266;
// docs/design/release-1.2.md, section 2.2). App logic under the coverage gate
// (App/NopeUI/Logic/).

/// How a lens item writes "No RAW": in words, or as the word "RAW" struck through.
enum NoRAWForm: Equatable {
    /// "No RAW", the words.
    case words
    /// "RAW" with one line through it, drawn by the app (``NoRAWStrike``).
    case struck

    /// The form for a two-line lens item.
    ///
    /// Sideways the item is turned upright and its width, 36 points at the default text size,
    /// becomes the lens group's thickness: "No RAW" would wrap to "No" over "RAW" against the
    /// outline, so the struck "RAW" is used, which keeps ``NopeSpace/noRAWInset`` on each side.
    /// Upright the words fit with the inset at every text size the item is drawn at.
    ///
    /// - Parameter isSideways: Whether the iPhone is on its side.
    /// - Returns: The form.
    static func resolve(isSideways: Bool) -> NoRAWForm {
        isSideways ? .struck : .words
    }
}

/// The line through the struck "RAW" (issue #266; docs/design/release-1.2.md, section 2.2): one
/// straight line from the text frame's lower leading corner to its upper trailing corner, carried
/// on 1 point past each end, in the text's own color, so it has the text's contrast. Drawn left to
/// right here; the view mirrors it in a right-to-left layout.
enum NoRAWStrike {
    /// How far the line runs past each corner of the text frame, along the line: 1 point.
    static let overshoot: CGFloat = 1

    /// The line's thickness: 1.5 points, or 2 points with Bold Text.
    ///
    /// - Parameter isBoldText: Whether Bold Text is on (`legibilityWeight == .bold`).
    /// - Returns: The thickness, in points.
    static func lineWidth(isBoldText: Bool) -> CGFloat {
        isBoldText ? 2 : 1.5
    }

    /// The line's two ends for a text frame, left to right.
    ///
    /// - Parameter rect: The text's frame.
    /// - Returns: The end beyond the lower left corner and the end beyond the upper right one;
    ///   for an empty frame, its corners.
    static func ends(in rect: CGRect) -> (start: CGPoint, end: CGPoint) {
        let start = CGPoint(x: rect.minX, y: rect.maxY)
        let end = CGPoint(x: rect.maxX, y: rect.minY)
        let length = (rect.width * rect.width + rect.height * rect.height).squareRoot()
        guard length > 0 else { return (start, end) }
        let step = CGPoint(x: rect.width / length * overshoot, y: -rect.height / length * overshoot)
        return (CGPoint(x: start.x - step.x, y: start.y - step.y), CGPoint(x: end.x + step.x, y: end.y + step.y))
    }
}
