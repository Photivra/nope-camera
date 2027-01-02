import Foundation

/// The shutter's drive modes: single, the self-timer and bursts (issues #37, #39 and #46).
extension CameraModel {
    /// Whether the shutter should be enabled: a photo can be taken now, also while earlier single
    /// photos save (``canTakeNextPhoto``, issue #129), or a countdown, burst, interval series or
    /// astro run runs, which pressing the shutter stops. Not while a burst's last photos are
    /// being saved: a new burst waits for them (docs/design/BURST.md, decision 9). In the
    /// Interval drive mode, not while the interval is as long as the series' time or longer
    /// (``IntervalBlocker/intervalNotShorterThanTime``): the shutter would start nothing.
    ///
    /// In Video the shutter records: enabled while a recording can start (``canStartRecording``) or
    /// can be stopped, and not while one is being finished or saved, or waits for the camera to have a
    /// change (``VideoModel/waitsToStart``).
    public var canPressShutter: Bool {
        if video.isOn { return (canStartRecording && !video.waitsToStart) || (video.state.isActive && video.state != .stopping) }
        if drive.burstProgress?.isSaving == true { return false }
        if drive.isBusy || astro.isRunning || manual.intervalProgress != nil || bracketing.isRunning { return true }
        let startsNoSeries = drive.mode == .interval && intervalBlocker == .intervalNotShorterThanTime
        return canTakeNextPhoto && !startsNoSeries
    }

    /// Whether the shutter's photos can fire the flash. Not in Burst (docs/design/BURST.md,
    /// 3.1: "No flash in Burst, for one photo or many"), not with a bracket on
    /// (`AVCapturePhotoBracketSettings` takes no flash; ``CaptureRequest/flashMode``), and not
    /// with the astro helper on, whose frames are taken without it as a burst's are
    /// (`takeFrames`). Never in Video, where the shutter records.
    ///
    /// An interface shows the flash control and its state only while this is `true` (issue #92,
    /// docs/design/SETTING-SCOPE.md, 6). The person's choice (``LightModel/flashMode``) is kept
    /// and is used again in the other modes.
    public var shutterUsesFlash: Bool {
        !video.isOn && drive.mode != .burst && manual.bracket == nil && !bracketing.isFocusOn && !astro.isOn
    }

    /// The flash mode the shutter's next photo uses: ``LightModel/flashModeForCapture`` while
    /// the shutter can fire the flash (``shutterUsesFlash``), otherwise ``FlashMode/off``. What
    /// an interface shows as the flash in use, such as the Flash pill.
    public var flashModeForShutter: FlashMode {
        shutterUsesFlash ? light.flashModeForCapture : .off
    }

    /// Whether holding the shutter takes a burst (docs/design/BURST.md, 3.1): in Burst mode
    /// with the astro helper off, while no interval series or focus bracket runs, and never in
    /// Video, where the shutter records. An interface
    /// reports the shutter's phases (``DriveIntent/shutter(_:)``) only while this is `true`, and
    /// sends ``CameraIntent/capture`` otherwise. While a series runs the shutter stops it, in
    /// every drive mode; that includes a focus bracket that Take Bracket started in Burst mode.
    public var isBurstShutter: Bool {
        !video.isOn && drive.mode == .burst && !astro.isOn && manual.intervalProgress == nil && !bracketing.isRunning
    }

    /// The burst speeds offered on the selected lens: Fast, and Slow unless Fast measured under
    /// ``DriveModel/slowBurstMinimumFastRate`` on it in this session.
    public var burstSpeeds: [BurstSpeed] {
        drive.offersSlowBurst(on: selectedLensID) ? BurstSpeed.allCases : [.fast]
    }

    /// The speed a burst on the selected lens uses: the session's choice
    /// (``DriveModel/burstSpeed``) when the lens offers it, otherwise Fast.
    public var burstSpeed: BurstSpeed {
        burstSpeeds.contains(drive.burstSpeed) ? drive.burstSpeed : .fast
    }

    /// Whether the app should take the hardware shutter buttons (the volume buttons and the
    /// Camera Control): while the camera runs. At other times they keep their system behavior,
    /// as Apple asks of apps that can't respond to them (AVKit, `AVCaptureEventInteraction`,
    /// "isEnabled"). Not while the compare view is open (issue #55). While the Last Photo viewer
    /// is open (``isViewerOpen``) a press closes it and takes no photo.
    public var handlesHardwareButtons: Bool {
        sessionStatus.canCapture && !comparison.isPresented
    }

    /// The storage warning for the next photo with the selected lens and formats, or `nil`
    /// (issue #44). The photo's size is estimated with ``PhotoSizeEstimate``. It is about the drive
    /// ``storageWarningDrive`` when there is one, and about the device otherwise.
    public var storageWarning: StorageWarning? {
        guard let lens = selectedLens else { return nil }
        let bytes = PhotoSizeEstimate.bytes(for: lens, settings: saveSettings)
        guard let drive = storageWarningDrive else { return deviceStatus.storageWarning(bytesPerPhoto: bytes) }
        return deviceStatus.storageWarning(bytesPerPhoto: bytes, freeBytes: drive.freeBytes)
    }

    /// The drive ``storageWarning`` is about, or `nil` for the device: the one photos are saved to,
    /// while nothing keeps them from it (``photoDriveProblem``). There ``StorageWarning/full`` means
    /// that the next photo may not fit and then goes to Photos: the estimate is an upper one.
    ///
    /// Stability: stable since 1.3.
    public var storageWarningDrive: ExternalDrive? {
        photoDriveProblem == nil ? photoDrive : nil
    }

