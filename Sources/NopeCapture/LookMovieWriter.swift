import AVFoundation
import Foundation
@_spi(NopeInternals) import NopeCore

/// Writes a video with a look while the camera records it: draws each of the camera's frames through
/// the look (``MovieFrameDrawer``), encodes it in the format's codec (HEVC, or a ProRes 422 codec for
/// standard video in ProRes), and writes the microphone's sound beside it (the maintainer's decisions
/// of 2026-12-25 and 2026-12-28; group VP of docs/plans/1.3.0.md).
///
/// The picture is encoded once, from the camera's own frame, so the look costs no second compression.
/// A frame that can't be drawn, or that comes while the encoder is busy, is left out and the one
/// before it stays longer: the video keeps its length and its sound in step.
///
/// While the recording is paused nothing is written. The first frame after it takes the place right
/// after the last one before it, and every later frame and sound moves by as much, so the file has no
/// gap and the two stay in step. Sound is kept or left out in the parts the microphone gives, so up to
/// one part on each side of a pause may be silent.
///
/// As a time-lapse, the file is complete only after ``finish(end:_:)``, and no movie fragments are
/// asked for (``TimeLapseWriter``).
///
/// `@unchecked Sendable`: everything is used from the caller's one queue, apart from the end of
/// `AVAssetWriter.finishWriting`, after which the caller uses nothing.
final class LookMovieWriter: FrameWriting, @unchecked Sendable {
    /// The parts a frame's time is divided into, so that the camera's small variations are kept.
    private static let timescalePerFrame = 100
    /// How long frames may fail to be drawn, in seconds, before the recording ends.
    private static let longestFailure = 1.0

    /// The file.
    private let url: URL
    /// Writes the file.
    private let writer: AVAssetWriter
    /// Encodes the frames.
    private let picture: AVAssetWriterInput
    /// Encodes the sound, or `nil` for a video without sound.
    private let sound: AVAssetWriterInput?
    /// Draws the frames, or `nil` to write them as they are.
    private let drawer: MovieFrameDrawer
    /// The frames the camera gives each second.
    private let frameRate: VideoFrameRate
    /// Reads the free space, in bytes; `nil` when unknown.
    private let freeBytes: () -> Int64?
    /// The camera's time of the first frame written, and the file's: the two are the same until a pause.
    private var start: CMTime?
    /// Where the last frame written ends.
    private var end = CMTime.zero
    /// The sound that ends after the last frame written: it is heard before the camera has its picture.
    private var waiting: [CMSampleBuffer] = []
    /// Whether the recording is paused.
    private var isPaused = false
    /// Whether the next frame is the first after a pause.
    private var joins = false
    /// How much earlier the file's time is than the camera's: the time left out by pauses.
    private var shift = CMTime.zero
    /// Where the last pause is in the file: sound that began before it was heard during the pause.
    private var joint: CMTime?
    /// The sound heard after a pause before its first frame came, at the camera's time.
    private var early: [CMSampleBuffer] = []
    /// The frames taken so far, by which the free space is read about once a second.
    private var taken = 0
    /// How many frames in a row couldn't be drawn.
    private var failures = 0
    /// When the first of them was given to the drawer, in seconds.
    private var failingSince = 0.0
    /// Reads the time, in seconds, on a clock that only goes forward.
    private let now: () -> Double

