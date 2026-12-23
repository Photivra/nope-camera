import AppIntents
import SwiftUI
import WidgetKit

/// A button that opens the app with the camera in Video, for Control Center, the Lock Screen and
/// the Action button (issue #22), with ``OpenVideoControlIntent``. It never starts a recording, and
/// a locked device asks to unlock first.
struct VideoControl: ControlWidget {
    /// The control: the symbol of the camera's Video button and the control's name.
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: NopeControlKind.video) {
            ControlWidgetButton(action: OpenVideoControlIntent()) {
                Label {
                    Text("Open nope. in Video", comment: "The name of nope.'s control that opens its camera ready to record video, in the controls gallery (issue #22, string VT83). Keep \"nope.\" unchanged.")
                } icon: {
                    Image(systemName: "video")
                }
            }
        }
        .displayName(
            LocalizedStringResource(
                "Open nope. in Video", comment: "The name of nope.'s control that opens its camera ready to record video, in the controls gallery (issue #22, string VT83). Keep \"nope.\" unchanged."))
        .description(
            LocalizedStringResource(
                "Opens nope. with the camera in Video. It doesn't start recording.",
                comment: "Describes nope.'s Open nope. in Video control in the controls gallery (issue #22)."))
    }
}
