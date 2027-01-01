import SwiftUI

// A measured height that counts only for the text size it was measured at. App logic under the
// coverage gate (App/NopeUI/Logic/).

/// A row's measured height with the text size it was measured at, in points.
///
/// The camera places its picture and rows from the heights its status rows have had. A height from
/// another text size must not count: kept as plain numbers and set back where one layout changed,
/// they stayed when another layout was on the screen at that moment, and an open gate picture stood
/// 39 points too high after the largest text size and back (402 x 874 point iPhone, iOS 27.2
/// Simulator, 2026-12-30). So nothing is set back here: a height of another size isn't read.
struct HeightAtTextSize: Equatable, Sendable {
    /// The height that counts while none is measured at the text size, in points, and the least a
    /// raised height can be.
    let least: CGFloat

    /// The measured height, in points, or `nil` before the first one.
    private var measured: CGFloat?

    /// The text size of the measured height.
    private var textSize: DynamicTypeSize?

    /// Creates a height that isn't measured yet.
    ///
    /// - Parameter least: The height that counts until one is measured, in points.
    init(least: CGFloat = 0) {
        self.least = least
    }

    /// The height at a text size.
    ///
    /// - Parameter size: The text size shown now.
    /// - Returns: The height measured at that size, in points, or ``least`` if none was.
    func height(at size: DynamicTypeSize) -> CGFloat {
        guard textSize == size, let measured else { return least }
        return measured
    }

    /// Takes a height in place of the one before, unless it differs only in its last digits
    /// (`isRealChange(from:)`).
    ///
    /// - Parameters:
    ///   - height: The measured height, in points.
    ///   - size: The text size it was measured at.
    mutating func set(_ height: CGFloat, at size: DynamicTypeSize) {
        if textSize == size, let measured, !height.isRealChange(from: measured) { return }
        measured = height
        textSize = size
    }

    /// Takes a height only if it is the tallest at its text size so far; the first one at another
    /// text size starts anew.
    ///
    /// - Parameters:
    ///   - height: The measured height, in points.
    ///   - size: The text size it was measured at.
    mutating func raise(to height: CGFloat, at size: DynamicTypeSize) {
        set(max(height, self.height(at: size)), at: size)
    }
}
