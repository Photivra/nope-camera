import Foundation
import NopeCore

/// What the watch says for a status or a result: the words, an SF Symbol, and whether it is a
/// verified fact (teal) or a warning (amber). Every status has words and a symbol, never color
/// alone (AGENTS.md, "Vision settings").
struct StatusLine: Equatable {
    /// How the message is marked.
    enum Tone: Equatable {
        /// Plain information.
        case plain
        /// A verified fact, such as "Saved and signed": teal.
        case verified
        /// A warning, such as an unsigned photo or a camera that isn't available: amber.
        case warning
    }

    /// The words, localized.
    let text: String

    /// The SF Symbol shown before the words.
    let symbol: String

    /// How the message is marked.
    let tone: Tone
}

/// The localized words of the watch app (docs/design/release-1.1.md, 26.3 and 26.7; strings 152
/// to 168 and 250 to 254 of its sections 38 and 39). The watch says "the app" for Photivra Nope
/// Camera: it is the app's remote, and the sentences have to fit a 40 mm screen.
enum WatchText {
    // MARK: The status line and the instruction

    /// The status line for what the watch shows: the current state and nothing else (26.2).
    ///
    /// - Parameter display: What the watch shows.
    /// - Returns: The line.
    static func status(for display: WatchRemote.Display) -> StatusLine {
        switch display {
        case .connecting:
            StatusLine(
                text: String(localized: "Connecting…", comment: "Watch status while the watch app reaches the app on the phone."),
                symbol: "iphone.radiowaves.left.and.right", tone: .plain)
        case .phoneNotReachable, .phoneNotReachableDuringBurst:
            warning(String(localized: "Can't reach your phone", comment: "Watch warning: the paired phone can't be reached, for example because it is locked or the app is closed."))
        case .ready:
            StatusLine(
                text: String(localized: "Camera ready", comment: "Watch status: the phone's camera can take a photo."),
                symbol: "camera", tone: .plain)
        case .burstReady:
            StatusLine(
                text: String(localized: "Burst ready", comment: "Watch status: the phone's camera is in Burst and Start Burst can be used."),
                symbol: "camera", tone: .plain)
        case .countingDown(let seconds):
            StatusLine(text: countdown(seconds), symbol: "timer", tone: .plain)
        case .countingDownToBurst(let seconds):
            StatusLine(text: burstCountdown(seconds), symbol: "timer", tone: .plain)
        case .burstRunning:
            StatusLine(
                text: String(localized: "Burst", comment: "Watch status while a burst runs on the phone. The phone's count of photos is shown under it."),
                symbol: "record.circle", tone: .plain)
        case .burstSaving(let count):
            StatusLine(
                text: String(localized: "Saving \(count) photos…", comment: "Watch status after a burst stopped, while the phone saves its photos. The number is the phone's count of the burst's photos. Approved by the maintainer, 2026-12-31."),
                symbol: "hourglass", tone: .plain)
        case .videoReady(let video): videoReady(video)
        case .countingDownToRecording(let seconds):
            StatusLine(text: recordingCountdown(seconds), symbol: "timer", tone: .plain)
        case .startingRecording:
            StatusLine(
                text: String(localized: "Starting…", comment: "Watch status between Start Recording and the start of the recording on the phone, a moment."),
                symbol: "hourglass", tone: .plain)
        case .recording(let recording):
            StatusLine(
                text: recording.isPaused ? paused : rec, symbol: recording.isPaused ? "pause.circle" : "record.circle", tone: .plain)
        case .savingVideo:
            StatusLine(
                text: String(localized: "Saving video…", comment: "Watch status after a recording stopped, while the phone checks and saves the video (string VT71)."),
                symbol: "hourglass", tone: .plain)
        case .waiting:
            StatusLine(
                text: String(localized: "Taking photo…", comment: "Watch status: the phone is taking or saving a photo."),
                symbol: "hourglass", tone: .plain)
        case .unavailable(let problem):
            warning(text(for: problem))
        case .otherVersion:
            warning(String(localized: "Update the app on your phone and watch", comment: "Watch warning: the phone and watch apps are different versions, so they can't work together until both are updated."))
        }
    }

