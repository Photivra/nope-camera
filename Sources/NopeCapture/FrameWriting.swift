import AVFoundation
import NopeCore

/// Writes a movie from the camera's own frames, in the movie output's place: a time-lapse
/// (``TimeLapseWriter``) or a video with a look (``LookMovieWriter``). Apart from the camera, so tests
/// write movies from frames they make.
///
/// Everything is called from one queue. The end of ``finish(end:_:)`` arrives on AVFoundation's.
protocol FrameWriting: AnyObject, Sendable {
    /// Takes a frame of the camera.
    ///
    /// - Parameter frame: The frame, which isn't kept.
    /// - Returns: What became of it.
    func append(_ frame: CMSampleBuffer) -> FrameStep

    /// Takes sound of the microphone. A movie without sound does nothing with it.
    ///
    /// - Parameter sound: The sound.
    func append(sound: CMSampleBuffer)

    /// Leaves out every frame from now on, and the sound heard with them, until ``resume()``.
    func pause()

    /// Goes on with the next frame, placed right after the last one before the pause.
    func resume()

    /// Completes the file.
    ///
    /// - Parameters:
    ///   - end: Why the camera ended it by itself, or `nil` when it was asked to stop.
    ///   - finished: Called once, with the recording, or why there is none. The caller deletes the
    ///     file then.
    func finish(end: RecordingEnd?, _ finished: @escaping @Sendable (Result<RecordedMovie, RecordingError>) -> Void)
}

extension FrameWriting {
    /// Does nothing: a time-lapse isn't paused (`CameraModel.offersRecordingPause`).
    func pause() {}

    /// Does nothing.
    func resume() {}
}

/// What became of a camera's frame.
enum FrameStep: Equatable {
    /// It isn't in the file: it wasn't due, it couldn't be drawn, or the encoder wasn't ready.
    case skipped
    /// It is in the file.
    case written
    /// The file can take no more: call ``FrameWriting/finish(end:_:)`` with this end.
    case full(RecordingEnd?)
}
