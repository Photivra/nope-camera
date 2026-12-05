import Foundation
import Testing

@testable import NopeCore

/// A manual backend that logs, in order, each change of the camera's controls and each photo, so
/// a test can see that a light press's lock is set before the photo and ends only after it. A photo
/// can be held until the test lets it go, or fail.
actor HalfPressBackend: ManualCaptureBackend {
    /// One thing the camera was asked to do.
    enum Entry: Equatable {
        /// The controls were applied.
        case apply(DeviceControls)
        /// A photo was taken.
        case capture
    }

    nonisolated let inner: ScriptedManualBackend
    nonisolated var events: AsyncStream<CaptureEvent> { inner.events }
    nonisolated var exposureReadings: AsyncStream<ExposureReading> { inner.exposureReadings }
    nonisolated var previewSource: (any CameraPreviewSource)? { nil }

    private(set) var log: [Entry] = []
    private var captureErrors: [CaptureError?]
    private var heldCapture: CheckedContinuation<Void, Never>?
    private var holdsCaptures = false

    init(lenses: [Lens], captureErrors: [CaptureError?] = []) {
        inner = ScriptedManualBackend(lenses: lenses)
        self.captureErrors = captureErrors
    }

    /// The controls applied, in order.
    var applied: [DeviceControls] {
        log.compactMap { if case .apply(let controls) = $0 { controls } else { nil } }
    }

    /// Holds each photo until ``releaseCapture()``.
    func holdCaptures() {
        holdsCaptures = true
    }

    /// Whether a photo is held.
    var isHoldingCapture: Bool { heldCapture != nil }

    /// Lets the held photo go, and stops holding.
    func releaseCapture() {
        holdsCaptures = false
        heldCapture?.resume()
        heldCapture = nil
    }

    func currentPermission() async -> CameraPermission { .authorized }
    func requestPermission() async -> CameraPermission { .authorized }
    func deviceCapabilities() async -> DeviceCapabilities { await inner.deviceCapabilities() }
    func startSession(_ request: CaptureRequest) async throws(CaptureError) {}
    func stopSession() async {}

    func capturePhoto(_ request: CaptureRequest) async throws(CaptureError) -> CapturedPhoto {
        if holdsCaptures { await withCheckedContinuation { heldCapture = $0 } }
        log.append(.capture)
        if let error = captureErrors.isEmpty ? nil : captureErrors.removeFirst() { throw error }
        return ScriptedManualBackend.photo(for: request, exposureDuration: 0.01, iso: 100)
    }

    func applyControls(_ controls: DeviceControls) async throws(CaptureError) {
        log.append(.apply(controls))
    }

    func setExposureReadingsEnabled(_ enabled: Bool) async {}

    func captureBracket(_ request: CaptureRequest, frames: [BracketFrame]) async throws(CaptureError) -> [CapturedPhoto] {
        log.append(.capture)
        return frames.map { ScriptedManualBackend.photo(for: request, exposureDuration: $0.exposureDuration, iso: $0.iso) }
    }
}

/// Half-Press (issue #130; docs/plans/1.1.0.md, 3.8; docs/design/release-1.1.md, section 3A): the
/// setting, its rule, and the lock a light press of the Camera Control sets through
/// `CameraModel`, against a backend that logs what the camera was asked to do.
@MainActor
struct HalfPressTests {
    typealias Fixtures = AutoFixtures

    /// Full auto with the lens's controls automatic: what the camera has before a light press.
    static let automatic = DeviceControls(settings: .automatic, lens: Fixtures.wide)

    /// Focus and exposure locked where they are.
    static let bothLocked = DeviceControls(exposure: .locked, focus: .locked, whiteBalance: .automatic, metering: .center)

    /// A started camera in full auto, with the choice set as the app sets it.
    func makeModel(
        lenses: [Lens] = [Fixtures.wide], choice: HalfPress = .focusAndExposure, captureErrors: [CaptureError?] = [],
        sleep: @escaping @Sendable (Double) async throws -> Void = { _ in }
    ) async -> (CameraModel, HalfPressBackend) {
        let backend = HalfPressBackend(lenses: lenses, captureErrors: captureErrors)
        let model = CameraModel(backend: backend, saver: CameraModelTests.saver(), sleep: sleep)
        model.halfPress.choice = choice
        model.halfPress.deviceHasCameraControl = true
        await model.send(.start)
        return (model, backend)
    }