    /// The status line while the camera is ready in Video (docs/design/release-1.3-ux.md, section 9).
    ///
    /// - Parameter video: What the next recording is.
    /// - Returns: The line.
    private static func videoReady(_ video: WatchVideoReady) -> StatusLine {
        if video.isTimeLapse {
            return StatusLine(
                text: String(localized: "Camera ready · Time-lapse", comment: "Watch status: the phone's camera is in Video with Time-lapse on and can start recording."),
                symbol: "timelapse", tone: .plain)
        }
        return StatusLine(
            text: video.recordsSound
                ? String(localized: "Camera ready · Video", comment: "Watch status: the phone's camera is in Video and can start recording.")
                : String(localized: "Camera ready · Video, no sound", comment: "Watch status: the phone's camera is in Video and can start recording; the video will have no sound, because Sound is off or the app may not use the microphone."),
            symbol: "video", tone: .plain)
    }

    /// The warning after a recording that ended on an error (string VT36), until it was seen.
    static var recordingStopped: StatusLine {
        warning(words(for: .recordingStopped))
    }

    /// "REC" (string VT34), on the red screen while the phone records.
    static var rec: String {
        String(localized: "REC", comment: "Watch, large on the red screen while the phone records a video: the usual short mark for recording on cameras (string VT34). Keep it very short.")
    }

    /// "PAUSED", in place of "REC" while the recording is paused.
    static var paused: String {
        String(localized: "PAUSED", comment: "Watch, large in place of REC while a video recording on the phone is paused. In capitals like REC. Keep it very short. Approved by the maintainer, 2026-12-28.")
    }

    /// "Drive", under the time of a recording that is written to an external drive.
    static var drive: String {
        String(localized: "Drive", comment: "Watch, under the time while the phone records a video to an external drive.")
    }

    /// The red screen as VoiceOver reads it, "Recording, 12 minutes, 4 seconds", then "Drive".
    ///
    /// - Parameters:
    ///   - elapsed: How long the phone has recorded.
    ///   - isOnDrive: Whether it records to an external drive.
    ///   - isPaused: Whether the recording is paused.
    /// - Returns: The words.
    static func spokenRecording(_ elapsed: Duration, isOnDrive: Bool, isPaused: Bool) -> String {
        let time = elapsed.formatted(.units(allowed: [.hours, .minutes, .seconds], width: .wide))
        if isPaused {
            return isOnDrive
                ? String(localized: "Recording to a drive paused, \(time)", comment: "VoiceOver on the watch while a video recording to an external drive is paused on the phone. The placeholder is the time recorded so far, such as \"12 minutes, 4 seconds\". Approved by the maintainer, 2026-12-28.")
                : String(localized: "Recording paused, \(time)", comment: "VoiceOver on the watch while a video recording is paused on the phone. The placeholder is the time recorded so far, such as \"12 minutes, 4 seconds\". Approved by the maintainer, 2026-12-28.")
        }
        return isOnDrive
            ? String(localized: "Recording to a drive, \(time)", comment: "VoiceOver on the watch while the phone records a video to an external drive. The placeholder is the elapsed time, such as \"12 minutes, 4 seconds\".")
            : String(localized: "Recording, \(time)", comment: "VoiceOver on the watch while the phone records a video. The placeholder is the elapsed time, such as \"12 minutes, 4 seconds\".")
    }

    /// The elapsed time on the red screen, such as "0:12:04".
    ///
    /// - Parameter elapsed: How long the phone has recorded.
    /// - Returns: Hours, minutes and seconds.
    static func recordingTime(_ elapsed: Duration) -> String {
        elapsed.formatted(.time(pattern: .hourMinuteSecond))
    }

    /// The elapsed time with the wrist down, in whole minutes, such as "12 min": the seconds aren't
    /// updated then.
    ///
    /// - Parameter elapsed: How long the phone has recorded.
    /// - Returns: The minutes.
    static func recordingMinutes(_ elapsed: Duration) -> String {
        Duration.seconds(elapsed.components.seconds / 60 * 60)
            .formatted(.units(allowed: [.minutes], width: .abbreviated))
    }

    /// The count of a running burst under the status line, such as "12 photos": the phone's count.
    ///
    /// - Parameter count: The photos the phone has taken.
    /// - Returns: The words.
    static func burstCount(_ count: Int) -> String {
        String(localized: "\(count) photos", comment: "Watch, under the status line while a burst runs: the phone's count of photos taken so far. Approved by the maintainer, 2026-12-31.")
    }

