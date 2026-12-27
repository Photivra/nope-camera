import SwiftUI

/// A button that a swipe on a list row uncovers, such as Rename or Delete.
///
/// It is the system's swipe button with its icon alone, as Messages and Contacts draw theirs
/// (iOS 27.2; the maintainer's request of 2026-12-22, "make them look native"). With the title,
/// iOS 26 and later put the icon and the word side by side in rows this short. The title is still
/// the button's name for VoiceOver and Voice Control.
///
/// The system draws these buttons, but takes two things from the app's screens that made them
/// hard to see, both measured on the iPhone 18 Pro Simulator (iOS 27.2):
///
/// - the icon took the screen's foreground style (``NightModeStyle``) and was black, so the
///   icon has its own color here, ``ink``;
/// - the fill took the screen's tint. In Night Mode and in a theme other than Standard the tint
///   was also the icon's color, so the icon was invisible, and Delete lost its red. The fill is
///   set here, by ``tint(isNightMode:isLight:role:keepsRow:)``;
/// - the system's gray in the light appearance is too light for a white icon (1.68:1, and WCAG
///   2.2, 1.4.11, asks for 3:1), so a button with no role has a darker gray there (the
///   maintainer's decision of 2026-12-22).
///
/// A button with the destructive role also makes the system take the row out of the list itself.
/// `keepsRow` leaves the row to the list, for a Delete that asks first, before anything is
/// deleted, and for one that deletes the list's last row (``systemRole(_:keepsRow:)``).
struct NopeSwipeButton: View {
    /// The button's role: `.destructive` for Delete, or `nil`.
    let role: ButtonRole?

    /// The button's name, read by VoiceOver and Voice Control; it isn't drawn.
    let title: Text

    /// The icon's SF Symbol.
    let systemImage: String

    /// Whether the list, not the system's swipe, takes the row away (``systemRole(_:keepsRow:)``).
    let keepsRow: Bool

    /// What the button does.
    let action: @MainActor () -> Void

    /// Whether night mode is on.
    @Environment(\.isNightMode) private var isNightMode

    /// The appearance the row is drawn in, for the gray of a button with no role.
    @Environment(\.colorScheme) private var colorScheme

    /// Creates the button.
    ///
    /// - Parameters:
    ///   - title: The button's name, which isn't drawn.
    ///   - systemImage: The icon's SF Symbol.
    ///   - role: `.destructive` for Delete, or `nil`, the default.
    ///   - keepsRow: Whether the list, not the system's swipe, takes the row away, `false` by
    ///     default. The system then isn't told the role, and the button keeps the role's red
    ///     (``systemRole(_:keepsRow:)``).
    ///   - action: What the button does.
    init(_ title: Text, systemImage: String, role: ButtonRole? = nil, keepsRow: Bool = false, action: @escaping @MainActor () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.role = role
        self.keepsRow = keepsRow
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
    /// With `.destructive` on the Delete of a list's last row, the system slid that row away for
    /// about 0.4 seconds while the list's empty text was already in its place, and the footer
    /// crossed that text or left a gap (Picture Styles, iPhone 18 Pro Simulator, iOS 27.2).
    ///
    /// - Parameters:
    ///   - role: The button's role.
    ///   - keepsRow: Whether the list, not the system's swipe, takes the row away.
    /// - Returns: `nil` when the button keeps the row, otherwise the role.
    static func systemRole(_ role: ButtonRole?, keepsRow: Bool) -> ButtonRole? {
        keepsRow ? nil : role
    }

    /// The button's fill.
    ///
    /// - Parameters:
    ///   - isNightMode: Whether night mode is on.
    ///   - isLight: Whether the row is drawn in the light appearance.
    ///   - role: The button's role.
    ///   - keepsRow: Whether the list, not the system's swipe, takes the row away.
    /// - Returns: In night mode ``NopeColor/swipeFillNight``, on which the night red is 4.6:1;
    ///   otherwise ``NopeColor/swipeFillDelete`` for a destructive button that keeps its row, whose
    ///   role the system isn't told; ``NopeColor/swipeFillLight`` for a button with no role in the
    ///   light appearance; and `nil`, the system's own, for the others: red for a destructive
    ///   button, and a dark gray for one with no role in the dark appearance, in every theme.
    static func tint(isNightMode: Bool, isLight: Bool, role: ButtonRole?, keepsRow: Bool) -> Color? {
        if isNightMode { return NopeColor.swipeFillNight }
        if role == .destructive { return keepsRow ? NopeColor.swipeFillDelete : nil }
        return isLight ? NopeColor.swipeFillLight : nil
    }

    /// The button.
    var body: some View {
        Button(role: Self.systemRole(role, keepsRow: keepsRow), action: action) {
            Label {
                title
            } icon: {
                Image(systemName: systemImage)
                    .foregroundStyle(Self.ink)
            }
        }
        .tint(Self.tint(isNightMode: isNightMode, isLight: colorScheme == .light, role: role, keepsRow: keepsRow))
        .labelStyle(.iconOnly)
    }
}
