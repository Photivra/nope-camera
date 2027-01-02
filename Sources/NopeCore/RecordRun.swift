import Foundation

/// The counter behind ``VideoSettings/TimecodeSource/recordRun``: where the next recording's timecode
/// starts, which is where the last saved recording ended.
///
/// Stability: stable since 1.3.
///
/// ``NopeSettings/recordRun`` keeps it on the device. ``VideoModel/recordRun`` is the one the camera
/// counts on from, and moves on when a recording has been saved:
///
/// ```swift
/// await model.send(.video(.setRecordRun(settings.recordRun)))
/// // When model.video.recordRun changes:
/// settings.setRecordRun(model.video.recordRun)
/// ```
///
/// Privacy: it holds no date and no time of day, only how much was recorded since it was last set to zero.
public struct RecordRun: Equatable, Sendable {
    /// The timecode after the last frame of the last saved recording, at that recording's frame rate.
    let end: MovieTimecode

    /// Creates a counter.
    ///
    /// - Parameter end: See ``end``.
    init(end: MovieTimecode) {
        self.end = end
    }

    /// The counter at 00:00:00:00, as before the first recording.
    public static let zero = RecordRun(end: MovieTimecode(frameNumber: 0, frameRate: 30))

    /// The first timecode of the next recording.
    ///
    /// At the frame rate of the last recording it is the number after its last one. Another rate counts
    /// frames differently, so there it is the start of the next second that has no number used yet.
    ///
    /// - Parameter frameRate: The next recording's frame rate (``VideoPlan/fileFrameRate``).
    /// - Returns: The timecode. It starts again at zero after 24 hours.
    public func start(at frameRate: VideoFrameRate) -> MovieTimecode {
        guard frameRate != end.frameRate else { return end }
        let second = end.secondOfDay
        let isUnused = MovieTimecode(startOfSecond: second, frameRate: end.frameRate) == end
        return MovieTimecode(startOfSecond: isUnused ? second : second + 1, frameRate: frameRate)
    }

    /// The counter after a recording was saved.
    ///
    /// - Parameters:
    ///   - start: The recording's first timecode.
    ///   - seconds: How long its file plays. For a time-lapse that is the length of the finished video,
    ///     so the counter moves on by the frames in the file.
    /// - Returns: The counter. A frame begun counts as a whole one, so no number is used twice.
    static func after(_ start: MovieTimecode, lasting seconds: Double) -> RecordRun {
        // A length read back as 59.99999 s or 60.00001 s is 60 s: a hundredth of a frame isn't a frame.
        let frames = (seconds * start.frameRate.framesPerSecond - 0.01).rounded(.up)
        return RecordRun(
            end: MovieTimecode(frameNumber: start.frameNumber + max(Int(frames), 0), frameRate: start.frameRate))
    }
}

extension RecordRun: Codable {
    /// The stored names.
    private enum CodingKeys: String, CodingKey {
        /// The frames since 00:00:00:00.
        case frameNumber
        /// The frame rate they are counted at.
        case frameRate
    }

    /// Reads a stored counter. A count outside a day is brought inside it.
    ///
    /// - Parameter decoder: The decoder.
    /// - Throws: `DecodingError` when a value is missing or has another type.
    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        end = MovieTimecode(
            frameNumber: try values.decode(Int.self, forKey: .frameNumber),
            frameRate: try values.decode(VideoFrameRate.self, forKey: .frameRate))
    }

    /// Writes the counter.
    ///
    /// - Parameter encoder: The encoder.
    /// - Throws: What the encoder throws.
    public func encode(to encoder: any Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(end.frameNumber, forKey: .frameNumber)
        try values.encode(end.frameRate, forKey: .frameRate)
    }
}
