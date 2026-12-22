import SwiftUI
import Testing

@testable import NopeUI

/// The Light Meter page's layout: side by side only in a short window at a standard text size
/// (the maintainer, 2026-12-22).
struct LightMeterLayoutTests {
    /// An iPhone in landscape at a standard text size puts the reading beside the calculation.
    @Test(arguments: [DynamicTypeSize.xSmall, .large, .xxxLarge])
    func aCompactHeightAtAStandardSizeIsSideBySide(size: DynamicTypeSize) {
        #expect(LightMeterLayout.forWindow(verticalSizeClass: .compact, dynamicTypeSize: size) == .sideBySide)
    }

    /// At the accessibility sizes, a regular height, or an unknown one, the page is one column.
    @Test func otherWindowsAreOneColumn() {
        #expect(LightMeterLayout.forWindow(verticalSizeClass: .compact, dynamicTypeSize: .accessibility1) == .column)
        #expect(LightMeterLayout.forWindow(verticalSizeClass: .compact, dynamicTypeSize: .accessibility5) == .column)
        #expect(LightMeterLayout.forWindow(verticalSizeClass: .regular, dynamicTypeSize: .large) == .column)
        #expect(LightMeterLayout.forWindow(verticalSizeClass: nil, dynamicTypeSize: .large) == .column)
    }

    /// The picture takes up to a fifth of the height in one column and four fifths of it side by side.
    @Test func thePicturesShareOfThePage() {
        #expect(LightMeterLayout.column.pictureShareOfPage == 1.0 / 5)
        #expect(LightMeterLayout.sideBySide.pictureShareOfPage == 4.0 / 5)
    }
}
