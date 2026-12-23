import AppIntents
import SwiftUI
import WidgetKit

/// A button that opens the app with the Light Meter over the camera, for Control Center, the Lock
/// Screen and the Action button (WidgetKit controls, iOS 18; issue #390), with
/// ``OpenLightMeterControlIntent``. A locked device asks to unlock first. It shows no reading: the
/// camera runs only while the app is open.
struct LightMeterControl: ControlWidget {
    /// The control: the symbol of Q's Light Meter tile and the page's name.
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: NopeControlKind.lightMeter) {
            ControlWidgetButton(action: OpenLightMeterControlIntent()) {
                Label {
                    Text("Light Meter", comment: "The name of nope.'s page that shows the camera's exposure reading, and of the control that opens it.")
                } icon: {
                    Image(systemName: "gauge.with.needle")
                }
            }
        }
        .displayName(
            LocalizedStringResource(
                "Light Meter", comment: "The name of nope.'s page that shows the camera's exposure reading, and of the control that opens it."))
        .description(
            LocalizedStringResource(
                "Opens nope.'s Light Meter. It changes no setting and takes no photo.",
                comment: "Describes what nope.'s Open Light Meter action and Light Meter control do, in the Shortcuts app and the controls gallery. Light Meter is the name of the page."))
    }
}
