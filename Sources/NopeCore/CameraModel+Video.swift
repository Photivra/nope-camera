import Foundation

/// Video (issue #22): the mode, the video session and the recording's life
/// (docs/design/release-1.3.md, sections 1 and 2).
extension CameraModel {
    /// Why the camera can't change between Photo and Video now, or `nil` when it can.
    public var cameraModeChangeBlocker: CameraModeChangeBlocker? {
        if video.state.isActive { return .recording }
        if isRunningSeries { return .runningSeries }
        if isTakingPhoto { return .takingPhoto }
        if comparison.isPresented { return .comparing }
        return nil
    }

    /// Whether the record button can start a recording now: the camera runs in Video with
    /// something to record, and the last recording is saved.
    public var canStartRecording: Bool {
        video.isOn && video.plan != nil && sessionStatus.canCapture && video.state.canStart
    }

    /// Whether a photo can be taken now, during the recording: the camera gives one beside it
    /// (``VideoModel/photoFormat``), and the photos before it leave room (``SaveQueue``). An interface
    /// shows its button while a recording is in progress, paused or not, and ``VideoModel/photoFormat`` isn't `nil`, and
    /// enables it while this is `true`.
    public var canTakePhotoWhileRecording: Bool {
        guard video.state.isRecordingOrPaused, video.photoFormat != nil, sessionStatus.canCapture, captureStatus != .capturing,
            let lens = selectedLens
        else { return false }
        return saveQueue.hasRoom(nextPhotoSize: lens.photoSize(for: photoSizes[lens.id]))
    }

    /// Whether the recording in progress can be paused, or is paused and can go on: an interface shows its
    /// Pause button, or Resume, only while this is `true`. Never for a time-lapse, which already leaves
    /// time out, with a camera that can't pause (``VideoCaptureBackend/pausesRecordings``), or in an app
    /// that allows no time paused (``TimingOptions/recordingPauseLimit``).
    public var offersRecordingPause: Bool {
        video.state.isRecordingOrPaused && video.plan?.timeLapse == nil && video.backend?.pausesRecordings == true
            && timingOptions.recordingPauseLimit > .zero
    }

    /// Whether Video, as it is set up now, has a pause at all: the camera is in Video with a plan that
    /// isn't a time-lapse, the camera can pause (``VideoCaptureBackend/pausesRecordings``), and the app
    /// allows time paused (``TimingOptions/recordingPauseLimit``). An interface may keep its Pause
    /// button in place while this is `true`, dimmed until ``offersRecordingPause``, so that the
    /// button doesn't come and go with each recording.
    public var hasRecordingPause: Bool {
        guard let plan = video.plan, plan.timeLapse == nil else { return false }
        return video.isOn && video.backend?.pausesRecordings == true && timingOptions.recordingPauseLimit > .zero
    }

    /// Whether a recording is in progress while the battery is at or below the app's
    /// ``TimingOptions/seriesStopBatteryLevel`` and not charging (decision V37): an interface tells the
    /// person to stop soon, so that the recording is saved before the device turns off. Nothing stops
    /// the recording by itself, and no battery level is stored.
    public var isBatteryLowWhileRecording: Bool {
        video.state.isActive && deviceStatus.isBatteryBelow(deviceStatus.timing.seriesStopBatteryLevel)
    }

    /// The lens whose video choices an interface shows in Settings: the one in use, or the first
    /// that records when it can't. `nil` on a device that can't record.
    public var videoSettingsLens: Lens? {
        let recording = (capabilities?.lenses ?? []).filter { !video.capabilities.options(for: $0.id).isEmpty }
        return recording.first { $0.id == selectedLens?.id } ?? recording.first
    }

