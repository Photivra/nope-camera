import Foundation
import Testing

@testable import NopeCore

/// Exposure and white balance held while a video records (`VideoSettings.locksExposureAndWhiteBalance`):
/// what is held, what the person set or locked is not, and when the hold starts and ends.
@MainActor
struct RecordingLockTests {
    typealias Fixtures = ManualFixtures

    /// The controls for settings on a lens while a recording holds what is automatic.
    static func held(
        _ change: (inout ManualSettings) -> Void = { _ in }, lens: Lens = Fixtures.wide, target: FocusTarget? = nil
    ) -> DeviceControls {
        var settings = ManualSettings()
        change(&settings)
        return DeviceControls(settings: settings, lens: lens, assist: AssistSettings(focusTarget: target, holdsAutomaticValues: true))
    }

    // MARK: - What is held

    @Test func fullAutoIsLockedAndKeepsItsCompensation() {
        let controls = Self.held { $0.exposureCompensation = 1 }
        #expect(controls.holdsExposure && controls.holdsWhiteBalance)
        #expect(controls.exposure == .automatic(compensation: 1), "what the camera returns to")
        #expect(controls.heldExposure == .locked)
        let free = DeviceControls(settings: ManualSettings(), lens: Fixtures.wide)
        #expect(!free.holdsExposure && !free.holdsWhiteBalance)
        #expect(free.heldExposure == free.exposure)
    }

    /// In a priority mode the person's value stays and what the camera sets is kept.
    @Test func onlyTheAutomaticPartOfAPriorityModeIsHeld() {
        let shutter = Self.held { $0.shutter = 0.01 }
        #expect(shutter.holdsExposure)
        #expect(shutter.heldExposure == .custom(iso: .current, duration: .value(0.01), aperture: .current, compensation: 0))
        let iso = Self.held { $0.iso = 400 }
        #expect(iso.heldExposure == .custom(iso: .value(400), duration: .current, aperture: .current, compensation: 0))
    }

    @Test func whatThePersonSetIsNotHeld() {
        let manual = Self.held {
            $0.iso = 400
            $0.shutter = 0.01
            $0.whiteBalance = WhiteBalance(temperature: 5000, tint: 0)
        }
        #expect(!manual.holdsExposure && !manual.holdsWhiteBalance)
        #expect(manual.heldExposure == manual.exposure)
        let locked = Self.held { $0.exposureLocked = true }
        #expect(!locked.holdsExposure && locked.holdsWhiteBalance)
        #expect(locked.heldExposure == .locked)
    }

    @Test func aLockAtAPointIsThePersonsOwn() {
        let point = FramePoint(x: 0.2, y: 0.3)
        let locked = Self.held(lens: AutoFixtures.wide, target: FocusTarget(viewfinderPoint: point, devicePoint: point, isLocked: true))
        #expect(!locked.holdsExposure && locked.holdsWhiteBalance)
        let followed = Self.held(lens: AutoFixtures.wide, target: FocusTarget(viewfinderPoint: point, devicePoint: point, isLocked: false))
        #expect(followed.holdsExposure)
    }

    @Test func aLensThatCanLockNothingHoldsNothing() {
        let bare = Self.held(lens: Fixtures.bare)
        #expect(!bare.holdsExposure && !bare.holdsWhiteBalance)
    }

