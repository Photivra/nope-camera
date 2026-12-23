import NopeCore
import NopeUI
import NopeViewfinder
import SwiftUI

/// Draws the viewfinder through Red Viewfinder's brightness-to-red table
/// (`RedViewfinderConfig.table`) while the camera screen asks for it
/// (`EnvironmentValues.drawsViewfinderInRed`: Night Mode and Red Viewfinder on; decision 204 (a)),
/// otherwise through the chosen picture style's table (issue #362, PS2), and as the camera sees
/// it when neither applies. The red table wins over a style (PS18; `ViewfinderTableChoice`).
/// While the camera records Log, the person's own table for it (issue #393) takes the style's
/// place, and reads the signal as recorded.
///
/// The table changes only the screen, never a photo. The camera screen sets the value on the
/// viewfinder alone, so photo thumbnails keep Night Mode's red multiply.
struct RedViewfinder: ViewModifier {
    /// Whether the camera screen asks for the red picture.
    @Environment(\.drawsViewfinderInRed) private var drawsInRed

    /// The chosen, enabled picture style, or `nil` for None.
    let style: PictureStyle?

    /// The person's table for Log video, while the camera records it, or `nil`.
    let preview: ViewfinderTable?

    /// Creates the modifier.
    ///
    /// - Parameters:
    ///   - style: The chosen, enabled picture style, or `nil`.
    ///   - preview: The person's table for Log video, while the camera records it, or `nil`.
    init(style: PictureStyle?, preview: ViewfinderTable?) {
        self.style = style
        self.preview = preview
    }

    /// The viewfinder, with the red table while it is asked for, else the style's table.
    ///
    /// - Parameter content: The viewfinder.
    func body(content: Content) -> some View {
        // One modifier for every case, so the viewfinder stays the same view: a new one attaches a
        // new preview layer to the running session.
        let showsPreview = ViewfinderTableChoice.showsPreview(drawsInRed: drawsInRed, preview: preview)
        return content.viewfinderColorTable(
            showsPreview
                ? preview?.table
                : ViewfinderTableChoice.table(drawsInRed: drawsInRed, redTable: RedViewfinderConfig.table, style: style),
            input: showsPreview ? .recordedSignal : .displayedColor)
    }
}
