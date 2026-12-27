import Foundation
import Testing

@_spi(NopeInternals) @testable import NopeCore

/// Video's requests from Siri and Shortcuts (issue #22).
@Suite(.timeLimit(.minutes(1)))
@MainActor
struct VideoShortcutTests {
    /// A camera in Video whose requests are served, on a clock the test moves.
    func makeModel(
        _ backend: any CaptureBackend = ScriptedVideoBackend(), mode: CameraMode = .video,
        saver: (any RecordingSaving)? = FakeRecordingSaver(), clock: FakeClock = FakeClock(),
        status: (any DeviceStatusReading)? = nil
    ) async -> CameraModel {
        let model = CameraModel(
            driveOptions: .test, timingOptions: .test, backend: backend, saver: CameraModelTests.saver(), clock: clock.clock,
            deviceStatusReader: status)
        model.video.options = VideoFixture.app
        model.video.saver = saver
        await model.send(.start)
        await model.send(.video(.setMode(mode)))
        return model
    }

    /// Submits a request to the camera screen.
    func run(
        _ request: ShortcutRequest, on model: CameraModel,
        sleep: @escaping @Sendable (Double) async throws -> Void = ShortcutTests.neverTimesOut
    ) async -> ShortcutOutcome {
        let inbox = ShortcutInbox(sleep: sleep)
        let server = Task { await model.serveShortcuts(from: inbox) }
        defer { server.cancel() }
        await waitUntil { inbox.isServed }
        return await inbox.submit(request)
    }

    // MARK: - Start Recording

    @Test func startsARecording() async {
        let backend = ScriptedVideoBackend()
        let model = await makeModel(backend)
        #expect(await run(.startRecording(delaySeconds: 0), on: model) == .recordingStarted)
        #expect(model.video.state.isActive)
        #expect(await run(.startRecording(delaySeconds: 0), on: model) == .alreadyRecording)
        #expect(await backend.recordingStarts == 1)
        model.video.state = .saving
        #expect(await run(.startRecording(delaySeconds: 0), on: model) == .videoStillSaving)
    }

    @Test func itNeverChangesTheMode() async {
        let model = await makeModel(mode: .photo)
        #expect(await run(.startRecording(delaySeconds: 0), on: model) == .cameraIsInPhoto)
        #expect(!model.video.isOn)
        await model.send(.video(.setOffer(.photoOnly)))
        #expect(await run(.startRecording(delaySeconds: 0), on: model) == .cameraIsPhotoOnly)
    }

    @Test func aDeviceThatCantRecordSaysSo() async {
        let model = await makeModel(ScriptedVideoBackend(recordable: .none))
        #expect(await run(.startRecording(delaySeconds: 0), on: model) == .videoUnavailable)
        #expect(await run(.setCameraMode(.video), on: model) == .videoUnavailable)
    }

    @Test(arguments: [RecordingError.storageFull, .driveNotConnected, .startFailed])
    func aRecordingThatDoesNotStartSaysWhy(error: RecordingError) async {
        let model = await makeModel(ScriptedVideoBackend(recordingError: error))
        #expect(await run(.startRecording(delaySeconds: 0), on: model) == .recordingNotStarted(error))
    }

    @Test func theCameraMustRunAndBeFree() async {
        let model = await makeModel()
        model.video.plan = nil
        #expect(await run(.startRecording(delaySeconds: 0), on: model) == .busy)
        model.sessionStatus = .pausedForHeat
        for request in [ShortcutRequest.startRecording(delaySeconds: 0), .setCameraMode(.photo)] {
            #expect(await run(request, on: model) == .cameraUnavailable(.notRunning))
        }
    }

    @Test func aDelayCountsDownFirst() async {
        let clock = FakeClock()
        let model = await makeModel(clock: clock)
        async let outcome = run(.startRecording(delaySeconds: 1), on: model)
        await waitUntil { clock.pendingSleeps > 0 }
        #expect(model.drive.countdown.isRunning && model.video.state == .idle)
        clock.advance(by: 1)
        #expect(await outcome == .recordingStarted)
    }

    @Test func theCameraCanChangeDuringTheDelay() async {
        let clock = FakeClock()
        let model = await makeModel(clock: clock)
        async let outcome = run(.startRecording(delaySeconds: 1), on: model)
        await waitUntil { clock.pendingSleeps > 0 }
        model.video.plan = nil
        clock.advance(by: 1)
        #expect(await outcome == .recordingNotStarted(.notRunning))
    }