    /// The instruction under the main button for a state that needs one, or `nil` (26.3). It is
    /// also the button's VoiceOver hint.
    ///
    /// - Parameters:
    ///   - display: What the watch shows.
    ///   - delay: The watch's delay.
    /// - Returns: The instruction, or `nil`.
    static func instruction(for display: WatchRemote.Display, delay: WatchDelay) -> String? {
        switch display {
        case .phoneNotReachable:
            String(localized: "Unlock it and open the app.", comment: "Watch instruction under the button when the phone can't be reached: unlock the phone and open the app there.")
        case .phoneNotReachableDuringBurst:
            String(localized: "The burst ends on your phone if the watch stays out of reach.", comment: "Watch instruction when the phone can't be reached during a burst the watch started: the phone ends the burst after a short wait. Gives no number of seconds on purpose. Approved by the maintainer, 2026-12-31.")
        case .unavailable(let problem):
            instruction(for: problem)
        case .burstReady where delay != .none:
            String(localized: "Burst after \(spokenDuration(delay.seconds)). Tap Stop to end.", comment: "Watch instruction in Burst with a delay set: the burst starts after the delay, such as \"10 seconds\", and runs until Stop.")
        case .connecting, .ready, .burstReady, .countingDown, .countingDownToBurst, .burstRunning, .burstSaving, .waiting,
            .videoReady, .countingDownToRecording, .startingRecording, .recording, .savingVideo, .otherVersion:
            nil
        }
    }

    /// The status words for a camera problem.
    ///
    /// - Parameter problem: The reason.
    /// - Returns: The words.
    static func text(for problem: WatchCameraProblem) -> String {
        switch problem {
        case .needsPermission:
            String(localized: "Camera access needed", comment: "Watch warning: the app on the phone hasn't asked for camera access yet.")
        case .permissionDenied:
            String(localized: "Camera access is off", comment: "Watch warning: camera access for the app is declined on the phone.")
        case .noCamera:
            String(localized: "No camera to use", comment: "Watch warning: the phone has no camera the app can use.")
        case .notRunning:
            String(localized: "Camera not available", comment: "Watch warning: the camera isn't running on the phone, for example because the app isn't open there.")
        }
    }

    /// The instruction for a camera problem.
    ///
    /// - Parameter problem: The reason.
    /// - Returns: The words.
    static func instruction(for problem: WatchCameraProblem) -> String {
        switch problem {
        case .needsPermission:
            String(localized: "Open the app on your phone to allow it.", comment: "Watch instruction: open the app on the phone to allow camera access.")
        case .permissionDenied:
            String(localized: "Turn it on in your phone's Settings app.", comment: "Watch instruction: camera access can be turned on in the phone's Settings app, the system app.")
        case .noCamera:
            String(localized: "Your phone has no camera the app can use.", comment: "Watch instruction under \"No camera to use\".")
        case .notRunning:
            String(localized: "Open the app on your phone.", comment: "Watch instruction: open the app on the phone so its camera runs.")
        }
    }

    // MARK: The main button

    /// The main button's label.
    ///
    /// - Parameter action: What the button does.
    /// - Returns: The words.
    static func label(for action: WatchRemote.MainAction) -> String {
        switch action {
        case .takePhoto: String(localized: "Take Photo", comment: "Watch button that takes a photo with the phone's camera.")
        case .startBurst: String(localized: "Start Burst", comment: "Watch button in Burst that starts a burst on the phone, which runs until Stop.")
        case .stopBurst: String(localized: "Stop", comment: "Watch button that stops the burst running on the phone. VoiceOver reads it as \"Stop Burst\".")
        case .startRecording: String(localized: "Start Recording", comment: "Watch button in Video that starts recording a video on the phone, which runs until Stop (string VT76).")
        case .startTimeLapse: String(localized: "Start Time-lapse", comment: "Watch button in Video with Time-lapse on: starts recording a time-lapse on the phone, which runs until Stop (string VT78).")
        case .stopRecording: String(localized: "Stop recording: Stop", defaultValue: "Stop", comment: "Watch button that stops the video recording on the phone (string VT77). VoiceOver reads it as \"Stop Recording\".")
        case .cancelTimer: String(localized: "Cancel Timer", comment: "Watch button that stops the phone's self-timer countdown, so no photo is taken and no video is recorded.")
        }
    }

