@_spi(NopeInternals) import NopeCore
import Testing

@testable import NopeCapture

/// A fake camera with a capture button: it records the pickers it is given and reports picks.
actor FakeCaptureControlsHardware: CaptureHardware, CaptureControlsHardware {
    nonisolated let events: AsyncStream<CaptureEvent>
    nonisolated let exposureReadings: AsyncStream<ExposureReading>
    nonisolated let previewSource: any CameraPreviewSource = SimulatedPreviewSource()
    nonisolated let controlPicks: AsyncStream<CaptureControlPick>
    private let picks: AsyncStream<CaptureControlPick>.Continuation
    private(set) var sets: [[CaptureControlPicker]] = []
    private(set) var updates: [CaptureControlPicker] = []

    init() {
        (events, _) = AsyncStream.makeStream(of: CaptureEvent.self)
        (exposureReadings, _) = AsyncStream.makeStream(of: ExposureReading.self)
        (controlPicks, picks) = AsyncStream.makeStream(of: CaptureControlPick.self)
    }

    func pick(_ pick: CaptureControlPick) {
        picks.yield(pick)
        picks.finish()
    }

    func supportsControls() async -> Bool { true }

    func setControls(_ pickers: [CaptureControlPicker]) async -> [CaptureControlItem] {
        sets.append(pickers)
        return pickers.map(\.item)
    }

    func updateControl(_ item: CaptureControlItem, selectedIndex: Int, isEnabled: Bool) async {
        updates.append(
            CaptureControlPicker(
                item: item, title: "", symbolName: "", optionTitles: [], selectedIndex: selectedIndex, isEnabled: isEnabled))
    }

    func discoverCameras() async -> [CameraDeviceDescription] { [] }
    func shutterSoundSuppressionSupported() async -> Bool { false }
    func configure(_ configuration: SessionConfiguration) async throws(CaptureError) {}
    func stop() async {}
    func capture(_ plan: PhotoSettingsPlan, metadata: MetadataPlan) async throws(CaptureError) -> HardwarePhoto {
        throw .captureFailed
    }
    func apply(_ controls: DeviceControls) async throws(CaptureError) {}
    func setFocus(lensPosition: Double) async throws(CaptureError) -> Double { lensPosition }
    func setReadingsEnabled(_ enabled: Bool) async {}
    func setTorch(level: Double?) async -> TorchStatus { .off }
    func captureBracket(_ plan: PhotoSettingsPlan, frames: [BracketFrame], metadata: MetadataPlan)
        async throws(CaptureError) -> [HardwarePhoto]
    { [] }
}

/// The backend's capture button calls (the Camera Control).
struct CaptureControlsBackendTests {
    static let picker = CaptureControlPicker(
        item: .iso, title: "ISO", symbolName: "camera.aperture", optionTitles: ["100", "200"], selectedIndex: 1, isEnabled: true)

    @Test func theBackendPassesThePickersToTheHardware() async {
        let hardware = FakeCaptureControlsHardware()
        let backend = AVFoundationCaptureBackend(
            hardware: hardware, authorization: PreviewFrameRateTests.authorization, capture: TestConfiguration.capture)
        #expect(await backend.supportsCaptureControls())
        #expect(await backend.setCaptureControls([Self.picker]) == [.iso])
        await backend.updateCaptureControl(.iso, selectedIndex: 0, isEnabled: false)
        #expect(await hardware.sets == [[Self.picker]])
        let update = await hardware.updates.first
        #expect(update?.item == .iso)
        #expect(update?.selectedIndex == 0)
        #expect(update?.isEnabled == false)
        let pick = CaptureControlPick(item: .iso, index: 1)
        await hardware.pick(pick)
        var picks: [CaptureControlPick] = []
        for await pick in backend.captureControlPicks { picks.append(pick) }
        #expect(picks == [pick])
    }

    @Test func hardwareWithoutAButtonShowsNothing() async {
        let backend = AVFoundationCaptureBackend(
            hardware: FakeLiveHardware(), authorization: PreviewFrameRateTests.authorization, capture: TestConfiguration.capture)
        #expect(backend.controlsHardware == nil)
        #expect(await !backend.supportsCaptureControls())
        #expect(await backend.setCaptureControls([Self.picker]).isEmpty)
        await backend.updateCaptureControl(.iso, selectedIndex: 0, isEnabled: true)
        var picks = 0
        for await _ in backend.captureControlPicks { picks += 1 }
        #expect(picks == 0)
    }
}
