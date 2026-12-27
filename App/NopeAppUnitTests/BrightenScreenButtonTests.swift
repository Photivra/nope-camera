import SwiftUI
import Testing

@testable import NopeUI

/// The message on the dimmed screen stays clear of the running mode card (issue #415).
@MainActor
struct BrightenScreenButtonTests {
    /// The closed iPhone Duo's window.
    private let area = CGSize(width: 466, height: 678)

    /// The message, about as large as at the default text size.
    private let message = CGSize(width: 380, height: 90)

    /// The offset for a card's frame, or without a card.
    private func offset(_ card: CGRect?) -> CGFloat {
        BrightenScreenButton.messageOffset(message: message, area: area, card: card)
    }

    @Test func theMessageIsInTheMiddleWithNothingInTheWay() {
        // In the middle it covers 294 to 384.
        #expect(offset(nil) == 0)
        #expect(offset(CGRect(x: 16, y: 392, width: 434, height: 80)) == 0, "8 points below it")
        #expect(offset(CGRect(x: 16, y: 200, width: 434, height: 86)) == 0, "8 points above it")
        #expect(offset(CGRect(x: 430, y: 300, width: 30, height: 200)) == 0, "beside it")
    }

    @Test func theMessageMovesAboveTheCard() {
        // It ends 8 points above the card: 340 - 8 - 90 = 242, 52 above the middle's 294.
        #expect(offset(CGRect(x: 16, y: 340, width: 434, height: 120)) == -52)
        #expect(offset(CGRect(x: 16, y: 391, width: 434, height: 80)) == -1)
    }

    @Test func theMessageStaysOnTheScreen() {
        // No room above a card this tall: 16 points from the top, no higher, 278 above the middle's 294.
        #expect(offset(CGRect(x: 16, y: 40, width: 434, height: 400)) == -278)
        // A message taller than the screen isn't pushed down.
        #expect(
            BrightenScreenButton.messageOffset(
                message: CGSize(width: 380, height: 700), area: area, card: CGRect(x: 16, y: 40, width: 434, height: 400)) == 0)
    }

    @Test func theFirstCardIsReported() {
        var card: Anchor<CGRect>? = ModeCardBounds.defaultValue
        ModeCardBounds.reduce(value: &card) { nil }
        #expect(card == nil)
    }
}
