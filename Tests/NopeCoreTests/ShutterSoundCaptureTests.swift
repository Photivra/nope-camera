import Foundation
import Testing

@testable import NopeCore

/// A manual and comparison backend that records each request's ``CaptureRequest/silent``, for
/// the Shutter Sound tests (issue #128). Everything else is ``ScriptedManualBackend``'s.
actor SilenceRecordingBackend: ManualCaptureBackend, ComparisonCaptureBackend {
    /// The app's capture preference: RAW where the lens has it, as 1.1.0 captures.
    nonisolated let capturePreference = CapturePreference.bayerRAWWhereAvailable

    nonisolated let inner: ScriptedManualBackend
    nonisolated var events: AsyncStream<CaptureEvent> { inner.events }
    nonisolated var exposureReadings: AsyncStream<ExposureReading> { inner.exposureReadings }
    nonisolated var previewSource: (any CameraPreviewSource)? { inner.previewSource }

    /// Each request's silence, labeled by the kind of request: "photo", "bracket" or "comparison".
    private(set) var requests: [(kind: String, silent: Bool)] = []

    init(lenses: [Lens]) {
        inner = ScriptedManualBackend(lenses: lenses)
    }

    func currentPermission() async -> CameraPermission { .authorized }
    func requestPermission() async -> CameraPermission { .authorized }
    func deviceCapabilities() async -> DeviceCapabilities { await inner.deviceCapabilities() }
    func startSession(_ request: CaptureRequest) async throws(CaptureError) { try await inner.startSession(request) }
    func stopSession() async {}
    func applyControls(_ controls: DeviceControls) async throws(CaptureError) { try await inner.applyControls(controls) }
    func setExposureReadingsEnabled(_ enabled: Bool) async { await inner.setExposureReadingsEnabled(enabled) }
    func setFocus(lensPosition: Double) async throws(CaptureError) -> Double { lensPosition }

    func capturePhoto(_ request: CaptureRequest) async throws(CaptureError) -> CapturedPhoto {
        requests.append(("photo", request.silent))
        return try await inner.capturePhoto(request)
    }

    func captureBracket(_ request: CaptureRequest, frames: [BracketFrame]) async throws(CaptureError)
        -> [CapturedPhoto]
    {
        requests.append(("bracket", request.silent))
        return try await inner.captureBracket(request, frames: frames)
    }

    func captureComparison(_ request: CaptureRequest) async throws(CaptureError) -> PhoneProcessedPhoto {
        requests.append(("comparison", request.silent))
        return PhoneProcessedPhoto(
            data: Data("phone".utf8), format: .heif, dimensions: PhotoDimensions(width: 4, height: 3),
            metadata: MetadataInventory())
    }

    /// The recorded silences of one kind.
    func silences(_ kind: String) -> [Bool] {
        requests.filter { $0.kind == kind }.map(\.silent)
    }
}

/// Shutter Sound reaches each capture (issues #128 and #233): every request the model makes asks for
/// silence exactly while ``CameraModel/shutterSoundIsOn`` is off, read when the photo is
/// requested, for a single photo, a burst's frames, an exposure bracket, a focus bracket and the
/// comparison shot.
@MainActor
struct ShutterSoundCaptureModelTests {
    func makeModel() async -> (CameraModel, SilenceRecordingBackend) {
        let backend = SilenceRecordingBackend(lenses: [ManualFixtures.wide])
        let model = CameraModel(driveOptions: .test, timingOptions: .test, backend: backend, saver: CameraModelTests.saver(), sleep: { _ in })
        model.pauseAfterErrorSleep = {}
        await model.send(.start)
        await model.manual.record(ManualFixtures.reading)
        return (model, backend)
    }

    @Test func itIsOffUntilTheAppSaysOtherwise() {
        let model = CameraModel(driveOptions: .test, timingOptions: .test, backend: SimulatedCaptureBackend(permission: .authorized, capturePreference: .bayerRAWWhereAvailable))
        #expect(!model.shutterSoundIsOn)
    }

    @Test func withAnEmptyStoreAPhotoAsksForNoSilence() async {
        // Issue #233: the first-launch setting is on, and the app hands it to the model as it
        // launches (NopeApp's `onChange(of: settings.shutterSound, initial: true)`); a 1.0.0
        // store, with no value, gives the same.
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        let (model, backend) = await makeModel()
        model.shutterSoundIsOn = settings.shutterSound
        await model.send(.capture)
        #expect(await backend.silences("photo") == [false])
    }

    @Test func aSinglePhotoFollowsTheSettingFromTheNextPhoto() async {
        let (model, backend) = await makeModel()
        await model.send(.capture)
        model.shutterSoundIsOn = true
        await model.send(.capture)
        model.shutterSoundIsOn = false
        await model.send(.capture)
        #expect(await backend.silences("photo") == [true, false, true])
    }

    @Test(arguments: [false, true])
    func aBurstsFramesFollowTheSetting(isOn: Bool) async {
        let (model, backend) = await makeModel()
        model.shutterSoundIsOn = isOn
        await model.send(.drive(.setMode(.burst)))
        await model.send(.capture)
        let silences = await backend.silences("photo")
        #expect(!silences.isEmpty)
        #expect(silences.allSatisfy { $0 == !isOn })
    }

    @Test(arguments: [false, true])
    func anExposureBracketFollowsTheSetting(isOn: Bool) async {
        let (model, backend) = await makeModel()
        model.shutterSoundIsOn = isOn
        await model.send(.manual(.setBracket(.standard)))
        await model.send(.capture)
        #expect(await backend.silences("bracket") == [!isOn])
    }

    @Test(arguments: [false, true])
    func aFocusBracketFollowsTheSetting(isOn: Bool) async {
        let (model, backend) = await makeModel()
        model.shutterSoundIsOn = isOn
        await model.send(.bracket(.setFocus(FocusBracketSettings(nearest: 0.2, farthest: 0.6, frameCount: 3))))
        await model.send(.bracket(.setFocusStartDelay(nil)))
        await model.send(.bracket(.setType(.focus)))
        await model.send(.bracket(.setOn(true)))
        await model.send(.capture)
        #expect(await backend.silences("photo") == [!isOn, !isOn, !isOn])
    }

    @Test(arguments: [false, true])
    func theComparisonShotFollowsTheSetting(isOn: Bool) async {
        let (model, backend) = await makeModel()
        model.comparison.renderer = RecordingRenderer()
        model.shutterSoundIsOn = isOn
        await model.send(.comparison(.setOn(true)))
        await model.send(.capture)
        #expect(await backend.silences("photo") == [!isOn])
        #expect(await backend.silences("comparison") == [!isOn])
    }

    @Test func theSimulatedBackendRecordsEachRequest() async throws {
        let lens = Lens(id: "wide", kind: .wide, bayerRAWFormat: "bgg4")
        let backend = SimulatedCaptureBackend(permission: .authorized, capabilities: DeviceCapabilities(lenses: [lens]), capturePreference: .bayerRAWWhereAvailable)
        let copy = backend
        _ = try await backend.capturePhoto(CaptureRequest(lens: lens, preference: .bayerRAWWhereAvailable))
        _ = try await copy.capturePhoto(CaptureRequest(lens: lens, silent: false, preference: .bayerRAWWhereAvailable))
        _ = try await backend.captureBracket(CaptureRequest(lens: lens, silent: false, preference: .bayerRAWWhereAvailable), frames: [BracketFrame(iso: 100, exposureDuration: 0.01)])
        #expect(backend.requestLog.silentRequests == [true, false, false])
        #expect(SimulatedRequestLog().silentRequests.isEmpty)
    }
}
