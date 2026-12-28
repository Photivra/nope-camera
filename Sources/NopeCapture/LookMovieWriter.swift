import AVFoundation
@_spi(NopeInternals) import NopeCore

/// Writes a video with a look while the camera records it: draws each of the camera's frames through
/// the look (``MovieFrameDrawer``), encodes it in HEVC, and writes the microphone's sound beside it
/// (the maintainer's decision of 2026-12-25; group VP of docs/plans/1.3.0.md). Without a look it writes
/// the camera's own frames, for Log in HEVC (``VideoSessionConfiguration/writesUnmodifiedFrames``).
///
/// The picture is encoded once, from the camera's own frame, so the look costs no second compression.
/// A frame that can't be drawn, or that comes while the encoder is busy, is left out and the one
/// before it stays longer: the video keeps its length and its sound in step.
///
/// As a time-lapse, the file is complete only after ``finish(end:_:)``, and no movie fragments are
/// asked for (``TimeLapseWriter``).
///
/// `@unchecked Sendable`: everything is used from the caller's one queue, apart from the end of
/// `AVAssetWriter.finishWriting`, after which the caller uses nothing.
final class LookMovieWriter: FrameWriting, @unchecked Sendable {
    /// The parts a frame's time is divided into, so that the camera's small variations are kept.
    private static let timescalePerFrame = 100

    /// The file.
    private let url: URL
    /// Writes the file.
    private let writer: AVAssetWriter
    /// Encodes the frames.
    private let picture: AVAssetWriterInput
    /// Encodes the sound, or `nil` for a video without sound.
    private let sound: AVAssetWriterInput?
    /// Draws the frames, or `nil` to write them as they are.
    private let drawer: MovieFrameDrawer?
    /// The frames the camera gives each second.
    private let frameRate: VideoFrameRate
    /// Reads the free space, in bytes; `nil` when unknown.
    private let freeBytes: () -> Int64?
    /// The camera's time of the first frame written.
    private var start: CMTime?
    /// Where the last frame written ends.
    private var end = CMTime.zero
    /// The sound that ends after the last frame written: it is heard before the camera has its picture.
    private var waiting: [CMSampleBuffer] = []
    /// The frames taken so far, by which the free space is read about once a second.
    private var taken = 0
    /// How many frames in a row couldn't be drawn.
    private var failures = 0

    /// Starts the file.
    ///
    /// - Parameters:
    ///   - url: Where to write it; no file may be there.
    ///   - render: Draws a frame through the look, or `nil` to write the frames as they are.
    ///   - settings: The picture's encoder settings
    ///     (``MovieFrameDrawer/videoSettings(_:bitsPerSecond:)``).
    ///   - soundSettings: The sound's settings to try, in order: the first AVFoundation takes is used.
    ///     None for a video without sound.
    ///   - frameRate: The frames the camera gives each second.
    ///   - rotation: How far the picture is turned to be upright, in degrees clockwise.
    ///   - metadata: The items to write into the file.
    ///   - freeBytes: Reads the free space, in bytes; asked for about once a second.
    /// - Returns: `nil` when AVFoundation refuses any of it.
    init?(
        _ url: URL, render: MovieFrameRenderer?, settings: [String: Any], soundSettings: [[String: Any]],
        frameRate: VideoFrameRate, rotation: Double, metadata: [MovieMetadataItem], freeBytes: @escaping () -> Int64?
    ) {
        guard let writer = try? AVAssetWriter(outputURL: url, fileType: .mov),
            let picture = Self.input(.video, settings: settings, for: writer)
        else { return nil }
        // The way the phone is held is the track's transform, as in every other recording
        // (docs/plans/1.3.0.md, 3.2): the frames are drawn as the camera gave them.
        picture.transform = CGAffineTransform(rotationAngle: rotation * .pi / 180)
        // Exact for every frame rate the camera has. A broadcast rate's own units are fine enough.
        picture.mediaTimeScale = CMTimeScale(
            frameRate.isBroadcast ? frameRate.unitsPerSecond : frameRate.countedFrames * Self.timescalePerFrame)
        writer.add(picture)
        var sound: AVAssetWriterInput?
        if !soundSettings.isEmpty {
            guard let input = soundSettings.lazy.compactMap({ Self.input(.audio, settings: $0, for: writer) }).first
            else { return nil }
            writer.add(input)
            sound = input
        }
        writer.metadata = MovieMetadataMapping.items(metadata)
        guard writer.startWriting() else { return nil }
        self.url = url
        self.writer = writer
        self.picture = picture
        self.sound = sound
        self.frameRate = frameRate
        self.freeBytes = freeBytes
        drawer = render.map(MovieFrameDrawer.init(render:))
    }

