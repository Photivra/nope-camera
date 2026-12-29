import Foundation

/// The automatic aids: tap to focus and expose, the focus and exposure lock, exposure
/// compensation in full auto, the near focus limit, the fast shutter rule and the hints (issues
/// #35, #41, #51 and #56).
///
/// They work with manual controls off as well as on, and never change a manual setting: each
/// aid is added to the person's settings by ``DeviceControls/init(settings:lens:assist:)`` only
/// where that part of the camera is still automatic. ``CameraModel`` calls these methods for
/// ``AutoControlIntent`` values.
extension ManualControlsModel {
    /// The aids to send with the person's settings. The fast shutter limit is full auto's alone:
    /// with manual controls on, the person decides.
    var assist: AssistSettings {
        AssistSettings(
            focusTarget: focusTarget, nearFocusLimit: nearFocusLimit, longestShutter: isEnabled ? nil : longestAutoShutter,
            farFocusLimit: farFocusLimit, followsFaces: followsFaces, smoothsFocus: smoothsFocus,
            holdsAutomaticValues: holdsForRecording)
    }

    /// Whether the selected lens is autofocusing now: it can autofocus, and focus is neither set
    /// by hand nor locked in Manual Controls. The same rule ``DeviceControls/init(settings:lens:assist:)``
    /// follows, so it is `false` exactly when the camera gets no Close-Up or Far Focus limit.
    ///
    /// Close-Up and Far Focus (``nearFocusLimit``, ``farFocusLimit``) limit only autofocus
    /// (`AVCaptureDevice.autoFocusRangeRestriction`), so an interface shows them only while this
    /// is `true` (issue #91, docs/design/SETTING-SCOPE.md, 6). The person's choice is kept and is
    /// used again when focus returns to Auto. `false` before the camera is ready.
    public var autoFocusIsInUse: Bool {
        guard let lens else { return false }
        return capabilities.supportsAutoFocus && DeviceControls(settings: settings, lens: lens).focus == .automatic
    }

    /// Whether the selected lens can set exposure compensation now.
    public var canAdjustExposureCompensation: Bool {
        availability(of: .exposureCompensation) == .adjustable
    }

    // MARK: - Intents

    /// Aims autofocus and auto exposure at a point.
    ///
    /// - Parameters:
    ///   - viewfinderPoint: The point in the viewfinder, as drawn.
    ///   - devicePoint: The same point in the camera's coordinates.
    ///   - locks: Whether to lock focus and exposure there once they have adjusted.
    ///
    /// Does nothing on a lens without a focus or exposure point (some front cameras).
    func focus(at viewfinderPoint: FramePoint, devicePoint: FramePoint, locks: Bool) async {
        guard capabilities.supportsTapToFocus else { return }
        focusTarget = FocusTarget(viewfinderPoint: viewfinderPoint, devicePoint: devicePoint, isLocked: locks)
        await applyCurrentControls()
    }

    /// Moves the metering spot to a point of the Light Meter's picture (issue #243; design 20,
    /// decision 130): the tapped point becomes the one point auto exposure and Spot meter at,
    /// without moving focus (``FocusTarget/movesFocus`` off). With manual controls on or off: in
    /// full auto the page's Spot applies while it is open (``lightMeterMetering``). Does nothing
    /// unless ``canMoveMeteringSpot``.
    ///
    /// - Parameters:
    ///   - viewfinderPoint: The point in the picture, as drawn.
    ///   - devicePoint: The same point in the camera's coordinates.
    func moveMeteringSpot(to viewfinderPoint: FramePoint, devicePoint: FramePoint) async {
        guard canMoveMeteringSpot else { return }
        focusTarget = FocusTarget(
            viewfinderPoint: viewfinderPoint, devicePoint: devicePoint, isLocked: false, movesFocus: false)
        await applyCurrentControls()
    }

    /// Records whether the Light Meter page is open. When it closes, a spot placed on its picture
    /// goes back to the middle (design 20, decision 131): nothing on the camera screen would
    /// show the camera metering off-center.
    ///
    /// With manual controls off (issue #245; design 22, owner decision of 2026-12-09), opening the
    /// page sets Metering to the page's ``lightMeterMetering`` where the lens offers it, otherwise
    /// Center, and closing it returns Metering to Center. The controls are applied once, and only
    /// when something changed. Closing keeps Center even if the camera refuses it, so the next
    /// change sends Center again.
    ///
    /// - Parameter isOpen: Whether the page is open now.
    func setLightMeterOpen(_ isOpen: Bool) async {
        let wasOpen = isLightMeterOpen
        isLightMeterOpen = isOpen
        let droppedSpot = !isOpen && dropMeteringSpot()
        let metering: MeteringMode? =
            isEnabled || isOpen == wasOpen
            ? nil : isOpen && capabilities.meteringModes.contains(lightMeterMetering) ? lightMeterMetering : .center
        if let metering, metering != settings.metering {
            let previous = settings
            settings.metering = metering
            await apply(restoringOnFailure: isOpen ? previous : settings)
        } else if droppedSpot {
            await applyCurrentControls()
        }
    }

