import Foundation
@_spi(NopeInternals) import NopeCore

/// Turns the sound's buffers, about fifty a second, into the level meter's updates.
///
/// Every buffer counts: an update holds the loudest sample since the last one, so a clip between
/// two updates isn't missed.
struct SoundAccumulator: Sendable {
    /// The shortest time between two updates, in seconds: ten a second, enough for a bar that
    /// follows speech.
    static let normalInterval = 0.1

    /// The shortest time in Low Power Mode or at a serious heat level, in seconds.
    static let reducedInterval = 0.2

    /// Each channel's loudest sample since the last update.
    private var magnitudes: [Double] = []

    /// Whether the sound clipped since the last update.
    private var isClipping = false

    /// Decides when an update is due.
    private var limiter = RateLimiter()

    /// Creates an accumulator whose first buffer makes an update.
    init() {}

    /// The shortest time between two updates (AGENTS.md, "Battery").
    ///
    /// - Parameters:
    ///   - isLowPowerMode: Whether Low Power Mode is on.
    ///   - heat: The device's heat level.
    /// - Returns: The time in seconds, or `nil` when nothing should update.
    static func interval(isLowPowerMode: Bool, heat: HeatLevel) -> Double? {
        switch heat {
        case .critical: nil
        case .serious: reducedInterval
        case .nominal, .fair: isLowPowerMode ? reducedInterval : normalInterval
        }
    }

    /// Adds one buffer.
    ///
    /// - Parameters:
    ///   - peaks: The buffer's loudest samples.
    ///   - time: Now, in seconds on any steady clock.
    ///   - interval: The shortest time between two updates, or `nil` for none.
    /// - Returns: The levels since the last update, when one is due.
    mutating func add(_ peaks: SoundPeaks, at time: Double, interval: Double?) -> SoundLevels? {
        // Another microphone can have other channels.
        magnitudes =
            magnitudes.count == peaks.magnitudes.count
            ? zip(magnitudes, peaks.magnitudes).map { max($0, $1) } : peaks.magnitudes
        isClipping = isClipping || peaks.isClipping
        guard limiter.shouldPass(at: time, interval: interval) else { return nil }
        defer {
            magnitudes = []
            isClipping = false
        }
        return SoundLevels(peaks: magnitudes.map(SoundLevels.decibels), isClipping: isClipping)
    }
}

/// Keeps the sound in the headphones close to the picture: what can't be played soon is left out
/// rather than played late. The recording is never affected.
struct SoundMonitorQueue: Sendable {
    /// The most sound waiting to be played, in seconds: a few buffers, so an uneven delivery isn't
    /// heard. A tool setting; VD6 measures the delay (docs/TESTING.md).
    static let longestWait = 0.1

    /// The sound waiting to be played, in seconds.
    private(set) var waiting = 0.0

    /// Creates an empty queue.
    init() {}

    /// Asks to play a buffer.
    ///
    /// - Parameter seconds: Its length.
    /// - Returns: `false` when it would be late: leave it out.
    mutating func add(_ seconds: Double) -> Bool {
        guard seconds > 0, waiting + seconds <= Self.longestWait else { return false }
        waiting += seconds
        return true
    }

    /// Records that a buffer was played.
    ///
    /// - Parameter seconds: Its length.
    mutating func played(_ seconds: Double) {
        waiting = max(waiting - seconds, 0)
    }
}
