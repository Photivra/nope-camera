import CoreGraphics
import SwiftUI
import Testing

@testable import NopeUI

/// The rules of the picture's one owner (``PictureOverlay``; docs/design/BUILD-SPEC.md, 3.1):
/// what is measured first, the order aids are removed in, the turned size and where Lock goes.
@MainActor
struct PictureOverlayTests {
    @Test func aidsAreRemovedReadoutFirstThenHistogramThenZebraLineThenLegend() {
        let order = AidsArrangement.removalOrder(shown: .all, showsLegend: true)
        #expect(order == [
            AidsArrangement(parts: .all, showsLegend: true),
            AidsArrangement(parts: [.histogram, .zebraLine], showsLegend: true),
            AidsArrangement(parts: [.zebraLine], showsLegend: true),
            AidsArrangement(parts: [], showsLegend: true),
            AidsArrangement(parts: [], showsLegend: false),
        ])
        #expect(order.last?.isEmpty == true)
    }

    @Test func arrangementsThatRepeatAreLeftOut() {
        let order = AidsArrangement.removalOrder(shown: [.histogram], showsLegend: false)
        #expect(order == [AidsArrangement(parts: [.histogram], showsLegend: false), AidsArrangement(parts: [], showsLegend: false)])
        #expect(AidsArrangement.removalOrder(shown: [], showsLegend: false) == [AidsArrangement(parts: [], showsLegend: false)])
    }

    @Test func theTopRowsComeFirstThenTheBottomStackThenTheAids() {
        // 300 points: the top rows take 60, the bottom stack 200 of the 232 left, the aids the 24
        // left after the gaps, though they want 100.
        let heights = PictureRowsLayout.heights(in: 300, gap: 8) { index, offered in
            switch index {
            case 0: 60
            case 3: min(200, offered)
            default: min(100, offered)
            }
        }
        #expect(heights.top == 60)
        #expect(heights.bottom == 200)
        #expect(heights.aids == 24)
        #expect(heights.aidsRoom == 24)
    }

    @Test func anEmptyRowTakesNoGap() {
        let heights = PictureRowsLayout.heights(in: 100, gap: 8) { index, _ in index == 1 ? 40 : 0 }
        #expect(heights.top == 0)
        #expect(heights.bottom == 0)
        #expect(heights.aids == 40)
    }

    @Test func aBottomStackTallerThanTheSpaceIsHeldToIt() {
        let heights = PictureRowsLayout.heights(in: 100, gap: 8) { index, _ in index == 0 ? 30 : 500 }
        #expect(heights.top == 30)
        #expect(heights.bottom == 62)
        #expect(heights.aids == 0)
    }

    @Test func theMiddlesContentKeepsItsRoomBeforeTheAids() {
        // A 111-point countdown in 300 points with 60 points of top rows and nothing at the
        // bottom: the aids get 300 - 68 - 119 = 113 points of room.
        let heights = PictureRowsLayout.heights(in: 300, gap: 8, middle: 111) { index, offered in
            index == 0 ? 60 : (index == 1 ? min(200, offered) : 0)
        }
        #expect(heights.aidsRoom == 113)
        #expect(heights.aids == 113)
    }

    @Test func theCoveredEdgesAreTakenOffAndTheSizeTurnsSideways() {
        let region = PictureOverlay<EmptyView, EmptyView, EmptyView, EmptyView>.uncoveredSize(
            of: CGSize(width: 375, height: 500), insets: EdgeInsets(top: 0, leading: 0, bottom: 52, trailing: 0))
        #expect(region == CGSize(width: 375, height: 448))
        #expect(PictureOverlay<EmptyView, EmptyView, EmptyView, EmptyView>.uprightSize(of: region, rotation: .portrait) == region)
        #expect(
            PictureOverlay<EmptyView, EmptyView, EmptyView, EmptyView>.uprightSize(of: region, rotation: .landscapeLeft)
                == CGSize(width: 448, height: 375))
        let none = PictureOverlay<EmptyView, EmptyView, EmptyView, EmptyView>.uncoveredSize(
            of: CGSize(width: 100, height: 100), insets: EdgeInsets(top: 0, leading: 80, bottom: 0, trailing: 80))
        #expect(none.width == 0)
    }

    @Test func lockStaysInsideTheFreeMiddle() {
        let side = FocusSquareLayer.side
        let area = CGRect(x: 0, y: 150, width: 400, height: 200)
        // A tap above the middle: Lock comes down into it.
        let high = FocusSquareLayer.lockPosition(square: CGPoint(x: 10, y: 20), area: area)
        #expect(high.y >= area.minY)
        #expect(high.x == side)
        // A tap near the middle's lower edge: Lock goes above the square.
        let low = FocusSquareLayer.lockPosition(square: CGPoint(x: 200, y: 340), area: area)
        #expect(low.y == 340 - side)
        // A tap in the middle: Lock is below the square.
        let middle = FocusSquareLayer.lockPosition(square: CGPoint(x: 200, y: 200), area: area)
        #expect(middle == CGPoint(x: 200, y: 200 + side))
    }
}
