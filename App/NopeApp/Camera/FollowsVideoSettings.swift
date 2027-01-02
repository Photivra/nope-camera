import NopeCore
import SwiftUI

/// Gives the camera the person's Photo or Video mode and their video settings, keeps the mode the
/// camera was left in, counts the takes of clips saved to a drive (issue #251) and Record Run's timecode,
/// and asks iOS for time to finish a recording when the app leaves the foreground (issue #22). In the app
/// and in the Lock Screen camera.
///
/// The camera waits for a photo, series or recording in progress before it applies a change
/// (`VideoIntent`).
struct FollowsVideoSettings: ViewModifier {
    /// The camera model.
    let model: CameraModel

    /// The person's settings.
    let settings: NopeSettings

    /// Whether the mode is remembered: never for the Lock Screen camera, which leaves the app's
    /// record alone.
    let storesMode: Bool

    /// Whether the app is in the foreground.
    @Environment(\.scenePhase) private var scenePhase

    /// The time to finish a recording after leaving the foreground. The system tells the Lock Screen
    /// camera that its scene is in the background while it is on screen, so there the time is held from
    /// the start of each recording to the end of its save.
    @State private var backgroundTime: any BackgroundTimeRequesting

    /// Creates the modifier.
    ///
    /// - Parameters:
    ///   - model: The camera model.
    ///   - settings: The person's settings.
    ///   - storesMode: Whether the mode is remembered.
    ///   - backgroundTime: Asks for the time to finish a recording.
    init(model: CameraModel, settings: NopeSettings, storesMode: Bool, backgroundTime: any BackgroundTimeRequesting) {
        self.model = model
        self.settings = settings
        self.storesMode = storesMode
        _backgroundTime = State(initialValue: backgroundTime)
    }

    /// Whether a recording still has to be finished, checked or saved.
    private var isFinishing: Bool {
        model.video.state.isActive || model.video.state == .saving
    }

    /// The camera screen, following the settings.
    ///
    /// - Parameter content: The camera screen.
    func body(content: Content) -> some View {
        content
            // The offer first: it decides whether the remembered mode may be used.
            .task(id: settings.cameraModeOffer) { await model.send(.video(.setOffer(settings.cameraModeOffer))) }
            .task(id: settings.video) { await model.send(.video(.setSettings(settings.video))) }
            .task(id: settings.cameraMode) { await model.send(.video(.setMode(settings.cameraMode))) }
            .onChange(of: model.video.mode) { _, mode in
                if storesMode, settings.cameraMode != mode { settings.setCameraMode(mode) }
            }
            // Record Run: the settings keep the count, and the camera moves it on once a video is saved. The
            // Lock Screen camera counts for as long as it runs; the app never sees its count.
            .task(id: settings.recordRun) { await model.send(.video(.setRecordRun(settings.recordRun))) }
            .onChange(of: model.video.recordRun) { _, recordRun in
                if settings.recordRun != recordRun { settings.setRecordRun(recordRun) }
            }
            // The next take, once a clip is saved to a drive under its name.
            .onChange(of: model.video.state) { _, state in
                guard case .saved(let recording) = state, let name = recording.place.savedClipName,
                    let pattern = model.video.options?.clipNames
                else { return }
                var video = settings.video
                video.advanceClipTake(after: name, pattern: pattern)
                settings.setVideo(video)
            }
            // Leaving the camera stops the recording; what was recorded is still finished and
            // saved, in the limited time iOS gives (not a background mode; AGENTS.md, "Battery").
            .onChange(of: scenePhase == .background && isFinishing) { _, needsTime in
                if needsTime {
                    _ = backgroundTime.beginBackgroundTime {}
                } else {
                    backgroundTime.endBackgroundTime()
                }
            }
    }
}
