import SwiftUI

/// An item of a menu with an icon, such as Rename or Delete in the menu a press and hold opens.
///
/// The system draws the item. It takes two things from the app's screens that changed the icon
/// (``NightModeStyle``), and both are cleared here, so the icon has its word's color, red for a
/// destructive item, in every theme and in Night Mode (measured on the iPhone 18 Pro Simulator,
/// iOS 27.2, and on iOS 26.5):
///
/// - the foreground style made the icon black with Standard, 1.6:1 on the menu in the dark
///   appearance. A monochrome symbol leaves its color to the menu;
/// - the tint colored it in Night Mode and in a theme other than Standard, so Delete's wasn't red.
struct NopeMenuButton: View {
    /// The item's words.
    let title: Text

    /// The icon's SF Symbol.
    let systemImage: String

    /// The item's role: `.destructive` for Delete, or `nil`.
    let role: ButtonRole?

    /// What the item does.
    let action: @MainActor () -> Void

    /// Creates the item.
    ///
    /// - Parameters:
    ///   - title: The item's words.
    ///   - systemImage: The icon's SF Symbol.
    ///   - role: `.destructive` for Delete, or `nil`, the default.
    ///   - action: What the item does.
    init(_ title: Text, systemImage: String, role: ButtonRole? = nil, action: @escaping @MainActor () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.role = role
        self.action = action
    }

    /// The item.
    var body: some View {
        Button(role: role, action: action) {
            Label {
                title
            } icon: {
                Image(systemName: systemImage).symbolRenderingMode(.monochrome)
            }
        }
        .tint(nil)
    }
}
