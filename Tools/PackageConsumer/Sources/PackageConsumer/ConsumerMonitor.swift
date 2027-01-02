import NopeCapture
import NopeCore
import NopeViewfinder
import NopeWatchLink
import SwiftUI

/// The viewfinder of a video as an app's own screen shows it, made with plain imports only: a Log
/// preview table on the device's screen, and the picture alone on a connected monitor.
struct ConsumerMonitorCamera: View {
    /// The camera model.
    let model: CameraModel

    /// The app's settings.
    let settings: NopeSettings

    /// The tables that preview Log video.
    let tables: ViewfinderTables

    /// The preview of what is being recorded, or `nil` for a format without Log.
    private var preview: ColorLookupTable? {
        tables.preview(for: settings.video, recording: model.video.plan?.format)?.table
    }

    /// What the monitor shows, or `nil` where the system mirrors the screen.
    private var monitor: MonitorPicture? {
        guard MonitorPicture.isSupported, settings.video.showsCleanMonitorPicture else { return nil }
        return preview.map { MonitorPicture(table: $0, input: .recordedSignal) } ?? MonitorPicture()
    }

    /// The viewfinder.
    var body: some View {
        if let source = model.previewSource {
            Viewfinder(source: source, background: .black)
                .viewfinderColorTable(preview, input: .recordedSignal)
                .cleanMonitorPicture(monitor)
        }
    }
}

/// The smaller pieces 1.3 added to the adapters.
@MainActor
enum ConsumerAdapters {
    /// A saver that moves each checked video into a folder of the app's own in place of Photos, and
    /// makes the two files of a take ready at the same time where there is room for both.
    ///
    /// - Parameter folder: The folder.
    /// - Returns: The saver, which signs nothing.
    static func makeFolderSaver(folder: ConsumerMovieFolder) -> RecordingSaver {
        RecordingSaver(
            library: folder, rewriter: SystemMovieRewriter(brand: ConsumerConfiguration.brand), signer: nil,
            freeBytes: SystemFreeSpace.bytes(at:))
    }

    /// Plays one haptic pattern on the watch, so that a person can choose it in the phone's settings.
    ///
    /// - Parameter watch: The phone's end of the watch link.
    static func tryHaptic(on watch: PhoneWatchSession) {
        if watch.hapticTrial.isAvailable { watch.hapticTrial.tryPattern(.success) }
    }
}