    /// The main button's VoiceOver name, where it says more than the label: "Stop Burst" and "Stop
    /// Recording".
    ///
    /// - Parameter action: What the button does.
    /// - Returns: The words.
    static func spokenLabel(for action: WatchRemote.MainAction) -> String {
        switch action {
        case .stopBurst:
            String(localized: "Stop Burst", comment: "VoiceOver name of the watch's Stop button while a burst runs on the phone.")
        case .stopRecording:
            String(localized: "Stop Recording", comment: "VoiceOver name of the watch's Stop button while the phone records a video.")
        case .takePhoto, .startBurst, .startRecording, .startTimeLapse, .cancelTimer: label(for: action)
        }
    }

    /// The main button's SF Symbol.
    ///
    /// - Parameter action: What the button does.
    /// - Returns: The symbol's name.
    static func symbol(for action: WatchRemote.MainAction) -> String {
        switch action {
        case .takePhoto, .startBurst: "camera.circle.fill"
        case .stopBurst, .stopRecording: "stop.fill"
        case .startRecording: "record.circle"
        case .startTimeLapse: "timelapse"
        case .cancelTimer: "xmark.circle.fill"
        }
    }

    // MARK: Countdowns, durations and Delay

    /// The countdown, for example "Photo in 3 seconds", with the seconds in the system's unit
    /// format.
    ///
    /// - Parameter seconds: The seconds left.
    /// - Returns: The words.
    static func countdown(_ seconds: Int) -> String {
        String(localized: "Photo in \(spokenDuration(seconds))", comment: "Watch status while the phone's self-timer counts down. The placeholder is a duration such as \"3 seconds\".")
    }

    /// The countdown before a burst the watch started, "Burst in 7 seconds".
    ///
    /// - Parameter seconds: The seconds left.
    /// - Returns: The words.
    static func burstCountdown(_ seconds: Int) -> String {
        String(localized: "Burst in \(spokenDuration(seconds))", comment: "Watch status while the phone's self-timer counts down before a burst. The placeholder is a duration such as \"7 seconds\".")
    }

    /// The countdown before a recording the watch started, "Recording in 3 seconds".
    ///
    /// - Parameter seconds: The seconds left.
    /// - Returns: The words.
    static func recordingCountdown(_ seconds: Int) -> String {
        String(localized: "Recording in \(spokenDuration(seconds))", comment: "Watch status while the phone's self-timer counts down before a video recording. The placeholder is a duration such as \"3 seconds\".")
    }

    /// A number of seconds in words, such as "3 seconds", from the system's formatter.
    ///
    /// - Parameter seconds: The seconds.
    /// - Returns: The words.
    static func spokenDuration(_ seconds: Int) -> String {
        Duration.seconds(seconds).formatted(.units(allowed: [.seconds], width: .wide))
    }

    /// The name of a delay in the Delay list: "Off", or a duration such as "3 seconds".
    ///
    /// - Parameter delay: The delay.
    /// - Returns: The words.
    static func name(of delay: WatchDelay) -> String {
        guard delay != .none else { return off }
        return spokenDuration(delay.seconds)
    }

    /// The delay's short value in the bottom bar: "Off", or "3s".
    ///
    /// - Parameter delay: The delay.
    /// - Returns: The words.
    static func shortName(of delay: WatchDelay) -> String {
        guard delay != .none else { return off }
        return Duration.seconds(delay.seconds).formatted(.units(allowed: [.seconds], width: .narrow))
    }

    /// "Off": no delay.
    static var off: String {
        String(localized: "Off", comment: "Watch Delay: no delay before the photo.")
    }

    /// "Delay": the control that sets how long the phone waits before the photo or burst.
    static var delay: String {
        String(localized: "Delay", comment: "Watch control: how long the phone waits before taking the photo or starting the burst.")
    }

    // MARK: The last result

