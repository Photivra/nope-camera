import Foundation
import Observation

/// Ends a burst the Apple Watch started when the watch stays out of reach (issue #181;
/// docs/design/release-1.1.md, 26.5).
///
/// Stability: stable since 1.2.
///
/// A burst started from the watch runs until Stop. If the watch stops being reachable (it is
/// taken out of range, or its app closes), the phone keeps the burst running for
/// ``gracePeriod`` and then ends it as Stop does, so a lost link can't leave a burst running
/// without a way to stop it from where the person is. If the watch is reachable again within the
/// period, the burst continues. The usual limits (the app's ``DriveOptions/maximumBurstFrames``, storage)
/// still apply, every photo already taken is saved, and the phone's own Stop always works.
///
/// The burst it ended is kept in ``lastEndedBurst``, so the phone's burst card can say why the
/// burst ended (``endedByLostLink(_:)``; string 168), and the watch's summary carries
/// ``WatchBurstSummary/endedByLostLink``.
///
/// ``WatchCommandServer`` drives it: ``begin(model:isWatchReachable:)`` when a watch burst
/// starts, ``reachabilityChanged(isWatchReachable:)`` from WatchConnectivity, and
/// ``end(_:)`` when the burst has ended.
///
/// Battery rule (AGENTS.md, "Battery"): its only wait is the grace period, and only while a watch
/// burst runs and the watch is out of reach.
@MainActor
@Observable
public final class WatchBurstGuard {
    /// How long a burst the watch started keeps running after the watch stops being reachable:
    /// 5 seconds, provisional until device check 30 sets it (docs/plans/1.1.0.md, 4.5). The only
    /// place the length is written: the guard and its tests read it here, and no string holds
    /// it.
    public static let gracePeriod = Duration.seconds(5)

    /// The last burst the guard ended, as ``DriveModel/lastBurst`` reported it, or `nil` before
    /// it ended one.
    public private(set) var lastEndedBurst: BurstResult?

    /// Whether the camera's self-timer is counting down before a burst the watch started, so the
    /// phone's card says "Burst in 10s" and not the self-timer's "Photo in 10s", and the watch's
    /// status is ``WatchStatus/countingDownToBurst(secondsLeft:)``. ``WatchCommandServer`` sets it
    /// around the countdown; the guard keeps it because the app keeps the guard for the camera
    /// screen to read.
    public internal(set) var isCountingDownToBurst = false

    /// The clock the grace period is measured on.
    let clock: NopeClock

    /// The camera whose watch burst is guarded, while one runs.
    private weak var model: CameraModel?

    /// Whether a burst the watch started is running.
    private(set) var isGuarding = false

    /// Whether the guard ended the running watch burst.
    private(set) var hasEndedBurst = false

    /// The grace period's wait, while the watch is out of reach during a watch burst.
    private var grace: Task<Void, Never>?

    /// Creates a guard with no burst to watch.
    ///
    /// - Parameter clock: The clock the grace period is measured on. ``NopeClock/system`` by
    ///   default; tests pass one they move.
    public init(clock: NopeClock = .system) {
        self.clock = clock
    }

    /// Whether the guard's wait is running: a watch burst runs and the watch is out of reach.
    var isWaiting: Bool {
        grace != nil
    }

    /// Whether the guard ended this burst because the watch's link was lost: the phone's burst
    /// card then says so (string 168).
    ///
    /// - Parameter burst: The burst the card shows, usually ``DriveModel/lastBurst``.
    /// - Returns: `true` when it is the last burst the guard ended.
    public func endedByLostLink(_ burst: BurstResult?) -> Bool {
        burst != nil && burst == lastEndedBurst
    }

    /// Starts guarding a burst the watch started. If the watch is already out of reach, the
    /// grace period starts at once.
    ///
    /// - Parameters:
    ///   - model: The camera taking the burst.
    ///   - isWatchReachable: Whether the watch app is reachable now.
    func begin(model: CameraModel, isWatchReachable: Bool) {
        self.model = model
        isGuarding = true
        hasEndedBurst = false
        reachabilityChanged(isWatchReachable: isWatchReachable)
    }

    /// Follows the watch's reachability during a watch burst: out of reach starts the grace
    /// period, reachable again within it cancels it. Does nothing while no watch burst runs.
    ///
    /// - Parameter isWatchReachable: Whether the watch app is reachable now.
    func reachabilityChanged(isWatchReachable: Bool) {
        guard isGuarding else { return }
        if isWatchReachable {
            cancelGrace()
        } else if grace == nil {
            grace = Task { [clock] in
                try? await clock.sleep(clock.now() + Self.gracePeriod)
                if Task.isCancelled { return }
                endBurst()
            }
        }
    }

    /// Stops guarding: the watch burst has ended.
    ///
    /// - Parameter burst: How it ended (``DriveModel/lastBurst``).
    /// - Returns: Whether the guard ended it.
    func end(_ burst: BurstResult?) -> Bool {
        cancelGrace()
        isGuarding = false
        model = nil
        let ended = hasEndedBurst
        hasEndedBurst = false
        if ended { lastEndedBurst = burst }
        return ended
    }

    /// The grace period has passed with the watch out of reach: ends the burst after the photo
    /// being taken, as Stop does.
    private func endBurst() {
        grace = nil
        hasEndedBurst = true
        model?.drive.requestBurstStop()
    }

    /// Cancels the grace period's wait, if it runs.
    private func cancelGrace() {
        grace?.cancel()
        grace = nil
    }
}
