import Foundation
import NopeCore
import SwiftUI

/// The words of Video on the camera and in Settings (issue #22; docs/design/release-1.3.md,
/// sections 1 to 3 and 8). What a recording is and how it went are claims, so they live in
/// `Honesty.xcstrings`.
enum VideoText {
    // MARK: - The mode

    /// The Photo and Video button's name: what a tap does (strings VT1 and VT2).
    ///
    /// - Parameter mode: The mode the camera is in.
    /// - Returns: "Switch to Video" in Photo, "Switch to Photo" in Video.
    static func switchName(in mode: CameraMode) -> String {
        switch mode {
        case .photo:
            String(localized: "Switch to Video", bundle: .module, comment: "VoiceOver and Voice Control name of the round button on the camera that changes from taking photos to recording video (issue #22, string VT2).")
        case .video:
            String(localized: "Switch to Photo", bundle: .module, comment: "VoiceOver and Voice Control name of the round button on the camera that changes from recording video to taking photos (issue #22, string VT1).")
        }
    }

    /// The mode's name, announced after it changed.
    ///
    /// - Parameter mode: The mode the camera is in now.
    /// - Returns: "Photo" or "Video".
    static func name(of mode: CameraMode) -> String {
        switch mode {
        case .photo:
            String(localized: "Camera mode: Photo", defaultValue: "Photo", bundle: .module, comment: "Announced by VoiceOver when the camera has changed to taking photos (issue #22).")
        case .video:
            String(localized: "Camera mode: Video", defaultValue: "Video", bundle: .module, comment: "Announced by VoiceOver when the camera has changed to recording video (issue #22).")
        }
    }

    /// Why the Photo and Video button is dimmed, or `nil` when it isn't or a photo is only being
    /// taken, which ends by itself in a moment.
    ///
    /// - Parameter blocker: Why the mode can't change.
    /// - Returns: The hint.
    static func hint(for blocker: CameraModeChangeBlocker?) -> Text? {
        switch blocker {
        case .recording:
            Text("Stop recording to switch to Photo.", bundle: .module, comment: "VoiceOver hint of the dimmed button that switches between Photo and Video, while a video is being recorded (issue #22, string VT3).")
        case .runningSeries: LensBusyState.takingPhotosHint
        case .takingPhoto, .comparing, nil: nil
        }
    }

    /// The name of one choice of what the camera offers, in the Camera Modes menu of Settings ›
    /// Camera (string VT94): the menu's item and the row's value.
    ///
    /// - Parameter offer: The choice.
    /// - Returns: Its name, localized.
    static func offerName(_ offer: CameraModeOffer) -> String {
        switch offer {
        case .photoAndVideo:
            String(localized: "Photo and Video", bundle: .module, comment: "Choice of Camera Modes in Settings › Camera: the camera takes photos and records video, with a button to switch (issue #22, string VT94).")
        case .photoOnly:
            String(localized: "Photo Only", bundle: .module, comment: "Choice of Camera Modes in Settings › Camera: the camera only takes photos (issue #22, string VT94).")
        case .videoOnly:
            String(localized: "Video Only", bundle: .module, comment: "Choice of Camera Modes in Settings › Camera: the camera only records video (issue #22, string VT94).")
        }
    }

    /// What the app says where the camera is set to take only photos and a video is asked for:
    /// over video settings that Settings search found (string VT65), and after the Video control
    /// was pressed (string VT92).
    static let photoOnlyNote = Text(
        "The camera is set to Photo Only. Change Camera Modes in Settings.", bundle: .module,
        comment: "Settings search, over results that are video settings, and the app's message after its Video control was pressed, while the camera is set to take only photos (issue #22, strings VT65 and VT92). Photo Only, Camera Modes and Settings are names in the app: use their translations.")

    /// What Settings search says over photo settings while the camera is set to record only video
    /// (string VT65).
    static let videoOnlyNote = Text(
        "The camera is set to Video Only. Change Camera Modes in Settings.", bundle: .module,
        comment: "Settings search, over results that are photo settings, while the camera is set to record only video (issue #22, string VT65). Video Only, Camera Modes and Settings are names in the app: use their translations.")

    // MARK: - The record button and the clock

    /// The record button's name.
    ///
    /// - Parameters:
    ///   - state: The recording.
    ///   - isTimeLapse: Whether a press records a time-lapse.
    /// - Returns: "Record", "Record time-lapse" (string VT89) or "Stop Recording".
    static func recordButtonName(_ state: RecordingState, isTimeLapse: Bool = false) -> String {
        if isTimeLapse, !state.isActive {
            return String(localized: "Record time-lapse", bundle: .module, comment: "VoiceOver and Voice Control name of the shutter button in Video while Time-lapse is on: a press starts recording a time-lapse (issue #22, string VT89). Starts with a verb.")
        }
        return state.isActive
            ? String(localized: "Stop Recording", bundle: .module, comment: "VoiceOver and Voice Control name of the shutter button while a video is being recorded: a press stops the recording (issue #22).")
            : String(localized: "Record", bundle: .module, comment: "VoiceOver and Voice Control name of the shutter button in Video: a press starts recording a video (issue #22). A verb.")
    }

    /// "REC", beside the elapsed time and on the record button in Night Mode.
    static var rec: String {
        String(localized: "REC", bundle: .module, comment: "Shown beside the elapsed time while a video is being recorded, and on the record button in Night Mode: the usual short mark for recording on cameras (issue #22). Keep it very short.")
    }

    /// The name of the button that pauses a recording and lets it go on.
    ///
    /// - Parameter isPaused: Whether the recording is paused.
    /// - Returns: "Resume Recording" while it is paused, otherwise "Pause Recording".
    static func pauseButtonName(isPaused: Bool) -> String {
        isPaused
            ? String(localized: "Resume Recording", bundle: .module, comment: "VoiceOver and Voice Control name of the round button beside the shutter button while a video recording is paused: a press goes on recording in the same video (issue #22). Starts with a verb. Approved by the maintainer, 2026-12-28.")
            : String(localized: "Pause Recording", bundle: .module, comment: "VoiceOver and Voice Control name of the round button beside the shutter button while a video is being recorded: a press pauses the recording, and the same video goes on later (issue #22). Starts with a verb. Approved by the maintainer, 2026-12-28.")
    }

    /// "PAUSED", in place of "REC" while a recording is paused.
    static var paused: String {
        String(localized: "PAUSED", bundle: .module, comment: "Shown beside the elapsed time, in place of REC, while a video recording is paused (issue #22). In capitals like REC. Keep it very short. Approved by the maintainer, 2026-12-28.")
    }

    /// "Recording paused", the spoken name of the clock while the recording is paused.
    static var recordingPaused: String {
        String(localized: "Recording paused", bundle: .module, comment: "VoiceOver name of the clock while a video recording is paused; its value is the time recorded so far. Also announced when the recording pauses (issue #22). Approved by the maintainer, 2026-12-28.")
    }

