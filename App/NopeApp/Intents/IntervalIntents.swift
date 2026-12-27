import AppIntents
import NopeCore

/// "Start Interval Shooting" for Siri and the Shortcuts app (issue #62): opens the app to the
/// camera and starts an interval series, as Start in Interval Settings does. The series stops
/// after a number of photos or, with a duration, after a time.
///
/// The intent holds no rules (AGENTS.md, "Siri and Shortcuts"): it hands an
/// ``IntervalShortcut`` to the app's ``ShortcutInbox`` and says the outcome. The series is the
/// same as the Interval drive mode's: full-auto photos, or the manual settings while manual
/// controls are on. It runs only while the app is open, with the screen kept awake and dimmed
/// (`SeriesScreenKeeper`), so the app opens first.
///
/// Since 1.2 Siri's phrases and the Shortcuts app's list use ``IntervalShootingIntent`` (issue
/// #390: Apple allows ten App Shortcuts, and Open Light Meter needed one). This action is kept,
/// out of the list, so shortcuts people made with it keep working.
struct StartIntervalIntent: AppIntent {
    /// Not listed in the Shortcuts app since 1.2; ``IntervalShootingIntent`` is.
    static let isDiscoverable = false

    /// The action's name in the Shortcuts app.
    static let title = LocalizedStringResource(
        "Start Interval Shooting", comment: "The name of nope.'s action that starts a series of photos taken at a fixed interval, in the Shortcuts app.")

    /// What the action does, in the Shortcuts app.
    static let description = IntentDescription(
        LocalizedStringResource(
            "Opens nope. and starts a series of photos at a fixed interval. Needs Assistant Access, in nope. › Settings › Privacy.",
            comment: "Describes nope.'s Start Interval Shooting action in the Shortcuts app. Photivra Nope Camera is the app's full name; use it in full and don't shorten it. \"the app\" is Photivra Nope Camera."))

    /// Runs in the background first, so a refused or cancelled request never opens the app;
    /// the app opens once the request is allowed (`continueInForeground`; issue #82, device
    /// check 1 in docs/TESTING.md). The camera needs the app in the foreground.
    static let supportedModes: IntentModes = [.background, .foreground(.dynamic)]

    /// The time between photos in seconds, or `nil` for the interval chosen in Interval Settings.
    @Parameter(
        title: LocalizedStringResource(
            "Seconds Between Photos", comment: "A setting of nope.'s Start Interval Shooting action: the time from one photo to the next, in seconds."),
        // A compile-time constant: IntervalSettings.intervalRange, which also checks the value.
        inclusiveRange: (1, 3600))
    var intervalSeconds: Int?

    /// How many photos, or `nil` for the number chosen in Interval Settings. Without a duration,
    /// the series stops after this number of photos.
    @Parameter(
        title: LocalizedStringResource(
            "Number of Photos", comment: "A setting of nope.'s actions: how many photos to take."),
        // A compile-time constant: IntervalSettings.countRange, which also checks the value.
        inclusiveRange: (2, 999))
    var count: Int?

    /// How long the series runs in minutes, or `nil` to keep the end chosen in Interval
    /// Settings. With a duration the series stops after that time, instead of after a number of
    /// photos; it takes priority over the number of photos.
    @Parameter(
        title: LocalizedStringResource(
            "Duration in Minutes",
            comment: "A setting of nope.'s Start Interval Shooting action: the series stops after this many minutes, instead of after a number of photos."),
        // A compile-time constant: IntervalSettings.durationRange (1 minute to 24 hours) in
        // minutes, which also checks the value.
        inclusiveRange: (1, 1440))
    var durationMinutes: Int?

    /// The app's inbox, which the camera screen serves.
    @Dependency private var inbox: ShortcutInbox

    /// Every gated action needs an unlocked device (issue #82).
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    /// The Assistant Access check (issue #82).
    @Dependency private var gate: AssistantGate

    /// How the action reads in the Shortcuts editor.
    static var parameterSummary: some ParameterSummary {
        Summary("Start interval shooting") {
            \.$intervalSeconds
            \.$count
            \.$durationMinutes
        }
    }

