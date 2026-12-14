import NopeCore
import NopeUI
import SwiftUI

/// Tells the camera which display of a foldable iPhone it is shown on, from the hinge of the
/// camera screen's own view hierarchy (`CameraDisplayFollower`), so the front camera is
/// the one beside it. In Debug builds, `-NopeSimulatedDisplay` stands in for the hinge
/// (`SimulatedDisplay`).
struct FollowsDisplay: ViewModifier {
    /// The camera model.
    let model: CameraModel

    /// The camera screen, following its display.
    ///
    /// - Parameter content: The camera screen.
    func body(content: Content) -> some View {
        #if DEBUG
        if let displays = SimulatedDisplay.displays {
            content.task { await SimulatedDisplay.run(displays, model: model) }
        } else {
            content.modifier(CameraDisplayFollower(model: model))
        }
        #else
        content.modifier(CameraDisplayFollower(model: model))
        #endif
    }
}