    /// What VoiceOver says when a recording starts, pauses, goes on or stops.
    ///
    /// - Parameters:
    ///   - old: How far the recording was.
    ///   - new: How far it is now.
    ///   - place: Where it is recorded to.
    /// - Returns: The announcement.
    static func announcement(from old: RecordingPhase, to new: RecordingPhase, place: RecordingPlace) -> String {
        switch new {
        case .none: stopped
        case .paused: recordingPaused
        case .recording where old == .paused:
            String(localized: "Recording resumed", bundle: .module, comment: "VoiceOver announcement on the camera when a paused video recording goes on (issue #22). Approved by the maintainer, 2026-12-28.")
        case .recording: ExternalDriveText.started(place)
        }
    }

    /// "Recording", the clock's spoken name.
    static var recording: Text {
        Text("Recording", bundle: .module, comment: "VoiceOver name of the clock shown while a video is being recorded; its value is the elapsed time (issue #22).")
    }

    /// "Saving video…" (string VT71).
    static var saving: String {
        String(localized: "Saving video…", bundle: .module, comment: "Shown on the camera after a recording stopped, while the video is checked and added to Photos (issue #22, string VT71).")
    }

    /// "Signing video…" (string VT72).
    static var signing: String {
        String(localized: "Signing video…", bundle: .module, comment: "Shown on the camera with a progress bar after a recording stopped, while the video gets its Content Credentials signature, before it is added to Photos (issue #22, string VT72).")
    }

    /// Announced when a recording starts (string VT5).
    static var started: String {
        String(localized: "Recording started.", bundle: .module, comment: "Announced by VoiceOver when a video recording has started (issue #22, string VT5).")
    }

    /// The title of the banner shown while the battery is low during a recording.
    static var batteryLow: String {
        String(localized: "Battery Low", bundle: .module, comment: "Warning chip on the camera: the battery is low and the device isn't charging.")
    }

    /// What to do about it (string VT64).
    static var batteryLowSentence: String {
        String(localized: "Stop soon so the recording is saved.", bundle: .module, comment: "Under the title Battery Low in the banner on the camera while a video is recorded and the battery is at 10% or less, not charging (issue #22, string VT64). The app doesn't stop the recording by itself.")
    }

    /// Announced when a recording stops (string VT6).
    static var stopped: String {
        String(localized: "Recording stopped.", bundle: .module, comment: "Announced by VoiceOver when a video recording has stopped (issue #22, string VT6).")
    }

    /// Why a lens button is dimmed while recording (string VT4).
    static var lensHint: Text {
        Text("Stop recording to change lenses.", bundle: .module, comment: "VoiceOver hint of a dimmed lens button while a video is being recorded (issue #22, string VT4).")
    }

    // MARK: - The format line

    /// A format's name on the format line: what the picture is, then the codec. Standard video always
    /// says that it is processed (V39), in ProRes as in HEVC.
    ///
    /// - Parameter format: The format.
    /// - Returns: The name with its codec.
    static func name(of format: VideoFormat) -> String {
        let name = switch format {
        case .proResRAWHQ:
            String(localized: "ProRes RAW HQ", table: "Honesty", bundle: .module, comment: "Video format on the camera's format line and in the list of formats (issue #22). ProRes RAW HQ is Apple's name; don't translate it. Approved by the maintainer, 2026-12-28.")
        case .proResRAW:
            String(localized: "ProRes RAW", table: "Honesty", bundle: .module, comment: "Video format on the camera's format line (issue #22). ProRes RAW is Apple's name; don't translate it. Approved by the maintainer, 2026-12-23.")
        case .appleLog2ProRes:
            String(localized: "Apple Log 2 · ProRes 422 HQ", table: "Honesty", bundle: .module, comment: "Video format on the camera's format line: the Apple Log 2 curve in a ProRes 422 HQ file (issue #22). Apple's names; don't translate them. Approved by the maintainer, 2026-12-28.")
        case .appleLog2ProRes422:
            String(localized: "Apple Log 2 · ProRes 422", table: "Honesty", bundle: .module, comment: "Video format on the camera's format line: the Apple Log 2 curve in a ProRes 422 file (issue #22). Apple's names; don't translate them. Approved by the maintainer, 2026-12-28.")
        case .appleLog2ProResLT:
            String(localized: "Apple Log 2 · ProRes 422 LT", table: "Honesty", bundle: .module, comment: "Video format on the camera's format line: the Apple Log 2 curve in a ProRes 422 LT file (issue #22). Apple's names; don't translate them. Approved by the maintainer, 2026-12-28.")
        case .appleLog2ProResProxy:
            String(localized: "Apple Log 2 · ProRes 422 Proxy", table: "Honesty", bundle: .module, comment: "Video format on the camera's format line: the Apple Log 2 curve in a ProRes 422 Proxy file (issue #22). Apple's names; don't translate them. Approved by the maintainer, 2026-12-28.")
        case .appleLogProRes:
            String(localized: "Apple Log · ProRes 422 HQ", table: "Honesty", bundle: .module, comment: "Video format on the camera's format line: the Apple Log curve in a ProRes 422 HQ file (issue #22). Apple's names; don't translate them. Approved by the maintainer, 2026-12-28.")
        case .appleLogProRes422:
            String(localized: "Apple Log · ProRes 422", table: "Honesty", bundle: .module, comment: "Video format on the camera's format line: the Apple Log curve in a ProRes 422 file (issue #22). Apple's names; don't translate them. Approved by the maintainer, 2026-12-28.")
        case .appleLogProResLT:
            String(localized: "Apple Log · ProRes 422 LT", table: "Honesty", bundle: .module, comment: "Video format on the camera's format line: the Apple Log curve in a ProRes 422 LT file (issue #22). Apple's names; don't translate them. Approved by the maintainer, 2026-12-28.")
        case .appleLogProResProxy:
            String(localized: "Apple Log · ProRes 422 Proxy", table: "Honesty", bundle: .module, comment: "Video format on the camera's format line: the Apple Log curve in a ProRes 422 Proxy file (issue #22). Apple's names; don't translate them. Approved by the maintainer, 2026-12-28.")
        case .standardProRes:
            String(localized: "ProRes 422 HQ · Processed", table: "Honesty", bundle: .module, comment: "Video format on the camera's format line: standard video, which the camera processes (noise reduction, sharpening and tone), in a ProRes 422 HQ file (issue #22). Never leave out \"Processed\". ProRes 422 HQ is Apple's name; don't translate it. Approved by the maintainer, 2026-12-28.")
        case .standardProRes422:
            String(localized: "ProRes 422 · Processed", table: "Honesty", bundle: .module, comment: "Video format on the camera's format line: standard video, which the camera processes (noise reduction, sharpening and tone), in a ProRes 422 file (issue #22). Never leave out \"Processed\". ProRes 422 is Apple's name; don't translate it. Approved by the maintainer, 2026-12-28.")
        case .standardProResLT:
            String(localized: "ProRes 422 LT · Processed", table: "Honesty", bundle: .module, comment: "Video format on the camera's format line: standard video, which the camera processes (noise reduction, sharpening and tone), in a ProRes 422 LT file (issue #22). Never leave out \"Processed\". ProRes 422 LT is Apple's name; don't translate it. Approved by the maintainer, 2026-12-28.")
        case .standardProResProxy:
            String(localized: "ProRes 422 Proxy · Processed", table: "Honesty", bundle: .module, comment: "Video format on the camera's format line: standard video, which the camera processes (noise reduction, sharpening and tone), in a ProRes 422 Proxy file (issue #22). Never leave out \"Processed\". ProRes 422 Proxy is Apple's name; don't translate it. Approved by the maintainer, 2026-12-28.")
        case .standard:
            String(localized: "HEVC · Processed", table: "Honesty", bundle: .module, comment: "Video format on the camera's format line: standard video, which the camera processes (noise reduction, sharpening and tone) (issue #22). Never leave out \"Processed\". HEVC is a name; don't translate it. Approved by the maintainer, 2026-12-23.")
        }
        return FactLine.keepingDots(name)
    }

