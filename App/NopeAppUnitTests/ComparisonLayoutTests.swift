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

    /// The size of a view at a text size, laid out at its ideal size or in a width.
    private func size(_ view: some View, _ textSize: DynamicTypeSize, width: CGFloat? = nil) throws -> CGSize {
        let renderer = ImageRenderer(content: view.dynamicTypeSize(textSize))
        renderer.proposedSize = ProposedViewSize(width: width, height: nil)
        return try #require(renderer.uiImage).size
    }

    /// On the pictures, up to the largest size before the accessibility sizes, the two names fit
    /// side by side on 210 points, the narrowest picture measured (the closed iPhone Duo), without
    /// a break inside a word: the longest word gets the width the short name leaves.
    @Test func theNamesFitTheNarrowestPictureWithWholeWords() throws {
        let nope = try size(ComparisonSideLabel(text: Text(verbatim: "nope.")), .xxxLarge)
        let word = try size(ComparisonSideLabel(text: Text(verbatim: "Processing")), .xxxLarge)
        #expect(nope.width + word.width <= 210 - 3 * NopeSpace.xs)
    }

    /// Above the pictures, at the largest size, the longest word fits the narrowest iPhone's width.
    @Test func theNamesAboveThePicturesHaveWholeWords() throws {
        let word = try size(Text(verbatim: "Processing").font(.footnote.weight(.semibold)), .accessibility5)
        #expect(word.width <= 375 - 2 * NopeSpace.m)
    }

    /// The names above the pictures stand side by side where both fit and one above the other
    /// elsewhere, and a hidden name keeps its place, so the pictures don't move.
    @Test func theNamesAboveThePicturesStackWhereTheyDoNotFit() throws {
        let names = ComparisonSideNames(view: .split)
        let wide = try size(names, .accessibility5, width: 1000)
        let narrow = try size(names, .accessibility5, width: 343)
        #expect(narrow.height > wide.height * 1.5)
        for view in [ComparisonView.nope, .phone] {
            #expect(try size(ComparisonSideNames(view: view), .accessibility5, width: 343) == narrow)
        }
    }

    /// The names grow with every text size.
    @Test func theNamesGrowWithTheTextSize() throws {
        let label = ComparisonSideLabel(text: Text(verbatim: "nope."))
        #expect(try size(label, .large).height < size(label, .xxLarge).height)
        #expect(try size(label, .xxLarge).height < size(label, .xxxLarge).height)
        let names = ComparisonSideNames(view: .split)
        #expect(try size(names, .accessibility1, width: 1000).height < size(names, .accessibility5, width: 1000).height)
    }
}
