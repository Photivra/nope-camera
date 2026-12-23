import SwiftUI

/// How the Light Meter page is laid out: one column, or side by side in a short window (the
/// maintainer, 2026-12-22: on an iPhone held sideways the single column showed only the reading,
/// and the calculation needed scrolling).
enum LightMeterLayout: Equatable {
    /// One scrolling column: the picture and reading, then Calculate.
    case column

    /// Two columns: the live picture alone on the leading side; the reading with Hold, Metering,
    /// For This Photo and Calculate on the trailing side, each column
    /// scrolling on its own.
    case sideBySide

    /// The layout for a window.
    ///
    /// Side by side only where the window is short (a compact height, an iPhone in landscape)
    /// and the text is not at an accessibility size, where half a landscape iPhone is too narrow
    /// for the rows' words and the page scrolls anyway.
    ///
    /// - Parameters:
    ///   - verticalSizeClass: The window's height class, or `nil` when it isn't known.
    ///   - dynamicTypeSize: The text size.
    /// - Returns: ``sideBySide`` in a compact height at a standard text size, otherwise
    ///   ``column``.
    static func forWindow(verticalSizeClass: UserInterfaceSizeClass?, dynamicTypeSize: DynamicTypeSize) -> LightMeterLayout {
        guard verticalSizeClass == .compact, !dynamicTypeSize.isAccessibilitySize else { return .column }
        return .sideBySide
    }

    /// The largest share of the page's height the live picture takes.
    ///
    /// In one column 28 %, so the reading, Metering and the calculation still fit one iPhone
    /// screen at the default text size, with compact gaps between the cards and no extra margin
    /// under the last one: the maintainer asked for the picture to use the empty space under the
    /// result (2026-12-22; it was a third in 1.1). Measured on an iPhone 18 Pro Simulator (a
    /// 725-point page) with Shutter worked out, the tallest result: at 30 % the page scrolled by
    /// 12 points, so 28 % (about 203 points) ends the last card about 2 points above the Home
    /// indicator's area. Spot's line under the picture is a footer and fits too. The picture
    /// keeps one size whichever value is worked out. Side by side
    /// the picture stands alone on its side, so it takes up to four fifths of the height, the
    /// rest being the form's own margins.
    var pictureShareOfPage: CGFloat {
        switch self {
        case .column: 0.28
        case .sideBySide: 4.0 / 5
        }
    }
}
