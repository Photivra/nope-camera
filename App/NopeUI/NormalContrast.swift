import NopeCore
import SwiftUI

/// The words of Normal Contrast LUT (issue #393; decision V25). Claims are in `Honesty.xcstrings`.
enum NormalContrastText {
    /// The line under the switch: what it changes, and what it doesn't.
    static let explanation = Text(
        "Shows Log like ordinary video, on the camera only. The recording isn't changed.", tableName: "Honesty", bundle: .module,
        comment: "Explains the Normal Contrast LUT switch on the Video page in Settings, shown for a Log format: a color table of the app's own shows Log video with the contrast of ordinary video, on the screen only (issue #393). Must not claim more than the English. Approved by the maintainer, 2026-12-28.")

    /// The label on the picture while Normal Contrast is drawn (string VT87).
    static let label =
        LocalizedStringResource(
            "Preview: normal contrast. Not recorded.", table: "Honesty", bundle: SettingsText.bundle,
            comment: "On the camera's picture while Log video is shown with the contrast of ordinary video: only the picture on the screen is changed (issue #22, string VT87). Must not claim more than the English. Approved by the maintainer, 2026-12-23.")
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

/// "Preview: normal contrast. Not recorded.", on the camera's picture while Log video is drawn through
/// the app's table (issue #393), so nobody takes the picture on the screen for the recording.
struct ViewfinderPreviewLabel: View {
    /// The camera.
    let model: CameraModel

    /// The person's settings.
    let settings: NopeSettings

    /// Creates the label.
    ///
    /// - Parameters:
    ///   - model: The camera.
    ///   - settings: The person's settings.
    init(model: CameraModel, settings: NopeSettings) {
        self.model = model
        self.settings = settings
    }

    /// The label, or nothing while no table is drawn: Red Viewfinder's table replaces it.
    var body: some View {
        let drawsInRed = settings.isNightModeOn && settings.tintsViewfinderInNightMode
        let preview = LogPreview(settings: settings, isInVideo: model.video.isOn, plan: model.video.plan)
        if ViewfinderTableChoice.showsPreview(drawsInRed: drawsInRed, preview: preview) {
            Text(NormalContrastText.label)
                .font(NopeFont.status)
                .foregroundStyle(NopeColor.label)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, NopeSpace.s)
                .padding(.vertical, NopeSpace.xs)
                .nopeBackground(.backing, in: RoundedRectangle(cornerRadius: NopeRadius.small))
                .accessibilityIdentifier("viewfinderPreviewLabel")
        }
    }
}
