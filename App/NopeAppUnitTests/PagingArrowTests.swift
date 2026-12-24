import SwiftUI
import Testing

@testable import NopeUI

/// The arrow keys that page the viewer and Quick Start (issue #145).
@MainActor
struct PagingArrowTests {
    @Test func onlyTheLeftAndRightArrowsPage() {
        #expect(PagingArrow(key: .leftArrow, modifiers: []) == .left)
        #expect(PagingArrow(key: .rightArrow, modifiers: []) == .right)
        #expect(PagingArrow(key: .upArrow, modifiers: []) == nil)
        #expect(PagingArrow(key: .space, modifiers: []) == nil)
    }

    @Test func anArrowWithAModifierKeyIsLeftToTheSystem() {
        for modifier: EventModifiers in [.command, .option, .control, .shift, [.shift, .numericPad]] {
            #expect(PagingArrow(key: .leftArrow, modifiers: modifier) == nil)
        }
        #expect(PagingArrow(key: .leftArrow, modifiers: [.numericPad, .capsLock]) == .left)
    }

    @Test func theNextPageIsOnTheTrailingSide() {
        #expect(PagingArrow.right.offset(isRightToLeft: false) == 1)
        #expect(PagingArrow.left.offset(isRightToLeft: false) == -1)
        #expect(PagingArrow.right.offset(isRightToLeft: true) == -1)
        #expect(PagingArrow.left.offset(isRightToLeft: true) == 1)
    }
}
