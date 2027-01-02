import CoreGraphics
import XCTest

/// Tests of ``MeasuredContrast``, the measurement behind the rule that sets aside a contrast
/// finding measured at 7:1 or more (docs/TESTING.md, "Contrast findings set aside by
/// measurement"). They draw their own images and launch no app, so they are unit tests (issue #336).
final class MeasuredContrastTests: XCTestCase {
    /// An 8-bit sRGB color.
    private typealias RGB = (red: UInt8, green: UInt8, blue: UInt8)

    /// RGBA bytes of `total` pixels: `foreground` for the first `count`, `background` for the rest.
    private func pixels(_ background: RGB, _ foreground: [(RGB, Int)], total: Int) -> [UInt8] {
        var bytes: [UInt8] = []
        var used = 0
        for (color, count) in foreground {
            for _ in 0..<count { bytes += [color.red, color.green, color.blue, 255] }
            used += count
        }
        for _ in used..<total { bytes += [background.red, background.green, background.blue, 255] }
        return bytes
    }

    func testTheWCAGFormulasFixedPoints() {
        let white = MeasuredContrast.relativeLuminance(red: 255, green: 255, blue: 255)
        let black = MeasuredContrast.relativeLuminance(red: 0, green: 0, blue: 0)
        let red = MeasuredContrast.relativeLuminance(red: 255, green: 0, blue: 0)
        XCTAssertEqual(white, 1, accuracy: 1e-9)
        XCTAssertEqual(black, 0, accuracy: 1e-9)
        XCTAssertEqual(red, 0.2126, accuracy: 1e-9)
        XCTAssertEqual(MeasuredContrast.ratio(white, black), 21, accuracy: 1e-9)
        XCTAssertEqual(MeasuredContrast.ratio(black, white), 21, accuracy: 1e-9)
        XCTAssertEqual(MeasuredContrast.ratio(red, black), 5.252, accuracy: 0.001)
    }

    /// The night red on the night mode row before and after 2026-11-19 (docs/design/tokens.md).
    func testTheNightRedOnTheNightRows() {
        let red = MeasuredContrast.relativeLuminance(red: 255, green: 0, blue: 0)
        let oldRow = MeasuredContrast.relativeLuminance(red: 0x2C, green: 0, blue: 0)
        let row = MeasuredContrast.relativeLuminance(red: 0x1C, green: 0, blue: 0)
        XCTAssertEqual(MeasuredContrast.ratio(red, oldRow), 4.74, accuracy: 0.01)
        XCTAssertEqual(MeasuredContrast.ratio(red, row), 5.00, accuracy: 0.01)
        XCTAssertLessThan(MeasuredContrast.ratio(red, row), MeasuredContrast.setAsideMinimum, "why Night Mode has its own minimum")
    }

    /// The meter scale's "-2" as the audit of Night Mode reported it: pure red on black, 5.25:1,
    /// is set aside; the secondary gray it was drawn in before, 2.85:1 under the red, is kept.
    @MainActor
    func testNightRedIsSetAsideAtTheTextMinimumAndADarkerRedIsKept() throws {
        let red = pixels((0, 0, 0), [((255, 0, 0), 500)], total: 10_000)
        XCTAssertTrue(MeasuredContrast.isNightRed(ofRGBA: red))
        let minimum = MeasuredContrast.setAsideMinimum(isEnabled: true, isNightRed: true)
        XCTAssertEqual(minimum, 4.5)
        XCTAssertGreaterThanOrEqual(try XCTUnwrap(MeasuredContrast.ratio(ofRGBA: red)), minimum)
        let dark = pixels((0, 0, 0), [((0xB0, 0, 0), 500)], total: 10_000)
        XCTAssertTrue(MeasuredContrast.isNightRed(ofRGBA: dark))
        XCTAssertEqual(try XCTUnwrap(MeasuredContrast.ratio(ofRGBA: dark)), 2.85, accuracy: 0.01)
        XCTAssertLessThan(try XCTUnwrap(MeasuredContrast.ratio(ofRGBA: dark)), minimum)
        // A disabled control keeps its own floor in Night Mode.
        XCTAssertEqual(MeasuredContrast.setAsideMinimum(isEnabled: false, isNightRed: true), 3)
    }

