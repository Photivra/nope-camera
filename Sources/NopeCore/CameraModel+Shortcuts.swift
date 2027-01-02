import Foundation

/// Requests from Siri and Shortcuts (issue #62), performed with the same intents as the camera
/// screen's own controls.
extension CameraModel {
    /// Performs the requests from the inbox, until the calling task is cancelled: one at a time,
    /// except that an instant request (``ShortcutRequest/isInstant``) runs at once, alongside a
    /// request still in progress. Run it for as long as the camera screen is shown, for example
    /// in a SwiftUI `.task`.
    ///
    /// Side effects: as ``CameraIntent/capture`` and ``CameraIntent/selectLens(_:)``; a request
    /// may switch the lens, start the self-timer, take a photo and add it to Photos.
    ///
    /// - Parameters:
    ///   - inbox: Where the app's App Intents leave their requests.
    ///   - settings: The person's settings, for requests that change a stored setting of a lens
    ///     (``ShortcutRequest/setPhotoSize(_:)``), or `nil` when the interface stores none; such
    ///     a request then says the lens offers no choice. The interface applies the changed
    ///     setting to the camera, as it does for its own settings screen.
    ///   - presets: The person's settings presets, for ``ShortcutRequest/applyPreset(_:)``, or
    ///     `nil` when the interface has none; such a request then says the preset can't be found.
    public func serveShortcuts(
        from inbox: ShortcutInbox, settings: NopeSettings? = nil, presets: SettingsPresets? = nil
    ) async {
        // Each request runs in its own child task, so the inbox can hand over an instant request
        // (turning the light off, stopping a series) while a longer one is still running; the
        // inbox starts the longer ones one at a time. Cancelling this task cancels them too, and
        // it returns when they have finished.
        await withTaskGroup(of: Void.self) { group in
            while true {
                guard let pending = await inbox.next() else { break }
                group.addTask { await self.finish(pending, inbox: inbox, settings: settings, presets: presets) }
            }
        }
    }

    /// Performs one request and ends its wait with the outcome.
    ///
    /// - Parameters:
    ///   - pending: The request.
    ///   - inbox: The inbox, for its waits and timeouts.
    ///   - settings: The person's settings, or `nil`.
    ///   - presets: The person's settings presets, or `nil`.
    private func finish(
        _ pending: PendingShortcut, inbox: ShortcutInbox, settings: NopeSettings?, presets: SettingsPresets?
    ) async {
        pending.finish(await perform(pending.request, inbox: inbox, settings: settings, presets: presets))
    }

    /// Performs one request.
    ///
    /// - Parameters:
    ///   - request: What was asked for.
    ///   - inbox: The inbox, for its waits and timeouts.
    ///   - settings: The person's settings, or `nil`.
    ///   - presets: The person's settings presets, or `nil`.
    /// - Returns: How it ended.
    func perform(
        _ request: ShortcutRequest, inbox: ShortcutInbox, settings: NopeSettings?, presets: SettingsPresets?
    ) async -> ShortcutOutcome {
        switch request {
        case .takePhoto(let photo): await takePhoto(photo.limited(by: driveOptions), inbox: inbox)
        case .takeBracket(let bracket): await takeBracket(bracket.offered(by: driveOptions), inbox: inbox)
        case .selectLens(let kind): await selectLens(kind, inbox: inbox)
        case .setLight(let isOn): await setLight(isOn, inbox: inbox)
        case .startInterval(let series): await startInterval(series, inbox: inbox)
        case .stopInterval: await stopInterval()
        case .setFocusRange(let range): await setFocusRange(range, inbox: inbox)
        case .setPhotoSize(let size): await setPhotoSize(size, settings: settings, inbox: inbox)
        case .measureWhiteBalance: await measureWhiteBalance(inbox: inbox)
        case .applyPreset(let choice): await applyPreset(choice, presets: presets, inbox: inbox)
        case .startRecording(let seconds): await startRecording(delaySeconds: seconds, inbox: inbox)
        case .stopRecording: await stopRecording(inbox: inbox)
        case .setCameraMode(let mode): await setCameraMode(mode, inbox: inbox)
        case .setSound(let isOn): setSound(isOn)
        }
    }

