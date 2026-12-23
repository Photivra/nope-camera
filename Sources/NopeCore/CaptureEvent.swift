import Foundation

/// Something that happened to the camera outside the app's control, reported by a
/// ``CaptureBackend`` through ``CaptureBackend/events``.
///
/// Stability: stable since 1.2.
///
/// ``CameraModel`` turns events into ``SessionStatus`` values and, for an exposure that starts,
/// the capture feedback of ``CameraModel/exposureDimmings``; interfaces never read events.
public enum CaptureEvent: Equatable, Sendable {
    /// The system paused the camera.
    case interrupted(InterruptionReason)

    /// The system resumed the camera after an interruption.
    case interruptionEnded

    /// The device's heat level changed, or was read for the first time.
    case heat(HeatLevel)

    /// The camera stopped because of an error, such as a media services reset.
    case failed

    /// The scene changed substantially, for example the camera moved
    /// (`AVCaptureDevice.subjectAreaDidChangeNotification`). Sent only while a tapped point is
    /// being followed, so autofocus can return to the center.
    case subjectAreaChanged

    /// The system made the torch unavailable or turned it off, for example because the device
    /// is too hot (`AVCaptureDevice.isTorchAvailable`).
    case torchUnavailable

    /// The camera started the exposure of a photo it was asked for: the moment the photo is
    /// taken, as the system reports it (`AVCapturePhotoCaptureDelegate`'s
    /// `photoOutput(_:willCapturePhotoFor:)`), not the press of the shutter. Sent once for each
    /// photo, a bracket's and a burst's frames included.
    ///
    /// It says only that a photo is being taken, never that one was saved (issue #129; design
    /// release-1.1.md, 3.2). ``CameraModel`` uses it to mark the capture on the picture.
    case exposureStarted

    /// A recording ended and its file is complete, whether the app asked for the end or the camera
    /// ended it by itself (``RecordedMovie/systemEnd``). Sent by a ``VideoCaptureBackend`` once for
    /// each recording it started, unless it sends ``recordingFailed(_:)``.
    case recordingFinished(RecordedMovie)

    /// A recording ended with no playable file. The backend has deleted what was left of it.
    case recordingFailed(RecordingError)
}