    /// A codec's name, for a row under its picture's heading in the list of formats.
    ///
    /// - Parameter codec: The codec.
    /// - Returns: Apple's name for it, or HEVC.
    static func name(of codec: VideoFormat.Codec) -> String {
        switch codec {
        case .proResRAWHQ:
            String(localized: "ProRes RAW HQ", table: "Honesty", bundle: .module, comment: "A video codec in the list of video formats in Settings, under the heading that says what the picture is (issue #22). ProRes RAW HQ is a name; don't translate it. Approved by the maintainer, 2026-12-28.")
        case .proResRAW:
            String(localized: "ProRes RAW", table: "Honesty", bundle: .module, comment: "A video codec in the list of video formats in Settings, under the heading that says what the picture is (issue #22). ProRes RAW is a name; don't translate it. Approved by the maintainer, 2026-12-28.")
        case .proRes422HQ:
            String(localized: "ProRes 422 HQ", table: "Honesty", bundle: .module, comment: "A video codec in the list of video formats in Settings, under the heading that says what the picture is (issue #22). ProRes 422 HQ is a name; don't translate it. Approved by the maintainer, 2026-12-28.")
        case .proRes422:
            String(localized: "ProRes 422", table: "Honesty", bundle: .module, comment: "A video codec in the list of video formats in Settings, under the heading that says what the picture is (issue #22). ProRes 422 is a name; don't translate it. Approved by the maintainer, 2026-12-28.")
        case .proRes422LT:
            String(localized: "ProRes 422 LT", table: "Honesty", bundle: .module, comment: "A video codec in the list of video formats in Settings, under the heading that says what the picture is (issue #22). ProRes 422 LT is a name; don't translate it. Approved by the maintainer, 2026-12-28.")
        case .proRes422Proxy:
            String(localized: "ProRes 422 Proxy", table: "Honesty", bundle: .module, comment: "A video codec in the list of video formats in Settings, under the heading that says what the picture is (issue #22). ProRes 422 Proxy is a name; don't translate it. Approved by the maintainer, 2026-12-28.")
        case .hevc:
            String(localized: "HEVC", table: "Honesty", bundle: .module, comment: "A video codec in the list of video formats in Settings, under the heading that says what the picture is (issue #22). HEVC is a name; don't translate it. Approved by the maintainer, 2026-12-28.")
        }
    }

    /// The heading over a picture's codecs in the list of formats. Standard video says that it is
    /// processed (V39).
    ///
    /// - Parameter picture: What the picture is.
    /// - Returns: The heading.
    static func heading(of picture: VideoFormat.Picture) -> String {
        switch picture {
        case .raw: name(of: VideoFormat.proResRAW)
        case .appleLog2: shortName(of: .appleLog2ProRes)
        case .appleLog: shortName(of: .appleLogProRes)
        case .standard:
            String(localized: "Standard Video · Processed", table: "Honesty", bundle: .module, comment: "Heading over the codecs of standard video in the list of video formats in Settings: video the camera processes with noise reduction, sharpening and tone (issue #22). Never leave out \"Processed\". Approved by the maintainer, 2026-12-28.")
        }
    }

    /// A format's short name (string VT62), without the codec: on the Honesty page and for the curve in
    /// What's in This Video. Standard video still says that it is processed (V39).
    ///
    /// - Parameter format: The format.
    /// - Returns: The name.
    static func shortName(of format: VideoFormat) -> String {
        switch format.logCurve {
        case .appleLog:
            String(localized: "Apple Log", table: "Honesty", bundle: .module, comment: "Short video format name, on the Honesty page and in What's in This Video: the Apple Log curve (issue #22, string VT62). Apple's name; don't translate it. Approved by the maintainer, 2026-12-23.")
        case .appleLog2:
            String(localized: "Apple Log 2", table: "Honesty", bundle: .module, comment: "Short video format name, on the Honesty page and in What's in This Video: the Apple Log 2 curve (issue #22, string VT62). Apple's name; don't translate it. Approved by the maintainer, 2026-12-23.")
        case nil: name(of: format)
        }
    }

    /// The format status's name.
    static var formatStatusName: Text {
        Text("Video Format", bundle: .module, comment: "VoiceOver and Voice Control name of the format at the start of the camera's status line in Video; its value is the format, such as Apple Log. A tap opens the formats in Settings (issue #22).")
    }

    /// "Stabilized" and the level, on the format line and on the Stabilization pill (string VT15a).
    ///
    /// - Parameter level: The level.
    /// - Returns: Such as "Stabilized: Cinematic", or `nil` for none.
    static func stabilized(_ level: VideoStabilization) -> String? {
        switch level {
        case .off: nil
        case .standard:
            String(localized: "Stabilized: Standard", table: "Honesty", bundle: .module, comment: "Last value on the camera's video format line, and the Stabilization pill, while a video is steadied at this level: the camera crops and warps each frame (issue #22, string VT15a). Standard is iOS's name for the level. Honesty wording: a fluent speaker must review every translation before release. Approved by the maintainer, 2026-12-28.")
        case .cinematic:
            String(localized: "Stabilized: Cinematic", table: "Honesty", bundle: .module, comment: "Last value on the camera's video format line, and the Stabilization pill, while a video is steadied at this level: the camera crops and warps each frame (issue #22, string VT15a). Cinematic is iOS's name for the level. Honesty wording: a fluent speaker must review every translation before release. Approved by the maintainer, 2026-12-28.")
        case .cinematicExtended:
            String(localized: "Stabilized: Cinematic Extended", table: "Honesty", bundle: .module, comment: "Last value on the camera's video format line, and the Stabilization pill, while a video is steadied at this level: the camera crops and warps each frame (issue #22, string VT15a). Cinematic Extended is iOS's name for the level. Honesty wording: a fluent speaker must review every translation before release. Approved by the maintainer, 2026-12-28.")
        case .cinematicExtendedEnhanced:
            String(localized: "Stabilized: Cinematic Extended Enhanced", table: "Honesty", bundle: .module, comment: "Last value on the camera's video format line, and the Stabilization pill, while a video is steadied at this level: the camera crops and warps each frame (issue #22, string VT15a). Cinematic Extended Enhanced is iOS's name for the level. Honesty wording: a fluent speaker must review every translation before release. Approved by the maintainer, 2026-12-28.")
        }
    }

