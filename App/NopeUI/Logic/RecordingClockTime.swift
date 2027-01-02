import Foundation

// The elapsed time of a recording (docs/design/release-1.3.md, section 2, "Elapsed time"). App
// logic under the coverage gate (App/NopeUI/Logic/).

/// How long a recording has run, for the clock above the picture.
enum RecordingClockTime {
    /// The whole seconds between two moments; never less than 0.
    ///
    /// - Parameters:
    ///   - start: When the recording started.
    ///   - now: Now.
    /// - Returns: The elapsed time, without the part of a second.
    static func elapsed(since start: ContinuousClock.Instant, now: ContinuousClock.Instant) -> Duration {
        .seconds(max(start.duration(to: now).components.seconds, 0))
    }

    /// The time as the clock shows it, such as "0:01:05".
    ///
    /// - Parameters:
    ///   - elapsed: The elapsed time.
    ///   - locale: The locale; the person's by default.
    /// - Returns: Hours, minutes and seconds.
    static func shown(_ elapsed: Duration, locale: Locale = .autoupdatingCurrent) -> String {
        elapsed.formatted(.time(pattern: .hourMinuteSecond).locale(locale))
    }

    /// The time as VoiceOver reads it, such as "1 minute, 5 seconds".
    ///
    /// - Parameters:
    ///   - elapsed: The elapsed time.
    ///   - locale: The locale; the person's by default.
    /// - Returns: The time in words.
    static func spoken(_ elapsed: Duration, locale: Locale = .autoupdatingCurrent) -> String {
        elapsed.formatted(.units(allowed: [.hours, .minutes, .seconds], width: .wide).locale(locale))
    }
}