    @Test func aHoldIsTheOnlyDifference() {
        let free = DeviceControls(settings: ManualSettings(), lens: Fixtures.wide)
        #expect(Self.held().differsOnlyInHold(from: free))
        #expect(free.differsOnlyInHold(from: free))
        #expect(!Self.held { $0.exposureCompensation = 1 }.differsOnlyInHold(from: free))
        #expect(!Self.held { $0.focus = 0.5 }.differsOnlyInHold(from: free))
        #expect(!Self.held { $0.whiteBalance = WhiteBalance(temperature: 5000, tint: 0) }.differsOnlyInHold(from: free))
        #expect(!Self.held { $0.metering = .spot }.differsOnlyInHold(from: free))
        // Each aid counts too.
        let point = DeviceControls.PointOfInterest(point: .center, focuses: true, exposes: true, locks: false)
        func controls(
            point: DeviceControls.PointOfInterest? = nil, spot: FramePoint? = nil, near: Bool = false, far: Bool = false,
            faces: Bool = true, longest: Double? = nil, smooth: Bool = false
        ) -> DeviceControls {
            DeviceControls(
                exposure: .automatic(compensation: 0), focus: .automatic, whiteBalance: .automatic, metering: .spot,
                pointOfInterest: point, nearFocusLimit: near, longestAutoExposure: longest, farFocusLimit: far,
                followsFaces: faces, meteringSpot: spot, smoothsFocus: smooth, holdsExposure: true, holdsWhiteBalance: true)
        }
        let plain = controls()
        for other in [
            controls(point: point), controls(spot: .center), controls(near: true), controls(far: true), controls(faces: false),
            controls(longest: 0.1), controls(smooth: true),
        ] {
            #expect(!other.differsOnlyInHold(from: plain))
        }
    }

    // MARK: - The model

    /// A running camera without a recording.
    private func makeModel(
        lens: Lens = Fixtures.wide, applyErrors: [CaptureError?] = []
    ) async -> (CameraModel, ScriptedManualBackend) {
        let backend = ScriptedManualBackend(lenses: [lens], applyErrors: applyErrors)
        let model = CameraModel(driveOptions: .test, timingOptions: TimingOptionsTests.second, backend: backend)
        await model.send(.start)
        await model.send(.manual(.setEnabled(true)))
        return (model, backend)
    }

    @Test func theHoldWaitsForASteadyCameraAndEnds() async throws {
        let (model, backend) = await makeModel()
        let manual = model.manual
        #expect(ManualControl.allCases.allSatisfy { !manual.holdsAutomatic($0) })
        await manual.holdForRecording { true }
        #expect(await backend.waits == [.seconds(2)], "the app's own time")
        #expect(try #require(await backend.applied.last).holdsExposure)
        #expect(manual.holdsForRecording)
        #expect(ManualControl.allCases.filter { manual.holdsAutomatic($0) } == [.iso, .shutter, .aperture, .whiteBalance])
        #expect(manual.holdsAutomaticAperture)
        #expect(manual.availability(of: .exposureCompensation) == .adjustable, "it changes a locked exposure too")

        let count = await backend.applied.count
        manual.endHoldForRecording()
        #expect(!manual.holdsForRecording)
        while await backend.applied.count == count { await Task.yield() }
        #expect(try #require(await backend.applied.last).holdsExposure == false)
        #expect(ManualControl.allCases.allSatisfy { !manual.holdsAutomatic($0) })
        let ended = await backend.applied.count
        manual.endHoldForRecording()
        for _ in 0..<20 { await Task.yield() }
        #expect(await backend.applied.count == ended, "nothing was held")
    }

    /// The person's values can change while the hold lasts; one put back on Auto stays held.
    @Test func aValueSetDuringTheHoldIsThePersons() async throws {
        let (model, backend) = await makeModel()
        await model.manual.holdForRecording { true }
        await model.send(.manual(.setValue(.shutter, 0.01)))
        #expect(!model.manual.holdsAutomatic(.shutter) && model.manual.holdsAutomatic(.iso))
        #expect(model.manual.availability(of: .exposureCompensation) == .blockedByManualExposure, "nothing is left to adjust")
        await model.send(.manual(.setValue(.whiteBalance, 5000)))
        #expect(!model.manual.holdsAutomatic(.whiteBalance))
        await model.send(.manual(.setAuto(.shutter)))
        #expect(model.manual.holdsAutomatic(.shutter))
        #expect(try #require(await backend.applied.last).heldExposure == .locked)
    }

    @Test func aFixedApertureIsNeverHeld() async {
        let (model, _) = await makeModel(lens: Fixtures.basicLens)
        await model.manual.holdForRecording { true }
        #expect(model.manual.holdsAutomatic(.iso) && !model.manual.holdsAutomatic(.aperture))
    }

    @Test func aHoldThatIsNoLongerWantedSetsNothing() async {
        let (model, backend) = await makeModel()
        let count = await backend.applied.count
        await model.manual.holdForRecording { false }
        #expect(!model.manual.holdsForRecording)
        #expect(await backend.applied.count == count)
    }

