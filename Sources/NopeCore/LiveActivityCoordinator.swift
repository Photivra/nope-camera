import Foundation
import Observation

/// Starts, updates and ends the Live Activity that shows a series and its saving on the Lock
/// Screen and in the Dynamic Island (issue #64), and asks for time to finish saving when the app
/// leaves the foreground.
///
/// The app owns one for its lifetime, runs ``observe(_:notifications:)`` while the camera screen is shown, and
/// keeps ``isEnabled`` (the Settings switch, off by default), ``isInForeground``, ``isActive``
/// and ``isNightMode`` current. The coordinator follows the camera model; it holds no camera
/// rules.
///
/// - **Start:** an activity can only be started while the app is in the foreground (ActivityKit,
///   `Activity.request`), so it starts when an interval series, astro run, burst or self-timer
///   starts while the app is active (``isActive``), if the switch is on and the person allows
///   Live Activities.
/// - **Updates:** local only, no push and no network. While the app is in the foreground the
///   activity isn't on screen, so a change of the counts alone is sent at most every
///   ``minimumUpdateInterval``, measured on the monotonic clock (issue #125); a change of phase,
///   the content when the app leaves the foreground, and the dates after a change of the
///   device's clock (``clockChanged(_:)``) are sent at once. A countdown is drawn by the system
///   from its end time, with no updates (AGENTS.md, "Battery": no timers that keep running).
/// - **End:** when the run ends, at once if the app is in the foreground, where the camera screen
///   says how it went; otherwise its final content stays on the Lock Screen for
///   ``endedActivityDuration``. Stop on the activity ends it at once (``stopSeries(_:)``).
/// - **Out of date:** each start and update carries a stale date a little after the next change
///   the content expects (``LiveActivityContent/staleDate(sentAt:nextChange:changeSeconds:leftScreenAt:)``,
///   issue #150), so an activity left behind when iOS ends the app's process says it may be out
///   of date instead of a countdown or a running state. The content is sent once more when the
///   app leaves the screen, so a stale date counted from then reaches the system.
/// - **Time to finish saving:** when the app leaves the foreground while photos are being taken or
///   saved (``CameraModel/isFinishingPhotos``), the coordinator asks iOS for time to finish, and
///   gives it back as soon as they are saved, whether or not the switch is on. If the time runs
///   out first, the activity says saving is paused until the app is opened again.
@MainActor
@Observable
public final class LiveActivityCoordinator {
    /// The shortest time between two updates that change only the counts, in seconds, while the
    /// app is in the foreground and the activity isn't on screen. An assumption to be checked on a
    /// device: rare enough to cost no noticeable battery, often enough to stay roughly current if
    /// the system shows the activity.
    nonisolated public static let minimumUpdateInterval: Double = 30

    /// How long an activity that ended while the app was out of the foreground stays on the Lock
    /// Screen, in seconds: two minutes, "a short time after saving finishes" (issue #64).
    public static let endedActivityDuration: Double = 120

    /// Whether Live Activities are on: the Settings switch (``NopeSettings/showsLiveActivity``).
    /// Turning it off ends the shown activity at once.
    public var isEnabled = false

    /// Whether the app is in the foreground: its scene is active or inactive (for example while
    /// Control Center or a system alert covers it), not in the background. The camera keeps
    /// taking photos then, so the content says the run is running. The app sets it whenever its
    /// scene phase changes.
    public var isInForeground = true

    /// Whether the app is active (its scene phase is `active`), the only time an activity is
    /// started. The app sets it whenever its scene phase changes.
    public var isActive = true

    /// Whether night mode is on, so the activity is red on black too.
    public var isNightMode = false

    /// The app's guard of bursts the Apple Watch starts, or `nil` without one. It says when the
    /// self-timer counts down before such a burst, so the activity says "Burst in" as the camera's
    /// card does, not the self-timer's "Photo in" (issue #181). The app sets it before
    /// ``observe(_:notifications:)``.
    @ObservationIgnored public var watchBurstGuard: WatchBurstGuard?

    /// The content of the activity shown now, or `nil` when none is shown.
    @ObservationIgnored public private(set) var shown: LiveActivityContent?

    /// When the shown activity was last started or updated, on the monotonic clock, so a change
    /// of the device's time can't hold back or hurry the next update (issue #125).
    @ObservationIgnored private var lastSent: ContinuousClock.Instant

    /// Whether the content is being sent again because the device's clock changed
    /// (``clockChanged(_:)``), so an update with only its dates changed goes out at once.
    @ObservationIgnored private var resendsDates = false

    /// When the app last left the screen, on the monotonic clock, or `nil` while it is in the
    /// foreground: a paused series' stale date counts from it (issue #150).
    @ObservationIgnored private var leftScreenAt: ContinuousClock.Instant?

