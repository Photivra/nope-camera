import Foundation

/// Why an interval series can't start now (``CameraModel/intervalBlocker``).
///
/// Stability: stable since 1.2.
public enum IntervalBlocker: Equatable, Sendable {
    /// The astro helper is on. Its frames and an interval series both take the camera for a long
    /// time, and the helper sets the exposure for the night sky, so one runs at a time: turn the
    /// helper off first.
    case astroIsOn

    /// The self-timer counts down or a burst runs. Wait until it ends.
    case driveIsBusy

    /// The series stops after a time, and the interval is as long as the time or longer, so it
    /// would take only one photo. Choose a shorter interval or a longer time
    /// (``IntervalSettings/isIntervalShorterThanTime``).
    case intervalNotShorterThanTime
}

/// How the start delay before an interval photo ended (`CameraModel.takeIntervalPhoto()`).
enum IntervalCountdownEnd: Equatable, Sendable {
    /// It reached zero: take the photo.
    case reachedZero

    /// The app left or the camera paused during it: the series pauses and counts again after.
    case paused

    /// The series' time was up during it: the series finished.
    case timeUp

    /// It was cancelled: the series stopped.
    case canceled
}

/// The photos of an interval series (issue #48). ``ManualControlsModel`` holds the series; the
/// camera model takes each photo, and pauses the series as it pauses an astro run.
extension CameraModel {
    /// How long a photo of an astro run or an interval series that failed waits for a pause, in
    /// seconds, before the failure ends the run (`failureWasAPause()`).
    ///
    /// The camera reports a photo cut short by an interruption, and the interruption itself, on
    /// separate paths, and the app hears that it left the foreground from the interface, so the
    /// photo's error can arrive first. One second is an assumption to be checked on a device:
    /// long enough for those events, short enough that a real failure is reported at once.
    @_spi(NopeInternals) public static let pauseAfterErrorSeconds: Double = 1

    /// Why an interval series can't start now, or `nil` when it can as far as these rules go
    /// (the camera must also be able to take a photo, ``canCapture``). An interface disables
    /// Start and says why; ``CameraIntent/manual(_:)`` with
    /// ``ManualControlIntent/startInterval`` is ignored while it isn't `nil`.
    public var intervalBlocker: IntervalBlocker? {
        if astro.isOn { return .astroIsOn }
        if drive.isBusy { return .driveIsBusy }
        if !manual.interval.isIntervalShorterThanTime { return .intervalNotShorterThanTime }
        return nil
    }

    /// What the manual controls call to take each photo of an interval series
    /// (``takeIntervalPhoto()``): ``IntervalPhotoOutcome/failed`` once the model is gone. Every
    /// manual control intent passes it; only a series' photos call it.
    var intervalCapture: @MainActor () async -> IntervalPhotoOutcome {
        { [weak self] in await self?.takeIntervalPhoto() ?? .failed }
    }

    /// Takes one photo of the running interval series, the way the shutter does. While the
    /// series should pause (``seriesShouldPause``) it waits, marked as paused, instead of
    /// skipping the photo; it also waits while another photo is being taken or saved (such as
    /// the photo the shutter took just before the series started) or the compare view is open.
    ///
    /// The series' options (issue #213, ``IntervalSettings``) apply here:
    /// - With a start delay, the self-timer's countdown runs before the first photo and again
    ///   after a pause, so touching the phone doesn't shake the photo. Leaving the app during it
    ///   pauses the series, which counts again when it continues; Stop or the shutter cancels it.
    /// - Before each photo, the battery (when Stop When Battery Is Low is on) and the storage (when
    ///   Check Storage Before Each Photo is on) are tested (``SeriesGuard``).
    /// - A photo cut short by a pause is taken again after it, or, with Retake Interrupted Photos
    ///   off, is missed.
    ///
    /// - Returns: ``IntervalPhotoOutcome/taken(startedAt:)`` when the photo was taken and saved,
    ///   with the moment it started; ``IntervalPhotoOutcome/missed(startedAt:)`` when it was cut
    ///   short and isn't taken again; ``IntervalPhotoOutcome/timeUp`` when the series' time was up
    ///   while it waited; ``IntervalPhotoOutcome/stopped(_:)`` for the battery or the storage;
    ///   ``IntervalPhotoOutcome/canceled`` when the start delay was cancelled; otherwise
    ///   ``IntervalPhotoOutcome/failed``: the camera stopped for good, or the photo failed for
    ///   another reason (the camera says why). A stopped series is cancelled and ignores it.
    func takeIntervalPhoto() async -> IntervalPhotoOutcome {
        let series = manual.runningInterval
        var countsDown = !manual.intervalHasBegun
        while let didPause = await waitForIntervalPhoto() {
            if didPause { countsDown = true }
            if countsDown, let delay = series.startDelay {
                switch await countDownBeforeIntervalPhoto(seconds: delay.seconds) {
                case .reachedZero:
                    // The camera paused during the count: wait, then count again.
                    if seriesShouldPause { continue }
                case .paused:
                    continue
                case .timeUp:
                    return .timeUp
                case .canceled:
                    return .canceled
                }
            }
            countsDown = false
            manual.beginIntervalTime()
            if let stop = intervalStop(series) { return .stopped(stop) }
            guard canCapture else { return .failed }
            let started = clock.now()
            await capture()
            guard case .failed = captureStatus else { return .taken(startedAt: started) }
            guard await failureWasAPause() else { return .failed }
            if !series.retakesInterruptedPhotos { return .missed(startedAt: started) }
        }
        return manual.isIntervalTimeUp ? .timeUp : .failed
    }

