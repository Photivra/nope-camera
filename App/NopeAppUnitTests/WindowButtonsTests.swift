import SwiftUI
import Testing

@testable import NopeUI

/// Where a line of the camera's status starts beside iPadOS's window buttons.
struct WindowButtonsTests {
    /// The corner the buttons take and the window's rounding, as iPadOS 27.2 gives them.
    private static let corner = CGSize(width: 66, height: 53)
    private static let rounding = CGSize(width: 32, height: 32)

    @Test func theLargerUpperCornerHoldsTheButtons() {
        let leading = WindowButtons(leadingCorner: Self.corner, trailingCorner: Self.rounding)
        #expect(leading.leading == Self.corner && leading.trailing == .zero)
        // The app right to left on a system that isn't.
        let trailing = WindowButtons(leadingCorner: Self.rounding, trailingCorner: Self.corner)
        #expect(trailing.leading == .zero && trailing.trailing == Self.corner)
        // Full screen, and an iPhone: the rounding moves nothing.
        #expect(WindowButtons(leadingCorner: Self.rounding, trailingCorner: Self.rounding) == WindowButtons())
    }

    @Test func aLineStartsBesideTheButtonsOnlyWhereTheyCoverIt() {
        let buttons = WindowButtons(leadingCorner: Self.corner, trailingCorner: Self.rounding)
        #expect(buttons.insets(start: 19, end: 100, top: 24) == EdgeInsets(top: 0, leading: 47, bottom: 0, trailing: 0))
        // A line that starts beside them, or is drawn under them.
        #expect(buttons.insets(start: 66, end: 100, top: 24) == EdgeInsets())
        #expect(buttons.insets(start: 77, end: 0, top: 24) == EdgeInsets())
        #expect(buttons.insets(start: 19, end: 100, top: 53) == EdgeInsets())
        #expect(WindowButtons().insets(start: 0, end: 0, top: 0) == EdgeInsets())
    }

    @Test func aLineEndsBesideButtonsAtItsTrailingEnd() {
        let buttons = WindowButtons(leadingCorner: Self.rounding, trailingCorner: Self.corner)
        #expect(buttons.insets(start: 16, end: 16, top: 18) == EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 50))
        #expect(buttons.insets(start: 16, end: 117, top: 18) == EdgeInsets())
        #expect(buttons.insets(start: 16, end: 16, top: 60) == EdgeInsets())
    }
}