    /// About how many seconds more can be recorded, or `nil` when the free space or the format's
    /// data rate isn't known (``VideoPlan/estimatedBytesPerSecond``). An estimate: say "about".
    ///
    /// While recording it counts down from the room there was at the start, so the storage isn't
    /// read again and again (AGENTS.md, "Battery").
    ///
    /// - Parameter instant: Now, on the monotonic clock.
    /// - Returns: The seconds, never below 0.
    public func recordingSecondsLeft(at instant: ContinuousClock.Instant) -> Double? {
        switch video.state {
        case .recording(let start):
            let elapsed = start.duration(to: instant) / .seconds(1)
            return video.secondsLeftAtStart.map { max($0 - max(elapsed, 0), 0) }
        case .paused(let elapsed):
            return video.secondsLeftAtStart.map { max($0 - elapsed / .seconds(1), 0) }
        case .starting, .stopping:
            return video.secondsLeftAtStart
        case .idle, .saving, .saved, .failed:
            return estimatedRecordingSeconds
        }
    }

    /// The seconds there is room for before a recording starts, or `nil` when unknown.
    private var estimatedRecordingSeconds: Double? {
        let isSigned = saveSettings.metadata.signsPhotos
        if video.place.isOnDevice, let plan = video.plan, plan.timeLapse == nil, let reserved = video.reservedStorage,
            reserved.isUsed(for: plan.format.codec), let rate = plan.estimatedBytesPerSecond
        {
            let seconds = { (free: Int64) in
                RecordingTimeLeft.seconds(freeBytes: free, reservedBytes: 0, recordedBytes: 0, bytesPerSecond: rate, isSigned: false)
            }
            // The signed copy is written to the ordinary storage, which must hold it too.
            guard isSigned, let free = deviceStatus.availableStorageBytes, let copy = seconds(free) else {
                return seconds(reserved.remainingBytes)
            }
            return seconds(reserved.remainingBytes).map { min($0, copy) }
        }
        // A chosen drive that is missing counts as the device: the recording goes there.
        let bytes = if let drive = video.place.drive { drive.freeBytes } else { deviceStatus.availableStorageBytes }
        guard let rate = video.plan?.estimatedBytesPerSecond, let free = bytes else { return nil }
        // Also Save Unmodified makes a second file of the same rate beside the one with the style.
        let files: Double = videoLook?.keepsUnmodified == true ? 2 : 1
        return RecordingTimeLeft.seconds(
            freeBytes: free, reservedBytes: 0, recordedBytes: 0, bytesPerSecond: rate * files,
            isSigned: isSigned)
    }

    /// Reads the space the device keeps free for ProRes recordings, and restarts the camera in another
    /// format when ProRes can, or can no longer, be recorded to the device.
    func readReservedStorage() async {
        let allowed = video.reservedStorage?.allowsProRes
        video.reservedStorage = await video.backend?.reservedVideoStorage()
        // Full again, or gone: nothing is missing any more.
        if video.reservedStorage?.isShort != true { video.reservedStorageWasNotFilled = false }
        if (video.reservedStorage?.allowsProRes ?? true) != (allowed ?? true) { await applyWaitingVideoChanges() }
    }

    /// Checks, before a recording to the device starts, that iOS takes it: where ProRes needs the space
    /// kept free for it, iOS must have filled it up again, and enough must be left.
    ///
    /// **Assumption** until a device check: that filling it takes a moment only, so the record button
    /// waits for it.
    ///
    /// - Parameter plan: What is recorded.
    /// - Throws: ``RecordingError/startFailed`` when iOS wouldn't take it.
    private func checkReservedStorage(for plan: VideoPlan) async throws(RecordingError) {
        guard plan.format.codec != .hevc, video.reservedStorage?.isRequired == true else { return }
        await reservedStorageFill?.value
        await readReservedStorage()
        guard video.reservedStorage?.isUsed(for: plan.format.codec) == true else { throw .startFailed }
    }

