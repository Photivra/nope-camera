#if DEBUG
// Debug-only: the display of a foldable iPhone for the UI tests, which run on Simulators with
// one display and can't fold a device. Compiled only in the Debug configuration.

import Foundation
import NopeCore

/// The launch argument that says which display of a foldable iPhone the camera is shown on, in
/// place of the hinge (`CameraDisplay`): `-NopeSimulatedDisplay outer`, `inner`, or a list such as
/// `outer,inner`. The first display is sent at once; each next one once a front lens is in use
/// and has been for ``holdSeconds``, as the device opening or closing while the front camera is
/// in use would move it. Pair it with the `duo` scenario (``SimulatedCameraLaunch/Scenario/duo``).
enum SimulatedDisplay {
    /// The launch argument.
    static let argument = "-NopeSimulatedDisplay"

    /// How long a front lens is in use before the next display is sent, in seconds: long enough
    /// for a UI test to read which one it is.
    static let holdSeconds = 3.0

    /// The displays in the launch arguments, in order, or `nil` without the argument.
    static var displays: [Lens.Display]? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: argument), index + 1 < arguments.count else { return nil }
        let displays = arguments[index + 1].split(separator: ",").compactMap(display(named:))
        return displays.isEmpty ? nil : displays
    }

    /// The display for a name in the argument, or `nil` for an unknown one.
    ///
    /// - Parameter name: `outer` or `inner`.
    static func display(named name: Substring) -> Lens.Display? {
        switch name {
        case "outer": .outer
        case "inner": .inner
        default: nil
        }
    }

    /// Tells the model each display in turn: the first at once, each next one after a front lens
    /// has been in use for ``holdSeconds``.
    ///
    /// - Parameters:
    ///   - displays: The displays, in order.
    ///   - model: The camera model.
    @MainActor static func run(_ displays: [Lens.Display], model: CameraModel) async {
        for (index, display) in displays.enumerated() {
            if index > 0 {
                while model.selectedLens?.kind != .front {
                    guard (try? await Task.sleep(for: .milliseconds(200))) != nil else { return }
                }
                guard (try? await Task.sleep(for: .seconds(holdSeconds))) != nil else { return }
            }
            await model.send(.setDisplay(display))
        }
    }
}
#endif