    /// The words of a result.
    ///
    /// - Parameter result: How it ended.
    /// - Returns: The words.
    static func words(for result: WatchResult) -> String {
        switch result {
        case .saved(let isSigned): saved(isSigned: isSigned)
        case .savedVideo(let summary) where summary.missesFrames:
            String(localized: "Video saved, frames missing", comment: "Watch result: a video was saved by the phone, and frames are missing from it because the phone couldn't keep up (issue #22, string VT104). Only shown when frames were found missing. Approved by the maintainer, 2026-12-27.")
        case .savedVideo(let summary): saved(isSigned: summary.isSigned)
        case .recordingStopped:
            String(localized: "Recording stopped. Check your iPhone.", comment: "Watch warning: a video recording on the phone ended on an error, for example because the drive was disconnected or the storage is full; the phone says what happened (string VT36). iPhone is Apple's name. Must not say whether a video was saved.")
        case .notRecorded:
            String(localized: "Nothing recorded.", comment: "Watch result: the phone could not start recording a video; the phone shows why. Approved by the maintainer, 2026-12-31.")
        case .recordingCancelled:
            String(localized: "Timer canceled. Nothing recorded.", comment: "Watch result: the self-timer was canceled, so no video was recorded.")
        case .savedSeveral(allSigned: true):
            photosSavedAndSigned
        case .savedSeveral(allSigned: false):
            photosSavedNotAllSigned
        case .savedBurst(let summary):
            summary.allSigned ? photosSavedAndSigned : photosSavedNotAllSigned
        case .savedSome(let saved, let total):
            String(localized: "\(saved) of \(total) photos saved.", comment: "Watch result (string 515): a bracket, burst or focus bracket saved some of its photos and then failed. The first number is the photos saved, the second the photos planned; the plural follows the photos planned. Never implies the others were lost. Must not claim more than the English.")
        case .notSaved:
            String(localized: "Not saved. Your phone shows why.", comment: "Watch result: the photo wasn't saved; the reason is on the phone's screen.")
        case .notConfirmed:
            String(localized: "Can't confirm the photo. Check your phone.", comment: "Watch result: the phone stopped waiting for the photo before it was taken and saved, so the watch can't say whether it was saved; the phone shows it. Approved by the maintainer, 2026-12-31.")
        case .cancelled:
            String(localized: "Timer canceled. No photo taken.", comment: "Watch result: the self-timer was canceled, so no photo was taken.")
        case .busy:
            String(localized: "The camera was busy. No photo taken.", comment: "Watch result: the phone was already taking a photo, counting down or in a burst, or was no longer in Burst, so nothing was taken.")
        case .notTaken, .notInBurst:
            String(localized: "No photo taken.", comment: "Watch result: nothing was taken because the phone's camera wasn't available, or was no longer in Burst when a burst was asked for; the status line says how the camera is now.")
        case .notUnderstood:
            status(for: .otherVersion).text
        }
    }

    /// "Saved and signed" or "Saved, not signed": one photo, or a video.
    ///
    /// - Parameter isSigned: Whether it is signed.
    /// - Returns: The words.
    private static func saved(isSigned: Bool) -> String {
        isSigned
            ? String(localized: "Saved and signed", comment: "Watch result: the photo or video was saved by the phone and signed with Content Credentials.")
            : String(localized: "Saved, not signed", comment: "Watch result: the photo or video was saved by the phone but isn't signed with Content Credentials.")
    }

    /// Whether a result is about a video, which is then named "Video" instead of "Last photo".
    ///
    /// - Parameter result: The result.
    /// - Returns: `true` for a recording's result.
    static func isVideo(_ result: WatchResult) -> Bool {
        result.endsRecording || result == .notRecorded || result == .recordingCancelled
    }

    /// "Photos saved and signed": a bracket or a burst, every photo signed.
    private static var photosSavedAndSigned: String {
        String(localized: "Photos saved and signed", comment: "Watch result: a bracket or burst of photos was saved on the phone and every one is signed.")
    }

    /// "Photos saved, not all signed": a bracket or a burst with photos that aren't signed.
    private static var photosSavedNotAllSigned: String {
        String(localized: "Photos saved, not all signed", comment: "Watch result: a bracket or burst of photos was saved on the phone, but some aren't signed.")
    }

    /// The symbol and tone of a result's mark (26.2): the seal in teal, the information mark and
    /// the timer plain, the warning symbol in amber.
    ///
    /// - Parameter mark: The mark.
    /// - Returns: The symbol's name and the tone.
    static func style(of mark: WatchResultPresentation.Mark) -> (symbol: String, tone: StatusLine.Tone) {
        switch mark {
        case .seal: ("checkmark.seal", .verified)
        case .info: ("info.circle", .plain)
        case .timer: ("timer", .plain)
        case .warning: (warningSymbol, .warning)
        }
    }

