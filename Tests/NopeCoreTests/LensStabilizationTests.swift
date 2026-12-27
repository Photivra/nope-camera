import Foundation
import Testing

@testable import NopeCore

/// Lens Stabilization for photos (new in 1.3): the person's choice is stored, reaches the camera
/// as an intent and is carried by every photo's request in Photo, never by one taken in Video.
/// The steady hint's part is in `SteadyHintTests`; how the camera is asked is in NopeCapture's
/// `PhotoSettingsFactoryTests`.
@MainActor
struct LensStabilizationTests {
    /// A lens that reports stabilization.
    nonisolated static let stabilized = Lens(
        id: "wide", kind: .wide, bayerRAWFormat: "bgg4", isoRange: 50...6400, exposureDurationRange: 0.0001...1,
        manualControls: AutoFixtures.aids, equivalentFocalLength: 24, reportsStabilization: true)

    // MARK: - The setting

    @Test func theSettingIsOffWithoutAFactoryValueAndIsSaved() {
        let store = InMemorySettingsStore()
        let settings = NopeSettings(store: store, configuration: .test)
        #expect(!settings.stabilizesLens)
        settings.setStabilizesLens(true)
        #expect(settings.stabilizesLens)
        #expect(store.bool(forKey: NopeSettings.Key.stabilizesLens))
        #expect(NopeSettings(store: store, configuration: .test).stabilizesLens)
        settings.setStabilizesLens(false)
        #expect(!NopeSettings(store: store, configuration: .test).stabilizesLens)
    }

    @Test(arguments: [false, true])
    func theFirstValueIsTheApps(isOn: Bool) {
        var values = TestConfiguration.values110
        values.stabilizesLens = isOn
        let settings = NopeSettings(
            store: InMemorySettingsStore(), configuration: FactorySettingsValuesTests.configuration(values))
        #expect(settings.stabilizesLens == isOn)
        #expect(FactorySettings(settings).stabilizesLens == isOn)
    }

    @Test func aChangeFromAnotherProcessIsReloaded() {
        let store = InMemorySettingsStore()
        let settings = NopeSettings(store: store, configuration: .test)
        store.set(true, forKey: NopeSettings.Key.stabilizesLens)
        #expect(settings.reload())
        #expect(settings.stabilizesLens)
    }

    @Test func itIsAnActionOfTheAppNotOfThePerson() {
        #expect(!CameraIntent.setLensStabilization(true).isActivity)
        #expect(!CameraIntent.setLensStabilization(false).isActivity)
    }

    // MARK: - The request

    @Test func aRequestAsksOnlyWhenToldTo() {
        let lens = Self.stabilized
        #expect(!CaptureRequest(lens: lens, preference: .bayerRAWWhereAvailable).stabilizesLens)
        let asking = CaptureRequest(lens: lens, stabilizesLens: true, preference: .bayerRAWWhereAvailable)
        #expect(asking.stabilizesLens)
        // The same request in another format keeps it; a diagnostic request never asks.
        #expect(CaptureRequest(asking, format: .processedFallback(.heif)).stabilizesLens)
        #expect(!CaptureRequest(lens: lens, format: .processedFallback(.heif)).stabilizesLens)
        #expect(asking != CaptureRequest(lens: lens, preference: .bayerRAWWhereAvailable))
    }

    // MARK: - The camera

    /// Off until the app sends its value; then every photo's request carries it, and turning it
    /// on or off never restarts the camera.
    @Test func eachPhotoInPhotoCarriesTheChoice() async {
        let backend = StabilizingBackend()
        let model = CameraModel(driveOptions: .test, timingOptions: .test, backend: backend, saver: nil)
        model.video.options = VideoFixture.app
        await model.send(.start)
        #expect(!model.stabilizesLens)
        #expect(!model.captureRequest(for: Self.stabilized).stabilizesLens)
        await model.send(.capture)
        await model.send(.setLensStabilization(true))
        #expect(model.stabilizesLens)
        #expect(model.captureRequest(for: Self.stabilized).stabilizesLens)
        await model.send(.capture)
        await model.send(.setLensStabilization(false))
        await model.send(.capture)
        #expect(await backend.photoRequests.map(\.stabilizesLens) == [false, true, false])
        #expect(await backend.starts == 1, "it applies per photo and never reconfigures the camera")
    }

    /// A photo taken in Video is taken as the recording allows: its request doesn't ask.
    @Test func aPhotoInVideoDoesNotAsk() async {
        let backend = StabilizingBackend()
        let model = CameraModel(driveOptions: .test, timingOptions: .test, backend: backend, saver: nil)
        model.video.options = VideoFixture.app
        await model.send(.start)
        await model.send(.setLensStabilization(true))
        await model.send(.video(.setMode(.video)))
        #expect(model.video.isOn)
        #expect(model.stabilizesLens, "the choice is kept")
        #expect(!model.captureRequest(for: Self.stabilized).stabilizesLens)
        await model.send(.video(.setMode(.photo)))
        #expect(model.captureRequest(for: Self.stabilized).stabilizesLens)
    }
}

/// A camera with manual controls that also records, and remembers the photos it was asked for.
private actor StabilizingBackend: ManualCaptureBackend, VideoCaptureBackend {
    nonisolated let capturePreference = CapturePreference.bayerRAWWhereAvailable
    nonisolated let events = AsyncStream<CaptureEvent> { $0.finish() }
    nonisolated let exposureReadings = AsyncStream<ExposureReading> { $0.finish() }
    nonisolated let previewSource: (any CameraPreviewSource)? = nil

    /// The request of each photo asked for, in order.
    private(set) var photoRequests: [CaptureRequest] = []
    /// How many times the camera was started, in Photo or in Video.
    private(set) var starts = 0

    func currentPermission() async -> CameraPermission { .authorized }
    func requestPermission() async -> CameraPermission { .authorized }
    func deviceCapabilities() async -> DeviceCapabilities {
        DeviceCapabilities(lenses: [LensStabilizationTests.stabilized])
    }
    func startSession(_ request: CaptureRequest) async throws(CaptureError) { starts += 1 }
    func startVideoSession(_ request: VideoRequest) async throws(CaptureError) { starts += 1 }
    func stopSession() async {}
    func capturePhoto(_ request: CaptureRequest) async throws(CaptureError) -> CapturedPhoto {
        photoRequests.append(request)
        throw .captureFailed
    }

    func applyControls(_ controls: DeviceControls) async throws(CaptureError) {}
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
