import CoreGraphics
import Testing

@testable import NopeUI

/// The clean-view swipe rule, shared by the picture and the empty area around the controls, and
/// where the empty area's swipe may start (issue #166; `docs/design/release-1.1.md`, 30.1).
@MainActor
struct CleanViewSwipeTests {
    @Test func aLongVerticalMovementIsASwipeWithItsDirection() {
        #expect(ViewfinderTouches.cleanViewSwipe(CGSize(width: 0, height: 60)) == 60)
        #expect(ViewfinderTouches.cleanViewSwipe(CGSize(width: 10, height: -120)) == -120)
        #expect(ViewfinderTouches.cleanViewSwipe(CGSize(width: -59, height: 60)) == 60)
    }

    @Test func aShortOrSidewaysMovementIsNoSwipe() {
        #expect(ViewfinderTouches.cleanViewSwipe(CGSize(width: 0, height: 59.9)) == nil)
        #expect(ViewfinderTouches.cleanViewSwipe(CGSize(width: 0, height: -59.9)) == nil)
        #expect(ViewfinderTouches.cleanViewSwipe(CGSize(width: 80, height: 80)) == nil)
        #expect(ViewfinderTouches.cleanViewSwipe(CGSize(width: -200, height: 70)) == nil)
        #expect(ViewfinderTouches.cleanViewSwipe(.zero) == nil)
    }

    @Test func theDistanceIsThePicturesSixtyPoints() {
        #expect(ViewfinderTouches.swipeDistance == 60)
        #expect(CleanViewSwipeArea.bottomMargin == 24)
    }

    @Test func theAreaStartsAtThePicturesTopAndLeavesTheBottomMargin() {
        let top: CGFloat = 120
        let bottom: CGFloat = 874
        // Above the picture: the status line and the system's swipes from the top edge.
        #expect(!CleanViewSwipeArea.accepts(startY: 0, pictureTop: top, bottomEdge: bottom))
        #expect(!CleanViewSwipeArea.accepts(startY: 119.5, pictureTop: top, bottomEdge: bottom))
        #expect(CleanViewSwipeArea.accepts(startY: 120, pictureTop: top, bottomEdge: bottom))
        #expect(CleanViewSwipeArea.accepts(startY: 849.9, pictureTop: top, bottomEdge: bottom))
        // The bottom 24 points are the system's Home gesture's.
        #expect(!CleanViewSwipeArea.accepts(startY: 850, pictureTop: top, bottomEdge: bottom))
        #expect(!CleanViewSwipeArea.accepts(startY: 873, pictureTop: top, bottomEdge: bottom))
    }
}