    /// Asks the system to fill that space up again after a recording used some, unless too little free
    /// space would be left for photos (``ReservedVideoStorage/canBeFilled(freeBytes:)``). A recording
    /// that starts meanwhile is written to the ordinary storage.
    func fillReservedStorage() {
        reservedStorageFill = Task {
            // Not kept yet: with little left, the camera would change its format only until it is filled.
            guard let reserved = await video.backend?.reservedVideoStorage() else { return }
            deviceStatus.refresh()
            guard reserved.canBeFilled(freeBytes: deviceStatus.availableStorageBytes) else {
                // Not asked for, so that photos keep their room: the space stays short, and says so.
                video.reservedStorageWasNotFilled = reserved.isShort
                await readReservedStorage()
                return
            }
            video.reservedStorage = ReservedVideoStorage(
                capacityBytes: reserved.capacityBytes, remainingBytes: reserved.remainingBytes, activities: [.filling],
                isRequired: reserved.isRequired)
            await video.backend?.fillReservedVideoStorage()
            // iOS fills it as far as the free space allows, and reports nothing else to the app here
            // (`AVError.notEnoughSpaceForProVideoStorageReplenishment`), so what is left tells.
            video.reservedStorageWasNotFilled = await video.backend?.reservedVideoStorage()?.isShort == true
            await readReservedStorage()
        }
    }

    /// Whether the camera holds the white balance, though the person left it on automatic: in Video
    /// with a format that needs it (``VideoPlan/holdsWhiteBalance``), where choosing automatic again
    /// measures the scene again, and while a recording locks it
    /// (``VideoSettings/locksExposureAndWhiteBalance``).
    public var holdsAutomaticWhiteBalance: Bool {
        manual.holdsAutomatic(.whiteBalance)
            || video.isOn && video.plan?.holdsWhiteBalance == true && manual.settings.whiteBalance == nil
    }

    /// Whether a recording is in progress in a format that needs one white balance from start to end
    /// (``VideoPlan/holdsWhiteBalance``): ProRes RAW.
    var recordingHoldsWhiteBalance: Bool {
        video.state.isActive && video.plan?.holdsWhiteBalance == true
    }

    /// Whether the white balance can be measured from a neutral surface now
    /// (``ManualControlIntent/beginWhiteBalanceMeasurement``): where the manual controls allow it
    /// (``ManualControlsModel/canMeasureWhiteBalance``), and not during a recording that needs one
    /// white balance from start to end. An interface offers Measure, and Set, only while it is `true`.
    public var canMeasureWhiteBalance: Bool {
        manual.canMeasureWhiteBalance && !recordingHoldsWhiteBalance
    }

    /// Whether the next recording's file keeps the lens's correction data for an editor: ProRes RAW,
    /// with ``MetadataItem/lensCorrections`` on, on a lens whose correction an app controls. The
    /// viewfinder then shows the corrected picture, and the file's isn't corrected (decision V14).
    public var keepsLensCorrectionDataInVideo: Bool {
        video.isOn && video.plan?.format.isRAW == true && saveSettings.metadata.isOn(.lensCorrections)
            && selectedLens?.distortionCorrection.isSwitchable == true
    }

    /// The picture style the viewfinder shows and the next photo or recording is saved with, or `nil`
    /// for none. While a recording is in progress it is the recording's own, whatever is chosen since.
    ///
    /// In Video only a format that takes styles has one (``VideoFormat/takesPictureStyles``): Log and
    /// RAW video never do (decision V9).
    public var appliedPictureStyle: PictureStyle? {
        guard video.isOn else { return saveSettings.pictureStyle }
        return video.state.isActive ? video.saveSettings.pictureStyle : videoStyle
    }

    /// The style the next recording takes, or `nil` for none.
    private var videoStyle: PictureStyle? { video.plan.flatMap { videoStyle(for: $0) } }

    /// The style a recording of a plan takes, or `nil` for none.
    ///
    /// - Parameter plan: What is recorded.
    /// - Returns: The chosen style, where the format and the app take one.
    private func videoStyle(for plan: VideoPlan) -> PictureStyle? {
        guard plan.format.takesPictureStyles, video.pictureStyleOptions != nil else { return nil }
        return Self.pictureStyle(saveSettings.chosenPictureStyle, in: pictureStyles)
    }