    /// Makes an input for the camera or the microphone.
    ///
    /// - Parameters:
    ///   - type: What it takes.
    ///   - settings: Its encoder's settings.
    ///   - writer: The writer it is for.
    /// - Returns: `nil` when AVFoundation refuses the settings. That is asked first, because an input
    ///   for settings it refuses is an exception.
    private static func input(_ type: AVMediaType, settings: [String: Any], for writer: AVAssetWriter) -> AVAssetWriterInput? {
        guard writer.canApply(outputSettings: settings, forMediaType: type),
            case let input = AVAssetWriterInput(mediaType: type, outputSettings: settings), writer.canAdd(input)
        else { return nil }
        input.expectsMediaDataInRealTime = true
        return input
    }

    /// Draws a frame of the camera, where there is a look, and writes it.
    ///
    /// The recording ends when there is little room left, as a time-lapse does
    /// (``TimeLapseWriter/reservedBytes``), and when no frame could be drawn for a second: what was
    /// recorded until then is kept.
    ///
    /// - Parameter frame: The frame.
    /// - Returns: What became of it.
    func append(_ frame: CMSampleBuffer) -> FrameStep {
        guard writer.status == .writing else { return .full(nil) }
        defer { taken += 1 }
        if taken.isMultiple(of: frameRate.countedFrames), let free = freeBytes(), free < TimeLapseWriter.reservedBytes {
            return .full(.storageFull)
        }
        guard picture.isReadyForMoreMediaData else { return .skipped }
        // The picture ends where the last frame does, so each gets a length: the camera needn't give one.
        let length = CMTime(frameAt: frameRate)
        // One pool per frame: a 4K frame is about 25 MB.
        guard let drawn = autoreleasepool(invoking: { try? (drawer?.drawn(frame) ?? frame).lasting(length) }) else {
            failures += 1
            return failures < frameRate.countedFrames ? .skipped : .full(.cameraStopped)
        }
        failures = 0
        let time = drawn.presentationTimeStamp
        if start == nil {
            writer.startSession(atSourceTime: time)
            start = time
        }
        // A refusal is the writer's failure, which the next frame and the end find.
        picture.append(drawn)
        end = time + length
        appendWaitingSound()
        return .written
    }

    /// Writes sound, once the picture has come as far: the two have the same clock, and what was heard
    /// before the first frame or after the last has no place in the video.
    ///
    /// - Parameter sound: The sound.
    func append(sound: CMSampleBuffer) {
        guard self.sound != nil, writer.status == .writing else { return }
        waiting.append(sound)
        appendWaitingSound()
    }

    /// Writes the sound that waited for the picture and ends with it or before, as much as the encoder
    /// takes now.
    private func appendWaitingSound() {
        guard let start, let input = sound else { return }
        while let next = waiting.first, input.isReadyForMoreMediaData {
            let nextEnd = next.presentationTimeStamp + next.duration
            guard nextEnd <= end else { return }
            waiting.removeFirst()
            // A refusal is the writer's failure, which the next frame finds.
            if nextEnd > start { input.append(next) }
        }
    }

    /// Completes the file, where the last frame ends.
    ///
    /// - Parameters:
    ///   - end: Why the camera ended it by itself, or `nil` when it was asked to stop.
    ///   - finished: Called once on a queue of AVFoundation's, or at once when there is no recording.
    func finish(end: RecordingEnd?, _ finished: @escaping @Sendable (Result<RecordedMovie, RecordingError>) -> Void) {
        guard let start, writer.status == .writing else {
            let error = TimeLapseWriter.error(for: writer.error)
            writer.cancelWriting()
            finished(.failure(end == .storageFull ? .storageFull : error))
            return
        }
        let duration = self.end - start
        appendWaitingSound()
        picture.markAsFinished()
        sound?.markAsFinished()
        // Without `endSession(atSourceTime:)`: the session ends with its last sample anyway
        // (`AVAssetWriter.h`), no sound is written past the picture, and that call ends the app when the
        // writer fails during it (`TimeLapseWriter.finish(end:_:)`).
        writer.finishWriting { [self] in
            // A file that is no longer there is no recording, although the writer completed it.
            guard writer.status == .completed, let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize else {
                finished(.failure(TimeLapseWriter.error(for: writer.error)))
                return
            }
            finished(.success(RecordedMovie(url: url, duration: duration.seconds, byteCount: Int64(size), systemEnd: end)))
        }
    }
}