    /// The age beside the last result: "Just now", or "2 min".
    ///
    /// - Parameter age: The age.
    /// - Returns: The words.
    static func age(_ age: WatchRemote.ResultAge) -> String {
        switch age {
        case .justNow: String(localized: "Just now", comment: "Watch, the last result's age: under a minute.")
        case .minutes(let minutes): String(localized: "\(minutes) min", comment: "Watch, the last result's age in whole minutes, short, such as \"2 min\".")
        }
    }

    /// The chip's words after a burst: its count and age, "12 · 1 min", or "12 · now" under a
    /// minute, where "Just now" doesn't fit beside the count.
    ///
    /// - Parameters:
    ///   - count: The photos the burst saved.
    ///   - age: The age.
    /// - Returns: The words.
    static func burstChip(count: Int, age: WatchRemote.ResultAge) -> String {
        let shortAge =
            switch age {
            case .justNow: nowAlone
            case .minutes: self.age(age)
            }
        return String(localized: "\(count) · \(shortAge)", comment: "Watch, the chip after a burst: the number of photos saved and the age, such as \"12 · 1 min\" or \"12 · now\".")
    }

    /// "now": the chip's age under a minute where "Just now" doesn't fit, alone or after a
    /// burst's count (string 251).
    static var nowAlone: String {
        String(localized: "now", comment: "Watch, the chip: the age under a minute where \"Just now\" doesn't fit, alone or after a burst's count, as in \"12 · now\".")
    }

    /// The age in words for VoiceOver and the sheet, such as "2 minutes".
    ///
    /// - Parameter minutes: The whole minutes.
    /// - Returns: The words.
    static func spokenMinutes(_ minutes: Int) -> String {
        Duration.seconds(minutes * 60).formatted(.units(allowed: [.minutes], width: .wide))
    }

    /// The VoiceOver name of the chip and of the last result row: "Last photo, 2 minutes ago,
    /// saved and signed", "Last photo, just now, …", or for a burst "Last burst, 12 photos, …".
    ///
    /// - Parameters:
    ///   - result: The last result.
    ///   - burst: The burst's summary, or `nil` for a photo.
    ///   - age: The age.
    /// - Returns: The words.
    static func spokenLastResult(_ result: WatchResult, burst: WatchBurstSummary?, age: WatchRemote.ResultAge) -> String {
        let words = spokenWords(for: result)
        if isVideo(result) {
            return String(localized: "Video, \(ago(age, isSpelledOut: true)), \(words)", comment: "VoiceOver name of the watch's last result after a video: its age, such as \"2 minutes ago\" or \"Just now\", and the result, such as \"Saved and signed\".")
        }
        switch (burst, age) {
        case (nil, .justNow):
            return String(localized: "Last photo, just now, \(words)", comment: "VoiceOver name of the watch's last result under a minute old. The placeholder is the result, such as \"Saved and signed\".")
        case (nil, .minutes(let minutes)):
            return String(localized: "Last photo, \(spokenMinutes(minutes)) ago, \(words)", comment: "VoiceOver name of the watch's last result: its age, such as \"2 minutes\", and the result, such as \"Saved and signed\".")
        case (let burst?, .justNow):
            return String(localized: "Last burst, \(burst.saved) photos, just now, \(words)", comment: "VoiceOver name of the watch's last result after a burst under a minute old: the photos saved and the result.")
        case (let burst?, .minutes(let minutes)):
            return String(localized: "Last burst, \(burst.saved) photos, \(spokenMinutes(minutes)) ago, \(words)", comment: "VoiceOver name of the watch's last result after a burst: the photos saved, the age, such as \"2 minutes\", and the result.")
        }
    }

    /// "Video": the last result is a video's.
    static var video: String {
        String(localized: "Video", comment: "Watch, the last result: it is a video, not a photo.")
    }