    /// The recording goes on, and nothing says "Held".
    @Test func aRefusedHoldIsNotShown() async {
        let (model, backend) = await makeModel()
        await backend.failNextControls()
        await model.manual.holdForRecording { true }
        #expect(!model.manual.holdsForRecording)
        #expect(!model.manual.holdsAutomatic(.iso))
    }

    @Test func nothingToHoldIsNotWaitedFor() async {
        let (model, backend) = await makeModel(lens: Fixtures.bare)
        await model.manual.holdForRecording { true }
        #expect(await backend.waits.isEmpty)
        #expect(ManualControl.allCases.allSatisfy { !model.manual.holdsAutomatic($0) })
    }

    @Test func aCameraWithoutManualControlsHoldsNothing() async {
        let manual = CameraModel(driveOptions: .test, timingOptions: .test, backend: ScriptedBackend(capabilities: CameraModelTests.oneLens)).manual
        await manual.holdForRecording { true }
        #expect(!manual.holdsForRecording && !manual.holdsAutomatic(.iso))
    }

    @Test func aBackendThatSaysNothingIsNotWaitedFor() async {
        // The protocol's default, which the simulated camera uses.
        await SimulatedCaptureBackend(permission: .authorized, capturePreference: .bayerRAWWhereAvailable)
            .waitUntilSteady(atMost: .seconds(100))
    }

    // MARK: - Recordings

    /// A camera in Video whose recordings lock exposure and white balance, or don't.
    private func videoModel(
        _ backend: any CaptureBackend, locks: Bool = true
    ) async -> CameraModel {
        let model = VideoModelTests.model(backend)
        var settings = VideoSettings.neutral
        settings.locksExposureAndWhiteBalance = locks
        await model.send(.video(.setSettings(settings)))
        await model.send(.start)
        await model.send(.video(.setMode(.video)))
        await model.send(.manual(.setEnabled(true)))
        return model
    }

    private static func simulated(_ format: VideoFormat = .standard, error: RecordingError? = nil) -> SimulatedCaptureBackend {
        SimulatedCaptureBackend(
            permission: .authorized, capabilities: DeviceCapabilities(lenses: [Fixtures.wide]),
            recordable: VideoCapabilities(options: [Fixtures.wide.id: [VideoFixture.option(format)]]), recordingError: error,
            capturePreference: .bayerRAWWhereAvailable)
    }

    @Test(arguments: [VideoFormat.standard, .proResRAW])
    func aRecordingHoldsFromStartToEnd(format: VideoFormat) async {
        let model = await videoModel(Self.simulated(format))
        let events = Task { await model.observeEvents() }
        defer { events.cancel() }
        #expect(!model.manual.holdsForRecording)
        await model.send(.video(.startRecording))
        #expect(model.video.state.isActive && model.manual.holdsForRecording && model.holdsAutomaticWhiteBalance)
        // A change of the setting is for the next recording.
        var settings = model.video.settings
        settings.locksExposureAndWhiteBalance = false
        await model.send(.video(.setSettings(settings)))
        #expect(model.manual.holdsForRecording)
        await model.send(.video(.stopRecording))
        while model.manual.holdsForRecording { await Task.yield() }
        #expect(model.holdsAutomaticWhiteBalance == (format == .proResRAW), "ProRes RAW holds its own")
        await model.send(.video(.startRecording))
        #expect(!model.manual.holdsForRecording)
    }

    /// A gray card still sets the white balance while the lock is on.
    @Test func aMeasurementReplacesTheLockedWhiteBalance() async {
        let model = await videoModel(Self.simulated())
        await model.send(.video(.startRecording))
        #expect(model.canMeasureWhiteBalance)
        await model.send(.manual(.beginWhiteBalanceMeasurement))
        await model.send(.manual(.takeWhiteBalanceMeasurement))
        #expect(model.manual.settings.whiteBalance?.isMeasured == true)
        #expect(!model.holdsAutomaticWhiteBalance && model.manual.holdsAutomatic(.iso))
    }

