import NopeCore
import SwiftUI

/// The words of the Camera Control page and of the pickers the button shows (the maintainer's
/// decision of 2026-12-27; docs/design/camera-control.md). "Camera Control" is Apple's name for
/// the button.
enum CameraControlText {
    /// The row's explanation in Settings › Camera.
    static let rowExplanation = Text(
        "Choose what a light press on the Camera Control changes.", bundle: .module,
        comment: "Explanation under the Camera Control row in Settings › Camera. Camera Control is Apple's name for the button on the side of some iPhones; use Apple's translation. A light press is Apple's term for pressing it gently, which shows a setting to slide through; a full press takes the photo.")

    /// The row's value: "Off" while no listed setting is on, otherwise "2 of 5": the settings on,
    /// of those the page lists on this device.
    ///
    /// - Parameters:
    ///   - items: The settings that are on.
    ///   - offered: The settings the page lists (`CameraControlOffer.items(on:)`); all by default.
    /// - Returns: The value.
    static func summary(_ items: [CaptureControlItem], offered: [CaptureControlItem] = CaptureControlItem.allCases) -> Text {
        let items = CameraControlOffer.shown(items, offered: offered)
        guard !items.isEmpty else {
            return Text(
                LocalizedStringResource(
                    "Camera Control: Off", defaultValue: "Off", bundle: SettingsText.bundle,
                    comment: "Value of the Camera Control row in Settings › Camera while a light press on the button changes nothing: every switch on its page is off."))
        }
        // Its own key, as "2 of 5" shares its words with other counts that have other comments.
        let format = String(
            localized: "Camera Control: %lld of %lld", defaultValue: "%1$lld of %2$lld", bundle: .module,
            comment: "Value of the Camera Control row in Settings › Camera: the settings a light press on the button can change (the first number), of the settings its page lists (the second), such as 2 of 5.")
        return Text(verbatim: String.localizedStringWithFormat(format, items.count, offered.count))
    }

    /// A setting's name on the page and above its picker on the button: the control's name, or
    /// "Lens".
    ///
    /// - Parameter item: The setting.
    /// - Returns: The name.
    static func title(of item: CaptureControlItem) -> String {
        guard let control = item.manualControl else {
            return String(
                localized: "Camera Control: Lens", defaultValue: "Lens", bundle: .module,
                comment: "Name of a switch on the Camera Control page in Settings, and the title the iPhone shows above the list of lenses after a light press on the Camera Control: the button then switches between the rear lenses. Keep it very short.")
        }
        return ControlText.name(control)
    }

    /// The SF Symbol iOS shows for a setting's picker. Apple's Human Interface Guidelines ask for a
    /// symbol from SF Symbols on each control of the Camera Control.
    ///
    /// - Parameter item: The setting.
    /// - Returns: The symbol's name.
    static func symbolName(of item: CaptureControlItem) -> String {
        switch item {
        case .exposureCompensation: "plusminus.circle"
        case .iso: "sun.max"
        case .shutter: "timer"
        case .aperture: "camera.aperture"
        case .lens: "camera.circle"
        }
    }

    /// A lens's name in the button's list: the lens button's label, such as "0.5×", or the lens's
    /// name where it has no magnification.
    ///
    /// - Parameter lens: The lens.
    /// - Returns: The name.
    static func name(of lens: Lens) -> String {
        LensName.magnificationLabel(for: lens) ?? LensName.string(for: lens)
    }

    /// The labels the camera builds the button's pickers from (`CaptureControlsModel.labels`): the
    /// names above, and the same value texts the controls on the screen show.
    @MainActor static var labels: CaptureControlLabels {
        CaptureControlLabels(
            title: { title(of: $0) },
            symbolName: { symbolName(of: $0) },
            value: { control, value in ControlText.value(value, of: control) },
            lens: { name(of: $0) })
    }

    /// A setting's one-line description on the page.
    ///
    /// - Parameter item: The setting.
    /// - Returns: The description.
    static func description(of item: CaptureControlItem) -> Text {
        switch item {
        case .exposureCompensation:
            Text("Makes the picture brighter or darker.", bundle: .module, comment: "Camera Control page in Settings: what the Exposure Compensation switch lets the button change.")
        case .iso:
            Text("Sets the ISO while Manual Controls are on.", bundle: .module, comment: "Camera Control page in Settings: what the ISO switch lets the button change. It applies only while the camera's Manual Controls are on. Manual Controls is the switch's name on the camera; use its translation.")
        case .shutter:
            Text("Sets the shutter speed while Manual Controls are on.", bundle: .module, comment: "Camera Control page in Settings: what the Shutter switch lets the button change. It applies only while the camera's Manual Controls are on. Manual Controls is the switch's name on the camera; use its translation.")
        case .aperture:
            Text("Sets the aperture while Manual Controls are on, on a lens that can change it.", bundle: .module, comment: "Camera Control page in Settings: what the Aperture switch lets the button change. It applies only while the camera's Manual Controls are on, and only on a lens with a variable aperture. Manual Controls is the switch's name on the camera; use its translation.")
        case .lens:
            Text("Switches between the rear lenses.", bundle: .module, comment: "Camera Control page in Settings: what the Lens switch lets the button change: which of the rear cameras is in use.")
        }
    }