    /// Clears a spot placed on the Light Meter's picture, and leaves a point tapped on the
    /// camera's picture as it is. The caller applies the controls.
    ///
    /// - Returns: Whether there was one.
    func dropMeteringSpot() -> Bool {
        guard focusTarget?.movesFocus == false else { return false }
        focusTarget = nil
        return true
    }

    /// Returns focus and exposure to continuous auto at the center.
    func unlockFocus() async {
        guard focusTarget != nil else { return }
        focusTarget = nil
        await applyCurrentControls()
    }

    /// Sets exposure compensation, in EV, inside the lens's range. Works in full auto (issue
    /// #41) as well as with manual controls.
    ///
    /// - Parameter value: The compensation, in EV.
    func setExposureCompensation(_ value: Double) async {
        guard canAdjustExposureCompensation, let scale = scale(for: .exposureCompensation) else { return }
        let limited = value.limited(to: scale.range)
        guard limited != settings.exposureCompensation else { return }
        let previous = settings
        settings.exposureCompensation = limited
        await apply(restoringOnFailure: previous)
    }

    /// Moves exposure compensation a number of steps along its scale.
    ///
    /// - Parameter steps: How many steps, negative for darker.
    func stepExposureCompensation(by steps: Int) async {
        guard let scale = scale(for: .exposureCompensation) else { return }
        await setExposureCompensation(scale.value(from: settings.exposureCompensation, steppedBy: steps))
    }

    /// Turns the near focus limit on or off. Turning it on lifts the far limit: the camera
    /// has one range restriction (`AVCaptureDevice.autoFocusRangeRestriction`).
    ///
    /// - Parameter isOn: Whether autofocus is limited to near subjects. Turning it on does
    ///   nothing on a lens that can't limit its range.
    func setNearFocusLimit(_ isOn: Bool) async {
        guard isOn != nearFocusLimit, !isOn || capabilities.supportsNearFocusLimit else { return }
        nearFocusLimit = isOn
        if isOn { farFocusLimit = false }
        await applyCurrentControls()
    }

    /// Turns the far focus limit on or off. Turning it on lifts the near limit.
    ///
    /// - Parameter isOn: Whether autofocus is limited to far subjects. Turning it on does
    ///   nothing on a lens that can't limit its range.
    func setFarFocusLimit(_ isOn: Bool) async {
        guard isOn != farFocusLimit, !isOn || capabilities.supportsFarFocusLimit else { return }
        farFocusLimit = isOn
        if isOn { nearFocusLimit = false }
        await applyCurrentControls()
    }

    /// Lets detected faces steer autofocus and auto exposure, or stops them.
    ///
    /// - Parameter isOn: Whether faces steer them; `true` is the system's default.
    func setFollowsFaces(_ isOn: Bool) async {
        guard isOn != followsFaces else { return }
        followsFaces = isOn
        await applyCurrentControls()
    }

    /// Makes autofocus move the lens more slowly, or as fast as the camera does by itself.
    ///
    /// - Parameter isOn: Whether it moves more slowly.
    func setSmoothsFocus(_ isOn: Bool) async {
        guard isOn != smoothsFocus else { return }
        smoothsFocus = isOn
        await applyCurrentControls()
    }

    /// Notes whether photos ask for lens stabilization, and decides the steady hint again, whose
    /// limit counts the lens's stabilization only while they do.
    ///
    /// - Parameter isOn: Whether photos ask the camera to hold the lens steady.
    func setStabilizesLens(_ isOn: Bool) {
        guard isOn != stabilizesLens else { return }
        stabilizesLens = isOn
        updateSteadyHint()
    }

    /// Chooses how fast a shutter full auto prefers, and applies the new limit.
    ///
    /// - Parameter choice: The choice.
    func setFastShutter(_ choice: FastShutter) async {
        guard choice != fastShutter else { return }
        fastShutter = choice
        guard let lens else { return }
        guard limitsAutoShutter else { return }
        let limit = lastReading.map {
            AutoShutter.longestShutter(for: $0, lens: lens, fastShutter: choice, current: nil)
        } ?? AutoShutter.limits(for: lens, fastShutter: choice).first
        await setLongestAutoShutter(limit)
    }

