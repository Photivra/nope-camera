import Foundation

/// A timecode: hours, minutes, seconds and frames.
///
/// Stability: stable since 1.3.
///
/// At a whole frame rate and at 23.98 every number is used (SMPTE ST 12-1's non-drop count). At 23.98,
/// where a second of timecode has 24 frames and so lasts 1.001 s, the count falls behind the clock by
/// 3.6 s an hour. At 29.97 and 59.94 it is drop-frame timecode: the first 2 or 4 frame numbers of every
/// minute but each tenth are left out, so the count stays within 0.2 s of the clock through the
/// day. No frame of the video is dropped, only numbers.
///
/// A recording holds only its first one, and a player counts on from it.
public struct MovieTimecode: Equatable, Sendable {
    /// The recording's frame rate.
    public let frameRate: VideoFrameRate

    /// The frames since 00:00:00:00, always less than a day's. Numbers that drop-frame timecode leaves
    /// out aren't counted, as in the file (Apple's Technical Note TN2310).
    public let frameNumber: Int

    /// Creates a timecode from a frame count, which starts again after 24 hours.
    ///
    /// - Parameters:
    ///   - frameNumber: The frames since 00:00:00:00.
    ///   - frameRate: The frame rate.
    public init(frameNumber: Int, frameRate: VideoFrameRate) {
        let day = Self.framesPerTenMinutes(at: frameRate) * 6 * 24
        self.frameRate = frameRate
        self.frameNumber = ((frameNumber % day) + day) % day
    }

    /// Creates the timecode of a moment: its time of day in a time zone.
    ///
    /// - Parameters:
    ///   - date: The moment.
    ///   - timeZone: The time zone.
    ///   - frameRate: The frame rate.
    public init(timeOfDay date: Date, in timeZone: TimeZone, frameRate: VideoFrameRate) {
        let time = date.timeIntervalSince1970 + Double(timeZone.secondsFromGMT(for: date))
        let secondOfDay = time - (time / 86_400).rounded(.down) * 86_400
        if frameRate.usesDropFrameTimecode {
            self.init(frameNumber: Int(secondOfDay * frameRate.framesPerSecond), frameRate: frameRate)
        } else {
            // The clock's own second, also at 23.98, whose count then runs slower than the clock.
            let whole = secondOfDay.rounded(.down), counted = frameRate.countedFrames
            self.init(
                frameNumber: Int(whole) * counted + Int((secondOfDay - whole) * Double(counted)), frameRate: frameRate)
        }
    }

    /// Creates the first timecode of a second.
    ///
    /// It has frame 0, except where drop-frame timecode leaves that number out: `00:01:00;02`.
    ///
    /// - Parameters:
    ///   - second: The seconds since 00:00:00:00, 0 or more; a day's starts again at zero.
    ///   - frameRate: The frame rate.
    init(startOfSecond second: Int, frameRate: VideoFrameRate) {
        // The numbers left out up to this second's own: two or four in every minute but each tenth.
        let minutes = second / 60, droppedMinutes = minutes - minutes / 10
        let startsLate = second % 60 == 0 && minutes % 10 != 0
        self.init(
            frameNumber: second * frameRate.countedFrames
                - Self.droppedNumbers(at: frameRate) * (droppedMinutes - (startsLate ? 1 : 0)),
            frameRate: frameRate)
    }

    /// Whether frame numbers are left out so that the timecode stays with the clock.
    public var isDropFrame: Bool { frameRate.usesDropFrameTimecode }

    /// The hours, 0 to 23.
    public var hours: Int { secondOfDay / 3600 }
    /// The minutes, 0 to 59.
    public var minutes: Int { secondOfDay / 60 % 60 }
    /// The seconds, 0 to 59.
    public var seconds: Int { secondOfDay % 60 }
    /// The frames, from 0 to one less than the rate's ``VideoFrameRate/countedFrames``.
    public var frames: Int { shownNumber % frameRate.countedFrames }
    /// The hours, minutes and seconds together, in seconds.
    public var secondOfDay: Int { shownNumber / frameRate.countedFrames }

