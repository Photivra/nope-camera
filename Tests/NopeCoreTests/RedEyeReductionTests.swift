import Foundation
import Testing

@testable import NopeCore

/// Red-eye reduction of flash photos (new in 1.3): no photo's request allows it until an app
/// sends its choice, and the choice then reaches every photo's request without restarting the
/// camera. How the camera is asked is in NopeCapture's `RedEyeReductionCaptureTests`.
@MainActor
struct RedEyeReductionTests {
    /// A lens without Bayer RAW, whose photos are processed.
    nonisolated static let lens = Lens(
        id: "front", kind: .wide, bayerRAWFormat: nil, isoRange: 50...6400, exposureDurationRange: 0.0001...1,
        manualControls: AutoFixtures.aids, equivalentFocalLength: 24)

    @Test func itIsAnActionOfTheAppNotOfThePerson() {
        #expect(!CameraIntent.setRedEyeReduction(true).isActivity)
        #expect(!CameraIntent.setRedEyeReduction(false).isActivity)
    }

    @Test func aRequestAllowsItOnlyWhenToldTo() {
        let lens = Self.lens
        #expect(!CaptureRequest(lens: lens, preference: .bayerRAWWhereAvailable).reducesRedEye)
        let allowing = CaptureRequest(lens: lens, reducesRedEye: true, preference: .bayerRAWWhereAvailable)
        #expect(allowing.reducesRedEye)
        // The same request in another format keeps it; a diagnostic request never allows it.
        #expect(CaptureRequest(allowing, format: .processedFallback(.jpeg)).reducesRedEye)
        #expect(!CaptureRequest(lens: lens, format: .processedFallback(.heif)).reducesRedEye)
        #expect(allowing != CaptureRequest(lens: lens, preference: .bayerRAWWhereAvailable))
    }

    /// Off until the app sends its value; then every photo's request carries it, and turning it
    /// on or off never restarts the camera.
    @Test func eachPhotoCarriesTheAppsChoice() async {
        let backend = RedEyeBackend()
        let model = CameraModel(driveOptions: .test, timingOptions: .test, backend: backend, saver: nil)
        await model.send(.start)
        #expect(!model.reducesRedEye)
        #expect(!model.captureRequest(for: Self.lens).reducesRedEye)
        await model.send(.capture)
        await model.send(.setRedEyeReduction(true))
        #expect(model.reducesRedEye)
        #expect(model.captureRequest(for: Self.lens).reducesRedEye)
        await model.send(.capture)
        await model.send(.setRedEyeReduction(false))
        #expect(!model.reducesRedEye)
        await model.send(.capture)
        #expect(await backend.photoRequests.map(\.reducesRedEye) == [false, true, false])
        #expect(await backend.starts == 1, "it applies per photo and never reconfigures the camera")
    }
}

/// A camera that remembers the photos it was asked for.
private actor RedEyeBackend: CaptureBackend {
    nonisolated let capturePreference = CapturePreference.bayerRAWWhereAvailable
    nonisolated let events = AsyncStream<CaptureEvent> { $0.finish() }
    nonisolated let previewSource: (any CameraPreviewSource)? = nil

    /// The request of each photo asked for, in order.
    private(set) var photoRequests: [CaptureRequest] = []
    /// How many times the camera was started.
    private(set) var starts = 0

    func currentPermission() async -> CameraPermission { .authorized }
    func requestPermission() async -> CameraPermission { .authorized }
    func deviceCapabilities() async -> DeviceCapabilities { DeviceCapabilities(lenses: [RedEyeReductionTests.lens]) }
    func startSession(_ request: CaptureRequest) async throws(CaptureError) { starts += 1 }
    func stopSession() async {}
    func capturePhoto(_ request: CaptureRequest) async throws(CaptureError) -> CapturedPhoto {
        photoRequests.append(request)
        throw .captureFailed
    }
}
