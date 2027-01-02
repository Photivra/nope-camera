import NopeCore
import SwiftUI

/// The words of Normal Contrast LUT (issue #393; decision V25). Claims are in `Honesty.xcstrings`.
enum NormalContrastText {
    /// The line under the switch: what it changes, and what it doesn't.
    static let explanation = Text(
        "Shows Log like ordinary video, on the camera only. The recording isn't changed.", tableName: "Honesty", bundle: .module,
        comment: "Explains the Normal Contrast LUT switch on the Video page in Settings, shown for a Log format: a color table of the app's own shows Log video with the contrast of ordinary video, on the screen only (issue #393). Must not claim more than the English. Approved by the maintainer, 2026-12-28.")
}

/// The Normal Contrast LUT switch among Manual Tools' live aids (decision V21). Shown only while the
/// camera records Log.
struct NormalContrastToggle: View {
    /// The camera.
    let model: CameraModel

    /// The person's settings, which keep the choice.
    let settings: NopeSettings

    /// Creates the switch.
    ///
    /// - Parameters:
    ///   - model: The camera.
    ///   - settings: The person's settings.
    init(model: CameraModel, settings: NopeSettings) {
        self.model = model
        self.settings = settings
    }

    /// The switch, or nothing.
    var body: some View {
        if model.video.isOn, model.video.plan?.format.logCurve != nil {
            Toggle(
                isOn: Binding(
                    get: { settings.video.showsNormalContrast }, set: { isOn in settings.changeVideo { $0.showsNormalContrast = isOn } })
            ) {
                SettingLabel(title: Text(SettingsText.videoNormalContrast), explanation: NormalContrastText.explanation)
            }
            .accessibilityIdentifier("manualTools.normalContrast")
        }
    }
}