    /// The look the next recording is made through, or `nil` for none: its style, without a tone
    /// curve, with Video's own Also Save Unmodified (decision V11). Its files aren't chosen yet.
    private var videoLook: RecordingLook? {
        guard let style = videoStyle, let options = video.pictureStyleOptions else { return nil }
        return RecordingLook(
            look: CopyRendering.styled(with: style, toneCurve: false, options: options).look,
            keepsUnmodified: video.settings.alsoSavesUnmodified, unmodifiedFile: nil)
    }

    /// Whether the camera runs in Video, ready for other files than the next recording makes.
    private var needsOtherVideoFiles: Bool {
        guard video.isOn, sessionStatus.canCapture, let running = runningVideoRequest,
            let next = selectedLens.flatMap(videoRequest)
        else { return false }
        return next.lookUse != running.lookUse
    }

    /// Restarts the camera in Video when the chosen style changes which files a recording makes: from
    /// none to one, or back. Changing from one style to another doesn't. ``startSession()`` calls it at
    /// its end, for a style chosen while the camera was starting.
    ///
    /// One change runs at a time (``videoLookChange``), so the camera isn't started twice for a style
    /// chosen just before the record button is pressed. During a recording the change waits for its end.
    func followVideoLook() {
        guard videoLookChange == nil, needsOtherVideoFiles else { return }
        cameraChanges += 1
        videoLookChange = Task {
            defer { cameraChanges -= 1 }
            repeat { await applyWaitingVideoChanges() } while needsOtherVideoFiles && cameraModeChangeBlocker == nil
            videoLookChange = nil
        }
    }

    /// Handles one of Video's intents.
    ///
    /// - Parameter intent: The intent.
    ///
    /// Side effects: may restart the camera, ask for the microphone, and start or stop a recording.
    func handle(_ intent: VideoIntent) async {
        switch intent {
        case .setMode(let mode):
            // An interface that stores the mode sends back one an assistant just set: no change.
            if mode != video.mode { video.defersMicrophoneQuestion = false }
            await setCameraMode(mode)
        case .setOffer(let offer):
            video.offer = offer
            await applyWaitingVideoChanges()
        case .setSettings(let settings):
            video.settings = settings.clamped
            await applyWaitingVideoChanges()
            await applySoundControls()
        case .setRecordRun(let recordRun):
            video.recordRun = recordRun
        case .setStartDelay(let delay):
            guard !drive.countdown.isRunning, !video.state.isActive else { return }
            video.startDelay = delay
        case .startRecording:
            await startRecording()
        case .stopRecording:
            await video.requestStop(.person)
        case .pauseRecording:
            guard offersRecordingPause else { return }
            await video.pause(at: now(), limit: timingOptions.recordingPauseLimit, clock: clock)
        case .resumeRecording:
            await video.resume(at: now())
        case .takePhoto:
            await takePhotoWhileRecording()
        case .findDrives:
            await findDrives()
        case .readReservedStorage:
            await readReservedStorage()
        case .openReservedStorageSettings:
            await video.backend?.openReservedVideoStorageSettings()
        case .clearClipping:
            video.sound.clearClipping()
        case .findMicrophones:
            await findMicrophones()
        case .markGoodTake:
            if let (old, new) = await video.markGoodTake() { sessionPhotos.replaceRecording(old, with: new) }
        case .answerHeldRecording(let keep):
            video.answerHeldRecording(keep: keep)
        case .dismissResult:
            video.goodTake = nil
            if case .saved = video.state { video.state = .idle }
            if case .failed = video.state { video.state = .idle }
        }
    }

    /// Changes the mode and restarts the camera in it.
    ///
    /// - Parameter mode: The mode asked for.
    func setCameraMode(_ mode: CameraMode) async {
        // Before the camera is read, Video is taken as a wish that ``discoverVideo()`` checks.
        guard mode != video.mode, video.offer.allows(mode), cameraModeChangeBlocker == nil,
            mode == .photo || video.isAvailable || (capabilities == nil && video.options != nil)
        else { return }
        // The astro helper sets the camera for its own long exposures; it is photo only.
        if mode == .video, astro.isOn { await handle(AstroIntent.setOn(false)) }
        cameraChanges += 1
        defer { cameraChanges -= 1 }
        enterCameraMode(mode)
        if mode == .photo { video.plan = nil }
        // The time left is worked out from the free space.
        if mode == .video { deviceStatus.refresh() }
        // The camera screen isn't started yet, or was stopped: the next start uses the mode.
        guard sessionStatus != .stopped else { return }
        if mode == .video { await askForMicrophoneIfNeeded() }
        await startSession()
    }

