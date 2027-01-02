import NopeCore
import SwiftUI

/// The words of Settings › Video › Watch Haptics (issue #22; docs/design/release-1.3.md, sections 2
/// and 8). What the watch can play is a claim, in `Honesty.xcstrings`.
enum WatchHapticsText {
    /// The page's row value: whether any haptic plays.
    ///
    /// - Parameter isOn: Whether Watch Haptics is on.
    /// - Returns: "On" or "Off".
    static func value(isOn: Bool) -> Text {
        isOn
            ? Text(LocalizedStringResource("Watch Haptics: On", defaultValue: "On", bundle: SettingsText.bundle, comment: "Value of the Watch Haptics row in Settings: the Apple Watch taps when a recording changes (issue #22)."))
            : Text(LocalizedStringResource("Watch Haptics: Off", defaultValue: "Off", bundle: SettingsText.bundle, comment: "Value of the Watch Haptics row in Settings: the Apple Watch doesn't tap when a recording changes (issue #22)."))
    }

    /// The line under the main switch (string VT37): when the watch can play one.
    static let explanation = Text(
        "Taps on your Apple Watch when recording starts, stops or fails. The watch can only tap while Photivra Nope Camera is open on it and your wrist is raised.",
        tableName: "Honesty", bundle: .module,
        comment: "Explains the Watch Haptics switch in Settings (issue #22, string VT37). watchOS plays an app's haptics only while the app is active. Photivra Nope Camera is the app's full name: keep it. Must not claim more than the English. Approved by the maintainer, 2026-12-23.")

    /// A change's name (strings VT38 to VT40).
    ///
    /// - Parameter change: The change.
    /// - Returns: The name of its switch.
    static func name(of change: WatchHapticChange) -> LocalizedStringResource {
        switch change {
        case .started:
            LocalizedStringResource("Recording Started", bundle: SettingsText.bundle, comment: "Switch on the Watch Haptics page in Settings: the Apple Watch taps when a video recording starts (issue #22, string VT38).")
        case .saved:
            LocalizedStringResource("Recording Saved", bundle: SettingsText.bundle, comment: "Switch on the Watch Haptics page in Settings: the Apple Watch taps when a video recording has stopped and is saved (issue #22, string VT39).")
        case .failed:
            LocalizedStringResource("Recording Failed", bundle: SettingsText.bundle, comment: "Switch on the Watch Haptics page in Settings: the Apple Watch taps when a video recording fails or its drive is disconnected (issue #22, string VT40).")
        }
    }

    /// "Pattern": the row that chooses a change's haptic.
    static let pattern = LocalizedStringResource(
        "Haptic: Pattern", defaultValue: "Pattern", bundle: SettingsText.bundle,
        comment: "Row on the Watch Haptics page in Settings, under a switch such as Recording Started: which of the Apple Watch's taps it plays (issue #22).")

    /// A pattern's name (strings VT41 to VT47): the system's.
    ///
    /// - Parameter pattern: The pattern.
    /// - Returns: Its name.
    static func name(of pattern: WatchRecordingHaptics.Pattern) -> String {
        switch pattern {
        case .start: String(localized: "Haptic: Start", defaultValue: "Start", bundle: .module, comment: "Name of one of the Apple Watch's own taps, in a list of patterns (issue #22, string VT41).")
        case .stop: String(localized: "Haptic: Stop", defaultValue: "Stop", bundle: .module, comment: "Name of one of the Apple Watch's own taps, in a list of patterns (issue #22, string VT42).")
        case .success: String(localized: "Haptic: Success", defaultValue: "Success", bundle: .module, comment: "Name of one of the Apple Watch's own taps, in a list of patterns (issue #22, string VT43).")
        case .warning: String(localized: "Haptic: Warning", defaultValue: "Warning", bundle: .module, comment: "Name of one of the Apple Watch's own taps, in a list of patterns (issue #22, string VT44).")
        case .error: String(localized: "Haptic: Error", defaultValue: "Error", bundle: .module, comment: "Name of one of the Apple Watch's own taps, in a list of patterns (issue #22, string VT45).")
        case .increase: String(localized: "Haptic: Increase", defaultValue: "Increase", bundle: .module, comment: "Name of one of the Apple Watch's own taps, in a list of patterns (issue #22, string VT46).")
        case .decrease: String(localized: "Haptic: Decrease", defaultValue: "Decrease", bundle: .module, comment: "Name of one of the Apple Watch's own taps, in a list of patterns (issue #22, string VT47).")
        }
    }

    /// "Try on Apple Watch" (string VT48).
    static let tryOnWatch = Text(
        "Try on Apple Watch", bundle: .module,
        comment: "Button on the Watch Haptics page in Settings: plays the chosen tap on the Apple Watch now (issue #22, string VT48).")