    /// Why the series should stop before its next photo, for the battery or the storage, as its
    /// options say, or `nil` to take it (``SeriesGuard``).
    ///
    /// - Parameter series: The running series' settings.
    /// - Returns: The reason, or `nil`.
    private func intervalStop(_ series: IntervalSettings) -> SeriesStop? {
        guard series.stopsOnLowBattery || series.checksStorage, let lens = selectedLens else { return nil }
        return SeriesGuard.stop(
            deviceStatus, bytesPerPhoto: PhotoSizeEstimate.bytes(for: lens, settings: saveSettings),
            checksBattery: series.stopsOnLowBattery, checksStorage: series.checksStorage)
    }

    /// Counts the start delay down before an interval photo, with the self-timer's countdown, so
    /// the camera shows and announces it as the self-timer's. Stopping the series cancels it, and
    /// so does the series' time running out (the series then finished).
    ///
    /// - Parameter seconds: The delay, in seconds.
    /// - Returns: How the count ended.
    private func countDownBeforeIntervalPhoto(seconds: Int) async -> IntervalCountdownEnd {
        let countdown = drive.countdown
        let timeUp = manual.intervalProgress?.deadline.map { deadline in
            Task { [clock] in
                guard (try? await clock.sleep(deadline)) != nil else { return }
                countdown.cancel()
            }
        }
        defer { timeUp?.cancel() }
        let counted = await withTaskCancellationHandler {
            await countdown.run(seconds: seconds)
        } onCancel: {
            Task { @MainActor in countdown.cancel() }
        }
        if counted { return .reachedZero }
        if Task.isCancelled { return .canceled }
        if manual.isIntervalTimeUp { return .timeUp }
        // Leaving the app cancels a countdown (`setInForeground(_:)`): the series pauses.
        return seriesShouldPause ? .paused : .canceled
    }

    /// Whether the next interval photo has to wait: the series should pause, a photo is being
    /// taken or saved, or the compare view is open.
    ///
    /// "Being saved" includes the photos waiting in the save queue (``isTakingPhoto``), not only
    /// ``captureStatus``: a volume button or the Camera Control can start the series while
    /// earlier shutter photos still save, and ``canCapture`` refuses a photo until the queue is
    /// empty, so a series that didn't wait for it ended at once with no photo (issue #236).
    private var intervalPhotoMustWait: Bool {
        seriesShouldPause || isTakingPhoto || comparison.isPresented
    }

    /// Waits until the next interval photo can be taken, with the series marked as paused while
    /// it should pause. It waits for Observation's change notifications; nothing polls
    /// (AGENTS.md, "Battery"). For a series that stops after a time, it also wakes when the time
    /// is up, so a series paused in the foreground (by a call, say) ends at its time.
    ///
    /// - Returns: Whether the series paused while it waited, or `nil` when the series was stopped
    ///   while it waited, or its time is up.
    private func waitForIntervalPhoto() async -> Bool? {
        var didPause = false
        while !Task.isCancelled, !manual.isIntervalTimeUp, intervalPhotoMustWait {
            let waiter = ChangeWaiter()
            let timeUp = wakeAtIntervalEnd(waiter)
            await withTaskCancellationHandler {
                while intervalPhotoMustWait, !waiter.isExpired {
                    if seriesShouldPause { didPause = true }
                    manual.setIntervalPaused(seriesShouldPause)
                    await waiter.waitForChange { self.intervalPhotoMustWait }
                }
            } onCancel: {
                Task { @MainActor in waiter.expire() }
            }
            timeUp?.cancel()
        }
        // A stopped series is already gone.
        guard !Task.isCancelled, !manual.isIntervalTimeUp else { return nil }
        // Only a running series is marked as running again.
        manual.setIntervalPaused(false)
        return didPause
    }

    /// Wakes a wait for the next interval photo when the running series' time is up.
    ///
    /// - Parameter waiter: The wait to wake.
    /// - Returns: The task that wakes it, to cancel when the wait ends, or `nil` for a series that
    ///   stops after a number of photos.
    private func wakeAtIntervalEnd(_ waiter: ChangeWaiter) -> Task<Void, Never>? {
        guard let deadline = manual.intervalProgress?.deadline else { return nil }
        return Task { [clock] in
            guard (try? await clock.sleep(deadline)) != nil else { return }
            waiter.expire()
        }
    }

    /// Whether a photo of an astro run or an interval series that failed was cut short by a
    /// pause: the run should pause now, or starts to within ``pauseAfterErrorSeconds``.
    ///
    /// - Returns: `true` when the run should pause, so the photo is taken again after the pause.
    func failureWasAPause() async -> Bool {
        let waiter = ChangeWaiter()
        let timeout = Task { [pauseAfterErrorSleep] in
            try? await pauseAfterErrorSleep()
            waiter.expire()
        }
        defer { timeout.cancel() }
        while !seriesShouldPause, !waiter.isExpired {
            await waiter.waitForChange { self.seriesShouldPause }
        }
        return seriesShouldPause
    }
}
