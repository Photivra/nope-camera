import Foundation
import NopeCore
import Testing

@testable import NopeCapture

/// The capture feedback through the AVFoundation backend (issue #129): the hardware's exposure
/// start reaches the model's event stream, and a photo carries no preview until the hardware asks
/// the camera for one.
struct CaptureStatusBackendTests {
    @Test func theExposureStartPassesThroughInOrder() async {
        let hardware = FakeHardware(cameras: [])
        let backend = AVFoundationCaptureBackendTests.makeBackend(hardware)
        hardware.continuation.yield(.exposureStarted)
        hardware.continuation.yield(.heat(.fair))
        hardware.continuation.yield(.exposureStarted)
        hardware.continuation.finish()
        var received: [CaptureEvent] = []
        for await event in backend.events { received.append(event) }
        #expect(received == [.exposureStarted, .heat(.fair), .exposureStarted])
    }

    @Test func aPhotoFromTheHardwareHasNoPreview() async throws {
        let hardware = FakeHardware(cameras: AVFoundationCaptureBackendTests.cameras)
        let backend = AVFoundationCaptureBackendTests.makeBackend(hardware)
        let wide = try await AVFoundationCaptureBackendTests.lens(backend, "wide")
        try await backend.startSession(CaptureRequest(lens: wide, preference: .bayerRAWWhereAvailable))
        let photo = try await backend.capturePhoto(CaptureRequest(lens: wide, preference: .bayerRAWWhereAvailable))
        #expect(photo.preview == nil)
    }
}
