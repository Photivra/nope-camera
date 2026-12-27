import AppIntents
import NopeCore

/// "Measure White Balance" for the Shortcuts app (issue #418): measures the white balance from a
/// gray card in the middle of the picture and sets it, as Measure and then Set in the White
/// Balance dial do.
///
/// Shortcuts only, with no Siri phrase: the person has to hold the card in front of the camera
/// first, and Apple allows ten App Shortcuts (issue #195). The action shows no box; its
/// description says where the card goes. The intent holds no rules (AGENTS.md, "Siri and
/// Shortcuts"): it hands ``ShortcutRequest/measureWhiteBalance`` to the app's ``ShortcutInbox``,
/// and the camera decides whether a measurement is offered (`CameraModel.canMeasureWhiteBalance`).
/// The camera has to run, so the app opens first.
struct MeasureWhiteBalanceIntent: AppIntent {
    /// The action's name in the Shortcuts app.
    static let title = LocalizedStringResource(
        "Measure White Balance", comment: "The name of nope.'s action that measures the white balance from a gray card and sets it, in the Shortcuts app (issue #418).")

    /// What the action does, in the Shortcuts app.
    static let description = IntentDescription(
        LocalizedStringResource(
            "Opens nope. and sets the white balance from what is in the middle of the picture. Hold a gray card or a plain white or gray surface there first, in the same light as your subject. Needs Manual Controls, and Assistant Access, in nope. › Settings › Privacy.",
            comment: "Describes nope.'s Measure White Balance action in the Shortcuts app (issue #418). The app does not check that the surface is gray; never say that it does. Manual Controls is the name of the camera's switch. Photivra Nope Camera is the app's full name; use it in full and don't shorten it. \"the app\" is Photivra Nope Camera."))

    /// Runs in the background first, so a refused or cancelled request never opens the app;
    /// the app opens once the request is allowed (`continueInForeground`; issue #82, device
    /// check 1 in docs/TESTING.md). The camera needs the app in the foreground.
    static let supportedModes: IntentModes = [.background, .foreground(.dynamic)]

    /// The app's inbox, which the camera screen serves.
    @Dependency private var inbox: ShortcutInbox

    /// Every gated action needs an unlocked device (issue #82).
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    /// The Assistant Access check (issue #82).
    @Dependency private var gate: AssistantGate

    /// Hands the request to the camera screen and says how it ended.
    ///
    /// - Returns: The outcome, said by Siri or shown by Shortcuts.
    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let answer = try await gate.answer(
            .measureWhiteBalance, question: AssistantQuestions.measureWhiteBalance, intent: self, opensApp: true
        ) {
            AssistantAnswer(await inbox.submit(.measureWhiteBalance))
        }
        return .result(dialog: IntentDialog(answer.sentence))
    }
}