    /// Asks for the microphone the first time Video needs it: in the foreground, with Sound on
    /// (decision V20). Never asked in Photo.
    private func askForMicrophoneIfNeeded() async {
        guard video.isOn, isInForeground, let backend = video.backend else { return }
        video.microphoneAccess = await backend.microphoneAccess()
        guard !video.defersMicrophoneQuestion else { return }
        guard video.microphoneAccess == .notDetermined, video.settings.recordsSound, !video.settings.isTimeLapse else {
            return
        }
        guard !video.runsOverLockScreen else {
            video.microphoneAccess = .denied
            return
        }
        video.microphoneAccess = await backend.requestMicrophoneAccess()
    }

    /// Asks the microphone question an assistant's request left open
    /// (``VideoModel/defersMicrophoneQuestion``), once the person is back in the app.
    func askDeferredMicrophoneQuestion() async {
        guard video.defersMicrophoneQuestion else { return }
        video.defersMicrophoneQuestion = false
        await applyWaitingVideoChanges()
    }

    /// Applies an offer or settings that arrived while something was in the way, or just now: moves
    /// to a mode that is offered, and restarts the camera when it would record something else.
    ///
    /// Called when either changes and when a recording ends. A photo or series in progress is
    /// waited for, also one that began while the microphone access was read.
    func applyWaitingVideoChanges() async {
        // Nothing to apply in Photo while the offer allows it.
        guard video.isOn || !video.offer.allows(.photo) else { return }
        guard cameraModeChangeBlocker == nil else {
            waitToApplyVideoChanges()
            return
        }
        cameraChanges += 1
        defer { cameraChanges -= 1 }
        let mode = video.offer.mode(for: video.mode)
        if mode != video.mode {
            await setCameraMode(mode)
            return
        }
        guard video.isOn, sessionStatus != .stopped else { return }
        await askForMicrophoneIfNeeded()
        guard cameraModeChangeBlocker == nil else {
            waitToApplyVideoChanges()
            return
        }
        let request = selectedLens.flatMap(videoRequest)
        guard request != runningVideoRequest else {
            // The one video setting that reaches a running camera with its controls.
            await manual.setSmoothsFocus(smoothsFocusInMode)
            return
        }
        await startSession()
    }

    /// Starts the one wait for the camera to be free, unless it is already waiting.
    private func waitToApplyVideoChanges() {
        guard videoChangeWait == nil else { return }
        videoChangeWait = Task { @MainActor in
            _ = await ChangeWaiter.wait(timeoutSeconds: nil, sleep: self.drive.sleep) {
                self.cameraModeChangeBlocker == nil && self.isInForeground
            }
            self.videoChangeWait = nil
            await self.applyWaitingVideoChanges()
        }
    }

    /// Reads what the camera can record, once the camera may be used.
    func discoverVideo() async {
        // Also in an app without video, whose photos may go to a drive; and before the first plan, so a
        // remembered drive is there for it.
        await video.readDrives()
        guard video.options != nil, let backend = video.backend else { return }
        await readVideoCapabilities(from: backend)
        // Before the first plan: without the space, some devices record no ProRes.
        video.reservedStorage = await backend.reservedVideoStorage()
        // The mode was chosen before the camera was read (it is remembered between launches): a
        // device that can't record stays in Photo.
        enterCameraMode(video.isAvailable ? video.offer.mode(for: video.mode) : .photo)
        await askForMicrophoneIfNeeded()
    }