    /// What the shutter does: stops a running countdown, burst, focus bracket or interval
    /// series, or else applies the drive mode: one photo, the self-timer, a burst, a focus
    /// bracket or an interval series. While the astro helper is on, it starts or stops an astro
    /// run instead (``AstroModel``). While any series runs, the shutter stops it, in every drive
    /// mode and with either type of bracket on.
    func pressShutter() async {
        if video.isOn {
            await pressRecord()
            return
        }
        // A running focus bracket first, also one a Siri or Shortcuts request started: the
        // shutter stops it after the current frame, also while it is paused or counts down to
        // continue, whatever else is on (third review of 1.0.0, S3).
        if bracketing.isRunning {
            await pressFocusBracketShutter()
            return
        }
        if astro.isOn {
            pressAstroShutter()
            return
        }
        // A series started from Interval Settings, Siri or this mode: the shutter stops it, as
        // it stops a burst, also with a focus bracket on, which would otherwise start beside it
        // (third review of 1.0.0, S1).
        if manual.intervalProgress != nil {
            await send(.manual(.stopInterval))
            return
        }
        // The focus bracket: the shutter starts it, or cancels its start delay.
        if isFocusBracketOn {
            await pressFocusBracketShutter()
            return
        }
        if drive.countdown.isRunning {
            drive.countdown.cancel()
            return
        }
        if drive.burstProgress != nil {
            drive.requestBurstStop()
            return
        }
        switch drive.mode {
        case .single: await capture()
        case .timer(let delay): startTimer(seconds: delay.seconds)
        // A press that reports no phases (assistive activation, Space, an interface without a
        // held shutter) takes one photo; holding the shutter takes a burst (`.shutter`).
        case .burst: await takeBurst(frames: 1)
        case .interval: await send(.manual(.startInterval))
        }
    }

    /// Handles one drive intent.
    ///
    /// - Parameter intent: The intent.
    func handle(_ intent: DriveIntent) async {
        switch intent {
        case .setMode(let mode):
            drive.setMode(mode)
            await driveModeDidChange()
            keepTimerDelay()
        case .startTimer(let seconds): startTimer(seconds: seconds)
        case .cancelTimer: drive.countdown.cancel()
        case .stopBurst: drive.requestBurstStop()
        case .hardwareButton(let phase): await handleShutter(phase, from: .hardware, press: nil)?.value
        case .shutter(let phase): await handleShutter(phase, from: .onScreen, press: nil)?.value
        case .startBurst: await startBurst()
        case .setBurstSpeed(let speed): drive.setBurstSpeed(speed)
        case .setTimerDelay(let delay): await setTimerDelay(delay)
        }
    }

    /// Whether Timer is the chosen mode: a timer mode that is the self-timer's own, not a
    /// bracket's start delay, with the astro helper off. The app stores it, so the camera opens on
    /// Timer again after a relaunch (``NopeSettings/startsOnTimer``, issue #265).
    @_spi(NopeInternals) public var isOnTimer: Bool {
        currentShootingMode == .timer
    }

    /// The camera's Timer, Burst and Interval choices, which the app stores whenever they change
    /// (``NopeSettings/storeRememberedDrive(_:changedFrom:)``, issues #265 and #274).
    public var rememberedDrive: RememberedDrive {
        RememberedDrive(
            timerDelay: drive.timerDelay, burstSpeed: drive.burstSpeed, startsOnTimer: isOnTimer, interval: manual.interval)
    }

    /// Gives the camera the stored Timer, Burst and Interval choices when it opens (issue #265;
    /// decision 149 (a); issue #274): the delay, the burst speed and the interval series, and Timer
    /// as the mode when the camera was on Timer when it was last closed. With no stored choice (a
    /// new install, or an update from 1.0.0) the camera stays at 3 seconds, Fast and Single, and
    /// with no stored series it keeps its own. It opens on Timer only from Single, with no
    /// bracket or astro helper on, and never when the person hid Timer (Shooting Modes). Burst,
    /// Bracket and Interval as modes are never opened again.
    ///
    /// ``restoreCamera(from:)`` calls it, which the app and the Lock Screen camera call once their
    /// settings are read. It isn't the person's action, so it doesn't count as one (``CameraIntent/isActivity``). Each value goes
    /// through its intent, so nothing changes while a countdown or burst runs.
    ///
    /// - Parameter settings: The person's settings.
    public func restoreDrive(from settings: NopeSettings) async {
        await handle(.setBurstSpeed(settings.burstSpeed))
        await handle(.setTimerDelay(settings.timerDelay))
        // The series used last (issue #274). Never Interval as the mode: the camera doesn't
        // reopen on it (decision 149 of the 1.1.0 final plan).
        if let interval = settings.interval { await manual.handle(.setInterval(interval), capture: intervalCapture) }
        guard settings.startsOnTimer, currentShootingMode == .single, !settings.hiddenDriveModes.contains(.timer) else {
            return
        }
        await handle(.setMode(.timer(settings.timerDelay)))
    }

    /// Opens the camera on the app's factory camera (``NopeConfiguration/factoryCamera``;
    /// decision 202, as answered on 2026-12-19), then gives it the stored Timer and Burst choices
    /// (``restoreDrive(from:)``).
    ///
    /// The camera's lens, exposure, drive mode and astro values aren't stored, so the camera opens
    /// on the factory camera at every launch, as it does after Factory Defaults; the stored Timer
    /// and Burst choices, which are the person's, go on top, so an update keeps them. With
    /// ``CameraSetup/factory`` (full auto on the default lens), where the camera starts anyway,
    /// only the stored choices are applied. Another factory camera is applied through
    /// ``applyCameraSetup(_:manualControlsOn:)`` as soon as the camera is ready, or at once when
    /// it already is.
    ///
    /// The app and the Lock Screen camera call it once their settings are read, in place of
    /// ``restoreDrive(from:)``.
    ///
    /// - Parameter settings: The person's settings, whose configuration holds the factory camera.
    public func restoreCamera(from settings: NopeSettings) async {
        let setup = settings.configuration.factoryCamera
        if setup != .factory {
            pendingFactoryCamera = (setup, settings)
            if capabilities != nil { await applyPendingFactoryCamera() }
        }
        await restoreDrive(from: settings)
    }