    /// A stabilization level's name in Settings: iOS's own.
    ///
    /// - Parameter level: The level.
    /// - Returns: Such as "Cinematic Extended", or "Off".
    static func name(of level: VideoStabilization) -> String {
        switch level {
        case .off:
            String(localized: "Stabilization level: Off", defaultValue: "Off", bundle: .module, comment: "Choice of video Stabilization in Settings: videos aren't steadied (issue #22).")
        case .standard:
            String(localized: "Stabilization level: Standard", defaultValue: "Standard", bundle: .module, comment: "Choice of video Stabilization in Settings: iOS's level named Standard (issue #22). Use Apple's name for it in your language, if it has one.")
        case .cinematic:
            String(localized: "Stabilization level: Cinematic", defaultValue: "Cinematic", bundle: .module, comment: "Choice of video Stabilization in Settings: iOS's level named Cinematic (issue #22). Use Apple's name for it in your language, if it has one.")
        case .cinematicExtended:
            String(localized: "Stabilization level: Cinematic Extended", defaultValue: "Cinematic Extended", bundle: .module, comment: "Choice of video Stabilization in Settings: iOS's level named Cinematic Extended (issue #22). Use Apple's name for it in your language, if it has one.")
        case .cinematicExtendedEnhanced:
            String(localized: "Stabilization level: Cinematic Extended Enhanced", defaultValue: "Cinematic Extended Enhanced", bundle: .module, comment: "Choice of video Stabilization in Settings: iOS's level named Cinematic Extended Enhanced (issue #22). Use Apple's name for it in your language, if it has one.")
        }
    }

    /// A size's name on the format line.
    ///
    /// - Parameter resolution: The size.
    /// - Returns: Its name.
    static func name(of resolution: VideoResolution) -> String {
        switch resolution {
        case .openGate:
            String(localized: "Open Gate", bundle: .module, comment: "Video size on the camera's format line: the sensor's whole 4:3 picture (issue #22). The usual term in film making; keep it if your language does.")
        case .uhd4K:
            String(localized: "4K", bundle: .module, comment: "Video size on the camera's format line: 3840 by 2160 pixels (issue #22).")
        case .hd1080:
            String(localized: "1080p", bundle: .module, comment: "Video size on the camera's format line: 1920 by 1080 pixels (issue #22).")
        }
    }

    /// A frame rate, on the format line and in Settings.
    ///
    /// - Parameters:
    ///   - rate: The rate.
    ///   - locale: The locale a broadcast rate is written for; the person's by default.
    /// - Returns: Such as "30 fps", or "29.97 fps".
    static func frameRate(_ rate: VideoFrameRate, locale: Locale = .current) -> String {
        guard !rate.isBroadcast else {
            let number = rate.framesPerSecond.formatted(.number.precision(.fractionLength(2)).locale(locale))
            return String(localized: "\(number) fps", bundle: .module, comment: "Frame rate on the camera's video format line and in Settings, such as 30 fps or 29.97 fps: frames per second (issue #22). The placeholder is the number, already written for the language.")
        }
        return frameRate(rate.countedFrames)
    }

    /// A whole frame rate, such as a time-lapse's playback rate.
    ///
    /// - Parameter rate: The rate, in frames per second.
    /// - Returns: Such as "30 fps".
    static func frameRate(_ rate: Int) -> String {
        String(localized: "\(rate) fps", bundle: .module, comment: "Frame rate on the camera's video format line and in Settings, such as 30 fps or 29.97 fps: frames per second (issue #22). The placeholder is the number, already written for the language.")
    }

    /// What a time-lapse is, first on the format line, so nobody takes it for a normal recording
    /// (string VT60; decision V22).
    ///
    /// - Parameters:
    ///   - timeLapse: The time-lapse.
    ///   - locale: The locale the interval is written for.
    /// - Returns: Such as "Time-lapse, 1 frame every 2 sec", or "Time-lapse, automatic interval".
    static func name(of timeLapse: TimeLapse, locale: Locale = .current) -> String {
        guard let interval = timeLapse.interval else {
            return String(localized: "Time-lapse, automatic interval", table: "Honesty", bundle: .module, comment: "First value on the camera's video format line while Time-lapse is on and the app chooses how far apart the frames are (issue #22). Keep it short. Approved by the maintainer, 2026-12-23.")
        }
        let time = TimeLapseText.interval(interval, locale: locale)
        return String(localized: "Time-lapse, 1 frame every \(time)", table: "Honesty", bundle: .module, comment: "First value on the camera's video format line while Time-lapse is on, such as \"Time-lapse, 1 frame every 2 s\" (issue #22, string VT60). The value is a time, written by the system. Keep it short. Approved by the maintainer, 2026-12-23.")
    }

    /// The values of the format line, in order: a time-lapse's, the format, the size, the rate the
    /// file plays at, and "Stabilized" with its level only while stabilization is on (string VT15a).
    ///
    /// - Parameters:
    ///   - plan: What the camera is configured to record.
    ///   - namesFormat: Whether the format is among them. Defaults to `true`.
    /// - Returns: The values.
    static func formatValues(_ plan: VideoPlan, namesFormat: Bool = true) -> [String] {
        var values = plan.timeLapse.map { [name(of: $0)] } ?? []
        if namesFormat { values.append(name(of: plan.format)) }
        values += [name(of: plan.option.resolution), frameRate(plan.fileFrameRate).replacing(" ", with: "\u{00A0}")]
        return values + [stabilized(plan.stabilization)].compactMap { $0 }
    }

    /// The format line, such as "Apple Log · ProRes 422 HQ · 4K · 30 fps · Guide 2.39:1 · 40 min left": a row
    /// of separate values, not a sentence. Where a recording goes is first, while that is an external
    /// drive.
    ///
    /// Honesty: `namesFormat` is `false` only beside ``VideoFormatStatus``, which names the format and
    /// says that standard video is processed (the maintainer's decision of 2026-12-28).
    ///
    /// - Parameters:
    ///   - plan: What the camera is configured to record.
    ///   - namesFormat: Whether the line names the format. Defaults to `true`.
    ///   - place: Where the recording goes.
    ///   - isRecording: Whether it is being recorded.
    ///   - keepsLensData: Whether the file keeps the lens's correction data.
    ///   - photo: The format of a photo taken now, during the recording, or `nil` to leave it out.
    ///   - style: The name of the LUT the recording gets, or `nil` to show none, as where
    ///     ``VideoFormatStatus`` names it.
    ///   - guide: The frame guide drawn on the picture.
    ///   - secondsLeft: About how long a recording can go on, or `nil` to leave it out.
    /// - Returns: The line.
    static func formatLine(
        _ plan: VideoPlan, namesFormat: Bool = true, place: RecordingPlace = .device, isRecording: Bool = false,
        keepsLensData: Bool = false, photo: CaptureFormat? = nil, style: String? = nil, guide: VideoSettings.FrameGuide = .off, secondsLeft: Double? = nil
    ) -> String {
        FactLine.joined(
            lineValues(
                plan, namesFormat: namesFormat, place: place, isRecording: isRecording, keepsLensData: keepsLensData, photo: photo,
                style: style, guide: guide, secondsLeft: secondsLeft))
    }

