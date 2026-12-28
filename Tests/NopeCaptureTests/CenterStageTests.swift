import AVFoundation
import Testing

@testable import NopeCapture

/// Center Stage is the app's to control, and off. The properties belong to the class, so they can be read
/// without a camera.
@Suite(.serialized)
struct CenterStageTests {
    /// From the person's control, as iOS starts, and again when it is off already.
    @Test func centerStageIsTheAppsAndOff() {
        AVCaptureDevice.centerStageControlMode = .user
        for _ in 0..<2 {
            AVCaptureDevice.turnCenterStageOff()
            #expect(AVCaptureDevice.centerStageControlMode == .app)
            #expect(!AVCaptureDevice.isCenterStageEnabled)
        }
    }

    /// Turned on by someone else in the process, it is off again.
    @Test func centerStageIsTurnedOffAgain() {
        AVCaptureDevice.centerStageControlMode = .app
        AVCaptureDevice.isCenterStageEnabled = true
        AVCaptureDevice.turnCenterStageOff()
        #expect(!AVCaptureDevice.isCenterStageEnabled)
    }
}
