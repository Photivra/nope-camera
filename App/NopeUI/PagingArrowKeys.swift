import SwiftUI

/// Pages with the left and right arrow keys of a hardware keyboard, for the Last Photo viewer and
/// Quick Start (issue #145).
///
/// On iPad the arrow keys never reach a button's `keyboardShortcut`: they arrive only at the view
/// that has the keyboard's focus (docs/TESTING.md, "The arrow keys on iPad"). So the pages take that
/// focus when they appear, without a ring, and handle the arrows there. The buttons beside the pages
/// keep their own place in the focus order.
///
/// An arrow with no page
/// that way is handled too: left to the system on the first page, the next arrow did nothing on the
/// iPad Simulator. This is the keyboard's focus, not VoiceOver's.
struct PagingArrowKeys: ViewModifier {
    /// Whether a sheet covers the pages. The sheet takes the keyboard's focus; if the pages had it,
    /// they take it back when the sheet closes.
    let isCovered: Bool

    /// Moves by 1 for the next page or -1 for the one before; does nothing where there is none.
    let move: (Int) -> Void

    /// Whether the pages have the keyboard's focus.
    @FocusState private var isFocused: Bool

    /// Whether the pages had the focus when a sheet covered them.
    @State private var returnsFocus = false

    /// The layout direction: the next page is on the trailing side.
    @Environment(\.layoutDirection) private var layoutDirection

    /// Creates the modifier.
    ///
    /// - Parameters:
    ///   - isCovered: Whether a sheet covers the pages.
    ///   - move: Moves by 1 or -1 page; does nothing where there is none.
    init(isCovered: Bool, move: @escaping (Int) -> Void) {
        self.isCovered = isCovered
        self.move = move
    }

    /// The pages with the keys.
    ///
    /// - Parameter content: The pages.
    func body(content: Content) -> some View {
        content
            .focusable()
            .focused($isFocused)
            .focusEffectDisabled()
            .onKeyPress(keys: [.leftArrow, .rightArrow], phases: [.down, .repeat]) { press in
                guard let arrow = PagingArrow(key: press.key, modifiers: press.modifiers) else { return .ignored }
                move(arrow.offset(isRightToLeft: layoutDirection == .rightToLeft))
                return .handled
            }
            .onAppear { isFocused = true }
            .onChange(of: isCovered) { _, covered in
                if covered {
                    returnsFocus = isFocused
                } else if returnsFocus {
                    isFocused = true
                }
            }
    }
}

extension View {
    /// Pages with the left and right arrow keys (``PagingArrowKeys``).
    ///
    /// - Parameters:
    ///   - isCovered: Whether a sheet covers the pages. Defaults to `false`.
    ///   - move: Moves by 1 or -1 page; does nothing where there is none.
    /// - Returns: The view with the keys.
    func pagingArrowKeys(isCovered: Bool = false, move: @escaping (Int) -> Void) -> some View {
        modifier(PagingArrowKeys(isCovered: isCovered, move: move))
    }
}