    /// Applies the factory camera ``restoreCamera(from:)`` left waiting, once, with manual
    /// controls as the settings have them, then the stored Timer and Burst choices again, which
    /// the setup's drive mode replaced.
    func applyPendingFactoryCamera() async {
        guard let (setup, settings) = pendingFactoryCamera else { return }
        pendingFactoryCamera = nil
        _ = await applyCameraSetup(setup, manualControlsOn: settings.showsManualControls)
        await restoreDrive(from: settings)
    }

    /// Applies a preset's Timer and Burst choices after its camera setup (issue #265): the burst
    /// speed, and the delay. A preset saved before 1.1.0 holds no delay: its self-timer mode
    /// (``CameraSetup/drive`` with no bracket, focus bracket or Astro, whose start delay is their
    /// own) gives its delay, and anything else the default, 3 seconds, as its missing value reads.
    ///
    /// - Parameters:
    ///   - preset: The preset applied.
    ///   - remembered: The preset's choices, read from the settings as soon as they were replaced.
    func applyRememberedDrive(of preset: SettingsPreset, remembered: RememberedDrive) async {
        await handle(.setBurstSpeed(remembered.burstSpeed))
        var delay = remembered.timerDelay
        let setup = preset.camera
        if !NopeSettings.holdsTimerDelay(preset.settings), setup.bracket == nil, setup.focusBracket == nil,
           !setup.astroIsOn, case .timer(let saved) = CameraSetup.driveMode(named: setup.drive) {
            delay = saved
        }
        await handle(.setTimerDelay(delay))
    }

    /// Makes a self-timer mode's delay the one Timer uses next, as a delay chosen elsewhere (a
    /// preset, a mode word) is. A bracket's start delay is the bracket's own and is not kept.
    private func keepTimerDelay() {
        guard case .timer(let delay) = drive.mode, isOnTimer else { return }
        drive.setTimerDelay(delay)
    }

    /// Chooses the self-timer's delay, and in Timer mode the mode's delay with it, unless a
    /// countdown or burst runs (``DriveIntent/setTimerDelay(_:)``).
    ///
    /// - Parameter delay: The delay.
    private func setTimerDelay(_ delay: SelfTimerDelay) async {
        guard !drive.isBusy else { return }
        drive.setTimerDelay(delay)
        if isOnTimer { await handle(.setMode(.timer(delay))) }
    }

    /// Starts a burst that needs no holding (docs/design/BURST.md, 3.1), in burst mode with the
    /// astro helper off, when a photo can be taken and nothing runs.
    private func startBurst() async {
        guard drive.mode == .burst, !astro.isOn, canCapture, !drive.isBusy, !drive.isBurstPrepared else { return }
        await takeBurst(start: .started)
    }

    /// A shutter moved: the on-screen shutter in burst mode, or a hardware shutter button. Call
    /// it straight from the touch or the button's event, with no task in between, so presses and
    /// releases are handled in the order they happened (issue #100). The hold changes at once;
    /// the work (a photo, or a burst) starts in a task, which is returned.
    ///
    /// In burst mode a burst runs while the shutter is held: its first photo is requested when
    /// it goes down, and it ends when no shutter is down any more (each source has its own
    /// hold). In the other modes a hardware button acts as the shutter when it comes up, as the
    /// system Camera app does (AVKit, `AVCaptureEventInteraction`, "Capture a photo on press
    /// up"), and the on-screen shutter's phases are ignored: it sends ``CameraIntent/capture``
    /// instead. ``DriveIntent/shutter(_:)`` and ``DriveIntent/hardwareButton(_:)`` come here too.
    ///
    /// A press is numbered by its source, and its release carries the same number. A press or
    /// release that arrives late is dropped by its number, and a release that arrives before its
    /// press makes that press a tap (``ShutterHolds``), so a tap can never leave a burst running.
    ///
    /// Counts as the person's action (``activityCount``), as an intent does.
    ///
    /// Side effects: may take photos and add them to Photos.
    ///
    /// - Parameters:
    ///   - phase: How the shutter moved.
    ///   - source: Which shutter.
    ///   - press: The number of the press, counted by its source from 1, which the release of
    ///     that press repeats; `nil` for a caller that delivers in order and doesn't count: its
    ///     press is the next one and its release ends the latest.
    /// - Returns: The work the event started, or `nil` for none.
    @discardableResult
    public func shutter(_ phase: ShutterPhase, from source: ShutterSource, press: Int? = nil) -> Task<Void, Never>? {
        countAction()
        return handleShutter(phase, from: source, press: press)
    }

    /// Ends every shutter press that is down, as if each came up, so a held burst stops after the
    /// photo being taken (issue #101). Call it when the app leaves the active state: a press that
    /// is down then may never report coming up. Sending ``CameraIntent/setInForeground(_:)`` with
    /// `false` does it too. A burst that needs no holding is not stopped by it. A hardware press
    /// that closed the Last Photo viewer ends too, so the next press takes a photo. The release of
    /// a press it ended is dropped if it still arrives, so it takes no photo (issue #154).
    public func cancelShutterHolds() {
        drive.holds.releaseAll()
        hardwarePressClosedViewer = false
    }