    /// Why Try on Apple Watch can't be used (string VT49).
    static let openOnWatch = Text(
        "Open Photivra Nope Camera on your Apple Watch to feel it.", bundle: .module,
        comment: "Under the dimmed Try on Apple Watch button in Settings: the app isn't open on the watch (issue #22, string VT49). Photivra Nope Camera is the app's full name: keep it.")

    /// The note while two changes have the same pattern.
    static let feelTheSame = Text(
        "Changes with the same pattern feel the same.", bundle: .module,
        comment: "Note on the Watch Haptics page in Settings, while two switches such as Recording Started and Recording Saved have the same pattern (issue #22).")

    /// "Reset Watch Haptics" (string VT50).
    static let reset = Text(
        "Reset Watch Haptics", bundle: .module,
        comment: "Button on the Watch Haptics page in Settings: returns its switches and patterns to the ones the app came with (issue #22, string VT50).")
}

/// Settings › Video › Watch Haptics: whether the Apple Watch taps when a recording starts, is saved
/// or fails, and with which of the system's patterns (issue #22; docs/design/release-1.3.md,
/// section 2).
struct WatchHapticsSettingsView: View {
    /// The settings to show and change.
    let settings: NopeSettings

    /// Plays a pattern on the watch, or `nil` where no watch can be paired.
    @Environment(\.watchHapticTrial) private var trial

    /// Creates the page.
    ///
    /// - Parameter settings: The settings to show and change.
    init(settings: NopeSettings) {
        self.settings = settings
    }

    /// The main switch; while it is on, a group for each change; then the reset.
    var body: some View {
        NopeForm {
            Section {
                ExplainedToggle(
                    isOn: binding(\.watchHaptics.isOn), title: Text(SettingsText.videoWatchHaptics),
                    explanation: WatchHapticsText.explanation)
                .accessibilityIdentifier("watchHaptics.isOn")
            }
            if settings.video.watchHaptics.isOn {
                ForEach(WatchHapticChange.allCases, id: \.self, content: section)
                if WatchHapticChange.feelTheSame(in: settings.video) {
                    Section {
                        note(WatchHapticsText.feelTheSame)
                    }
                }
            }
            Section {
                NopeRowActionButton(isEnabled: settings.video.watchHaptics != settings.factoryVideo.watchHaptics) {
                    settings.changeVideo { $0.watchHaptics = settings.factoryVideo.watchHaptics }
                } label: {
                    WatchHapticsText.reset
                }
                .accessibilityIdentifier("watchHaptics.reset")
            }
        }
        .navigationTitle(Text(SettingsText.videoWatchHaptics))
    }

    /// One change: its switch and, while it is on, its pattern and Try on Apple Watch.
    ///
    /// - Parameter change: The change.
    private func section(_ change: WatchHapticChange) -> some View {
        let event = settings.video[keyPath: change.keyPath]
        let canTry = trial?.isAvailable == true
        return Section {
            Toggle(isOn: binding(change.keyPath.appending(path: \.isOn))) {
                Text(WatchHapticsText.name(of: change)).nopeRowLabel()
            }
            .accessibilityIdentifier("watchHaptics.\(change.rawValue)")
            if event.isOn {
                SettingsChoiceRow(
                    title: WatchHapticsText.pattern, selection: binding(change.keyPath.appending(path: \.pattern)),
                    choices: [WatchRecordingHaptics.Pattern.allCases], menuName: WatchHapticsText.name(of:))
                .accessibilityIdentifier("watchHaptics.\(change.rawValue).pattern")
                NopeRowActionButton(isEnabled: canTry) {
                    trial?.tryPattern(event.pattern)
                } label: {
                    WatchHapticsText.tryOnWatch
                }
                .accessibilityIdentifier("watchHaptics.\(change.rawValue).try")
                if !canTry { note(WatchHapticsText.openOnWatch) }
            }
        }
    }

    /// A note, as a row rather than a section footer, so it follows Dynamic Type at the largest
    /// sizes, as on Viewfinder Overlays.
    ///
    /// - Parameter text: The note.
    private func note(_ text: Text) -> some View {
        text
            .font(.footnote)
            .foregroundStyle(CameraStyle.secondaryText)
    }

    /// A video setting to show and change.
    ///
    /// - Parameter keyPath: The setting.
    /// - Returns: Its binding.
    private func binding<Value>(_ keyPath: WritableKeyPath<VideoSettings, Value>) -> Binding<Value> {
        Binding(
            get: { settings.video[keyPath: keyPath] },
            set: { value in settings.changeVideo { $0[keyPath: keyPath] = value } })
    }
}
