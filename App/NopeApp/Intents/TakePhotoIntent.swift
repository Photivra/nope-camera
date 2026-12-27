import AppIntents
import NopeCore

/// "Take Photo" for Siri and the Shortcuts app (issue #62): opens the app to the camera and takes
/// a photo with the current settings, after an optional delay, with an optional lens; with a
/// count above one, a burst of that many separate photos.
///
/// The intent holds no rules (AGENTS.md, "Siri and Shortcuts"): it turns its parameters into a
/// ``PhotoShortcut``, hands it to the app's ``ShortcutInbox``, and says the outcome. The camera
/// screen performs it through `CameraModel`, with the self-timer for a delay. Taking a photo
/// needs the app in the foreground, so the intent opens the app first. Siri hears only whether
/// the photo was saved and signed, never image data or metadata.
struct TakePhotoIntent: AppIntent {
    /// The action's name in the Shortcuts app.
    static let title = LocalizedStringResource(
        "Take Photo", comment: "The name of nope.'s action that takes a photo, in the Shortcuts app and Siri.")

    /// What the action does, in the Shortcuts app.
    static let description = IntentDescription(
        LocalizedStringResource(
            "Opens nope. and takes a photo with the current settings, after an optional delay. Needs Assistant Access, in nope. › Settings › Privacy.",
            comment: "Describes nope.'s Take Photo action in the Shortcuts app. Photivra Nope Camera is the app's full name; use it in full and don't shorten it. \"the app\" is Photivra Nope Camera."))

    /// Runs in the background first, so a refused or cancelled request never opens the app;
    /// the app opens once the request is allowed (`continueInForeground`; issue #82, device
    /// check 1 in docs/TESTING.md). The camera needs the app in the foreground.
    static let supportedModes: IntentModes = [.background, .foreground(.dynamic)]

    /// The preset delay: none, 3 or 10 seconds, as the self-timer offers.
    @Parameter(
        title: LocalizedStringResource(
            "Delay", comment: "A setting of nope.'s Take Photo action: how long to wait before the photo."),
        default: .noDelay)
    var delay: PhotoDelay

    /// A custom delay in seconds, which replaces ``delay`` when set.
    @Parameter(
        title: LocalizedStringResource(
            "Custom Delay", comment: "A setting of nope.'s Take Photo action: a delay in seconds that you type."),
        description: LocalizedStringResource(
            "A delay in seconds, up to a minute. It replaces the Delay choice. Over 10 seconds, the action ends when the timer starts, and Photos Saved is 0.",
            comment: "Explains the Custom Delay setting of nope.'s Take Photo action. \"Delay\" is the name of the other setting; \"Photos Saved\" is the name of the action's result in the Shortcuts app."),
        // A compile-time constant: PhotoShortcut.maximumDelaySeconds, which also checks the value.
        inclusiveRange: (1, 60))
    var customDelaySeconds: Int?

    /// The lens, or `nil` for the lens in use.
    @Parameter(
        title: LocalizedStringResource(
            "Lens", comment: "A setting of nope.'s Take Photo action: which camera to use."))
    var lens: PhotoLens?

    /// How many photos: one, or a burst of up to 50 frames, each its own photo. `nil` for one.
    @Parameter(
        title: LocalizedStringResource(
            "Number of Photos", comment: "A setting of nope.'s actions: how many photos to take."),
        description: LocalizedStringResource(
            "More than one takes a burst: separate photos, as fast as the camera allows, up to 50.",
            comment: "Explains the Number of Photos setting of nope.'s Take Photo action."),
        // A compile-time constant: DriveConfig.options.maximumBurstFrames, which also limits the value.
        inclusiveRange: (1, 50))
    var count: Int?

    /// The app's inbox, which the camera screen serves.
    @Dependency private var inbox: ShortcutInbox

    /// Every gated action needs an unlocked device (issue #82).
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    /// The Assistant Access check (issue #82).
    @Dependency private var gate: AssistantGate

    /// How the action reads in the Shortcuts editor.
    static var parameterSummary: some ParameterSummary {
        Summary("Take a photo (delay: \(\.$delay))") {
            \.$customDelaySeconds
            \.$lens
            \.$count
        }
    }

