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
///   set here, by ``tint(isNightMode:)``.
struct NopeSwipeButton: View {
    /// The button's role: `.destructive` for Delete, or `nil`.
    let role: ButtonRole?

    /// The label.
    let title: Text

    /// The icon's SF Symbol.
    let systemImage: String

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
    ///   - action: What the button does.
    init(_ title: Text, systemImage: String, role: ButtonRole? = nil, action: @escaping @MainActor () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.role = role
        self.action = action
    }

    /// The icon's color: white, as the system draws the icon where no style is set, and the
    /// night red under Night Mode's multiply (``NightModeStyle``).
    static var ink: Color { NopeColor.nightInk }

    /// The button's fill.
    ///
    /// - Parameter isNightMode: Whether night mode is on.
    /// - Returns: In night mode the fill of its other controls, ``NopeColor/controlFillNight``,
    ///   on which the night red is 5.1:1; otherwise `nil`, the system's own: red for a
    ///   destructive button and gray for the others, in every theme.
    static func tint(isNightMode: Bool) -> Color? {
        isNightMode ? NopeColor.controlFillNight : nil
    }

    /// The button.
    var body: some View {
        Button(role: role, action: action) {
            Label {
                title
            } icon: {
                Image(systemName: systemImage)
                    .foregroundStyle(Self.ink)
            }
        }
        .tint(Self.tint(isNightMode: isNightMode))
    }
}
