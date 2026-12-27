import Foundation
import NopeCore

/// What Siri and Shortcuts say for the outcomes of Video's actions (issue #22;
/// docs/design/release-1.3-ux.md, section 10): whether a recording started, was saved and signed,
/// what changed, or why not. Never a file's details.
enum VideoShortcutDialog {
    /// The sentence for an outcome of Video, as each ``ShortcutOutcome`` case documents it.
    ///
    /// - Parameter outcome: How the request ended.
    /// - Returns: A whole, localized sentence.
    static func message(for outcome: ShortcutOutcome) -> LocalizedStringResource {
        switch outcome {
        case .recordingTimerStarted(let seconds):
            LocalizedStringResource(
                "Timer started, \(seconds) seconds. nope. starts recording when it ends.", table: "Honesty",
                comment: "Siri's answer when a video was asked for with a delay longer than Siri waits: the self-timer started. The number is the delay in seconds, more than 10. Approved by the maintainer, 2026-12-23. Must not claim more than the English: nothing is recorded yet.")
        case .recordingNotStarted(.storageFull), .recordingNotStarted(.driveFull):
            LocalizedStringResource(
                "Storage is full.", comment: "Siri's answer when nope. can't record a video because the device or drive has no room.")
        case .recordingNotStarted(.driveNotConnected):
            LocalizedStringResource(
                "The drive is not connected.", comment: "Siri's answer when nope. can't record a video because the external drive chosen for videos isn't connected.")
        case .recordingNotStarted:
            LocalizedStringResource(
                "Recording didn't start. nope. shows why.", table: "Honesty",
                comment: "Siri's answer when nope. couldn't start recording a video. Approved by the maintainer, 2026-12-23.")
        case .recordingCancelled:
            LocalizedStringResource(
                "The timer was canceled. Nothing was recorded.", table: "Honesty",
                comment: "Siri's answer when the self-timer before a video was canceled. Approved by the maintainer, 2026-12-23.")
        case .alreadyRecording:
            LocalizedStringResource(
                "nope. is already recording.", comment: "Siri's answer when asked to start recording a video while one is being recorded; it goes on.")
        case .noRecording:
            LocalizedStringResource(
                "No recording to stop.", comment: "Siri's answer when asked to stop recording a video while none is being recorded (issue #22, string VT80).")
        case .videoSaved(let signature, let lacksMicrophone, let missesFrames):
            saved(signature, lacksMicrophone: lacksMicrophone, missesFrames: missesFrames)
        case .videoNotSaved:
            LocalizedStringResource(
                "The video wasn't saved. nope. shows why.", table: "Honesty",
                comment: "Siri's answer when a video was recorded but couldn't be saved. Approved by the maintainer, 2026-12-23.")
        case .videoStillSaving:
            LocalizedStringResource(
                "nope. is still saving the video.", table: "Honesty",
                comment: "Siri's answer when a recording has stopped and its video isn't saved yet. Approved by the maintainer, 2026-12-23. Must not claim that it was saved.")
        case .videoUnavailable:
            LocalizedStringResource(
                "This device can't record video in nope.", comment: "Siri's answer when nope. can't record video with this device's cameras.")
        case .cameraModeLockedByRecording:
            LocalizedStringResource(
                "Stop recording to switch to Photo.", comment: "Siri's answer when asked to switch the camera to Photo while a video is being recorded (issue #22, string VT3).")
        case .soundSet(isOn: true):
            LocalizedStringResource(
                "Sound is on.", comment: "Siri's answer after nope.'s Sound setting was turned on: videos are recorded with sound (issue #22, string VT82).")
        case .soundSet(isOn: false):
            LocalizedStringResource(
                "Sound is off.", comment: "Siri's answer after nope.'s Sound setting was turned off: videos are recorded without sound (issue #22, string VT82).")
        default: modeMessage(for: outcome)
        }
    }

