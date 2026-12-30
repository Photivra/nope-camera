import AppIntents
import NopeCore

// Video's actions for Siri and the Shortcuts app (issue #22; docs/design/release-1.3-ux.md,
// section 10). Each holds no rules, asks the Assistant Access check first, and hands its request to
// `NopeCore`. None raises the system's microphone alert, returns a video or names its details, and
// none changes a Privacy setting.

/// "Start Recording": opens the app and starts recording a video, after an optional delay.
///
/// It never changes the camera from Photo to Video: one action has one effect, and a shortcut can
/// run ``SetCameraModeIntent`` first.
struct StartRecordingIntent: AppIntent {
    /// The action's name in the Shortcuts app.
    static let title = LocalizedStringResource(
        "Start Recording", comment: "The name of nope.'s action that starts recording a video, in Siri and the Shortcuts app, and the button of the question before it (issue #22, string VT79).")

    /// What the action does, in the Shortcuts app.
    static let description = IntentDescription(
        LocalizedStringResource(
            "Opens nope. and starts recording a video with the current settings, after an optional delay. The camera must be in Video. Needs Assistant Access, in nope. › Settings › Privacy.",
            comment: "Describes nope.'s Start Recording action in the Shortcuts app. Photivra Nope Camera is the app's full name; use it in full and don't shorten it."))

    /// Runs in the background first, as ``TakePhotoIntent``: a refused request never opens the app.
    static let supportedModes: IntentModes = [.background, .foreground(.dynamic)]

    /// The preset delay: none, 3 or 10 seconds, as the self-timer offers.
    @Parameter(
        title: LocalizedStringResource(
            "Recording: Delay", defaultValue: "Delay", comment: "A setting of nope.'s Start Recording action: how long to wait before the recording."),
        default: .noDelay)
    var delay: PhotoDelay

    /// A custom delay in seconds, which replaces ``delay`` when set.
    @Parameter(
        title: LocalizedStringResource(
            "Recording: Custom Delay", defaultValue: "Custom Delay", comment: "A setting of nope.'s Start Recording action: a delay in seconds that you type."),
        description: LocalizedStringResource(
            "A delay in seconds, up to a minute. It replaces the Delay choice. Over 10 seconds, the action ends when the timer starts.",
            comment: "Explains the Custom Delay setting of nope.'s Start Recording action. \"Delay\" is the name of the other setting."),
        // A compile-time constant: PhotoShortcut.maximumDelaySeconds, which also checks the value.
        inclusiveRange: (1, 60))
    var customDelaySeconds: Int?

    /// The app's inbox, which the camera screen serves.
    @Dependency private var inbox: ShortcutInbox

    /// Every gated action needs an unlocked device (issue #82).
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    /// The Assistant Access check (issue #82).
    @Dependency private var gate: AssistantGate

    /// How the action reads in the Shortcuts editor.
    static var parameterSummary: some ParameterSummary {
        Summary("Start recording (delay: \(\.$delay))") {
            \.$customDelaySeconds
        }
    }

    /// Hands the request to the camera screen and says whether the recording started.
    ///
    /// - Returns: The outcome, said by Siri or shown by Shortcuts.
    /// - Throws: The system's error when the question wasn't confirmed, or when the app couldn't be
    ///   brought on screen.
    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        // The photo actions' limits for a delay.
        let seconds = PhotoShortcut(timer: delay.timer, customDelaySeconds: customDelaySeconds, lens: nil, count: nil).delaySeconds
        let answer = try await gate.answer(
            .startRecording, question: AssistantQuestions.startRecording(delaySeconds: seconds), intent: self, opensApp: true
        ) {
            AssistantAnswer(await inbox.submit(.startRecording(delaySeconds: seconds)))
        }
        return .result(dialog: IntentDialog(answer.sentence))
    }
}

/// "Stop Recording": stops the recording and says how it was saved. It doesn't open the app: a
/// recording runs only while the app is open.
struct StopRecordingIntent: AppIntent {
    /// The action's name in the Shortcuts app.
    static let title = LocalizedStringResource(
        "Stop Recording", comment: "The name of nope.'s action that stops recording a video and saves it, in the Shortcuts app, and the button of the question before it (issue #22, string VT80).")