    /// Siri doesn't wait for a long delay (issue #126).
    @Test func aLongDelayIsAnsweredAsTheTimerStarts() async {
        let clock = FakeClock()
        let model = await makeModel(clock: clock)
        #expect(await run(.startRecording(delaySeconds: 600), on: model) == .recordingTimerStarted(seconds: 60))
        await waitUntil { model.drive.countdown.isRunning }
        #expect(await run(.startRecording(delaySeconds: 0), on: model) == .busy)
        #expect(await run(.stopRecording, on: model) == .recordingCancelled)
        #expect(!model.drive.countdown.isRunning && model.video.state == .idle)
    }

    @Test func theShutterCancelsTheDelay() async {
        let model = await makeModel()
        async let outcome = run(.startRecording(delaySeconds: 3), on: model)
        await waitUntil { model.drive.countdown.isRunning }
        await model.send(.capture)
        #expect(await outcome == .recordingCancelled)
        #expect(model.video.state == .idle)
    }

    // MARK: - The record button's own timer

    @Test func theRecordButtonWaitsForItsTimer() async {
        let clock = FakeClock()
        let model = await makeModel(clock: clock)
        #expect(model.video.startDelay == nil)
        await model.send(.video(.setStartDelay(.threeSeconds)))
        await model.send(.capture)
        #expect(model.drive.countdown.remainingSeconds == 3 && model.video.state == .idle)
        await model.send(.video(.setStartDelay(nil)))
        #expect(model.video.startDelay == .threeSeconds, "it can't change during the countdown")
        for _ in 0..<3 {
            await waitUntil { clock.pendingSleeps > 0 }
            clock.advance(by: 1)
        }
        await waitUntil { model.video.state.isActive }
        #expect(model.video.state.isActive)
        await model.send(.video(.setStartDelay(nil)))
        #expect(model.video.startDelay == .threeSeconds, "it can't change while recording")
        // The next press stops at once.
        await model.send(.capture)
        #expect(!model.drive.countdown.isRunning)
    }

    @Test func aSecondPressCancelsTheRecordButtonsTimer() async {
        let model = await makeModel()
        await model.send(.video(.setStartDelay(.tenSeconds)))
        await model.send(.capture)
        #expect(model.drive.countdown.remainingSeconds == 10)
        await model.send(.capture)
        #expect(!model.drive.countdown.isRunning && model.video.state == .idle)
        #expect(model.drive.countdown.lastEnd == .canceled)
        await model.send(.video(.setStartDelay(nil)))
        await model.send(.capture)
        #expect(model.video.state.isActive, "without a timer it records at once")
    }

    @Test func theTimerDoesNotStartWhenNothingCanBeRecorded() async {
        let model = await makeModel()
        await model.send(.video(.setStartDelay(.threeSeconds)))
        model.video.plan = nil
        await model.send(.capture)
        #expect(!model.drive.countdown.isRunning)
    }

    // MARK: - The battery

    /// The app warns and leaves the stop to the person (decision V37).
    @Test func aLowBatteryIsSaidOnlyWhileRecording() async {
        let reader = FakeStatusReader(bytes: nil, battery: BatteryReading(level: 0.1, isCharging: false, isLowPowerMode: false))
        let model = await makeModel(status: reader)
        model.deviceStatus.refresh()
        #expect(!model.isBatteryLowWhileRecording, "nothing is recorded")
        await model.send(.video(.startRecording))
        #expect(model.isBatteryLowWhileRecording)
        #expect(model.video.state.isActive, "the recording goes on")
        reader.batteryReading = BatteryReading(level: 0.1, isCharging: true, isLowPowerMode: false)
        model.deviceStatus.refresh()
        #expect(!model.isBatteryLowWhileRecording, "it charges")
        reader.batteryReading = BatteryReading(level: 0.11, isCharging: false, isLowPowerMode: false)
        model.deviceStatus.refresh()
        #expect(!model.isBatteryLowWhileRecording)
    }

    @Test func aBusyCameraRefusesTheSharedStart() async {
        let model = await makeModel(mode: .photo)
        #expect(await model.startRecording(afterSeconds: 0) == .refused)
    }

    // MARK: - Stop Recording

