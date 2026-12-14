#if DEBUG
// Debug-only: a simulated camera that returns no preview with its photos (issue #129), for the
// UI test of the neutral Saving tile on a single photo. Compiled only in the Debug configuration.

import Foundation

/// Reads `-NopeSimulatedNoPreview`: the scenarios that save normally (`slowSaving` and the
/// save-failure scenarios) then return each photo without a preview, as a camera does when the
/// app asks for none. It simulates hardware; it turns nothing on or off.
enum SimulatedCameraPreview {
    /// The launch argument: `-NopeSimulatedNoPreview`.
    static let argument = "-NopeSimulatedNoPreview"

    /// Whether the simulated photos come with a preview: `true` unless launched with ``argument``.
    static var isDelivered: Bool {
        !ProcessInfo.processInfo.arguments.contains(argument)
    }
}
#endif
