import CoreGraphics
import Testing

@testable import NopeUI

/// The struck "RAW" short form of "No RAW" and the inset (issue #266; docs/design/release-1.2.md,
/// sections 2.1 and 2.2).
struct NoRAWShortFormTests {
    @Test func uprightTheItemSaysNoRAWInWords() {
        #expect(NoRAWForm.resolve(isSideways: false) == .words)
    }

    @Test func sidewaysTheItemUsesTheStruckRAW() {
        #expect(NoRAWForm.resolve(isSideways: true) == .struck)
    }

    @Test func theInsetIsFourPoints() {
        #expect(NopeSpace.noRAWInset == 4)
        #expect(NopeSpace.additional.contains { $0.name == "noRAWInset" && $0.value == 4 })
    }

    @Test func theLineIsThickerWithBoldText() {
        #expect(NoRAWStrike.lineWidth(isBoldText: false) == 1.5)
        #expect(NoRAWStrike.lineWidth(isBoldText: true) == 2)
    }

    @Test func theLineRunsFromTheLowerLeftToTheUpperRightAPointPastEachCorner() {
        // A 3-4-5 frame: one point along the line is 0.6 across and 0.8 up.
        let ends = NoRAWStrike.ends(in: CGRect(x: 10, y: 20, width: 30, height: 40))
        #expect(abs(ends.start.x - 9.4) < 1e-9)
        #expect(abs(ends.start.y - 60.8) < 1e-9)
        #expect(abs(ends.end.x - 40.6) < 1e-9)
        #expect(abs(ends.end.y - 19.2) < 1e-9)
    }

    @Test func anEmptyFrameGivesItsCorners() {
        let ends = NoRAWStrike.ends(in: CGRect(x: 5, y: 6, width: 0, height: 0))
        #expect(ends.start == CGPoint(x: 5, y: 6))
        #expect(ends.end == CGPoint(x: 5, y: 6))
    }
}