    /// What the action does, in the Shortcuts app.
    static let description = IntentDescription(
        LocalizedStringResource(
            "Stops the video nope. is recording and saves it. Needs Assistant Access, in nope. › Settings › Privacy.",
            comment: "Describes nope.'s Stop Recording action in the Shortcuts app. Photivra Nope Camera is the app's full name; use it in full and don't shorten it."))

    /// The app's inbox, which the camera screen serves.
    @Dependency private var inbox: ShortcutInbox

    /// Every gated action needs an unlocked device (issue #82).
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    /// The Assistant Access check (issue #82).
    @Dependency private var gate: AssistantGate

    /// Hands the request to the camera screen and says how it ended.
    ///
    /// - Returns: The outcome, said by Siri or shown by Shortcuts.
    /// - Throws: The system's error when the question wasn't confirmed.
    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let answer = try await gate.answer(.stopRecording, question: AssistantQuestions.stopRecording, intent: self, opensApp: false) {
            AssistantAnswer(await inbox.submit(.stopRecording))
        }
        return .result(dialog: IntentDialog(answer.sentence))
    }
}

/// "Set Camera Mode": opens the app and changes the camera to Photo or Video, as its button does.
struct SetCameraModeIntent: AppIntent {
    /// The action's name in the Shortcuts app.
    static let title = LocalizedStringResource(
        "Set Camera Mode", comment: "The name of nope.'s action that switches its camera between Photo and Video, in the Shortcuts app (issue #22, string VT81).")

    /// What the action does, in the Shortcuts app.
    static let description = IntentDescription(
        LocalizedStringResource(
            "Opens nope. and switches the camera to Photo or Video. It takes and records nothing. Needs Assistant Access, in nope. › Settings › Privacy.",
            comment: "Describes nope.'s Set Camera Mode action in the Shortcuts app. Photivra Nope Camera is the app's full name; use it in full and don't shorten it."))

    /// Runs in the background first, as ``TakePhotoIntent``: a refused request never opens the app.
    static let supportedModes: IntentModes = [.background, .foreground(.dynamic)]

    /// The mode.
    @Parameter(
        title: LocalizedStringResource("Mode", comment: "The setting of nope.'s Set Camera Mode action: Photo or Video. Also the hidden setting of the action behind its Video control."),
        default: .video)
    var mode: CameraModeChoice

    /// The app's inbox, which the camera screen serves.
    @Dependency private var inbox: ShortcutInbox

    /// Every gated action needs an unlocked device (issue #82).
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    /// The Assistant Access check (issue #82).
    @Dependency private var gate: AssistantGate

    /// How the action reads in the Shortcuts editor.
    static var parameterSummary: some ParameterSummary {
        Summary("Set the camera mode to \(\.$mode)")
    }

    /// Hands the request to the camera screen and says which mode the camera is in.
    ///
    /// - Returns: The outcome, said by Siri or shown by Shortcuts.
    /// - Throws: The system's error when the question wasn't confirmed, or when the app couldn't be
    ///   brought on screen.
    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let mode = mode.mode
        let answer = try await gate.answer(.setCameraMode, question: AssistantQuestions.cameraMode(mode), intent: self, opensApp: true) {
            AssistantAnswer(await inbox.submit(.setCameraMode(mode)))
        }
        return .result(dialog: IntentDialog(answer.sentence))
    }
}

/// "Set Sound": turns Sound for videos on or off, as its switch in Settings does, without opening
/// the app.
struct SetSoundIntent: AppIntent {
    /// The action's name in the Shortcuts app.
    static let title = LocalizedStringResource(
        "Set Sound", comment: "The name of nope.'s action that turns Sound on or off, the setting that records sound with videos, in the Shortcuts app (issue #22, string VT82).")