    /// One pixel with green or blue in it is not Night Mode's drawing, so 7:1 stays the minimum.
    @MainActor
    func testAnyOtherColorKeepsTheHigherMinimum() {
        XCTAssertTrue(MeasuredContrast.isNightRed(ofRGBA: pixels((0, 0, 0), [((255, 2, 2), 10)], total: 100)), "rounding")
        XCTAssertFalse(MeasuredContrast.isNightRed(ofRGBA: pixels((0, 0, 0), [((255, 0, 0), 10), ((255, 3, 0), 1)], total: 100)))
        XCTAssertFalse(MeasuredContrast.isNightRed(ofRGBA: pixels((0, 0, 0), [((255, 0, 0), 10), ((255, 0, 3), 1)], total: 100)))
        XCTAssertFalse(MeasuredContrast.isNightRed(ofRGBA: pixels((255, 255, 255), [((255, 0, 0), 10)], total: 100)))
        XCTAssertFalse(MeasuredContrast.isNightRed(ofRGBA: []))
        XCTAssertEqual(MeasuredContrast.setAsideMinimum(isEnabled: true, isNightRed: false), 7)
    }

    /// Text in a sheet on iPad is set aside from WCAG 2.2's minimum, as the gray values of What's in
    /// This Video, 5.27:1; a darker gray is kept, and so is that gray anywhere else.
    @MainActor
    func testGrayTextOnAnIPadSheetIsSetAsideAtTheTextMinimum() throws {
        let minimum = MeasuredContrast.setAsideMinimum(isEnabled: true, isOnPadSheet: true)
        XCTAssertEqual(minimum, 4.5)
        // The system's secondary label color over a row: #EBEBF5 at 60% on #2C2C2E.
        let gray = pixels((0x2C, 0x2C, 0x2E), [((0x9F, 0x9F, 0xA5), 500)], total: 10_000)
        let measured = try XCTUnwrap(MeasuredContrast.ratio(ofRGBA: gray))
        XCTAssertEqual(measured, 5.3, accuracy: 0.05)
        XCTAssertGreaterThanOrEqual(measured, minimum)
        XCTAssertLessThan(measured, MeasuredContrast.setAsideMinimum(isEnabled: true))
        // `.secondary` as iPadOS drew it in a popover before: #79797B, 3.2:1.
        let darker = pixels((0x2C, 0x2C, 0x2E), [((0x79, 0x79, 0x7B), 500)], total: 10_000)
        XCTAssertLessThan(try XCTUnwrap(MeasuredContrast.ratio(ofRGBA: darker)), minimum)
        XCTAssertEqual(MeasuredContrast.setAsideMinimum(isEnabled: false, isOnPadSheet: true), 3)
        XCTAssertEqual(MeasuredContrast.setAsideMinimum(isEnabled: true, isNightRed: true, isOnPadSheet: true), 4.5)
    }

    /// Only text wholly between the title bar and the sheet's lower edge can be measured.
    func testTextCutOffByASheetsEdgesIsNotMeasured() {
        let visible = CGRect(x: 100, y: 64, width: 620, height: 855)
        func text(_ minY: CGFloat, _ height: CGFloat) -> CGRect { CGRect(x: 136, y: minY, width: 229, height: height) }
        XCTAssertTrue(MeasuredContrast.isCutOff(text(927, 20.5), visible: visible), "below the lower edge")
        XCTAssertTrue(MeasuredContrast.isCutOff(text(905, 20.5), visible: visible), "cut by the lower edge")
        XCTAssertTrue(MeasuredContrast.isCutOff(text(50.25, 20.5), visible: visible), "cut by the title bar")
        XCTAssertTrue(MeasuredContrast.isCutOff(text(20, 20.5), visible: visible), "under the title bar")
        XCTAssertFalse(MeasuredContrast.isCutOff(text(64, 20.5), visible: visible), "right under the bar")
        XCTAssertFalse(MeasuredContrast.isCutOff(text(898.5, 20.9), visible: visible), "down to the edge, within rounding")
        XCTAssertFalse(MeasuredContrast.isCutOff(text(400, 20.5), visible: visible))
    }