    @Test func stopsAndWaitsForTheSave() async {
        let backend = ScriptedVideoBackend()
        let model = await makeModel(backend)
        let events = Task { await model.observeEvents() }
        defer { events.cancel() }
        await model.send(.video(.startRecording))
        async let outcome = run(.stopRecording, on: model)
        await waitUntil { model.video.state == .stopping }
        backend.emit(.recordingFinished(VideoModelTests.movie()))
        #expect(await outcome == .videoSaved(.off, lacksMicrophone: false))
        #expect(await run(.stopRecording, on: model) == .noRecording)
    }

    @Test func aVideoThatMissesFramesSaysSo() async {
        let backend = ScriptedVideoBackend()
        let model = await makeModel(backend)
        let events = Task { await model.observeEvents() }
        defer { events.cancel() }
        await model.send(.video(.startRecording))
        async let outcome = run(.stopRecording, on: model)
        await waitUntil { model.video.state == .stopping }
        let movie = RecordedMovie(url: URL(fileURLWithPath: "/dev/null"), duration: 4, byteCount: 1, missedFrames: 2)
        backend.emit(.recordingFinished(movie))
        #expect(await outcome == .videoSaved(.off, lacksMicrophone: false, missesFrames: true))
    }

    @Test func aVideoWithoutTheMicrophoneSaysSo() async {
        let backend = ScriptedVideoBackend(microphone: .denied)
        let model = await makeModel(backend)
        let events = Task { await model.observeEvents() }
        defer { events.cancel() }
        await model.send(.video(.startRecording))
        async let outcome = run(.stopRecording, on: model)
        await waitUntil { model.video.state == .stopping }
        backend.emit(.recordingFinished(VideoModelTests.movie()))
        #expect(await outcome == .videoSaved(.off, lacksMicrophone: true))
    }

    @Test func aVideoThatIsntSavedSaysSo() async {
        let backend = ScriptedVideoBackend()
        let model = await makeModel(backend, saver: FakeRecordingSaver(error: .photosAccessDenied))
        let events = Task { await model.observeEvents() }
        defer { events.cancel() }
        await model.send(.video(.startRecording))
        async let outcome = run(.stopRecording, on: model)
        await waitUntil { model.video.state == .stopping }
        backend.emit(.recordingFinished(VideoModelTests.movie()))
        #expect(await outcome == .videoNotSaved(.photosAccessDenied))
    }

    @Test func aLongSaveIsAnsweredBeforeItEnds() async {
        let model = await makeModel()
        await model.send(.video(.startRecording))
        #expect(await run(.stopRecording, on: model, sleep: { _ in }) == .videoStillSaving)
        #expect(model.video.state == .stopping, "the recording still finishes")
    }

    @Test func thereIsNothingToStop() async {
        #expect(await run(.stopRecording, on: await makeModel()) == .noRecording)
        #expect(await run(.stopRecording, on: await makeModel(mode: .photo)) == .noRecording)
        #expect(await ShortcutInbox().submit(.stopRecording) == .noRecording, "no camera screen is open")
        #expect(ShortcutRequest.stopRecording.isInstant)
        #expect(!ShortcutRequest.startRecording(delaySeconds: 0).isInstant && !ShortcutRequest.setCameraMode(.video).isInstant)
    }

    // MARK: - Set Camera Mode

    @Test func changesTheMode() async {
        let model = await makeModel(mode: .photo)
        #expect(await run(.setCameraMode(.video), on: model) == .cameraModeSet(.video))
        #expect(model.video.isOn && model.canStartRecording)
        #expect(await run(.setCameraMode(.video), on: model) == .cameraModeSet(.video))
        #expect(await run(.setCameraMode(.photo), on: model) == .cameraModeSet(.photo))
        #expect(model.canCapture)
    }

    @Test func aModeThatIsntOfferedSaysWhere() async {
        let model = await makeModel(mode: .photo)
        await model.send(.video(.setOffer(.photoOnly)))
        #expect(await run(.setCameraMode(.video), on: model) == .cameraIsPhotoOnly)
        await model.send(.video(.setOffer(.videoOnly)))
        #expect(await run(.setCameraMode(.photo), on: model) == .cameraIsVideoOnly)
    }

    @Test func theModeStaysWhileTheCameraIsBusy() async {
        let model = await makeModel()
        await model.send(.video(.startRecording))
        #expect(await run(.setCameraMode(.photo), on: model) == .cameraModeLockedByRecording)
        model.video.state = .idle
        model.drive.countdown.start(seconds: 5) {}
        #expect(await run(.setCameraMode(.photo), on: model) == .busy)
        #expect(model.video.isOn)
    }

