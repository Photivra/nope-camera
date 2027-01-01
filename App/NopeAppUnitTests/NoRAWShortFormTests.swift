import CoreGraphics
import Foundation
import Testing

@testable import NopeUI

/// The struck "RAW" that a lens button shows for "No RAW" (issue #266).
struct NoRAWShortFormTests {
    @Test func theLineIsThickerWithBoldText() {
        #expect(NoRAWStrike.lineWidth(isBoldText: false) == 1.5)
        #expect(NoRAWStrike.lineWidth(isBoldText: true) == 2)
    }

    @Test func theLineRisesAt27DegreesThroughTheWordsMiddle() {
        let frame = CGRect(x: 10, y: 20, width: 26, height: 13), ends = NoRAWStrike.ends(in: frame)
        #expect(abs((ends.start.x + ends.end.x) / 2 - frame.midX) < 1e-9)
        #expect(abs((ends.start.y + ends.end.y) / 2 - frame.midY) < 1e-9)
        #expect(abs(atan2(ends.start.y - ends.end.y, ends.end.x - ends.start.x) * 180 / .pi - 27) < 1e-9)
        #expect(ends.start.x < ends.end.x && ends.start.y > ends.end.y)
    }

    /// At the default text size the word is 13 points high and 26 wide: the line ends inside its frame.
    @Test func theLineStaysInTheWordsFrame() {
        let frame = CGRect(x: 0, y: 0, width: 26, height: 13), ends = NoRAWStrike.ends(in: frame)
        #expect(frame.insetBy(dx: 1, dy: 1).contains(ends.start) && frame.insetBy(dx: 1, dy: 1).contains(ends.end))
    }

    @Test func anEmptyFrameGivesAPoint() {
        let ends = NoRAWStrike.ends(in: CGRect(x: 5, y: 6, width: 0, height: 0))
        #expect(ends.start == CGPoint(x: 5, y: 6))
        #expect(ends.end == CGPoint(x: 5, y: 6))
    }
}