    /// Takes the photos for a request: waits for the camera, switches the lens if asked, then
    /// takes them at once or after the self-timer.
    ///
    /// The request's count decides what is taken, whatever the drive mode: one photo, or a
    /// burst of exactly that many frames through the burst's own loop (`takeBurst(frames:)`).
    /// An exposure bracket on in the manual controls applies to the one photo only where the
    /// request says so (``PhotoShortcut/appliesBracketInApp``: the Apple Watch); Siri and
    /// Shortcuts' Take Photo always takes one photo, and Take Bracket takes brackets.
    ///
    /// - Parameters:
    ///   - photo: The request's delay, lens and count.
    ///   - inbox: The inbox, for its waits and timeouts.
    /// - Returns: How it ended.
    private func takePhoto(_ photo: PhotoShortcut, inbox: ShortcutInbox) async -> ShortcutOutcome {
        // The Apple Watch waits for the real result: no whole-wait ceiling (``PhotoShortcut/waitsForTheResult``).
        let deadline = photo.waitsForTheResult ? nil : shortcutDeadline
        if let problem = await prepareCamera(lens: photo.lens, inbox: inbox) { return problem }
        guard canCapture, !isRunningSeries else { return .busy }
        // The answer is read from the capture status once the photo has its result, so no
        // shutter photo joins it in the save queue until then (issue #129, step 3).
        ownResultCaptures += 1
        defer { ownResultCaptures -= 1 }
        // How many photos were planned, for an answer after a part-way failure: the burst's
        // count, or the frames of the app's bracket when it applied.
        let planned = { photo.count > 1 ? photo.count : (self.failedBracket?.total ?? 1) }
        let waitSeconds = { self.secondsLeft(of: self.photoWaitSeconds(for: photo), before: deadline) }
        if photo.delaySeconds == 0 {
            guard await takeWithinLimit(waitSeconds(), inbox: inbox, { await self.takeShortcutPhotos(photo) }) else {
                return .photoNotConfirmed
            }
            return outcome(of: captureStatus, planned: planned())
        }
        let shot = ShortcutShot()
        if let answer = startShortcutTimer(
            seconds: photo.delaySeconds, shot: { [weak self] in await self?.takeShortcutPhotos(photo, recording: shot) })
        {
            return answer
        }
        return await outcomeAfterCountdown(
            of: shot, delaySeconds: photo.delaySeconds, deadline: deadline, inbox: inbox, photoWaitSeconds: waitSeconds,
            planned: planned)
    }

    /// The longest a Take Photo request waits for its photos, in seconds
    /// (``shortcutPhotoWaitSeconds(photos:exposureSeconds:)``): one photo, the burst's count, or
    /// the frames of the app's bracket when it applies (``PhotoShortcut/appliesBracketInApp``),
    /// each with the longest exposure it may take (``longestPhotoExposureSeconds(bracketed:)``).
    ///
    /// - Parameter photo: The request.
    /// - Returns: The limit, in seconds.
    private func photoWaitSeconds(for photo: PhotoShortcut) -> Double {
        let bracket = photo.count == 1 && photo.appliesBracketInApp ? manual.bracket : nil
        return Self.shortcutPhotoWaitSeconds(
            photos: bracket?.frameCount ?? photo.count, exposureSeconds: longestPhotoExposureSeconds(bracketed: bracket != nil))
    }

    /// Waits for the camera and switches to the lens a request asks for, if any, unless the
    /// lens can't be changed now (``canChangeLens``).
    ///
    /// - Parameters:
    ///   - lens: The lens, or `nil` to keep the lens in use.
    ///   - inbox: The inbox, for its waits and timeouts.
    /// - Returns: The outcome that ends the request when the camera can't be used, has no such
    ///   lens, or is busy and would have to switch (``ShortcutOutcome/busy``), otherwise `nil`.
    private func prepareCamera(lens request: ShortcutLens?, inbox: ShortcutInbox) async -> ShortcutOutcome? {
        if let problem = await cameraProblem(inbox: inbox) { return .cameraUnavailable(problem) }
        if let refusal = photoRefusalInVideo { return refusal }
        guard let request else { return nil }
        guard let lens = capabilities.flatMap({ request.lens(in: $0.lenses, display: display) }) else { return .lensUnavailable }
        guard selectedLensID != lens.id else { return nil }
        // Checked before switching: a switch would restart the camera under a photo or a series
        // that is already running, and the request is refused anyway (issue #96).
        guard canChangeLens else { return .busy }
        await send(.selectLens(lens.id))
        if let problem = await cameraProblem(inbox: inbox) { return .cameraUnavailable(problem) }
        return nil
    }

    /// The answer as a request's self-timer starts, for a delay too long for Siri and Shortcuts
    /// to wait (``PhotoShortcut/answersWhenTimerStarts(delaySeconds:)``, issue #126), or `nil`
    /// to wait for the photos. The photos are then taken when the timer ends, as with the
    /// camera's own self-timer, and the camera shows their result.
    ///
    /// Called by ``startShortcutTimer(seconds:shot:)`` once the countdown runs.
    ///
    /// - Parameter delaySeconds: The request's delay in seconds.
    /// - Returns: ``ShortcutOutcome/timerStarted(seconds:)``, or `nil`.
    private func timerStartedAnswer(delaySeconds: Int) -> ShortcutOutcome? {
        PhotoShortcut.answersWhenTimerStarts(delaySeconds: delaySeconds) ? .timerStarted(seconds: delaySeconds) : nil
    }

