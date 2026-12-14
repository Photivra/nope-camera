#if DEBUG
// Debug-only: a scene that is not active, as far as the privacy cover is concerned (issue #136).
// While the scene really isn't active, XCTest can't query the app's elements or capture what it
// draws, so the UI tests ask for the cover this way instead. Compiled only in the Debug
// configuration.

import Foundation
import NopeUI
import SwiftUI
import notify

/// Draws the privacy cover as if the scene were inactive between the UI test's posts of
/// ``inactiveName`` and ``activeName``, while the app was launched with ``argument``. It sets
/// `simulatesInactiveScene` in the environment, which every screen with a cover reads; the cover
/// is the same view, drawn by the same rule. Nothing else changes: the camera, the model and the
/// scene phase the rest of the app reads are as they were. The test posts the names with
/// `notify_post`; the Simulator delivers them to every process on the simulated device.
enum SimulatedSceneInactive {
    /// The launch argument: `-NopeSimulatedSceneInactive`.
    static let argument = "-NopeSimulatedSceneInactive"

    /// The notification a UI test posts to draw the cover. The UI tests use the same string
    /// (`PrivacyCoverUITests.swift`).
    static let inactiveName = "com.photivra.nope.debug.simulatedSceneInactive"

    /// The notification a UI test posts to remove the cover again.
    static let activeName = "com.photivra.nope.debug.simulatedSceneActive"

    /// Whether the current process was launched with ``argument``.
    static var isRequested: Bool {
        ProcessInfo.processInfo.arguments.contains(argument)
    }

    /// Sets `simulatesInactiveScene` from the test's notifications, and leaves it alone without
    /// the launch argument.
    struct Override: ViewModifier {
        /// Whether the test last asked for an inactive scene.
        @State private var isInactive = false

        /// The content, with the simulated scene state.
        ///
        /// - Parameter content: The content.
        func body(content: Content) -> some View {
            content
                .environment(\.simulatesInactiveScene, isInactive)
                .task {
                    guard SimulatedSceneInactive.isRequested else { return }
                    for await inactive in SimulatedSceneInactive.changes() { isInactive = inactive }
                }
        }
    }

    /// The test's requests, `true` for inactive and `false` for active, for as long as the stream
    /// is read.
    ///
    /// - Returns: The stream of requests.
    static func changes() -> AsyncStream<Bool> {
        AsyncStream<Bool> { continuation in
            var inactiveToken: Int32 = 0
            var activeToken: Int32 = 0
            let inactiveStatus = notify_register_dispatch(inactiveName, &inactiveToken, .main) { _ in continuation.yield(true) }
            let activeStatus = notify_register_dispatch(activeName, &activeToken, .main) { _ in continuation.yield(false) }
            let tokens = (inactiveToken, activeToken)
            continuation.onTermination = { _ in
                notify_cancel(tokens.0)
                notify_cancel(tokens.1)
            }
            if inactiveStatus != UInt32(NOTIFY_STATUS_OK) || activeStatus != UInt32(NOTIFY_STATUS_OK) {
                continuation.finish()
            }
        }
    }
}
#endif
