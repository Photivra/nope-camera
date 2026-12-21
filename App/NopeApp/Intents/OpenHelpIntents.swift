import AppIntents
import NopeUI

/// "Open Help" for Siri and the Shortcuts app (issue #195; `docs/design/release-1.2.md`,
/// section 7, string 540): opens the app at Help's home page, as Settings › More › Help does.
/// It opens a screen and changes nothing, so it isn't gated (`opens-screen` in
/// `security/assistant-entry-points.txt`, as Open the Camera and Open Assistant Access): it
/// reads no photo and changes no setting. The Lock Screen camera has no Help, and the action
/// runs in the app only.
struct OpenHelpIntent: AppIntent {
    /// The action's name in the Shortcuts app.
    static let title = LocalizedStringResource(
        "Open Help", comment: "The name of nope.'s action that opens nope.'s Help, its guide to every feature and setting, in Siri and the Shortcuts app. Help is the name of the screen.")

    /// What the action does, in the Shortcuts app.
    static let description = IntentDescription(
        LocalizedStringResource(
            "Opens nope.'s Help, the guide to every feature and setting. It changes nothing.",
            comment: "Describes nope.'s Open Help action in the Shortcuts app. Help is the name of the screen in nope. Draft for the review of new wording."))

    /// Help is in the app, so the app opens.
    static let supportedModes: IntentModes = .foreground(.immediate)

    /// Asks the camera screen to open Settings at Help's home page.
    ///
    /// - Returns: An empty result.
    @MainActor
    func perform() async throws -> some IntentResult {
        ScreenRequest.shared.requestHelp()
        return .result()
    }
}

/// "Open Quick Start" for Siri and the Shortcuts app (issue #195; `docs/design/release-1.2.md`,
/// section 7, string 541): opens the app with Quick Start, the short guide, over Settings, as
/// Settings › More › Quick Start does. Not gated, as ``OpenHelpIntent``: it reads no photo and
/// changes no setting.
struct OpenQuickStartIntent: AppIntent {
    /// The action's name in the Shortcuts app.
    static let title = LocalizedStringResource(
        "Open Quick Start", comment: "The name of nope.'s action that opens Quick Start, nope.'s short introduction to the camera, in Siri and the Shortcuts app. Quick Start is the name of the guide.")

    /// What the action does, in the Shortcuts app.
    static let description = IntentDescription(
        LocalizedStringResource(
            "Opens nope.'s Quick Start, a short introduction to the camera. It changes nothing.",
            comment: "Describes nope.'s Open Quick Start action in the Shortcuts app. Quick Start is the name of the guide in nope. Draft for the review of new wording."))

    /// Quick Start is in the app, so the app opens.
    static let supportedModes: IntentModes = .foreground(.immediate)

    /// Asks the camera screen to open Quick Start.
    ///
    /// - Returns: An empty result.
    @MainActor
    func perform() async throws -> some IntentResult {
        ScreenRequest.shared.requestQuickStart()
        return .result()
    }
}