    /// Waits for a self-timer a request started, then for its photos, and reports how it ended.
    /// Neither wait is without a limit (issue #149): the countdown's is its delay plus
    /// ``shortcutWaitMarginSeconds``, the photos' is `photoWaitSeconds`, and neither goes past the
    /// request's `deadline`. A wait that runs out
    /// ends the request and cancels nothing: the photos are taken and saved as usual, and the
    /// camera screen shows them.
    ///
    /// - Parameters:
    ///   - shot: What the countdown's action recorded at zero.
    ///   - delaySeconds: The countdown's delay, in seconds.
    ///   - deadline: When the request's whole wait ends (``shortcutTotalWaitSeconds``), or `nil`
    ///     for none (``PhotoShortcut/waitsForTheResult``).
    ///   - inbox: The inbox, for its waits.
    ///   - photoWaitSeconds: The longest wait for the photos once the countdown ended, in
    ///     seconds, read then.
    ///   - planned: How many photos were planned, read once they are taken, for the answer
    ///     after a part-way failure.
    /// - Returns: How it ended: canceled, the camera stopped, refused at zero, a wait that ran
    ///   out, or the photos' outcome.
    private func outcomeAfterCountdown(
        of shot: ShortcutShot, delaySeconds: Int, deadline: ContinuousClock.Instant?, inbox: ShortcutInbox,
        photoWaitSeconds: () -> Double, planned: () -> Int = { 1 }
    ) async -> ShortcutOutcome {
        let countdownSeconds = secondsLeft(of: Double(delaySeconds) + Self.shortcutWaitMarginSeconds, before: deadline)
        guard await inbox.wait(timeoutSeconds: countdownSeconds, until: { !self.drive.countdown.isRunning }) else {
            return .photoNotConfirmed
        }
        guard shot.began else {
            guard sessionStatus.canCapture else { return .cameraUnavailable(.notRunning) }
            // Reached zero with no photo started: refused, which isn't a canceled timer.
            return drive.countdown.lastEnd == .reachedZero ? .timerFinishedWithoutPhoto : .cancelled
        }
        guard await inbox.wait(timeoutSeconds: photoWaitSeconds(), until: { !self.isTakingPhoto }) else {
            return .photoNotConfirmed
        }
        return outcome(of: captureStatus, planned: planned())
    }

    /// Takes a request's one photo or its burst of `count` frames at once.
    ///
    /// - Parameter photo: The request.
    private func takeShortcutPhotos(_ photo: PhotoShortcut) async {
        if photo.count == 1 {
            await capture(appliesBracketInApp: photo.appliesBracketInApp)
        } else {
            await takeBurst(frames: photo.count)
        }
    }

    /// Takes a request's photos at the end of its countdown, and records whether they began:
    /// a photo, a burst and a bracket each begin only when a photo can be taken
    /// (``canCapture``), and otherwise the shot is refused with nothing shown.
    ///
    /// - Parameters:
    ///   - photo: The request.
    ///   - shot: Where whether the photos began is recorded.
    private func takeShortcutPhotos(_ photo: PhotoShortcut, recording shot: ShortcutShot) async {
        shot.began = canCapture
        await takeShortcutPhotos(photo)
    }

    /// The time allowed to save each photo, in seconds, after its exposure: for each photo a
    /// Siri, Shortcuts or Apple Watch request waits for (issue #149), and for the photo a running
    /// Live Activity waits for (``liveActivityNextChange(at:)``, issue #150). Provisional, as the design says
    /// (docs/design/release-1.1.md, 21.1): research step R3 replaces it with twice the slowest
    /// press-to-saved time it measures, rounded up to a whole second, recorded here with its
    /// source.
    nonisolated static let photoSaveAllowanceSeconds: Double = 5

    /// The time added once to each wait of a Siri, Shortcuts or Apple Watch request, in seconds:
    /// to a countdown's delay, and to its photos' exposures and save allowances (issue #149).
    /// Provisional, as ``photoSaveAllowanceSeconds`` is, until research step R3.
    nonisolated static let shortcutWaitMarginSeconds: Double = 10

    /// The longest a Siri, Shortcuts or Apple Watch request that takes photos waits in all, in
    /// seconds, from when the camera screen takes it: the camera's start, the countdown and the
    /// photos (owner decision, 2026-11-29). Each wait's own limit is capped by what is left of
    /// it, so the request always ends with the app's own answer
    /// (``ShortcutOutcome/photoNotConfirmed`` when it runs out) before the system ends it, and
    /// the photos still finish and are saved.
    ///
    /// The system's limit: iOS gives an App Intent about 30 seconds
    /// ([Apple: LongRunningIntent](https://developer.apple.com/documentation/appintents/longrunningintent));
    /// measured in this project on the iOS 27.2 Simulator, Take Photo with a 40-second delay ended
    /// with the system's timeout after 31 seconds (``PhotoShortcut/longestDelayAnsweredAfterPhoto``,
    /// `TakePhotoIntentUITests`). Twenty seconds leaves 10 of the 30 for what comes before the
    /// camera screen takes the request: the Assistant Access question, opening the app and a
    /// request queued behind another. Provisional with the other values until research step R3.
    nonisolated static let shortcutTotalWaitSeconds: Double = 20

