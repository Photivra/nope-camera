import AppIntents
import NopeCore

/// Turns night mode on or off from Siri or the Shortcuts app (issues #61 and #62), with
/// ``NopeSettings/setNightMode(_:)``, as the Night Mode switch in Settings and the tray does.
///
/// It changes only the stored setting, so it runs without opening the app; the camera screen
/// follows the change when it is open.
///
/// Since 1.2 Siri's phrases and the Shortcuts app's list use ``NightModeSwitchIntent`` (issue
/// #195): a phrase can't name a switch, only an enumeration. This action is kept, out of the
/// list, so shortcuts people made with it keep working.
struct SetNightModeIntent: AppIntent {
    /// Not listed in the Shortcuts app since 1.2; ``NightModeSwitchIntent`` is.
    static let isDiscoverable = false

    /// The action's name in the Shortcuts app.
    static let title = LocalizedStringResource(
        "Set Night Mode", comment: "The name of nope.'s action that turns night mode on or off, in the Shortcuts app.")

    /// What the action does, in the Shortcuts app.
    static let description = IntentDescription(
        LocalizedStringResource(
            "Turns nope.'s night mode on or off: every nope. screen in red on black. Needs Assistant Access, in nope. › Settings › Privacy.",
            comment: "Describes nope.'s Set Night Mode action in the Shortcuts app. Photivra Nope Camera is the app's full name; use it in full and don't shorten it. \"the app\" is Photivra Nope Camera."))

    /// Whether night mode should be on.
    @Parameter(
        title: LocalizedStringResource(
            "Night Mode", comment: "The setting of nope.'s Set Night Mode action: on or off."),
        default: true,
        displayName: Bool.IntentDisplayName(
            true: LocalizedStringResource("On", comment: "Night mode turned on, in nope.'s Set Night Mode action."),
            false: LocalizedStringResource("Off", comment: "Night mode turned off, in nope.'s Set Night Mode action.")))
    var isOn: Bool

    /// The person's settings, the same object the camera screen shows.
    @Dependency private var settings: NopeSettings

    /// Every gated action needs an unlocked device (issue #82).
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    /// The Assistant Access check (issue #82).
    @Dependency private var gate: AssistantGate

    /// How the action reads in the Shortcuts editor.
    static var parameterSummary: some ParameterSummary {
        Summary("Set night mode to \(\.$isOn)")
    }

    /// Creates the action with night mode on, for the Shortcuts app.
    init() {}

    /// Creates the action with a fixed choice, for the App Shortcuts phrases.
    ///
    /// - Parameter isOn: Whether night mode should be on.
    init(isOn: Bool) {
        self.isOn = isOn
    }

    /// Changes the setting and says the new state.
    ///
    /// - Returns: The new state, said by Siri or shown by Shortcuts.
    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let isOn = isOn
        let answer = try await gate.answer(.setNightMode, question: AssistantQuestions.nightMode(isOn: isOn), intent: self, opensApp: false) {
            settings.setNightMode(isOn)
            return AssistantAnswer(Self.sentence(isOn: isOn))
        }
        return .result(dialog: IntentDialog(answer.sentence))
    }

    /// Siri's answer once night mode was set.
    ///
    /// - Parameter isOn: Whether night mode is now on.
    /// - Returns: "Night mode is on." or "Night mode is off."
    static func sentence(isOn: Bool) -> LocalizedStringResource {
        isOn
            ? LocalizedStringResource("Night mode is on.", comment: "Siri's answer after nope.'s night mode was turned on.")
            : LocalizedStringResource("Night mode is off.", comment: "Siri's answer after nope.'s night mode was turned off.")
    }
}

/// "Set Night Mode" for Siri and the Shortcuts app since 1.2 (issue #195): the same action as
/// ``SetNightModeIntent``, with On or Off as an enumeration, so the two Siri phrases ("Turn on
/// night mode in nope.", "Turn off night mode in nope.") take one of Apple's ten App Shortcuts.
struct NightModeSwitchIntent: AppIntent {
    /// The action's name in the Shortcuts app, as ``SetNightModeIntent``'s.
    static let title = LocalizedStringResource(
        "Set Night Mode", comment: "The name of nope.'s action that turns night mode on or off, in the Shortcuts app.")

    /// What the action does, in the Shortcuts app, as ``SetNightModeIntent``'s.
    static let description = IntentDescription(
        LocalizedStringResource(
            "Turns nope.'s night mode on or off: every nope. screen in red on black. Needs Assistant Access, in nope. › Settings › Privacy.",
            comment: "Describes nope.'s Set Night Mode action in the Shortcuts app. Photivra Nope Camera is the app's full name; use it in full and don't shorten it. \"the app\" is Photivra Nope Camera."))

    /// Whether night mode should be on.
    @Parameter(
        title: LocalizedStringResource(
            "Night Mode", comment: "The setting of nope.'s Set Night Mode action: on or off."),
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
        Summary("Set night mode to \(\.$state)")
    }

    /// Creates the action with night mode on, for the Shortcuts app.
    init() {}

    /// Creates the action with a fixed choice.
    ///
    /// - Parameter state: On or off.
    init(state: SwitchState) {
        self.state = state
    }

    /// Changes the setting and says the new state, as ``SetNightModeIntent`` does.
    ///
    /// - Returns: The new state, said by Siri or shown by Shortcuts.
    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let isOn = state.isOn
        let answer = try await gate.answer(.setNightMode, question: AssistantQuestions.nightMode(isOn: isOn), intent: self, opensApp: false) {
            settings.setNightMode(isOn)
            return AssistantAnswer(SetNightModeIntent.sentence(isOn: isOn))
        }
        return .result(dialog: IntentDialog(answer.sentence))
    }
}
