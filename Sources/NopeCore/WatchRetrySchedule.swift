import Foundation

/// When the Apple Watch app asks the iPhone app for its status again while it hasn't reached the
/// camera (issue #170; docs/design/release-1.1.md, 26.4): after 1, 2 and 4 seconds, and then
/// every 5 seconds.
///
/// ``WatchRemote/keepAsking()`` waits on these delays with the model's ``NopeClock``, so the
/// schedule is tested with a clock the test moves. The schedule starts again from its first delay
/// each time the asking starts again (the phone answered, or the app was inactive in between).
///
/// Battery rule (AGENTS.md, "Battery"): the asking runs only while the watch shows Connecting or
/// that it can't reach the phone and its app is active, so it never runs with the screen off or
/// once the phone has answered.
///
/// ```swift
/// var schedule = WatchRetrySchedule()
/// schedule.nextDelay()  // 1 s, then 2 s, 4 s, 5 s, 5 s, …
/// ```
public struct WatchRetrySchedule: Equatable, Sendable {
    /// The first delays, in order: 1, 2 and 4 seconds, so a phone that is just slow to answer is
    /// reached quickly (design, 26.4).
    public static let firstDelays: [Duration] = [.seconds(1), .seconds(2), .seconds(4)]

    /// The delay after the first ones: every 5 seconds, for as long as the asking runs (design,
    /// 26.4).
    public static let steadyDelay = Duration.seconds(5)

    /// How many delays were given since the schedule started.
    public private(set) var given = 0

    /// Creates a schedule at its first delay.
    public init() {}

    /// The delay before the next request, which moves the schedule on.
    ///
    /// - Returns: 1, 2 and 4 seconds for the first three requests, then 5 seconds each.
    public mutating func nextDelay() -> Duration {
        defer { given += 1 }
        return given < Self.firstDelays.count ? Self.firstDelays[given] : Self.steadyDelay
    }
}
