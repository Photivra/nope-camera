import CoreGraphics

/// Measured lengths that decide a layout: a new one counts only where it differs by more than a hundredth of a
/// point, which is less than any screen shows.
///
/// A column measured 539 points high, and 539.0000000000002 once its controls were laid out for that height,
/// and so on: each measurement drew the camera again, and the app hung (Video in an iPad window of 1210 x 539
/// points, iPad Pro 11-inch Simulator, iOS 27.2, 2027-01-01). Compared and not rounded: rounding would still go
/// back and forth for a length in the middle between two rounded ones.
extension CGFloat {
    /// Whether this length is another one than the length kept so far.
    ///
    /// - Parameter stored: The length kept so far, in points.
    func isRealChange(from stored: CGFloat) -> Bool {
        abs(self - stored) > 0.01
    }
}

extension CGSize {
    /// Whether this size is another one than the size kept so far, in its width or its height.
    ///
    /// - Parameter stored: The size kept so far, in points.
    func isRealChange(from stored: CGSize) -> Bool {
        width.isRealChange(from: stored.width) || height.isRealChange(from: stored.height)
    }
}
