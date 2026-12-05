#if DEBUG
// Debug-only: the Camera Control's light press and its release (Half-Press, issue #130), which the
// Simulator can't make and XCTest can't press, and a device without a Camera Control. Compiled only
// in the Debug configuration. These simulate hardware; they never turn the feature on or off
// (docs/plans/1.1.0.md, 4.5).

import Foundation
import NopeCore
import notify

/// Sends a light press or its release to the camera model each time the UI test posts
/// ``pressName`` or ``releaseName``, while the app was launched with ``argument``. They go through
/// the same entry as the button's own events would (`CameraModel.lightPress(_:)`). A full press
/// while the light press is held is ``SimulatedHardwareButton``'s notification, posted between the
/// two. The test posts the names with `notify_post`; the Simulator delivers them to every process
/// on the simulated device.
@MainActor
enum SimulatedLightPress {
    /// The launch argument: `-NopeSimulatedLightPress`.
    static let argument = "-NopeSimulatedLightPress"

    /// The launch argument for a device without a Camera Control: `-NopeSimulatedNoCameraControl`.
    static let noCameraControlArgument = "-NopeSimulatedNoCameraControl"

    /// The notification a UI test posts for a light press. The UI tests use the same string
    /// (`HalfPressUITests.swift`).
    static let pressName = "com.photivra.nope.debug.simulatedLightPress.press"

    /// The notification a UI test posts for the light press's release.
    static let releaseName = "com.photivra.nope.debug.simulatedLightPress.release"

    /// Whether the device has a Camera Control in a UI test scenario: yes, unless the test launched
    /// with ``noCameraControlArgument``; `nil` outside a scenario, where the system says.
    static var hasCameraControl: Bool? {
        guard SimulatedCameraLaunch.scenario != nil else { return nil }
        return !ProcessInfo.processInfo.arguments.contains(noCameraControlArgument)
    }

    /// Sends a light press or a release for each notification, for as long as the task runs.
    ///
    /// - Parameter model: The camera model.
    static func run(model: CameraModel) async {
        guard ProcessInfo.processInfo.arguments.contains(argument) else { return }
        let phases = AsyncStream<LightPressPhase> { continuation in
            var tokens: [Int32] = []
            for (name, phase) in [(pressName, LightPressPhase.pressed), (releaseName, .released)] {
                var token: Int32 = 0
                let status = notify_register_dispatch(name, &token, .main) { _ in continuation.yield(phase) }
                guard status == UInt32(NOTIFY_STATUS_OK) else { continue }
                tokens.append(token)
            }
            let registered = tokens
            continuation.onTermination = { _ in registered.forEach { notify_cancel($0) } }
        }
        for await phase in phases {
            model.lightPress(phase)
        }
    }
}
#endif
