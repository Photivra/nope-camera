import Foundation

// The struck "RAW" that a lens button shows for "No RAW" (issue #266; the maintainer's decision of
// 2026-12-31). App logic under the coverage gate (App/NopeUI/Logic/).

/// The line through the struck "RAW" on a lens button: one straight diagonal through the word's middle,
/// rising at 27 degrees toward the trailing side, from just below the letters to just above them. It is
/// shorter than the word, so that its ends stay inside the button's round shape: a line from corner to
/// corner of the text frame was cut off by the lower round end. In the text's own color, so it has the
/// text's contrast. Drawn left to right here; the view mirrors it in a right-to-left layout.
enum NoRAWStrike {
    /// The line's slant: 27 degrees, that of the text frame's diagonal at the default text size.
    static let degrees = 27.0

    /// How far the line reaches above and below the word's middle, as a share of the text frame's height:
    /// 0.4, which is about a point past the letters.
    static let reach: CGFloat = 0.4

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
    /// - Returns: The lower left end and the upper right one.
    static func ends(in rect: CGRect) -> (start: CGPoint, end: CGPoint) {
        let rise = rect.height * reach
        let run = rise / CGFloat(tan(degrees * .pi / 180))
        return (CGPoint(x: rect.midX - run, y: rect.midY + rise), CGPoint(x: rect.midX + run, y: rect.midY - rise))
    }
}
