import Foundation

/// How loud the sound being recorded was in one short stretch, for each channel.
///
/// Stability: stable since 1.3.
///
/// A level is the loudest single sample of the stretch, in decibels below full scale (dBFS): 0 is
/// the loudest a file can hold, and every quieter sample is negative. Every sample is measured, so
/// a clip of one sample is not missed. Nothing of the sound itself is kept.
public struct SoundLevels: Equatable, Sendable {
    /// The level reported for silence, in dBFS: below the noise of 16-bit sound (about -96 dBFS).
    public static let silence = -120.0

    /// Each channel's loudest sample, in dBFS, from ``silence`` to 0; one for mono, two for stereo.
    public let peaks: [Double]

    /// Whether any channel reached full scale, where louder sound is cut off.
    public let isClipping: Bool

    /// Describes one stretch of sound.
    ///
    /// - Parameters:
    ///   - peaks: Each channel's loudest sample, in dBFS. Kept from ``silence`` to 0; a value that
    ///     isn't a number reads as silence.
    ///   - isClipping: Whether any channel reached full scale.
    public init(peaks: [Double], isClipping: Bool) {
        self.peaks = peaks.map { $0.isNaN ? Self.silence : min(max($0, Self.silence), 0) }
        self.isClipping = isClipping
    }

    /// Converts a sample's size to dBFS.
    ///
    /// - Parameter magnitude: The sample's distance from 0, where 1 is full scale.
    /// - Returns: The level, never below ``silence``.
    public static func decibels(_ magnitude: Double) -> Double {
        guard magnitude > 0 else { return silence }
        return max(20 * log10(magnitude), silence)
    }
}

/// What the level meter says in words, for VoiceOver.
///
/// Stability: stable since 1.3.
public enum SoundLoudness: Equatable, Sendable, CaseIterable {
    /// Below the meter's -12 dBFS mark.
    case normal
    /// At or above the mark: close to the loudest a file can hold.
    case loud
    /// The sound reached full scale since the mark was last cleared.
    case clipping
}

/// The audio level meter (docs/design/release-1.3.md, section 4): each channel's level, a line that
/// stays at the loudest one for two seconds, and a clip mark that stays until it is cleared.
///
/// Stability: stable since 1.3.
public struct SoundMeter: Equatable, Sendable {
    /// One channel's bar.
    public struct Channel: Equatable, Sendable {
        /// The level now, in dBFS.
        public fileprivate(set) var level: Double
        /// The loudest level of the last ``SoundMeter/holdDuration``, in dBFS.
        public fileprivate(set) var held: Double
        /// When ``held`` was reached.
        fileprivate var heldSince: ContinuousClock.Instant
    }

    /// How long the peak line stays at the loudest level.
    public static let holdDuration = Duration.seconds(2)

    /// The meter's first mark, in dBFS; the second is 0, the end of the bar.
    public static let mark = -12.0

    /// The level at the empty end of a bar, in dBFS. Quieter sound shows an empty bar.
    public static let floor = -60.0

    /// The most bars drawn. A microphone with more channels shows one bar of its loudest.
    public static let maximumBars = 2

    /// The bars: none before the first sound, one for mono, two for stereo.
    public private(set) var channels: [Channel] = []

    /// Whether the sound clipped since ``clearClipping()``. An interface keeps saying "Clipped"
    /// while it is `true`: a short clip isn't missed.
    public private(set) var isClipped = false

    /// Creates an empty meter.
    public init() {}

    /// Creates a meter that shows one stretch of sound, for previews and tests of an interface.
    ///
    /// - Parameter levels: The levels.
    public init(levels: SoundLevels) {
        show(levels, at: .now)
    }

    /// The meter in words.
    public var loudness: SoundLoudness {
        if isClipped { return .clipping }
        return channels.contains { $0.level >= Self.mark } ? .loud : .normal
    }

    /// Shows a new stretch of sound.
    ///
    /// - Parameters:
    ///   - levels: The levels.
    ///   - instant: Now, on the monotonic clock.
    mutating func show(_ levels: SoundLevels, at instant: ContinuousClock.Instant) {
        var peaks = levels.peaks
        if peaks.count > Self.maximumBars, let loudest = peaks.max() { peaks = [loudest] }
        // Another microphone can have other channels: its bars start anew.
        let previous = channels.count == peaks.count ? channels : []
        channels = peaks.enumerated().map { index, peak in
            guard previous.indices.contains(index), previous[index].held > peak,
                previous[index].heldSince.duration(to: instant) < Self.holdDuration
            else { return Channel(level: peak, held: peak, heldSince: instant) }
            return Channel(level: peak, held: previous[index].held, heldSince: previous[index].heldSince)
        }
        if levels.isClipping { isClipped = true }
    }

    /// Removes the clip mark.
    mutating func clearClipping() {
        isClipped = false
    }

    /// Where a level falls on a bar.
    ///
    /// - Parameter level: The level, in dBFS.
    /// - Returns: From 0, the empty end at ``floor``, to 1, full scale.
    public static func fraction(of level: Double) -> Double {
        min(max((level - floor) / -floor, 0), 1)
    }
}
