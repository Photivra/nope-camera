import NopeCore
import SwiftUI

/// The words of Shutter Sound (issue #128; docs/design/release-1.1.md, sections 2 and 6, strings 1
/// to 7 and 230 to 232; issues #232 and #233, docs/design/release-1.1-final.md, 5A and 5B,
/// strings 496 to 498). Where iOS always plays the sound there is no row, so 1.1.0's Always On
/// value and its sentence (strings 4, 5 and 232) are gone: the Honesty entry says why (string 498).
enum ShutterSoundText {
    /// The explanation under the switch while it is off (string 2).
    static let offExplanation = Text(
        "Off: Photivra Nope Camera asks iOS to take photos silently. iOS still plays the sound where it is required.",
        tableName: "Honesty", bundle: .module,
        comment: "Explains the Shutter Sound switch while it is off (issue #128). Photivra Nope Camera is the app's full name; keep it unchanged. Must not claim more than the English: the app asks iOS for silence, and iOS still plays it wherever it is required. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0.")

    /// The explanation under the switch while it is on (string 496, issue #232): it names Video,
    /// where a photo always asks for silence, and Silent Mode, which mutes the sound (the
    /// maintainer's wording of 2026-12-28). It names no device, so it has no device variation.
    static let onExplanation = Text(
        "On: iOS plays its shutter sound for each photo, except in Video and in Silent Mode.",
        tableName: "Honesty", bundle: .module,
        comment: "Explains the Shutter Sound switch while it is on (issue #232). The sound is iOS's own; the app plays none. Video is the app's camera mode; use its translation: a photo taken in Video always asks iOS for silence. Silent Mode is the iOS name; use the name iOS shows in this language. Must not claim more than the English. Approved by the maintainer, 2026-12-28; replaces \"On: iOS plays its shutter sound for each photo, except when your iPhone is in Silent Mode.\"")

    /// The explanation under the switch for its state (moved from a UI test to
    /// `ShutterSoundTests`, issue #273).
    ///
    /// - Parameter isOn: Whether Shutter Sound is on.
    /// - Returns: ``onExplanation`` or ``offExplanation``.
    static func explanation(isOn: Bool) -> Text {
        isOn ? onExplanation : offExplanation
    }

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
        comment: "VoiceOver hint of the Shutter Sound row on the Accessibility page: choosing it shows the Shutter Sound switch on All Photo Settings, in Settings (issue #128). Shutter Sound and Settings are names in the app; use their translations.")

    /// The Honesty entry's heading (string 230).
    static let honestyTitle = LocalizedStringResource(
        "The Shutter Sound", table: "Honesty", bundle: SettingsText.bundle,
        comment: "Honesty heading, last in What iOS May Still Do: who decides whether a photo makes the shutter sound (issue #128). Approved by the maintainer, 2026-12-23: unchanged since 1.1.0.")

    /// The Honesty entry where the person can choose (string 497, issue #233): written for the
    /// on default, and it names Silent Mode and Video, where a photo always asks for silence.
    static let honestyText = Text(
        "The shutter sound belongs to iOS. While Shutter Sound is on, iOS plays it for each photo unless Silent Mode is on. While it is off, Photivra Nope Camera asks for silence. In Video it always asks for silence. In some countries and regions iOS always plays it.",
        tableName: "Honesty", bundle: .module,
        comment: "Honesty statement under The Shutter Sound (issue #233). Photivra Nope Camera is the app's full name; keep it unchanged. Shutter Sound is the name of the app's switch; use its translation. Video is the app's camera mode; use its translation. Silent Mode is the iOS name. Name no country or region. Must not claim more than the English: the app asks; iOS decides. Approved by the maintainer, 2026-12-28: the sentence \"In Video it always asks for silence.\" is new.")

    /// The Honesty entry where iOS always plays the sound (string 498, issue #233), in place of
    /// ``honestyText``: Settings has no Shutter Sound row there. The catalog's device variation
    /// names the iPad on iPad.
    static let honestyTextWhereRequired = Text(
        "The shutter sound belongs to iOS. On this iPhone, iOS always plays it for each photo, so Photivra Nope Camera has no Shutter Sound setting here.",
        tableName: "Honesty", bundle: .module,
        comment: "Honesty statement under The Shutter Sound on a device where iOS doesn't allow the shutter sound to be turned off; Settings has no Shutter Sound row there (issue #233). Photivra Nope Camera is the app's full name; keep it unchanged. Shutter Sound is the name of the app's switch; use its translation. Device variant: ipad says \"this iPad\". Name no country or region. Must not claim more than the English. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0.")

    /// The Honesty entry for a device.
    ///
    /// - Parameter allowsSilentCapture: Whether the system allows silence
    ///   (`DeviceCapabilities.allowsSilentCapture`).
    /// - Returns: ``honestyText``, or ``honestyTextWhereRequired`` where iOS always plays the
    ///   sound.
    static func honestyText(allowsSilentCapture: Bool) -> Text {
        allowsSilentCapture ? honestyText : honestyTextWhereRequired
    }

    /// The value of the setting in a state, as the Accessibility page's row shows it.
    ///
    /// - Parameter state: The state.
    /// - Returns: "Off" or "On". Where iOS always plays the sound the row isn't shown
    ///   (``ShutterSoundPointerRow``), and the value is On.
    static func value(_ state: ShutterSoundState) -> LocalizedStringResource {
        switch state {
        case .off: off
        case .on, .alwaysOn: on
        }
    }
}

/// The Shutter Sound row of Settings › Camera (issue #128; docs/design/release-1.1.md, 2.2;
/// issue #233, docs/design/release-1.1-final.md, 5B): a switch with an explanation of what it does
/// now, on by default. Where the system doesn't allow silence there is no row at all: a row that
/// can't be changed is not a setting, and the Honesty entry says why
/// (``ShutterSoundText/honestyTextWhereRequired``). The stored value is kept there, and nothing
/// reads it while the system requires the sound.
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

    /// The switch, or nothing where the sound is always on.
    var body: some View {
        if allowsSilentCapture {
            ExplainedToggle(
                isOn: Binding(get: { settings.shutterSound }, set: { settings.setShutterSound($0) }),
                title: Text(SettingsText.shutterSound),
                explanation: ShutterSoundText.explanation(isOn: settings.shutterSound))
            .settingsRow(.shutterSound, learnMore: nil)
        }
    }
}

/// The Shutter Sound row of the Accessibility page (docs/design/release-1.1.md, 2.4; decision 4):
/// the speaker symbol, the title, the current value and a chevron. Where the system requires the
/// sound (`ShutterSoundState.alwaysOn`) there is no row, as there is none in Settings › Camera
/// (issue #233), so VoiceOver meets no row that does nothing. Choosing it shows Settings ›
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

    /// The row, or nothing where the system requires the sound.
    var body: some View {
        if state != .alwaysOn {
            row
        }
    }

    /// The row itself.
    private var row: some View {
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
                // Every Settings row's mark, in one style (issue #220).
                Image(systemName: SettingsRowMark.chevron.systemImage ?? "chevron.forward")
                    .settingsRowMarkStyle()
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