    /// Ends a hardware button's press that is down, as if it were cancelled. Call it when
    /// ``handlesHardwareButtons`` becomes false while the scene stays active (an interruption,
    /// critical heat, the compare view opening): AVKit may then send no end or cancel for the
    /// press, and a hold left behind would let the next on-screen burst run on after the finger
    /// lifts (final review of 1.0.0, S6). A held burst stops after the photo being taken; a burst
    /// that needs no holding, and an on-screen press, are not affected. If the press's release
    /// still arrives later, it is dropped and takes no photo (issue #154).
    public func hardwareButtonsTurnedOff() {
        if drive.holds.cancel(.hardware) { _ = shutterCameUp(.cancelled, from: .hardware) }
        hardwarePressClosedViewer = false
    }

    /// Handles a shutter event without counting it as an action (see ``shutter(_:from:press:)``).
    ///
    /// - Parameters:
    ///   - phase: How the shutter moved.
    ///   - source: Which shutter.
    ///   - press: The press's number, or `nil`.
    /// - Returns: The work the event started, or `nil`.
    func handleShutter(_ phase: ShutterPhase, from source: ShutterSource, press: Int?) -> Task<Void, Never>? {
        guard phase == .pressed else {
            guard drive.holds.release(press, from: source) == .current else { return nil }
            return shutterCameUp(phase, from: source)
        }
        guard case .new(_, let isReleased) = drive.holds.press(press, from: source) else { return nil }
        let work = shutterWentDown(from: source)
        // Its release came first: the press is a tap.
        guard isReleased, let release = shutterCameUp(.released, from: source) else { return work }
        return Task {
            await work?.value
            await release.value
        }
    }

    /// A shutter went down; its hold is recorded.
    ///
    /// - Parameter source: Which shutter.
    /// - Returns: The burst it starts, or `nil`.
    private func shutterWentDown(from source: ShutterSource) -> Task<Void, Never>? {
        // With the Last Photo viewer open, a hardware button's press closes it and takes no
        // photo, from its first phase to its last (BUILD-SPEC.md, decision V1): the framing is
        // hidden.
        if source == .hardware, isViewerOpen || hardwarePressClosedViewer {
            isViewerOpen = false
            hardwarePressClosedViewer = true
            return nil
        }
        // Outside a held burst a shutter acts when it comes up.
        guard isBurstShutter else { return nil }
        guard !drive.isBusy, !drive.isBurstPrepared else { return nil }
        drive.prepareBurst(start: .held)
        return Task { await takeBurst(start: .held, isPrepared: true) }
    }

    /// A shutter came up, or its press was cancelled; its hold has ended.
    ///
    /// - Parameters:
    ///   - phase: How it moved: ``ShutterPhase/released`` or ``ShutterPhase/cancelled``.
    ///   - source: Which shutter.
    /// - Returns: The photo it takes, or `nil`.
    private func shutterCameUp(_ phase: ShutterPhase, from source: ShutterSource) -> Task<Void, Never>? {
        if source == .hardware, isViewerOpen || hardwarePressClosedViewer {
            isViewerOpen = false
            hardwarePressClosedViewer = false
            return nil
        }
        // Outside a held burst, a hardware button acts when it comes up, as a tap on the
        // on-screen shutter does. That includes a running interval series or astro run in Burst
        // mode, which the press stops and takes no burst. The on-screen shutter reports no phases
        // then (``isBurstShutter``), but a press it reported just before the series began must
        // still stop it when it comes up.
        guard isBurstShutter else {
            let stopsASeries = manual.intervalProgress != nil || astro.isRunning || bracketing.isRunning
            guard source == .hardware || stopsASeries, phase == .released else { return nil }
            return Task { await pressShutter() }
        }
        // Coming up, or cancelled, ends what the press started. A held burst ends by itself once
        // no shutter is down (``DriveModel/isBurstStopRequested``), so a second button's release
        // doesn't end it; any other burst stops. A countdown started another way (such as by
        // Siri) is cancelled as the shutter would.
        if let burst = drive.burstProgress {
            if burst.start != .held { drive.requestBurstStop() }
        } else if !drive.isBurstPrepared {
            drive.countdown.cancel()
        }
        return nil
    }

    /// Starts the self-timer, which takes one photo when it reaches zero, or what `shot` takes.
    /// Ignored while a photo can't be taken or a countdown or burst runs.
    ///
    /// - Parameters:
    ///   - seconds: The delay, in seconds.
    ///   - shot: What to take at zero instead of one photo, such as the burst or bracket a Siri
    ///     or Shortcuts request asked for (issue #62), or `nil` for one photo.
    func startTimer(seconds: Int, shot: (@MainActor () async -> Void)? = nil) {
        guard canCapture, !drive.isBusy else { return }
        drive.countdown.start(seconds: seconds) { [weak self] in
            // The timer's photo reports its own result (its Live Activity; a Siri, Shortcuts or
            // watch request that started it): no shutter photo joins it in the save queue
            // (issue #129, step 3).
            self?.ownResultCaptures += 1
            defer { self?.ownResultCaptures -= 1 }
            if let shot {
                await shot()
            } else {
                await self?.capture()
            }
        }
    }

