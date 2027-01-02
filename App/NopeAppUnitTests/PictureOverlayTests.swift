import CoreGraphics
import SwiftUI
import Testing

@testable import NopeUI

/// The rules of the picture's one owner (``PictureOverlay``; docs/design/BUILD-SPEC.md, 3.1):
/// what is measured first, the order aids are removed in, the turned size and where Lock goes.
@MainActor
struct PictureOverlayTests {
    @Test func aidsAreRemovedReadoutFirstThenHistogramVectorscopeWaveformZebraLineThenLegend() {
        let order = AidsArrangement.removalOrder(shown: .all, showsLegend: true)
        #expect(order == [
            AidsArrangement(parts: .all, showsLegend: true),
            AidsArrangement(parts: [.histogram, .waveform, .vectorscope, .zebraLine], showsLegend: true),
            AidsArrangement(parts: [.waveform, .vectorscope, .zebraLine], showsLegend: true),
            AidsArrangement(parts: [.waveform, .zebraLine], showsLegend: true),
            AidsArrangement(parts: [.zebraLine], showsLegend: true),
            AidsArrangement(parts: [], showsLegend: true),
            AidsArrangement(parts: [], showsLegend: false),
        ])
        #expect(order.last?.isEmpty == true)
    }

    @Test func movedOverlaysAreNeverInTheAidsRow() {
        let three: LiveAidsPanel.Parts = [.histogram, .readout, .zebraLine]
        let order = AidsArrangement.removalOrder(shown: three, showsLegend: true, moved: [.histogram, .falseColorLegend])
        #expect(order == [
            AidsArrangement(parts: [.readout, .zebraLine], showsLegend: false),
            AidsArrangement(parts: [.zebraLine], showsLegend: false),
            AidsArrangement(parts: [], showsLegend: false),
        ])
        let readoutMoved = AidsArrangement.removalOrder(shown: three, showsLegend: true, moved: [.liveReadout])
        #expect(readoutMoved.first == AidsArrangement(parts: [.histogram, .zebraLine], showsLegend: true))
        // A moved waveform or vectorscope leaves the row too (issue #417).
        let scopesMoved = AidsArrangement.removalOrder(shown: .all, showsLegend: false, moved: [.waveform, .vectorscope])
        #expect(scopesMoved.first == AidsArrangement(parts: three, showsLegend: false))
        let waveformMoved = AidsArrangement.removalOrder(shown: [.waveform, .vectorscope], showsLegend: false, moved: [.waveform])
        #expect(waveformMoved == [
            AidsArrangement(parts: [.vectorscope], showsLegend: false), AidsArrangement(parts: [], showsLegend: false),
        ])
    }

    @Test func theReadoutLeavesTheRowsPaddingAndAMovedOverlaysMargins() {
        #expect(PictureOverlay<EmptyView, EmptyView, EmptyView, EmptyView>.readoutRoom(inWidth: 402) == 377)
        #expect(PictureOverlay<EmptyView, EmptyView, EmptyView, EmptyView>.readoutRoom(inWidth: 10) == 0)
    }

    /// A room measured before the space shrank doesn't let the aids be wider or taller than the
    /// space now (Q open, the iPhone turned on its side).
    @Test func theAidsRoomIsNoLargerThanTheSpaceNow() {
        typealias Overlay = PictureOverlay<EmptyView, EmptyView, EmptyView, EmptyView>
        let upright = CGSize(width: 208, height: 402)
        #expect(Overlay.currentRoom(measured: CGSize(width: 520, height: 282), in: upright) == CGSize(width: 192, height: 282))
        #expect(Overlay.currentRoom(measured: CGSize(width: 192, height: 500), in: upright) == CGSize(width: 192, height: 386))
        #expect(Overlay.currentRoom(measured: CGSize(width: 100, height: 100), in: .zero) == .zero)
        #expect(Overlay.currentRoom(measured: nil, in: upright) == nil)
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

    @Test func theMiddlesContentKeepsItsRoomBeforeABottomStackThatScrolls() {
        // A 111-point countdown in 300 points with 60 points of top rows and a bottom stack that
        // would take every point it is offered (it scrolls): the bottom stack's room is 300 - 68
        // - 119 = 113 points, so the countdown keeps its 111 points and a gap above the stack.
        let heights = PictureRowsLayout.heights(in: 300, gap: 8, middle: 111) { index, offered in
            index == 0 ? 60 : (index == 3 ? offered : 0)
        }
        #expect(heights.bottomRoom == 113)
        #expect(heights.bottom == 113)
        #expect(heights.aidsRoom == 0)
        #expect(300 - heights.top - 8 - heights.bottom - 8 >= 111)
        // With nothing in the middle the bottom stack may take all that is under the top rows.
        let empty = PictureRowsLayout.heights(in: 300, gap: 8) { index, offered in index == 0 ? 60 : (index == 3 ? offered : 0) }
        #expect(empty.bottomRoom == 232)
        #expect(empty.bottom == 232)
    }

    @Test func theFirstArrangementThatFitsIsShown() {
        let order = AidsArrangement.removalOrder(shown: .all, showsLegend: true)
        let nothing = AidsArrangement(parts: [], showsLegend: false)
        var sizes: [AidsArrangement: CGSize] = [:]
        for (index, arrangement) in order.enumerated() {
            sizes[arrangement] = CGSize(width: 300, height: CGFloat(100 - index * 20))
        }
        // 70 points high fits the third arrangement (60) but not the second (80).
        #expect(AidsArrangement.firstFitting(order, sizes: sizes, room: CGSize(width: 300, height: 70)) == order[2])
        // Half a point of slack for fractional frames, no more.
        #expect(AidsArrangement.firstFitting(order, sizes: sizes, room: CGSize(width: 299.5, height: 99.5)) == order[0])
        #expect(AidsArrangement.firstFitting(order, sizes: sizes, room: CGSize(width: 299.4, height: 100)) == nothing)
        // Before the room is measured, and when nothing is measured, nothing is shown.
        #expect(AidsArrangement.firstFitting(order, sizes: sizes, room: nil) == nothing)
        #expect(AidsArrangement.firstFitting(order, sizes: [:], room: CGSize(width: 300, height: 300)) == nothing)
    }

    @Test func contentScrollsOnlyWhenMoreThanHalfAPointTaller() {
        #expect(!ScrollingWhenTaller<EmptyView>.scrolls(contentHeight: 100.5, room: 100))
        #expect(ScrollingWhenTaller<EmptyView>.scrolls(contentHeight: 100.6, room: 100))
        #expect(!ScrollingWhenTaller<EmptyView>.scrolls(contentHeight: 40, room: 100))
    }

    @Test func theMiddleRowsFrameTurnsWithTheRows() {
        let region = CGRect(x: 10, y: 20, width: 50, height: 100)
        let topStrip = CGRect(x: 0, y: 0, width: 100, height: 10)
        // Upright, the frame only moves to the region.
        let upright = PictureOverlay<EmptyView, EmptyView, EmptyView, EmptyView>.cameraFrame(
            ofUpright: CGRect(x: 0, y: 0, width: 50, height: 10), in: region, rotation: .portrait)
        #expect(upright.equalTo(CGRect(x: 10, y: 20, width: 50, height: 10)))
        // Turned a quarter clockwise, the rows' top is along the region's trailing side ...
        let left = PictureOverlay<EmptyView, EmptyView, EmptyView, EmptyView>.cameraFrame(
            ofUpright: topStrip, in: region, rotation: .landscapeLeft)
        #expect(abs(left.minX - 50) < 0.001 && abs(left.maxX - 60) < 0.001)
        #expect(abs(left.minY - 20) < 0.001 && abs(left.maxY - 120) < 0.001)
        // ... and a quarter counterclockwise, along its leading side.
        let right = PictureOverlay<EmptyView, EmptyView, EmptyView, EmptyView>.cameraFrame(
            ofUpright: topStrip, in: region, rotation: .landscapeRight)
        #expect(abs(right.minX - 10) < 0.001 && abs(right.maxX - 20) < 0.001)
        #expect(abs(right.minY - 20) < 0.001 && abs(right.maxY - 120) < 0.001)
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

    @Test func lockStaysInsideANarrowMiddle() {
        // With the iPhone on its side the free middle can be narrower than two squares: Lock,
        // turned upright (44 by 78 points on screen), stays inside its sides, top and bottom.
        let area = CGRect(x: 26, y: 120, width: 90, height: 400)
        let turned = CGSize(width: 44, height: 78)
        let lock = FocusSquareLayer.lockPosition(square: CGPoint(x: 30, y: 136), area: area, lockSize: turned)
        #expect(lock.x - 22 >= area.minX && lock.x + 22 <= area.maxX)
        #expect(lock.y - 39 >= area.minY && lock.y + 39 <= area.maxY)
        // Turned, Lock still clears the square.
        let clear = FocusSquareLayer.lockPosition(square: CGPoint(x: 70, y: 200), area: area, lockSize: turned)
        #expect(abs(clear.y - 200) - 39 >= FocusSquareLayer.side / 2)
        // Wider than the area: centered.
        let wide = FocusSquareLayer.lockPosition(square: CGPoint(x: 30, y: 300), area: area, lockSize: CGSize(width: 120, height: 44))
        #expect(wide.x == area.midX)
        // Taller than the area: at its top.
        let flat = CGRect(x: 0, y: 100, width: 400, height: 30)
        #expect(FocusSquareLayer.lockPosition(square: CGPoint(x: 200, y: 110), area: flat).y == flat.minY + 22)
        #expect(FocusSquareLayer.clamped(5, 10, 0) == nil)
    }
}
