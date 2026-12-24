import AVFoundation
@_spi(NopeInternals) import NopeCore

// Hardware adapter: every call here needs a camera, so this file is listed in
// scripts/coverage-exclusions.txt and verified on a device (docs/TESTING.md, "On-device checks").
// Decisions are made in tested files: TimeLapseSchedule (which frames), TimeLapseWriter (the file and
// how it ends).

/// The camera side of a time-lapse (issue #22, decision V17): a video data output that hands each of
/// the camera's frames to a ``TimeLapseWriter``, in the movie output's place.
///
/// `AVCaptureMovieFileOutput` writes every frame, so it can't record one. The output gives the
/// camera's frames in the camera's own pixel format, so nothing converts them before the encoder.
///
/// `@unchecked Sendable`: the output is used only on the session queue, and `recording` only on
/// `queue`, the one the frames arrive on.
final class SystemTimeLapse: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    /// One time-lapse in progress.
    private struct Recording {
        /// The file's place.
        let url: URL
        /// Writes the file.
        let writer: TimeLapseWriter
        /// Reports the start, until the first frame is written; `nil` afterwards.
        var started: (@Sendable (RecordingError?) -> Void)?
    }

    /// Gives the camera's frames.
    let output = AVCaptureVideoDataOutput()

    /// The queue the frames arrive on, apart from the session queue so writing one never delays the
    /// camera's controls.
    private let queue: DispatchQueue

    /// Feeds the camera's events.
    private let continuation: AsyncStream<CaptureEvent>.Continuation

    /// The time-lapse in progress. Confined to ``queue``.
    private var recording: Recording?

    /// Creates the camera side of time-lapses.
    ///
    /// - Parameters:
    ///   - queueLabel: The label of the queue the frames arrive on.
    ///   - continuation: Where a recording's end is sent.
    init(queueLabel: String, continuation: AsyncStream<CaptureEvent>.Continuation) {
        queue = DispatchQueue(label: queueLabel)
        self.continuation = continuation
        super.init()
        output.alwaysDiscardsLateVideoFrames = true
        output.setSampleBufferDelegate(self, queue: queue)
    }

    /// Makes the output give whole frames as the camera has them. Call only on the session queue, once
    /// the camera's format is committed.
    ///
    /// An empty dictionary asks for the camera's own pixel format
    /// (`AVCaptureVideoDataOutput.h`, `videoSettings`).
    func prepare() {
        output.videoSettings = [:]
        output.automaticallyConfiguresOutputBufferDimensions = false
        output.deliversPreviewSizedOutputBuffers = false
    }

    /// Starts a time-lapse with the next frame. Call only on the session queue.
    ///
    /// - Parameters:
    ///   - url: Where to write it.
    ///   - configuration: What the camera is configured to record.
    ///   - timeLapse: The time-lapse.
    ///   - codec: AVFoundation's codec for the format.
    ///   - rotation: How far the picture is turned to be upright, in degrees clockwise.
    ///   - metadata: The items to write into the file.
    ///   - started: Called once, when the first frame is written or with why none was.
    func start(
        _ url: URL, configuration: VideoSessionConfiguration, timeLapse: TimeLapse, codec: AVVideoCodecType, rotation: Double,
        metadata: [MovieMetadataItem], started: @escaping @Sendable (RecordingError?) -> Void
    ) {
        let writer = output.recommendedVideoSettings(forVideoCodecType: codec, assetWriterOutputFileType: .mov).flatMap {
            TimeLapseWriter(
                url, timeLapse: timeLapse, cameraFrameRate: configuration.frameRate,
                settings: TimeLapseWriter.videoSettings($0, codec: configuration.format.codec, timeLapse: timeLapse,
                    bitsPerSecond: configuration.bitsPerSecond),
                rotation: rotation, metadata: metadata, freeBytes: { Self.freeBytes(at: url) })
        }
        guard let writer else {
            TemporaryFiles.app.release(url)
            started(.startFailed)
            return
        }
        queue.async { self.recording = Recording(url: url, writer: writer, started: started) }
    }

    /// Ends the time-lapse in progress, if any; its file arrives as an event.
    ///
    /// - Parameter end: Why the camera ended it by itself, or `nil` when it was asked to stop.
    func stop(end: RecordingEnd? = nil) {
        queue.async { self.finish(end: end) }
    }

    /// Writes a frame that is due.
    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard let writer = recording?.writer else { return }
        switch writer.append(sampleBuffer) {
        case .skipped: break
        case .written:
            recording?.started?(nil)
            recording?.started = nil
        case .full(let end): finish(end: end)
        }
    }

    /// Completes the file and reports the end once, or, when no frame was written, that it didn't
    /// start. Call only on ``queue``.
    ///
    /// - Parameter end: Why the camera ended it by itself, or `nil`.
    private func finish(end: RecordingEnd?) {
        guard let recording else { return }
        self.recording = nil
        recording.writer.finish(end: end) { [continuation, url = recording.url, started = recording.started] result in
            switch result {
            case .success(let movie):
                continuation.yield(.recordingFinished(movie))
            case .failure(let error):
                TemporaryFiles.app.release(url)
                if let started {
                    started(error == .storageFull ? .storageFull : .startFailed)
                } else {
                    continuation.yield(.recordingFailed(error))
                }
            }
        }
    }

    /// The free space where a file is written.
    ///
    /// - Parameter url: The file.
    /// - Returns: The bytes the system says are free, or `nil` when it can't say.
    private static func freeBytes(at url: URL) -> Int64? {
        let folder = url.deletingLastPathComponent()
        return (try? folder.resourceValues(forKeys: [.volumeAvailableCapacityKey]))?.volumeAvailableCapacity.map { Int64($0) }
    }
}