    /// What the action does, in the Shortcuts app.
    static let description = IntentDescription(
        LocalizedStringResource(
            "Turns Sound for nope.'s videos on or off. Recording sound also needs microphone access, which only nope. itself can ask for. Needs Assistant Access, in nope. › Settings › Privacy.",
            comment: "Describes nope.'s Set Sound action in the Shortcuts app. Sound is the setting's name. Photivra Nope Camera is the app's full name; use it in full and don't shorten it."))

    /// Whether Sound should be on.
    @Parameter(
        title: LocalizedStringResource("Set Sound: Sound", defaultValue: "Sound", comment: "The setting of nope.'s Set Sound action: on or off."),
        default: .on)
    var state: SwitchState

    /// The app's inbox, which the camera screen serves.
    @Dependency private var inbox: ShortcutInbox

    /// The person's settings, the same object the camera screen shows.
    @Dependency private var settings: NopeSettings

    /// Every gated action needs an unlocked device (issue #82).
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    /// The Assistant Access check (issue #82).
    @Dependency private var gate: AssistantGate

    /// How the action reads in the Shortcuts editor.
    static var parameterSummary: some ParameterSummary {
        Summary("Set Sound to \(\.$state)")
    }

    /// Changes the setting and says the new state. The camera hears of the request first, so that
    /// it doesn't answer the change with the system's microphone alert.
    ///
    /// - Returns: The new state, said by Siri or shown by Shortcuts.
    /// - Throws: The system's error when the question wasn't confirmed.
    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let isOn = state.isOn
        let answer = try await gate.answer(.setSound, question: AssistantQuestions.sound(isOn: isOn), intent: self, opensApp: false) {
            let outcome = await inbox.submit(.setSound(isOn: isOn))
            if outcome == .soundSet(isOn: isOn) { settings.setRecordsSound(isOn) }
            return AssistantAnswer(outcome)
        }
        return .result(dialog: IntentDialog(answer.sentence))
    }
}

/// "Set Video Option": turns one of Video's switches on or off, without opening the app.
struct SetVideoOptionIntent: AppIntent {
    /// The action's name in the Shortcuts app.
    static let title = LocalizedStringResource(
        "Set Video Option", comment: "The name of nope.'s action that turns a video setting on or off, in the Shortcuts app (issue #22).")

    /// What the action does, in the Shortcuts app.
    static let description = IntentDescription(
        LocalizedStringResource(
            "Turns one of nope.'s video settings on or off. Needs Assistant Access, in nope. › Settings › Privacy.",
            comment: "Describes nope.'s Set Video Option action in the Shortcuts app. Photivra Nope Camera is the app's full name; use it in full and don't shorten it."))

    /// The setting.
    @Parameter(
        title: LocalizedStringResource("Option", comment: "A setting of nope.'s Set Video Option action: which video setting to turn on or off."),
        default: .redFrame)
    var option: VideoOption

    /// Whether it should be on.
    @Parameter(
        title: LocalizedStringResource("On or Off", comment: "The choice of nope.'s light and night mode actions: on or off."),
        default: .on)
    var state: SwitchState

    /// The person's settings, the same object the camera screen shows.
    @Dependency private var settings: NopeSettings

    /// Every gated action needs an unlocked device (issue #82).
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    /// The Assistant Access check (issue #82).
    @Dependency private var gate: AssistantGate

    /// How the action reads in the Shortcuts editor.
    static var parameterSummary: some ParameterSummary {
        Summary("Turn \(\.$state) \(\.$option)")
    }

    /// Changes the setting and says the new state.
    ///
    /// - Returns: The new state, said by Siri or shown by Shortcuts.
    /// - Throws: The system's error when the question wasn't confirmed.
    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let isOn = state.isOn
        let name = String(localized: option.name)
        let answer = try await gate.answer(
            .setVideoSwitch, question: AssistantQuestions.videoSwitch(named: name, isOn: isOn), intent: self, opensApp: false
        ) {
            settings.setVideoSwitch(option.videoSwitch, isOn: isOn)
            return AssistantAnswer(Self.sentence(name: name, isOn: isOn))
        }
        return .result(dialog: IntentDialog(answer.sentence))
    }

    /// The answer.
    ///
    /// - Parameters:
    ///   - name: The setting's name.
    ///   - isOn: Whether it is on.
    /// - Returns: "Red Frame While Recording is on."
    private static func sentence(name: String, isOn: Bool) -> LocalizedStringResource {
        isOn
            ? LocalizedStringResource("\(name) is on.", comment: "Siri's answer after a video setting of nope. was turned on. The placeholder is the setting's name: Red Frame While Recording or Watch Haptics.")
            : LocalizedStringResource("\(name) is off.", comment: "Siri's answer after a video setting of nope. was turned off. The placeholder is the setting's name: Red Frame While Recording or Watch Haptics.")
    }
}