    /// The request the camera runs in Video for a lens, or `nil` when it can record nothing.
    ///
    /// - Parameter lens: The lens.
    /// - Returns: The request.
    func videoRequest(for lens: Lens) -> VideoRequest? {
        video.plan(for: lens).map { plan in
            VideoRequest(
                lens: lens, plan: plan, correctsDistortion: correctsDistortion,
                keepsLensCorrectionData: saveSettings.metadata.isOn(.lensCorrections),
                microphoneID: video.settings.microphoneID, microphoneDirection: video.settings.microphoneDirection,
                lookUse: videoStyle(for: plan) == nil ? .off : video.settings.alsoSavesUnmodified ? .besideUnmodified : .alone,
                photos: offersPhotoWhileRecording ? video.settings.photoWhileRecording : .off)
        }
    }

    /// Whether the camera is made ready for photos during a recording: the app offers them, and the
    /// camera isn't set to Video Only, which takes no photo (decision V29).
    var offersPhotoWhileRecording: Bool {
        video.offer.allows(.photo) && video.options?.offersPhotoWhileRecording != false
    }

    /// Whether autofocus moves the lens more slowly in the mode the camera is in: Photo and Video each
    /// have their own choice.
    var smoothsFocusInMode: Bool {
        video.isOn ? video.settings.smoothsFocus : smoothsPhotoFocus
    }

    /// Starts the camera for a lens in the mode it is in.
    ///
    /// - Parameter lens: The lens.
    /// - Throws: ``CaptureError/configurationFailed`` when the lens can't be configured, or can
    ///   record nothing.
    func startBackend(for lens: Lens) async throws(CaptureError) {
        runningVideoRequest = nil
        video.photoFormat = nil
        video.sound.cameraChanges(recordsSound: video.recordsSound)
        // Sent to the camera with the other controls, once it runs (``ManualControlsModel/sessionDidStart()``).
        manual.smoothsFocus = smoothsFocusInMode
        manual.setLimitsAutoShutter(!video.isOn)
        guard video.isOn else {
            try await backend.startSession(captureRequest(for: lens))
            return
        }
        guard let videoBackend = video.backend else { throw .configurationFailed }
        runningVideoRequest = try await startVideoSession(for: lens, on: videoBackend)
        video.photoFormat = await videoBackend.videoPhotoFormat()
        // The person may have changed it in iOS Settings. Not waited for, as above.
        Task { await readReservedStorage() }
        await applySoundControls()
    }

    /// Reads what each lens can record. A backend leaves out what its camera was since found not to
    /// write, so this is read again after every start of the camera in Video.
    ///
    /// - Parameter backend: The camera.
    private func readVideoCapabilities(from backend: any VideoCaptureBackend) async {
        let capabilities = await backend.videoCapabilities()
        if capabilities != video.capabilities { video.capabilities = capabilities }
    }

    /// Starts the camera in Video for a lens, with the nearest format the camera writes.
    ///
    /// Which ProRes codecs a camera writes is known only once it runs in a format for them (Apple,
    /// TN3104: the movie output's codecs depend on the camera's format). So a format is offered where
    /// the lens has the pixels for it, and when the camera refuses it, what the lens can record is
    /// read again and the next format the plan chooses is started instead
    /// (``VideoFormat/substitutes``). No format is tried twice, and nothing is tried again when the
    /// settings changed meanwhile: the start that waits for this one follows them. The format line
    /// then names the one in use, as for any format the lens doesn't have
    /// (``VideoPlan/replacesChosenFormat``).
    ///
    /// - Parameters:
    ///   - lens: The lens.
    ///   - backend: The camera.
    /// - Returns: The request the camera runs.
    /// - Throws: ``CaptureError/configurationFailed`` when the lens can record nothing, or the camera's
    ///   error when it refuses a format and no other is left to try.
    private func startVideoSession(
        for lens: Lens, on backend: any VideoCaptureBackend
    ) async throws(CaptureError) -> VideoRequest {
        guard var request = videoRequest(for: lens) else { throw .configurationFailed }
        var refused: Set<VideoFormat> = []
        let settings = video.settings
        while let refusal = await refusal(of: request, by: backend) {
            refused.insert(request.plan.format)
            guard video.settings == settings, let next = videoRequest(for: lens), !refused.contains(next.plan.format) else {
                throw refusal
            }
            follow(next.plan, insteadOf: request.plan, on: lens)
            request = next
        }
        return request
    }

