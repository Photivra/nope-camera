import Foundation

/// What the Live Activity shows (issue #64): see ``LiveActivityCoordinator``.
extension CameraModel {
    /// Whether photos or a video are being taken or saved: a recording and its save, a photo, single photos still waiting in
    /// ``saveQueue`` (also after an earlier one's result), a bracket, a burst or astro frames that
    /// aren't paused. When the app leaves the foreground then, it asks iOS for time to finish
    /// saving them (``BackgroundTimeRequesting``); a paused astro run has saved every frame taken.
    @_spi(NopeInternals) public var isFinishingPhotos: Bool {
        // Leaving the app ends a recording, and what was recorded is then checked, signed and saved.
        if video.state.isActive || video.state == .saving { return true }
        guard !astro.isPaused, bracketing.progress?.isPaused != true else { return false }
        return captureStatus == .capturing || captureStatus == .saving || !saveQueue.isEmpty || drive.burstProgress != nil
            || astro.isRunning
    }

    /// The Live Activity's content for what runs now, or `nil` when nothing runs that it shows.
    ///
    /// An interval series, astro frames, a burst and the self-timer each have content while they
    /// run. Out of the foreground the camera stops, so a running interval series or astro run is
    /// ``LiveActivityContent/Phase/paused`` (it continues when the app is open again; both are
    /// paused in the foreground too while the camera is), and a running burst is
    /// ``LiveActivityContent/Phase/saving`` (the frames already taken are being saved). The self-timer's photo keeps the timer's content while it is
    /// taken and saved.
    ///
    /// - Parameters:
    ///   - kind: The kind of the activity already shown, or `nil`.
    ///   - isInForeground: Whether the app is in the foreground.
    ///   - now: The wall clock's date now, which the dates of a countdown's end and a timed
    ///     series' time are counted from; the time left is measured on ``clock``.
    ///   - isCountdownToBurst: Whether the self-timer counts down before a burst the Apple Watch
    ///     started (``WatchBurstGuard/isCountingDownToBurst``), so the countdown is the burst's
    ///     ("Burst in"), not a photo's (issue #181).
    /// - Returns: The content, without night mode (the coordinator adds it).
    @_spi(NopeInternals) public func liveActivityContent(
        continuing kind: LiveActivityContent.Kind?, isInForeground: Bool, now: Date, isCountdownToBurst: Bool = false
    ) -> LiveActivityContent? {
        if let progress = manual.intervalProgress {
            // The series' start delay (issue #213) counts down as the self-timer's does.
            if let deadline = drive.countdown.deadline {
                return LiveActivityContent(
                    kind: .interval, phase: .countingDown, taken: progress.taken, total: progress.total,
                    countdownEnd: now.addingTimeInterval((deadline - clock.now()) / .seconds(1)))
            }
            return LiveActivityContent(
                kind: .interval, phase: isInForeground && !progress.isPaused ? .running : .paused, taken: progress.taken,
                total: progress.total, seriesTime: progress.timeSpan(date: now, now: clock.now()), missed: progress.missed)
        }
        if let progress = astro.progress {
            return LiveActivityContent(
                kind: .astro, phase: isInForeground && !astro.isPaused ? .running : .paused, taken: progress.taken,
                total: astro.frameCount, saved: progress.saved)
        }
        if let progress = bracketing.progress {
            return LiveActivityContent(
                kind: .focusBracket, phase: isInForeground && !progress.isPaused ? .running : .paused,
                taken: progress.taken, total: progress.total, saved: progress.saved)
        }
        if let progress = drive.burstProgress {
            return LiveActivityContent(
                kind: .burst, phase: isInForeground ? .running : .saving, taken: progress.taken, saved: progress.saved)
        }
        if let deadline = drive.countdown.deadline {
            // A focus bracket's start delay is the bracket's own, so its Stop is offered then too.
            // The delay before a burst the watch started is the burst's: the activity stays the
            // burst's when the burst begins, and never says a photo is coming.
            let kind: LiveActivityContent.Kind =
                astro.isOn ? .astro : bracketing.isFocusOn ? .focusBracket : isCountdownToBurst ? .burst : .timer
            let total = kind == .astro ? astro.frameCount : kind == .focusBracket ? bracketing.focus.frameCount : nil
            return LiveActivityContent(
                kind: kind, phase: .countingDown, total: total,
                countdownEnd: now.addingTimeInterval((deadline - clock.now()) / .seconds(1)))
        }
        if kind == .timer, captureStatus == .capturing || captureStatus == .saving {
            return LiveActivityContent(kind: .timer, phase: captureStatus == .capturing ? .running : .saving, taken: 1)
        }
        return nil
    }

