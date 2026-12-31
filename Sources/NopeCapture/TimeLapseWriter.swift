import AVFoundation
@_spi(NopeInternals) import NopeCore

/// Writes a time-lapse: takes the camera's frames that are due (`TimeLapseSchedule`) and writes
/// each one, as it is or drawn through a look, into a movie that plays them one after the other
/// (decision V17).
///
/// The file is complete only after ``finish(end:_:)``: nothing of a time-lapse survives if the app
/// is closed while it records. No movie fragments are asked for, because the read-back refuses a
/// file that holds any (`MovieAllowlist`), and what the app leaves behind is deleted at the next
/// launch anyway (AGENTS.md, "Photos never linger").
///
/// `@unchecked Sendable`: everything is used from the caller's one queue, apart from the end of
/// `AVAssetWriter.finishWriting`, after which the caller uses nothing.
final class TimeLapseWriter: FrameWriting, @unchecked Sendable {
    /// The free space below which a time-lapse ends, in bytes, so there is room left to finish the
    /// file and for the device to work. A 4K ProRes 422 HQ frame is under 4 MB (Apple ProRes White
    /// Paper, "Target Data Rates").
    static let reservedBytes: Int64 = 200_000_000

    /// The file.
    private let url: URL
    /// Writes the file.
    private let writer: AVAssetWriter
    /// Encodes the frames.
    private let input: AVAssetWriterInput
    /// The frames the file plays each second.
    private let playbackRate: Int
    /// Reads the free space, in bytes; `nil` when unknown.
    private let freeBytes: () -> Int64?
    /// Draws the frames through a look, or `nil` to write them as they are.
    private let drawer: MovieFrameDrawer?
    /// Decides which frames are due.
    private var schedule: TimeLapseSchedule
    /// The camera's time of the first frame written.
    private var start: CMTime?

    /// Starts the file.
    ///
    /// - Parameters:
    ///   - url: Where to write it; no file may be there.
    ///   - timeLapse: What to record.
    ///   - cameraFrameRate: The frames the camera gives each second.
    ///   - settings: The encoder's settings (``videoSettings(_:codec:timeLapse:bitsPerSecond:)``).
    ///   - rotation: How far the picture is turned to be upright, in degrees clockwise.
    ///   - metadata: The items to write into the file.
    ///   - render: Draws a frame through a look, or `nil`, the default, for none.
    ///   - freeBytes: Reads the free space, in bytes; asked for each frame that is due.
    /// - Returns: `nil` when AVFoundation refuses any of it.
    init?(
        _ url: URL, timeLapse: TimeLapse, cameraFrameRate: VideoFrameRate, settings: [String: Any], rotation: Double,
        metadata: [MovieMetadataItem], render: MovieFrameRenderer? = nil, freeBytes: @escaping () -> Int64?
    ) {
        guard let writer = try? AVAssetWriter(outputURL: url, fileType: .mov),
            // Asked first, because an input for settings AVFoundation refuses is an exception.
            writer.canApply(outputSettings: settings, forMediaType: .video),
            case let input = AVAssetWriterInput(mediaType: .video, outputSettings: settings), writer.canAdd(input)
        else { return nil }
        input.expectsMediaDataInRealTime = true
        input.mediaTimeScale = CMTimeScale(timeLapse.playbackRate)
        // The way the phone is held is the track's transform, as in every other recording
        // (docs/plans/1.3.0.md, 3.2): the frames are written as the camera gave them.
        input.transform = CGAffineTransform(rotationAngle: rotation * .pi / 180)
        writer.metadata = MovieMetadataMapping.items(metadata)
        writer.add(input)
        guard writer.startWriting() else { return nil }
        writer.startSession(atSourceTime: .zero)
        self.url = url
        self.writer = writer
        self.input = input
        self.freeBytes = freeBytes
        drawer = render.map { MovieFrameDrawer(render: $0) }
        playbackRate = timeLapse.playbackRate
        schedule = TimeLapseSchedule(timeLapse, cameraFrameRate: cameraFrameRate)
    }

