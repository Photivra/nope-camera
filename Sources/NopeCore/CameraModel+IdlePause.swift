import Foundation
import Observation

/// The idle pause, the viewfinder rate and the live aids' rest while nothing uses them (issue
/// #179; plan 1.1.0, 3.56, part 6; docs/design/release-1.1.md, 37.2 and 37.3).
extension CameraModel {
    /// What keeps the camera from pausing for being idle now (``IdlePause/Blockers``): a
    /// countdown; a burst, bracket, focus bracket, interval or astro series; a photo being taken
    /// or saved; the watch app in use; Compare or the Light Meter page open; VoiceOver or Switch
    /// Control running; Keep Screen On holding the camera live (issue #260).
    var idlePauseBlockers: IdlePause.Blockers {
        var blockers: IdlePause.Blockers = []
        if drive.countdown.isRunning { blockers.insert(.countdown) }
        if drive.burstProgress != nil || manual.intervalProgress != nil || astro.isRunning || bracketing.isRunning {
            blockers.insert(.series)
        }
        if isTakingPhoto { blockers.insert(.saving) }
        if !video.state.canStart { blockers.insert(.recording) }
        if isWatchInUse { blockers.insert(.watchInUse) }
        if comparison.isPresented { blockers.insert(.compare) }
        if isLightMeterOpen { blockers.insert(.lightMeter) }
        if isAssistiveTechnologyRunning { blockers.insert(.assistiveTechnology) }
        if keepScreenOnHold == .holdsLive { blockers.insert(.keepScreenOn) }
        return blockers
    }

    /// The viewfinder rate the camera should run at now (``PreviewRateRule``): full during a
    /// series or a countdown, while the focus magnifier or a focus bracket's range is in use,
    /// and until the screen has gone untouched for the rule's delay.
    ///
    /// A menu or sheet that is merely open doesn't count as in use: using it sends intents, which
    /// count as activity, and the camera goes back to its full rate by itself whenever the
    /// picture changes (`PreviewFrameRate` in `NopeCapture`).
    ///
    /// - Parameter instant: Now, on the monotonic clock.
    /// - Returns: The rate.
    func previewRateRule(at instant: ContinuousClock.Instant) -> PreviewRate {
        PreviewRateRule.rate(
            idleFor: instant - lastActivityInstant, isSeriesRunning: isPreviewSeriesRunning,
            isControlInUse: isPreviewControlInUse, heat: heatLevel,
            isLowPowerMode: deviceStatus.battery?.isLowPowerMode ?? false, timing: timingOptions)
    }

    /// Whether a series or a countdown runs, for the viewfinder rate.
    private var isPreviewSeriesRunning: Bool {
        // In Video the viewfinder's rate is the recording's, so it is never lowered.
        isRunningSeries || isTakingPhoto || video.isOn
    }

    /// Whether a control that needs a smooth picture is in use, for the viewfinder rate: the focus
    /// magnifier, or a focus bracket's range being set.
    private var isPreviewControlInUse: Bool {
        isMagnifying || bracketing.rangeEditing != nil
    }