    /// When the running Live Activity next expects a change, on the wall clock, for its stale
    /// date (``LiveActivityContent/staleDate(sentAt:nextChange:changeSeconds:leftScreenAt:timing:)``, issue #150): the
    /// next photo of an interval series while it is still to come; otherwise the end of the photo
    /// being taken, at the longest exposure the lens offers
    /// (``longestPhotoExposureSeconds(bracketed:)``, as for a bracket's or an astro run's frames,
    /// which may reach it) and ``photoSaveAllowanceSeconds`` after `now`.
    ///
    /// The next photo's start is on the monotonic clock, so a change of the device's time
    /// changes only the date it is shown as.
    ///
    /// - Parameter now: The wall clock's date now.
    /// - Returns: The date.
    @_spi(NopeInternals) public func liveActivityNextChange(at now: Date) -> Date {
        if let start = manual.intervalProgress?.nextPhotoStart, start > clock.now() { return clock.date(of: start) }
        return now.addingTimeInterval(longestPhotoExposureSeconds(bracketed: true) + Self.photoSaveAllowanceSeconds)
    }

    /// How long from one change of the running Live Activity to the next, in seconds, for its
    /// stale date (issue #150): an interval series' interval; otherwise one frame's longest
    /// exposure (``longestPhotoExposureSeconds(bracketed:)``) and ``photoSaveAllowanceSeconds``,
    /// as for the photos of a burst, an astro run or a focus bracket, taken one after another.
    @_spi(NopeInternals) public var liveActivityChangeSeconds: Double {
        if manual.intervalProgress != nil { return manual.interval.interval }
        return longestPhotoExposureSeconds(bracketed: true) + Self.photoSaveAllowanceSeconds
    }

    /// The final content of an activity whose run has ended: how it ended, how many photos were
    /// saved and whether they are signed.
    ///
    /// The model doesn't keep every run's result, so a self-timer is judged from the last content
    /// shown, and an interval series by ``ManualControlsModel/lastIntervalEnd``, or from the last
    /// content when no series has ended. That content is current when the app is out of
    /// the foreground, the only time an activity is on screen: the camera has stopped, so nothing
    /// changes unseen.
    ///
    /// - Parameter last: The content shown last.
    /// - Returns: The final content.
    @_spi(NopeInternals) public func liveActivityOutcome(after last: LiveActivityContent) -> LiveActivityContent {
        var outcome = last
        outcome.countdownEnd = nil
        if last.phase == .countingDown {
            // The countdown was cancelled before the photo or the first frame.
            outcome.phase = .stopped
            return outcome
        }
        switch last.kind {
        case .interval where last.seriesTime != nil:
            // A series that stops after a time ends when its time is up, however many photos it took.
            outcome.phase = manual.lastIntervalEnd == .finished ? .finished : .stopped
            applyIntervalResult(to: &outcome)
        case .interval:
            // How the series ended, where the model knows it: the content shown last can be one
            // photo behind, when the last photo was saved and the series ended in one turn while
            // the phone was locked (final review of 1.0.0, S7). A finished series took its count,
            // less the photos it missed (issue #213): a missed photo is never shown as taken.
            let isFinished = manual.lastIntervalEnd.map { $0 == .finished } ?? (last.taken >= (last.total ?? 0))
            outcome.phase = isFinished ? .finished : .stopped
            if isFinished, let total = last.total { outcome.taken = manual.lastIntervalResult?.taken ?? total }
            applyIntervalResult(to: &outcome)
        case .astro:
            apply(astro.lastRun, finishesWhenStopped: false, to: &outcome)
        case .burst:
            apply(drive.lastBurst, finishesWhenStopped: true, to: &outcome)
        case .timer:
            applyTimerResult(to: &outcome)
        case .focusBracket:
            applyFocusBracketResult(to: &outcome)
        }
        return outcome
    }

