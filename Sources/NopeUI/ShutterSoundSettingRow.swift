import NopeCore
import SwiftUI

/// The words of Shutter Sound (issue #128; docs/design/release-1.1.md, sections 2 and 6, strings 1
/// to 7 and 230 to 232). String 3, which names the ringer and the volume, is not used in 1.1.0:
/// the explanation of "on" says only that iOS plays its sound (string 3b; section 40).
enum ShutterSoundText {
    /// The explanation under the switch while it is off (string 2).
    static let offExplanation = Text(
        "Off: Photivra Nope Camera asks iOS to take photos silently. iOS still plays the sound where it is required.",
        tableName: "Honesty", bundle: .module,
        comment: "Explains the Shutter Sound switch while it is off (issue #128). Photivra Nope Camera is the app's full name; keep it unchanged. Must not claim more than the English: the app asks iOS for silence, and iOS still plays it wherever it is required. Draft for the Honesty review.")

    /// The explanation under the switch while it is on (string 3b).
    static let onExplanation = Text(
        "On: iOS plays its shutter sound for each photo.", tableName: "Honesty", bundle: .module,
        comment: "Explains the Shutter Sound switch while it is on (issue #128). The sound is iOS's own; the app plays none. Don't add anything about the ringer or the volume. Must not claim more than the English. Draft for the Honesty review.")

    /// The value where the system doesn't allow silence (string 4).
    static let alwaysOn = LocalizedStringResource(
        "Shutter Sound: Always On", defaultValue: "Always On", bundle: SettingsText.bundle,
        comment: "Value of the Shutter Sound row in Settings › Camera and of its row on the Accessibility page, on a device where iOS doesn't allow the shutter sound to be turned off (issue #128).")

    /// Why the sound is always on, under the value (strings 5 and 232: the catalog's device
    /// variation names the iPhone or the iPad).
    static let alwaysOnExplanation = Text(
        "On this iPhone, iOS always plays the shutter sound. The app can't turn it off.", tableName: "Honesty",
        bundle: .module,
        comment: "Under Always On in the Shutter Sound row, on a device where iOS doesn't allow the shutter sound to be turned off (issue #128). Name no country or region. Must not claim more than the English. On iPad the English names the iPad, and on other devices it says \"device\"; translate each variant. Draft for the Honesty review.")

    /// The value Off on the Accessibility page's row (string 231).
    static let off = LocalizedStringResource(
        "Shutter Sound: Off", defaultValue: "Off", bundle: SettingsText.bundle,
        comment: "Value of the Shutter Sound row on the Accessibility page: the app asks iOS to take photos silently (issue #128).")

    /// The value On on the Accessibility page's row (string 231).
    static let on = LocalizedStringResource(
        "Shutter Sound: On", defaultValue: "On", bundle: SettingsText.bundle,
        comment: "Value of the Shutter Sound row on the Accessibility page: iOS plays its shutter sound for each photo (issue #128).")

    /// The VoiceOver hint of the Accessibility page's row (string 231).
    static let opensSetting = LocalizedStringResource(
        "Opens Shutter Sound in Settings.", bundle: SettingsText.bundle,
        comment: "VoiceOver hint of the Shutter Sound row on the Accessibility page: choosing it shows the Shutter Sound switch in Settings › Camera (issue #128). Shutter Sound and Settings are names in the app; use their translations.")

    /// The Honesty entry's heading (string 230).
    static let honestyTitle = LocalizedStringResource(
        "The Shutter Sound", table: "Honesty", bundle: SettingsText.bundle,
        comment: "Honesty heading, last in What iOS May Still Do: who decides whether a photo makes the shutter sound (issue #128). Draft for the Honesty review.")

