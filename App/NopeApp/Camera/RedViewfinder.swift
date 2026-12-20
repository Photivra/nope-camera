import NopeUI
import NopeViewfinder
import SwiftUI

/// Draws the viewfinder through Red Viewfinder's brightness-to-red table
/// (`RedViewfinderConfig.table`) while the camera screen asks for it
/// (`EnvironmentValues.drawsViewfinderInRed`: Night Mode and Red Viewfinder on; decision 204 (a)),
/// and as the camera sees it otherwise.
///
/// The table changes only the screen, never a photo. The camera screen sets the value on the
/// viewfinder alone, so photo thumbnails keep Night Mode's red multiply.
struct RedViewfinder: ViewModifier {
    /// Whether the camera screen asks for the red picture.
    @Environment(\.drawsViewfinderInRed) private var drawsInRed

    /// Creates the modifier.
    init() {}

    /// The viewfinder, with the red table while it is asked for.
    ///
    /// - Parameter content: The viewfinder.
    func body(content: Content) -> some View {
        content.viewfinderColorTable(drawsInRed ? RedViewfinderConfig.table : nil)
    }
}
