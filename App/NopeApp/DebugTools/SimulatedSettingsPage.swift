#if DEBUG
// Debug-only: opens Settings at launch on a page, scrolled to a row, for the UI tests that only
// need a page's state (issue #157; docs/design/release-1.1.md, 22.1). Release builds don't
// contain it, and without the arguments nothing opens.

import Foundation
import NopeUI

/// Reads `-NopeSimulatedSettingsPage <page>` and `-NopeSimulatedSettingsRow <row>` from the launch
/// arguments (docs/TESTING.md, "Shorter UI test shards"):
///
/// - `-NopeSimulatedSettingsPage` opens Settings when the camera screen appears: `settings` for
///   the list, or the identifier of the row that opens a page (`settings.formats`,
///   `settings.details`, and so on).
/// - `-NopeSimulatedSettingsRow` scrolls to a row, by its identifier, on its page, as opening a
///   search result does (`settings.copies.colorSpace`, or `settings.dimAfter` on the list).
///
/// An unknown value opens the camera, as without the arguments, and logs nothing.
enum SimulatedSettingsPage {
    /// The launch argument that names the page.
    static let pageArgument = "-NopeSimulatedSettingsPage"

    /// The launch argument that names the row.
    static let rowArgument = "-NopeSimulatedSettingsRow"

    /// Where Settings opens, or `nil` without the arguments or with an unknown value.
    static var place: SettingsAtLaunch? {
        SettingsAtLaunch.named(page: value(of: pageArgument), row: value(of: rowArgument))
    }

    /// The value after a launch argument, or `nil` without one.
    ///
    /// - Parameter argument: The argument.
    /// - Returns: Its value.
    static func value(of argument: String) -> String? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: argument), index + 1 < arguments.count else { return nil }
        return arguments[index + 1]
    }
}
#endif
