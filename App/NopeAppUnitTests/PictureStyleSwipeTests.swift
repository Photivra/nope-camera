import Foundation
import NopeCore
import Testing

@testable import NopeUI

/// The horizontal swipe on the picture that steps through picture styles (issue #362, plan 4.4).
@MainActor
struct PictureStyleSwipeTests {
    @Test func aLongSidewaysSwipeIsAStep() {
        #expect(PictureStyleSwipe.step(width: -60, height: 10, minimumDistance: 60) == .next)
        #expect(PictureStyleSwipe.step(width: 80, height: -20, minimumDistance: 60) == .previous)
    }

    @Test func aShortOrMostlyVerticalSwipeIsNoStep() {
        #expect(PictureStyleSwipe.step(width: -59, height: 0, minimumDistance: 60) == nil)
        #expect(PictureStyleSwipe.step(width: 70, height: 70, minimumDistance: 60) == nil)
        #expect(PictureStyleSwipe.step(width: 70, height: -90, minimumDistance: 60) == nil)
    }

    @Test func withStylesTheSwipeChoosesTheNextOne() {
        var library = PictureStyleLibrary(capacity: 25)
        let id = PictureStyleID(rawValue: UUID())
        _ = library.importFiles([PictureStyleFile(fileName: "Warm.cube", data: PictureStylesTextTests.identityCube)]) { id }
        #expect(PictureStyleSwipe.outcome(of: .next, library: library, current: nil, showsHint: true) == .choose(id))
        #expect(PictureStyleSwipe.outcome(of: .next, library: library, current: id, showsHint: true) == .choose(nil))
        #expect(PictureStyleSwipe.outcome(of: .previous, library: library, current: nil, showsHint: false) == .choose(id))
    }

    @Test func withNoStyleTurnedOnTheSwipeShowsTheHintIfTheAppDoes() {
        var library = PictureStyleLibrary(capacity: 25)
        #expect(PictureStyleSwipe.outcome(of: .next, library: library, current: nil, showsHint: true) == .showHint)
        #expect(PictureStyleSwipe.outcome(of: .next, library: library, current: nil, showsHint: false) == .none)
        let id = PictureStyleID(rawValue: UUID())
        _ = library.importFiles([PictureStyleFile(fileName: "Warm.cube", data: PictureStylesTextTests.identityCube)]) { id }
        library.setEnabled(id, false)
        #expect(PictureStyleSwipe.outcome(of: .previous, library: library, current: nil, showsHint: true) == .showHint)
    }
}