    /// The last result row's title at the largest text sizes: "Last photo", "Last burst" or "Video".
    ///
    /// - Parameters:
    ///   - isBurst: Whether the result is a burst's.
    ///   - isVideo: Whether the result is a video's.
    /// - Returns: The words.
    static func lastResultRowTitle(isBurst: Bool, isVideo: Bool) -> String {
        if isVideo { return video }
        return isBurst
            ? String(localized: "Last burst", comment: "Watch, at the largest text sizes: the title of the row with the last burst's result.")
            : String(localized: "Last photo", comment: "Watch, at the largest text sizes: the title of the row with the last photo's result.")
    }

    /// The age with "ago" in the row and the sheet: "2 min ago" in the row, "2 minutes ago" in the
    /// sheet, or "Just now".
    ///
    /// - Parameters:
    ///   - age: The age.
    ///   - isSpelledOut: Whether the minutes are in words ("2 minutes"), as in the sheet.
    /// - Returns: The words.
    static func ago(_ age: WatchRemote.ResultAge, isSpelledOut: Bool) -> String {
        guard case .minutes(let minutes) = age else { return self.age(age) }
        let time = isSpelledOut ? spokenMinutes(minutes) : self.age(age)
        return String(localized: "\(time) ago", comment: "Watch, the last result's age, such as \"2 minutes ago\" or \"2 min ago\".")
    }

    // MARK: The Last Photo sheet

    /// The sheet's title: "Last Photo", or "Last Burst" after a burst.
    ///
    /// - Parameter isBurst: Whether the result is a burst's.
    /// - Returns: The words.
    static func sheetTitle(isBurst: Bool) -> String {
        isBurst
            ? String(localized: "Last Burst", comment: "Title of the watch's sheet with the last burst's result.")
            : String(localized: "Last Photo", comment: "Title of the watch's sheet with the last photo's result.")
    }

    /// A line of the sheet after the result's words.
    ///
    /// - Parameter line: The line.
    /// - Returns: The words.
    static func sheetLine(_ line: WatchResultPresentation.Line) -> String {
        switch line {
        case .summary(let summary): burstSummary(summary)
        case .unsignedReason(let reason): text(for: reason)
        case .lostLink:
            String(localized: "The burst ended because the watch lost its connection.", comment: "Watch, the Last Burst sheet: the phone ended the burst because the watch was out of reach for a short time. Approved by the maintainer, 2026-12-31.")
        case .othersShownOnPhone: othersShownOnPhone
        case .videoLength(let seconds): videoLength(seconds)
        case .videoNotSigned:
            String(localized: "Signing failed, so the video was saved without a signature.", comment: "Watch, the Last Photo sheet: signing was on and failed, so the video was saved unsigned. Approved by the maintainer, 2026-12-31.")
        }
    }

    /// "Video · 12 minutes, 4 seconds": the video's length in the sheet, as the phone reported it.
    ///
    /// - Parameter seconds: The length.
    /// - Returns: The words.
    static func videoLength(_ seconds: Double) -> String {
        let time = Duration.seconds(seconds).formatted(.units(allowed: [.hours, .minutes, .seconds], width: .wide))
        return String(localized: "Video · \(time)", comment: "Watch, the Last Photo sheet after a video: its length, such as \"12 minutes, 4 seconds\", from the phone.")
    }

    /// "Your iPhone shows why the others weren't." (string 516): the second line of a part-saved
    /// bracket's result (docs/design/release-1.1-final.md, section 29). It never says why.
    static var othersShownOnPhone: String {
        String(localized: "Your iPhone shows why the others weren't.", comment: "Watch result, second line (string 516), under \"3 of 5 photos saved.\": the phone's screen says why the other photos weren't saved. iPhone is Apple's name. Must not say why.")
    }

    /// A result's words as VoiceOver reads them: the words, and for a part-saved bracket its second
    /// line too, so both are read as one result (design 29).
    ///
    /// - Parameter result: How it ended.
    /// - Returns: The words.
    static func spokenWords(for result: WatchResult) -> String {
        let words = words(for: result)
        guard case .savedSome = result else { return words }
        return String(localized: "\(words) \(othersShownOnPhone)", comment: "VoiceOver: a watch result's two sentences read as one, such as \"3 of 5 photos saved.\" and \"Your iPhone shows why the others weren't.\" The first placeholder is the result, the second its second line.")
    }