    /// When the app had left the screen as the shown content was last sent (``leftScreenAt``
    /// then), so the content is sent once more each time the app leaves, with a stale date
    /// counted from then (issue #150).
    @ObservationIgnored private var sentLeftScreenAt: ContinuousClock.Instant?

    /// Whether the system refused to start an activity for the run that runs now, so it isn't
    /// asked again until that run ends.
    @ObservationIgnored private var wasRefused = false

    /// Whether the coordinator holds time from ``BackgroundTimeRequesting``.
    @ObservationIgnored private var holdsBackgroundTime = false

    /// Whether the time to finish saving ran out since the app last left the foreground.
    @ObservationIgnored private var backgroundTimeRanOut = false

    /// Shows the activity.
    @ObservationIgnored private let presenter: any LiveActivityPresenting

    /// Asks for time to finish saving.
    @ObservationIgnored private let backgroundTime: any BackgroundTimeRequesting

    /// The clock: the camera model's (``CameraModel/clock``), so both read the same time.
    @ObservationIgnored private let clock: NopeClock

    /// Creates a coordinator with no activity shown.
    ///
    /// - Parameters:
    ///   - presenter: Shows the activity.
    ///   - backgroundTime: Asks for time to finish saving.
    ///   - clock: The clock, the same as the camera model's. ``NopeClock/system`` by default;
    ///     tests pass one they move.
    public init(
        presenter: any LiveActivityPresenting, backgroundTime: any BackgroundTimeRequesting,
        clock: NopeClock = .system
    ) {
        self.presenter = presenter
        self.backgroundTime = backgroundTime
        self.clock = clock
        lastSent = clock.now()
    }

    /// Follows the model until the calling task is cancelled: applies every change of the model
    /// or of ``isEnabled``, ``isInForeground``, ``isActive`` and ``isNightMode`` as it happens.
    /// Nothing polls; it waits for Observation's change notifications.
    ///
    /// While it follows the model it also listens for the system's notice that the device's clock
    /// changed (`NSSystemClockDidChange`), and then sends the content again (``clockChanged(_:)``).
    ///
    /// - Parameters:
    ///   - model: The camera model.
    ///   - notifications: Where the clock-change notice is posted: the default center, or a
    ///     test's own.
    public func observe(_ model: CameraModel, notifications: NotificationCenter = .default) async {
        let clockChanges = notifications.addObserver(
            forName: .NSSystemClockDidChange, object: nil, queue: .main
        ) { _ in
            MainActor.assumeIsolated { self.clockChanged(model) }
        }
        defer { notifications.removeObserver(clockChanges) }
        let (changes, continuation) = AsyncStream<Void>.makeStream(bufferingPolicy: .bufferingNewest(1))
        track(model, continuation: continuation)
        for await _ in changes {
            track(model, continuation: continuation)
        }
    }

    /// Sends the shown activity's content again after the device's clock changed. iOS draws a
    /// countdown's end and a timed series' time from absolute dates, which are wrong after the
    /// change; the content's dates are worked out again from the monotonic clock, so the time left
    /// the activity shows is right at once (issue #125). Every shown activity also has a stale date
    /// on the wall clock (issue #150), worked out again the same way, so it is sent whatever it
    /// holds. Nothing is sent when no activity is shown.
    ///
    /// - Parameter model: The camera model.
    public func clockChanged(_ model: CameraModel) {
        // The shown content is never an ended run's: that activity is ended, not shown.
        guard shown != nil else { return }
        resendsDates = true
        defer { resendsDates = false }
        apply(model)
    }

    /// Applies the model's state once, and asks to hear of the next change.
    ///
    /// - Parameters:
    ///   - model: The camera model.
    ///   - continuation: Told when anything read here changes.
    private func track(_ model: CameraModel, continuation: AsyncStream<Void>.Continuation) {
        withObservationTracking {
            apply(model)
        } onChange: {
            continuation.yield()
        }
    }

    /// Stops the interval series, astro run or focus bracket from the activity's Stop button, and ends the
    /// activity at once, with every photo already taken saved.
    ///
    /// - Parameter model: The camera model.
    public func stopSeries(_ model: CameraModel) async {
        await model.send(.manual(.stopInterval))
        await model.send(.astro(.stop))
        // A focus bracket stops after its current frame, or before its first; sent only for its
        // own activity, since the same intent also cancels a countdown.
        if shown?.kind == .focusBracket { await model.send(.bracket(.stop)) }
        guard let shown else { return }
        presenter.end(model.liveActivityOutcome(after: shown), dismissal: .immediate)
        self.shown = nil
    }

