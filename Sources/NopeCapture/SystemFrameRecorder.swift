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

    /// The microphone's sound on its way to ``queue``.
    ///
    /// `@unchecked Sendable`: nothing changes the buffer after the microphone's output gave it.
    private struct Sound: @unchecked Sendable {
        /// The sound.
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
    ///   - render: Draws a frame through the look.
    ///   - usesReservedStorage: Whether the file goes to Pro Video Storage, as the movie output's ProRes
    ///     does, where the writer supports it. Defaults to `false`.
    /// - Returns: `nil` when AVFoundation refuses it.
    func videoWriter(
        _ url: URL, configuration: VideoSessionConfiguration, codec: AVVideoCodecType, soundSettings: [[String: Any]],
        rotation: Double, metadata: [MovieMetadataItem], render: @escaping MovieFrameRenderer, usesReservedStorage: Bool = false
    ) -> (any FrameWriting)? {
        guard let recommended = recommendedSettings(codec, configuration: configuration) else { return nil }
        let settings = MovieFrameDrawer.videoSettings(
            recommended, codec: configuration.format.codec, bitsPerSecond: configuration.bitsPerSecond)
        let writer = { (inStorage: Bool) in
            // Whether the writer took the space: the room left is read where the file really goes.
            let isInStorage = OSAllocatedUnfairLock(initialState: false)
            return LookMovieWriter(
                url, render: render, settings: settings,
                soundSettings: soundSettings, frameRate: configuration.frameRate, rotation: rotation, metadata: metadata,
                framesAtOnce: Self.framesAtOnce(at: configuration.frameRate),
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

    /// How many frames are drawn through a look beside each other.
    ///
    /// Above 30 frames a second a 4K frame can take longer to draw than it lasts, and the camera then
    /// leaves frames out. **Assumption** until it is measured on a device (docs/TESTING.md): that two at
    /// once keep up, and that the camera has frames enough while two are in use.
    ///
    /// - Parameter frameRate: The frames the camera gives each second.
    /// - Returns: 2 above 30 frames a second, else 1.
    private static func framesAtOnce(at frameRate: VideoFrameRate) -> Int {
        frameRate.countedFrames > 30 ? 2 : 1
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
        let sound = Sound(buffer: sound)
        queue.async { for recording in self.recordings { recording.writer.append(sound: sound.buffer) } }
    }

    /// Hands a frame to every file in progress.
    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        for (index, recording) in recordings.enumerated().reversed() {
            switch recording.writer.append(sampleBuffer) {
            case .skipped: break
            case .written:
                recordings[index].started = nil
                recording.started?(nil)
            case .full(let end): finish(recording.url, end: end)
            }
        }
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