    /// Runs the idle pause (``IdlePause``), the viewfinder rate (``PreviewRateRule``) and the live
    /// aids' rest, until the calling task is cancelled. Run it for as long as the camera screen is
    /// shown, for example in a SwiftUI `.task`.
    ///
    /// Each turn applies the rules, then waits until something they read changes (a touch or a
    /// photo, ``activityCount``; a blocker; the camera's status; the heat or Low Power Mode; the
    /// foreground) or until the next moment a rule changes on its own, whichever comes first, with
    /// one wait on the model's clock. Nothing polls (AGENTS.md, "no timers that keep running").
    ///
    /// The camera pauses after `pauseAfter` without activity and with nothing blocking it: the
    /// session stops (``SessionStatus/pausedWhileIdle``), the light turns off, and the camera
    /// starts again as ``IdlePause`` says: a touch (``CameraIntent/resumeCamera``), a watch, Siri
    /// or Shortcuts request, or VoiceOver or Switch Control turned on. A block that ends lets the
    /// idle time count again from that moment (``IdlePause/update(at:blockers:pausesNow:)`` is called at
    /// each change, also when a blocker ends).
    ///
    /// - Parameter pauseAfter: The time without activity before the camera pauses: the app's
    ///   ``TimingOptions/idlePause`` (``timingOptions``), except in a Debug build's UI tests.
    ///   Required: the package has no default.
    ///
    /// Side effects: stops and starts the capture session; asks a ``PreviewRateBackend`` for a
    /// rate; starts and stops the live aids' analysis.
    public func runIdleRules(pauseAfter: Duration) async {
        // A camera left paused by an earlier copy of the screen starts again with this one.
        if sessionStatus == .pausedWhileIdle { await startSession() }
        idlePause = IdlePause(lastActivity: now(), pauseAfter: pauseAfter)
        lastActivityInstant = now()
        var seenActivity = activityCount
        let waiter = IdleRuleWaiter()
        await withTaskCancellationHandler {
            while !waiter.isEnded {
                // Watched from before the rules run, so a change while they run (they wait on the
                // backend) wakes the next wait at once instead of being missed.
                waiter.watch { [self] in readIdleRuleInputs() }
                if activityCount != seenActivity {
                    seenActivity = activityCount
                    // Activity after the screen dimmed (a photo from a button) keeps the camera
                    // live; Keep Screen On holds it again from there.
                    pausesForKeepScreenOn = false
                    lastActivityInstant = now()
                    idlePause.noteActivity(at: lastActivityInstant)
                }
                await applyIdleRules()
                await waitForIdleRuleChange(waiter: waiter)
            }
        } onCancel: {
            Task { @MainActor in waiter.end() }
        }
    }

    /// Applies the idle pause, the viewfinder rate and the live aids' rest once.
    func applyIdleRules() async {
        let instant = now()
        // Something else started the camera while it was paused (a lens change, the end of a
        // heat pause): the rule follows.
        if idlePause.isPaused, sessionStatus != .pausedWhileIdle {
            _ = idlePause.resume(at: instant, by: .assistantRequest)
        }
        // While something blocks the pause, or the camera is starting, interrupted or paused
        // for heat, the idle time doesn't run. Its end counts as activity at that moment, so the
        // idle time runs from then and not from the last time the rules ran while it lasted.
        let blockers = idlePauseBlockers
        let isHeld = !idlePause.isPaused && (sessionStatus != .running || !blockers.isEmpty)
        if isHeld || idleWasHeld { idlePause.noteActivity(at: instant) }
        idleWasHeld = isHeld
        switch idlePause.update(at: instant, blockers: blockers, pausesNow: pausesForKeepScreenOn) {
        case .pause:
            pausesForKeepScreenOn = false
            await pauseForIdle()
        case .resume:
            if sessionStatus == .pausedWhileIdle { await startSession() }
        case .none:
            break
        }
        await live.setResting(!isInForeground || comparison.isPresented || sessionStatus == .pausedWhileIdle)
        await applyPreviewRate(at: now())
    }

    /// Asks the backend for the viewfinder rate the rule gives, when it changed and the camera
    /// runs.
    ///
    /// - Parameter instant: Now, on the monotonic clock.
    private func applyPreviewRate(at instant: ContinuousClock.Instant) async {
        guard sessionStatus == .running, let backend = backend as? any PreviewRateBackend else { return }
        let rate = previewRateRule(at: instant)
        guard rate != previewRate else { return }
        previewRate = rate
        await backend.setPreviewRate(rate)
    }

    /// When a rule next changes on its own: the idle pause's deadline while the camera runs and
    /// nothing blocks it, or the moment the viewfinder rate may be lowered, whichever is first;
    /// `nil` for neither.
    var nextIdleRuleChange: ContinuousClock.Instant? {
        let instant = now()
        var times: [ContinuousClock.Instant] = []
        if sessionStatus == .running, idlePauseBlockers.isEmpty, let deadline = idlePause.deadline {
            times.append(deadline)
        }
        if sessionStatus == .running, backend is any PreviewRateBackend,
            let wait = PreviewRateRule.timeUntilReduced(
                idleFor: instant - lastActivityInstant, isSeriesRunning: isPreviewSeriesRunning,
                isControlInUse: isPreviewControlInUse, heat: heatLevel,
                isLowPowerMode: deviceStatus.battery?.isLowPowerMode ?? false, timing: timingOptions)
        {
            times.append(instant + wait)
        }
        return times.min()
    }

