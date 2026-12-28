import NopeCore
import SwiftUI

/// The words of timecode and clip names in Settings and on the camera (issue #22;
/// docs/design/release-1.3.md, section 4a).
enum VideoTimecodeText {
    /// "Timecode".
    static let timecode = LocalizedStringResource("Timecode", bundle: SettingsText.bundle, comment: "Settings row for video, and the camera clock's VoiceOver name while it shows it: the hours, minutes, seconds and frames written into each video, used to line up clips in an editor (issue #22). The usual term in film making.")

    /// "Show Timecode".
    static let showTimecode = LocalizedStringResource("Show Timecode", bundle: SettingsText.bundle, comment: "Switch in the video settings: the camera shows the timecode in place of the elapsed time while it records (issue #22).")

    /// "Clip Names".
    static let clipNames = LocalizedStringResource("Clip Names", bundle: SettingsText.bundle, comment: "Switch in the video settings: videos recorded to an external drive are named by scene and take (issue #22).")

    /// "Scene".
    static let scene = LocalizedStringResource("Scene", bundle: SettingsText.bundle, comment: "Text field in the video settings, under Clip Names: the scene of a film, the first part of a video's file name (issue #22).")

    /// "Take".
    static let take = LocalizedStringResource("Take", bundle: SettingsText.bundle, comment: "Stepper in the video settings, under Clip Names: the number of the next take of a scene, the second part of a video's file name (issue #22). A noun, as in film making.")

    /// What the timecode says, and what happens while the date detail is off. It describes
    /// `VideoConfig.metadata(appVersion:)`'s `timecodeWithoutDate`; change both together.
    static let timecodeExplanation = LocalizedStringResource("Time of Day writes the time you recorded into the video. While Date and Time Taken is off, it starts at zero instead.", table: "Honesty", bundle: SettingsText.bundle, comment: "Explains the Timecode row in the video settings (issue #22). Time of Day is a choice of that row, and Date and Time Taken is a switch in Settings; use their translations. Privacy wording: must not claim more than the English. Approved by the maintainer, 2026-12-28.")

    /// What Record Run does, also over the Lock Screen.
    static let recordRunExplanation = Text("Each video starts where the last one ended. The Lock Screen camera counts on its own, from zero each time it opens.", bundle: .module, comment: "Explains Record Run under the Timecode row in the video settings, while it is chosen: what starts is the video's timecode (issue #22). Approved by the maintainer, 2026-12-28.")

    /// "Next video starts at", before a timecode.
    static let recordRunStart = Text("Next video starts at", bundle: .module, comment: "Row in the video settings, under Timecode while Record Run is chosen: the timecode the next video starts at stands beside it, such as 00:12:05:10 (issue #22). Approved by the maintainer, 2026-12-28.")

    /// "Reset Record Run".
    static let resetRecordRun = Text("Reset Record Run", bundle: .module, comment: "Button in the video settings, under Timecode while Record Run is chosen: the next video's timecode starts at 00:00:00:00 again (issue #22). Record Run is a choice of the Timecode row. Approved by the maintainer, 2026-12-28.")

    /// What Show Timecode changes.
    static let showTimecodeExplanation = Text("In place of the elapsed time, while recording.", bundle: .module, comment: "Explains the Show Timecode switch in the video settings (issue #22).")

    /// Where a clip's name goes, and where it doesn't.
    static let clipNamesExplanation = Text("Names videos recorded to a drive by scene and take. The scene is only in the file's name, never inside the file.", tableName: "Honesty", bundle: .module, comment: "Explains the Clip Names switch in the video settings (issue #22). A drive is an external drive connected to the device. Privacy wording: must not claim more than the English. Approved by the maintainer, 2026-12-23.")

    /// A timecode source's name.
    ///
    /// - Parameter source: The source.
    /// - Returns: Its name.
    static func name(of source: VideoSettings.TimecodeSource) -> String {
        switch source {
        case .timeOfDay:
            String(localized: "Time of Day", bundle: .module, comment: "Choice of the Timecode row in the video settings: each video's timecode is the time it was recorded (issue #22).")
        case .fromZero:
            String(localized: "From Zero", bundle: .module, comment: "Choice of the Timecode row in the video settings: each video's timecode starts at 00:00:00:00 (issue #22).")
        case .recordRun:
            String(localized: "Record Run", bundle: .module, comment: "Choice of the Timecode row in the video settings, beside Time of Day and From Zero: each video's timecode starts where the last one ended (issue #22). The usual term in film making. Approved by the maintainer, 2026-12-28.")
        case .midi:
            String(localized: "MIDI Timecode", bundle: .module, comment: "Choice of the Timecode row in the video settings: the timecode comes from a connected MIDI device (issue #22). MIDI is a name; don't translate it.")
        }
    }