    /// The Honesty entry (string 6).
    static let honestyText = Text(
        "The shutter sound belongs to iOS. Photivra Nope Camera asks for silence unless you turn on Shutter Sound, but in some countries and regions iOS always plays it.",
        tableName: "Honesty", bundle: .module,
        comment: "Honesty statement under The Shutter Sound (issue #128). Photivra Nope Camera is the app's full name; keep it unchanged. Shutter Sound is the name of the app's switch; use its translation. Name no country or region. Must not claim more than the English: the app asks; iOS decides. Draft for the Honesty review.")

    /// The value of the setting in a state, as the Accessibility page's row shows it.
    ///
    /// - Parameter state: The state.
    /// - Returns: "Off", "On" or "Always On".
    static func value(_ state: ShutterSoundState) -> LocalizedStringResource {
        switch state {
        case .off: off
        case .on: on
        case .alwaysOn: alwaysOn
        }
    }
}

/// The Shutter Sound row of Settings › Camera (issue #128; docs/design/release-1.1.md, 2.2): a
/// switch with an explanation of what it does now, off by default; and, where the system doesn't
/// allow silence, a value, "Always On", with the reason under it, never a dimmed switch, so a
/// person can find out why the camera makes a sound. The row is never hidden.
struct ShutterSoundSettingRow: View {
    /// The settings.
    let settings: NopeSettings

    /// Whether the system allows silence on this device
    /// (`DeviceCapabilities.allowsSilentCapture`).
    let allowsSilentCapture: Bool

    /// Creates the row.
    ///
    /// - Parameters:
    ///   - settings: The settings.
    ///   - allowsSilentCapture: Whether the system allows silence; `true` when not known yet.
    init(settings: NopeSettings, allowsSilentCapture: Bool) {
        self.settings = settings
        self.allowsSilentCapture = allowsSilentCapture
    }

    /// The switch, or the value where the sound is always on.
    var body: some View {
        if allowsSilentCapture {
            ExplainedToggle(
                isOn: Binding(get: { settings.shutterSound }, set: { settings.setShutterSound($0) }),
                title: Text(SettingsText.shutterSound),
                explanation: settings.shutterSound ? ShutterSoundText.onExplanation : ShutterSoundText.offExplanation)
            .settingsRow(.shutterSound, learnMore: nil)
        } else {
            SettingsValueLabel(
                title: Text(SettingsText.shutterSound), value: Text(ShutterSoundText.alwaysOn),
                note: ShutterSoundText.alwaysOnExplanation)
            .settingsRow(.shutterSound, learnMore: nil)
        }
    }
}

/// The Shutter Sound row of the Accessibility page (docs/design/release-1.1.md, 2.4; decision 4):
/// the speaker symbol, the title, the current value and a chevron. Choosing it shows Settings ›
/// Camera with the Shutter Sound row scrolled into view, as a search result does
/// (``SettingsNavigation/open(_:)``). The switch itself is never on this page, so Voice Control's
/// "Shutter Sound" names one control on each screen.
struct ShutterSoundPointerRow: View {
    /// The state to show.
    let state: ShutterSoundState

    /// Where Settings is, or `nil` outside Settings, where the row does nothing.
    @Environment(SettingsNavigation.self) private var navigation: SettingsNavigation?

    /// Creates the row.
    ///
    /// - Parameter state: The state to show.
    init(state: ShutterSoundState) {
        self.state = state
    }

    /// The row.
    var body: some View {
        Button {
            navigation?.open(.shutterSound)
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: NopeSpace.xs) {
                Label {
                    SettingsValueLabel(
                        title: Text(SettingsText.shutterSound), value: Text(ShutterSoundText.value(state)))
                } icon: {
                    Image(systemName: "speaker.wave.2")
                        .accessibilityHidden(true)
                }
                Image(systemName: "chevron.forward")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(CameraStyle.secondaryText)
                    .accessibilityHidden(true)
            }
            .contentShape(.rect)
        }
        .foregroundStyle(.primary)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityInputLabels([Text(SettingsText.shutterSound)])
        .accessibilityHint(Text(ShutterSoundText.opensSetting))
        .settingsRow(.accessibilityShutterSound)
    }
}