    /// Hands the request to the camera screen and says how it ended.
    ///
    /// - Returns: The outcome, said by Siri or shown by Shortcuts, and the number of photos
    ///   saved ("Photos Saved"): 0, since the series saves its photos after it starts.
    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<Int> & ProvidesDialog {
        let series = IntervalShortcut(
            intervalSeconds: intervalSeconds.map(Double.init), count: count,
            durationSeconds: durationMinutes.map { Double($0) * 60 })
        let answer = try await gate.answer(
            .startInterval, question: AssistantQuestions.startInterval(series), intent: self, opensApp: true
        ) {
            AssistantAnswer(await inbox.submit(.startInterval(series)))
        }
        return .result(value: answer.photosSaved, dialog: IntentDialog(answer.sentence))
    }
}

/// "Stop Interval Shooting" for Siri and the Shortcuts app (issue #62): stops the running
/// series, as its Stop button does. Every photo already taken is saved.
///
/// It doesn't open the app: when no camera screen is open, no series runs
/// (``ShortcutRequest/outcomeWithoutCameraScreen``).
///
/// Kept out of the Shortcuts app's list since 1.2, as ``StartIntervalIntent``.
struct StopIntervalIntent: AppIntent {
    /// Not listed in the Shortcuts app since 1.2; ``IntervalShootingIntent`` is.
    static let isDiscoverable = false

    /// The action's name in the Shortcuts app.
    static let title = LocalizedStringResource(
        "Stop Interval Shooting", comment: "The name of nope.'s action that stops a running series of interval photos, in the Shortcuts app.")

    /// What the action does, in the Shortcuts app.
    static let description = IntentDescription(
        LocalizedStringResource(
            "Stops nope.'s interval series. Photos already taken are kept. Needs Assistant Access, in nope. › Settings › Privacy.",
            comment: "Describes nope.'s Stop Interval Shooting action in the Shortcuts app. Photivra Nope Camera is the app's full name; use it in full and don't shorten it. \"the app\" is Photivra Nope Camera."))

    /// The app's inbox, which the camera screen serves.
    @Dependency private var inbox: ShortcutInbox

    /// Every gated action needs an unlocked device (issue #82).
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    /// The Assistant Access check (issue #82).
    @Dependency private var gate: AssistantGate

    /// Hands the request to the camera screen, if one is open, and says how it ended.
    ///
    /// - Returns: The outcome, said by Siri or shown by Shortcuts.
    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let answer = try await gate.answer(.stopInterval, question: AssistantQuestions.stopInterval, intent: self, opensApp: false) {
            AssistantAnswer(await inbox.submit(.stopInterval))
        }
        return .result(dialog: IntentDialog(answer.sentence))
    }
}

/// Start or stop: the choice of ``IntervalShootingIntent`` (issue #390). An enumeration, so a Siri
/// phrase can name it, as ``SwitchState``.
enum IntervalAction: String, AppEnum {
    /// Starts a series.
    case start
    /// Stops the running series.
    case stop

    /// The type's name in the Shortcuts app.
    static let typeDisplayRepresentation = TypeDisplayRepresentation(
        name: LocalizedStringResource("Start or Stop", comment: "The choice of nope.'s Start or Stop Interval Shooting action: start or stop."))

    /// Each choice's name, also said to Siri in "Start interval shooting in nope.".
    static let caseDisplayRepresentations: [IntervalAction: DisplayRepresentation] = [
        .start: DisplayRepresentation(
            title: LocalizedStringResource(
                "Interval action: Start", defaultValue: "Start",
                comment: "A choice of nope.'s Start or Stop Interval Shooting action, also said to Siri, as in \"Start interval shooting\". Use the word people say to Siri in this language.")),
        .stop: DisplayRepresentation(
            title: LocalizedStringResource(
                "Interval action: Stop", defaultValue: "Stop",
                comment: "A choice of nope.'s Start or Stop Interval Shooting action, also said to Siri, as in \"Stop interval shooting\". Use the word people say to Siri in this language.")),
    ]
}

/// "Start or Stop Interval Shooting" for Siri and the Shortcuts app since 1.2 (issue #390): one
/// action for the series, with a choice of Start or Stop, so its two Siri phrases ("Start interval
/// shooting in nope.", "Stop interval shooting in nope.") take one of Apple's ten App Shortcuts.
/// Start does what ``StartIntervalIntent`` does, with the same settings, and opens the app; Stop
/// does what ``StopIntervalIntent`` does, and doesn't.
struct IntervalShootingIntent: AppIntent {
    /// The action's name in the Shortcuts app.
    static let title = LocalizedStringResource(
        "Start or Stop Interval Shooting", comment: "The name of nope.'s action that starts a series of photos taken at a fixed interval, or stops the running one, in the Shortcuts app.")