    /// The timecode a while later.
    ///
    /// - Parameter elapsed: The time passed; less than none counts as none.
    /// - Returns: The timecode, which starts again after 24 hours.
    public func advanced(by elapsed: Duration) -> MovieTimecode {
        let parts = max(elapsed, .zero).components, rate = frameRate.framesPerSecond
        let day = Double(Self.framesPerTenMinutes(at: frameRate) * 6 * 24)
        let passed = (Double(parts.seconds) * rate).truncatingRemainder(dividingBy: day)
        return MovieTimecode(
            frameNumber: frameNumber + Int(passed + Double(parts.attoseconds) / 1e18 * rate), frameRate: frameRate)
    }

    /// The timecode as cameras show it: `01:30:15:07`, or `01:30:15;07` for drop-frame timecode, whose
    /// usual sign is the semicolon.
    public var text: String {
        let parts = [hours, minutes, seconds, frames].map { $0 < 10 ? "0\($0)" : "\($0)" }
        return parts.dropLast().joined(separator: ":") + (isDropFrame ? ";" : ":") + parts[3]
    }

    /// The frame's number with the ones left out before it counted too: what the hours, minutes, seconds
    /// and frames are read from.
    private var shownNumber: Int {
        let dropped = Self.droppedNumbers(at: frameRate), tenMinutes = Self.framesPerTenMinutes(at: frameRate)
        let minute = frameRate.countedFrames * 60 - dropped, rest = frameNumber % tenMinutes
        // The first minute of the ten has all its numbers; each of the nine after it starts late.
        let minutesBegun = max(rest - dropped, 0) / minute
        return frameNumber + dropped * (9 * (frameNumber / tenMinutes) + minutesBegun)
    }

    /// How many numbers a minute leaves out: 2 at 29.97, 4 at 59.94, and none at another rate.
    ///
    /// - Parameter rate: The frame rate.
    /// - Returns: The count.
    private static func droppedNumbers(at rate: VideoFrameRate) -> Int {
        rate.usesDropFrameTimecode ? rate.countedFrames / 15 : 0
    }

    /// The frames in ten minutes of timecode, after which the pattern of numbers left out starts again.
    ///
    /// - Parameter rate: The frame rate.
    /// - Returns: The count, such as 17,982 at 29.97.
    private static func framesPerTenMinutes(at rate: VideoFrameRate) -> Int {
        rate.countedFrames * 600 - 9 * droppedNumbers(at: rate)
    }
}

/// How a timecode track counts and where it starts, as the read-back found it.
@_spi(NopeInternals) public struct MovieTimecodeTrack: Equatable, Sendable {
    /// The number of frames counted in each second.
    public let frameRate: Int
    /// Whether the track says that it is drop-frame timecode.
    public let isDropFrame: Bool
    /// The number of samples: one, for a timecode without a break.
    public let sampleCount: Int
    /// The first sample's frame number.
    public let firstFrame: Int

    /// Creates a description.
    ///
    /// - Parameters:
    ///   - frameRate: See ``frameRate``.
    ///   - isDropFrame: See ``isDropFrame``; `false` by default.
    ///   - sampleCount: See ``sampleCount``.
    ///   - firstFrame: See ``firstFrame``.
    init(frameRate: Int, isDropFrame: Bool = false, sampleCount: Int, firstFrame: Int) {
        self.frameRate = frameRate
        self.isDropFrame = isDropFrame
        self.sampleCount = sampleCount
        self.firstFrame = firstFrame
    }

    /// Creates the description a file must have for a timecode.
    ///
    /// - Parameter timecode: The timecode.
    init(_ timecode: MovieTimecode) {
        self.init(
            frameRate: timecode.frameRate.countedFrames, isDropFrame: timecode.isDropFrame, sampleCount: 1,
            firstFrame: timecode.frameNumber)
    }
}