    /// Hides the close-up suggestion until ``endCloseUpClosingIfDue()`` ends the closing.
    func dismissCloseUpSuggestion() {
        closeUpClosedAt = now()
        suggestsCloseUpLens = false
    }

    /// Ends a closing of the close-up suggestion once ``closeUpHintQuietTime`` has passed. Asked only
    /// when the lens changes, so a closed suggestion never comes back on the lens it was closed on.
    func endCloseUpClosingIfDue() {
        guard let closeUpClosedAt, now() - closeUpClosedAt >= closeUpHintQuietTime else { return }
        self.closeUpClosedAt = nil
    }

    /// Hides the steady hint until ``endSteadyHintClosingIfDue()`` ends the closing (issue #258).
    /// Only while the hint is wanted: closing it can't hide a hint that hasn't come yet.
    func dismissSteadyHint() {
        guard showsSteadyHint else { return }
        steadyHintClosedAt = now()
    }

    /// Ends a closing of the steady hint once ``steadyHintQuietTime`` has passed, but only while
    /// the hint isn't wanted: a closed hint never comes back while the same slow shutter lasts,
    /// only the next time the shutter becomes too slow. Asked at each reading; nothing waits.
    func endSteadyHintClosingIfDue() {
        guard !showsSteadyHint, let steadyHintClosedAt, now() - steadyHintClosedAt >= steadyHintQuietTime else { return }
        self.steadyHintClosedAt = nil
    }

    // MARK: - Holding for a recording

    /// Holds the exposure and the white balance the camera sets by itself, for a recording that starts
    /// (``VideoSettings/locksExposureAndWhiteBalance``). What the person set or locked stays theirs.
    ///
    /// The camera first gets a short time to finish adjusting
    /// (``ManualCaptureBackend/waitUntilSteady(atMost:)``). If it then refuses to hold them, the recording goes
    /// on without, and ``holdsForRecording`` stays `false`, so that no interface says otherwise.
    ///
    /// - Parameter isWanted: Whether the recording is still starting, asked after the wait.
    func holdForRecording(while isWanted: () -> Bool) async {
        guard let backend, let lens else { return }
        var held = assist
        held.holdsAutomaticValues = true
        let controls = DeviceControls(settings: settings, lens: lens, assist: held)
        if controls.holdsExposure || controls.holdsWhiteBalance { await backend.waitUntilSteady(atMost: recordingLockSettleTime) }
        guard isWanted() else { return }
        holdsForRecording = true
        do {
            try await backend.applyControls(DeviceControls(settings: settings, lens: lens, assist: assist))
        } catch {
            holdsForRecording = false
        }
    }

    /// Returns what ``holdForRecording(while:)`` held to automatic. Does nothing when nothing is held.
    func endHoldForRecording() {
        guard holdsForRecording else { return }
        holdsForRecording = false
        Task { await applyCurrentControls() }
    }

    // MARK: - Camera events

    /// Returns autofocus and exposure to the center when the scene changed, unless they are
    /// locked (`AVCaptureDevice.subjectAreaDidChangeNotification`, issue #35), or the Light Meter
    /// is open: the spot stays where it was placed while the person points the phone (issue
    /// #243; design 20, decision 131).
    func subjectAreaDidChange() async {
        guard let focusTarget, !focusTarget.isLocked, !isLightMeterOpen else { return }
        await unlockFocus()
    }

    /// Applies one reading to the aids: the fast shutter limit in full auto, the steady hint, the
    /// flicker hint, the too bright hint and the close-up suggestion.
    ///
    /// - Parameter reading: What the camera is using now.
    func record(_ reading: ExposureReading) async {
        if !isEnabled, focusTarget?.isLocked != true, AutoShutter.predatesLimit(reading, limit: longestAutoShutter) {
            // Taken before the camera applied full auto's limit (just after Manual, Astro or a
            // lens change): it would lift the limit, and show the hint, for an exposure the
            // camera no longer uses.
            return
        }
        lastReading = reading
        updateFlicker(reading)
        updateTooBright(reading)
        guard let lens else { return }
        if closeUpClosedAt != nil || settings.focus != nil || focusTarget?.isLocked == true || holdsControls {
            // Manual focus or a lock is the person's choice; nothing to suggest. So is a lens the
            // app itself holds near (an end of the focus range being set, a focus bracket's
            // frames): a near position or a move then is no sign of a subject too close to
            // focus (third review of 1.0.0, S4).
            closeUpDetector = CloseUpDetector()
            suggestsCloseUpLens = false
        } else {
            suggestsCloseUpLens = closeUpDetector.record(reading, at: now())
        }
        if !isEnabled, limitsAutoShutter {
            await setLongestAutoShutter(
                AutoShutter.longestShutter(
                    for: reading, lens: lens, fastShutter: fastShutter, current: longestAutoShutter))
        }
        updateSteadyHint()
    }

