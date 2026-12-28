import Foundation
import Testing

@testable import NopeCore

/// Smooth autofocus: which controls ask for it, and which choice applies in Photo and in Video.
@MainActor
struct SmoothFocusTests {
    /// The manual controls of a lens that can autofocus more slowly.
    nonisolated static let capabilities = ManualCapabilities(
        supportsManualExposure: true, supportsShutterPriority: true, supportsISOPriority: true,
        supportsAperturePriority: false, exposureCompensationRange: -8...8, supportsExposureLock: true,
        supportsAutoFocus: true, supportsFocusLock: true, supportsManualFocus: true, supportsManualWhiteBalance: true,
        meteringModes: [.center], supportsFocusPoint: true, supportsExposurePoint: true, supportsSmoothFocus: true)

    /// A lens that can.
    nonisolated static let smooth = Lens(
        id: "wide", kind: .wide, bayerRAWFormat: "bgg4", isoRange: 50...6400, exposureDurationRange: 0.0001...1,
        manualControls: capabilities)

    /// A lens that can't.
    nonisolated static let other = Lens(
        id: "tele", kind: .telephoto, bayerRAWFormat: "bgg4", isoRange: 50...6400, exposureDurationRange: 0.0001...1,
        manualControls: AutoFixtures.aids)

    /// A camera running in Photo that records with both lenses.
    ///
    /// - Parameter backend: The camera.
    /// - Returns: The model.
    private func makeModel(_ backend: SmoothFocusBackend) async -> CameraModel {
        let model = CameraModel(driveOptions: .test, timingOptions: .test, backend: backend, saver: nil)
        model.video.options = VideoFixture.app
        await model.send(.start)
        return model
    }

    // MARK: - The controls

    @Test func itIsAskedForOnlyWhileALensThatCanAutofocuses() {
        let on = AssistSettings(smoothsFocus: true)
        #expect(!AssistSettings.none.smoothsFocus && !DeviceControls.automatic.smoothsFocus)
        #expect(DeviceControls(settings: .automatic, lens: Self.smooth, assist: on).smoothsFocus)
        #expect(!DeviceControls(settings: .automatic, lens: Self.smooth).smoothsFocus)
        #expect(!DeviceControls(settings: .automatic, lens: Self.other, assist: on).smoothsFocus)
        #expect(!DeviceControls(settings: ManualSettings(focus: 0.3), lens: Self.smooth, assist: on).smoothsFocus, "set by hand")
    }

    @Test func itNeedsAutofocusInControlsMadeByHand() {
        let controls = { (focus: DeviceControls.Focus) in
            DeviceControls(
                exposure: .automatic(compensation: 0), focus: focus, whiteBalance: .automatic, metering: .center, smoothsFocus: true)
        }
        #expect(controls(.automatic).smoothsFocus)
        #expect(!controls(.locked).smoothsFocus)
    }

    /// A tapped point still aims autofocus, and the lens moves there more slowly.
    @Test func aTappedPointKeepsIt() {
        let target = FocusTarget(
            viewfinderPoint: FramePoint(x: 0.2, y: 0.3), devicePoint: FramePoint(x: 0.3, y: 0.8), isLocked: false)
        let controls = DeviceControls(
            settings: .automatic, lens: Self.smooth, assist: AssistSettings(focusTarget: target, smoothsFocus: true))
        #expect(controls.pointOfInterest?.focuses == true)
        #expect(controls.smoothsFocus)
    }

    @Test func aVideoFormatKeepsWhatTheLensCanDo() {
        let format = Self.capabilities.withPriorities(
            of: FormatExposureSupport(
                aperture: nil, supportsShutterPriority: false, supportsISOPriority: false, supportsAperturePriority: false))
        #expect(format.supportsSmoothFocus)
        #expect(!ManualCapabilities.none.supportsSmoothFocus)
    }

    // MARK: - The mode

    /// Photo and Video each follow their own choice, through every change of mode.
    @Test func eachModeFollowsItsOwnChoice() async {
        let backend = SmoothFocusBackend()
        let model = await makeModel(backend)
        var settings = VideoSettings.neutral
        settings.smoothsFocus = true
        await model.send(.video(.setSettings(settings)))
        #expect(!model.manual.smoothsFocus, "Video's choice changes nothing in Photo")
        #expect(await backend.applied.allSatisfy { !$0.smoothsFocus })
        await model.send(.video(.setMode(.video)))
        #expect(model.video.isOn)
        #expect(await backend.applied.last?.smoothsFocus == true)
        await model.send(.video(.setMode(.photo)))
        #expect(!model.manual.smoothsFocus)
        await model.send(.auto(.setSmoothsPhotoFocus(true)))
        #expect(await backend.applied.last?.smoothsFocus == true)
        settings.smoothsFocus = false
        await model.send(.video(.setSettings(settings)))
        #expect(model.manual.smoothsFocus, "Photo keeps its own")
        await model.send(.video(.setMode(.video)))
        #expect(!model.manual.smoothsFocus)
    }

