#if DEBUG
// Debug-only: the system's low-memory warning, which XCTest can't send to the app. Compiled only
// in the Debug configuration.

import UIKit
import notify

/// Posts `UIApplication.didReceiveMemoryWarningNotification` in the app each time a UI test posts
/// ``notificationName``, so the app's own listener releases the Last Photo viewer's previews and
/// held files while keeping the records (`CameraIntent.releasePhotoPreviews`). The UI tests reach
/// the viewer's "Saved in Photos" screen this way since leaving the foreground drops those
/// records too (issue #327). No launch argument: nothing but a test posts the name, and the
/// warning only lets memory go.
@MainActor
enum SimulatedMemoryWarning {
    /// The notification a UI test posts for one warning. The UI tests use the same string
    /// (`UITestSupport.swift`, `simulateMemoryWarning()`).
    static let notificationName = "com.photivra.nope.debug.simulatedMemoryWarning"

    /// Posts the system's warning for each notification, for as long as the task runs.
    static func run() async {
        let warnings = AsyncStream<Void> { continuation in
            var token: Int32 = 0
            let status = notify_register_dispatch(notificationName, &token, .main) { _ in continuation.yield() }
            guard status == UInt32(NOTIFY_STATUS_OK) else {
                continuation.finish()
                return
            }
            let registered = token
            continuation.onTermination = { _ in notify_cancel(registered) }
        }
        for await _ in warnings {
            NotificationCenter.default.post(name: UIApplication.didReceiveMemoryWarningNotification, object: UIApplication.shared)
        }
    }
}
#endif