    /// Asks the camera to run a request, and reads again what each lens can record.
    ///
    /// - Parameters:
    ///   - request: The request.
    ///   - backend: The camera.
    /// - Returns: The camera's error when it refuses the request, or `nil` when it runs it.
    private func refusal(of request: VideoRequest, by backend: any VideoCaptureBackend) async -> CaptureError? {
        var refusal: CaptureError?
        do throws(CaptureError) {
            try await backend.startVideoSession(request)
        } catch {
            refusal = error
        }
        await readVideoCapabilities(from: backend)
        return refusal
    }

    /// Makes the plan and the manual controls those of the format the camera is started with next,
    /// after it refused another: what the start set for the refused plan is set again for this one.
    ///
    /// - Parameters:
    ///   - plan: The plan the camera is started with next.
    ///   - refused: The plan the camera refused.
    ///   - lens: The lens.
    private func follow(_ plan: VideoPlan, insteadOf refused: VideoPlan, on lens: Lens) {
        video.plan = plan
        if video.settings.keepsShutterAngle { manual.keepShutterAngle(from: refused, to: plan) }
        manual.matchingShutter = plan.matchingShutter
        manual.lensWillStart(plan.lens(lens))
    }

    /// Adds a saved recording to ``sessionPhotos``, so Last Photo shows it (issue #22). Its preview
    /// is released at once when the app has left the foreground, as a photo's is.
    ///
    /// - Parameter recording: The recording with its contents; without them, as from a saver that
    ///   reads none, it is shown without a picture and without details.
    func keepInSession(_ recording: SavedRecording) {
        var contents = recording.contents
        if let details = contents?.details, details.sound != nil {
            var complete = details
            complete.microphone = video.recordedWith.microphone
            contents = RecordingContents(preview: contents?.preview, thumbnail: contents?.thumbnail, details: complete)
        }
        let video = SavedPhoto(video: recording.with(contents))
        sessionPhotos.add(
            video, lens: self.video.recordedWith.lens, takenAt: self.video.details?.startedAt ?? wallClock(),
            preview: isInForeground ? contents?.preview : nil,
            previewWasReleased: !isInForeground && contents?.preview != nil)
    }

    /// The longest a recording waits for the camera to have a change, in seconds. An assumption, to be
    /// confirmed on a device: on an iPhone 16 Pro Max a change took about 3 seconds.
    static let recordingChangeWaitSeconds = 10.0

