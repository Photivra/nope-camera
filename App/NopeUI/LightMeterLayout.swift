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

    /// The share of the page's height the live picture takes: in one column its least share, as it
    /// takes whatever the other sections leave (``columnPictureHeight(pictureHeight:spareHeight:pageHeight:)``);
    /// side by side, and in one column at the accessibility sizes, its most.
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

    /// The height of the page left empty under its last card, in points: negative when the page
    /// is taller than the space it has and scrolls.
    ///
    /// - Parameters:
    ///   - containerHeight: The scrolling page's height, in points.
    ///   - contentHeight: The height of what it holds, in points.
    ///   - insets: Its top and bottom content insets together (the bars and the safe area), in
    ///     points.
    /// - Returns: The empty height under the last card.
    static func spareHeight(containerHeight: CGFloat, contentHeight: CGFloat, insets: CGFloat) -> CGFloat {
        containerHeight - insets - contentHeight
    }

    /// The live picture's height in one column at a standard text size: the picture as drawn now
    /// with the page's empty height added (or its overflow taken away), so the picture takes
    /// whatever the other sections leave and the page fills one screen without scrolling (the
    /// maintainer, 2026-12-22). Never less than ``pictureShareOfPage`` of the page, the earlier
    /// fixed height, where the page scrolls instead. The preview is never cropped: a taller box
    /// draws a larger picture in the camera screen's shape.
    ///
    /// - Parameters:
    ///   - pictureHeight: The picture's height as drawn now, in points.
    ///   - spareHeight: The page's empty height under its last card (``spareHeight(containerHeight:contentHeight:insets:)``).
    ///   - pageHeight: The page's height, in points.
    /// - Returns: The most height the picture may take, in points.
    static func columnPictureHeight(pictureHeight: CGFloat, spareHeight: CGFloat, pageHeight: CGFloat) -> CGFloat {
        max(pageHeight * LightMeterLayout.column.pictureShareOfPage, pictureHeight + spareHeight)
    }

    /// Whether a new picture height differs from the one in use by more than half a point, so
    /// the page is laid out again only for a real change and settles.
    ///
    /// - Parameters:
    ///   - height: The new height, in points.
    ///   - current: The height in use, or `nil` before the first one.
    /// - Returns: `true` when the page should take the new height.
    static func isNewPictureHeight(_ height: CGFloat, comparedWith current: CGFloat?) -> Bool {
        guard let current else { return true }
        return abs(height - current) > 0.5
    }
}
