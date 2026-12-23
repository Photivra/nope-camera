// The Open in Video control (issue #22) is described by the NopeControls widget extension and
// opens the app, so its intent is in both (App/Shared), as the Light Meter control's.
#if !NOPE_CAPTURE_EXTENSION
import AppIntents

/// Opens the app with the camera in Video, from the control in Control Center, on the Lock Screen
/// or on the Action button (issue #22; docs/design/release-1.3-ux.md, section 10).
///
/// It never starts a recording: a control pressed in a pocket must not record. An `OpenIntent`
/// for the reasons ``OpenLightMeterControlIntent`` gives; the system runs it in the app, where
/// ``VideoControlActions/open`` does the work. On a locked device the system asks to unlock first
/// (`authenticationPolicy`): the Lock Screen camera can't be asked for Video.
///
/// Hidden from the Shortcuts app, which has the app's own Set Camera Mode action.
struct OpenVideoControlIntent: OpenIntent {
    /// The action's name, as the control's.
    static let title = LocalizedStringResource(
        "Open nope. in Video", comment: "The name of nope.'s control that opens its camera ready to record video, in the controls gallery (issue #22, string VT83). Keep \"nope.\" unchanged.")

    /// Only the control runs it.
    static let isDiscoverable = false

    /// Asks to unlock a locked device before the app opens.
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    /// The mode to open the camera in, which `OpenIntent` requires: always Video.
    @Parameter(
        title: LocalizedStringResource("Mode", comment: "The setting of nope.'s Set Camera Mode action: Photo or Video. Also the hidden setting of the action behind its Video control."),
        default: .video)
    var target: ControlCameraMode

    /// Creates the action.
    init() {}

    /// Asks the app to open the camera in Video.
    ///
    /// - Returns: An empty result.
    @MainActor
    func perform() async throws -> some IntentResult {
        VideoControlActions.open?()
        return .result()
    }
}

/// The modes a control can open the camera in (``OpenVideoControlIntent``).
enum ControlCameraMode: String, AppEnum {
    /// Video.
    case video

    /// The type's name.
    static let typeDisplayRepresentation = TypeDisplayRepresentation(
        name: LocalizedStringResource("Mode", comment: "The setting of nope.'s Set Camera Mode action: Photo or Video. Also the hidden setting of the action behind its Video control."))

    /// The mode's name.
    static let caseDisplayRepresentations: [ControlCameraMode: DisplayRepresentation] = [
        .video: DisplayRepresentation(
            title: LocalizedStringResource("Camera mode: Video", defaultValue: "Video", comment: "A choice of nope.'s Set Camera Mode action: the camera records video."))
    ]
}

/// What the Open in Video control does, set by the app when it starts. In the widget extension it
/// stays `nil`: the intent runs in the app.
@MainActor
enum VideoControlActions {
    /// Opens the camera in Video.
    static var open: (@MainActor () -> Void)?
}
#endif