    /// Fills in the missed photos of an ended interval series, and why it stopped by itself
    /// (issue #213), from ``ManualControlsModel/lastIntervalResult``, where the model knows it.
    /// A series that stopped for the battery or the storage, or finished with photos missed,
    /// counts the photos the model recorded as saved, as the camera's card does: the content
    /// shown last can be one photo behind.
    ///
    /// - Parameter outcome: The content to change.
    private func applyIntervalResult(to outcome: inout LiveActivityContent) {
        guard let result = manual.lastIntervalResult else { return }
        outcome.missed = result.missed
        switch result.end {
        case .batteryLow:
            outcome.stopReason = .batteryLow
            outcome.taken = result.taken
        case .storageFull:
            outcome.stopReason = .storageFull
            outcome.taken = result.taken
        case .finished where result.missed > 0:
            outcome.taken = result.taken
        case .finished, .stopped:
            break
        }
    }

    /// Fills in how a burst or astro run ended.
    ///
    /// - Parameters:
    ///   - result: How the run ended, or `nil` if it never started.
    ///   - finishesWhenStopped: Whether the person stopping the run is its planned end, as it is
    ///     for a burst, which runs until the shutter is let go.
    ///   - outcome: The content to change.
    private func apply(_ result: BurstResult?, finishesWhenStopped: Bool, to outcome: inout LiveActivityContent) {
        guard let result else {
            outcome.phase = .stopped
            return
        }
        outcome.saved = result.saved
        outcome.signing = signingOfSavedPhotos
        switch result.end {
        case .failed: outcome.phase = .failed
        case .limitReached, .countReached: outcome.phase = .finished
        case .stopped: outcome.phase = finishesWhenStopped ? .finished : .stopped
        case .storageFull, .cameraStopped, .batteryLow: outcome.phase = .stopped
        }
    }

    /// Fills in how a focus bracket ended: finished when every frame was saved, failed when a
    /// frame couldn't be taken or saved, otherwise stopped.
    ///
    /// - Parameter outcome: The content to fill in.
    private func applyFocusBracketResult(to outcome: inout LiveActivityContent) {
        guard let result = bracketing.lastRun else {
            outcome.phase = .stopped
            return
        }
        outcome.saved = result.saved
        outcome.signing = signingOfSavedPhotos
        outcome.phase = result.end == .failed ? .failed : result.isFinished ? .finished : .stopped
    }

    /// Fills in how the self-timer's photo ended.
    ///
    /// - Parameter outcome: The content to change.
    private func applyTimerResult(to outcome: inout LiveActivityContent) {
        switch captureStatus {
        case .saved, .savedBracket, .savedBurst:
            outcome.phase = .finished
            outcome.saved = savedPhotos.count
            outcome.signing = signingOfSavedPhotos
        case .failed:
            outcome.phase = .failed
        case .idle, .capturing, .saving:
            outcome.phase = .stopped
            outcome.saved = 0
        }
    }

    /// The photos the last capture saved: one, a bracket, a burst or astro frames.
    private var savedPhotos: [SavedPhoto] {
        switch captureStatus {
        case .saved(let photo): [photo]
        case .savedBracket(let photos), .savedBurst(let photos): photos
        case .idle, .capturing, .saving, .failed: []
        }
    }

    /// Whether the photos the last capture saved are all signed, or `nil` when it saved none.
    /// Signing turned off by the person is reported as such only when it is why every photo is
    /// unsigned: a photo that couldn't be signed must not read as the person's choice.
    private var signingOfSavedPhotos: LiveActivityContent.Signing? {
        let photos = savedPhotos
        guard !photos.isEmpty else { return nil }
        if photos.allSatisfy({ $0.signature == .signed }) { return .allSigned }
        return photos.allSatisfy { $0.signature == .unsigned(.turnedOff) } ? .off : .notAllSigned
    }
}
