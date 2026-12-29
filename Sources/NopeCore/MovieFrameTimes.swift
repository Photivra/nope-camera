import Foundation

/// When the frames of a movie's picture play, as the file itself says, and from that how many the
/// camera or the app left out.
///
/// A camera at a fixed rate gives each frame its time. A frame that never reached the file leaves a
/// gap there, whoever wrote it: iOS's movie output or the app. The movie output reports no dropped
/// frames, so the finished file is the one place that shows them for every format.
///
/// Frames missing at the end leave no gap: the last frame that was written is shown until the sound
/// ends, so a much too long last frame counts too (``shortestFreezeAtTheEnd``).
///
/// It finds only what the file shows. Frames missing before the first one leave no trace.
/// **Assumption:** that iOS's movie output leaves a gap for every frame it drops, and none otherwise, is
/// supported by one recording only (docs/TESTING.md, "Dropped frames on a device").
///
/// Where a recording was paused, the system may leave a gap of its own between the two parts it
/// joins, so one gap near each pause isn't counted. A frame dropped just there may then go unsaid,
/// which is better than taking a pause for a fault.
struct MovieFrameTimes: Equatable, Sendable {
    /// Neighboring frames with the same value: a duration, or an offset.
    struct Run: Equatable, Sendable {
        /// How many frames.
        let count: Int
        /// The value of each, in the track's time scale.
        let value: Int

        /// Creates a run.
        ///
        /// - Parameters:
        ///   - count: How many frames.
        ///   - value: The value of each, in the track's time scale.
        init(count: Int, value: Int) {
            self.count = count
            self.value = value
        }
    }

    /// The most frames looked at: more than nine hours at 120 frames a second.
    static let maximumFrames = 1 << 22

    /// How far from a pause its gap may lie, in seconds. The camera notes the pause by the length recorded
    /// so far, which needn't be the last frame's own time. The value is a choice, not a measurement
    /// (docs/TESTING.md, "Pause and resume on a device").
    static let pauseTolerance = 0.5

    /// How much too long the last frame must last before the frames after it count as missing, in
    /// seconds. Where a recording ends isn't tied to a frame, so the last one may last a little longer
    /// without a fault. The value is a choice, not a measurement. Measured is one case:
    /// on an iPhone 18 Pro, on 2026-12-29, a ProRes video on a slow drive ended with a frame that lasted
    /// 25 frame times (docs/TESTING.md, "Dropped frames on a device").
    static let shortestFreezeAtTheEnd = 0.1

    /// The units of time in a second.
    let timescale: Int
    /// How long each frame lasts, in the order they are decoded (ISO/IEC 14496-12, 8.6.1.2, `stts`).
    let durations: [Run]
    /// How much later than it is decoded each frame is shown, or `nil` when they are shown in that
    /// order (8.6.1.3, `ctts`).
    let offsets: [Run]?
    /// The time the movie starts at, or `nil` for the first frame (8.6.6, `elst`).
    let start: Int?

    /// Creates the times.
    ///
    /// - Parameters:
    ///   - timescale: The units of time in a second.
    ///   - durations: How long each frame lasts, in the order they are decoded.
    ///   - offsets: How much later than it is decoded each frame is shown, or `nil`.
    ///   - start: The time the movie starts at, or `nil` for the first frame.
    init(timescale: Int, durations: [Run], offsets: [Run]?, start: Int?) {
        self.timescale = timescale
        self.durations = durations
        self.offsets = offsets
        self.start = start
    }

    /// How many frames are missing after the first.
    ///
    /// A gap counts from one and a half frames on, so the camera's small variations aren't taken for
    /// missing frames. After the last frame they count from ``shortestFreezeAtTheEnd`` on.
    ///
    /// - Parameters:
    ///   - frameRate: The frames the camera gave each second.
    ///   - pauses: Where the recording was paused, in seconds from its start (``RecordedMovie/pauses``). The
    ///     largest gap near each isn't counted. Defaults to none.
    /// - Returns: The count, or `nil` when the times don't say: never take that for none.
    func droppedFrames(frameRate: VideoFrameRate, pauses: [Double] = []) -> Int? {
        guard timescale > 0, let (times, end) = shownTimes() else { return nil }
        let zero = start ?? times[0]
        /// Where each gap begins and ends, in seconds from the start, and the frames that fit in it.
        var gaps: [(range: ClosedRange<Double>, frames: Int)] = []
        /// Notes the frames that fit between two times, when at least the fewest do.
        func add(from earlier: Int, to later: Int, fewest: Int) {
            let frames = Int((Double(later - earlier) * frameRate.framesPerSecond / Double(timescale)).rounded()) - 1
            guard frames >= fewest else { return }
            gaps.append((Double(earlier - zero) / Double(timescale)...Double(later - zero) / Double(timescale), frames))
        }
        for (earlier, later) in zip(times, times.dropFirst()) where later > start ?? .min {
            add(from: earlier, to: later, fewest: 1)
        }
        let fewestAtTheEnd = max(Int((Self.shortestFreezeAtTheEnd * frameRate.framesPerSecond).rounded()), 1)
        add(from: times[times.count - 1], to: end, fewest: fewestAtTheEnd)
        for pause in pauses {
            let near = gaps.indices.filter {
                gaps[$0].range.overlaps(pause - Self.pauseTolerance...pause + Self.pauseTolerance)
            }
            if let largest = near.max(by: { gaps[$0].frames < gaps[$1].frames }) { gaps.remove(at: largest) }
        }
        return gaps.reduce(0) { $0 + $1.frames }
    }

    /// The time each frame is shown at, rising, and when the last one ends.
    ///
    /// - Returns: The times, at least two, and the end, or `nil` for fewer, for more frames than are
    ///   looked at, and when the two tables don't cover the same ones.
    private func shownTimes() -> (times: [Int], end: Int)? {
        guard let count = Self.frameCount(durations), count > 1 else { return nil }
        var times: [Int] = []
        times.reserveCapacity(count)
        var time = 0
        for run in durations {
            for _ in 0..<run.count {
                times.append(time)
                time += run.value
            }
        }
        guard let offsets else { return (times, time) }
        guard Self.frameCount(offsets) == count else { return nil }
        var index = 0
        for run in offsets {
            for _ in 0..<run.count {
                times[index] += run.value
                index += 1
            }
        }
        times.sort()
        // The frames together last as long in this order as in the other.
        return (times, times[0] + time)
    }

    /// The frames a table covers.
    ///
    /// - Parameter runs: The table.
    /// - Returns: The count, or `nil` past ``maximumFrames``.
    private static func frameCount(_ runs: [Run]) -> Int? {
        var count = 0
        for run in runs {
            count += run.count
            guard count <= maximumFrames else { return nil }
        }
        return count
    }

    /// Joins what is known of the two files of one recording.
    ///
    /// - Parameters:
    ///   - first: The frames missing from one, or `nil` when unknown.
    ///   - second: The frames missing from the other, or `nil` when unknown.
    /// - Returns: The higher count. `nil` when one is unknown and nothing is missing from the other, so
    ///   that nobody takes it for none.
    static func most(_ first: Int?, _ second: Int?) -> Int? {
        guard let first, let second else { return [first, second].compactMap(\.self).first { $0 > 0 } }
        return max(first, second)
    }
}
