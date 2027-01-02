import Foundation

/// Whether the camera is running, and if not, why.
///
/// Stability: stable since 1.2.
///
/// ``CameraModel/sessionStatus`` holds it while ``CameraModel/state`` is
/// ``CameraState/ready(_:)``. Each case says how an interface should present it.
public enum SessionStatus: Equatable, Sendable {
    /// The camera hasn't started yet. Show the viewfinder area empty, without a message.
    case stopped

    /// The camera is starting or switching lenses. Keep the shutter disabled.
    case starting

    /// The camera is running. Enable the shutter.
    case running

    /// The system paused the camera. Show the reason's message; it comes back by itself.
    case interrupted(InterruptionReason)

    /// The app paused the camera because the device is too hot. Say so; it resumes when the
    /// device cools down.
    case pausedForHeat

    /// The camera couldn't start, or stopped with an error again and again although the app
    /// restarted it (issue #402). Show the error's message as a button that sends
    /// ``CameraIntent/resumeCamera``, which tries again. Selecting another lens tries again too.
    case failed(CaptureError)

    /// The camera runs and delivers frames, but they are blank (zero-filled), even after
    /// the app restarted it once. Seen on iOS while a Mac was viewing and controlling the device's
    /// screen (docs/TESTING.md, "Black frames").
    ///
    /// Say: "The camera isn't sending a picture."
    /// Keep the shutter disabled. Selecting another lens tries again.
    case noPicture

    /// The app paused the camera after a period without use, to save battery (issue #179;
    /// docs/design/release-1.1.md, 37.2 and 37.3; ``IdlePause``). Show the pause symbol and
    /// "Camera paused to save battery. Tap to resume." in the picture's place, as one button
    /// that sends ``CameraIntent/resumeCamera``, and let a touch anywhere on the camera screen
    /// send the same intent. The touch that resumes does nothing else and takes no photo. A
    /// watch, Siri or Shortcuts request resumes the camera by itself.
    case pausedWhileIdle

    /// Whether a photo can be taken now: `true` only while ``running``.
    public var canCapture: Bool {
        self == .running
    }
}