    /// When a request that takes photos and starts now stops waiting
    /// (``shortcutTotalWaitSeconds``), on the model's monotonic clock.
    var shortcutDeadline: ContinuousClock.Instant {
        clock.now() + .seconds(Self.shortcutTotalWaitSeconds)
    }

    /// A wait's own limit, capped by what is left of the request's whole wait.
    ///
    /// - Parameters:
    ///   - limit: The wait's own limit, in seconds.
    ///   - deadline: When the request's whole wait ends, or `nil` for a request with no
    ///     whole-wait ceiling (``PhotoShortcut/waitsForTheResult``).
    /// - Returns: The shorter, in seconds, never less than 0; the limit itself without a deadline.
    func secondsLeft(of limit: Double, before deadline: ContinuousClock.Instant?) -> Double {
        guard let deadline else { return limit }
        return Self.cappedWaitSeconds(limit, secondsLeft: (deadline - clock.now()) / .seconds(1))
    }

    /// A wait's own limit, capped by the seconds left of the request's whole wait.
    ///
    /// - Parameters:
    ///   - limit: The wait's own limit, in seconds.
    ///   - secondsLeft: What is left of the whole wait, in seconds; below 0 counts as 0.
    /// - Returns: The shorter, in seconds.
    nonisolated static func cappedWaitSeconds(_ limit: Double, secondsLeft: Double) -> Double {
        min(limit, max(secondsLeft, 0))
    }

    /// Starts a request's self-timer, and gives the answer that ends the request now, if any.
    ///
    /// ``startTimer(seconds:shot:)`` starts nothing when a photo can't be taken or a countdown or
    /// burst runs, which can change while a request waits (for a bracket's reading); the request
    /// then answers that the camera is busy (``ShortcutOutcome/busy``), not a canceled timer. A
    /// delay too long for Siri to wait is answered as the timer starts
    /// (``timerStartedAnswer(delaySeconds:)``).
    ///
    /// - Parameters:
    ///   - seconds: The delay, in seconds.
    ///   - shot: What to take at zero.
    /// - Returns: The answer, or `nil` when the request waits for the countdown and its photos.
    private func startShortcutTimer(seconds: Int, shot: @escaping @MainActor () async -> Void) -> ShortcutOutcome? {
        startTimer(seconds: seconds, shot: shot)
        guard drive.countdown.isRunning else { return .busy }
        return timerStartedAnswer(delaySeconds: seconds)
    }

    /// The longest a request waits for its photos to be taken and saved, in seconds
    /// (docs/design/release-1.1.md, 21.1): for each planned photo its exposure and
    /// ``photoSaveAllowanceSeconds``, then ``shortcutWaitMarginSeconds`` once.
    ///
    /// - Parameters:
    ///   - photos: How many photos are planned; fewer than 1 counts as 1.
    ///   - exposureSeconds: The longest exposure of each, in seconds.
    /// - Returns: The limit, in seconds.
    nonisolated static func shortcutPhotoWaitSeconds(photos: Int, exposureSeconds: Double) -> Double {
        Double(max(photos, 1)) * (exposureSeconds + photoSaveAllowanceSeconds) + shortcutWaitMarginSeconds
    }

    /// The longest exposure a photo may take, in seconds, for a request's wait (issue #149) and
    /// the Live Activity's next expected change (issue #150):
    /// the manual shutter time when manual controls are on and one is set; otherwise, and for a
    /// bracket's frames, which reach beyond it, the longest the selected lens offers
    /// (``Lens/exposureDurationRange``), the longest the camera may choose; 0 when the lens
    /// doesn't say, so the save allowance and the margin remain.
    ///
    /// - Parameter bracketed: Whether the photos are a bracket's frames.
    /// - Returns: The exposure, in seconds.
    func longestPhotoExposureSeconds(bracketed: Bool) -> Double {
        if !bracketed, manual.isEnabled, let shutter = manual.settings.shutter { return shutter }
        return selectedLens?.exposureDurationRange?.upperBound ?? 0
    }