    /// Hands the request to the camera screen and says how it ended.
    ///
    /// A delay over ``PhotoShortcut/longestDelayAnsweredAfterPhoto`` is answered when the timer
    /// starts, because Siri doesn't wait that long; the photo is taken when it ends (issue #126).
    ///
    /// - Returns: The outcome, said by Siri or shown by Shortcuts, and the number of photos
    ///   saved ("Photos Saved"; 0 when none was, or when the answer came as the timer started).
    /// - Throws: The system's error when the question wasn't confirmed, or when the app couldn't
    ///   be brought on screen (``AssistantGate/answer(_:question:intent:opensApp:run:)``).
    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<Int> & ProvidesDialog {
        let photo = PhotoShortcut(
            timer: delay.timer, customDelaySeconds: customDelaySeconds, lens: lens?.lens, count: count
        ).limited(by: DriveConfig.options)
        let answer = try await gate.answer(.takePhoto, question: AssistantQuestions.takePhoto(photo), intent: self, opensApp: true) {
            AssistantAnswer(await inbox.submit(.takePhoto(photo)))
        }
        return .result(value: answer.photosSaved, dialog: IntentDialog(answer.sentence))
    }
}

/// The preset delays of ``TakePhotoIntent``: the self-timer's 3 and 10 seconds, or none.
enum PhotoDelay: String, AppEnum {
    /// No delay.
    case noDelay
    /// Three seconds.
    case threeSeconds
    /// Ten seconds.
    case tenSeconds

    /// The type's name in the Shortcuts app.
    static let typeDisplayRepresentation = TypeDisplayRepresentation(
        name: LocalizedStringResource(
            "Delay", comment: "A setting of nope.'s Take Photo action: how long to wait before the photo."))

    /// Each delay's name, also used in Siri phrases such as "Take a photo in 10 seconds".
    static let caseDisplayRepresentations: [PhotoDelay: DisplayRepresentation] = [
        .noDelay: DisplayRepresentation(
            title: LocalizedStringResource(
                "No Delay", comment: "A choice of the Delay setting of nope.'s Take Photo action: take the photo at once.")),
        .threeSeconds: DisplayRepresentation(
            title: LocalizedStringResource(
                "3 Seconds", comment: "A choice of the Delay setting of nope.'s Take Photo action, also said to Siri.")),
        .tenSeconds: DisplayRepresentation(
            title: LocalizedStringResource(
                "10 Seconds", comment: "A choice of the Delay setting of nope.'s Take Photo action, also said to Siri.")),
    ]

    /// The self-timer delay, or `nil` for none.
    var timer: SelfTimerDelay? {
        switch self {
        case .noDelay: nil
        case .threeSeconds: .threeSeconds
        case .tenSeconds: .tenSeconds
        }
    }
}

/// The lenses ``TakePhotoIntent`` and ``SwitchLensIntent`` can ask for. A device without the lens says so and takes no
/// photo.
enum PhotoLens: String, AppEnum {
    /// The rear ultra wide camera.
    case ultraWide
    /// The rear wide (main) camera.
    case wide
    /// A rear telephoto camera.
    case telephoto
    /// The front camera: on a device with two front cameras, the default one, named 1× on the
    /// camera. Shortcuts made before ``frontUltraWide`` existed keep this meaning.
    case front
    /// The front ultra wide camera of a device with two front cameras, named 0.5× on the camera,
    /// such as the iPad Air (5th generation)'s (docs/plans/notes-1.1/FL.md). A device without one
    /// says it doesn't have that lens. Added after the other cases: the raw values are stored in
    /// people's shortcuts.
    case frontUltraWide

    /// The type's name in the Shortcuts app.
    static let typeDisplayRepresentation = TypeDisplayRepresentation(
        name: LocalizedStringResource(
            "Lens", comment: "A setting of nope.'s Take Photo action: which camera to use."))

    /// Each lens's name, as the camera's lens buttons name them.
    static let caseDisplayRepresentations: [PhotoLens: DisplayRepresentation] = [
        .ultraWide: DisplayRepresentation(
            title: LocalizedStringResource("Ultra Wide", comment: "The ultra wide rear camera, as a lens choice.")),
        .wide: DisplayRepresentation(
            title: LocalizedStringResource("Wide", comment: "The wide (main) rear camera, as a lens choice.")),
        .telephoto: DisplayRepresentation(
            title: LocalizedStringResource("Telephoto", comment: "The telephoto rear camera, as a lens choice.")),
        .front: DisplayRepresentation(
            title: LocalizedStringResource("Front", comment: "The front (selfie) camera, as a lens choice.")),
        .frontUltraWide: DisplayRepresentation(
            title: LocalizedStringResource(
                "Front Ultra Wide",
                comment: "The front ultra wide camera, as a lens choice. Some devices, such as some iPads, have two front cameras: this one sees wider than the one called Front.")),
    ]

    /// The lens in `NopeCore`'s requests.
    var lens: ShortcutLens {
        switch self {
        case .ultraWide: .ultraWide
        case .wide: .wide
        case .telephoto: .telephoto
        case .front: .front
        case .frontUltraWide: .frontUltraWide
        }
    }
}