    /// A camera that doesn't start in the new mode is reported.
    @Test func aCameraThatStopsAfterTheChangeSaysSo() async {
        let backend = FailingVideoBackend()
        let model = await makeModel(backend, mode: .photo)
        #expect(await run(.setCameraMode(.video), on: model) == .cameraUnavailable(.notRunning))
    }

    // MARK: - The microphone

    @Test func aRequestNeverAsksForTheMicrophone() async {
        let backend = ScriptedVideoBackend(microphone: .notDetermined)
        let model = await makeModel(backend, mode: .photo)
        #expect(await run(.setCameraMode(.video), on: model) == .cameraModeSet(.video))
        // The interface stores the mode and sends it back.
        await model.send(.video(.setMode(.video)))
        #expect(await backend.microphoneRequests == 0)
        #expect(!model.video.recordsSound)
        // Back in the app, the question is asked once, and the camera then records sound.
        await model.send(.setInForeground(false))
        await model.send(.setInForeground(true))
        #expect(await backend.microphoneRequests == 1)
        #expect(model.video.recordsSound)
        await model.send(.setInForeground(true))
        #expect(await backend.microphoneRequests == 1)
    }

    @Test func thePersonsOwnChangeAsks() async {
        let backend = ScriptedVideoBackend(microphone: .notDetermined)
        let model = await makeModel(backend, mode: .photo)
        #expect(await run(.setSound(isOn: true), on: model) == .soundSet(isOn: true))
        await model.send(.video(.setSettings(VideoSettings())))
        #expect(await backend.microphoneRequests == 0)
        await model.send(.video(.setMode(.video)))
        #expect(await backend.microphoneRequests == 1)
        #expect(await ShortcutInbox().submit(.setSound(isOn: false)) == .soundSet(isOn: false))
    }

    // MARK: - Photos while in Video

    @Test func photosAreRefusedInVideo() async {
        let model = await makeModel()
        let requests: [ShortcutRequest] = [
            .takePhoto(PhotoShortcut()), .takeBracket(BracketShortcut(frameCount: 3, step: 1)),
            .startInterval(IntervalShortcut(intervalSeconds: 5, count: 3, durationSeconds: nil)),
        ]
        for request in requests { #expect(await run(request, on: model) == .cameraIsInVideo) }
        await model.send(.video(.setOffer(.videoOnly)))
        for request in requests { #expect(await run(request, on: model) == .cameraIsVideoOnly) }
    }

    // MARK: - Settings

    @Test func switchesAreStored() {
        let store = InMemorySettingsStore()
        let settings = NopeSettings(store: store, configuration: .test)
        for videoSwitch in VideoSwitch.allCases {
            for isOn in [false, true] {
                settings.setVideoSwitch(videoSwitch, isOn: isOn)
                #expect(NopeSettings(store: store, configuration: .test).video[keyPath: videoSwitch.keyPath] == isOn)
            }
        }
        settings.setRecordsSound(false)
        #expect(!NopeSettings(store: store, configuration: .test).video.recordsSound)
    }
}

/// A camera that takes photos and whose video session doesn't start.
actor FailingVideoBackend: VideoCaptureBackend {
    nonisolated let capturePreference = CapturePreference.bayerRAWWhereAvailable
    nonisolated let events = AsyncStream<CaptureEvent> { _ in }
    nonisolated let previewSource: (any CameraPreviewSource)? = nil

    func currentPermission() async -> CameraPermission { .authorized }
    func requestPermission() async -> CameraPermission { .authorized }
    func deviceCapabilities() async -> DeviceCapabilities {
        DeviceCapabilities(lenses: [Lens(id: "wide", kind: .wide, bayerRAWFormat: "bgg4")])
    }
    func startSession(_ request: CaptureRequest) async throws(CaptureError) {}
    func stopSession() async {}
    func capturePhoto(_ request: CaptureRequest) async throws(CaptureError) -> CapturedPhoto { throw .captureFailed }
    func videoCapabilities() async -> VideoCapabilities { VideoFixture.capabilities }
    func microphoneAccess() async -> MicrophoneAccess { .allowed }
    func requestMicrophoneAccess() async -> MicrophoneAccess { .allowed }
    func startVideoSession(_ request: VideoRequest) async throws(CaptureError) { throw .configurationFailed }
    func startRecording(
        metadata: [MovieMetadataItem], to file: URL?, readableWhileLocked: Bool, look: RecordingLook?
    ) async throws(RecordingError) {}
    func stopRecording() async {}
}
