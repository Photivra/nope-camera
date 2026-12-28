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
    static let clipNames = LocalizedStringResource("Clip Names", bundle: SettingsText.bundle, comment: "Switch in the video settings: videos recorded to an external drive are named by camera, reel, scene and take (issue #22).")

    /// "Camera".
    static let camera = LocalizedStringResource("Clip Names: Camera", defaultValue: "Camera", bundle: SettingsText.bundle, comment: "Menu in the video settings, under Clip Names: the letter of the camera, A to Z, with which a video's file name starts (issue #22). For people who film with more than one camera.")

    /// "Reel".
    static let reel = LocalizedStringResource("Reel", bundle: SettingsText.bundle, comment: "Stepper in the video settings, under Clip Names: the number of the reel, the usual film word for a card or drive that recordings are kept on, which follows the camera's letter in a video's file name (issue #22).")

    /// "Scene".
    static let scene = LocalizedStringResource("Scene", bundle: SettingsText.bundle, comment: "Text field in the video settings, under Clip Names: the scene of a film, the part of a video's file name before the take (issue #22).")

    /// "Take".
    static let take = LocalizedStringResource("Take", bundle: SettingsText.bundle, comment: "Stepper in the video settings, under Clip Names: the number of the next take of a scene, the last part of a video's file name (issue #22). A noun, as in film making.")

    /// What the timecode says, and what happens while the date detail is off. It describes
    /// `VideoConfig.metadata(appVersion:)`'s `timecodeWithoutDate`; change both together.
    static let timecodeExplanation = LocalizedStringResource("Time of Day writes the time you recorded into the video. While Date and Time Taken is off, it starts at zero instead.", table: "Honesty", bundle: SettingsText.bundle, comment: "Explains the Timecode row in the video settings (issue #22). Time of Day is a choice of that row, and Date and Time Taken is a switch in Settings; use their translations. Privacy wording: must not claim more than the English. Approved by the maintainer, 2026-12-28.")

    /// What Record Run does, also over the Lock Screen.
    static let recordRunExplanation = Text("Each video starts where the last one ended. The Lock Screen camera counts on its own, from zero each time it opens.", bundle: .module, comment: "Explains Record Run under the Timecode row in the video settings, while it is chosen: what starts is the video's timecode (issue #22). Approved by the maintainer, 2026-12-28.")

    /// What Record Run still shows of a person's videos, also while the date detail is off
    /// (`VideoConfig.metadata(appVersion:)`'s `keepsRecordRunWithoutDate`; docs/PRIVACY.md, "Videos").
    /// Privacy rule: a setting says what its files can tell about the person.
    static let recordRunPrivacyNote = Text("It holds no time of day, but it shows how much you recorded since the last reset, and the order of your videos, also while Date and Time Taken is off.", tableName: "Honesty", bundle: .module, comment: "Under the Timecode row in the video settings, while Record Run is chosen, after the sentence on what Record Run does: \"it\" is the video's timecode (issue #22). Date and Time Taken is a switch in Settings; use its translation. Privacy wording: must not claim more, or admit less, than the English. Approved by the maintainer, 2026-12-28.")

    /// "Next video starts at", before a timecode.
    static let recordRunStart = Text("Next video starts at", bundle: .module, comment: "Row in the video settings, under Timecode while Record Run is chosen: the timecode the next video starts at stands beside it, such as 00:12:05:10 (issue #22). Approved by the maintainer, 2026-12-28.")

    /// "Reset Record Run".
    static let resetRecordRun = Text("Reset Record Run", bundle: .module, comment: "Button in the video settings, under Timecode while Record Run is chosen: the next video's timecode starts at 00:00:00:00 again (issue #22). Record Run is a choice of the Timecode row. Approved by the maintainer, 2026-12-28.")

    /// What Show Timecode changes.
    static let showTimecodeExplanation = Text("In place of the elapsed time, while recording.", bundle: .module, comment: "Explains the Show Timecode switch in the video settings (issue #22).")

    /// Where a clip's name goes, and where it doesn't.
    static let clipNamesExplanation = Text("Names videos recorded to a drive by camera, reel, scene and take. These are only in the file's name, never inside the file.", tableName: "Honesty", bundle: .module, comment: "Explains the Clip Names switch in the video settings (issue #22). Camera, Reel, Scene and Take are the settings under it; use their translations. A drive is an external drive connected to the device. Privacy wording: must not claim more than the English. Approved by the maintainer, 2026-12-28.")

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

    /// A camera's name in the menu.
    ///
    /// - Parameter letter: The camera's letter, or empty for no camera.
    /// - Returns: The letter, or "None".
    static func name(ofCamera letter: String) -> String {
        letter.isEmpty
            ? String(localized: "Clip Names: No Camera", defaultValue: "None", bundle: .module, comment: "Choice of Camera under Clip Names in the video settings: the file name has no camera letter and no reel (issue #22).")
            : letter
    }

    /// The next clip's file name, as an example.
    ///
    /// - Parameters:
    ///   - settings: The video settings.
    ///   - pattern: How the app names clips.
    /// - Returns: The sentence.
    static func nextName(_ settings: VideoSettings, pattern: ClipNamePattern) -> Text {
        Text("Next: \(pattern.name(for: settings)).mov", bundle: .module, comment: "Under Clip Names in the video settings: the file name of the next video, such as Next: A001_Kitchen_T3.mov (issue #22). The placeholder is the name; .mov is the file type and stays.")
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
        VideoTimecodeText.recordRunPrivacyNote
            .font(.footnote)
            .foregroundStyle(CameraStyle.secondaryText)
            .accessibilityIdentifier("settings.video.recordRunPrivacyNote")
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

/// Settings › Video › Clip Names: the switch, and while it is on the camera, its reel, the scene,
/// the take and an example of the next name. For a form that offers external drives: only their
/// recordings are named so.
struct ClipNamesSettingRows: View {
    /// The video settings.
    @Binding var video: VideoSettings

    /// How the app names clips, or `nil` for an app without video: no example shows then.
    let pattern: ClipNamePattern?

    /// Creates the rows.
    ///
    /// - Parameters:
    ///   - video: The video settings.
    ///   - pattern: How the app names clips (``VideoOptions/clipNames``).
    init(video: Binding<VideoSettings>, pattern: ClipNamePattern?) {
        _video = video
        self.pattern = pattern
    }

    /// The rows.
    var body: some View {
        ExplainedToggle(
            isOn: $video.namesClips, title: Text(VideoTimecodeText.clipNames),
            explanation: VideoTimecodeText.clipNamesExplanation)
        .settingsRow(.videoClipNames)
        if video.namesClips {
            // A menu, so no letter has to be checked or refused.
            SettingsChoiceRow(
                title: VideoTimecodeText.camera, selection: $video.clipCamera, choices: [[""], VideoSettings.clipCameraLetters],
                menuName: VideoTimecodeText.name(ofCamera:))
            // A reel is part of the name only behind a camera's letter.
            if !video.clipCamera.isEmpty {
                numberRow(VideoTimecodeText.reel, value: $video.clipReel, in: VideoSettings.clipReelRange)
            }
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
            numberRow(VideoTimecodeText.take, value: $video.clipTake, in: VideoSettings.clipTakeRange)
            if let pattern {
                VideoTimecodeText.nextName(video, pattern: pattern)
                    .font(.footnote)
                    .foregroundStyle(CameraStyle.secondaryText)
            }
        }
    }

    /// A number with − and +.
    ///
    /// - Parameters:
    ///   - title: The row's title.
    ///   - value: The number.
    ///   - range: The numbers offered.
    private func numberRow(_ title: LocalizedStringResource, value: Binding<Int>, in range: ClosedRange<Int>) -> some View {
        Stepper(value: value, in: range) {
            LabeledContent {
                Text(value.wrappedValue, format: .number)
            } label: {
                Text(title)
            }
        }
        .nopeStepperColors(unavailable: StepperSide.unavailable(at: value.wrappedValue, in: range))
    }
}