    /// The format line's values, one by one, in the line's order.
    ///
    /// - Parameters:
    ///   - plan: What the camera is configured to record.
    ///   - namesFormat: Whether the format is one of them.
    ///   - place: Where the recording goes.
    ///   - isRecording: Whether it is being recorded.
    ///   - keepsLensData: Whether the file keeps the lens's correction data.
    ///   - photo: The format of a photo taken now, during the recording, or `nil` to leave it out.
    ///   - style: The name of the LUT the recording gets, or `nil` to show none.
    ///   - guide: The frame guide drawn on the picture.
    ///   - secondsLeft: About how long a recording can go on, or `nil` to leave it out.
    /// - Returns: The values.
    private static func lineValues(
        _ plan: VideoPlan, namesFormat: Bool, place: RecordingPlace, isRecording: Bool, keepsLensData: Bool, photo: CaptureFormat?,
        style: String?, guide: VideoSettings.FrameGuide, secondsLeft: Double?
    ) -> [String] {
        let before = [ExternalDriveText.indicator(for: place, isRecording: isRecording)].compactMap { $0 }
        let after = [
            keepsLensData ? lensDataKept : nil, photo.map(photosAre), style, FrameGuideText.lineValue(guide),
            secondsLeft.map { timeLeft($0) },
        ].compactMap { $0 }
        return before + formatValues(plan, namesFormat: namesFormat) + after
    }

    /// The format line's values for the column beside the picture of an iPhone held sideways
    /// (``SidewaysVideoColumn``; issue #425): every value of the line under ``VideoFormatStatus``, each
    /// on lines of its own, so none is left out and the format is named once, by the status.
    ///
    /// - Parameters:
    ///   - plan: What the camera is configured to record.
    ///   - place: Where the recording goes.
    ///   - isRecording: Whether it is being recorded.
    ///   - keepsLensData: Whether the file keeps the lens's correction data.
    ///   - photo: The format of a photo taken now, during the recording, or `nil` to leave it out.
    ///   - guide: The frame guide drawn on the picture.
    ///   - secondsLeft: About how long a recording can go on, or `nil` to leave it out.
    /// - Returns: The values, from the top; their words may wrap.
    static func columnValues(
        _ plan: VideoPlan, place: RecordingPlace = .device, isRecording: Bool = false, keepsLensData: Bool = false,
        photo: CaptureFormat? = nil, guide: VideoSettings.FrameGuide = .off, secondsLeft: Double? = nil
    ) -> [String] {
        SidewaysVideoColumn.values(
            lineValues(
                plan, namesFormat: false, place: place, isRecording: isRecording, keepsLensData: keepsLensData, photo: photo,
                style: nil, guide: guide, secondsLeft: secondsLeft))
    }

    /// The format with the LUT's name, and the format alone, for the bar above the picture of an iPhone
    /// held sideways, which has room for two lines only: the LUT's name gives way where both don't
    /// fit. The other values are in the column beside the picture (``columnValues(_:place:isRecording:keepsLensData:photo:guide:secondsLeft:)``;
    /// issue #425), so each shows once. VoiceOver reads the first form.
    ///
    /// Honesty: every form names the format, and with it that standard video is processed.
    ///
    /// - Parameters:
    ///   - plan: What the camera is configured to record.
    ///   - style: The name of the LUT the recording gets, or `nil` to show none.
    /// - Returns: The forms, the longest first, each one different.
    static func statusLines(_ plan: VideoPlan, style: String? = nil) -> [String] {
        let format = name(of: plan.format)
        guard let style else { return [format] }
        return [FactLine.joined([format, style]), format]
    }

    /// What a photo taken during the recording is, on the format line: "Photos RAW" or "Photos HEIF".
    ///
    /// - Parameter format: The format.
    /// - Returns: The value; its space doesn't break.
    static func photosAre(_ format: CaptureFormat) -> String {
        let name = photoFormatName(format)
        return String(localized: "Video line photos: %@", defaultValue: "Photos \(name)", bundle: .module, comment: "A value on the camera's video format line while recording: the format of a photo taken now, such as \"Photos HEIF\" (issue #22). The value is RAW or HEIF, which are names. Keep it short.")
            .replacing(" ", with: "\u{00A0}")
    }

    /// The short name of a photo's format, the same in every language.
    ///
    /// - Parameter format: The format.
    /// - Returns: "RAW", "HEIF" or "JPEG"; for a format an app adds to the package
    ///   (`AddedPhotoFormat`), the kind of its file, with "DNG" for a DNG: "RAW" is said only of
    ///   single-frame Bayer RAW.
    static func photoFormatName(_ format: CaptureFormat) -> String {
        switch format {
        case .bayerRAW: "RAW"
        case .processedFallback(.heif): "HEIF"
        case .processedFallback(.jpeg): "JPEG"
        case .added(let added):
            switch added.container {
            case .raw: "DNG"
            case .heif: "HEIF"
            case .jpeg: "JPEG"
            }
        }
    }

    /// "Lens data kept", on the format line of ProRes RAW (string VT10a).
    static var lensDataKept: String {
        String(localized: "Lens data kept", table: "Honesty", bundle: .module, comment: "A value on the camera's video format line for ProRes RAW: the file keeps the lens's correction data, which an editor may apply (issue #22, string VT10a). Keep it short. Approved by the maintainer, 2026-12-26.")
    }

    /// The time left on the format line, such as "3 hr, 10 min left", in whole minutes. Its spaces
    /// don't break, so it stays whole when the line wraps (docs/design/release-1.3.md, section 3).
    ///
    /// - Parameters:
    ///   - seconds: The seconds left (`CameraModel.recordingSecondsLeft(at:)`).
    ///   - locale: The locale the time is written for.
    /// - Returns: The time left.
    static func timeLeft(_ seconds: Double, locale: Locale = .current) -> String {
        let minutes = Int(min(seconds, 1e9) / 60)
        let text: String
        if minutes < 1 {
            text = String(localized: "Less than 1 min left", bundle: .module, comment: "Last value on the camera's video format line when the free space holds under a minute of video (issue #22). Keep it short.")
        } else {
            let time = Duration.seconds(minutes * 60).formatted(
                .units(allowed: [.hours, .minutes], width: .abbreviated).locale(locale))
            text = String(localized: "Video time left: %@", defaultValue: "\(time) left", bundle: .module, comment: "Last value on the camera's video format line: about how long a recording can go on with the free space, such as \"40 min left\" (issue #22). The value is a time, written by the system. Keep it short.")
        }
        return text.replacing(" ", with: "\u{00A0}")
    }

    /// Whether under a minute of recording is left, when the format line says "Less than 1 min
    /// left".
    ///
    /// - Parameter seconds: The seconds left (`CameraModel.recordingSecondsLeft(at:)`), or `nil`
    ///   when unknown.
    /// - Returns: `true` under 60 seconds.
    static func isLastMinute(_ seconds: Double?) -> Bool {
        seconds.map { $0 < 60 } ?? false
    }

    /// "Less than 1 minute of recording left.": what VoiceOver says once while recording, when the
    /// format line starts to say "Less than 1 min left".
    static var lastMinuteAnnouncement: String {
        String(localized: "Less than 1 minute of recording left.", bundle: .module, comment: "VoiceOver announcement on the camera while a video is being recorded, once, when the free space holds under a minute more (issue #22). The format line shows \"Less than 1 min left\" at the same time.")
    }

