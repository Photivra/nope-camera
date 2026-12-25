import XCTest

/// Tests of ``MeasuredText``, the rule on trial for the audit's text findings (docs/TESTING.md,
/// "Trial: text findings settled by measurement"). They launch no app. The sizes are those measured
/// on the iPhone 18 Pro Simulator (docs/TESTING.md, "The text size in What's in This Video").
final class MeasuredTextTests: XCTestCase {
    /// A text whose letters fill its frame but for a margin above and below.
    private func shape(_ width: Double, _ height: Double, area: Double = 100) -> MeasuredText.Shape {
        .init(width: width, height: height, ink: .init(left: 1, top: 4, right: width - 1, bottom: height - 5, area: area))
    }

    private func layout(_ style: String, line: Double, _ width: Double, _ height: Double) -> MeasuredText.Layout {
        .init(style: style, lineHeight: line, shape: shape(width, height))
    }

    /// "Length" in body and footnote at the default and the largest size.
    private var small: MeasuredText.Reading {
        .init(size: "L", shown: shape(53, 20.3), layouts: [layout("footnote", line: 15.7, 41, 15.7), layout("body", line: 20.3, 53, 20.3)])
    }
    private var large: MeasuredText.Reading {
        .init(
            size: "AX XXXL", shown: shape(157.7, 63.3),
            layouts: [layout("footnote", line: 52.5, 131, 52.5), layout("body", line: 63.3, 157.7, 63.3)])
    }

    private func assertKept(_ readings: [MeasuredText.Reading], _ reason: String, line: UInt = #line) {
        guard case .kept(let given) = MeasuredText.verdict(readings) else { return XCTFail("not kept", line: line) }
        XCTAssertTrue(given.contains(reason), given, line: line)
    }

    func testAWholeTextThatGrowsPasses() {
        XCTAssertEqual(MeasuredText.verdict([small, large]), .wholeAndGrowing(style: "body"))
    }

    func testOneSizeOrNoneProvesNothing() {
        assertKept([large], "fewer than two")
        assertKept([], "fewer than two")
    }

    /// A line that ends in "…" is as wide as its room, not as the text.
    func testATextCutShortIsKept() {
        var cut = large
        cut.shown = shape(120, 63.3)
        assertKept([small, cut], "at AX XXXL")
    }

    /// Three lines on screen of the four the text needs.
    func testATextMissingALineIsKept() {
        var cut = large
        cut.layouts = [layout("body", line: 63.3, 370, 250)]
        cut.shown = shape(370, 188)
        assertKept([small, cut], "at AX XXXL")
    }

    /// A 17-point text that never grows matches body at the default size and nothing at the largest.
    func testATextOfAFixedSizeIsKept() {
        var fixed = large
        fixed.shown = small.shown
        assertKept([small, fixed], "at AX XXXL")
    }

    /// A 44-point text that never grows is as large as footnote at the largest size only.
    func testAFixedSizeThatIsAStylesLargestIsKept() {
        var before = small
        before.shown = shape(131, 52.5)
        before.layouts.append(layout("title", line: 52.5, 131, 52.5))
        var after = large
        after.shown = shape(131, 52.5)
        assertKept([before, after], "no one style")
    }

    /// The same size measured twice isn't growth.
    func testAStyleThatDoesntGrowIsKept() {
        assertKept([small, small], "larger each time")
    }

    /// Two styles that both fit: the one that fits at every size is named.
    func testOnlyAStyleThatFitsAtEverySizeCounts() {
        var before = small
        before.layouts.insert(layout("callout", line: 20.3, 53, 20.3), at: 0)
        XCTAssertEqual(MeasuredText.verdict([before, large]), .wholeAndGrowing(style: "body"))
    }

    /// The frame is the whole text's, and what is drawn in it is cropped at one side.
    func testLettersCroppedAtAnySideAreKept() throws {
        let whole = try XCTUnwrap(large.shown.ink)
        let crops: [(inout MeasuredText.Ink) -> Void] = [
            { $0.left += 2 }, { $0.right -= 2 }, { $0.top += 2 }, { $0.bottom -= 2 }, { $0.area *= 0.7 }, { $0.area *= 1.4 },
        ]
        for (index, crop) in crops.enumerated() {
            var ink = whole
            crop(&ink)
            var cropped = large
            cropped.shown.ink = ink
            XCTAssertFalse(MeasuredText.matches(cropped.shown, large.layouts[1]), "crop \(index)")
            assertKept([small, cropped], "at AX XXXL")
        }
    }