    /// Starts a recording, if one can start now.
    ///
    /// While the camera is being set up for a change, the recording waits for it, and then has it. Another
    /// press meanwhile changes nothing. When the camera can't record after the change, or doesn't have it
    /// within ``recordingChangeWaitSeconds``, the state says that nothing was recorded.
    func startRecording() async {
        // A style chosen a moment ago: the camera has to be ready for the files it makes.
        followVideoLook()
        guard !video.waitsToStart else { return }
        let waits = cameraChanges > 0
        video.waitsToStart = waits
        let hasChanges =
            waits
            ? await ChangeWaiter.wait(timeoutSeconds: Self.recordingChangeWaitSeconds, sleep: drive.sleep) { self.cameraChanges == 0 }
            : true
        video.waitsToStart = false
        guard hasChanges, canStartRecording, let backend = video.backend, let plan = video.plan else {
            if waits, video.isOn, video.state.canStart { video.state = .failed(.startFailed, nil) }
            return
        }
        // No measurement is taken during a recording that holds one white balance, so the box closes.
        if plan.holdsWhiteBalance { manual.stopAimingWhiteBalance() }
        deviceStatus.refresh()
        video.requestedEnd = nil
        // Video's style doesn't depend on which photo formats are saved.
        video.saveSettings = saveSettings
        video.saveSettings.pictureStyle = videoStyle
        // Chosen here, with the style: neither changes while the files are made.
        let look = videoLook
        let startedAt = wallClock()
        let details = MovieMetadataPlan(
            settings: saveSettings.metadata, options: video.metadataOptions, codec: plan.format.codec, startedAt: startedAt,
            timeZone: .current, location: location?.location(isOn: saveSettings.metadata.isOn(.location)),
            playback: plan.isHighFrameRate ? video.settings.slowMotionPlayback : nil, logCurve: plan.format.logCurve)
        video.details = details
        video.setTimecode(at: startedAt)
        let sound = video.sound.status
        video.recordedWith = (
            runningVideoRequest?.lens,
            sound?.currentMicrophone.map { VideoDetails.MicrophoneUse(kind: $0.kind, inputGain: sound?.inputGain) }
        )
        // Before anything is waited for, so a second press doesn't start another.
        video.goodTake = nil
        video.state = .starting
        if video.settings.locksExposureAndWhiteBalance {
            await manual.holdForRecording { video.state == .starting }
            // The camera may have stopped meanwhile.
            guard video.state == .starting else { return }
        }
        do throws(RecordingError) {
            let files = try await video.newRecordingFiles(
                look?.keepsUnmodified == true ? 2 : 1, needsDrive: runningVideoRequest?.plan.option.storageNeed == .externalDrive)
            if files.isEmpty { try await checkReservedStorage(for: plan) }
            video.secondsLeftAtStart = estimatedRecordingSeconds
            try await backend.startRecording(
                metadata: details.items, to: files.first,
                readableWhileLocked: video.settings.finishesSavingWhileLocked || video.runsOverLockScreen,
                look: look.map {
                    RecordingLook(look: $0.look, keepsUnmodified: $0.keepsUnmodified, unmodifiedFile: files.count > 1 ? files[1] : nil)
                })
        } catch {
            let wasOnDevice = video.driveFiles.isEmpty
            if !wasOnDevice { await video.readDrives() }
            video.didFailToStart(error)
            // The device may have refused ProRes on its own storage, which is known only by trying. The
            // space is then reported as required, so the camera goes on in a format that records.
            if wasOnDevice, plan.format.codec != .hevc { await readReservedStorage() }
            return
        }
        video.didStart(at: now(), date: wallClock())
        // A stop that came while the camera was starting.
        if let end = video.requestedEnd { await video.requestStop(end) }
    }

    /// How a request to start a recording ended.
    enum RecordingStart: Equatable {
        /// It started.
        case started
        /// The camera couldn't start it. The state says why too.
        case failed(RecordingError)
        /// Its countdown was cancelled.
        case cancelled
        /// The camera wasn't ready to record, or was busy.
        case refused
    }

    /// Starts a recording for the watch or an assistant, after a countdown on the camera's
    /// self-timer when there is a delay.
    ///
    /// - Parameter seconds: The delay, in seconds; 0 starts at once.
    /// - Returns: How it ended.
    ///
    /// Side effects: may start the self-timer, then starts a recording.
    func startRecording(afterSeconds seconds: Int) async -> RecordingStart {
        guard canStartRecording, !drive.isBusy else { return .refused }
        guard await drive.countdown.run(seconds: seconds) else { return .cancelled }
        // The camera may have changed during the countdown. A change under way is waited for.
        guard canStartRecording || cameraChanges > 0 else { return .refused }
        await startRecording()
        if case .failed(let error, nil) = video.state { return .failed(error) }
        return .started
    }

    /// Handles the record button, and every other shutter, in Video: it cancels a countdown, whoever
    /// started it, stops the recording in progress, or starts one, after the self-timer when one is
    /// set (``VideoModel/startDelay``).
    func pressRecord() async {
        if drive.countdown.isRunning {
            drive.countdown.cancel()
        } else if video.state.isActive {
            await video.requestStop(.person)
        } else if let delay = video.startDelay {
            guard canStartRecording, !drive.isBusy else { return }
            // Checks again at zero: the camera may have changed during the countdown.
            drive.countdown.start(seconds: delay.seconds) { [weak self] in await self?.startRecording() }
        } else {
            await startRecording()
        }
    }
}
