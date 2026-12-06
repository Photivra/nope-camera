#if DEBUG
// Debug-only: the source commit a build recorded, for the UI tests of About's Built from Commit
// row (issue #203; docs/design/release-1.1.md, section 42). A UI test build is started by
// xcodebuild without scripts/archive-app.sh, so it records no commit; this simulates each of the
// row's three states. It simulates a build and turns nothing on or off. Release builds always
// read the app's own Info.plist.

import Foundation
import NopeCore
import NopeUI
import SwiftUI

/// Reads `-NopeSimulatedSourceCommit <value>` from the launch arguments: a commit hash (a build
/// from a tree with no uncommitted changes), `modified` (``modifiedHash`` from a tree with
/// uncommitted changes) or `none` (no commit recorded, as a build started from Xcode). A hash is
/// read as the Info.plist value is, so one that isn't 40 lowercase hexadecimal characters shows
/// "Not recorded".
enum SimulatedBuildInfo {
    /// The launch argument: `-NopeSimulatedSourceCommit`.
    static let argument = "-NopeSimulatedSourceCommit"

    /// The hash `modified` simulates.
    static let modifiedHash = "0123456789abcdef0123456789abcdef01234567"

    /// The value after the launch argument, or `nil` without one.
    static var value: String? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: argument), index + 1 < arguments.count else { return nil }
        return arguments[index + 1]
    }

    /// The Info.plist source keys the launch argument simulates, or `nil` without one.
    static var simulatedKeys: [String: Any]? {
        switch value {
        case nil: return nil
        case "none": return [BuildInfo.commitKey: "", BuildInfo.modifiedKey: "NO"]
        case "modified": return [BuildInfo.commitKey: modifiedHash, BuildInfo.modifiedKey: "YES"]
        case let hash?: return [BuildInfo.commitKey: hash, BuildInfo.modifiedKey: "NO"]
        }
    }

    /// Sets the environment's build to the app's own version and build number with the launch
    /// argument's source, and leaves it alone without one.
    struct Override: ViewModifier {
        /// The build the app has.
        @Environment(\.buildInfo) private var buildInfo

        /// The content, with the simulated source.
        ///
        /// - Parameter content: The content.
        func body(content: Content) -> some View {
            content.environment(\.buildInfo, SimulatedBuildInfo.simulatedKeys.map { buildInfo.withSource(from: $0) } ?? buildInfo)
        }
    }
}
#endif