    /// The next clip's file name, as an example.
    ///
    /// - Parameter settings: The video settings.
    /// - Returns: The sentence.
    static func nextName(_ settings: VideoSettings) -> Text {
        Text("Next: \(settings.nextClipName).mov", bundle: .module, comment: "Under Clip Names in the video settings: the file name of the next video, such as Next: Kitchen_T3.mov (issue #22). The placeholder is the name; .mov is the file type and stays.")
    }

    /// A timecode as VoiceOver reads it, not as a row of digits: "1 hour, 2 minutes, frame 7".
    ///
    /// - Parameters:
    ///   - timecode: The timecode.
    ///   - locale: The locale; the person's by default.
    /// - Returns: The words.
    static func spoken(_ timecode: MovieTimecode, locale: Locale = .autoupdatingCurrent) -> String {
        let time = Duration.seconds(timecode.secondOfDay)
        return String(localized: "\(RecordingClockTime.spoken(time, locale: locale)), frame \(timecode.frames)", bundle: .module, comment: "VoiceOver value of the camera's timecode while recording: the time in words, then the number of the frame within the second, such as 1 minute, 5 seconds, frame 7 (issue #22).")
    }
}

/// Settings › Video › Timecode: what each recording's timecode counts from (decision V15).
struct TimecodeSettingRow: View {
    /// The video settings.
    @Binding var video: VideoSettings

    /// Creates the row.
    ///
    /// - Parameter video: The video settings.
    init(video: Binding<VideoSettings>) {
        _video = video
    }

    /// The row, with its menu.
    var body: some View {
        SettingsChoiceRow(
            title: VideoTimecodeText.timecode, selection: $video.timecode, choices: [VideoSettings.offeredTimecodeSources],
            details: [VideoTimecodeText.timecodeExplanation], menuName: VideoTimecodeText.name(of:))
    }
}

/// Under Settings › Video › Timecode while videos count on with Record Run: what that does, where the next
/// one starts, and the button that starts again at zero.
struct RecordRunRows: View {
    /// The first timecode of the next video.
    let start: MovieTimecode

    /// Starts again at zero.
    let reset: () -> Void

    /// Creates the rows.
    ///
    /// - Parameters:
    ///   - start: See ``start``.
    ///   - reset: See ``reset``.
    init(start: MovieTimecode, reset: @escaping () -> Void) {
        self.start = start
        self.reset = reset
    }

    /// The rows.
    var body: some View {
        VideoTimecodeText.recordRunExplanation
            .font(.footnote)
            .foregroundStyle(CameraStyle.secondaryText)
        LabeledContent {
            Text(verbatim: start.text)
                .monospacedDigit()
                .accessibilityLabel(Text(verbatim: VideoTimecodeText.spoken(start)))
        } label: {
            VideoTimecodeText.recordRunStart
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("settings.video.recordRunStart")
        NopeRowActionButton(isEnabled: start.frameNumber != 0, action: reset) { VideoTimecodeText.resetRecordRun }
            .accessibilityIdentifier("settings.video.resetRecordRun")
    }
}

/// Settings › Video › Clip Names: the switch, and while it is on the scene, the take and an example
/// of the next name. For a form that offers external drives: only their recordings are named so.
struct ClipNamesSettingRows: View {
    /// The video settings.
    @Binding var video: VideoSettings

    /// Creates the rows.
    ///
    /// - Parameter video: The video settings.
    init(video: Binding<VideoSettings>) {
        _video = video
    }

    /// The rows.
    var body: some View {
        ExplainedToggle(
            isOn: $video.namesClips, title: Text(VideoTimecodeText.clipNames),
            explanation: VideoTimecodeText.clipNamesExplanation)
        .settingsRow(.videoClipNames)
        if video.namesClips {
            // The name stays visible beside what was typed; a long scene wraps.
            LabeledContent {
                TextField(text: Binding(get: { video.clipScene }, set: { video.setClipScene($0) }), axis: .vertical) {
                    Text(VideoTimecodeText.scene)
                }
                .multilineTextAlignment(.trailing)
                .autocorrectionDisabled()
            } label: {
                Text(VideoTimecodeText.scene)
            }
            Stepper(value: $video.clipTake, in: VideoSettings.clipTakeRange) {
                LabeledContent {
                    Text(video.clipTake, format: .number)
                } label: {
                    Text(VideoTimecodeText.take)
                }
            }
            .nopeStepperColors(unavailable: StepperSide.unavailable(at: video.clipTake, in: VideoSettings.clipTakeRange))
            VideoTimecodeText.nextName(video)
                .font(.footnote)
                .foregroundStyle(CameraStyle.secondaryText)
        }
    }
}
