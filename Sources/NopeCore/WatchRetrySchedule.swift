import Foundation

/// When the Apple Watch app asks the iPhone app for its status again while it hasn't reached the
/// camera (issue #170; docs/design/release-1.1.md, 26.4): after 1, 2 and 4 seconds, and then
/// every 5 seconds, for about 30 seconds in all (``askingTime``); then it stops (decision 144
/// (a), docs/plans/1.1.0-final.md, 3.30).
///
/// ``WatchRemote/keepAsking()`` waits on these delays with the model's ``NopeClock``, so the
/// schedule is tested with a clock the test moves. The schedule starts again from its first delay
/// each time the asking starts again (the phone answered or became reachable, the app was
/// inactive in between, or the person tapped Try Again).
///
/// Battery rule (AGENTS.md, "Battery": no polling, no timers that keep running): the asking runs
/// only while the watch shows Connecting or that it can't reach the phone and its app is active,
/// so it never runs with the screen off or once the phone has answered, and it ends after
/// ``askingTime`` even while the app stays in front.
///
/// ```swift
/// var schedule = WatchRetrySchedule()
/// schedule.nextDelay()  // 1 s, then 2 s, 4 s, 5 s, 5 s, 5 s, 5 s, then nil
/// ```
@_spi(NopeInternals) public struct WatchRetrySchedule: Equatable, Sendable {
    /// The first delays, in order: 1, 2 and 4 seconds, so a phone that is just slow to answer is
    /// reached quickly (design, 26.4).
    public static let firstDelays: [Duration] = [.seconds(1), .seconds(2), .seconds(4)]

    /// The delay after the first ones: every 5 seconds, until ``askingTime`` (design, 26.4).
    public static let steadyDelay = Duration.seconds(5)

    /// How long the asking runs in all, from its start to its last request: about 30 seconds
    /// (decision 144 (a)). No delay is given that would end after it, so the last request is at
    /// 27 seconds (1 + 2 + 4 + 5 + 5 + 5 + 5).
    public static let askingTime = Duration.seconds(30)

    /// How many delays were given since the schedule started.
    public private(set) var given = 0

    /// The sum of the delays given since the schedule started.
    public private(set) var elapsed = Duration.zero

    /// Creates a schedule at its first delay.
    public init() {}

    /// The delay before the next request, which moves the schedule on, or `nil` once the next
    /// request would come after ``askingTime``: the asking stops.
    ///
    /// - Returns: 1, 2 and 4 seconds for the first three requests, then 5 seconds each, then
    ///   `nil`.
    public mutating func nextDelay() -> Duration? {
        let delay = given < Self.firstDelays.count ? Self.firstDelays[given] : Self.steadyDelay
        guard elapsed + delay <= Self.askingTime else { return nil }
        given += 1
        elapsed += delay
        return delay
    }
}
