import Foundation
import SwiftUI
import Testing

@testable import NopeUI

/// The night back button's swipe (items 30 and 35 of the 1.1 bug list): a drag from the leading
/// edge goes back in Night Mode, as the system back button's swipe does.
@MainActor
struct NightBarBackTests {
    @Test func theEdgeAndTheDistanceAreNamed() {
        #expect(NightBarBack.edgeWidth == 24)
        #expect(NightBarBack.swipeDistance == 80)
    }

    @Test func aDragFromTheEdgeAcrossGoesBack() {
        #expect(NightBarBack.isBackSwipe(start: CGPoint(x: 4, y: 300), translation: CGSize(width: 200, height: 10), width: 400, isRightToLeft: false))
        #expect(NightBarBack.isBackSwipe(start: CGPoint(x: 24, y: 300), translation: CGSize(width: 80, height: 0), width: 400, isRightToLeft: false))
    }

    @Test func aDragFromFurtherInDoesNot() {
        #expect(!NightBarBack.isBackSwipe(start: CGPoint(x: 25, y: 300), translation: CGSize(width: 200, height: 0), width: 400, isRightToLeft: false))
    }

    @Test func aShortDragDoesNot() {
        #expect(!NightBarBack.isBackSwipe(start: CGPoint(x: 4, y: 300), translation: CGSize(width: 79, height: 0), width: 400, isRightToLeft: false))
    }

    @Test func aDragTowardTheLeadingEdgeDoesNot() {
        #expect(!NightBarBack.isBackSwipe(start: CGPoint(x: 4, y: 300), translation: CGSize(width: -200, height: 0), width: 400, isRightToLeft: false))
    }

    @Test func aDragMoreDownThanAcrossDoesNot() {
        #expect(!NightBarBack.isBackSwipe(start: CGPoint(x: 4, y: 300), translation: CGSize(width: 100, height: 120), width: 400, isRightToLeft: false))
    }

    @Test func rightToLeftTheSwipeStartsAtTheRightEdgeAndMovesLeft() {
        #expect(NightBarBack.isBackSwipe(start: CGPoint(x: 396, y: 300), translation: CGSize(width: -200, height: 0), width: 400, isRightToLeft: true))
        #expect(!NightBarBack.isBackSwipe(start: CGPoint(x: 4, y: 300), translation: CGSize(width: 200, height: 0), width: 400, isRightToLeft: true))
        #expect(!NightBarBack.isBackSwipe(start: CGPoint(x: 370, y: 300), translation: CGSize(width: -200, height: 0), width: 400, isRightToLeft: true))
    }

    @Test func theBackNameIsInTheCatalog() {
        #expect(String(localized: NightBarText.back) == "Back")
    }
}