    /// The burst's summary, "12 photos saved · 4.9 seconds · 2.4 a second", as the phone's burst
    /// card gives it; without the rate under three photos.
    ///
    /// - Parameter summary: The summary.
    /// - Returns: The words.
    static func burstSummary(_ summary: WatchBurstSummary) -> String {
        let time = Duration.seconds(summary.seconds).formatted(
            .units(allowed: [.minutes, .seconds], width: .wide, maximumUnitCount: 2, fractionalPart: .show(length: 1)))
        guard let rate = summary.rate else {
            return String(localized: "\(summary.saved) photos saved · \(time)", comment: "Watch, the Last Burst sheet: the photos saved and the time from the first to the last, such as \"4.9 seconds\", from the phone. Used for a burst of two photos, which has no rate. Approved by the maintainer, 2026-12-31.")
        }
        let perSecond = rate.formatted(.number.precision(.fractionLength(1)))
        return String(localized: "\(summary.saved) photos saved · \(time) · \(perSecond) a second", comment: "Watch, the Last Burst sheet: the photos saved, the time from the first to the last, such as \"4.9 seconds\", and the rate measured from the photos, such as 2.4, from the phone. A measurement, not a promise. Approved by the maintainer, 2026-12-31.")
    }

    /// Why a photo isn't signed, as the phone reported it (string 166).
    ///
    /// - Parameter reason: The reason.
    /// - Returns: The words.
    static func text(for reason: SignatureStatus.UnsignedReason) -> String {
        switch reason {
        case .turnedOff:
            String(localized: "Sign Each File is off in the app's settings on your phone.", comment: "Watch, the Last Photo sheet: the photo isn't signed because the person turned signing off. \"Sign Each File\" is the setting's name in the app. Approved by the maintainer, 2026-12-31.")
        case .unavailable:
            String(localized: "Signing wasn't available for this photo. Open the photo on your phone for details.", comment: "Watch, the Last Photo sheet: signing was on but couldn't be used for this photo. Says no more than the phone reported. Approved by the maintainer, 2026-12-31.")
        case .failed, .signedFileFailedCheck:
            String(localized: "Signing failed, so the photo was saved without a signature. Open the photo on your phone for details.", comment: "Watch, the Last Photo sheet: signing was on and failed, so the photo was saved unsigned. Approved by the maintainer, 2026-12-31.")
        }
    }

    // MARK: VoiceOver announcements

    /// "Burst started": announced when a burst the watch started begins.
    static var burstStarted: String {
        String(localized: "Burst started", comment: "VoiceOver announcement on the watch when the burst it started begins on the phone.")
    }

    /// "Recording started.": announced when a recording begins on the phone.
    static var recordingStarted: String {
        String(localized: "Recording started.", comment: "VoiceOver announcement on the watch when a video recording begins on the phone.")
    }

    /// "Recording paused": announced when the recording on the phone pauses.
    static var recordingPaused: String {
        String(localized: "Recording paused", comment: "VoiceOver announcement on the watch when a video recording on the phone is paused. Approved by the maintainer, 2026-12-28.")
    }

    /// "Recording resumed": announced when a paused recording on the phone goes on.
    static var recordingResumed: String {
        String(localized: "Recording resumed", comment: "VoiceOver announcement on the watch when a paused video recording on the phone goes on. Approved by the maintainer, 2026-12-28.")
    }

    /// What VoiceOver announces when a result arrives: the result's words, or for a burst "Burst
    /// ended. 12 photos saved."
    ///
    /// - Parameter result: The result.
    /// - Returns: The words.
    static func announcement(for result: WatchResult) -> String {
        guard case .savedBurst(let summary) = result else { return spokenWords(for: result) }
        return String(localized: "Burst ended. \(summary.saved) photos saved.", comment: "VoiceOver announcement on the watch when a burst ends: the phone's count of photos saved. Approved by the maintainer, 2026-12-31.")
    }

    // MARK: Helpers

    /// The warning symbol: a triangle, as on every warning in the app (docs/design/tokens.md,
    /// "Color": warnings only, with a triangle and words).
    static let warningSymbol = "exclamationmark.triangle"

    /// A warning status line: amber, with the warning symbol (26.2).
    ///
    /// - Parameter text: The words.
    /// - Returns: The line.
    private static func warning(_ text: String) -> StatusLine {
        StatusLine(text: text, symbol: warningSymbol, tone: .warning)
    }
}