    /// Starts the file.
    ///
    /// - Parameters:
    ///   - url: Where to write it; no file may be there.
    ///   - render: Draws a frame through the look.
    ///   - settings: The picture's encoder settings
    ///     (``MovieFrameDrawer/videoSettings(_:codec:bitsPerSecond:)``).
    ///   - soundSettings: The sound's settings to try, in order: the first AVFoundation takes is used.
    ///     None for a video without sound.
    ///   - frameRate: The frames the camera gives each second.
    ///   - rotation: How far the picture is turned to be upright, in degrees clockwise.
    ///   - metadata: The items to write into the file.
    ///   - copiesFrames: Whether each frame is copied first and drawn from the copy
    ///     (``VideoSessionConfiguration/copiesFramesToDraw``). Defaults to `false`.
    ///   - freeBytes: Reads the free space, in bytes; asked for about once a second.
    ///   - now: Reads the time, in seconds, on a clock that only goes forward. Defaults to the system's.
    ///   - prepare: Called once with the writer, set up and not yet started, to set what only the
    ///     device knows: whether the file goes to Pro Video Storage. Defaults to nothing.
    /// - Returns: `nil` when AVFoundation refuses any of it.
    init?(
        _ url: URL, render: @escaping MovieFrameRenderer, settings: [String: Any], soundSettings: [[String: Any]],
        frameRate: VideoFrameRate, rotation: Double, metadata: [MovieMetadataItem], copiesFrames: Bool = false,
        freeBytes: @escaping () -> Int64?,
        now: @escaping () -> Double = { ProcessInfo.processInfo.systemUptime }, prepare: (AVAssetWriter) -> Void = { _ in }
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
        prepare(writer)
        guard writer.startWriting() else { return nil }
        self.url = url
        self.writer = writer
        self.picture = picture
        self.sound = sound
        self.frameRate = frameRate
        self.freeBytes = freeBytes
        self.now = now
        drawer = MovieFrameDrawer(render: render, copiesFrames: copiesFrames)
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
    /// recorded until then is kept. The GPU may take seconds to give up on a frame (about 5 on an A13 in a
    /// speed test), so the time counts as well as the frames; the one after it is still tried, because the
    /// renderer may recover.
    ///
    /// - Parameter frame: The frame.
    /// - Returns: What became of it.
    func append(_ frame: CMSampleBuffer) -> FrameStep {
        guard writer.status == .writing else { return .full(nil) }
        guard !isPaused else { return .skipped }
        defer { taken += 1 }
        if taken.isMultiple(of: frameRate.countedFrames), let free = freeBytes(), free < TimeLapseWriter.reservedBytes {
            return .full(.storageFull)
        }
        guard picture.isReadyForMoreMediaData else { return .skipped }
        // The picture ends where the last frame does, so each gets a length: the camera needn't give one.
        let length = CMTime(frameAt: frameRate)
        let earlier = joins ? frame.presentationTimeStamp - end : shift
        let begun = now()
        // One pool per frame: a 4K frame is about 25 MB.
        let result = autoreleasepool { try? drawer.drawn(frame).lasting(length, earlierBy: earlier) }
        guard let drawn = result else {
            if failures == 0 { failingSince = begun }
            failures += 1
            let isLong = failures > 1 && now() - failingSince >= Self.longestFailure
            return failures < frameRate.countedFrames && !isLong ? .skipped : .full(.cameraStopped)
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
        if joins {
            joins = false
            shift = earlier
            joint = time
            for sound in early { take(sound) }
            early = []
        }
        appendWaitingSound()
        return .written
    }

    /// Leaves out what comes from now on. Sound that was heard before the pause and arrives after it is
    /// still taken.
    func pause() {
        isPaused = true
        // The time paused is no time without a drawn frame.
        failures = 0
        early = []
        waiting.removeAll { $0.presentationTimeStamp + $0.duration > end }
    }

    /// Goes on with the next frame. Does nothing when nothing is paused.
    func resume() {
        guard isPaused else { return }
        isPaused = false
        joins = start != nil
    }

    /// Writes sound, once the picture has come as far: the two have the same clock, and what was heard
    /// before the first frame or after the last has no place in the video.
    ///
    /// - Parameter sound: The sound.
    func append(sound: CMSampleBuffer) {
        guard self.sound != nil, writer.status == .writing else { return }
        // Its place in the file isn't known before the first frame after the pause.
        guard !joins else { return early.append(sound) }
        take(sound)
        appendWaitingSound()
    }

    /// Moves sound to its place in the file, where it waits for the picture. What was heard during a pause
    /// is left out.
    ///
    /// - Parameter sound: The sound, at the camera's time.
    private func take(_ sound: CMSampleBuffer) {
        let moved = try? (shift == .zero ? sound : sound.earlier(by: shift))
        waiting += [moved].compactMap(\.self).filter { sound in
            let isAfterPause = joint.map { sound.presentationTimeStamp >= $0 } ?? true
            return isAfterPause && (!isPaused || sound.presentationTimeStamp + sound.duration <= end)
        }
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