    /// The sentence for a request the camera's mode decided, or for a recording that started.
    ///
    /// - Parameter outcome: How the request ended.
    /// - Returns: The sentence.
    private static func modeMessage(for outcome: ShortcutOutcome) -> LocalizedStringResource {
        switch outcome {
        case .cameraIsInPhoto:
            LocalizedStringResource(
                "The camera is in Photo. Switch to Video first.", comment: "Siri's answer when asked to record a video while nope.'s camera is set to take photos; nothing was recorded.")
        case .cameraIsInVideo:
            LocalizedStringResource(
                "The camera is in Video. Switch to Photo first.", comment: "Siri's answer when asked to take a photo or a series while nope.'s camera is set to record video; nothing was taken.")
        case .cameraIsPhotoOnly:
            LocalizedStringResource(
                "The camera is set to Photo Only. Change Camera in Settings, Shooting Modes.",
                comment: "Siri's answer when asked for video while nope.'s camera is set to take only photos (issue #22, string VT92). Photo Only, Camera, Settings and Shooting Modes are names in nope.")
        case .cameraIsVideoOnly:
            LocalizedStringResource(
                "The camera is set to Video Only. Change Camera in Settings, Shooting Modes.",
                comment: "Siri's answer when asked for a photo while nope.'s camera is set to record only video (issue #22, string VT91). Video Only, Camera, Settings and Shooting Modes are names in nope.")
        case .cameraModeSet(.photo):
            LocalizedStringResource(
                "Camera set to Photo.", comment: "Siri's answer after nope.'s camera was switched to taking photos (issue #22, string VT81).")
        case .cameraModeSet(.video):
            LocalizedStringResource(
                "Camera set to Video.", comment: "Siri's answer after nope.'s camera was switched to recording video (issue #22, string VT81).")
        default:
            LocalizedStringResource(
                "Recording started.", comment: "Siri's answer after nope. started recording a video (issue #22, string VT79).")
        }
    }

    /// The sentence for a saved video. A signature that couldn't be made is always said; no sound
    /// for want of the microphone is said otherwise (string VT68), then missing frames (string VT104).
    ///
    /// - Parameters:
    ///   - signature: Whether it is signed.
    ///   - lacksMicrophone: Whether it has no sound only because the app may not use the microphone.
    ///   - missesFrames: Whether frames were found missing from it.
    /// - Returns: The sentence.
    private static func saved(
        _ signature: RecordingSignature, lacksMicrophone: Bool, missesFrames: Bool
    ) -> LocalizedStringResource {
        switch (signature, lacksMicrophone, missesFrames) {
        case (.failed, _, true), (.noRoom, _, true):
            LocalizedStringResource(
                "Video saved, not signed, frames missing.", table: "Honesty",
                comment: "Siri's answer after a video was saved without a signature although signing is on, and frames are missing from it because the device couldn't keep up (issue #22, string VT104). Must not claim more than the English. Approved by the maintainer, 2026-12-27.")
        case (.failed, _, false), (.noRoom, _, false):
            LocalizedStringResource(
                "Video saved, not signed.", table: "Honesty",
                comment: "Siri's answer after a video was saved without a signature although signing is on: signing failed, or there was no room for the signed copy (issue #22, string VT80). Must not claim more than the English. Approved by the maintainer, 2026-12-23.")
        case (_, true, _):
            LocalizedStringResource(
                "Video saved, no sound. Open the app to allow the microphone.", table: "Honesty",
                comment: "Siri's answer after a video was saved without sound because the app may not use the microphone (issue #22, string VT68). \"the app\" is Photivra Nope Camera. Approved by the maintainer, 2026-12-23.")
        case (_, false, true):
            LocalizedStringResource(
                "Video saved, frames missing.", table: "Honesty",
                comment: "Siri's answer after a video was saved and frames were found missing from it: the device couldn't keep up (issue #22, string VT104). Must not claim more than the English. Approved by the maintainer, 2026-12-27.")
        case (.signed, false, false):
            LocalizedStringResource(
                "Video saved, signed.", table: "Honesty",
                comment: "Siri's answer after a video was saved and signed with Content Credentials (issue #22, string VT80). Must not claim more than the English. Approved by the maintainer, 2026-12-23.")
        case (.off, false, false):
            LocalizedStringResource(
                "Video saved.", table: "Honesty",
                comment: "Siri's answer after a video was saved, with signing off (issue #22, string VT80). Approved by the maintainer, 2026-12-23.")
        }
    }
}
