#if DEBUG
// Debug-only: the simulated backend's picture for the UI tests. Compiled only in the Debug
// configuration; Release builds and the Lock Screen camera show `ViewfinderPlaceholder`, the
// same dark gray this view shows without a launch argument.

import NopeViewfinder
import SwiftUI

/// The viewfinder's placeholder in Debug builds of the app: the plain color a UI test asks for
/// with `-NopeSimulatedViewfinder white`, `yellow` or `black`, to check contrast over the
/// brightest and darkest scenes (issue #68, "Contrast"; issue #250), or with `target` a white
/// square on black, to check the focus magnifier enlarges the picture. With
/// `-NopeSimulatedViewfinderImage <path>`, the still from that file, for store screenshots
/// (``SimulatedViewfinderImage``). Without any of them, the standard dark gray.
struct SimulatedViewfinderPlaceholder: View {
    /// The picture the launch arguments ask for.
    var body: some View {
        if let still = SimulatedViewfinderImage.image {
            SimulatedViewfinderImage.view(still)
        } else if SimulatedCameraLaunch.showsTargetViewfinder {
            SimulatedCameraLaunch.targetViewfinder
        } else if let color = SimulatedCameraLaunch.viewfinderColor {
            color
        } else {
            ViewfinderPlaceholder()
        }
    }
}
#endif
