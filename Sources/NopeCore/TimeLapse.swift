import Foundation

/// A time-lapse: one frame every while, each written as the camera gave it into a file that plays
/// at a usual rate (decision V17). Nothing is merged or averaged between frames.
///
/// Stability: stable since 1.3.
public struct TimeLapse: Equatable, Sendable {
    /// The seconds between two frames, or `nil` when the app spaces them by how long the recording
    /// gets (``TimeLapseSchedule``).
    public let interval: Double?

    /// The frames the file plays each second.
    public let playbackRate: Int

    /// Creates a time-lapse.
    ///
    /// - Parameters:
    ///   - interval: See ``interval``.
    ///   - playbackRate: See ``playbackRate``.
    public init(interval: Double?, playbackRate: Int) {
        self.interval = interval
        self.playbackRate = playbackRate
    }

    /// The time-lapse a person's settings ask for.
    ///
    /// - Parameter settings: The settings.
    /// - Returns: `nil` while Time-lapse is off.
    init?(_ settings: VideoSettings) {
        guard settings.isTimeLapse else { return nil }
        self.init(interval: settings.timeLapseInterval, playbackRate: settings.timeLapsePlaybackRate)
    }
}

/// Which of a finished recording's frames its file keeps, and how fast they play: how an automatic
/// time-lapse becomes evenly spaced.
///
/// Stability: stable since 1.3.
public struct MovieFrameSelection: Equatable, Sendable {
    /// The frames to keep, counted from 0 in the order they play, rising.
    public let frames: [Int]

    /// The frames played each second.
    public let playbackRate: Int

    /// Creates a selection.
    ///
    /// - Parameters:
    ///   - frames: See ``frames``.
    ///   - playbackRate: See ``playbackRate``.
    public init(frames: [Int], playbackRate: Int) {
        self.frames = frames
        self.playbackRate = playbackRate
    }

    /// How long the kept frames play, in seconds.
    public var duration: Double { Double(frames.count) / Double(max(playbackRate, 1)) }
}

/// Decides which of the camera's frames a time-lapse takes.
///
/// Time is divided into slots of one interval, the first at the first frame. Each slot takes one
/// frame: the first the camera gives from half a frame before the slot's time. When no frame could
/// be taken during a slot, the slot stays empty; no frame is taken twice or made up.
///
/// With an automatic interval the slots are ``automaticInterval`` apart at first. Each time
/// ``automaticFrameLimit`` evenly spaced frames are reached, the spacing doubles. The frames taken
/// earlier are then too close together, so at the end ``selection`` names those that keep the last
/// spacing. However long the recording, it holds 600 to 1,200 frames, 20 to 40 seconds at 30
/// frames a second; one shorter than ten minutes keeps every frame.
@_spi(NopeInternals) public struct TimeLapseSchedule: Equatable, Sendable {
    /// The seconds between frames an automatic time-lapse starts with: the shortest interval a
    /// person can choose.
    static let automaticInterval = VideoSettings.timeLapseIntervalRange.lowerBound

    /// The evenly spaced frames at which an automatic time-lapse doubles its spacing.
    static let automaticFrameLimit = 1200

    /// What is recorded.
    private let timeLapse: TimeLapse

    /// How much before its slot's time a frame may come, in seconds: half a camera frame, so the
    /// nearest frame is taken.
    private let tolerance: Double

    /// The slots between two frames: 1, or a power of two in a long automatic time-lapse.
    private var step = 1

    /// The next slot that wants a frame.
    private var nextSlot = 0

    /// The slot of each frame taken, for an automatic time-lapse only: a fixed one needs none.
    private var slots: [Int] = []

    /// The evenly spaced frames so far, for an automatic time-lapse only.
    private var evenlySpacedCount = 0

    /// The slots left empty between two frames, for a fixed interval only.
    private var emptySlots = 0

    /// The number of frames taken.
    public private(set) var count = 0

    /// Creates the schedule of one recording.
    ///
    /// - Parameters:
    ///   - timeLapse: What is recorded.
    ///   - cameraFrameRate: The frames the camera gives each second.
    public init(_ timeLapse: TimeLapse, cameraFrameRate: VideoFrameRate) {
        self.timeLapse = timeLapse
        tolerance = 0.5 / cameraFrameRate.framesPerSecond
    }

    /// Whether a frame of the camera is due.
    ///
    /// - Parameter seconds: The frame's time since the first frame of the recording.
    /// - Returns: `true` when the frame should be written; call ``take(at:)`` once it was.
    public func isDue(at seconds: Double) -> Bool {
        slot(at: seconds) >= nextSlot
    }

    /// Notes that a frame was written.
    ///
    /// - Parameter seconds: The frame's time since the first frame of the recording.
    public mutating func take(at seconds: Double) {
        let slot = slot(at: seconds)
        count += 1
        emptySlots += slot - nextSlot
        nextSlot = slot + step
        guard timeLapse.interval == nil else { return }
        slots.append(slot)
        evenlySpacedCount += 1
        if evenlySpacedCount >= Self.automaticFrameLimit {
            step *= 2
            nextSlot = (slot / step + 1) * step
            evenlySpacedCount = slots.count { $0.isMultiple(of: step) }
        }
    }

    /// The frames to keep of those taken, or `nil` when all of them are.
    public var selection: MovieFrameSelection? {
        guard step > 1 else { return nil }
        return MovieFrameSelection(
            frames: slots.indices.filter { slots[$0].isMultiple(of: step) }, playbackRate: timeLapse.playbackRate)
    }

    /// The frames missing between the first and the last taken: slots during which none could be. In an
    /// automatic time-lapse, of those at the last spacing.
    public var missedCount: Int {
        guard timeLapse.interval == nil else { return emptySlots }
        guard let last = slots.last(where: { $0.isMultiple(of: step) }) else { return 0 }
        return max(last / step + 1 - evenlySpacedCount, 0)
    }

    /// The latest slot that has begun, of those that take a frame.
    ///
    /// - Parameter seconds: A time since the first frame.
    /// - Returns: The slot.
    private func slot(at seconds: Double) -> Int {
        let interval = max(timeLapse.interval ?? Self.automaticInterval, VideoSettings.timeLapseIntervalRange.lowerBound)
        let slot = Int((max(seconds + tolerance, 0) / interval).rounded(.down))
        return slot - slot % step
    }
}