    /// Takes a burst: single frames as fast as the camera is ready for them, each saved as its
    /// own photo through the same pipeline as any photo (metadata allowlist, read-back and
    /// signing per file). No frame is merged with another (AGENTS.md, "Honesty").
    ///
    /// Each frame is saved while the next is taken, so at most two frames are in memory at once
    /// (issue #46, "memory stays bounded"). The burst stops when the person stops it, at
    /// the app's ``DriveOptions/maximumBurstFrames``, when the next frame wouldn't fit in storage, when the
    /// camera stops, or at the first frame that can't be taken or saved. Every frame taken
    /// before that is still saved; nothing is dropped.
    ///
    /// A burst never fires the flash, as brackets don't: the flash can't recharge between rapid
    /// frames.
    ///
    /// A held or started burst runs at the session's speed (``burstSpeed``); a counted one
    /// always at Fast, so "as fast as the camera allows" in the Siri action stays true. A burst
    /// at Fast of three photos or more records its rate for the lens, which decides whether Slow
    /// is offered on it (``DriveModel/offersSlowBurst(on:)``).
    ///
    /// Side effects: may show the add-only Photos prompt; adds each photo to Photos.
    ///
    /// - Parameters:
    ///   - frames: The most frames to take: `nil` for a held or started burst, which takes the
    ///     app's ``DriveOptions/maximumBurstFrames``; 1 for a press that reports no phases; the
    ///     count a Siri or Shortcuts request asked for (issue #62).
    ///   - start: Who begins the burst.
    ///   - isPrepared: Whether a shutter press already asked for it (`DriveModel.prepareBurst`),
    ///     so a stop asked for since then still applies.
    func takeBurst(frames: Int? = nil, start: BurstStart = .counted, isPrepared: Bool = false) async {
        let frames = frames ?? driveOptions.maximumBurstFrames
        let end: BurstEnd = frames < driveOptions.maximumBurstFrames ? .countReached : .limitReached
        let speed: BurstSpeed = start == .counted ? .fast : burstSpeed
        let lensID = selectedLensID
        if !isPrepared { drive.prepareBurst(start: start) }
        let began = await takeFrames(
            limit: frames, tracker: drive, stopsOnLowBattery: false, endAtLimit: end,
            minimumInterval: speed.minimumFrameInterval)
        if !began { drive.abandonPreparedBurst() }
        // A press that could not begin a burst (the camera restarting after a lens change, a
        // photo still saving) leaves the previous burst in `lastBurst`; its rate belongs to the
        // lens that burst ran on, not to the one selected now.
        if began, speed == .fast, let lensID, let rate = drive.lastBurst?.rate {
            drive.recordFastRate(rate, on: lensID)
        }
    }