    /// The format line's VoiceOver hint: what a tap does.
    static var formatLineHint: Text {
        Text("Opens the video formats in Settings.", bundle: .module, comment: "VoiceOver hint of the line on the camera that says what a video is recorded in; a tap opens Settings at the list of formats (issue #22).")
    }

    // MARK: - Results

    /// The banner's title for a recording that didn't start or wasn't saved.
    ///
    /// - Parameters:
    ///   - error: What went wrong.
    ///   - hasStarted: Whether something was recorded. Storage or a drive can be full before a
    ///     recording and during one.
    /// - Returns: The title.
    static func title(for error: RecordingError, hasStarted: Bool) -> String {
        switch error {
        case .notRunning, .noFormat, .driveNotConnected, .driveAccessDenied, .startFailed,
            .storageFull where !hasStarted, .driveFull where !hasStarted:
            String(localized: "Nothing Recorded", table: "Honesty", bundle: .module, comment: "Title of the banner on the camera when a video recording didn't start (issue #22). A sentence under it says why. Honesty wording: says only that nothing was recorded. Approved by the maintainer, 2026-12-23.")
        case .storageFull, .driveFull, .recordingFailed, .metadataNotAllowed, .photosAccessDenied, .saveFailed, .savingUnavailable:
            String(localized: "Video Not Saved", table: "Honesty", bundle: .module, comment: "Title of the banner on the camera when a video was recorded but could not be saved (issue #22). A sentence under it says why. Honesty wording: says only that it was not saved. Approved by the maintainer, 2026-12-23.")
        case .driveDisconnected:
            stoppedTitle
        }
    }

    /// Why a recording didn't start or wasn't saved, and what to do where something helps.
    ///
    /// - Parameters:
    ///   - error: What went wrong.
    ///   - hasStarted: Whether something was recorded: full storage ends a recording differently
    ///     from how it keeps one from starting.
    /// - Returns: One or two sentences.
    static func sentence(for error: RecordingError, hasStarted: Bool = false) -> String {
        switch error {
        case .notRunning: CaptureMessages.sentence(for: .notRunning)
        case .startFailed: CaptureMessages.sentence(for: .captureFailed)
        case .noFormat:
            String(localized: "This lens can't record video.", table: "Honesty", bundle: .module, comment: "Sentence under \"Nothing Recorded\": the lens in use has no video format the app offers (issue #22). Approved by the maintainer, 2026-12-23.")
        case .driveNotConnected:
            String(localized: "Drive not connected. Connect it, or choose This iPhone in Save To.", table: "Honesty", bundle: .module, comment: "Sentence under \"Nothing Recorded\", and in Settings under the chosen drive: the external drive chosen for videos isn't connected (issue #251, string VT30). This iPhone is a choice, and Save To a setting: use their translations. Has an iPad variation, with This iPad. Approved by the maintainer, 2026-12-23, and the setting's new name, 2026-12-28.")
        case .driveAccessDenied: ExternalDriveText.accessDenied
        case .driveFull:
            String(localized: "The drive is full. Free up space on it, or choose This iPhone in Save To.", table: "Honesty", bundle: .module, comment: "Sentence under \"Video Not Saved\": the external drive has no room for a video (issue #251). This iPhone is a choice, and Save To a setting: use their translations. Has an iPad variation, with This iPad. Approved by the maintainer, 2026-12-23, and the setting's new name, 2026-12-28.")
        case .driveDisconnected:
            String(localized: "The drive was removed. The video may be on it, but it wasn't checked, named or signed. Connect the drive again, or choose This iPhone in Save To.", table: "Honesty", bundle: .module, comment: "Sentence under \"Recording Stopped\": the external drive was disconnected during a recording or before the video was finished, so the app can't say whether the file on it is complete (issue #251, string VT23). This iPhone is a choice, and Save To a setting: use their translations. Has an iPad variation, with This iPad. Honesty wording: never say that the video is saved. Approved by the maintainer, 2026-12-23, and the setting's new name, 2026-12-28.")
        case .storageFull where hasStarted:
            String(localized: "Storage filled up while recording, and the video can't be played. Free up space to record.", table: "Honesty", bundle: .module, comment: "Sentence under \"Video Not Saved\": the device's storage became full during a recording, and the camera left no file that can be played (issue #22). Honesty wording: says only that the video can't be played and wasn't saved. Approved by the maintainer, 2026-12-23.")
        case .storageFull:
            String(localized: "Storage is full. Free up space to record.", table: "Honesty", bundle: .module, comment: "Sentence under \"Nothing Recorded\": the device has no room for a video (issue #22). Approved by the maintainer, 2026-12-23.")
        case .recordingFailed:
            String(localized: "The camera stopped and left no video that can be played.", table: "Honesty", bundle: .module, comment: "Sentence under \"Video Not Saved\": the camera reported an error and the file can't be played (issue #22). Approved by the maintainer, 2026-12-23.")
        case .metadataNotAllowed:
            String(localized: "Photivra Nope Camera couldn't confirm that the video holds only the details you chose.", table: "Honesty", bundle: .module, comment: "Sentence under \"Video Not Saved\": the finished video held a detail that is not on the privacy list, or couldn't be checked, so the app saved nothing (issue #22). Honesty and privacy wording. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Approved by the maintainer, 2026-12-23.")
        case .photosAccessDenied:
            String(localized: "Photivra Nope Camera isn't allowed to add videos to Photos. You can allow it in the Settings app.", table: "Honesty", bundle: .module, comment: "Sentence under \"Video Not Saved\": the person hasn't allowed the app to add to their photo library (issue #22). Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Approved by the maintainer, 2026-12-23.")
        case .saveFailed:
            String(localized: "Photos couldn't add it.", table: "Honesty", bundle: .module, comment: "Sentence under \"Video Not Saved\": the photo library reported an error while adding the video (issue #22). Photos is the name of the iOS app. Approved by the maintainer, 2026-12-23.")
        case .savingUnavailable:
            String(localized: "This version of the app can't save videos.", table: "Honesty", bundle: .module, comment: "Sentence under \"Video Not Saved\": this build of the app has no way to save videos, for example a preview (issue #22). Approved by the maintainer, 2026-12-23.")
        }
    }

