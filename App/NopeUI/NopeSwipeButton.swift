import SwiftUI

/// A button that a swipe on a list row uncovers, such as Rename or Delete.
///
/// The system draws these buttons, but takes two things from the app's screens that made them
/// hard to see, both measured on the iPhone 18 Pro Simulator (iOS 27.2):
///
/// - the icon took the screen's foreground style (``NightModeStyle``) and was black beside its
///   white label, so the icon has its own color here, ``ink``;
/// - the fill took the screen's tint. In Night Mode and in a theme other than Standard the tint
///   was also the icon's color, so the icon was invisible, and Delete lost its red. The fill is
///   set here, by ``tint(isNightMode:role:asksFirst:)``.
///
/// A button with the destructive role also makes the system take the row out of the list at once,
/// before anything is deleted. A Delete that asks first passes `asksFirst`, so its row stays.
struct NopeSwipeButton: View {
    /// The button's role: `.destructive` for Delete, or `nil`.
    let role: ButtonRole?

    /// The label.
    let title: Text

    /// The icon's SF Symbol.
    let systemImage: String

    /// Whether the button only opens a question, so nothing is deleted yet.
    let asksFirst: Bool

    /// What the button does.
    let action: @MainActor () -> Void

    /// Whether night mode is on.
    @Environment(\.isNightMode) private var isNightMode

    /// Creates the button.
    ///
    /// - Parameters:
    ///   - title: The label.
    ///   - systemImage: The icon's SF Symbol.
    ///   - role: `.destructive` for Delete, or `nil`, the default.
    ///   - asksFirst: Whether the button only opens a question, `false` by default. The system then
    ///     isn't told the role, and the button keeps the role's red (``systemRole(_:asksFirst:)``).
    ///   - action: What the button does.
    init(_ title: Text, systemImage: String, role: ButtonRole? = nil, asksFirst: Bool = false, action: @escaping @MainActor () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.role = role
        self.asksFirst = asksFirst
        self.action = action
    }

    /// The icon's color: white, as the system draws the icon where no style is set, and the
    /// night red under Night Mode's multiply (``NightModeStyle``).
    static var ink: Color { NopeColor.nightInk }

    /// The role the system is told.
    ///
    /// With `.destructive` on a Delete that only asked, the row left the list as the button was
    /// used, and the question, which belongs to the row, closed by itself about half a second
    /// after it opened, unanswered (iPhone 18 Pro and iPad Air 11-inch (M4) Simulators, iOS 27.2).
    ///
    /// - Parameters:
    ///   - role: The button's role.
    ///   - asksFirst: Whether the button only opens a question.
    /// - Returns: `nil` when the button asks first, otherwise the role.
    static func systemRole(_ role: ButtonRole?, asksFirst: Bool) -> ButtonRole? {
        asksFirst ? nil : role
    }

    /// The button's fill.
    ///
    /// - Parameters:
    ///   - isNightMode: Whether night mode is on.
    ///   - role: The button's role.
    ///   - asksFirst: Whether the button only opens a question.
    /// - Returns: In night mode ``NopeColor/swipeFillNight``, on which the night red is 4.6:1;
    ///   otherwise ``NopeColor/swipeFillDelete`` for a destructive button that asks first, whose
    ///   role the system isn't told, and `nil`, the system's own, for the others: red for a
    ///   destructive button and gray for one with no role, in every theme.
    static func tint(isNightMode: Bool, role: ButtonRole?, asksFirst: Bool) -> Color? {
        if isNightMode { return NopeColor.swipeFillNight }
        return asksFirst && role == .destructive ? NopeColor.swipeFillDelete : nil
    }

    /// The button.
    var body: some View {
        Button(role: Self.systemRole(role, asksFirst: asksFirst), action: action) {
            Label {
                title
            } icon: {
                Image(systemName: systemImage)
                    .foregroundStyle(Self.ink)
            }
        }
        .tint(Self.tint(isNightMode: isNightMode, role: role, asksFirst: asksFirst))
    }
}
