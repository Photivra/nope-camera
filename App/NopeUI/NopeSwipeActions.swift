import SwiftUI

/// The swipe buttons of a row of ``NopeForm`` or ``NopeList`` (``NopeSwipeButton``), with the row
/// drawn as the system draws one while its buttons are uncovered: round where it meets them.
///
/// The system rounds only its own row background, and these lists set theirs
/// (``NightModeRowBackground``), so the row draws the shape itself (``SwipedRowBackground``).
/// Before iOS 27 a view can't tell that its row is swiped, and the edge stays square.
struct NopeSwipeActions<Buttons: View>: ViewModifier {
    /// The buttons, the outermost first.
    let buttons: () -> Buttons

    /// Whether the row's buttons are uncovered.
    @State private var isOpen = false

    /// Whether night mode is on.
    @Environment(\.isNightMode) private var isNightMode

    /// Creates the swipe buttons.
    ///
    /// - Parameter buttons: The buttons, the outermost first.
    init(@ViewBuilder buttons: @escaping () -> Buttons) {
        self.buttons = buttons
    }

    /// The row with its buttons.
    ///
    /// - Parameter content: The row.
    func body(content: Content) -> some View {
        if #available(iOS 27.0, *) {
            content
                .swipeActions(edge: .trailing, content: buttons) { isOpen = $0 }
                .listRowBackground(SwipedRowBackground(isOpen: isOpen))
                // A switch of night mode closes the row, and the system doesn't report it.
                .onChange(of: isNightMode) { isOpen = false }
        } else {
            content.swipeActions(edge: .trailing, content: buttons)
        }
    }
}

/// A row's background: the list's own (``NightModeRowBackground``) at rest; while the row's
/// buttons are uncovered, round on their side, and with Standard in the system's gray for it.
/// It is always a color, never `nil`, for the reason ``NightModeRowBackground`` gives.
struct SwipedRowBackground: View {
    /// The corners' radius while the buttons are uncovered, in points: the system's own, measured
    /// on the iPhone 18 Pro Simulator (iOS 27.2).
    static let radius: CGFloat = 26

    /// Whether the row's buttons are uncovered.
    let isOpen: Bool

    /// Whether night mode is on.
    @Environment(\.isNightMode) private var isNightMode

    /// Creates the background.
    ///
    /// - Parameter isOpen: Whether the row's buttons are uncovered.
    init(isOpen: Bool) {
        self.isOpen = isOpen
    }

    /// The row's shape in its color. The change fades, as the system's does.
    var body: some View {
        let radius = Self.trailingRadius(isOpen: isOpen)
        UnevenRoundedRectangle(bottomTrailingRadius: radius, topTrailingRadius: radius)
            .fill(Self.color(isOpen: isOpen, isNightMode: isNightMode, themeRow: NopeColor.row))
            .animation(NopeMotion.fade, value: isOpen)
    }

    /// The radius of the two corners beside the buttons.
    ///
    /// - Parameter isOpen: Whether the row's buttons are uncovered.
    /// - Returns: ``radius`` while they are, otherwise 0: the list rounds a row at rest itself.
    static func trailingRadius(isOpen: Bool) -> CGFloat {
        isOpen ? radius : 0
    }

    /// The row's color.
    ///
    /// - Parameters:
    ///   - isOpen: Whether the row's buttons are uncovered.
    ///   - isNightMode: Whether night mode is on.
    ///   - themeRow: The theme's row color, `nil` with Standard (``NopeColor/row``).
    /// - Returns: ``NopeColor/systemSwipedRow`` for an open row with Standard outside night mode;
    ///   otherwise the row's color at rest (``NightModeRowBackground``).
    static func color(isOpen: Bool, isNightMode: Bool, themeRow: Color?) -> Color {
        if isOpen, !isNightMode, themeRow == nil { return NopeColor.systemSwipedRow }
        return NightModeRowBackground.rowBackground(isNightMode: isNightMode, themeRow: themeRow)
    }
}