    /// Takes up to `limit` single frames back to back, each saved as its own photo while the
    /// next is taken: the loop behind a burst and an astro run (``AstroModel``). See
    /// `takeBurst()` for how frames are saved and when the run stops. Each frame carries the
    /// location when the Location switch is on, as a single photo does.
    ///
    /// At Fast the requests overlap (``CaptureQueue``; plan 1.1.0, 3.56, part 1): the next
    /// frame's request starts once the current frame's exposure has begun or its photo has
    /// returned, with at most two in flight. A stop starts no new request, and a request already
    /// in flight is finished and its photo saved.
    ///
    /// A burst's frames wait to be saved in a buffer (``SaveBufferPolicy``; part 2); an astro run
    /// keeps one frame waiting, as in 1.0.0 (part 5). Saves run one at a time in the order taken,
    /// each with its own development, read-back and signature, while the next frames are taken
    /// (part 3). A frame counts as saved, and as signed, only when its own
    /// save has ended with its signature written; a failed signature is only that frame's
    /// result; the run ends only when every frame's save has ended. When the buffer is full the
    /// run waits for the oldest save, and no frame is dropped.
    ///
    /// - Parameters:
    ///   - limit: The most frames to take.
    ///   - tracker: What the run reports its progress to.
    ///   - stopsOnLowBattery: Whether the run also stops when the battery is at or below
    ///     the app's ``TimingOptions/seriesStopBatteryLevel`` and not charging.
    ///   - endAtLimit: What the run reports when it takes all `limit` frames.
    ///   - pausesWithCamera: Whether the run pauses instead of stopping when the app leaves the
    ///     foreground or the camera pauses, and continues afterwards (the astro helper, issue
    ///     #64; see `pauseAstroRun()`). A frame cut short by the pause is taken again, also
    ///     when its error arrives before the pause does (`failureWasAPause()`).
    ///   - minimumInterval: The least time between the starts of two frames (a Slow burst), or
    ///     `nil` to take each as soon as the camera is ready. The run waits with the drive's
    ///     sleep and checks again whether to stop after the wait.
    /// - Returns: Whether the run began: `false` when no photo could be taken, the camera has no
    ///   lens or there is no save pipeline, and the tracker was not told of a run.
    ///
    /// Side effects: may show the add-only Photos prompt; adds each photo to Photos.
    @discardableResult
    func takeFrames(
        limit: Int, tracker: any FrameRunTracking, stopsOnLowBattery: Bool, endAtLimit: BurstEnd = .limitReached,
        pausesWithCamera: Bool = false, minimumInterval: Duration? = nil
    ) async -> Bool {
        guard canCapture || (pausesWithCamera && seriesShouldPause), let lens = selectedLens else { return false }
        guard let saver else {
            captureStatus = .failed(.savingUnavailable)
            return false
        }
        let settings = saveSettings
        var plan = saver.plan(for: settings.metadata)
        plan.location = location?.location(isOn: settings.metadata.isOn(.location))
        let request = captureRequest(for: lens, metadata: plan)
        let bytesPerPhoto = PhotoSizeEstimate.bytes(for: lens, settings: settings)
        tracker.beginRun()
        lastPressPhotos = []
        captureStatus = .capturing
        // Why the run must stop before another frame, with this many frames not yet saved.
        func reasonToStop(notYetSaved: Int) -> BurstEnd? {
            stopReason(tracker, bytesPerPhoto: bytesPerPhoto, stopsOnLowBattery: stopsOnLowBattery, notYetSaved: notYetSaved)
        }
        // A burst's frames get screen-size previews and its last frame a full-size one
        // (BurstPreviewSize); an astro series keeps the full size for every frame.
        let isBurst = tracker is DriveModel
        let fullSize = saver.viewer.previewMaximumPixelSize
        var run = FrameRun(
            saver: saver, settings: settings, lens: lens,
            previewPixelSize: isBurst ? BurstPreviewSize.frame(screenLongSide: screenPixelSize, fullSize: fullSize) : fullSize)
        var queue = CaptureQueue(limit: limit, minimumInterval: minimumInterval, pausesWithCamera: pausesWithCamera)
        var end = endAtLimit
        var next: CaptureAttempt?
        // Why the run stops after the frame in flight, found when the next request would have
        // started.
        var stopAfterCurrent: BurstEnd?
        var taken = 0
        var lastStart: ContinuousClock.Instant?
        frames: while taken < limit {
            if pausesWithCamera, seriesShouldPause {
                // Every frame taken is saved before the pause, so nothing waits in memory.
                guard await drain(&run, tracker: tracker) else { break }
                guard await pauseAstroRun() else {
                    end = .stopped
                    break
                }
                continue
            }
            let attempt: CaptureAttempt
            if let early = next {
                attempt = early
                next = nil
            } else {
                if let reason = stopAfterCurrent ?? reasonToStop(notYetSaved: run.waiting.count) {
                    end = reason
                    break
                }
                // A Slow burst waits, then asks again whether to stop: a stop during the wait
                // takes no further photo.
                if let minimumInterval, let lastStart, await waitUntil(lastStart + minimumInterval),
                    let reason = reasonToStop(notYetSaved: run.waiting.count)
                {
                    end = reason
                    break
                }
                attempt = startCapture(request)
                queue.start()
                lastStart = attempt.start
            }
            // A held burst overlaps only after its first photo, so a tap still takes one photo
            // (BURST.md, 3.1): the shutter's release before that photo ends the burst with it.
            if queue.mayStartNext, taken > 0 || (tracker as? DriveModel)?.isHeldBurst != true {
                // The next request starts once this frame's exposure has begun, unless the run
                // is to stop: then the frame in flight is the last. A frame that returned an
                // error first ends the run with no request beside it.
                await waitForExposure(of: attempt)
                let failedFirst: Bool
                if exposureStartCount < attempt.exposureTarget, case .failure = await attempt.task.value {
                    failedFirst = true
                } else {
                    failedFirst = false
                }
                if failedFirst {
                    queue.stop()
                } else if let reason = (tracker as? DriveModel)?.stopsAfterFrameInFlight == true
                    ? .stopped : reasonToStop(notYetSaved: run.waiting.count + 1)
                {
                    stopAfterCurrent = reason
                    queue.stop()
                } else {
                    next = startCapture(request)
                    queue.start()
                }
            }
            let result = await attempt.task.value
            queue.finish()
            switch result {
            case .failure(let error):
                // A frame cut short by leaving the app or a camera pause is taken again after it.
                if pausesWithCamera, await failureWasAPause() { continue }
                run.failure = error
                break frames
            case .success(let photo):
                taken += 1
                tracker.recordTaken()
                run.save(photo, captureDuration: now() - attempt.start, takenAt: attempt.takenAt, model: self)
                // An astro run keeps one frame waiting, as in 1.0.0: only saving and signing
                // overlap its frames (plan 1.1.0, 3.56, part 5; BURST.md, decision 12), so a stop
                // leaves at most one save to finish besides the last frame's own.
                let depth = pausesWithCamera
                    ? SaveBufferPolicy.fewestFrames
                    : SaveBufferPolicy.depth(
                        frameBytes: Self.bufferBytes(of: photo, previewLongestSide: saver.makesPreviews ? run.previewPixelSize : nil),
                        physicalMemory: physicalMemory,
                        isMemoryLow: saveQueue.isMemoryLow || keepsOneBurstFrameWaiting)
                // Saves that have ended are recorded at once, so the saved count moves and a
                // failed save stops the run; when the buffer is full, the run waits for the
                // oldest frame's save.
                while let oldest = run.waiting.first, oldest.ended.value || run.waiting.count > depth {
                    guard await collectOldest(&run, tracker: tracker) else { break frames }
                }
            }
        }
        // A request still in flight is finished, and its photo saved. When it fails, the run
        // reports the failure as it reports a failed frame before it, keeping the first one: a
        // photo that was asked for and not taken is never passed over in silence (issue #236).
        if let next {
            switch await next.task.value {
            case .success(let photo):
                taken += 1
                tracker.recordTaken()
                run.save(photo, captureDuration: now() - next.start, takenAt: next.takenAt, model: self)
            case .failure(let error):
                // Every exit that leaves a request in flight (a failed frame, a failed save) has
                // already recorded the failure that ended the run, which stays the first; this
                // error is kept only if none was. Written without `??`, whose second arm no run
                // reaches, so the line is covered as it runs.
                run.failure = [run.failure, error].compactMap { $0 }.first
            }
        }
        if !run.waiting.isEmpty {
            // No more photos are taken; a new burst waits until the last one is saved.
            (tracker as? DriveModel)?.beginSaving()
            _ = await drain(&run, tracker: tracker)
        }
        deviceStatus.refresh()
        finishRun(saved: run.saved, end: end, failure: run.failure, tracker: tracker)
        await giveLastFrameAFullSizePreview(&run)
        return true
    }

    /// The memory a frame holds while it waits to be saved (``SaveBufferPolicy``): its file, its
    /// reference RAW data when it has any, and its preview while it is made
    /// (``BurstPreviewSize/bytes(longestSide:)``).
    ///
    /// - Parameters:
    ///   - photo: The frame.
    ///   - previewLongestSide: The preview's longest side, or `nil` when no preview is made.
    /// - Returns: The bytes.
    static func bufferBytes(of photo: CapturedPhoto, previewLongestSide: Int?) -> Int {
        photo.data.count + (photo.rawImageData?.count ?? 0)
            + (previewLongestSide.map(BurstPreviewSize.bytes(longestSide:)) ?? 0)
    }

