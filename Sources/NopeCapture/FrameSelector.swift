import CoreMedia
import NopeCore

/// Passes on the chosen frames of a movie's picture, each with a new time, so they play one after
/// the other at the selection's rate. The frames' bytes are not touched.
///
/// It counts the frames in the order they are stored, which is the order they play in: the writer
/// of a time-lapse never reorders frames, and makes each frame of an automatic one independent of
/// the others (``TimeLapseWriter/videoSettings(_:codec:timeLapse:bitsPerSecond:)``), so any can be left out.
///
/// Not `Sendable`: one copy uses it, from one queue at a time.
final class FrameSelector {
    /// The frames to pass on.
    private let selection: MovieFrameSelection
    /// Gives the next stored sample, or `nil` after the last.
    private let source: () -> CMSampleBuffer?
    /// The frames read so far.
    private var readCount = 0
    /// The frames passed on so far.
    private var keptCount = 0

    /// Whether every chosen frame was passed on.
    var isComplete: Bool { keptCount == selection.frames.count }

    /// Creates a selector.
    ///
    /// - Parameters:
    ///   - selection: The frames to pass on.
    ///   - source: Gives the next stored sample, or `nil` after the last.
    init(_ selection: MovieFrameSelection, source: @escaping () -> CMSampleBuffer?) {
        self.selection = selection
        self.source = source
    }

    /// The next chosen frame with its new time.
    ///
    /// - Returns: `nil` after the last sample of the movie; ``isComplete`` then says whether any is
    ///   missing.
    /// - Throws: Core Media's error when a frame can't be given a new time.
    func next() throws -> CMSampleBuffer? {
        while let sample = source() {
            // A buffer without samples only marks a place in the movie.
            guard sample.numSamples > 0 else { continue }
            readCount += 1
            guard keptCount < selection.frames.count, selection.frames[keptCount] == readCount - 1 else { continue }
            let timed = try sample.timed(asFrame: keptCount, rate: selection.playbackRate)
            keptCount += 1
            return timed
        }
        return nil
    }
}

extension CMTime {
    /// How long one frame lasts, exactly: 1/30 s, or 1001/30000 s at 29.97.
    ///
    /// - Parameter rate: The frame rate.
    init(frameAt rate: VideoFrameRate) {
        self.init(value: CMTimeValue(rate.unitsPerFrame), timescale: CMTimeScale(rate.unitsPerSecond))
    }
}

extension CMSampleBuffer {
    /// The same frame at its place in a file of a fixed rate.
    ///
    /// - Parameters:
    ///   - number: The frame's number in the file, from 0.
    ///   - rate: The file's frame rate.
    /// - Returns: A copy that shares the frame's data.
    /// - Throws: Core Media's error when it refuses the copy.
    func timed(asFrame number: Int, rate: Int) throws -> CMSampleBuffer {
        let timescale = CMTimeScale(rate)
        let timing = CMSampleTimingInfo(
            duration: CMTime(value: 1, timescale: timescale),
            presentationTimeStamp: CMTime(value: CMTimeValue(number), timescale: timescale), decodeTimeStamp: .invalid)
        return try CMSampleBuffer(copying: self, withNewTiming: [timing])
    }

    /// The same frame with this length, at its own time or an earlier one.
    ///
    /// - Parameters:
    ///   - length: How long it lasts.
    ///   - shift: How much earlier it is than its own time.
    /// - Returns: A copy that shares the frame's data.
    /// - Throws: Core Media's error when it refuses the copy.
    func lasting(_ length: CMTime, earlierBy shift: CMTime) throws -> CMSampleBuffer {
        let timing = CMSampleTimingInfo(
            duration: length, presentationTimeStamp: presentationTimeStamp - shift, decodeTimeStamp: .invalid)
        return try CMSampleBuffer(copying: self, withNewTiming: [timing])
    }

    /// The same sound at an earlier time.
    ///
    /// - Parameter shift: How much earlier.
    /// - Returns: A copy that shares the sound's data.
    /// - Throws: Core Media's error when it refuses the copy.
    func earlier(by shift: CMTime) throws -> CMSampleBuffer {
        // Every sample of a buffer of sound lasts as long as the first, so one timing is all of them.
        let timing = CMSampleTimingInfo(
            duration: try sampleTimingInfo(at: 0).duration, presentationTimeStamp: presentationTimeStamp - shift,
            decodeTimeStamp: .invalid)
        return try CMSampleBuffer(copying: self, withNewTiming: [timing])
    }
}
