#if DEBUG
// Debug-only: what a second finger or the system does during a swipe down in the Last Photo
// viewer, for the UI tests of issue #196 (docs/design/release-1.1.md, 17.1). XCTest can't put a
// second finger down during a drag or take a touch away. Compiled only in the Debug configuration;
// it simulates a condition and turns no feature on or off.

import Foundation
import NopeUI
import SwiftUI

/// Reads `-NopeSimulatedZoomDuringDrag <points>` and `-NopeSimulatedDragCancel <points>` from the
/// launch arguments (``ViewerDragSimulation``):
/// - with the first, the viewer's photo zooms to its limit once a swipe down has traveled that
///   far, as a pinch with a second finger does;
/// - with the second, the swipe down is turned off at that travel until the finger lifts, as when
///   the system takes the touch.
enum SimulatedViewerDrag {
    /// The launch argument for the zoom: `-NopeSimulatedZoomDuringDrag`.
    static let zoomArgument = "-NopeSimulatedZoomDuringDrag"

    /// The launch argument for the cancel: `-NopeSimulatedDragCancel`.
    static let cancelArgument = "-NopeSimulatedDragCancel"

    /// The simulation in the launch arguments, or `nil` without either argument.
    static var simulation: ViewerDragSimulation? {
        let zoom = points(after: zoomArgument)
        let cancel = points(after: cancelArgument)
        guard zoom != nil || cancel != nil else { return nil }
        return ViewerDragSimulation(zoomAfter: zoom, cancelAfter: cancel)
    }

    /// The number of points after an argument, or `nil` without a valid one.
    ///
    /// - Parameter argument: The launch argument.
    private static func points(after argument: String) -> CGFloat? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: argument), index + 1 < arguments.count,
            let value = Double(arguments[index + 1]), value > 0
        else { return nil }
        return CGFloat(value)
    }

    /// Sets the simulation for the screens below, when the launch arguments give one.
    struct Override: ViewModifier {
        /// The screens, with the simulation.
        ///
        /// - Parameter content: The screens.
        func body(content: Content) -> some View {
            content.environment(\.viewerDragSimulation, SimulatedViewerDrag.simulation)
        }
    }
}
#endif