    func testTextOnAPlainBackground() throws {
        // Black text on #EFEFF3, the "Guides" header's colors: 5% of the pixels are text.
        let bytes = pixels((0xEF, 0xEF, 0xF3), [((0, 0, 0), 500)], total: 10_000)
        let ratio = try XCTUnwrap(MeasuredContrast.ratio(ofRGBA: bytes))
        XCTAssertEqual(ratio, 18.3, accuracy: 0.1)
        XCTAssertGreaterThanOrEqual(ratio, MeasuredContrast.setAsideMinimum)
    }

    func testTheBackgroundIsTheMostCommonColorWhicheverIsLighter() throws {
        // Light text on a dark background and dark text on a light one measure the same.
        let light = try XCTUnwrap(MeasuredContrast.ratio(ofRGBA: pixels((255, 255, 255), [((0, 0, 0), 300)], total: 10_000)))
        let dark = try XCTUnwrap(MeasuredContrast.ratio(ofRGBA: pixels((0, 0, 0), [((255, 255, 255), 300)], total: 10_000)))
        XCTAssertEqual(light, 21, accuracy: 1e-9)
        XCTAssertEqual(dark, 21, accuracy: 1e-9)
    }

    func testStrayPixelsDontRaiseTheResult() throws {
        // Mid-gray text (about 4:1) with a few black pixels, fewer than 0.5% of the frame.
        let gray: RGB = (0x76, 0x76, 0x76)
        let bytes = pixels((255, 255, 255), [((0, 0, 0), 20), (gray, 600)], total: 10_000)
        let ratio = try XCTUnwrap(MeasuredContrast.ratio(ofRGBA: bytes))
        let grayOnWhite = MeasuredContrast.ratio(MeasuredContrast.relativeLuminance(red: 0x76, green: 0x76, blue: 0x76), 1)
        XCTAssertEqual(ratio, grayOnWhite, accuracy: 1e-9)
        XCTAssertLessThan(ratio, MeasuredContrast.setAsideMinimum)
    }

    func testAntiAliasedEdgesCountTowardTheLowerContrast() throws {
        // 30 full black pixels and 40 lighter edge pixels: 50 are needed, so the edge color decides.
        let edge: RGB = (0x80, 0x80, 0x80)
        let bytes = pixels((255, 255, 255), [((0, 0, 0), 30), (edge, 40)], total: 10_000)
        let ratio = try XCTUnwrap(MeasuredContrast.ratio(ofRGBA: bytes))
        XCTAssertEqual(ratio, MeasuredContrast.ratio(MeasuredContrast.relativeLuminance(red: 0x80, green: 0x80, blue: 0x80), 1), accuracy: 1e-9)
    }

    func testAFrameWithOneColorOrNoPixelsHasNoMeasurement() {
        XCTAssertNil(MeasuredContrast.ratio(ofRGBA: []))
        XCTAssertNil(MeasuredContrast.ratio(ofRGBA: pixels((10, 20, 30), [], total: 100)))
    }

    func testTooFewForegroundPixelsHaveNoMeasurement() {
        // Fewer than nine pixels differ from the background.
        XCTAssertNil(MeasuredContrast.ratio(ofRGBA: pixels((255, 255, 255), [((0, 0, 0), 5)], total: 400)))
    }

