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
        func accepts(_ y: CGFloat) -> Bool {
            CleanViewSwipeArea.accepts(start: CGPoint(x: 40, y: y), pictureTop: 120, bottomEdge: 874, controls: [CGRect]())
        }
        // Above the picture: the status line and the system's swipes from the top edge.
        #expect(!accepts(0))
        #expect(!accepts(119.5))
        #expect(accepts(120))
        #expect(accepts(849.9))
        // The bottom 24 points are the system's Home gesture's.
        #expect(!accepts(850))
        #expect(!accepts(873))
    }

    /// An unavailable control (the shutter while the camera is paused, a disabled lens, Q or
    /// drive word) takes no touch, so the layer behind it would: the area leaves every control's
    /// frame out, and takes the space between them.
    @Test func theAreaLeavesEveryControlOut() {
        let shutter = CGRect(x: 165, y: 740, width: 72, height: 72)
        let quick = CGRect(x: 300, y: 754, width: 44, height: 44)
        func accepts(_ x: CGFloat, _ y: CGFloat) -> Bool {
            CleanViewSwipeArea.accepts(
                start: CGPoint(x: x, y: y), pictureTop: 120, bottomEdge: 874, controls: [shutter, quick])
        }
        #expect(!accepts(201, 776))
        #expect(!accepts(165, 740))
        #expect(!accepts(322, 776))
        #expect(accepts(164, 776))
        #expect(accepts(270, 776))
        #expect(accepts(201, 739))
        // Nothing measured yet: nothing is left out.
        #expect(CleanViewSwipeEdges().controls.isEmpty)
        #expect(CleanViewSwipeArea.accepts(start: CGPoint(x: 201, y: 776), pictureTop: 120, bottomEdge: 874, controls: [CGRect]()))
    }
}