    /// Reads everything the idle rules depend on, so that observing this call sees a change of any
    /// of them.
    private func readIdleRuleInputs() {
        _ = activityCount
        _ = idlePauseBlockers
        _ = keepScreenOnHold
        _ = sessionStatus
        _ = heatLevel
        _ = deviceStatus.battery
        _ = isInForeground
        _ = isMagnifying
        _ = bracketing.rangeEditing
    }

    /// Waits until something the idle rules read changes (``IdleRuleWaiter/watch(_:)``), or until
    /// ``nextIdleRuleChange``.
    ///
    /// - Parameter waiter: The loop's waiter, which a cancellation ends.
    private func waitForIdleRuleChange(waiter: IdleRuleWaiter) async {
        let timeout = nextIdleRuleChange.map { time in
            Task { [clock] in
                // A wait cut short by the next change is cancelled, not an error.
                guard (try? await clock.sleep(time)) != nil else { return }
                waiter.wake()
            }
        }
        defer { timeout?.cancel() }
        await waiter.waitForWake()
    }

    /// Stops the camera for being idle. Only called while it runs: while it doesn't, the idle time
    /// doesn't run (``applyIdleRules()``).
    ///
    /// The stop is kept in ``idlePauseStop`` until it has ended, and every start waits for it
    /// (`startSession()`): a touch or a request that resumes while the camera is still stopping
    /// starts it after the stop, so the stop can never end the camera that the resume started.
    private func pauseForIdle() async {
        sessionStatus = .pausedWhileIdle
        let stop = Task {
            await light.cameraDidPause()
            video.sound.cameraChanges(recordsSound: false)
            await backend.stopSession()
        }
        idlePauseStop = stop
        await stop.value
        idlePauseStop = nil
    }

    /// Resumes a camera paused for being idle, as ``IdlePause/resume(at:by:)`` says, and restarts
    /// the idle time in any case.
    ///
    /// - Parameter cause: What resumed it.
    /// - Returns: Whether the input that resumed it is used up: `true` for a touch that resumed
    ///   the camera, which then does nothing else.
    @discardableResult
    func resumeFromIdlePause(by cause: IdlePause.ResumeCause) async -> Bool {
        pausesForKeepScreenOn = false
        let outcome = idlePause.resume(at: now(), by: cause)
        guard outcome.startsCamera, sessionStatus == .pausedWhileIdle else { return false }
        await startSession()
        return outcome.consumesInput
    }
}

/// The idle rules' one wait: until an observed value changes, the wait's time comes, or the loop
/// ends. On the main actor, so its continuation is set and resumed in order. A wake that comes
/// while the loop isn't waiting is kept, so the next wait returns at once.
@MainActor
final class IdleRuleWaiter {
    /// The waiting loop, or `nil`.
    private var continuation: CheckedContinuation<Void, Never>?

    /// Whether a wake came while the loop wasn't waiting.
    private var hasPendingWake = false

    /// Whether the loop waits now.
    var isWaiting: Bool { continuation != nil }

    /// Whether the loop has ended: no wait starts any more.
    private(set) var isEnded = false

    /// Creates a waiter.
    init() {}

    /// Wakes the loop at the first change of a value that `reads` reads.
    ///
    /// - Parameter reads: Reads the observed values.
    func watch(_ reads: @escaping @MainActor () -> Void) {
        withObservationTracking {
            reads()
        } onChange: { [weak self] in
            Task { @MainActor in self?.wake() }
        }
    }

    /// Waits until ``wake()`` or ``end()`` is called; returns at once if a wake came since the
    /// last wait.
    func waitForWake() async {
        guard !isEnded else { return }
        if hasPendingWake {
            hasPendingWake = false
            return
        }
        await withCheckedContinuation { continuation in
            self.continuation = continuation
        }
    }

    /// Ends the current wait, or the next one if the loop isn't waiting.
    func wake() {
        guard let continuation else {
            hasPendingWake = true
            return
        }
        continuation.resume()
        self.continuation = nil
    }

    /// Ends the current wait and every later one.
    func end() {
        isEnded = true
        wake()
    }
}