    /// The settings of a time-lapse's encoder: the system's own for the camera's format, changed only
    /// where a time-lapse needs it.
    ///
    /// HEVC frames are never reordered: the encoder would hold camera frames back until later ones
    /// arrive, here seconds later, and the camera has only a few. In an automatic time-lapse each
    /// HEVC frame is also encoded on its own, so that some can be left out at the end
    /// (``FrameSelector``). Every ProRes frame is on its own already.
    ///
    /// - Parameters:
    ///   - recommended: The system's settings
    ///     (`AVCaptureVideoDataOutput.recommendedVideoSettings(forVideoCodecType:assetWriterOutputFileType:)`).
    ///   - codec: The codec.
    ///   - timeLapse: The time-lapse.
    ///   - bitsPerSecond: The data rate to ask for, or `nil` to leave it to the system.
    /// - Returns: The settings.
    static func videoSettings(
        _ recommended: [String: Any], codec: VideoFormat.Codec, timeLapse: TimeLapse, bitsPerSecond: Int?
    ) -> [String: Any] {
        guard codec == .hevc else { return recommended }
        var settings = recommended
        var compression = settings[AVVideoCompressionPropertiesKey] as? [String: Any] ?? [:]
        compression.merge(VideoEncoding.compression(bitsPerSecond: bitsPerSecond, system: recommended) ?? [:]) { $1 }
        compression[AVVideoAllowFrameReorderingKey] = false
        if timeLapse.interval == nil { compression[AVVideoMaxKeyFrameIntervalKey] = 1 }
        settings[AVVideoCompressionPropertiesKey] = compression
        return settings
    }

    /// Writes a frame of the camera if one is due.
    ///
    /// - Parameter frame: The frame.
    /// - Returns: What became of it.
    func append(_ frame: CMSampleBuffer) -> FrameStep {
        guard writer.status == .writing, let step = try? take(frame) else { return .full(nil) }
        return step
    }

    /// Does nothing: a time-lapse has no sound.
    ///
    /// - Parameter sound: Unused.
    func append(sound: CMSampleBuffer) {}

    /// Writes a frame of the camera if one is due and the encoder is ready.
    ///
    /// - Parameter frame: The frame.
    /// - Returns: What became of it.
    /// - Throws: An error when the frame is due and can't be drawn or written.
    private func take(_ frame: CMSampleBuffer) throws -> FrameStep {
        let time = frame.presentationTimeStamp
        let seconds = (time - (start ?? time)).seconds
        guard seconds.isFinite, schedule.isDue(at: seconds) else { return .skipped }
        if let free = freeBytes(), free < Self.reservedBytes { return .full(.storageFull) }
        guard input.isReadyForMoreMediaData else { return .skipped }
        // One pool per frame: a drawn 4K frame is about 25 MB.
        try autoreleasepool {
            let picture = try drawer?.drawn(frame) ?? frame
            try SystemMovieRewriter.require(input.append(picture.timed(asFrame: schedule.count, rate: playbackRate)))
        }
        start = start ?? time
        schedule.take(at: seconds)
        return .written
    }

    /// Completes the file.
    ///
    /// - Parameters:
    ///   - end: Why the camera ended it by itself, or `nil` when it was asked to stop.
    ///   - finished: Called once on a queue of AVFoundation's, with the recording, or why there is
    ///     none. The caller deletes the file then.
    func finish(end: RecordingEnd?, _ finished: @escaping @Sendable (Result<RecordedMovie, RecordingError>) -> Void) {
        guard schedule.count > 0, writer.status == .writing else {
            let error = Self.error(for: writer.error)
            writer.cancelWriting()
            finished(.failure(end == .storageFull ? .storageFull : error))
            return
        }
        let duration = CMTime(value: CMTimeValue(schedule.count), timescale: CMTimeScale(playbackRate))
        input.markAsFinished()
        // Without `endSession(atSourceTime:)`: every frame has its own duration, so the session ends
        // with the last one anyway (`AVAssetWriter.h`), and that call ends the app when the writer
        // fails during it.
        writer.finishWriting { [self] in
            // A file that is no longer there is no recording, although the writer completed it.
            guard writer.status == .completed, let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize else {
                finished(.failure(Self.error(for: writer.error)))
                return
            }
            finished(
                .success(
                    RecordedMovie(
                        url: url, duration: duration.seconds, byteCount: Int64(size), systemEnd: end,
                        selection: schedule.selection, missedFrames: schedule.missedCount)))
        }
    }

    /// What the writer's error means for the recording.
    ///
    /// - Parameter error: AVFoundation's error, or `nil`.
    /// - Returns: `storageFull` when the disk is full, otherwise `recordingFailed`.
    static func error(for error: (any Error)?) -> RecordingError {
        guard let error, SystemMovieRewriter.recordingError(for: error as NSError) == .storageFull else {
            return .recordingFailed
        }
        return .storageFull
    }
}