/// Photo or Video: the choice of ``SetCameraModeIntent``.
enum CameraModeChoice: String, AppEnum {
    /// Photo.
    case photo
    /// Video.
    case video

    /// The type's name in the Shortcuts app.
    static let typeDisplayRepresentation = TypeDisplayRepresentation(
        name: LocalizedStringResource("Mode", comment: "The setting of nope.'s Set Camera Mode action: Photo or Video. Also the hidden setting of the action behind its Video control."))

    /// Each mode's name.
    static let caseDisplayRepresentations: [CameraModeChoice: DisplayRepresentation] = [
        .photo: DisplayRepresentation(
            title: LocalizedStringResource("Camera mode: Photo", defaultValue: "Photo", comment: "A choice of nope.'s Set Camera Mode action: the camera takes photos.")),
        .video: DisplayRepresentation(
            title: LocalizedStringResource("Camera mode: Video", defaultValue: "Video", comment: "A choice of nope.'s Set Camera Mode action: the camera records video.")),
    ]

    /// The mode in `NopeCore`'s requests.
    var mode: CameraMode { self == .photo ? .photo : .video }
}

/// The switches ``SetVideoOptionIntent`` sets, named as Settings names them.
enum VideoOption: String, AppEnum {
    /// Stabilization.
    case stabilization
    /// Low Light Noise Reduction.
    case lowLightNoiseReduction
    /// Smooth Autofocus.
    case smoothFocus
    /// Keep Shutter Angle.
    case keepShutterAngle
    /// Lock Exposure and White Balance.
    case lockExposureAndWhiteBalance
    /// Uncompressed Sound.
    case uncompressedSound
    /// iOS Sound Processing.
    case systemSoundProcessing
    /// Show Timecode.
    case showTimecode
    /// Show Shutter Angle.
    case showShutterAngle
    /// Clean Picture on Monitor.
    case cleanMonitorPicture
    /// Safe Area.
    case safeArea
    /// Red Frame While Recording.
    case redFrame
    /// Flicker Hint.
    case flickerHint
    /// Too Bright Hint.
    case tooBrightHint
    /// Watch Haptics.
    case watchHaptics

    /// The type's name in the Shortcuts app.
    static let typeDisplayRepresentation = TypeDisplayRepresentation(
        name: LocalizedStringResource("Option", comment: "A setting of nope.'s Set Video Option action: which video setting to turn on or off."))