    /// The page's first footer sentence: how the button is used.
    static let useFooter = Text(
        "Press the Camera Control lightly to show a setting, and slide to change it. Press lightly twice to choose another setting.",
        bundle: .module,
        comment: "Footer of the Camera Control page in Settings: how the button works once a switch is on. Camera Control is Apple's name for the button; use Apple's translation. A light press is a gentle press that doesn't click.")

    /// The page's second footer sentence: what stays the same.
    static let shutterFooter = Text(
        "A full press still takes the photo, or starts and stops a video. The settings are the same in Photo and Video.",
        bundle: .module,
        comment: "Footer of the Camera Control page in Settings: pressing the button all the way down keeps its job as the shutter, and the page's choices apply to the camera's Photo and Video modes alike. Photo and Video are the modes' names; use their translations.")
}

/// What the app passes to the camera for the Camera Control: the app and the Lock Screen camera
/// set it on `CameraModel.captureControls.labels` before the camera screen appears.
public enum CameraControlButton {
    /// The names, symbols and value texts of the button's pickers, in the person's language and
    /// formatted as the controls on the screen are.
    @MainActor public static var labels: CaptureControlLabels { CameraControlText.labels }
}

/// The Camera Control page of Settings (docs/design/camera-control.md): the settings a light
/// press on the iPhone's Camera Control can change, each with its description and a switch. All
/// are off by default (the maintainer's decision of 2026-12-27), and the same in Photo and Video.
///
/// - Turning a switch on adds a picker to the button (`NopeSettings.setCaptureControl(_:isOn:)`);
///   the app passes the choice to the camera, which decides when each picker is shown and can be
///   changed (`CameraModel.captureControlPickers()`).
/// - A setting the device can't use has no switch (`CameraControlOffer`): Aperture without a
///   lens that can change its aperture, Lens without a choice of lenses.
/// - The full press is not a setting: it stays the shutter.
/// - Each description wraps under its name, and the switch stays on the name's line, at every
///   text size and right to left.
///
/// VoiceOver reads each switch with the setting's name, its description as the hint, and its
/// state.
struct CameraControlSettingsView: View {
    /// The settings.
    let settings: NopeSettings

    /// The settings this device can use, in order (`CameraControlOffer.items(on:)`).
    let offered: [CaptureControlItem]

    /// Creates the page.
    ///
    /// - Parameters:
    ///   - settings: The settings.
    ///   - offered: The settings this device can use; all by default.
    init(settings: NopeSettings, offered: [CaptureControlItem] = CaptureControlItem.allCases) {
        self.settings = settings
        self.offered = offered
    }

    /// The list of settings, then the two sentences that explain the button.
    var body: some View {
        NopeForm {
            Section {
                ForEach(offered, id: \.self) { item in
                    row(for: item)
                }
            }
            // Rows rather than a section footer, as on Shooting Modes, so they follow Dynamic
            // Type at the largest sizes.
            Section {
                CameraControlText.useFooter
                CameraControlText.shutterFooter
            }
            .font(.footnote)
            .foregroundStyle(CameraStyle.secondaryText)
        }
        .navigationTitle(Text(SettingsText.cameraControl))
        .navigationBarTitleDisplayMode(.inline)
    }

    /// One setting's row: its switch, with its description under the name.
    ///
    /// - Parameter item: The setting.
    private func row(for item: CaptureControlItem) -> some View {
        VStack(alignment: .leading, spacing: NopeSpace.xxs) {
            Toggle(
                isOn: Binding(
                    get: { settings.captureControlItems.contains(item) }, set: { settings.setCaptureControl(item, isOn: $0) })
            ) {
                Text(verbatim: CameraControlText.title(of: item))
            }
            .accessibilityHint(CameraControlText.description(of: item))
            .accessibilityIdentifier(Self.identifier(of: item))
            CameraControlText.description(of: item)
                .font(.footnote)
                .foregroundStyle(CameraStyle.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
                // The switch's hint already says it.
                .accessibilityHidden(true)
        }
    }

    /// The accessibility identifier of a setting's switch, "settings.cameraControl.iso", so UI
    /// tests find it whatever the language.
    ///
    /// - Parameter item: The setting.
    /// - Returns: The identifier.
    static func identifier(of item: CaptureControlItem) -> String {
        "\(SettingsID.cameraControl.rawValue).\(item.rawValue)"
    }
}