    func testAnImageIsDrawnInSRGB() throws {
        let space = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try XCTUnwrap(CGContext(
            data: nil, width: 100, height: 40, bitsPerComponent: 8, bytesPerRow: 400, space: space,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(CGColor(srgbRed: 0x1C / 255, green: 0, blue: 0, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: 100, height: 40))
        context.setFillColor(CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 1))
        context.fill(CGRect(x: 10, y: 10, width: 30, height: 10))
        let image = try XCTUnwrap(context.makeImage())
        let ratio = try XCTUnwrap(MeasuredContrast.ratio(of: image))
        XCTAssertEqual(ratio, 5.00, accuracy: 0.01)
        XCTAssertTrue(MeasuredContrast.isNightRed(image))
    }

    /// A contrast finding is set aside only by measurement: at 7:1 or more on an enabled control,
    /// and at 3:1 or more, its floor, on a control that isn't enabled (issue #142). Nothing is
    /// exempt without a measurement.
    @MainActor
    func testADisabledControlIsSetAsideOnlyAtItsFloor() {
        XCTAssertEqual(MeasuredContrast.setAsideMinimum(isEnabled: true), 7)
        XCTAssertEqual(MeasuredContrast.setAsideMinimum(isEnabled: false), 3)
        let black = MeasuredContrast.relativeLuminance(red: 0, green: 0, blue: 0)
        // Mid-gray text on black measures about 4.8:1, below the 7:1 that sets a finding aside
        // by measurement: on an enabled control, it fails.
        let gray = MeasuredContrast.relativeLuminance(red: 120, green: 120, blue: 120)
        XCTAssertLessThan(MeasuredContrast.ratio(gray, black), MeasuredContrast.setAsideMinimum(isEnabled: true))
        // The disabled color on black, 3.94:1, is set aside on a disabled control; 1.0.0's 40%
        // white on black (`#666666` at most, and less over a fill) was exempt unmeasured, and a
        // dimmer gray such as `#555555`, 2.8:1, now fails.
        let disabled = MeasuredContrast.relativeLuminance(red: 0x6B, green: 0x6B, blue: 0x6B)
        XCTAssertGreaterThanOrEqual(MeasuredContrast.ratio(disabled, black), MeasuredContrast.setAsideMinimum(isEnabled: false))
        let dim = MeasuredContrast.relativeLuminance(red: 0x55, green: 0x55, blue: 0x55)
        XCTAssertLessThan(MeasuredContrast.ratio(dim, black), MeasuredContrast.setAsideMinimum(isEnabled: false))
    }

    /// A brushed face has no most common color; its median is the metal's.
    func testTheMedianOfABrushedFaceIsItsMetal() throws {
        let face = pixels((214, 217, 221), [((190, 193, 197), 30), ((224, 227, 231), 30)], total: 101)
        let median = try XCTUnwrap(MeasuredContrast.medianColor(ofRGBA: face))
        XCTAssertTrue(median == (214, 217, 221), "\(median)")
        XCTAssertNil(MeasuredContrast.medianColor(ofRGBA: []))
    }

    /// Selected steel, `#D6D9DD`, is told from every flat fill and from the metal of a button that
    /// isn't selected; so are dark steel and brass from the flat fills of their themes.
    func testAMetalIsToldFromTheFlatFillsAndTheUnselectedMetal() {
        for color in [(214, 217, 221), (211, 214, 218), (190, 193, 197), (220, 223, 226)] {
            XCTAssertTrue(MeasuredContrast.isMetal(color, 0xD6D9DD), "\(color)")
        }
        // White, the flat `#959595`, the flat unselected fill, unselected metal, and black.
        for color in [(255, 255, 255), (149, 149, 149), (44, 44, 46), (55, 55, 57), (0, 0, 0)] {
            XCTAssertFalse(MeasuredContrast.isMetal(color, 0xD6D9DD), "\(color)")
        }
        XCTAssertTrue(MeasuredContrast.isMetal((51, 51, 53), 0x29292B))
        XCTAssertFalse(MeasuredContrast.isMetal((0, 0, 0), 0x29292B))
        XCTAssertFalse(MeasuredContrast.isMetal((28, 28, 30), 0x333336))
        XCTAssertFalse(MeasuredContrast.isMetal((255, 214, 10), 0xEDC233))
    }

    /// The label is judged at the face's worst 5%, not at its median.
    func testALabelOnABrushedFaceIsMeasuredAtTheWorstLines() throws {
        let few = pixels((214, 217, 221), [((100, 100, 100), 4)], total: 100)
        let many = pixels((214, 217, 221), [((100, 100, 100), 10)], total: 100)
        XCTAssertGreaterThan(try XCTUnwrap(MeasuredContrast.lowestRatio(ofRGBA: few, against: (0, 0, 0))), 14)
        XCTAssertLessThan(try XCTUnwrap(MeasuredContrast.lowestRatio(ofRGBA: many, against: (0, 0, 0))), 7)
        XCTAssertNil(MeasuredContrast.lowestRatio(ofRGBA: [], against: (0, 0, 0)))
    }
}