    /// Each setting's name.
    static let caseDisplayRepresentations: [VideoOption: DisplayRepresentation] = [
        .stabilization: DisplayRepresentation(
            title: LocalizedStringResource("Stabilization", comment: "A choice of nope.'s Set Video Option action: steadies the picture of videos, which crops it (issue #22). The name of the switch in nope.'s Settings.")),
        .lowLightNoiseReduction: DisplayRepresentation(
            title: LocalizedStringResource("Low Light Noise Reduction", comment: "A choice of nope.'s Set Video Option action: lets iOS reduce the noise of videos in low light, where the camera can (issue #22). The name of the switch in nope.'s Settings.")),
        .systemSoundProcessing: DisplayRepresentation(
            title: LocalizedStringResource("iOS Sound Processing", comment: "A choice of nope.'s Set Video Option action: lets iOS process the sound of videos as it does for video recording (issue #22). iOS is the system's name. The name of the switch in nope.'s Settings.")),
        .smoothFocus: DisplayRepresentation(
            title: LocalizedStringResource("Smooth Autofocus", comment: "A choice of nope.'s Set Video Option action: autofocus moves the lens more slowly while the camera is in Video. The name of the switch in nope.'s Settings.")),
        .keepShutterAngle: DisplayRepresentation(
            title: LocalizedStringResource("Keep Shutter Angle", comment: "A choice of nope.'s Set Video Option action: a shutter speed set by hand changes with the frame rate, so that the shutter angle stays the same (issue #22). The name of the switch in nope.'s Settings.")),
        .lockExposureAndWhiteBalance: DisplayRepresentation(
            title: LocalizedStringResource("Lock Exposure and White Balance", comment: "A choice of nope.'s Set Video Option action: exposure and white balance stay as they are while a video is recorded (issue #22, string VT108). The name of the switch in nope.'s Settings.")),
        .uncompressedSound: DisplayRepresentation(
            title: LocalizedStringResource("Uncompressed Sound", comment: "A choice of nope.'s Set Video Option action: the sound of videos is recorded without compression, where iOS allows it (issue #22). The name of the switch in nope.'s Settings.")),
        .showTimecode: DisplayRepresentation(
            title: LocalizedStringResource("Show Timecode", comment: "A choice of nope.'s Set Video Option action: shows the timecode on the camera while a video is being recorded (issue #22). The name of the switch in nope.'s Settings.")),
        .showShutterAngle: DisplayRepresentation(
            title: LocalizedStringResource("Show Shutter Angle", comment: "A choice of nope.'s Set Video Option action: the camera shows the shutter's angle, such as 180°, beside the shutter speed in Video. The name of the switch in nope.'s Settings.")),
        .cleanMonitorPicture: DisplayRepresentation(
            title: LocalizedStringResource("Clean Picture on Monitor", comment: "A choice of nope.'s Set Video Option action: in Video, a monitor connected to the iPhone shows only the camera's picture, without the controls. The name of the switch in nope.'s Settings.")),
        .safeArea: DisplayRepresentation(
            title: LocalizedStringResource("Safe Area", comment: "A choice of nope.'s Set Video Option action: a box on the camera's picture in Video that shows how far titles and faces should stay from the edges; never recorded. The name of the switch in nope.'s Settings.")),
        .redFrame: DisplayRepresentation(
            title: LocalizedStringResource("Red Frame While Recording", comment: "A choice of nope.'s Set Video Option action: a red frame around the picture while a video is being recorded (issue #22, string VT32). The name of the switch in nope.'s Settings.")),
        .flickerHint: DisplayRepresentation(
            title: LocalizedStringResource("Flicker Hint", comment: "A choice of nope.'s Set Video Option action: the hint that lights may flicker in a video (string VT115). The name of the switch in nope.'s Settings. Approved by the maintainer, 2026-12-27.")),
        .tooBrightHint: DisplayRepresentation(
            title: LocalizedStringResource("Too Bright Hint", comment: "A choice of nope.'s Set Video Option action: the hint that a video is too bright for the shutter speed the person set. The name of the switch in nope.'s Settings. Approved by the maintainer, 2026-12-28.")),
        .watchHaptics: DisplayRepresentation(
            title: LocalizedStringResource("Watch Haptics", comment: "A choice of nope.'s Set Video Option action: taps on the Apple Watch when a recording changes (issue #22, string VT35). The name of the page in nope.'s Settings.")),
    ]

