import SwiftUI

// Which way an arrow key pages the viewer and Quick Start (issue #145). App logic under the
// coverage gate (App/NopeUI/Logic/).

/// A left or right arrow key that shows the page before or after.
enum PagingArrow: Equatable {
    /// The left arrow.
    case left

    /// The right arrow.
    case right

    /// The arrow of a key press, or `nil` for any other key and for an arrow held with Command,
    /// Option, Control or Shift, which belongs to the system. The system marks the arrows
    /// themselves as keypad keys, so that mark and Caps Lock don't count.
    ///
    /// - Parameters:
    ///   - key: The key.
    ///   - modifiers: The modifier keys held.
    init?(key: KeyEquivalent, modifiers: EventModifiers) {
        guard modifiers.isDisjoint(with: [.command, .option, .control, .shift]) else { return nil }
        switch key {
        case .leftArrow: self = .left
        case .rightArrow: self = .right
        default: return nil
        }
    }

    /// The pages to move by: 1 for the next page, -1 for the one before. Right to left, the next
    /// page is on the left.
    ///
    /// - Parameter isRightToLeft: Whether the layout is right to left.
    /// - Returns: 1 or -1.
    func offset(isRightToLeft: Bool) -> Int {
        (self == .right) == isRightToLeft ? -1 : 1
    }
}
