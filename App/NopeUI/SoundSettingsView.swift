import NopeCore
import SwiftUI

extension NopeSettings {
    /// One video choice, for a control.
    ///
    /// - Parameter path: The choice.
    /// - Returns: A binding that saves each change.
    func videoBinding<Value: Sendable>(_ path: WritableKeyPath<VideoSettings, Value> & Sendable) -> Binding<Value> {
        Binding(get: { self.video[keyPath: path] }, set: { value in self.changeVideo { $0[keyPath: path] = value } })
    }
}

/// The Sound row of Settings › Video: the switch, or that microphone access is off, with a button
/// that opens the app's page in the Settings app (string VT67).
///
/// Sound can't start or stop within a file, so the switch is dimmed while recording. A time-lapse
/// has none.
struct SoundSettingRow: View {
    /// The settings.
    let settings: NopeSettings

    /// The camera, for its microphone access and whether it records.
    let camera: CameraModel

    /// Opens the app's page in the Settings app.
    @Environment(\.openAppSettings) private var openAppSettings

    /// Creates the row.
    ///
    /// - Parameters:
    ///   - settings: The settings.
    ///   - camera: The camera.
    init(settings: NopeSettings, camera: CameraModel) {
        self.settings = settings
        self.camera = camera
    }

    /// Whether the switch can be changed.
    ///
    /// - Parameters:
    ///   - reason: Why no sound is recorded, or `nil`.
    ///   - isRecording: Whether a video is being recorded.
    /// - Returns: `false` while recording, in a time-lapse and without microphone access.
    static func isEnabled(reason: NoSoundReason?, isRecording: Bool) -> Bool {
        !isRecording && (reason == nil || reason == .turnedOff)
    }

    /// The switch, then the button where access is off, or why the switch is dimmed.
    var body: some View {
        let reason = camera.video.noSoundReason
        let isRecording = camera.video.state.isActive
        ExplainedToggle(
            // Shown off while access is off: no sound is recorded, whatever the person chose.
            isOn: reason == .microphoneDenied ? .constant(false) : settings.videoBinding(\.recordsSound),
            title: Text(SettingsText.videoSound), explanation: SoundText.explanation(of: reason) ?? SoundText.explanation
        )
        .disabled(!Self.isEnabled(reason: reason, isRecording: isRecording))
        .settingsRow(.videoSound)
        if reason == .microphoneDenied, let openAppSettings {
            Button {
                openAppSettings()
            } label: {
                Text("Open Settings", bundle: .module, comment: "Button that opens the app's page in the system Settings app, where camera or photo library access can be allowed.")
            }
        }
        if isRecording {
            SoundText.stopRecording
                .font(.footnote)
                .foregroundStyle(CameraStyle.secondaryText)
        }
    }
}

/// Settings › Video › Microphone: Automatic and each microphone iOS offers, then the built-in ones'
/// direction, the channels and the gain. All but the gain are dimmed while recording; the gain stays adjustable
/// (decision V31).
struct MicrophoneSettingsView: View {
    /// The settings.
    let settings: NopeSettings

    /// The camera, or `nil` where there is none.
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

    /// Whether Stereo and Mono are offered: not for a microphone known to have only its own
    /// channels.
    ///
    /// - Parameter status: What the camera records sound with, or `nil` while it isn't known.
    /// - Returns: Whether to show the choice.
    static func offersChannels(_ status: SoundStatus?) -> Bool {
        status?.supportsStereo ?? true
    }

    /// The directions to list, Automatic first.
    ///
    /// - Parameters:
    ///   - status: What the camera records sound with, or `nil` while it isn't known.
    ///   - settings: The person's video settings.
    /// - Returns: None where there is nothing to choose. A stored direction this device doesn't have is
    ///   listed too, so the row shows a value; iOS chooses then.
    static func directions(_ status: SoundStatus?, settings: VideoSettings) -> [MicrophoneDirection?] {
        let offered = status?.offeredDirections(settings).map(\.direction) ?? []
        guard !offered.isEmpty else { return [] }
        let isMissing = settings.microphoneDirection.map { !offered.contains($0) } ?? false
        return [nil] + offered + (isMissing ? [settings.microphoneDirection] : [])
    }

    /// The choices, the direction, the channels and the gain.
    var body: some View {
        let status = camera?.video.sound.status
        let isRecording = camera?.video.state.isActive ?? false
        let directions = Self.directions(status, settings: settings.video)
        let isMono = status?.directionRecordsOnlyMono(settings.video) ?? false
        NopeForm {
            Section {
                SettingsChoiceGroup(
                    title: Text(SettingsText.videoMicrophone), selection: settings.videoBinding(\.microphoneID),
                    choices: [nil] + (status?.microphones ?? []).map(\.id)
                ) { id in
                    row(for: status?.microphones.first { $0.id == id })
                }
                .disabled(isRecording)
                note(status)
            }
            if !directions.isEmpty {
                Section {
                    Picker(selection: settings.videoBinding(\.microphoneDirection)) {
                        ForEach(directions, id: \.self) { SoundText.name(of: $0) }
                    } label: {
                        SoundText.direction.nopeRowLabel()
                    }
                    .disabled(isRecording)
                }
            }
            if Self.offersChannels(status) {
                Section {
                    // Mono while the direction has no stereo; the person's own choice is kept for the others.
                    Picker(selection: isMono ? .constant(.mono) : settings.videoBinding(\.soundChannels)) {
                        ForEach(VideoSettings.SoundChannels.allCases, id: \.self) { SoundText.name(of: $0) }
                    } label: {
                        SoundText.channels.nopeRowLabel()
                    }
                    .disabled(isRecording || isMono)
                    if isMono {
                        SoundText.directionIsMono
                            .font(.footnote)
                            .foregroundStyle(CameraStyle.secondaryText)
                    }
                }
            }
            if let status { gain(status) }
        }
        .navigationTitle(Text(SettingsText.videoMicrophone))
        .navigationBarTitleDisplayMode(.inline)
        .task { await camera?.send(.video(.findMicrophones)) }
    }

