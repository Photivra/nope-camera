import NopeCore
import SwiftUI

/// The words of the Manual Controls page in Settings (issue #441; docs/design/manual-controls-1.3.md).
/// The controls' own names are `ControlText.name(_:)`.
enum ManualControlsSettingsText {
    /// The row's explanation in Settings › Camera.
    static let rowExplanation = Text(
        "Choose the controls the camera shows.", bundle: .module,
        comment: "Explanation under the Manual Controls row in Settings › Camera: its page chooses which manual controls (ISO, shutter and the others) the camera's row shows while Manual Controls are on (issue #441).")

    /// The row's value: "All" while no control is hidden, otherwise "3 of 6".
    ///
    /// - Parameter hidden: The controls the person hid.
    /// - Returns: The value.
    static func summary(hidden: Set<ManualControl>) -> Text {
        let shown = ManualControlVisibility.shownCount(hidden: hidden)
        guard shown < ManualControl.allCases.count else {
            return Text(
                LocalizedStringResource(
                    "Manual Controls: All", defaultValue: "All", bundle: SettingsText.bundle,
                    comment: "Value of the Manual Controls row in Settings › Camera, and of Controls Shown in Manual Tools, when the camera shows every manual control (issue #441)."))
        }
        // Its own key, as "3 of 6" shares its words with other counts that have other comments.
        let format = String(
            localized: "Manual Controls: %lld of %lld", defaultValue: "%1$lld of %2$lld", bundle: .module,
            comment: "Value of the Manual Controls row in Settings › Camera, and of Controls Shown in Manual Tools, when some controls are hidden: the controls the camera shows (the first number), of all six (the second), such as 3 of 6 (issue #441).")
        return Text(verbatim: String.localizedStringWithFormat(format, shown, ManualControl.allCases.count))
    }

    /// "Controls Shown": the heading over the switches, and the row in Manual Tools that opens the page.
    static let controlsShown = Text(
        "Controls Shown", bundle: .module,
        comment: "Heading over the switches of the Manual Controls page in Settings, one for each manual control, and the name of the row in Manual Tools that opens that page: which controls the camera's row shows (issue #441).")

    /// What a switch that is off does, and when a hidden control shows all the same.
    static let hidingFooter = Text(
        "A control that is off stays on Auto and does not show on the camera. It shows while a preset, Astro or the Light Meter has set it by hand. The choice is the same in Photo and in Video.",
        bundle: .module,
        comment: "Footer of the Manual Controls page in Settings (issue #441): a hidden control is left to the camera; when a preset, the Astro helper or the Light Meter sets its value, it shows until it is back on Auto. Auto, Astro, Light Meter, Photo and Video are names in the app; use their translations.")

    /// Why the last switch that is on can't be turned off.
    static let lastControlFooter = Text(
        "At least one control stays on, so that Manual Controls always has something to show.", bundle: .module,
        comment: "Footer of the Manual Controls page in Settings while only one control's switch is on: that switch can't be turned off (issue #441). Manual Controls is the name of the feature; use its translation.")
}

/// The Manual Controls page of Settings (issue #441; docs/design/manual-controls-1.3.md): a switch for
/// each control, in the order of the camera's row (`ManualControlRow.order`). All are on by default, and
/// the choice is the same in Photo and Video.
///
/// - Turning a switch off hides the control (`NopeSettings.setManualControl(_:isShown:)`) and puts it on
///   Auto (`CameraModel.leaveHiddenManualControl(_:)`), after a recording in progress has ended.
/// - The last switch that is on is disabled, and a sentence under the list says why.
/// - Every control is listed on every device: the lens in use may not be able to set one, and another
///   may.
///
/// VoiceOver reads each switch with the control's name and its state.
struct ManualControlsSettingsView: View {
    /// The settings.
    let settings: NopeSettings

    /// The camera, which puts a control just hidden on Auto, or `nil`.
    let camera: CameraModel?

    /// Creates the page.
    ///
    /// - Parameters:
    ///   - settings: The settings.
    ///   - camera: The camera, or `nil`.
    init(settings: NopeSettings, camera: CameraModel?) {
        self.settings = settings
        self.camera = camera
    }

    /// The switches, then the sentences that explain them.
    var body: some View {
        NopeForm {
            Section {
                ForEach(ManualControlRow.order, id: \.self) { control in
                    Toggle(isOn: Binding(get: { !settings.hiddenManualControls.contains(control) }, set: { show(control, $0) })) {
                        Text(verbatim: ControlText.name(control))
                            .nopeRowLabel()
                    }
                    .disabled(Self.isLastShown(control, hidden: settings.hiddenManualControls))
                    .accessibilityIdentifier(Self.identifier(of: control))
                    .environment(\.switchRowWords, ControlText.name(control).split(whereSeparator: \.isWhitespace).map(String.init))
                }
            } header: {
                ManualControlsSettingsText.controlsShown
            }
            // Rows rather than a section footer, as on Shooting Modes, so they follow Dynamic Type at
            // the largest sizes.
            Section {
                if ManualControlVisibility.shownCount(hidden: settings.hiddenManualControls) == 1 {
                    ManualControlsSettingsText.lastControlFooter
                }
                ManualControlsSettingsText.hidingFooter
            }
            .font(.footnote)
            .foregroundStyle(CameraStyle.secondaryText)
        }
        .navigationTitle(Text(SettingsText.manualControls))
        .navigationBarTitleDisplayMode(.inline)
    }

    /// Shows or hides a control, and puts one just hidden on Auto.
    ///
    /// - Parameters:
    ///   - control: The control.
    ///   - isShown: Whether the camera shows it.
    private func show(_ control: ManualControl, _ isShown: Bool) {
        settings.setManualControl(control, isShown: isShown)
        guard !isShown, let camera else { return }
        Task { await camera.leaveHiddenManualControl(control) }
    }

    /// Whether a control is the only one still shown, so that its switch can't be turned off.
    ///
    /// - Parameters:
    ///   - control: The control.
    ///   - hidden: The controls the person hid.
    static func isLastShown(_ control: ManualControl, hidden: Set<ManualControl>) -> Bool {
        !hidden.contains(control) && !ManualControlVisibility.canHide(control, hidden: hidden)
    }

    /// The accessibility identifier of a control's switch, "settings.manualControls.iso", so UI tests
    /// find it whatever the language.
    ///
    /// - Parameter control: The control.
    /// - Returns: The identifier.
    static func identifier(of control: ManualControl) -> String {
        "\(SettingsID.manualControls.rawValue).\(control.rawValue)"
    }
}