    /// Replaces the screen-size preview of a burst's last saved frame with a full-size one
    /// (the saver's ``ViewerLimits/previewMaximumPixelSize``), made off the main actor from the frame's saved files,
    /// which the run kept for this; then lets the files go. Nothing happens when the frame has
    /// no preview (made in the background, or released) or already has the full size.
    ///
    /// - Parameter run: The run, after its last save.
    private func giveLastFrameAFullSizePreview(_ run: inout FrameRun) async {
        defer { run.newest = nil }
        guard let newest = run.newest, sessionPhotos.newest?.preview != nil, let id = sessionPhotos.newest?.id
        else { return }
        let saver = run.saver
        let preview = await Task.detached {
            saver.preview(of: newest, maximumPixelSize: saver.viewer.previewMaximumPixelSize)
        }.value
        guard let preview, isInForeground else { return }
        sessionPhotos.replacePreview(of: id, with: preview)
    }

    /// Waits for the oldest waiting frame's save and records it.
    ///
    /// - Parameters:
    ///   - run: The run's frames.
    ///   - tracker: The run's progress.
    /// - Returns: `false` when the save failed: the run stops, keeping the first failure.
    private func collectOldest(_ run: inout FrameRun, tracker: any FrameRunTracking) async -> Bool {
        let oldest = run.waiting.removeFirst()
        guard let error = await collect(oldest, into: &run, tracker: tracker) else { return true }
        run.failure = run.failure ?? error
        return false
    }

    /// Waits for every waiting frame's save, in order, and records each. A failed save doesn't
    /// stop the others: every frame taken is still saved.
    ///
    /// - Parameters:
    ///   - run: The run's frames.
    ///   - tracker: The run's progress.
    /// - Returns: `false` when a save failed.
    private func drain(_ run: inout FrameRun, tracker: any FrameRunTracking) async -> Bool {
        var succeeded = true
        while !run.waiting.isEmpty {
            if await !collectOldest(&run, tracker: tracker) { succeeded = false }
        }
        return succeeded
    }

    /// Waits until a time on the model's clock, with the drive's sleep: before the next frame of
    /// a Slow burst. Returns at once when the time has passed; a sleep that throws ends the wait.
    ///
    /// - Parameter time: When the next frame may start.
    /// - Returns: Whether it waited.
    private func waitUntil(_ time: ContinuousClock.Instant) async -> Bool {
        let left = (time - now()) / .seconds(1)
        guard left > 0 else { return false }
        try? await drive.sleep(left)
        return true
    }

    /// Why the run should stop before the next frame, or `nil` to take it.
    ///
    /// - Parameters:
    ///   - tracker: The run's progress.
    ///   - bytesPerPhoto: The estimated size of one frame's files.
    ///   - stopsOnLowBattery: Whether a low battery stops the run.
    ///   - notYetSaved: How many frames were taken or are in flight whose files aren't saved
    ///     yet: the next frame must fit in storage beside them.
    private func stopReason(
        _ tracker: any FrameRunTracking, bytesPerPhoto: Int64, stopsOnLowBattery: Bool, notYetSaved: Int
    ) -> BurstEnd? {
        if tracker.isStopRequested { return .stopped }
        guard sessionStatus.canCapture else { return .cameraStopped }
        deviceStatus.refresh()
        if stopsOnLowBattery, deviceStatus.isBatteryBelow(deviceStatus.timing.seriesStopBatteryLevel) { return .batteryLow }
        return deviceStatus.fits(bytes: bytesPerPhoto * Int64(notYetSaved + 1)) ? nil : .storageFull
    }

    /// Waits for a frame's save and adds it to the run's saved frames and ``sessionPhotos``, and
    /// holds its files for sharing (``holdSeriesFrameFiles(_:)``). The run keeps the newest saved
    /// frame's files, for its full-size preview.
    ///
    /// - Parameters:
    ///   - frame: The frame's save, lens and time.
    ///   - run: The run.
    ///   - tracker: The run's progress.
    /// - Returns: The error when the save failed, otherwise `nil`.
    private func collect(
        _ frame: PendingFrame, into run: inout FrameRun, tracker: any FrameRunTracking
    ) async -> CaptureError? {
        switch await frame.save.value {
        case .success(let result):
            keepInSession(
                (result.saved, result.preview), lens: frame.lens, takenAt: frame.takenAt,
                previewWasSkipped: frame.ended.previewWasSkipped)
            // Each frame's files stay in memory so it can be shared, as a single photo's
            // (decision of 2026-12-09, item 32).
            holdSeriesFrameFiles(result.files)
            if run.keepsNewestFiles { run.newest = result.files }
            run.saved.append(result.saved)
            tracker.recordSaved()
            return nil
        case .failure(let error):
            return error
        }
    }

    /// Records how the run ended: the error of a failed frame, or the frames saved.
    ///
    /// - Parameters:
    ///   - saved: The frames saved.
    ///   - end: Why the run ended, when no frame failed.
    ///   - failure: The error of the frame that failed, or `nil`.
    ///   - tracker: The run's progress.
    private func finishRun(saved: [SavedPhoto], end: BurstEnd, failure: CaptureError?, tracker: any FrameRunTracking) {
        if let failure {
            tracker.endRun(.failed)
            captureStatus = .failed(failure)
        } else {
            tracker.endRun(end)
            captureStatus = saved.isEmpty ? .idle : .savedBurst(saved)
        }
    }

