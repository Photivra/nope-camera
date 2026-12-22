import SwiftUI

/// How the Light Meter page is laid out: one column, or side by side in a short window (the
/// maintainer, 2026-12-22: on an iPhone held sideways the single column showed only the reading,
/// and the calculation needed scrolling).
enum LightMeterLayout: Equatable {
    /// One scrolling column: the picture and reading, then Calculate, then What This Measures.
    case column

    /// Two columns: the picture, reading and Metering on the leading side; For This Photo,
    /// Calculate and What This Measures on the trailing side, each column scrolling on its own.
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
    /// In one column a fifth, so the reading, Metering and the calculation fit one iPhone screen
    /// at the default text size (the maintainer, 2026-12-22; it was a third in 1.1). Side by side
    /// the leading column holds only the picture, the reading and Metering, so the picture takes
    /// up to a third of the height: at a half, Metering fell below an iPhone 18 Pro's landscape
    /// screen when the held reading's line wrapped (Simulator, 2026-12-22).
    var pictureShareOfPage: CGFloat {
        switch self {
        case .column: 1.0 / 5
        case .sideBySide: 1.0 / 3
        }
    }
}