    // MARK: - Helpers

    /// Turns the camera's readings on, once.
    func startReadings() async {
        guard let backend, !readingsStarted else { return }
        readingsStarted = true
        await backend.setExposureReadingsEnabled(true)
    }

    /// Clears what belonged to the previous lens: the tapped point, the close-up state and the
    /// hint, and starts the new lens at its fastest fast-shutter limit until it reports a
    /// reading. A closing of the suggestion lasts through it for ``closeUpHintQuietTime``.
    func resetAidsForNewLens() {
        focusTarget = nil
        closeUpDetector = CloseUpDetector()
        endCloseUpClosingIfDue()
        suggestsCloseUpLens = false
        resetReadingAids()
    }

    /// Starts the fast shutter rule and the steady hint again from the lens's fastest limit,
    /// forgetting the last reading: after a lens change, and when manual controls turn on or off
    /// (Astro too), the readings taken before belong to another exposure. Without this, a limit
    /// lifted before Manual stayed lifted after it, and the hint stayed until enough new
    /// readings brought the limit back past the half-stop ``AutoShutter/returnMargin``. A closing
    /// of the hint lasts through it for ``steadyHintQuietTime``.
    func resetReadingAids() {
        showsSteadyHint = false
        endSteadyHintClosingIfDue()
        lastReading = nil
        updateFlicker(nil)
        updateTooBright(nil)
        longestAutoShutter = limitsAutoShutter ? lens.flatMap { AutoShutter.limits(for: $0, fastShutter: fastShutter).first } : nil
    }

    /// Turns the fast shutter rule and the steady hint on for Photo and off for Video, before the
    /// camera starts in the mode: they are rules for a sharp photo, and in a video the camera's auto
    /// exposure chooses the shutter for the frame rate.
    ///
    /// - Parameter isOn: Whether they apply.
    func setLimitsAutoShutter(_ isOn: Bool) {
        guard isOn != limitsAutoShutter else { return }
        limitsAutoShutter = isOn
        resetReadingAids()
    }

    /// Clears the tapped point and the near and far focus limits, for All Auto.
    ///
    /// - Returns: Whether anything changed.
    func resetAids() -> Bool {
        let changed = focusTarget != nil || nearFocusLimit || farFocusLimit
        focusTarget = nil
        nearFocusLimit = false
        farFocusLimit = false
        return changed
    }

    /// Sets the full-auto limit and applies it when it changed.
    ///
    /// - Parameter limit: The longest shutter in seconds, or `nil` to lift the limit.
    func setLongestAutoShutter(_ limit: Double?) async {
        guard limit != longestAutoShutter else { return }
        longestAutoShutter = limit
        if !isEnabled { await applyCurrentControls() }
        updateSteadyHint()
    }

    /// Decides whether to show "Hold it steady or use a tripod."
    /// (docs/design/device-feedback-1.0.md, section 4):
    ///
    /// - Video: never. The handheld rule is for a sharp photo (``limitsAutoShutter``).
    /// - Manual controls: never. The Shutter readout shows the speed in use, and the person has
    ///   chosen to decide.
    /// - Full auto: while the fast shutter limit is lifted and the camera's shutter is slower
    ///   than the lens's steady limit (``AutoShutter/steadyLimit(for:stabilizes:)``), which counts
    ///   the lens's stabilization only while photos ask for it (``stabilizesLens``). It turns off only at a
    ///   reading half a stop faster than the limit (``AutoShutter/returnMargin``), and between
    ///   the two it keeps its state. While the limit holds, the shutter is never slower than the
    ///   handheld rule, so the hint can't show.
    func updateSteadyHint() {
        // Before, for a quiet time that passed since the last reading; after, for a hint that is
        // no longer wanted.
        endSteadyHintClosingIfDue()
        defer { endSteadyHintClosingIfDue() }
        guard !isEnabled, limitsAutoShutter, let lens, let reading = lastReading, longestAutoShutter == nil,
            let limit = AutoShutter.steadyLimit(for: lens, stabilizes: stabilizesLens)
        else {
            showsSteadyHint = false
            return
        }
        showsSteadyHint = AutoShutter.showsSteadyHint(shutter: reading.exposureDuration, limit: limit, isShown: showsSteadyHint)
    }

    /// Sends the settings and aids to the camera. If it refuses, nothing is kept from the
    /// change except what the interface shows; if it isn't running, the controls are applied
    /// when it starts.
    func applyCurrentControls() async {
        await apply(restoringOnFailure: settings)
    }
}
