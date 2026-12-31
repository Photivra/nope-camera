import AVFoundation
import os
@_spi(NopeInternals) import NopeCore

// Hardware adapter: every call here needs a camera, so this file is listed in
// scripts/coverage-exclusions.txt and verified on a device (docs/TESTING.md, "On-device checks").
// Decisions are made in tested files: TimeLapseSchedule (which frames of a time-lapse),
// TimeLapseWriter and LookMovieWriter (the files and how they end), MovieFrameDrawer (the look).

/// The camera side of the recordings the app writes itself, frame by frame: a time-lapse (issue #22,
/// decision V17) and a video with a look (group VP of docs/plans/1.3.0.md). A video data output hands
/// each of the camera's frames to a ``FrameWriting``.
///
/// `AVCaptureMovieFileOutput` writes every frame as it is, so it can make neither. The output gives the
/// camera's frames in the camera's own pixel format, so nothing converts them before the encoder or
/// the drawing.
///
/// `@unchecked Sendable`: the output is used only on the session queue, and `recordings` only on
/// `queue`, the one the frames arrive on.
final class SystemFrameRecorder: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    /// One file in progress.
    private struct Recording {
        /// The file's place.
        let url: URL
        /// Writes the file.
        let writer: any FrameWriting
        /// Reports the start, until the first frame is written; `nil` afterwards.
        var started: (@Sendable (RecordingError?) -> Void)?
        /// Reports the end of a file that was started.
        let ended: @Sendable (Result<RecordedMovie, RecordingError>) -> Void
    }

    /// The microphone's sound on its way to ``queue``, or a frame on its way to the writers.
    ///
    /// `@unchecked Sendable`: nothing changes the buffer after the output gave it.
    private struct Sample: @unchecked Sendable {
        /// The sound or the frame.
        let buffer: CMSampleBuffer
    }

    /// Gives the camera's frames.
    let output = AVCaptureVideoDataOutput()

    /// The queue the frames arrive on, apart from the session queue so writing one never delays the
    /// camera's controls.
    private let queue: DispatchQueue

    /// The files in progress: one, or a time-lapse with a look and the unmodified one. Confined to
    /// ``queue``.
    private var recordings: [Recording] = []

    /// Logs what iOS refused, without any value.
    private let logger: Logger

    /// Creates the camera side.
    ///
    /// - Parameters:
    ///   - queueLabel: The label of the queue the frames arrive on.
    ///   - logger: Logs what iOS refused.
    init(queueLabel: String, logger: Logger) {
        self.logger = logger
        queue = DispatchQueue(label: queueLabel, qos: .userInitiated)
        super.init()
        output.setSampleBufferDelegate(self, queue: queue)
    }

    /// Makes the output give whole frames as the camera has them. Call only on the session queue, once
    /// the camera's format is committed.
    ///
    /// An empty dictionary asks for the camera's own pixel format
    /// (`AVCaptureVideoDataOutput.h`, `videoSettings`).
    ///
    /// - Parameter isTimeLapse: Whether only some frames are written: a late one is then worth nothing.
    ///   For a video, frames wait their turn (`alwaysDiscardsLateVideoFrames`).
    func prepare(isTimeLapse: Bool) {
        output.alwaysDiscardsLateVideoFrames = isTimeLapse
        output.videoSettings = [:]
        output.automaticallyConfiguresOutputBufferDimensions = false
        output.deliversPreviewSizedOutputBuffers = false
    }

    /// Makes the writer of a time-lapse. Call only on the session queue.
    ///
    /// - Parameters:
    ///   - url: Where to write it.
    ///   - configuration: What the camera is configured to record.
    ///   - timeLapse: The time-lapse.
    ///   - codec: AVFoundation's codec for the format.
    ///   - rotation: How far the picture is turned to be upright, in degrees clockwise.
    ///   - metadata: The items to write into the file.
    ///   - render: Draws a frame through a look, or `nil` for none.
    /// - Returns: `nil` when AVFoundation refuses it.
    func timeLapseWriter(
        _ url: URL, configuration: VideoSessionConfiguration, timeLapse: TimeLapse, codec: AVVideoCodecType, rotation: Double,
        metadata: [MovieMetadataItem], render: MovieFrameRenderer?
    ) -> (any FrameWriting)? {
        guard let recommended = recommendedSettings(codec, configuration: configuration) else { return nil }
        let settings = TimeLapseWriter.videoSettings(
            recommended, codec: configuration.format.codec, timeLapse: timeLapse, bitsPerSecond: configuration.bitsPerSecond)
        return TimeLapseWriter(
            url, timeLapse: timeLapse, cameraFrameRate: configuration.frameRate,
            settings: render == nil
                ? settings : MovieFrameDrawer.videoSettings(settings, codec: configuration.format.codec, bitsPerSecond: nil),
            rotation: rotation, metadata: metadata, render: render, freeBytes: { Self.freeBytes(at: url) })
    }

    /// The encoder's settings the system recommends for the camera's frames. Call only on the session
    /// queue.
    ///
    /// - Parameters:
    ///   - codec: The codec.
    ///   - configuration: What the camera is configured to record.
    /// - Returns: `nil` when the system has none, except for HEVC, which the app has its own for.
    private func recommendedSettings(_ codec: AVVideoCodecType, configuration: VideoSessionConfiguration) -> [String: Any]? {
        // Asking for a codec that isn't in this list raises an exception (AVCaptureVideoDataOutput.h).
        let isListed = output.availableVideoCodecTypesForAssetWriter(writingTo: .mov).contains(codec)
        let recommended =
            isListed ? output.recommendedVideoSettings(forVideoCodecType: codec, assetWriterOutputFileType: .mov) : nil
        guard codec == .hevc else { return recommended }
        return VideoEncoding.hevcSettings(recommended, dimensions: configuration.dimensions, frameRate: configuration.frameRate)
    }

    /// Makes the writer of a video with a look, in the format's own codec: HEVC, or the ProRes 422
    /// codec of standard video in ProRes (the maintainer's decision of 2026-12-28). Call only on the
    /// session queue.
    ///
    /// - Parameters:
    ///   - url: Where to write it.
    ///   - configuration: What the camera is configured to record.
    ///   - codec: AVFoundation's codec for the format.
    ///   - soundSettings: The sound's settings to try, in order; none for a video without sound.
    ///   - rotation: How far the picture is turned to be upright, in degrees clockwise.
    ///   - metadata: The items to write into the file.
    ///   - render: Draws a frame through the look, or `nil` for the unmodified frames: they are copied, so
    ///     that the camera has its buffers back at once, and encoded as the system recommends.
    ///   - usesReservedStorage: Whether the file goes to Pro Video Storage, as the movie output's ProRes
    ///     does, where the writer supports it. Defaults to `false`.
    /// - Returns: `nil` when AVFoundation refuses it.
    func videoWriter(
        _ url: URL, configuration: VideoSessionConfiguration, codec: AVVideoCodecType, soundSettings: [[String: Any]],
        rotation: Double, metadata: [MovieMetadataItem], render: MovieFrameRenderer?, usesReservedStorage: Bool = false
    ) -> (any FrameWriting)? {
        guard let recommended = recommendedSettings(codec, configuration: configuration) else { return nil }
        let settings =
            render == nil
            ? VideoEncoding.settings(recommended, bitsPerSecond: configuration.bitsPerSecond)
            : MovieFrameDrawer.videoSettings(
                recommended, codec: configuration.format.codec, bitsPerSecond: configuration.bitsPerSecond)
        // The system's own for the unmodified file, as the movie output's.
        let timescale = render == nil ? output.recommendedMediaTimeScaleForAssetWriter : nil
        let writer = { (inStorage: Bool) in
            // Whether the writer took the space: the room left is read where the file really goes.
            let isInStorage = OSAllocatedUnfairLock(initialState: false)
            return LookMovieWriter(
                url, drawer: render.map { MovieFrameDrawer(render: $0) } ?? .copying(), settings: settings,
                soundSettings: soundSettings, frameRate: configuration.frameRate, rotation: rotation, metadata: metadata,
                timescale: timescale,
                freeBytes: { isInStorage.withLock { $0 } ? Self.reservedFreeBytes() : Self.freeBytes(at: url) },
                prepare: { writer in
                    let took = inStorage && Self.useReservedStorage(writer)
                    isInStorage.withLock { $0 = took }
                })
        }
        guard usesReservedStorage else { return writer(false) }
        if let inStorage = writer(true) { return inStorage }
        // **Assumption** until it is tried on a device (docs/TESTING.md, "Pro Video Storage on a device"):
        // a writer that iOS refuses with the space is taken without it, where an iPhone 18 Pro wrote
        // ProRes before. What the refused start left is removed first: no file may be there.
        logger.error("Video: the look's file didn't start in Pro Video Storage")
        try? FileManager.default.removeItem(at: url)
        return writer(false)
    }

    /// Has a writer put its file in Pro Video Storage, where it can (`AVAssetWriter.usesProVideoStorage`).
    /// Turning it on where the writer doesn't support it raises an exception (`AVAssetWriter.h`).
    ///
    /// - Parameter writer: The writer, not yet started.
    /// - Returns: Whether the file goes there.
    private static func useReservedStorage(_ writer: AVAssetWriter) -> Bool {
        guard #available(iOS 27.0, *), writer.isProVideoStorageSupported else { return false }
        writer.usesProVideoStorage = true
        return true
    }

    /// What is left of Pro Video Storage, for a file written there.
    ///
    /// - Returns: The bytes left, or `nil` where the device has no such space.
    private static func reservedFreeBytes() -> Int64? {
        SystemVideo.reservedStorage()?.remainingBytes
    }

    /// Starts a file with the next frame.
    ///
    /// - Parameters:
    ///   - url: Where the writer writes it.
    ///   - writer: Writes the file, or `nil` when it was refused.
    ///   - started: Called once, when the first frame is written or with why none was.
    ///   - ended: Called once with the end of a file that was started.
    func start(
        _ url: URL, writer: (any FrameWriting)?, started: @escaping @Sendable (RecordingError?) -> Void,
        ended: @escaping @Sendable (Result<RecordedMovie, RecordingError>) -> Void
    ) {
        guard let writer else {
            TemporaryFiles.app.release(url)
            started(.startFailed)
            return
        }
        queue.async { self.recordings.append(Recording(url: url, writer: writer, started: started, ended: ended)) }
    }

    /// Ends every file in progress.
    ///
    /// - Parameter end: Why the camera ended it by itself, or `nil` when it was asked to stop.
    func stop(end: RecordingEnd? = nil) {
        queue.async { for recording in self.recordings { self.finish(recording.url, end: end) } }
    }

    /// Pauses every file in progress (``FrameWriting/pause()``).
    func pause() {
        queue.async { for recording in self.recordings { recording.writer.pause() } }
    }

    /// Goes on with every file in progress (``FrameWriting/resume()``).
    func resume() {
        queue.async { for recording in self.recordings { recording.writer.resume() } }
    }

    /// Hands the microphone's sound to the files in progress, in step with their frames.
    ///
    /// - Parameter sound: The sound.
    func append(sound: CMSampleBuffer) {
        let sound = Sample(buffer: sound)
        queue.async { for recording in self.recordings { recording.writer.append(sound: sound.buffer) } }
    }

    /// Hands a frame to every file in progress.
    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        let steps = Self.append(sampleBuffer, to: recordings.map(\.writer))
        for (index, recording) in recordings.enumerated().reversed() {
            switch steps[index] {
            case .skipped: break
            case .written:
                recordings[index].started = nil
                recording.started?(nil)
            case .full(let end): finish(recording.url, end: end)
            }
        }
    }

    /// Hands a frame to every writer at the same time, and waits for all: one after the other, a drawing
    /// and a copy could take longer than a frame lasts at 60 a second.
    ///
    /// - Parameters:
    ///   - frame: The frame.
    ///   - writers: The writers. Each is used by one thread only while this runs.
    /// - Returns: What became of the frame, in the writers' order.
    private static func append(_ frame: CMSampleBuffer, to writers: [any FrameWriting]) -> [FrameStep] {
        guard writers.count > 1 else { return writers.map { $0.append(frame) } }
        let picture = Sample(buffer: frame)
        let steps = OSAllocatedUnfairLock(initialState: [FrameStep](repeating: .skipped, count: writers.count))
        DispatchQueue.concurrentPerform(iterations: writers.count) { index in
            let step = writers[index].append(picture.buffer)
            steps.withLock { $0[index] = step }
        }
        return steps.withLock { $0 }
    }

    /// Completes a file and reports its end once, or, when no frame was written, that it didn't start.
    /// Call only on ``queue``.
    ///
    /// - Parameters:
    ///   - url: The file.
    ///   - end: Why the camera ended it by itself, or `nil`.
    private func finish(_ url: URL, end: RecordingEnd?) {
        guard let index = recordings.firstIndex(where: { $0.url == url }) else { return }
        let recording = recordings.remove(at: index)
        recording.writer.finish(end: end) { [url, started = recording.started, ended = recording.ended] result in
            guard case .failure(let error) = result else { return ended(result) }
            TemporaryFiles.app.release(url)
            if let started {
                started(error == .storageFull ? .storageFull : .startFailed)
            } else {
                ended(result)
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
