#if DEBUG
// Debug-only: the simulated backend's picture for the UI tests. Compiled only in the Debug
// configuration; Release builds and the Lock Screen camera show `ViewfinderPlaceholder`, the
// same dark gray (`ViewfinderConfig.backgroundWhite`) this view shows without a launch argument, drawn through
// Red Viewfinder's table while the camera screen asks for the red picture.

import NopeUI
import NopeViewfinder
import SwiftUI

/// The viewfinder's placeholder in Debug builds of the app: the plain color a UI test asks for
/// with `-NopeSimulatedViewfinder white`, `yellow` or `black`, to check contrast over the
/// brightest and darkest scenes (issue #68, "Contrast"; issue #250), or with `target` a white
/// square on black, to check the focus magnifier enlarges the picture. With
/// `-NopeSimulatedViewfinderImage <path>`, the still from that file, for store screenshots
/// (``SimulatedViewfinderImage``). Without any of them, the standard dark gray. A plain color,
/// the target and the gray go through Red Viewfinder's table while it is asked for.
struct SimulatedViewfinderPlaceholder: View {
    /// Whether the camera screen asks for Red Viewfinder's red picture: a plain color or the
    /// target is then drawn as `RedViewfinderConfig.table` maps it, as the table mode draws
    /// camera frames.
    @Environment(\.drawsViewfinderInRed) private var drawsInRed

    /// The picture the launch arguments ask for.
    var body: some View {
        if let still = SimulatedViewfinderImage.image {
            SimulatedViewfinderImage.view(still)
        } else if SimulatedCameraLaunch.showsTargetViewfinder {
            SimulatedCameraLaunch.targetViewfinder(shown: shown)
        } else if let rgb = SimulatedCameraLaunch.viewfinderComponents {
            shown(rgb)
        } else {
            // The standard gray goes through the table too, so Night Mode's red picture holds no
            // other color without a launch argument either (LevelUpUITests).
            let white = ViewfinderConfig.backgroundWhite
            ViewfinderPlaceholder(background: shown((white, white, white)))
        }
    }

    /// A plain color as the viewfinder shows it: through Red Viewfinder's table while the camera
    /// screen asks for it (the Simulator has no camera frames for the table mode), otherwise as
    /// it is.
    ///
    /// - Parameter rgb: The color's sRGB components.
    /// - Returns: The color to draw.
    func shown(_ rgb: (red: Double, green: Double, blue: Double)) -> Color {
        guard drawsInRed, let table = RedViewfinderConfig.table else {
            return Color(.sRGB, red: rgb.red, green: rgb.green, blue: rgb.blue)
        }
        let red = table.color(for: .init(red: Float(rgb.red), green: Float(rgb.green), blue: Float(rgb.blue)))
        return Color(.sRGB, red: Double(red.red), green: Double(red.green), blue: Double(red.blue))
    }
}
#endif
