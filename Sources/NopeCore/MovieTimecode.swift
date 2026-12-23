import Foundation

/// A timecode: hours, minutes, seconds and frames, counted at a whole frame rate without dropped
/// numbers (SMPTE 12M's non-drop count).
///
/// Stability: stable since 1.3.
///
/// A recording holds only its first one, and a player counts on from it.
public struct MovieTimecode: Equatable, Sendable {
    /// The frames counted in each second: the recording's frame rate, at least 1.
    public let frameRate: Int

    /// The frames since 00:00:00:00, always less than a day's.
    public let frameNumber: Int

    /// Creates a timecode from a frame count, which starts again after 24 hours.
    ///
    /// - Parameters:
    ///   - frameNumber: The frames since 00:00:00:00.
    ///   - frameRate: The frame rate; less than 1 counts as 1.
    public init(frameNumber: Int, frameRate: Int) {
        let rate = max(frameRate, 1)
        let day = 24 * 60 * 60 * rate
        self.frameRate = rate
        self.frameNumber = ((frameNumber % day) + day) % day
    }

    /// Creates the timecode of a moment: its time of day in a time zone.
    ///
    /// - Parameters:
    ///   - date: The moment.
    ///   - timeZone: The time zone.
    ///   - frameRate: The frame rate.
    public init(timeOfDay date: Date, in timeZone: TimeZone, frameRate: Int) {
        let time = date.timeIntervalSince1970 + Double(timeZone.secondsFromGMT(for: date))
        let secondOfDay = time - (time / 86_400).rounded(.down) * 86_400
        let whole = secondOfDay.rounded(.down)
        let rate = max(frameRate, 1)
        self.init(frameNumber: Int(whole) * rate + Int((secondOfDay - whole) * Double(rate)), frameRate: rate)
    }

    /// The hours, 0 to 23.
    public var hours: Int { frameNumber / frameRate / 3600 }
    /// The minutes, 0 to 59.
    public var minutes: Int { frameNumber / frameRate / 60 % 60 }
    /// The seconds, 0 to 59.
    public var seconds: Int { frameNumber / frameRate % 60 }
    /// The frames, from 0 to one less than ``frameRate``.
    public var frames: Int { frameNumber % frameRate }

    /// The timecode a while later.
    ///
    /// - Parameter elapsed: The time passed; less than none counts as none.
    /// - Returns: The timecode, which starts again after 24 hours.
    public func advanced(by elapsed: Duration) -> MovieTimecode {
        let parts = max(elapsed, .zero).components
        let part = Int(Double(parts.attoseconds) / 1e18 * Double(frameRate))
        return MovieTimecode(
            frameNumber: frameNumber + Int(parts.seconds % 86_400) * frameRate + part, frameRate: frameRate)
    }

    /// The timecode as cameras show it: `01:30:15:07`.
    public var text: String {
        [hours, minutes, seconds, frames].map { $0 < 10 ? "0\($0)" : "\($0)" }.joined(separator: ":")
    }
}

/// How a timecode track counts and where it starts, as the read-back found it.
@_spi(NopeInternals) public struct MovieTimecodeTrack: Equatable, Sendable {
    /// The number of frames counted in each second.
    public let frameRate: Int
    /// The number of samples: one, for a timecode without a break.
    public let sampleCount: Int
    /// The first sample's frame number.
    public let firstFrame: Int

    /// Creates a description.
    ///
    /// - Parameters:
    ///   - frameRate: See ``frameRate``.
    ///   - sampleCount: See ``sampleCount``.
    ///   - firstFrame: See ``firstFrame``.
    init(frameRate: Int, sampleCount: Int, firstFrame: Int) {
        self.frameRate = frameRate
        self.sampleCount = sampleCount
        self.firstFrame = firstFrame
    }

    /// Creates the description a file must have for a timecode.
    ///
    /// - Parameter timecode: The timecode.
    init(_ timecode: MovieTimecode) {
        self.init(frameRate: timecode.frameRate, sampleCount: 1, firstFrame: timecode.frameNumber)
    }
}