    func testNothingDrawnIsKept() {
        var empty = large
        empty.shown.ink = nil
        assertKept([small, empty], "at AX XXXL")
        var noLayout = large
        noLayout.layouts[1].shape.ink = nil
        assertKept([small, noLayout], "at AX XXXL")
        noLayout.layouts[1].shape.ink = .init(left: 0, top: 0, right: 0, bottom: 0, area: 0)
        assertKept([small, noLayout], "at AX XXXL")
    }

    func testALayoutWithNoLineMatchesNothing() {
        XCTAssertFalse(MeasuredText.matches(large.shown, layout("body", line: 0, 157.7, 63.3)))
    }

    /// SwiftUI's second line adds 62 points where the layout's adds 63.3: allowed on two lines, and
    /// not on one.
    func testLineSpacingIsAllowedForFurtherLinesOnly() {
        XCTAssertTrue(MeasuredText.matches(shape(227, 125.3), layout("body", line: 63.3, 227, 126.6)))
        XCTAssertFalse(MeasuredText.matches(shape(227, 62), layout("body", line: 63.3, 227, 63.3)))
    }

    /// RGBA bytes of a picture, 10 pixels wide, with one rectangle on a background.
    private func picture(_ background: UInt8, _ letter: UInt8, columns: Range<Int>, rows: Range<Int>, edge: UInt8? = nil) -> [UInt8] {
        (0..<10).flatMap { row in
            (0..<10).flatMap { column -> [UInt8] in
                var value = columns.contains(column) && rows.contains(row) ? letter : background
                if let edge, row == 0, column == 0 { value = edge }
                return [value, value, value, 255]
            }
        }
    }

    func testTheLettersAreFoundInEitherAppearance() {
        let expected = MeasuredText.Ink(left: 1, top: 1.5, right: 3.5, bottom: 2.5, area: 2.5)
        XCTAssertEqual(MeasuredText.ink(ofRGBA: picture(255, 0, columns: 2..<7, rows: 3..<5), width: 10, scale: 2), expected)
        XCTAssertEqual(MeasuredText.ink(ofRGBA: picture(0, 255, columns: 2..<7, rows: 3..<5), width: 10, scale: 2), expected)
    }

    /// A smoothed edge under half the letters' difference isn't part of them.
    func testAFaintPixelIsNotALetter() {
        let ink = MeasuredText.ink(ofRGBA: picture(255, 0, columns: 2..<7, rows: 3..<5, edge: 200), width: 10, scale: 1)
        XCTAssertEqual(ink, .init(left: 2, top: 3, right: 7, bottom: 5, area: 10))
    }

    func testAPictureWithoutLettersHasNoInk() {
        XCTAssertNil(MeasuredText.ink(ofRGBA: picture(255, 255, columns: 0..<0, rows: 0..<0), width: 10, scale: 1))
        XCTAssertNil(MeasuredText.ink(ofRGBA: picture(255, 230, columns: 2..<7, rows: 3..<5), width: 10, scale: 1), "too faint")
        XCTAssertNil(MeasuredText.ink(ofRGBA: [], width: 10, scale: 1))
        XCTAssertNil(MeasuredText.ink(ofRGBA: [0, 0, 0, 255], width: 0, scale: 1))
        XCTAssertNil(MeasuredText.ink(ofRGBA: [0, 0, 0, 255], width: 1, scale: 0))
    }

    /// Two colors as common as each other: the darker one is the background, in every run.
    func testATieHasOneAnswer() {
        let bytes: [UInt8] = [0, 0, 0, 255, 255, 255, 255, 255]
        XCTAssertEqual(MeasuredText.ink(ofRGBA: bytes, width: 2, scale: 1), .init(left: 1, top: 0, right: 2, bottom: 1, area: 1))
    }
}
