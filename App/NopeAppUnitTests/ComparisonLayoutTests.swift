import SwiftUI
import Testing

@testable import NopeUI

/// Where Compare's controls stand and how large its pictures are beside them (issue #415), and
/// its two names on a narrow picture (issue #416).
@MainActor
struct ComparisonLayoutTests {
    /// The pictures' size beside the controls for a 3:4 photo.
    private func beside(_ width: CGFloat, _ height: CGFloat, aspect: CGFloat = 0.75, isAccessibilitySize: Bool = false) -> CGSize? {
        ComparisonPicturesView.besidePictureSize(
            viewport: CGSize(width: width, height: height), aspectRatio: aspect, isAccessibilitySize: isAccessibilitySize)
    }

    @Test func aLowWideSpacePutsTheControlsBesideThePictures() throws {
        // About the space the closed iPhone Duo held sideways has under the bar.
        #expect(beside(678, 400) == CGSize(width: 288, height: 384))
        // An iPhone held sideways.
        #expect(beside(750, 330) == CGSize(width: 235.5, height: 314))
        // A wide photo leaves the controls their least width.
        let wide = try #require(beside(678, 400, aspect: 4.0 / 3.0))
        #expect(wide.width == 678 - ComparisonPicturesView.besideControlsMinimumWidth - 32)
        #expect(abs(wide.height - wide.width * 0.75) < 0.001)
    }

    @Test func theControlsStayBelowThePicturesElsewhere() {
        #expect(beside(402, 724) == nil, "an upright iPhone")
        #expect(beside(1180, 720) == nil, "an iPad on its side")
        #expect(beside(400, 400) == nil, "no wider than tall")
        #expect(beside(678, 400, isAccessibilitySize: true) == nil, "words that need the width")
        #expect(beside(480, 470) == nil, "the pictures would be smaller beside the controls")
        #expect(beside(0, 0) == nil, "not measured yet")
    }

    /// At the largest text size the two names fit side by side on the narrowest picture, 210 points
    /// on the closed iPhone Duo, without a break inside a word: the longest word gets the width
    /// the short name leaves.
    @Test func theNamesFitTheNarrowestPictureWithWholeWords() throws {
        func width(_ text: String) throws -> CGFloat {
            let label = ComparisonSideLabel(text: Text(verbatim: text)).fixedSize().dynamicTypeSize(.accessibility5)
            return try #require(ImageRenderer(content: label).uiImage).size.width
        }
        // The row's padding on both sides and the space between the names.
        let room = 210 - 3 * NopeSpace.xs
        #expect(try width("nope.") + width("Processing") <= room)
        #expect(try width("nope.") <= room / 2)
    }

    /// The names grow with the text size up to the cap.
    @Test func theNamesGrowUpToTheCap() throws {
        func height(_ size: DynamicTypeSize) throws -> CGFloat {
            let label = ComparisonSideLabel(text: Text(verbatim: "nope.")).fixedSize().dynamicTypeSize(size)
            return try #require(ImageRenderer(content: label).uiImage).size.height
        }
        #expect(try height(.large) < height(.xxLarge))
        #expect(try height(.accessibility5) == height(.xxLarge))
    }
}