    /// Runs a request's photos and waits for them, at most `limitSeconds` (issue #149).
    ///
    /// The photos run in their own task, so a wait that runs out ends the request while they go
    /// on: nothing is canceled, and the camera screen shows them as usual. When the calling
    /// task is canceled, the photos' task is canceled with it, as it would be if they ran in it.
    ///
    /// - Parameters:
    ///   - limitSeconds: The longest wait, in seconds.
    ///   - inbox: The inbox, whose sleep times the wait.
    ///   - take: Takes the photos.
    /// - Returns: `true` when the photos ended (saved or not) within the limit, `false` when the
    ///   wait ran out first.
    private func takeWithinLimit(
        _ limitSeconds: Double, inbox: ShortcutInbox, _ take: @escaping @MainActor () async -> Void
    ) async -> Bool {
        let work = Task { await take() }
        let sleep = inbox.sleep
        return await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                let answer = FirstAnswer(continuation)
                // Canceled once the photos end: a canceled sleep throws, and gives no answer.
                let timeout = Task {
                    guard (try? await sleep(limitSeconds)) != nil else { return }
                    answer.give(false)
                }
                Task {
                    await work.value
                    timeout.cancel()
                    answer.give(true)
                }
            }
        } onCancel: {
            work.cancel()
        }
    }

    /// How long a bracket request waits for the camera's first exposure reading, which the
    /// bracket's frames are planned around, in seconds. An assumption, to be confirmed on a
    /// device: the camera reports readings several times a second once it runs.
    static let bracketReadingTimeoutSeconds: Double = 2

    /// Takes one exposure bracket for a request: waits for the camera, switches the lens if
    /// asked, then takes the bracket at once or after the self-timer, through the same bracket
    /// path as the shutter (`capture(onceBracket:)`). The bracket chosen on the drive strip, and
    /// every other setting, stays as it is.
    ///
    /// - Parameters:
    ///   - request: The request's frames, step, delay and lens.
    ///   - inbox: The inbox, for its waits and timeouts.
    /// - Returns: How it ended.
    private func takeBracket(_ request: BracketShortcut, inbox: ShortcutInbox) async -> ShortcutOutcome {
        let deadline = shortcutDeadline
        if let problem = await prepareCamera(lens: request.lens, inbox: inbox) { return problem }
        if request.type == .focus { return await takeFocusBracket(request, deadline: deadline, inbox: inbox) }
        let bracket = request.bracket
        guard manual.canBracket(bracket) else { return .bracketUnavailable }
        guard canCapture, !isRunningSeries else { return .busy }
        // The frames are planned around the camera's exposure, which arrives with its readings.
        guard await inbox.wait(timeoutSeconds: Self.bracketReadingTimeoutSeconds, until: { self.manual.bracketFrames(once: bracket) != nil })
        else { return .cameraUnavailable(.notRunning) }
        let planned = { self.failedBracket?.total ?? bracket.frameCount }
        let waitSeconds = {
            self.secondsLeft(
                of: Self.shortcutPhotoWaitSeconds(
                    photos: bracket.frameCount, exposureSeconds: self.longestPhotoExposureSeconds(bracketed: true)),
                before: deadline)
        }
        if request.delaySeconds == 0 {
            guard await takeWithinLimit(waitSeconds(), inbox: inbox, { await self.capture(onceBracket: bracket) }) else {
                return .photoNotConfirmed
            }
            return outcome(of: captureStatus, planned: planned())
        }
        let shot = ShortcutShot()
        // The camera may have become busy while the request waited for a reading.
        if let answer = startShortcutTimer(
            seconds: request.delaySeconds, shot: { [weak self] in await self?.captureBracket(bracket, recording: shot) })
        {
            return answer
        }
        return await outcomeAfterCountdown(
            of: shot, delaySeconds: request.delaySeconds, deadline: deadline, inbox: inbox, photoWaitSeconds: waitSeconds,
            planned: planned)
    }

    /// Takes a request's exposure bracket at the end of its countdown, and records whether it
    /// began: only when a photo can be taken (``canCapture``).
    ///
    /// - Parameters:
    ///   - bracket: The bracket.
    ///   - shot: Where whether it began is recorded.
    private func captureBracket(_ bracket: BracketSettings, recording shot: ShortcutShot) async {
        shot.began = canCapture
        await capture(onceBracket: bracket)
    }

    /// Takes one focus bracket for a request, at once or after the self-timer, through the same
    /// path as the shutter (``takeFocusBracket(_:)``), with the request's frames and range. The
    /// focus bracket set in the app stays as it is. Refused while the astro helper is on
    /// (``ShortcutOutcome/focusBracketBlockedByAstro``), where the app treats a focus bracket as
    /// off and the shutter belongs to the astro run.
    ///
    /// The answer comes from the bracket this request began, never from an earlier one: a
    /// countdown that was cancelled, or a bracket that didn't begin, answers as such, with no
    /// photos saved. A delay too long for Siri to wait is answered as the timer starts
    /// (``ShortcutOutcome/timerStarted(seconds:)``).
    ///
    /// - Parameters:
    ///   - request: The request's frames, range and delay.
    ///   - inbox: The inbox, for its waits and timeouts.
    /// - Returns: How it ended.
    private func takeFocusBracket(
        _ request: BracketShortcut, deadline: ContinuousClock.Instant, inbox: ShortcutInbox
    ) async -> ShortcutOutcome {
        guard canFocusBracket else { return .focusBracketUnavailable }
        guard canCapture, !isRunningSeries else { return .busy }
        guard !astro.isOn else { return .focusBracketBlockedByAstro }
        let asSet = bracketing.focus.with(frameCount: request.focusFrameCount)
        let settings = request.focusRange == .wholeRange ? asSet.with(nearest: 0, farthest: 1) : asSet
        let runsBefore = bracketing.runCount
        let waitSeconds = {
            self.secondsLeft(
                of: Self.shortcutPhotoWaitSeconds(
                    photos: settings.frameCount, exposureSeconds: self.longestPhotoExposureSeconds(bracketed: false)),
                before: deadline)
        }
        let shot = ShortcutShot()
        if request.delaySeconds == 0 {
            guard await takeWithinLimit(waitSeconds(), inbox: inbox, { shot.began = await self.takeFocusBracket(settings) })
            else { return .photoNotConfirmed }
            // Checked above that it can be taken, so only a missing save pipeline stops it here,
            // and the capture status says so.
            guard shot.began else { return outcome(of: captureStatus) }
        } else {
            if let answer = startShortcutTimer(
                seconds: request.delaySeconds, shot: { [weak self] in await self?.takeFocusBracket(settings, recording: shot) })
            {
                return answer
            }
            let counted = await outcomeAfterCountdown(
                of: shot, delaySeconds: request.delaySeconds, deadline: deadline, inbox: inbox, photoWaitSeconds: waitSeconds)
            // Cancelled, not begun at zero, or a wait that ran out: the countdown's own answer.
            guard counted != .photoNotConfirmed, bracketing.runCount != runsBefore else { return counted }
        }
        return focusBracketOutcome
    }

    /// Takes a request's focus bracket at the end of its countdown, and records whether it
    /// began: only when a photo can be taken and the lens can take a focus bracket. It is
    /// recorded before the bracket runs, so a request waiting on the countdown reads it as soon
    /// as the countdown ends; a missing save pipeline that stops the bracket then says so in the
    /// capture status, which the request answers.
    ///
    /// - Parameters:
    ///   - settings: The focus bracket.
    ///   - shot: Where whether it began is recorded.
    private func takeFocusBracket(_ settings: FocusBracketSettings, recording shot: ShortcutShot) async {
        shot.began = canCapture && canFocusBracket
        await takeFocusBracket(settings)
    }

    /// The outcome of the focus bracket a request just took: stopped with its count when it
    /// ended early, how many were saved when it failed part-way, or as its capture status says
    /// otherwise.
    private var focusBracketOutcome: ShortcutOutcome {
        if let run = bracketing.lastRun, !run.isFinished {
            if run.end != .failed { return .focusBracketStopped(saved: run.saved, total: run.total) }
            if run.saved > 0 { return .savedSome(saved: run.saved, total: run.total) }
        }
        return outcome(of: captureStatus)
    }

    /// Switches to the lens asked for, as a lens button does, unless the lens can't be changed
    /// now (``canChangeLens``).
    ///
    /// - Parameters:
    ///   - request: The lens.
    ///   - inbox: The inbox, for its waits and timeouts.
    /// - Returns: How it ended.
    private func selectLens(_ request: ShortcutLens, inbox: ShortcutInbox) async -> ShortcutOutcome {
        if let problem = await cameraProblem(inbox: inbox) { return .cameraUnavailable(problem) }
        guard let lens = capabilities.flatMap({ request.lens(in: $0.lenses, display: display) }) else { return .lensUnavailable }
        guard selectedLensID != lens.id else { return .lensSelected(request) }
        // Switching restarts the camera, which would end a burst or a series part-way (issue #96).
        guard canChangeLens else { return .lensBusy }
        await send(.selectLens(lens.id))
        if let problem = await cameraProblem(inbox: inbox) { return .cameraUnavailable(problem) }
        return .lensSelected(request)
    }

    /// Turns the light on or off with ``LightIntent/setTorch(_:)``, as the Light switch does.
    ///
    /// Turning it on waits for the camera, because the light works only while the camera runs;
    /// turning it off never needs to.
    ///
    /// - Parameters:
    ///   - isOn: Whether the light should be on.
    ///   - inbox: The inbox, for its waits and timeouts.
    /// - Returns: How it ended.
    private func setLight(_ isOn: Bool, inbox: ShortcutInbox) async -> ShortcutOutcome {
        guard isOn else {
            await send(.light(.setTorch(false)))
            return .lightOff
        }
        if let problem = await cameraProblem(inbox: inbox) { return .cameraUnavailable(problem) }
        guard light.supportsTorch else { return .noLight }
        await send(.light(.setTorch(true)))
        return light.isTorchOn ? .lightOn : .lightUnavailable
    }

    /// Starts an interval series with ``ManualControlIntent/startInterval``, as the shutter in
    /// the Interval drive mode and Start in Interval Settings do, after choosing the request's
    /// interval, count and time with ``ManualControlIntent/setInterval(_:)``. It runs in full
    /// auto, or with the manual settings while manual controls are on; it never turns them on.
    /// Refused while the astro helper is on (``IntervalBlocker/astroIsOn``), as Start is, and
    /// when the interval isn't shorter than the time
    /// (``IntervalBlocker/intervalNotShorterThanTime``); the chosen values are kept then.
    ///
    /// - Parameters:
    ///   - series: The request's interval, count and time.
    ///   - inbox: The inbox, for its waits and timeouts.
    /// - Returns: How it ended.
    private func startInterval(_ series: IntervalShortcut, inbox: ShortcutInbox) async -> ShortcutOutcome {
        if let problem = await cameraProblem(inbox: inbox) { return .cameraUnavailable(problem) }
        if let refusal = photoRefusalInVideo { return refusal }
        guard canCapture, !isRunningSeries else { return .busy }
        guard intervalBlocker != .astroIsOn else { return .intervalBlockedByAstro }
        let settings = series.settings(over: manual.interval)
        guard settings.isIntervalShorterThanTime else { return .intervalNotShorterThanTime }
        await send(.manual(.setInterval(settings)))
        await send(.manual(.startInterval))
        return .intervalStarted
    }

    /// Stops the running interval series with ``ManualControlIntent/stopInterval``.
    ///
    /// - Returns: How it ended.
    private func stopInterval() async -> ShortcutOutcome {
        guard manual.intervalProgress != nil else { return .noIntervalRunning }
        await send(.manual(.stopInterval))
        return .intervalStopped
    }

    /// Limits autofocus to near or far subjects, or lifts the limit, with
    /// ``AutoControlIntent/setNearFocusLimit(_:)`` and ``AutoControlIntent/setFarFocusLimit(_:)``,
    /// as Close-Up and Far Focus in the tray do. The limit lasts while the camera runs on this
    /// lens, as the tray's does.
    ///
    /// - Parameters:
    ///   - range: The range.
    ///   - inbox: The inbox, for its waits and timeouts.
    /// - Returns: How it ended.
    private func setFocusRange(_ range: FocusRangeChoice, inbox: ShortcutInbox) async -> ShortcutOutcome {
        if let problem = await cameraProblem(inbox: inbox) { return .cameraUnavailable(problem) }
        switch range {
        case .unlimited:
            await send(.auto(.setNearFocusLimit(false)))
            await send(.auto(.setFarFocusLimit(false)))
        case .closeUp:
            guard manual.capabilities.supportsNearFocusLimit else { return .focusRangeUnavailable }
            await send(.auto(.setNearFocusLimit(true)))
        case .far:
            guard manual.capabilities.supportsFarFocusLimit else { return .focusRangeUnavailable }
            await send(.auto(.setFarFocusLimit(true)))
        }
        return .focusRangeSet(range)
    }

    /// Measures the white balance from the middle of the picture and sets it, with
    /// ``ManualControlIntent/takeWhiteBalanceMeasurement``, as Set in the White Balance dial does
    /// (issue #418). No box is shown: the person holds the gray card before the request.
    ///
    /// - Parameter inbox: The inbox, for its waits and timeouts.
    /// - Returns: How it ended.
    private func measureWhiteBalance(inbox: ShortcutInbox) async -> ShortcutOutcome {
        if let problem = await cameraProblem(inbox: inbox) { return .cameraUnavailable(problem) }
        guard canMeasureWhiteBalance else { return .whiteBalanceMeasurementUnavailable }
        await send(.manual(.takeWhiteBalanceMeasurement))
        switch manual.whiteBalanceMeasurement {
        case .held: return .whiteBalanceMeasured(isAtCameraLimit: false)
        case .heldAtCameraLimit: return .whiteBalanceMeasured(isAtCameraLimit: true)
        case .none, .aiming, .failed: return .whiteBalanceNotMeasured
        }
    }

    /// Chooses a lens's photo size in the person's settings
    /// (``NopeSettings/setPhotoSize(_:for:)``), as Settings > Photo Size does. The lenses and
    /// their sizes are known once the camera has started.
    ///
    /// - Parameters:
    ///   - request: The lens and the size.
    ///   - settings: The person's settings, or `nil` when the interface stores none.
    ///   - inbox: The inbox, for its waits and timeouts.
    /// - Returns: How it ended.
    private func setPhotoSize(
        _ request: PhotoSizeShortcut, settings: NopeSettings?, inbox: ShortcutInbox
    ) async -> ShortcutOutcome {
        if let problem = await cameraProblem(inbox: inbox) { return .cameraUnavailable(problem) }
        let chosen = request.lens.map { requested in capabilities.flatMap { requested.lens(in: $0.lenses, display: display) } } ?? selectedLens
        guard let lens = chosen else { return .lensUnavailable }
        guard let settings, let size = request.dimensions(on: lens) else { return .noPhotoSizeChoice }
        // A new size restarts the camera, which would end a burst or a series part-way
        // (``photoSizeChangeBlocker``).
        guard canChangePhotoSize else { return .busy }
        settings.setPhotoSize(size, for: lens)
        return .photoSizeSet
    }

    /// Waits for the camera to finish starting, at most ``ShortcutInbox/startTimeoutSeconds``,
    /// then says why it can't take a photo, if it can't. A camera paused for being idle starts
    /// first, and the request is then carried out (docs/design/release-1.1.md, 37.3). A request that
    /// brought the app back from the background waits until the system ends the camera's
    /// background interruption (issue #126).
    ///
    /// - Parameter inbox: The inbox, for its wait and timeout.
    /// - Returns: Why the camera can't take a photo, or `nil` when it can.
    func cameraProblem(inbox: ShortcutInbox) async -> CameraUnavailability? {
        await resumeFromIdlePause(by: .assistantRequest)
        _ = await inbox.wait(timeoutSeconds: ShortcutInbox.startTimeoutSeconds) { !self.isStartingCamera }
        switch state {
        case .needsPermission: return .needsPermission
        case .permissionDenied: return .permissionDenied
        case .unavailable: return .noCamera
        case .starting: return .notRunning
        case .ready: return sessionStatus.canCapture ? nil : .notRunning
        }
    }

    /// Whether the camera is still checking access or starting a session, or is still interrupted
    /// because the app was in the background.
    ///
    /// AVFoundation interrupts the camera while the app is in the background and ends the
    /// interruption by itself once the app is back
    /// (`AVCaptureSession.InterruptionReason.videoDeviceNotAvailableInBackground`). Siri's request
    /// can arrive in between, right after the system moved the app to the foreground; left out,
    /// it ended with "The camera isn't available right now." and no photo (issue #126). Any other
    /// interruption, such as a call, is reported at once: nobody knows when it ends.
    private var isStartingCamera: Bool {
        switch state {
        case .starting: true
        case .ready: [.stopped, .starting, .interrupted(.backgrounded)].contains(sessionStatus)
        default: false
        }
    }

    /// The outcome a capture status reports, with the photos saved before a part-way failure
    /// (``lastPressPhotos``): a bracket or burst that saved some of its photos and then failed
    /// answers how many of how many were saved, and Photos Saved is that number (third review
    /// of 1.0.0, question 6).
    ///
    /// - Parameters:
    ///   - status: The status after the photos.
    ///   - planned: How many photos were planned.
    /// - Returns: The outcome.
    func outcome(of status: CaptureStatus, planned: Int) -> ShortcutOutcome {
        guard case .failed = status, !lastPressPhotos.isEmpty else { return outcome(of: status) }
        return .savedSome(saved: lastPressPhotos.count, total: max(planned, lastPressPhotos.count))
    }

    /// The outcome a capture status reports.
    ///
    /// - Parameter status: The status after the photo.
    /// - Returns: The outcome.
    func outcome(of status: CaptureStatus) -> ShortcutOutcome {
        switch status {
        case .saved(let photo): .saved(isSigned: photo.signature == .signed)
        case .savedBracket(let photos), .savedBurst(let photos):
            .savedSeveral(count: photos.count, allSigned: photos.allSatisfy { $0.signature == .signed })
        case .failed(let error): .notSaved(error)
        case .idle, .capturing, .saving: .notSaved(.notRunning)
        }
    }
}

/// What a request's photos recorded when they ran (issue #149): whether they began. A shot at
/// the end of a countdown that didn't begin was refused, which a request answers apart from a
/// canceled countdown.
@MainActor
final class ShortcutShot {
    /// Whether the photos began. `false` until they run.
    var began = false

    /// Creates a record of photos that haven't run.
    init() {}
}

/// The first of two answers to a waiting task: whichever comes first resumes it, and the other
/// is dropped.
@MainActor
final class FirstAnswer {
    /// The waiting task, until the first answer.
    private var continuation: CheckedContinuation<Bool, Never>?

    /// Creates the answer for a waiting task.
    ///
    /// - Parameter continuation: The waiting task.
    init(_ continuation: CheckedContinuation<Bool, Never>) {
        self.continuation = continuation
    }

    /// Resumes the waiting task with this answer, if no answer came before.
    ///
    /// - Parameter value: The answer.
    func give(_ value: Bool) {
        continuation?.resume(returning: value)
        continuation = nil
    }
}
