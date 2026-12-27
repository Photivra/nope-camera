// The Light Meter control (issue #390) is described by the NopeControls widget extension and
// opens the app, so its intent is in both (App/Shared), as Apple requires. The Lock Screen
// capture extension also builds App/Shared, but has no control.
#if !NOPE_CAPTURE_EXTENSION
import AppIntents

/// Opens the app with the Light Meter over the camera, from the Light Meter control in Control
/// Center, on the Lock Screen or on the Action button (issue #390).
///
/// An `OpenIntent`, in the app and in the control's widget extension, because Apple asks for both
/// to open an app from a control ([Creating controls to perform actions across the
/// system](https://developer.apple.com/documentation/widgetkit/creating-controls-to-perform-actions-across-the-system),
/// "Open your app with a control"). The system runs it in the app, where
/// ``LightMeterControlActions/open`` does the work.
///
/// On a locked device the system asks to unlock first (`authenticationPolicy`). The Lock Screen
/// camera can't be opened at the Light Meter: the system passes it no request, only the settings
/// copy the app wrote earlier (docs/ARCHITECTURE.md).
///
/// It reads no photo and changes no setting. Hidden from the Shortcuts app, which has the app's
/// own Open Light Meter action.
struct OpenLightMeterControlIntent: OpenIntent {
    /// The action's name, as Open Light Meter's.
    static let title = LocalizedStringResource(
        "Open Light Meter", comment: "The name of nope.'s action that opens the Light Meter, the page that shows the camera's exposure reading, in Siri and the Shortcuts app. Light Meter is the name of the page.")

    /// Only the control runs it.
    static let isDiscoverable = false

    /// Asks to unlock a locked device before the app opens.
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    /// The page to open, which `OpenIntent` requires: always the Light Meter.
    @Parameter(
        title: LocalizedStringResource("Page", comment: "The setting of the action behind nope.'s Light Meter control: the page it opens. Not shown to people."),
        default: .lightMeter)
    var target: ControlPage

    /// Creates the action.
    init() {}

    /// Asks the app to open the Light Meter.
    ///
    /// - Returns: An empty result.
    @MainActor
    func perform() async throws -> some IntentResult {
        LightMeterControlActions.open?()
        return .result()
    }
}

/// The pages a control can open (``OpenLightMeterControlIntent``).
enum ControlPage: String, AppEnum {
    /// The Light Meter.
    case lightMeter

    /// The type's name.
    static let typeDisplayRepresentation = TypeDisplayRepresentation(
        name: LocalizedStringResource("Page", comment: "The setting of the action behind nope.'s Light Meter control: the page it opens. Not shown to people."))

    /// Each page's name.
    static let caseDisplayRepresentations: [ControlPage: DisplayRepresentation] = [
        .lightMeter: DisplayRepresentation(
            title: LocalizedStringResource("Light Meter", comment: "The name of nope.'s page that shows the camera's exposure reading, and of the control that opens it."))
    ]
}

/// What the Light Meter control does, set by the app when it starts. In the widget extension it
/// stays `nil`: the intent runs in the app.
@MainActor
enum LightMeterControlActions {
    /// Opens the Light Meter over the camera.
    static var open: (@MainActor () -> Void)?
}
#endif