    @Test func withTheSettingOffNothingIsHeld() async {
        let model = await videoModel(Self.simulated(), locks: false)
        await model.send(.video(.startRecording))
        #expect(model.video.state.isActive && !model.manual.holdsForRecording)
    }

    @Test func aRecordingThatDoesNotStartOrFailsEndsTheHold() async {
        let model = await videoModel(Self.simulated(error: .startFailed))
        await model.send(.video(.startRecording))
        #expect(!model.video.state.isActive && !model.manual.holdsForRecording)

        let running = await videoModel(Self.simulated())
        await running.send(.video(.startRecording))
        #expect(running.manual.holdsForRecording)
        running.video.didFail(.recordingFailed)
        #expect(!running.manual.holdsForRecording)
    }

    /// The camera can stop while the recording waits for it to be steady.
    @Test func aCameraThatStopsMeanwhileStartsNoRecording() async {
        let backend = ManualVideoBackend()
        let model = await videoModel(backend)
        await backend.onWait { model.video.didFailToStart(.startFailed) }
        await model.send(.video(.startRecording))
        #expect(!model.video.state.isActive && !model.manual.holdsForRecording)
        #expect(await backend.recordingCount == 0)
    }

    // MARK: - The setting

    @Test func theSettingIsOffAndIsStored() throws {
        var settings = VideoSettings.neutral
        #expect(!settings.locksExposureAndWhiteBalance)
        settings.locksExposureAndWhiteBalance = true
        let data = try JSONEncoder().encode(settings)
        #expect(String(decoding: data, as: UTF8.self).contains(#""locksAEWB":true"#))
        #expect(try JSONDecoder().decode(VideoSettings.self, from: data).locksExposureAndWhiteBalance)
        #expect(try !JSONDecoder().decode(VideoSettings.self, from: Data("{}".utf8)).locksExposureAndWhiteBalance)
    }
}

/// A camera with manual controls that records, and lets a test act while a recording waits for it.
actor ManualVideoBackend: ManualCaptureBackend, VideoCaptureBackend {
    nonisolated let capturePreference = CapturePreference.bayerRAWWhereAvailable
    nonisolated let events = AsyncStream<CaptureEvent> { _ in }
    nonisolated let exposureReadings = AsyncStream<ExposureReading> { _ in }
    nonisolated let previewSource: (any CameraPreviewSource)? = nil
    private var action: @MainActor () -> Void = {}
    private(set) var recordingCount = 0
    private(set) var applied: [DeviceControls] = []
    private let lens: Lens

    init(lens: Lens = ManualFixtures.wide) { self.lens = lens }

    func onWait(_ action: @escaping @MainActor () -> Void) { self.action = action }

    func currentPermission() async -> CameraPermission { .authorized }
    func requestPermission() async -> CameraPermission { .authorized }
    func deviceCapabilities() async -> DeviceCapabilities { DeviceCapabilities(lenses: [lens]) }
    func startSession(_ request: CaptureRequest) async throws(CaptureError) {}
    func stopSession() async {}
    func capturePhoto(_ request: CaptureRequest) async throws(CaptureError) -> CapturedPhoto { throw .captureFailed }
    func applyControls(_ controls: DeviceControls) async throws(CaptureError) { applied.append(controls) }
    func waitUntilSteady(atMost longest: Duration) async { await action() }
    func setExposureReadingsEnabled(_ enabled: Bool) async {}
    func captureBracket(_ request: CaptureRequest, frames: [BracketFrame]) async throws(CaptureError) -> [CapturedPhoto] { [] }
    func videoCapabilities() async -> VideoCapabilities {
        VideoCapabilities(options: [lens.id: [VideoFixture.option(.standard)]])
    }
    func microphoneAccess() async -> MicrophoneAccess { .allowed }
    func requestMicrophoneAccess() async -> MicrophoneAccess { .allowed }
    func startVideoSession(_ request: VideoRequest) async throws(CaptureError) {}
    func startRecording(
        metadata: [MovieMetadataItem], to file: URL?, readableWhileLocked: Bool, look: RecordingLook?
    ) async throws(RecordingError) { recordingCount += 1 }
    func stopRecording() async {}
}
