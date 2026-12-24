import Foundation

/// Whether a sheet's large title fits on the one line the system gives it (issue #285).
///
/// The navigation bar's own large title never wraps: a title wider than its line is cut, as "What's
/// in T…" was at the largest text size on a 402-point-wide iPhone. Where this says a title doesn't
/// fit, the page draws it as its first row, on as many lines as it needs (``SheetTitle``); the
/// system's title stays everywhere else.
enum SheetTitleFit {
    /// The room left at each side of the title, in points. The bar's margin is 16 points on iPhone
    /// and 20 on iPad (measured on the iOS 26.5 and 27.2 Simulators); the larger one is used, so a
    /// title that fits by this rule is never cut.
    static let margin: CGFloat = 20

    /// Whether the title is wider than its line.
    ///
    /// - Parameters:
    ///   - titleWidth: The width of the title on one line at the person's text size, in points; 0
    ///     until it has been measured.
    ///   - sheetWidth: The sheet's width, in points; 0 until it has been measured.
    /// - Returns: Whether the title has to wrap; `false` until both widths are known.
    static func needsMoreLines(titleWidth: CGFloat, sheetWidth: CGFloat) -> Bool {
        guard titleWidth > 0, sheetWidth > 0 else { return false }
        return titleWidth > sheetWidth - 2 * margin
    }
}