    /// A choice's row.
    ///
    /// - Parameter microphone: The microphone, or `nil` for Automatic.
    @ViewBuilder private func row(for microphone: Microphone?) -> some View {
        if let microphone {
            if microphone.kind == .bluetooth {
                SettingLabel(title: Text(verbatim: microphone.name), explanation: SoundText.bluetoothQuality)
            } else {
                Text(verbatim: microphone.name)
            }
        } else {
            SoundText.automatic
        }
    }

    /// Why the list is short, dimmed, or not what records.
    ///
    /// - Parameter status: What the camera records sound with, or `nil`.
    @ViewBuilder private func note(_ status: SoundStatus?) -> some View {
        Group {
            if status == nil {
                SoundText.unknown
            } else if camera?.video.sound.chosenMicrophoneIsMissing(settings.video) == true {
                SoundText.missing
            }
            if camera?.video.state.isActive == true { SoundText.stopRecording }
        }
        .font(.footnote)
        .foregroundStyle(CameraStyle.secondaryText)
    }

    /// The gain of the microphone in use, or that it sets its own.
    ///
    /// - Parameter status: What the camera records sound with.
    private func gain(_ status: SoundStatus) -> some View {
        Section {
            if let gain = status.inputGain {
                SoundLevelSlider(
                    title: SoundText.inputGain, value: settings.video.inputGain ?? gain,
                    set: { value in settings.changeVideo { $0.inputGain = value } })
                if settings.video.inputGain != nil {
                    Button { settings.changeVideo { $0.inputGain = nil } } label: { SoundText.resetGain }
                }
                SoundText.inputGainNote
                    .font(.footnote)
                    .foregroundStyle(CameraStyle.secondaryText)
            } else {
                SoundText.ownLevel
                    .foregroundStyle(CameraStyle.secondaryText)
            }
        }
    }
}

/// Settings › Video › Headphone Monitoring: the switch, the headphones' volume and the delay of
/// wireless headphones.
struct HeadphoneMonitoringView: View {
    /// The settings.
    let settings: NopeSettings

    /// The camera, or `nil` where there is none.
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

    /// The switch, the volume while it is on, and what the headphones need.
    var body: some View {
        NopeForm {
            Section {
                ExplainedToggle(
                    isOn: settings.videoBinding(\.monitorsSound), title: Text(SettingsText.videoMonitoring),
                    explanation: SoundText.monitoringExplanation)
                if settings.video.monitorsSound {
                    SoundLevelSlider(
                        title: SoundText.monitorVolume, value: settings.video.monitorVolume ?? 1,
                        set: { value in settings.changeVideo { $0.monitorVolume = value } })
                }
                if let note = SoundText.note(
                    for: camera?.video.sound.status?.headphones, monitors: settings.video.monitorsSound)
                {
                    note
                        .font(.footnote)
                        .foregroundStyle(CameraStyle.secondaryText)
                }
            }
        }
        .navigationTitle(Text(SettingsText.videoMonitoring))
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// A slider from 0 to 100 percent with its name and value above it.
struct SoundLevelSlider: View {
    /// Its name.
    let title: Text

    /// The value, from 0 to 1.
    let value: Double

    /// Stores a new value.
    let set: (Double) -> Void

    /// The smallest change: 5 percent.
    static let step = 0.05

    /// Creates the slider.
    ///
    /// - Parameters:
    ///   - title: Its name.
    ///   - value: The value, from 0 to 1.
    ///   - set: Stores a new value.
    init(title: Text, value: Double, set: @escaping (Double) -> Void) {
        self.title = title
        self.value = value
        self.set = set
    }

    /// The value in words, such as "75%".
    ///
    /// - Parameters:
    ///   - value: From 0 to 1.
    ///   - locale: The person's.
    /// - Returns: The percentage.
    static func percent(_ value: Double, locale: Locale = .current) -> String {
        value.formatted(.percent.precision(.fractionLength(0)).locale(locale))
    }

    /// The name, the value and the slider.
    var body: some View {
        let shown = Text(verbatim: Self.percent(value))
        VStack(alignment: .leading, spacing: NopeSpace.xs) {
            ViewThatFits(in: .horizontal) {
                HStack {
                    title
                    Spacer()
                    shown.foregroundStyle(CameraStyle.secondaryText)
                }
                VStack(alignment: .leading) {
                    title
                    shown.foregroundStyle(CameraStyle.secondaryText)
                }
            }
            .accessibilityHidden(true)
            Slider(value: Binding(get: { value }, set: { set($0) }), in: 0...1, step: Self.step) { title }
                .accessibilityValue(shown)
        }
    }
}
