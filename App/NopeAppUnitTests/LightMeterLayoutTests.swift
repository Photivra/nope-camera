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

    /// The picture takes up to 28 % of the height in one column and four fifths of it side by side.
    @Test func thePicturesShareOfThePage() {
        #expect(LightMeterLayout.column.pictureShareOfPage == 0.28)
        #expect(LightMeterLayout.sideBySide.pictureShareOfPage == 4.0 / 5)
    }

    /// The empty height under the last card is the page's height less its insets and content.
    @Test func theSpareHeight() {
        #expect(LightMeterLayout.spareHeight(containerHeight: 956, contentHeight: 700, insets: 150) == 106)
        #expect(LightMeterLayout.spareHeight(containerHeight: 956, contentHeight: 830, insets: 150) == -24)
    }

    /// The picture takes the empty height, gives back an overflow, and never goes below 28 % of
    /// the page (the maintainer, 2026-12-22).
    @Test func thePictureTakesWhatTheRestLeaves() {
        #expect(LightMeterLayout.columnPictureHeight(pictureHeight: 226, spareHeight: 96, pageHeight: 807) == 322)
        #expect(LightMeterLayout.columnPictureHeight(pictureHeight: 322, spareHeight: -20, pageHeight: 807) == 302)
        #expect(LightMeterLayout.columnPictureHeight(pictureHeight: 226, spareHeight: -40, pageHeight: 800) == 800 * LightMeterLayout.column.pictureShareOfPage)
        #expect(LightMeterLayout.columnPictureHeight(pictureHeight: 226, spareHeight: 0, pageHeight: 807) == 226)
    }

    /// The page takes a new height only for a change of more than half a point, so it settles.
    @Test func onlyARealChangeIsTaken() {
        #expect(LightMeterLayout.isNewPictureHeight(300, comparedWith: nil))
        #expect(LightMeterLayout.isNewPictureHeight(301, comparedWith: 300))
        #expect(!LightMeterLayout.isNewPictureHeight(300.4, comparedWith: 300))
        #expect(LightMeterLayout.isNewPictureHeight(299.4, comparedWith: 300))
    }
}