    /// Why a saved recording ended, when the person didn't end it (strings VT19 to VT23).
    ///
    /// - Parameters:
    ///   - end: Why it ended.
    ///   - place: Where it was saved.
    ///   - pauseLimit: How long a recording may stay paused.
    /// - Returns: The sentences under "Recording Stopped", or `nil` when the person stopped it.
    static func sentence(
        for end: RecordingEnd, savedTo place: SavedRecordingPlace = .photos,
        pauseLimit: Duration
    ) -> String? {
        switch end {
        case .person: nil
        case .pausedTooLong:
            String(localized: "It was paused for \(pauseLimit.formatted(.units(allowed: [.minutes, .seconds], width: .wide))). What was recorded is saved.", table: "Honesty", bundle: .module, comment: "Sentence under \"Recording Stopped\": the person paused the recording and didn't go on, so the app ended it (issue #22). The placeholder is a length of time written by the system, such as \"5 minutes\". Approved by the maintainer, 2026-12-28.")
        case .storageFull where place.drive != nil:
            String(localized: "The drive is full. What was recorded is saved. Free up space on it to record again.", table: "Honesty", bundle: .module, comment: "Sentence under \"Recording Stopped\": the external drive ran out of room during the recording (issue #251). Approved by the maintainer, 2026-12-23.")
        case .leftForeground:
            String(localized: "You left the camera. What was recorded is saved.", table: "Honesty", bundle: .module, comment: "Sentence under \"Recording Stopped\": the app left the foreground, and nothing records in the background (issue #22, string VT22). Approved by the maintainer, 2026-12-23.")
        case .interrupted:
            String(localized: "Something else used the camera. What was recorded is saved.", table: "Honesty", bundle: .module, comment: "Sentence under \"Recording Stopped\": iOS paused the camera, for example for a call or another app (issue #22, string VT22). Approved by the maintainer, 2026-12-23.")
        case .tooHot:
            String(localized: "The device is too hot. What was recorded is saved. Let it cool before you record again.", table: "Honesty", bundle: .module, comment: "Sentence under \"Recording Stopped\": the iPhone or iPad became too hot (issue #22, string VT21). Approved by the maintainer, 2026-12-23.")
        case .storageFull:
            String(localized: "Storage is full. What was recorded is saved. Free up space to record again.", table: "Honesty", bundle: .module, comment: "Sentence under \"Recording Stopped\": the device ran out of room during the recording (issue #22, string VT19). Approved by the maintainer, 2026-12-23.")
        case .driveDisconnected:
            String(localized: "The drive was removed. What was recorded is on the drive.", table: "Honesty", bundle: .module, comment: "Sentence under \"Recording Stopped\": the external drive the video was recorded to was disconnected (issue #22, string VT23). Approved by the maintainer, 2026-12-23.")
        case .cameraStopped:
            String(localized: "The camera stopped by itself. What was recorded is saved.", table: "Honesty", bundle: .module, comment: "Sentence under \"Recording Stopped\": the camera ended the recording without being asked to (issue #22). Approved by the maintainer, 2026-12-23.")
        }
    }

    /// Why a saved video doesn't have the LUT the person chose, or `nil` when it has it or none was
    /// chosen.
    ///
    /// - Parameter style: What became of the LUT.
    /// - Returns: Whole sentences.
    static func notStyled(_ style: RecordingStyle) -> String? {
        switch style {
        case .off, .applied: nil
        case .failed: String(localized: "The video was saved without the LUT, because it couldn't be applied.", table: "Honesty", bundle: .module, comment: "Shown after a video was saved without the LUT the person chose, because the file with the LUT could not be made or saved (issue #362). A LUT is the person's own .cube color look. Honesty wording: never imply the video has the LUT. Approved by the maintainer, 2026-12-24.")
        }
    }

    /// How many frames are missing from a saved video, or `nil` when none were found missing and when the
    /// app couldn't tell, which it never calls none.
    ///
    /// - Parameter recording: The recording.
    /// - Returns: One sentence.
    static func droppedFrames(_ recording: SavedRecording) -> String? {
        guard let count = recording.droppedFrames, count > 0 else { return nil }
        return String(localized: "\(count) frames are missing from this video.", table: "Honesty", bundle: .module, comment: "Shown after a video was saved whose file has gaps where frames are missing, under \"Video Saved With Dropped Frames\" (issue #22, string VT101). The number is a count of frames. When two videos were saved, with and without the LUT, it is the higher count. Approved by the maintainer, 2026-12-27.")
    }

    /// That the unmodified video beside the one with the LUT isn't signed although that one is, or
    /// `nil`: when neither is, ``notSigned(_:)`` says it for both.
    ///
    /// - Parameter recording: The recording.
    /// - Returns: One sentence.
    static func unmodifiedNotSigned(_ recording: SavedRecording) -> String? {
        guard case .saved(let signature) = recording.unmodified, signature.isMissing, !recording.signature.isMissing
        else { return nil }
        return String(localized: "The unmodified video isn't signed.", table: "Honesty", bundle: .module, comment: "Shown after two videos were saved, one with the person's LUT and one without, and the one without couldn't be signed although signing is on (issue #362). Honesty wording: never imply it is signed. Approved by the maintainer, 2026-12-24.")
    }

    /// That the video with the LUT is saved and the unmodified one isn't.
    static var unmodifiedNotSaved: String {
        String(localized: "The video with the LUT is saved. The unmodified video couldn't be saved.", table: "Honesty", bundle: .module, comment: "Shown after a video was saved with the person's LUT while Also Save Unmodified is on, and the second video, without the LUT, couldn't be saved (issue #362). Approved by the maintainer, 2026-12-24.")
    }

    /// Why a video was saved unsigned although signing is on, and what to do where something helps
    /// (string VT26, V40).
    ///
    /// - Parameter signature: Whether it is signed.
    /// - Returns: One or two sentences, or `nil` when no signature is missing.
    static func notSigned(_ signature: RecordingSignature) -> String? {
        switch signature {
        case .off, .signed: nil
        case .noRoom:
            String(localized: "The video isn't signed: there was no room for the signed copy. Free up space to sign the next one.", table: "Honesty", bundle: .module, comment: "Shown after a video was saved without a Content Credentials signature although signing is on: signing writes a second copy of the video, and the device's storage had no room for it (issue #22, string VT26). Honesty wording: never imply the video is signed. Approved by the maintainer, 2026-12-23.")
        case .failed:
            String(localized: "The video isn't signed: the signature couldn't be created.", table: "Honesty", bundle: .module, comment: "Shown after a video was saved without a Content Credentials signature although signing is on (issue #22, string VT26). Honesty wording: never imply the video is signed. Approved by the maintainer, 2026-12-23.")
        }
    }

    /// What VoiceOver says when a recording is being saved and when it is saved. A result with a
    /// banner is announced by the banner.
    ///
    /// - Parameter state: The recording.
    /// - Returns: The announcement, or `nil` for none.
    static func announcement(for state: RecordingState) -> String? {
        switch state {
        case .saving: saving
        case .saved(let recording): RecordingNotice(state) == nil ? saved(recording) : nil
        case .idle, .starting, .recording, .paused, .stopping, .failed: nil
        }
    }

    /// "The video has no timecode: it couldn't be added.": a video saved without the timecode it
    /// should have.
    static var noTimecode: String {
        String(localized: "The video has no timecode: it couldn't be added.", table: "Honesty", bundle: .module, comment: "Shown after a video was saved without its timecode, for example because there was no room for the copy that adds it (issue #22). The video itself is complete. Approved by the maintainer, 2026-12-23.")
    }

    /// Announced when a video is saved and nothing needs a banner: that it is in Photos, or on which
    /// drive (string VT31).
    ///
    /// - Parameter recording: What was saved.
    /// - Returns: The announcement.
    static func saved(_ recording: SavedRecording) -> String {
        guard case .drive(let drive, _, _) = recording.place else { return saved(recording.signature) }
        return ExternalDriveText.saved(to: drive, isSigned: recording.signature == .signed)
    }

