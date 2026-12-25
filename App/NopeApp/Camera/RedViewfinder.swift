import NopeCore
import NopeUI
import NopeViewfinder
import SwiftUI

/// Draws the viewfinder through Red Viewfinder's brightness-to-red table
/// (`RedViewfinderConfig.table`) while the camera screen asks for it
/// (`EnvironmentValues.drawsViewfinderInRed`: Night Mode and Red Viewfinder on; decision 204 (a)),
/// otherwise through the chosen picture style's table (issue #362, PS2), and as the camera sees
/// it when neither applies. The red table wins over a style (PS18; `ViewfinderTableChoice`).
/// While the camera records Log, the table chosen in Viewfinder Look (issue #393) takes the
/// style's place, and reads the signal as recorded.
///
/// The table changes only the screen, never a photo. The camera screen sets the value on the
/// viewfinder alone, so photo thumbnails keep Night Mode's red multiply.
struct RedViewfinder: ViewModifier {
    /// Whether the camera screen asks for the red picture.
    @Environment(\.drawsViewfinderInRed) private var drawsInRed

    /// The chosen, enabled picture style, or `nil` for None.
    let style: PictureStyle?

    /// How Log video is shown while the camera records it, or `nil` for as recorded.
    let preview: LogPreview?

    /// The app's own table for Log video, once it is read, with the log format it is for.
    @State private var normalContrast: (curve: VideoFormat.LogCurve, table: ColorLookupTable?)?

    /// Creates the modifier.
    ///
    /// - Parameters:
    ///   - style: The chosen, enabled picture style, or `nil`.
    ///   - preview: How Log video is shown while the camera records it, or `nil`.
    init(style: PictureStyle?, preview: LogPreview?) {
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
                ? previewTable
                : ViewfinderTableChoice.table(drawsInRed: drawsInRed, redTable: RedViewfinderConfig.table, style: style),
            input: showsPreview ? previewInput : .displayedColor)
            // Reading a table takes longer than a frame of the interface may (measured on a Mac on
            // 2026-12-25: 23 to 56 ms), so it is read in the background; the picture is as recorded
            // until then.
            .task(id: previewCurve) {
                guard let curve = previewCurve else { return }
                let table = await Task.detached { NormalContrastTables.table(for: curve) }.value
                if !Task.isCancelled { normalContrast = (curve, table) }
            }
    }

    /// The table for Log video: the app's own for the log format, or the person's.
    private var previewTable: ColorLookupTable? {
        switch preview {
        case .normalContrast(let curve): normalContrast?.curve == curve ? normalContrast?.table : nil
        case .table(let table): table.table
        case nil: nil
        }
    }

    /// The log format to show through the app's own table, or `nil` when it isn't in use.
    private var previewCurve: VideoFormat.LogCurve? {
        if case .normalContrast(let curve) = preview { curve } else { nil }
    }

    /// What that table reads, and what its output is made for: an sRGB screen for the app's own
    /// (`NormalContrastConfig`), Rec. 709 for the person's.
    private var previewInput: ViewfinderTableInput {
        if case .normalContrast = preview { .recordedSignalToSRGB } else { .recordedSignal }
    }
}

/// The app's own tables for Log video (`NormalContrastConfig`), each read from its file the first
/// time it is asked for and then kept.
private enum NormalContrastTables {
    /// The table for a log format. It is `nil` only if the app's own file were missing or damaged,
    /// which the unit tests show it isn't.
    ///
    /// - Parameter curve: The log format.
    /// - Returns: The table.
    static func table(for curve: VideoFormat.LogCurve) -> ColorLookupTable? {
        switch curve {
        case .appleLog: appleLog
        case .appleLog2: appleLog2
        }
    }

    /// The table for Apple Log.
    private static let appleLog = read(.appleLog)

    /// The table for Apple Log 2.
    private static let appleLog2 = read(.appleLog2)

    /// Reads a log format's table from its file.
    ///
    /// - Parameter curve: The log format.
    /// - Returns: The table.
    private static func read(_ curve: VideoFormat.LogCurve) -> ColorLookupTable? {
        PreviewTableFile.table(named: NormalContrastConfig.fileName(for: curve), size: NormalContrastConfig.size)
    }
}
