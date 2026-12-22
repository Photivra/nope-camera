import AppIntents
import NopeUI

/// "Open Light Meter" for Siri and the Shortcuts app (issue #390): opens the app with the Light
/// Meter over the camera, the page Q's Light Meter tile opens, with Manual Controls on or off. It
/// opens a screen, takes no photo and changes no setting, so it isn't gated (`opens-screen` in
/// `security/assistant-entry-points.txt`, as ``OpenHelpIntent``).
///
/// The Light Meter control has its own action, ``OpenLightMeterControlIntent``.
struct OpenLightMeterIntent: AppIntent {
    /// The action's name in the Shortcuts app.
    static let title = LocalizedStringResource(
        "Open Light Meter", comment: "The name of nope.'s action that opens the Light Meter, the page that shows the camera's exposure reading, in Siri and the Shortcuts app. Light Meter is the name of the page.")

    /// What the action does, in the Shortcuts app.
    static let description = IntentDescription(
        LocalizedStringResource(
            "Opens nope.'s Light Meter. It changes no setting and takes no photo.",
            comment: "Describes what nope.'s Open Light Meter action and Light Meter control do, in the Shortcuts app and the controls gallery. Light Meter is the name of the page."))

    /// The meter needs the camera, which runs only while the app is open.
    static let supportedModes: IntentModes = .foreground(.immediate)

    /// Asks the camera screen to open the Light Meter.
    ///
    /// - Returns: An empty result.
    @MainActor
    func perform() async throws -> some IntentResult {
        ScreenRequest.shared.requestLightMeter()
        return .result()
    }
}