    /// "Recording Stopped", over why.
    static var stoppedTitle: String {
        String(localized: "Recording Stopped", table: "Honesty", bundle: .module, comment: "Title of the banner on the camera when a video recording ended without the person stopping it (issue #22). Sentences under it say why and what became of the recording. Approved by the maintainer, 2026-12-23.")
    }

    /// Said of an automatic time-lapse saved with every frame, because the evenly spaced copy
    /// couldn't be made.
    static var unevenTimeLapse: String {
        String(localized: "The time-lapse isn't evenly spaced: its beginning plays slower than its end. The copy that evens it out couldn't be made.", table: "Honesty", bundle: .module, comment: "Shown after a time-lapse with the Automatic interval was saved with all its frames, for example because there was no room for the evenly spaced copy (issue #22). Approved by the maintainer, 2026-12-23.")
    }

    /// Announced when a video is saved to Photos and nothing needs a banner (strings VT24 and VT25).
    ///
    /// - Parameter signature: Whether it is signed.
    /// - Returns: The announcement.
    static func saved(_ signature: RecordingSignature) -> String {
        switch signature {
        case .signed:
            String(localized: "Video saved and signed.", table: "Honesty", bundle: .module, comment: "Announced by VoiceOver when a video was added to Photos with a Content Credentials signature (issue #22, string VT25). Honesty wording: says only that it was saved and signed. Approved by the maintainer, 2026-12-23.")
        case .off, .failed, .noRoom:
            String(localized: "Video saved.", table: "Honesty", bundle: .module, comment: "Announced by VoiceOver when a video was added to Photos (issue #22, string VT24). Approved by the maintainer, 2026-12-23.")
        }
    }
}

/// The banner a finished recording needs, or none: for a failure, a recording the person didn't
/// stop, a missing signature, which is always stated (issue #1), dropped frames, a missing timecode, a
/// time-lapse that isn't evenly spaced, and a file on a drive without the name the person chose.
struct RecordingNotice: Equatable {
    /// How serious it is.
    let severity: NoticeSeverity

    /// What happened.
    let title: String

    /// Why, and what to do.
    let sentence: String

    /// Whether VoiceOver announces the banner when it arrives.
    let announces: Bool

    /// Works out the notice.
    ///
    /// - Parameters:
    ///   - state: The recording.
    ///   - goodTake: The mark of a good take, or `nil` where none is offered.
    ///   - suffix: What a marked file's name ends with.
    ///   - pauseLimit: How long a recording may stay paused (`TimingOptions.recordingPauseLimit`), which
    ///     the notice of one that was paused too long says.
    /// - Returns: `nil` while there is nothing to say.
    init?(_ state: RecordingState, goodTake: GoodTakeMark? = nil, suffix: String = "", pauseLimit: Duration = .zero) {
        switch state {
        case .failed(let error, let end):
            severity = .failure
            title = VideoText.title(for: error, hasStarted: end != nil)
            sentence = VideoText.sentence(for: error, hasStarted: end != nil)
            announces = true
        case .saved(let recording):
            let end = VideoText.sentence(for: recording.end, savedTo: recording.place, pauseLimit: pauseLimit)
            // Each with the title it has alone, the most important first.
            var problems: [(title: String, sentence: String)] = []
            if let unsigned = VideoText.notSigned(recording.signature) ?? VideoText.unmodifiedNotSigned(recording) {
                problems.append((
                    String(localized: "Video Saved, Not Signed", table: "Honesty", bundle: .module, comment: "Title of the banner on the camera when a video was saved without the Content Credentials signature the person asked for (issue #22, string VT26). Honesty wording: never imply the video is signed. Approved by the maintainer, 2026-12-23."), unsigned))
            }
            if let sentence = VideoText.notStyled(recording.style) {
                problems.append((String(localized: "Video Saved Without the LUT", table: "Honesty", bundle: .module, comment: "Title of the banner on the camera when a video was saved without the LUT the person chose (issue #362). A sentence under it says why. Approved by the maintainer, 2026-12-24."), sentence))
            }
            if recording.unmodified == .failed {
                problems.append((String(localized: "Unmodified Video Not Saved", table: "Honesty", bundle: .module, comment: "Title of the banner on the camera when the video with the LUT was saved but the unmodified one of Also Save Unmodified was not (issue #362). A sentence under it says so. Approved by the maintainer, 2026-12-24."), VideoText.unmodifiedNotSaved))
            }
            if let sentence = VideoText.droppedFrames(recording) {
                problems.append((String(localized: "Video Saved With Dropped Frames", table: "Honesty", bundle: .module, comment: "Title of the banner on the camera when a video was saved and the times in its file show that frames are missing (issue #22, string VT100). A sentence under it says how many. Honesty wording: only shown when the app found gaps, and never says that nothing is missing. Approved by the maintainer, 2026-12-27."), sentence))
            }
            if recording.isUnevenlySpaced {
                problems.append((
                    String(localized: "Time-lapse Saved Unevenly Spaced", table: "Honesty", bundle: .module, comment: "Title of the banner on the camera when a time-lapse with the Automatic interval was saved with all its frames, not evenly spaced (issue #22). A sentence under it says why. Approved by the maintainer, 2026-12-23."), VideoText.unevenTimeLapse))
            }
            if recording.isMissingTimecode {
                problems.append((
                    String(localized: "Video Saved Without Timecode", table: "Honesty", bundle: .module, comment: "Title of the banner on the camera when a video was saved but its timecode couldn't be added (issue #22). A sentence under it says so. Approved by the maintainer, 2026-12-23."), VideoText.noTimecode))
            }
            if let sentence = ExternalDriveText.otherName(recording.place) {
                problems.append((ExternalDriveText.otherNameTitle, sentence))
            }
            let mark = goodTake.map { ExternalDriveText.words(for: $0, suffix: suffix) }
            let result = end == nil ? problems.first?.title : VideoText.stoppedTitle
            // Nothing needs saying, unless the video can be marked as a good take.
            guard let title = mark?.title ?? result ?? mark.map({ _ in ExternalDriveText.savedTitle }) else { return nil }
            self.title = title
            severity = result == nil && goodTake?.isRefused != true ? .information : .warning
            // Whole sentences, each complete on its own: what became of a mark first, an offer last.
            var sentences = [end].compactMap(\.self) + problems.map(\.sentence)
            if let mark { sentences.insert(mark.sentence, at: mark.title == nil ? sentences.endIndex : 0) }
            sentence = sentences.joined(separator: " ")
            // A video saved with nothing to say of it is announced without the banner
            // (``VideoText/announcement(for:)``), and the press of the button needs no words.
            announces = goodTake != .marking && (mark?.title ?? result) != nil
        case .idle, .starting, .recording, .paused, .stopping, .saving:
            return nil
        }
    }
}

extension GoodTakeMark {
    /// Whether the video couldn't be marked.
    fileprivate var isRefused: Bool {
        switch self {
        case .driveNotConnected, .failed: true
        case .offered, .marking, .marked: false
        }
    }
}
