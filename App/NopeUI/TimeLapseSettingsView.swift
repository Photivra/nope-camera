import NopeCore
import SwiftUI

/// The words of Settings › Video › Time-lapse (issue #22; docs/design/release-1.3.md, section 4a).
/// What a time-lapse holds is a claim, in `Honesty.xcstrings`.
enum TimeLapseText {
    /// The page's row value: the interval while Time-lapse is on.
    ///
    /// - Parameter settings: The video settings.
    /// - Returns: "Off", "Automatic" or an interval such as "2 sec".
    static func value(of settings: VideoSettings) -> Text {
        guard settings.isTimeLapse else {
            return Text(LocalizedStringResource("Time-lapse: Off", defaultValue: "Off", bundle: SettingsText.bundle, comment: "Value of the Time-lapse row in Settings: videos are recorded with every frame (issue #22)."))
        }
        return Text(verbatim: name(ofInterval: settings.timeLapseInterval))
    }

    /// The line under the switch.
    static let explanation = Text(
        "Records single frames, one at each interval, into one video that plays faster than life. It records no sound.",
        tableName: "Honesty", bundle: .module,
        comment: "Explains the Time-lapse switch in Settings (issue #22, decisions V17 and V36). Must not claim more than the English. Approved by the maintainer, 2026-12-23.")

    /// "Interval".
    static let intervalTitle = LocalizedStringResource(
        "Time-lapse: Interval", defaultValue: "Interval", bundle: SettingsText.bundle,
        comment: "Row on the Time-lapse page in Settings: the time between two frames of a time-lapse (issue #22).")

    /// "Playback".
    static let playbackTitle = LocalizedStringResource(
        "Time-lapse: Playback", defaultValue: "Playback", bundle: SettingsText.bundle,
        comment: "Row on the Time-lapse page in Settings: how many frames a second a time-lapse plays at (issue #22).")

    /// The intervals offered, in seconds, then Automatic in a group of its own (decision V17).
    static let intervals: [[Double?]] = [[0.5, 1, 2, 5, 10, 30, 60], [nil]]

    /// An interval's name among the choices.
    ///
    /// - Parameter seconds: The interval in seconds, or `nil` for Automatic.
    /// - Returns: Such as "2 sec", or "Automatic".
    static func name(ofInterval seconds: Double?) -> String {
        guard let seconds else {
            return String(localized: "Time-lapse interval: Automatic", defaultValue: "Automatic", bundle: .module, comment: "Choice of a time-lapse's interval in Settings: the app spaces the frames by how long the recording gets (issue #22).")
        }
        return interval(seconds)
    }

    /// An interval, written by the system.
    ///
    /// - Parameters:
    ///   - seconds: The interval, in seconds.
    ///   - locale: The locale it is written for.
    /// - Returns: Such as "0.5 sec".
    static func interval(_ seconds: Double, locale: Locale = .current) -> String {
        Measurement(value: seconds, unit: UnitDuration.seconds).formatted(
            .measurement(width: .abbreviated, usage: .asProvided, numberFormatStyle: .number).locale(locale))
    }

    /// The note under the interval while it is Automatic: `TimeLapseSchedule` keeps 600 to 1,200
    /// frames of a recording longer than ten minutes, which 24 to 30 frames a second play in 20 to 50
    /// seconds.
    static let automaticNote = LocalizedStringResource(
        "Spaces the frames by how long you record. A recording longer than 10 minutes plays for 20 to 50 seconds.",
        table: "Honesty", bundle: SettingsText.bundle,
        comment: "Under the interval of a time-lapse in Settings while it is Automatic (issue #22). The times follow from how many frames the app keeps. Must not claim more than the English. Approved by the maintainer, 2026-12-23.")

    /// Why Frame Rate is dimmed on the Video page.
    static let frameRateNote = LocalizedStringResource(
        "Time-lapse has its own playback rate.", bundle: SettingsText.bundle,
        comment: "In Settings › Video, under the dimmed Frame Rate row while Time-lapse is on (issue #22).")
}

/// Settings › Video › Time-lapse: the switch and, while it is on, the interval and the playback rate
/// (issue #22, decisions V17 and V22). Everything is dimmed while a video is being recorded.
struct TimeLapseSettingsView: View {
    /// The settings to show and change.
    let settings: NopeSettings

    /// The camera, for whether it records, or `nil` where there is none.
    let camera: CameraModel?

    /// Creates the page.
    ///
    /// - Parameters:
    ///   - settings: The settings to show and change.
    ///   - camera: The camera, or `nil`.
    init(settings: NopeSettings, camera: CameraModel?) {
        self.settings = settings
        self.camera = camera
    }

    /// The switch, then its choices.
    var body: some View {
        let isRecording = camera?.video.state.isActive ?? false
        NopeForm {
            Section {
                ExplainedToggle(
                    isOn: settings.videoBinding(\.isTimeLapse), title: Text(SettingsText.videoTimeLapse),
                    explanation: TimeLapseText.explanation)
                .disabled(isRecording)
                .accessibilityIdentifier("timeLapse.isOn")
                if isRecording {
                    SoundText.stopRecording
                        .font(.footnote)
                        .foregroundStyle(CameraStyle.secondaryText)
                }
            }
            if settings.video.isTimeLapse {
                Section {
                    SettingsChoiceRow(
                        title: TimeLapseText.intervalTitle, selection: settings.videoBinding(\.timeLapseInterval),
                        choices: TimeLapseText.intervals,
                        details: settings.video.timeLapseInterval == nil ? [TimeLapseText.automaticNote] : [],
                        menuName: TimeLapseText.name(ofInterval:))
                    .accessibilityIdentifier("timeLapse.interval")
                    SettingsChoiceRow(
                        title: TimeLapseText.playbackTitle, selection: settings.videoBinding(\.timeLapsePlaybackRate),
                        choices: [VideoSettings.timeLapsePlaybackRates], menuName: VideoText.frameRate)
                    .accessibilityIdentifier("timeLapse.playback")
                }
                .disabled(isRecording)
            }
        }
        .navigationTitle(Text(SettingsText.videoTimeLapse))
    }
}