    /// The setting's name.
    var name: LocalizedStringResource {
        switch self {
        case .stabilization:
            LocalizedStringResource("Stabilization", comment: "A choice of nope.'s Set Video Option action: steadies the picture of videos, which crops it (issue #22). The name of the switch in nope.'s Settings.")
        case .lowLightNoiseReduction:
            LocalizedStringResource("Low Light Noise Reduction", comment: "A choice of nope.'s Set Video Option action: lets iOS reduce the noise of videos in low light, where the camera can (issue #22). The name of the switch in nope.'s Settings.")
        case .systemSoundProcessing:
            LocalizedStringResource("iOS Sound Processing", comment: "A choice of nope.'s Set Video Option action: lets iOS process the sound of videos as it does for video recording (issue #22). iOS is the system's name. The name of the switch in nope.'s Settings.")
        case .smoothFocus:
            LocalizedStringResource("Smooth Autofocus", comment: "A choice of nope.'s Set Video Option action: autofocus moves the lens more slowly while the camera is in Video. The name of the switch in nope.'s Settings.")
        case .keepShutterAngle:
            LocalizedStringResource("Keep Shutter Angle", comment: "A choice of nope.'s Set Video Option action: a shutter speed set by hand changes with the frame rate, so that the shutter angle stays the same (issue #22). The name of the switch in nope.'s Settings.")
        case .lockExposureAndWhiteBalance:
            LocalizedStringResource("Lock Exposure and White Balance", comment: "A choice of nope.'s Set Video Option action: exposure and white balance stay as they are while a video is recorded (issue #22, string VT108). The name of the switch in nope.'s Settings.")
        case .uncompressedSound:
            LocalizedStringResource("Uncompressed Sound", comment: "A choice of nope.'s Set Video Option action: the sound of videos is recorded without compression, where iOS allows it (issue #22). The name of the switch in nope.'s Settings.")
        case .showTimecode:
            LocalizedStringResource("Show Timecode", comment: "A choice of nope.'s Set Video Option action: shows the timecode on the camera while a video is being recorded (issue #22). The name of the switch in nope.'s Settings.")
        case .showShutterAngle:
            LocalizedStringResource("Show Shutter Angle", comment: "A choice of nope.'s Set Video Option action: the camera shows the shutter's angle, such as 180°, beside the shutter speed in Video. The name of the switch in nope.'s Settings.")
        case .cleanMonitorPicture:
            LocalizedStringResource("Clean Picture on Monitor", comment: "A choice of nope.'s Set Video Option action: in Video, a monitor connected to the iPhone shows only the camera's picture, without the controls. The name of the switch in nope.'s Settings.")
        case .safeArea:
            LocalizedStringResource("Safe Area", comment: "A choice of nope.'s Set Video Option action: a box on the camera's picture in Video that shows how far titles and faces should stay from the edges; never recorded. The name of the switch in nope.'s Settings.")
        case .redFrame:
            LocalizedStringResource("Red Frame While Recording", comment: "A choice of nope.'s Set Video Option action: a red frame around the picture while a video is being recorded (issue #22, string VT32). The name of the switch in nope.'s Settings.")
        case .flickerHint:
            LocalizedStringResource("Flicker Hint", comment: "A choice of nope.'s Set Video Option action: the hint that lights may flicker in a video (string VT115). The name of the switch in nope.'s Settings. Approved by the maintainer, 2026-12-27.")
        case .tooBrightHint:
            LocalizedStringResource("Too Bright Hint", comment: "A choice of nope.'s Set Video Option action: the hint that a video is too bright for the shutter speed the person set. The name of the switch in nope.'s Settings. Approved by the maintainer, 2026-12-28.")
        case .watchHaptics:
            LocalizedStringResource("Watch Haptics", comment: "A choice of nope.'s Set Video Option action: taps on the Apple Watch when a recording changes (issue #22, string VT35). The name of the page in nope.'s Settings.")
        }
    }

    /// The setting in `NopeCore`.
    var videoSwitch: VideoSwitch {
        switch self {
        case .stabilization: .stabilization
        case .lowLightNoiseReduction: .lowLightNoiseReduction
        case .systemSoundProcessing: .systemSoundProcessing
        case .smoothFocus: .smoothFocus
        case .keepShutterAngle: .keepShutterAngle
        case .lockExposureAndWhiteBalance: .lockExposureAndWhiteBalance
        case .uncompressedSound: .uncompressedSound
        case .showTimecode: .showTimecode
        case .showShutterAngle: .showShutterAngle
        case .cleanMonitorPicture: .cleanMonitorPicture
        case .safeArea: .safeArea
        case .redFrame: .redFrame
        case .flickerHint: .flickerHint
        case .tooBrightHint: .tooBrightHint
        case .watchHaptics: .watchHaptics
        }
    }
}
