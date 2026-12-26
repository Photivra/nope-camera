import SwiftUI

/// Where Settings opens when the camera screen first appears: its list, or a page scrolled to a
/// row, as opening a search result does. Only the UI tests set it, through the Debug launch
/// arguments `-NopeSimulatedSettingsPage` and `-NopeSimulatedSettingsRow` (issue #157;
/// docs/TESTING.md, "Shorter UI test shards"); without them nothing opens.
public enum SettingsAtLaunch: Equatable, Sendable {
    /// The Settings list.
    case list
    /// The item's page, scrolled to the item's row (``SettingsNavigation/open(_:)``).
    case item(SettingsID)

    /// The place the launch arguments' values name, or `nil` for none or an unknown value.
    ///
    /// - Parameters:
    ///   - page: `settings` for the list, or the identifier of the row that opens a page
    ///     (``SettingsPage``'s raw values, such as `settings.formats`).
    ///   - row: The identifier of any row (a ``SettingsID`` raw value), whatever `page` says. A row
    ///     on a page opens that page, scrolled to the row; a row that opens a page of its own
    ///     (such as `settings.fastShutter`) opens that page, as tapping it would, not the list it
    ///     is on.
    /// - Returns: Where Settings opens.
    public static func named(page: String?, row: String?) -> SettingsAtLaunch? {
        if let row, let id = SettingsID(rawValue: row) { return .item(id) }
        if page == "settings" { return .list }
        if let page, let opened = SettingsPage(rawValue: page) { return .item(opened.id) }
        return nil
    }
}

extension EnvironmentValues {
    /// Where Settings opens when the camera screen first appears, or `nil` to open nothing (the
    /// default; only the UI tests set it).
    @Entry public var settingsAtLaunch: SettingsAtLaunch? = nil
}

/// Opens Settings once, when the camera screen first appears, at ``SwiftUICore/EnvironmentValues/settingsAtLaunch``.
struct OpensSettingsAtLaunch: ViewModifier {
    /// Where Settings opens, or `nil`.
    @Environment(\.settingsAtLaunch) private var place

    /// The camera screen's Settings navigation.
    let navigation: SettingsNavigation

    /// Whether Settings is shown.
    @Binding var isShown: Bool

    /// Whether Settings was opened already, so it opens once only.
    @State private var opened = false

    /// Creates the modifier.
    ///
    /// - Parameters:
    ///   - navigation: The camera screen's Settings navigation.
    ///   - isShown: Whether Settings is shown.
    init(navigation: SettingsNavigation, isShown: Binding<Bool>) {
        self.navigation = navigation
        _isShown = isShown
    }

    /// The content, which opens Settings when it first appears.
    ///
    /// - Parameter content: The camera screen.
    func body(content: Content) -> some View {
        content.task {
            guard !opened, let place else { return }
            opened = true
            if case .item(let id) = place { navigation.open(id) }
            isShown = true
        }
    }
}