    /// Brings the background time and the activity in line with the model's state.
    ///
    /// - Parameter model: The camera model.
    func apply(_ model: CameraModel) {
        applyBackgroundTime(model)
        if isInForeground {
            leftScreenAt = nil
        } else if leftScreenAt == nil {
            leftScreenAt = clock.now()
        }
        var content = model.liveActivityContent(
            continuing: shown?.kind, isInForeground: isInForeground, now: clock.date(),
            isCountdownToBurst: watchBurstGuard?.isCountingDownToBurst == true)
        content?.isNightMode = isNightMode
        if content?.phase == .saving, backgroundTimeRanOut { content?.phase = .savingPaused }
        if content == nil { wasRefused = false }
        guard let shown else {
            start(content, model: model)
            return
        }
        guard isEnabled else {
            presenter.end(shown, dismissal: .immediate)
            self.shown = nil
            return
        }
        guard let content, content.kind == shown.kind else {
            end(shown, model: model)
            start(content, model: model)
            return
        }
        update(shown, to: content, model: model)
    }

    /// The stale date of content sent now (issue #150).
    ///
    /// - Parameters:
    ///   - content: The content.
    ///   - model: The camera model, for the next change it expects.
    /// - Returns: The stale date, or `nil`.
    private func staleDate(of content: LiveActivityContent, model: CameraModel) -> Date? {
        let now = clock.date()
        return content.staleDate(
            sentAt: now, nextChange: model.liveActivityNextChange(at: now), changeSeconds: model.liveActivityChangeSeconds,
            leftScreenAt: leftScreenAt.map(clock.date(of:)))
    }

    /// Notes that content was just started or updated.
    ///
    /// - Parameter content: The content sent.
    private func sent(_ content: LiveActivityContent) {
        shown = content
        lastSent = clock.now()
        sentLeftScreenAt = leftScreenAt
    }

    /// Starts an activity for the content, if it starts one and Live Activities are on and
    /// allowed.
    ///
    /// - Parameters:
    ///   - content: The content for what runs now, or `nil`.
    ///   - model: The camera model, for the stale date.
    private func start(_ content: LiveActivityContent?, model: CameraModel) {
        guard let content, content.startsActivity, isEnabled, isActive, !wasRefused,
            presenter.areActivitiesEnabled
        else { return }
        guard presenter.start(content, staleDate: staleDate(of: content, model: model)) else {
            wasRefused = true
            return
        }
        sent(content)
    }

    /// Ends the shown activity with its run's final content.
    ///
    /// - Parameters:
    ///   - shown: The content shown now.
    ///   - model: The camera model, which says how the run ended.
    private func end(_ shown: LiveActivityContent, model: CameraModel) {
        var outcome = model.liveActivityOutcome(after: shown)
        outcome.isNightMode = isNightMode
        let dismissal: LiveActivityDismissal =
            isInForeground ? .immediate : .after(clock.date().addingTimeInterval(Self.endedActivityDuration))
        presenter.end(outcome, dismissal: dismissal)
        self.shown = nil
    }

    /// Updates the shown activity when its content changed enough to be worth it, and once when
    /// the app leaves the screen, so the stale date counts from then (issue #150).
    ///
    /// - Parameters:
    ///   - shown: The content shown now.
    ///   - content: The new content, of the same kind.
    ///   - model: The camera model, for the stale date.
    private func update(_ shown: LiveActivityContent, to content: LiveActivityContent, model: CameraModel) {
        let changesOnlyCounts =
            content.phase == shown.phase && content.total == shown.total && content.isNightMode == shown.isNightMode
        let leftScreenSinceSent = leftScreenAt != nil && leftScreenAt != sentLeftScreenAt
        if changesOnlyCounts, !resendsDates, !leftScreenSinceSent {
            guard content.taken != shown.taken || content.saved != shown.saved else { return }
            let sinceLast = clock.now() - lastSent
            guard !isInForeground || sinceLast >= .seconds(Self.minimumUpdateInterval) else { return }
        }
        presenter.update(content, staleDate: staleDate(of: content, model: model))
        sent(content)
    }

    /// Holds time to finish saving while the app is out of the foreground with photos still being
    /// taken or saved, and gives it back otherwise.
    ///
    /// - Parameter model: The camera model.
    private func applyBackgroundTime(_ model: CameraModel) {
        if isInForeground { backgroundTimeRanOut = false }
        let needsTime = !isInForeground && model.isFinishingPhotos && !backgroundTimeRanOut
        if needsTime, !holdsBackgroundTime {
            holdsBackgroundTime = backgroundTime.beginBackgroundTime { [weak self, weak model] in
                guard let self, let model else { return }
                self.backgroundTimeDidRunOut(model)
            }
        } else if !needsTime, holdsBackgroundTime {
            holdsBackgroundTime = false
            backgroundTime.endBackgroundTime()
        }
    }

    /// Notes that the time to finish saving ran out, and says so on the activity before the app
    /// is suspended.
    ///
    /// - Parameter model: The camera model.
    private func backgroundTimeDidRunOut(_ model: CameraModel) {
        holdsBackgroundTime = false
        backgroundTimeRanOut = true
        apply(model)
    }
}
