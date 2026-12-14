#if DEBUG
// Debug-only: changes the camera's drive mode from outside the camera screen, as a Siri or
// Shortcuts request or a preset can, which a UI test can't do while a sheet covers the camera.
// Compiled only in the Debug configuration.

import Foundation
import NopeCore
import notify

/// Sets the camera's drive mode to Single each time the UI test posts ``notificationName``,
/// while the app was launched with `-NopeSimulatedDriveChange`. The mode goes to `NopeCore` as a
/// drive intent, the way any other interface sends it, so the camera screen sees only that the
/// mode changed, not where from. Used to check that the Self-Timer and Burst sheets close when
/// their mode stops being the camera's (issue #225).
@MainActor
enum SimulatedDriveChange {
    /// The launch argument: `-NopeSimulatedDriveChange`.
    static let argument = "-NopeSimulatedDriveChange"

    /// The notification a UI test posts for one change. The UI tests use the same string
    /// (`ModeOptionsUITests.swift`).
    static let notificationName = "com.photivra.nope.debug.simulatedDriveChange"

    /// Whether the app was launched with the argument.
    static var isOn: Bool {
        ProcessInfo.processInfo.arguments.contains(argument)
    }

    /// Sets Single for each notification, for as long as the task runs.
    ///
    /// - Parameter model: The camera model.
    static func run(model: CameraModel) async {
        guard isOn else { return }
        let requests = AsyncStream<Void> { continuation in
            var token: Int32 = 0
            let status = notify_register_dispatch(notificationName, &token, .main) { _ in continuation.yield() }
            guard status == UInt32(NOTIFY_STATUS_OK) else {
                continuation.finish()
                return
            }
            let registered = token
            continuation.onTermination = { _ in notify_cancel(registered) }
        }
        for await _ in requests {
            await model.send(.drive(.setMode(.single)))
        }
    }
}
#endif
