import Foundation

/// The Camera Control's light press (Half-Press, issue #130; docs/design/release-1.1.md, 3A).
///
/// The lock a light press sets is the lock the camera already has (`AVCaptureDevice`'s `.locked`
/// focus and exposure modes, as AF-L and AE-L use), with a different lifetime: it starts with the
/// light press and ends when the button is let go. A full press while it is held takes the photo
/// with the locked values; the lock then ends once that photo's exposure has started, never before
/// it (decision 72 for Timer and Interval, where the press starts a countdown or a series).
///
/// The lock never outlives the press otherwise: leaving the app, the camera stopping, a lens or
/// mode change, Manual Controls turning on, or the button's events ending without a release each
/// end it. While it holds, the person's own controls are kept apart and applied again when it ends
/// (`ManualControlsModel.holdsControls`), so a light press never changes a setting.
extension CameraModel {
    /// Whether something stops a light press now (docs/design/release-1.1.md, 3A.4):
    /// - the camera can't take a photo: it isn't running, the buttons aren't the app's, the
    ///   viewer or the compare view is open, or a save holds the shutter (``canTakeNextPhoto``);
    /// - a countdown, burst, interval series, astro run or focus bracket runs;
    /// - something already holds focus or exposure: Lock under the focus square, Manual Controls
    ///   (with AE-L and AF-L, which only they offer), the astro helper's own exposure, or a focus
    ///   bracket, which moves the focus itself.
    var halfPressIsBlocked: Bool {
        !handlesHardwareButtons || !canTakeNextPhoto || isViewerOpen || hardwarePressClosedViewer || isRunningSeries
            || manual.isEnabled || manual.focusTarget?.isLocked == true || manual.holdsControls || astro.isOn
            || isFocusBracketOn || bracketing.rangeEditing != nil
    }

    /// Whether what a full press started may still take its first photo: a countdown, a photo in
    /// the camera, an interval series, an astro run or a bracket. While it is `true` a committed
    /// lock waits; once it is `false` without a photo (a canceled countdown, a failed photo), the
    /// lock ends.
    private var halfPressWorkIsPending: Bool {
        drive.countdown.isRunning || captureStatus == .capturing || manual.intervalProgress != nil || astro.isRunning
            || bracketing.isRunning || bracketProgress != nil
    }

    /// The Camera Control's light press moved. Call it straight from the button's event, as
    /// ``shutter(_:from:press:)`` is called, so the press, the full press and their releases are
    /// handled in the order they happened.
    ///
    /// A light press locks what ``HalfPressModel/choice`` names (``HalfPressRule``), unless
    /// something stops it (`halfPressIsBlocked`); its release or cancellation unlocks, unless a
    /// full press came meanwhile, whose first photo then ends the lock. A light press while a lock
    /// already holds does nothing.
    ///
    /// Counts as the person's action (``activityCount``), as a shutter press does.
    ///
    /// Side effects: sets the camera's focus and exposure modes.
    ///
    /// - Parameter phase: How the light press moved.
    public func lightPress(_ phase: LightPressPhase) {
        countAction()
        switch phase {
        case .pressed: beginHalfPress()
        case .released, .cancelled: lightPressEnded()
        }
    }

    /// Locks what the choice names, if anything may be locked now.
    private func beginHalfPress() {
        guard halfPress.lock == nil else { return }
        guard let lens = selectedLens, let backend = manual.backend,
            let lock = HalfPressRule.lock(
                for: halfPress.choice, supportsFocusLock: lens.manualControls.supportsFocusLock,
                supportsExposureLock: lens.manualControls.supportsExposureLock, isBlocked: halfPressIsBlocked)
        else {
            halfPress.isHeldWithoutLock = true
            return
        }
        halfPress.generation += 1
        halfPress.lock = lock
        halfPress.isCommitted = false
        halfPress.isHeldWithoutLock = false
        halfPress.lastLockTookPhoto = false
        manual.holdsControls = true
        let controls = HalfPressRule.controls(
            lock, over: DeviceControls(settings: manual.settings, lens: lens, assist: manual.assist))
        let previous = halfPress.controlsTask
        halfPress.controlsTask = Task {
            await previous?.value
            // A camera that has just stopped refuses; the lock then ends with it (below).
            try? await backend.applyControls(controls)
        }
        endHalfPressWhenInvalid(generation: halfPress.generation)
    }