    /// Saves one frame, off the main actor.
    ///
    /// - Parameters:
    ///   - photo: The frame.
    ///   - saver: The save pipeline.
    ///   - settings: The settings the burst is taken with.
    ///   - captureDuration: How long the camera took to return the frame.
    ///   - distortionCorrection: The lens's distortion correction, for the details.
    ///   - makesPreview: Whether to make the preview: not while the app is in the background
    ///     (issue #104).
    ///   - previewPixelSize: The preview's longest side, in pixels (``BurstPreviewSize``).
    /// - Returns: The saved photo, its preview and its saved files, or the error.
    nonisolated static func saveResult(
        _ photo: CapturedPhoto, saver: PhotoSaver, settings: SaveSettings, captureDuration: Duration,
        distortionCorrection: DistortionCorrection?, makesPreview: Bool = true, previewPixelSize: Int
    ) async -> FrameSaveResult {
        do {
            let result = try await saver.saveReturningFiles(
                photo, settings: settings, captureDuration: captureDuration,
                distortionCorrection: distortionCorrection, makesPreview: makesPreview,
                previewPixelSize: previewPixelSize)
            return .success((result.saved, result.preview, result.files))
        } catch {
            return .failure(error)
        }
    }
}

/// A frame's save: the saved photo, its preview and its saved files, or the error.
typealias FrameSaveResult = Result<(saved: SavedPhoto, preview: PhotoPreview?, files: [PhotoFile]), CaptureError>

/// The frames of one run that are taken and not yet recorded as saved, with the run's save
/// pipeline: ``CameraModel`` saves them one at a time, in the order taken.
struct FrameRun {
    /// The save pipeline.
    let saver: PhotoSaver

    /// The settings the run is taken with.
    let settings: SaveSettings

    /// The lens the run is taken with.
    let lens: Lens

    /// The frames waiting for their save to be recorded, oldest first.
    var waiting: [PendingFrame] = []

    /// The frames saved, in order.
    var saved: [SavedPhoto] = []

    /// The first frame's error, or `nil`.
    var failure: CaptureError?

    /// The longest side of each frame's preview, in pixels (``BurstPreviewSize``).
    let previewPixelSize: Int

    /// The newest saved frame's files, kept while its previews are smaller than the full size,
    /// for the last frame's full-size preview; `nil` otherwise.
    var newest: [PhotoFile]?

    /// The newest save, which the next one waits for, so saves run one at a time in order.
    private var lastSave: Task<FrameSaveResult, Never>?

    /// Creates a run's record.
    ///
    /// - Parameters:
    ///   - saver: The save pipeline.
    ///   - settings: The settings the run is taken with.
    ///   - lens: The lens the run is taken with.
    ///   - previewPixelSize: The longest side of each frame's preview, in pixels.
    init(saver: PhotoSaver, settings: SaveSettings, lens: Lens, previewPixelSize: Int) {
        self.saver = saver
        self.settings = settings
        self.lens = lens
        self.previewPixelSize = previewPixelSize
    }

    /// Whether the run keeps its newest saved frame's files: while its previews are smaller
    /// than the full size, so the last frame can get a full-size one.
    var keepsNewestFiles: Bool { previewPixelSize < saver.viewer.previewMaximumPixelSize }

    /// Starts a frame's save after the save before it, and adds the frame to ``waiting``.
    ///
    /// - Parameters:
    ///   - photo: The frame.
    ///   - captureDuration: How long the camera took to return it.
    ///   - takenAt: When its request started.
    ///   - model: The model, for the lens's distortion correction and the foreground.
    ///
    /// Whether the save makes a preview is decided when the save starts, not when the photo
    /// returned: a frame that waited in the buffer while the app left the foreground gets none
    /// (issue #104), as a single photo's save decides after its wait for its turn.
    @MainActor
    mutating func save(_ photo: CapturedPhoto, captureDuration: Duration, takenAt: Date, model: CameraModel) {
        let previous = lastSave
        let distortionCorrection = model.distortionCorrection(of: photo)
        let saver = saver
        let settings = settings
        let previewPixelSize = previewPixelSize
        let ended = SaveEnded()
        let save = Task { @MainActor in
            _ = await previous?.value
            let makesPreview = model.isInForeground
            ended.previewWasSkipped = !makesPreview
            let result = await CameraModel.saveResult(
                photo, saver: saver, settings: settings, captureDuration: captureDuration,
                distortionCorrection: distortionCorrection, makesPreview: makesPreview,
                previewPixelSize: previewPixelSize)
            ended.value = true
            return result
        }
        lastSave = save
        waiting.append(PendingFrame(save: save, lens: lens, takenAt: takenAt, ended: ended))
    }
}

/// A burst or series frame whose save is running, with what ``CameraModel/sessionPhotos`` keeps
/// about it.
struct PendingFrame {
    /// The save, which returns the saved photo and its preview, or the error.
    let save: Task<FrameSaveResult, Never>
    /// The lens the frame was taken with.
    let lens: Lens
    /// When the shutter took the frame.
    let takenAt: Date
    /// Whether the save has ended, so waiting for it doesn't wait, and whether it made no
    /// preview.
    let ended: SaveEnded

    /// Creates a pending frame.
    ///
    /// - Parameters:
    ///   - save: The running save.
    ///   - lens: The lens the frame was taken with.
    ///   - takenAt: When the shutter took the frame.
    ///   - ended: Set when the save has ended.
    init(save: Task<FrameSaveResult, Never>, lens: Lens, takenAt: Date, ended: SaveEnded) {
        self.save = save
        self.lens = lens
        self.takenAt = takenAt
        self.ended = ended
    }
}

/// Whether a frame's save has ended (``PendingFrame/ended``), and whether it made no preview,
/// set on the main actor by the save.
@MainActor
final class SaveEnded {
    /// Whether the save has ended.
    var value = false

    /// Whether the save made no preview because it started while the app was in the background
    /// (issue #104). Set when the save starts.
    var previewWasSkipped = false

    /// Creates a flag that isn't set.
    nonisolated init() {}
}