    /// What the action does, in the Shortcuts app.
    static let description = IntentDescription(
        LocalizedStringResource(
            "Starts or stops a series of photos at a fixed interval. Start opens nope.; Stop keeps the photos already taken. Needs Assistant Access, in nope. › Settings › Privacy.",
            comment: "Describes nope.'s Start or Stop Interval Shooting action in the Shortcuts app. Photivra Nope Camera is the app's full name; use it in full and don't shorten it."))

    /// As ``StartIntervalIntent``: in the background first, and the app opens only for Start, once
    /// the request is allowed.
    static let supportedModes: IntentModes = [.background, .foreground(.dynamic)]

    /// Start or stop.
    @Parameter(
        title: LocalizedStringResource("Action", comment: "The setting of nope.'s Start or Stop Interval Shooting action: start or stop."),
        default: .start)
    var action: IntervalAction

    /// The time between photos in seconds, or `nil` for the interval chosen in Interval Settings.
    /// Used by Start only, as the two settings below.
    @Parameter(
        title: LocalizedStringResource(
            "Seconds Between Photos", comment: "A setting of nope.'s Start Interval Shooting action: the time from one photo to the next, in seconds."),
        // A compile-time constant: IntervalSettings.intervalRange, which also checks the value.
        inclusiveRange: (1, 3600))
    var intervalSeconds: Int?

    /// How many photos, or `nil` for the number chosen in Interval Settings, as
    /// ``StartIntervalIntent/count``.
    @Parameter(
        title: LocalizedStringResource(
            "Number of Photos", comment: "A setting of nope.'s actions: how many photos to take."),
        // A compile-time constant: IntervalSettings.countRange, which also checks the value.
        inclusiveRange: (2, 999))
    var count: Int?

    /// How long the series runs in minutes, or `nil` to keep the end chosen in Interval Settings,
    /// as ``StartIntervalIntent/durationMinutes``.
    @Parameter(
        title: LocalizedStringResource(
            "Duration in Minutes",
            comment: "A setting of nope.'s Start Interval Shooting action: the series stops after this many minutes, instead of after a number of photos."),
        // A compile-time constant: IntervalSettings.durationRange (1 minute to 24 hours) in
        // minutes, which also checks the value.
        inclusiveRange: (1, 1440))
    var durationMinutes: Int?

    /// The app's inbox, which the camera screen serves.
    @Dependency private var inbox: ShortcutInbox

    /// Every gated action needs an unlocked device (issue #82).
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    /// The Assistant Access check (issue #82).
    @Dependency private var gate: AssistantGate

    /// How the action reads in the Shortcuts editor: Start's settings are offered for Start only.
    static var parameterSummary: some ParameterSummary {
        When(\.$action, .equalTo, .start) {
            Summary("\(\.$action) interval shooting") {
                \.$intervalSeconds
                \.$count
                \.$durationMinutes
            }
        } otherwise: {
            Summary("\(\.$action) interval shooting")
        }
    }

    /// Hands the request to the camera screen and says how it ended, through the same check and
    /// question as the action for that choice alone.
    ///
    /// - Returns: The outcome, said by Siri or shown by Shortcuts.
    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let answer: AssistantAnswer
        switch action {
        case .start:
            let series = IntervalShortcut(
                intervalSeconds: intervalSeconds.map(Double.init), count: count,
                durationSeconds: durationMinutes.map { Double($0) * 60 })
            answer = try await gate.answer(
                .startInterval, question: AssistantQuestions.startInterval(series), intent: self, opensApp: true
            ) {
                AssistantAnswer(await inbox.submit(.startInterval(series)))
            }
        case .stop:
            answer = try await gate.answer(.stopInterval, question: AssistantQuestions.stopInterval, intent: self, opensApp: false) {
                AssistantAnswer(await inbox.submit(.stopInterval))
            }
        }
        return .result(dialog: IntentDialog(answer.sentence))
    }
}