    /// Fast Shutter and the steady hint are for photos: in Video the camera is never held to a longest
    /// shutter, whatever is chosen or read there, and Photo's rule is back on returning to it.
    @Test func videoIsNotHeldToTheFastShutter() async {
        let backend = SmoothFocusBackend()
        let model = await makeModel(backend)
        await model.send(.auto(.setFastShutter(.freezeMotion)))
        #expect(await backend.applied.last?.longestAutoExposure == 1.0 / 500)
        await model.send(.video(.setMode(.video)))
        #expect(model.video.isOn)
        await model.manual.record(AutoFixtures.reading(iso: 6400, duration: 1.0 / 30))
        await model.manual.record(AutoFixtures.reading(iso: 100, duration: 1.0 / 30))
        #expect(!model.showsSteadyHint)
        await model.send(.auto(.setFastShutter(.freezeFastMotion)))
        #expect(await backend.sinceStart.allSatisfy { $0.longestAutoExposure == nil })
        await model.send(.video(.setMode(.photo)))
        #expect(await backend.sinceStart.last?.longestAutoExposure == 1.0 / 1000)
    }

    /// A change in Settings reaches the running camera without restarting it.
    @Test func aChangeAppliesAtOnceAndOnlyOnce() async {
        let backend = SmoothFocusBackend()
        let model = await makeModel(backend)
        await model.send(.video(.setMode(.video)))
        let starts = await backend.starts
        var settings = VideoSettings.neutral
        settings.smoothsFocus = true
        await model.send(.video(.setSettings(settings)))
        #expect(await backend.applied.last?.smoothsFocus == true)
        let count = await backend.applied.count
        await model.send(.video(.setSettings(settings)))
        await model.send(.auto(.setSmoothsPhotoFocus(true)))
        #expect(await backend.applied.count == count, "nothing changed in Video")
        settings.smoothsFocus = false
        await model.send(.video(.setSettings(settings)))
        #expect(await backend.applied.last?.smoothsFocus == false)
        #expect(await backend.starts == starts)
    }

    /// A change during a recording waits for its end, as every other choice of what is recorded does.
    @Test func aChangeWaitsForTheRecordingsEnd() async {
        let backend = SmoothFocusBackend()
        let model = await makeModel(backend)
        await model.send(.video(.setMode(.video)))
        await model.send(.video(.startRecording))
        #expect(model.video.state.isActive)
        var settings = VideoSettings.neutral
        settings.smoothsFocus = true
        await model.send(.video(.setSettings(settings)))
        #expect(!model.manual.smoothsFocus)
        model.video.state = .idle
        await waitUntil { model.manual.smoothsFocus }
        #expect(await backend.applied.last?.smoothsFocus == true)
    }

    /// The choice survives a lens that can't, and All Auto.
    @Test func itComesBackOnALensThatCan() async {
        let backend = SmoothFocusBackend()
        let model = await makeModel(backend)
        await model.send(.auto(.setSmoothsPhotoFocus(true)))
        await model.send(.selectLens(Self.other.id))
        #expect(model.manual.smoothsFocus)
        #expect(await backend.sinceStart.allSatisfy { !$0.smoothsFocus })
        await model.send(.selectLens(Self.smooth.id))
        #expect(await backend.sinceStart.last?.smoothsFocus == true)
        await model.send(.manual(.setEnabled(true)))
        await model.send(.manual(.setValue(.focus, 0.5)))
        #expect(await backend.applied.last?.smoothsFocus == false)
        await model.send(.manual(.allAuto))
        #expect(await backend.applied.last?.smoothsFocus == true)
    }
}

/// A camera with manual controls that also records, and remembers the controls it was given.
private actor SmoothFocusBackend: ManualCaptureBackend, VideoCaptureBackend {
    nonisolated let capturePreference = CapturePreference.bayerRAWWhereAvailable
    nonisolated let events = AsyncStream<CaptureEvent> { $0.finish() }
    nonisolated let exposureReadings = AsyncStream<ExposureReading> { $0.finish() }
    nonisolated let previewSource: (any CameraPreviewSource)? = nil

    private(set) var applied: [DeviceControls] = []
    private(set) var starts = 0
    /// The controls given since the camera last started.
    private(set) var sinceStart: [DeviceControls] = []

    func currentPermission() async -> CameraPermission { .authorized }
    func requestPermission() async -> CameraPermission { .authorized }
    func deviceCapabilities() async -> DeviceCapabilities {
        DeviceCapabilities(lenses: [SmoothFocusTests.smooth, SmoothFocusTests.other])
    }
    func startSession(_ request: CaptureRequest) async throws(CaptureError) { didStart() }
    func startVideoSession(_ request: VideoRequest) async throws(CaptureError) { didStart() }
    func stopSession() async {}
    func capturePhoto(_ request: CaptureRequest) async throws(CaptureError) -> CapturedPhoto { throw .captureFailed }
    private func didStart() {
        starts += 1
        sinceStart = []
    }

    func applyControls(_ controls: DeviceControls) async throws(CaptureError) {
        applied.append(controls)
        sinceStart.append(controls)
    }
    func setExposureReadingsEnabled(_ enabled: Bool) async {}
    func captureBracket(_ request: CaptureRequest, frames: [BracketFrame]) async throws(CaptureError) -> [CapturedPhoto] { [] }

    func videoCapabilities() async -> VideoCapabilities { VideoFixture.capabilities }
    func microphoneAccess() async -> MicrophoneAccess { .allowed }
    func requestMicrophoneAccess() async -> MicrophoneAccess { .allowed }
    func startRecording(
        metadata: [MovieMetadataItem], to file: URL?, readableWhileLocked: Bool, look: RecordingLook?
    ) async throws(RecordingError) {}
    func stopRecording() async {}
}