    /// Waits until every change of the camera's controls the light press asked for is applied.
    func controlsApplied(_ model: CameraModel) async {
        await model.halfPress.controlsTask?.value
    }

    /// A full press and its release of a hardware button, as the system sends them, and the work
    /// they started, then the lock's own wait for that work.
    func fullPress(_ model: CameraModel) async {
        let down = model.shutter(.pressed, from: .hardware)
        let up = model.shutter(.released, from: .hardware)
        await down?.value
        await up?.value
        await model.halfPress.commitTask?.value
        await controlsApplied(model)
    }

    // MARK: - Values and the rule

    @Test func theChoicesAndTheirStoredValues() {
        #expect(HalfPress.allCases == [.off, .focusAndExposure, .focus])
        #expect(HalfPress.allCases.map(\.rawValue) == ["off", "focusAndExposure", "focus"])
        #expect(HalfPress.standard == .focusAndExposure)
        #expect(HalfPressLock.focusAndExposure.locksFocus && HalfPressLock.focusAndExposure.locksExposure)
        #expect(HalfPressLock.focus.locksFocus && !HalfPressLock.focus.locksExposure)
        #expect(!HalfPressLock.exposure.locksFocus && HalfPressLock.exposure.locksExposure)
    }

    @Test(arguments: [
        (HalfPress.off, true, true, HalfPressLock?.none),
        (.focus, true, true, .focus), (.focus, false, true, nil), (.focus, true, false, .focus),
        (.focusAndExposure, true, true, .focusAndExposure), (.focusAndExposure, true, false, .focus),
        (.focusAndExposure, false, true, .exposure), (.focusAndExposure, false, false, nil),
    ])
    func theRuleLocksWhatTheChoiceNamesAndTheLensCanLock(
        choice: HalfPress, focusLock: Bool, exposureLock: Bool, expected: HalfPressLock?
    ) {
        #expect(
            HalfPressRule.lock(for: choice, supportsFocusLock: focusLock, supportsExposureLock: exposureLock, isBlocked: false)
                == expected)
        #expect(
            HalfPressRule.lock(for: choice, supportsFocusLock: focusLock, supportsExposureLock: exposureLock, isBlocked: true)
                == nil, "something that blocks the light press wins")
    }

    @Test func theLockedControlsKeepEverythingElse() {
        let point = FramePoint(x: 0.2, y: 0.7)
        let tapped = DeviceControls(
            exposure: .automatic(compensation: 0.7), focus: .automatic, whiteBalance: .automatic, metering: .spot,
            pointOfInterest: .init(point: point, focuses: true, exposes: true, locks: false), nearFocusLimit: true,
            longestAutoExposure: 0.05, followsFaces: false)
        // Both locked: the tapped point aims nothing that is still automatic.
        #expect(
            HalfPressRule.controls(.focusAndExposure, over: tapped)
                == DeviceControls(
                    exposure: .locked, focus: .locked, whiteBalance: .automatic, metering: .spot, nearFocusLimit: true,
                    longestAutoExposure: 0.05, followsFaces: false))
        // Focus alone: exposure keeps adjusting at the tapped point.
        #expect(
            HalfPressRule.controls(.focus, over: tapped)
                == DeviceControls(
                    exposure: .automatic(compensation: 0.7), focus: .locked, whiteBalance: .automatic, metering: .spot,
                    pointOfInterest: .init(point: point, focuses: false, exposes: true, locks: false), nearFocusLimit: true,
                    longestAutoExposure: 0.05, followsFaces: false))
        // Exposure alone: focus keeps following the point.
        #expect(
            HalfPressRule.controls(.exposure, over: tapped).pointOfInterest
                == .init(point: point, focuses: true, exposes: false, locks: false))
        // Nothing automatic to lock: kept as it is.
        let fixed = DeviceControls(
            exposure: .custom(iso: .value(100), duration: .auto, aperture: .current, compensation: 0),
            focus: .lensPosition(0.4), whiteBalance: .automatic, metering: .center)
        #expect(HalfPressRule.controls(.focusAndExposure, over: fixed) == fixed)
        #expect(HalfPressRule.controls(.focusAndExposure, over: Self.automatic) == Self.bothLocked)
    }

    // MARK: - The setting

    @Test func aFreshInstallAndTheSettingsOf100HaveFocusAndExposure() {
        #expect(NopeSettings(defaults: ScratchDefaults().defaults).halfPress == .focusAndExposure)
        // 1.0.0 stored its settings without this key: people who update get the default too
        // (decision 83).
        let scratch = ScratchDefaults()
        let old = NopeSettings(defaults: scratch.defaults)
        old.setFollowsFaces(true)
        old.setShutterSound(true)
        #expect(scratch.defaults.object(forKey: NopeSettings.Key.halfPress) == nil)
        let updated = NopeSettings(defaults: scratch.defaults)
        #expect(updated.halfPress == .focusAndExposure)
        #expect(updated.followsFaces)
    }

    @Test func aStoredChoiceIsKeptAndAnUnknownOneIsTheDefault() {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        for choice in HalfPress.allCases {
            settings.setHalfPress(choice)
            #expect(settings.halfPress == choice)
            #expect(scratch.defaults.string(forKey: "NopeSettings.halfPress") == choice.rawValue)
            #expect(NopeSettings(defaults: scratch.defaults).halfPress == choice)
        }
        scratch.defaults.set("fullPress", forKey: NopeSettings.Key.halfPress)
        #expect(NopeSettings(defaults: scratch.defaults).halfPress == .focusAndExposure)
    }

    @Test func aChangeFromAnotherProcessIsReloaded() {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        NopeSettings(defaults: scratch.defaults).setHalfPress(.focus)
        #expect(settings.reload())
        #expect(settings.halfPress == .focus)
        #expect(!settings.reload())
    }

    @Test func theKeyIsCopiedToTheLockScreenCameraAndLeftOutOfPresets() throws {
        #expect(SharedSettingsStore.isSettingsKey(NopeSettings.Key.halfPress))
        #expect(NopeSettings.Key.presetExcludedKeys.contains(NopeSettings.Key.halfPress))
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        settings.setHalfPress(.off)
        let preset = try #require(
            PropertyListSerialization.propertyList(from: settings.makePresetSnapshot().values, format: nil) as? [String: Any])
        #expect(preset[NopeSettings.Key.halfPress] == nil)
        // The snapshot round trip: the Lock Screen camera gets the choice.
        let lockScreen = NopeSettings(defaults: ScratchDefaults().defaults)
        #expect(lockScreen.apply(try settings.makeSnapshot()))
        #expect(lockScreen.halfPress == .off)
        // Without a copy (or one from 1.0.0) it has the default.
        #expect(lockScreen.apply(SettingsPreset.factorySettings))
        #expect(lockScreen.halfPress == .focusAndExposure)
    }

    @Test(arguments: [false, true])
    func applyingASavedPresetNeverChangesIt(keepsPrivacySettings: Bool) async throws {
        for (savedWith, current) in [(HalfPress.off, HalfPress.focus), (.focus, .off), (.focusAndExposure, .off)] {
            let settings = NopeSettings(defaults: ScratchDefaults().defaults)
            let presets = SettingsPresets(settings: settings)
            settings.setHalfPress(savedWith)
            let preset = try presets.saveCurrent(named: "Street", camera: nil)
            settings.setHalfPress(current)
            settings.setFollowsFaces(true)
            let result = await presets.apply(
                .saved(preset.id), camera: nil, location: nil, keepsPrivacySettings: keepsPrivacySettings)
            #expect(result.isApplied)
            #expect(!settings.followsFaces, "the rest of the preset applies")
            #expect(settings.halfPress == current)
        }
    }

    @Test func aPresetThatHoldsTheKeyStillDoesntChangeIt() async throws {
        let preset = try ShutterSoundTests.preset(with: [NopeSettings.Key.halfPress: HalfPress.focus.rawValue])
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        settings.setHalfPress(.off)
        let presets = try ShutterSoundTests.storing([preset], for: settings)
        #expect(await presets.apply(.saved(preset.id), camera: nil, location: nil).isApplied)
        #expect(settings.followsFaces, "the preset applies")
        #expect(settings.halfPress == .off)
    }

    @Test func factoryDefaultsSetsFocusAndExposureAndUndoBringsTheChoiceBack() async {
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        settings.setHalfPress(.off)
        let presets = SettingsPresets(settings: settings)
        #expect(await presets.apply(.factoryDefaults, camera: nil, location: nil).isApplied)
        #expect(settings.halfPress == .focusAndExposure)
        #expect(await presets.undo(camera: nil, location: nil))
        #expect(settings.halfPress == .off)
    }

    @Test func restoringWithoutAValueKeepsThePresets() {
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        settings.setHalfPress(.focus)
        settings.restore(metadata: nil, assistant: nil, shutterSound: nil)
        #expect(settings.halfPress == .focus)
        settings.restore(metadata: nil, assistant: nil, shutterSound: nil, halfPress: .off)
        #expect(settings.halfPress == .off)
    }

    // MARK: - The lock on the camera

    @Test func theModelStartsOffWithoutACameraControl() {
        let model = HalfPressModel()
        #expect(model.choice == .off)
        #expect(!model.deviceHasCameraControl)
        #expect(model.lock == nil)
        #expect(!model.lastLockTookPhoto)
    }

    @Test func withOffALightPressDoesNothing() async {
        let (model, backend) = await makeModel(choice: .off)
        let before = await backend.log
        model.lightPress(.pressed)
        await controlsApplied(model)
        #expect(model.halfPress.lock == nil)
        model.lightPress(.released)
        await fullPress(model)
        #expect(await backend.log == before + [.capture], "the buttons work as in 1.0.0")
    }

    @Test func focusAndExposureLocksBothUntilLetGo() async {
        let (model, backend) = await makeModel()
        let actions = model.activityCount
        model.lightPress(.pressed)
        await controlsApplied(model)
        #expect(model.halfPress.lock == .focusAndExposure)
        #expect(model.activityCount == actions + 1, "a light press is the person's action")
        #expect(await backend.applied.last == Self.bothLocked)
        #expect(model.manual.settings == .automatic, "no setting changes")
        model.lightPress(.released)
        await controlsApplied(model)
        #expect(model.halfPress.lock == nil)
        #expect(!model.halfPress.lastLockTookPhoto)
        #expect(await backend.applied.last == Self.automatic)
        #expect(await !backend.log.contains(.capture))
    }

    @Test func focusLocksFocusAloneAndKeepsATappedPointForExposure() async {
        let (model, backend) = await makeModel(choice: .focus)
        let point = FramePoint(x: 0.3, y: 0.6)
        await model.send(.auto(.focusAndExpose(at: point)))
        model.lightPress(.pressed)
        await controlsApplied(model)
        #expect(model.halfPress.lock == .focus)
        let locked = await backend.applied.last
        #expect(locked?.focus == .locked)
        #expect(locked?.exposure == .automatic(compensation: 0))
        #expect(locked?.pointOfInterest == .init(point: point, focuses: false, exposes: true, locks: false))
        model.lightPress(.cancelled)
        await controlsApplied(model)
        #expect(model.halfPress.lock == nil)
        #expect(await backend.applied.last?.pointOfInterest == .init(point: point, focuses: true, exposes: true, locks: false))
    }

    @Test func aFullPressTakesThePhotoWithTheLockAndUnlocksAfterIt() async throws {
        let (model, backend) = await makeModel()
        model.lightPress(.pressed)
        await controlsApplied(model)
        await fullPress(model)
        #expect(model.halfPress.lock == nil)
        #expect(model.halfPress.lastLockTookPhoto)
        let log = await backend.log
        let lockAt = try #require(log.lastIndex(of: .apply(Self.bothLocked)) as Int?)
        let captureAt = try #require(log.firstIndex(of: .capture) as Int?)
        let unlockAt = try #require(log.lastIndex(of: .apply(Self.automatic)) as Int?)
        #expect(lockAt < captureAt && captureAt < unlockAt, "\(log)")
        // Letting go after the photo changes nothing more.
        model.lightPress(.released)
        await controlsApplied(model)
        #expect(await backend.log == log)
    }

    @Test func theLockHoldsUntilThePhotosExposureHasStarted() async {
        let (model, backend) = await makeModel()
        await backend.holdCaptures()
        model.lightPress(.pressed)
        await controlsApplied(model)
        _ = model.shutter(.pressed, from: .hardware)
        let work = model.shutter(.released, from: .hardware)
        model.lightPress(.released)
        await waitUntil { model.captureStatus == .capturing }
        for _ in 0..<1_000 where await !backend.isHoldingCapture { await Task.yield() }
        #expect(model.halfPress.lock == .focusAndExposure, "letting go during the exposure doesn't unlock")
        await backend.releaseCapture()
        await work?.value
        await controlsApplied(model)
        #expect(model.halfPress.lock == nil)
        #expect(model.halfPress.lastLockTookPhoto)
    }

    @Test func aFullPressWhosePhotoFailsStillUnlocks() async {
        let (model, backend) = await makeModel(captureErrors: [.captureFailed])
        model.lightPress(.pressed)
        await controlsApplied(model)
        await fullPress(model)
        #expect(model.captureStatus == .failed(.captureFailed))
        #expect(model.halfPress.lock == nil)
        #expect(!model.halfPress.lastLockTookPhoto)
        #expect(await backend.applied.last == Self.automatic)
    }

    @Test func aLockOnTheScreenOrManualControlsWin() async {
        let (model, backend) = await makeModel()
        await model.send(.auto(.lockFocusAndExposure(at: nil)))
        let before = await backend.log
        model.lightPress(.pressed)
        await controlsApplied(model)
        #expect(model.halfPress.lock == nil)
        model.lightPress(.released)
        #expect(await backend.log == before)

        let (manual, manualBackend) = await makeModel()
        await manual.send(.manual(.setEnabled(true)))
        await manual.send(.manual(.setExposureLock(true)))
        let manualBefore = await manualBackend.log
        manual.lightPress(.pressed)
        await controlsApplied(manual)
        #expect(manual.halfPress.lock == nil)
        #expect(await manualBackend.log == manualBefore)
    }

    @Test func aLensWithFixedFocusLocksExposureAloneOrNothing() async {
        let (model, backend) = await makeModel(lenses: [Fixtures.fixedFocus])
        model.lightPress(.pressed)
        await controlsApplied(model)
        #expect(model.halfPress.lock == .exposure)
        #expect(await backend.applied.last?.exposure == .locked)
        #expect(await backend.applied.last?.focus == .automatic)
        model.lightPress(.released)
        await controlsApplied(model)

        let (focusOnly, focusBackend) = await makeModel(lenses: [Fixtures.fixedFocus], choice: .focus)
        let before = await focusBackend.log
        focusOnly.lightPress(.pressed)
        #expect(focusOnly.halfPress.lock == nil)
        #expect(await focusBackend.log == before)
    }

    @Test func aLensWithoutManualControlsLocksNothing() async {
        let (model, _) = await makeModel(lenses: [ManualFixtures.bare])
        model.lightPress(.pressed)
        #expect(model.halfPress.lock == nil)
    }

    @Test func aLightPressWhileTheCameraCantTakeAPhotoDoesNothing() async {
        // Not started yet.
        let backend = HalfPressBackend(lenses: [Fixtures.wide])
        let stopped = CameraModel(backend: backend, saver: CameraModelTests.saver())
        stopped.halfPress.choice = .focusAndExposure
        stopped.lightPress(.pressed)
        #expect(stopped.halfPress.lock == nil)
        // The viewer open.
        let (model, _) = await makeModel()
        await model.send(.setViewerOpen(true))
        model.lightPress(.pressed)
        #expect(model.halfPress.lock == nil)
        model.lightPress(.released)
        await model.send(.setViewerOpen(false))
        model.lightPress(.pressed)
        #expect(model.halfPress.lock == .focusAndExposure)
    }

    @Test func aLightPressDuringACountdownDoesNothing() async {
        let ticker = Ticker()
        let (model, _) = await makeModel(sleep: { _ in await ticker.sleep() })
        await model.send(.drive(.startTimer(seconds: 3)))
        model.lightPress(.pressed)
        #expect(model.halfPress.lock == nil)
        await model.send(.drive(.cancelTimer))
    }

    @Test func aSecondLightPressWhileLockedIsIgnored() async {
        let (model, backend) = await makeModel()
        model.lightPress(.pressed)
        await controlsApplied(model)
        let log = await backend.log
        model.lightPress(.pressed)
        await controlsApplied(model)
        #expect(await backend.log == log)
        model.lightPress(.released)
        await controlsApplied(model)
        #expect(model.halfPress.lock == nil)
        // A release with no light press held does nothing.
        model.lightPress(.released)
        #expect(model.halfPress.lock == nil)
    }

    @Test func inTimerTheLockHoldsUntilTheFirstPhotoAndCancelingUnlocks() async {
        let ticker = Ticker()
        let (model, backend) = await makeModel(sleep: { _ in await ticker.sleep() })
        await model.send(.drive(.setMode(.timer(.threeSeconds))))
        model.lightPress(.pressed)
        await controlsApplied(model)
        let down = model.shutter(.pressed, from: .hardware)
        let up = model.shutter(.released, from: .hardware)
        await down?.value
        await up?.value
        model.lightPress(.released)
        #expect(model.drive.countdown.isRunning)
        #expect(model.halfPress.lock == .focusAndExposure, "letting go doesn't unlock before the photo (decision 72)")
        for _ in 0..<3 { await tick(ticker) }
        await waitUntil { model.halfPress.lock == nil }
        await model.halfPress.commitTask?.value
        await controlsApplied(model)
        #expect(model.halfPress.lastLockTookPhoto)
        let log = await backend.log
        #expect(log.firstIndex(of: .capture)! < log.lastIndex(of: .apply(Self.automatic))!)

        // Canceling the countdown unlocks.
        model.lightPress(.pressed)
        await controlsApplied(model)
        let press = model.shutter(.pressed, from: .hardware)
        let release = model.shutter(.released, from: .hardware)
        await press?.value
        await release?.value
        model.lightPress(.released)
        #expect(model.halfPress.lock == .focusAndExposure)
        await model.send(.drive(.cancelTimer))
        await model.halfPress.commitTask?.value
        await controlsApplied(model)
        #expect(model.halfPress.lock == nil)
        #expect(!model.halfPress.lastLockTookPhoto)
    }

    @Test func inBurstTheLockHoldsForEveryPhotoAndEndsWhenLetGo() async {
        let (model, backend) = await makeModel()
        await model.send(.drive(.setMode(.burst)))
        await model.send(.drive(.setBurstLimit(.three)))
        model.lightPress(.pressed)
        await controlsApplied(model)
        let down = model.shutter(.pressed, from: .hardware)
        let up = model.shutter(.released, from: .hardware)
        await down?.value
        await up?.value
        #expect(model.halfPress.lock == .focusAndExposure, "the burst's photos are taken with the lock")
        #expect(await backend.log.filter { $0 == .capture }.count == 3)
        model.lightPress(.released)
        await controlsApplied(model)
        #expect(model.halfPress.lock == nil)
        #expect(await backend.applied.last == Self.automatic)
    }

    @Test func theEventsEndingWithoutAReleaseUnlock() async {
        let (model, _) = await makeModel()
        for end in 0..<4 {
            model.lightPress(.pressed)
            await controlsApplied(model)
            #expect(model.halfPress.lock != nil)
            switch end {
            case 0: model.hardwareButtonsTurnedOff()
            case 1: model.cancelShutterHolds()
            case 2: model.lightPress(.cancelled)
            default: await model.send(.setInForeground(false))
            }
            await controlsApplied(model)
            #expect(model.halfPress.lock == nil, "end \(end)")
            await model.send(.setInForeground(true))
        }
        // A light press held without a lock is forgotten too, so its later release does nothing.
        await model.send(.setViewerOpen(true))
        model.lightPress(.pressed)
        model.cancelShutterHolds()
        #expect(!model.halfPress.isHeldWithoutLock)
    }

    @Test func aModeOrLensChangeOrManualControlsEndTheLock() async {
        let (model, _) = await makeModel(lenses: [Fixtures.wide, Fixtures.ultraWide])
        model.lightPress(.pressed)
        await controlsApplied(model)
        await model.send(.drive(.setMode(.burst)))
        await model.halfPress.invalidationTask?.value
        await controlsApplied(model)
        #expect(model.halfPress.lock == nil)

        model.lightPress(.pressed)
        await controlsApplied(model)
        await model.send(.selectLens(Fixtures.ultraWide.id))
        await model.halfPress.invalidationTask?.value
        await controlsApplied(model)
        #expect(model.halfPress.lock == nil)

        model.lightPress(.pressed)
        await controlsApplied(model)
        await model.send(.manual(.setEnabled(true)))
        await model.halfPress.invalidationTask?.value
        #expect(model.halfPress.lock == nil)
    }
}
