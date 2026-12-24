import CoreGraphics
import Testing

@testable import NopeUI

/// When a sheet's large title wraps (issue #285). The widths of "What's in This Photo" are the
/// ones measured in the large title's font on the iOS 26.5 Simulator.
@Suite("Sheet title fit")
struct SheetTitleFitTests {
    @Test("A title that fits its line stays the system's", arguments: [(323, 375), (360, 402), (562, 820)])
    func fits(titleWidth: Int, sheetWidth: Int) {
        #expect(!SheetTitleFit.needsMoreLines(titleWidth: CGFloat(titleWidth), sheetWidth: CGFloat(sheetWidth)))
    }

    @Test("A title wider than its line wraps", arguments: [(323, 320), (360, 375), (379, 402), (562, 402)])
    func wraps(titleWidth: Int, sheetWidth: Int) {
        #expect(SheetTitleFit.needsMoreLines(titleWidth: CGFloat(titleWidth), sheetWidth: CGFloat(sheetWidth)))
    }

    @Test("The line ends at the margins")
    func margins() {
        let line = 402 - 2 * SheetTitleFit.margin
        #expect(!SheetTitleFit.needsMoreLines(titleWidth: line, sheetWidth: 402))
        #expect(SheetTitleFit.needsMoreLines(titleWidth: line + 1, sheetWidth: 402))
    }

    @Test("Nothing changes until both widths are measured", arguments: [(0, 402), (562, 0), (0, 0)])
    func unmeasured(titleWidth: Int, sheetWidth: Int) {
        #expect(!SheetTitleFit.needsMoreLines(titleWidth: CGFloat(titleWidth), sheetWidth: CGFloat(sheetWidth)))
    }
}