    /// The light press ended: unlocks, unless the press held no lock or a full press came, whose
    /// first photo ends the lock instead.
    private func lightPressEnded() {
        if halfPress.isHeldWithoutLock {
            halfPress.isHeldWithoutLock = false
            return
        }
        guard halfPress.lock != nil, !halfPress.isCommitted else { return }
        endHalfPress(tookPhoto: false)
    }

    /// A hardware shutter button moved while a light press may hold a lock. Called by
    /// `handleShutter(_:from:press:)` for each hardware event, after it handled the event.
    ///
    /// A full press that comes up outside a held burst takes the photo, or starts a countdown or a
    /// series: the lock is then committed to it and ends after the first photo it started
    /// (`halfPressExposureStarted()`), or when it ends without one. In a held burst the lock holds
    /// for every photo and ends when the light press is let go.
    ///
    /// - Parameters:
    ///   - phase: How the button moved.
    ///   - wasBurst: Whether the button was a held burst's shutter (``isBurstShutter``) before the
    ///     event.
    ///   - work: The work the event started, or `nil`.
    func halfPressShutterMoved(_ phase: ShutterPhase, wasBurst: Bool, work: Task<Void, Never>?) {
        guard halfPress.lock != nil, !halfPress.isCommitted, phase == .released, !wasBurst, let work else { return }
        halfPress.isCommitted = true
        let generation = halfPress.generation
        halfPress.commitTask = Task {
            await work.value
            _ = await ChangeWaiter.wait(timeoutSeconds: nil, sleep: drive.sleep) {
                self.halfPress.generation != generation || !self.halfPressWorkIsPending
            }
            guard halfPress.generation == generation else { return }
            endHalfPress(tookPhoto: false)
        }
    }

    /// A photo's exposure has started: the camera returned it (``beginPending(_:isBracket:)``, for
    /// a single photo, each photo of a countdown or series, the comparison shot and a bracket's
    /// last frame). Ends a lock committed to a full press, which never lasts beyond the first photo
    /// the press started.
    func halfPressExposureStarted() {
        guard halfPress.lock != nil, halfPress.isCommitted else { return }
        endHalfPress(tookPhoto: true)
    }

    /// Ends any lock a light press holds, as when the button's events end without a release, the
    /// app leaves the foreground or the buttons are given back (``cancelShutterHolds()``,
    /// ``hardwareButtonsTurnedOff()``). A light press held without a lock is forgotten too.
    func cancelHalfPress() {
        halfPress.isHeldWithoutLock = false
        endHalfPress(tookPhoto: false)
    }

    /// Ends the lock and gives the camera the person's own controls back.
    ///
    /// - Parameter tookPhoto: Whether a photo was taken with the lock.
    private func endHalfPress(tookPhoto: Bool) {
        guard halfPress.lock != nil else { return }
        halfPress.generation += 1
        halfPress.lastLockTookPhoto = tookPhoto
        halfPress.lock = nil
        halfPress.isCommitted = false
        manual.holdsControls = false
        let previous = halfPress.controlsTask
        halfPress.controlsTask = Task {
            await previous?.value
            await manual.applyCurrentControls()
        }
    }

    /// Ends the lock when the camera it was set on changes: it stops or isn't the app's any more,
    /// the lens or the drive mode changes, Manual Controls turn on, or the app leaves the
    /// foreground.
    ///
    /// - Parameter generation: The lock's number.
    private func endHalfPressWhenInvalid(generation: Int) {
        let lensID = selectedLensID
        let mode = drive.mode
        halfPress.invalidationTask = Task {
            _ = await ChangeWaiter.wait(timeoutSeconds: nil, sleep: drive.sleep) {
                self.halfPress.generation != generation || self.sessionStatus != .running
                    || self.selectedLensID != lensID || self.drive.mode != mode || self.manual.isEnabled
                    || !self.isInForeground
            }
            guard halfPress.generation == generation else { return }
            endHalfPress(tookPhoto: false)
        }
    }
}
