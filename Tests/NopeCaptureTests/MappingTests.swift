import AVFoundation
import Foundation
import NopeCore
import Testing

@_spi(NopeInternals) @testable import NopeCapture

struct FourCharacterCodeTests {
    @Test func roundTripsPrintableCodes() throws {
        let code = try #require(FourCharacterCode.code("bgg4"))
        #expect(code == 0x6267_6734)
        #expect(FourCharacterCode.string(code) == "bgg4")
    }

    @Test func unprintableCodesBecomeHex() {
        #expect(FourCharacterCode.string(0) == "0x00000000")
    }

    @Test(arguments: ["bgg", "bgg44", "bg\u{7}4", "bgé"])
    func rejectsInvalidStrings(string: String) {
        #expect(FourCharacterCode.code(string) == nil)
    }
}

struct DeviceMappingTests {
    @Test(arguments: [
        (AVCaptureDevice.DeviceType.builtInWideAngleCamera, CameraDeviceDescription.DeviceType.wideAngle),
        (.builtInUltraWideCamera, .ultraWide),
        (.builtInTelephotoCamera, .telephoto),
        (.builtInTripleCamera, .other),
        (.builtInLiDARDepthCamera, .other),
    ])
    func deviceTypes(type: AVCaptureDevice.DeviceType, expected: CameraDeviceDescription.DeviceType) {
        #expect(CameraDeviceDescription.DeviceType(type) == expected)
    }

    @Test func theDuoFrontCameraTypesAreKnown() throws {
        // The SDK's constants (iOS 27.1) have the raw values the app compares with.
        guard #available(iOS 27.1, *) else { return }
        #expect(CameraDeviceDescription.DeviceType.outerUltraWideType == .builtInOuterUltraWideCamera)
        #expect(CameraDeviceDescription.DeviceType.innerUltraWideType == .builtInInnerUltraWideCamera)
        #expect(CameraDeviceDescription.DeviceType(.builtInOuterUltraWideCamera) == .outerUltraWide)
        #expect(CameraDeviceDescription.DeviceType(.builtInInnerUltraWideCamera) == .innerUltraWide)
    }

    @Test func discoveryAsksForTheDuoFrontCamerasWhenTheyExist() throws {
        let base: [AVCaptureDevice.DeviceType] = [.builtInWideAngleCamera, .builtInUltraWideCamera, .builtInTelephotoCamera]
        #expect(CameraDeviceDescription.DeviceType.discoveryTypes(includesDuoTypes: false) == base)
        let withDuo = CameraDeviceDescription.DeviceType.discoveryTypes(includesDuoTypes: true)
        #expect(
            withDuo
                == base + [CameraDeviceDescription.DeviceType.outerUltraWideType, CameraDeviceDescription.DeviceType.innerUltraWideType])
        // No virtual device type is ever asked for.
        #expect(!withDuo.contains(.builtInTripleCamera))
        #expect(!withDuo.contains(.builtInDualWideCamera))
    }

    @Test(arguments: [
        (AVCaptureDevice.Position.back, CameraDeviceDescription.Position.back),
        (.front, .front),
        (.unspecified, .unspecified),
    ])
    func positions(position: AVCaptureDevice.Position, expected: CameraDeviceDescription.Position) {
        #expect(CameraDeviceDescription.Position(position) == expected)
    }

    @Test(arguments: [
        (AVCaptureSession.InterruptionReason.videoDeviceNotAvailableInBackground, InterruptionReason.backgrounded),
        (.audioDeviceInUseByAnotherClient, .inUseElsewhere),
        (.videoDeviceInUseByAnotherClient, .inUseElsewhere),
        (.videoDeviceNotAvailableWithMultipleForegroundApps, .multitasking),
        (.videoDeviceNotAvailableDueToSystemPressure, .systemPressure),
    ])
    func interruptionReasons(reason: AVCaptureSession.InterruptionReason, expected: InterruptionReason) {
        #expect(InterruptionReason(reason) == expected)
    }

    @Test func unknownInterruptionReasonsAreOther() {
        #expect(InterruptionReason(nil) == .other)
        // Sensitive content mitigation (iOS 26) and a value from a later iOS.
        #expect(InterruptionReason(AVCaptureSession.InterruptionReason(rawValue: 6)) == .other)
        #expect(InterruptionReason(AVCaptureSession.InterruptionReason(rawValue: 99)) == .other)
    }

    @Test(arguments: [
        (ProcessInfo.ThermalState.nominal, HeatLevel.nominal),
        (.fair, .fair),
        (.serious, .serious),
        (.critical, .critical),
    ])
    func thermalStates(state: ProcessInfo.ThermalState, expected: HeatLevel) {
        #expect(HeatLevel(state) == expected)
    }

    @Test func unknownThermalStateIsSeriousWithoutPausing() throws {
        let future = try #require(ProcessInfo.ThermalState(rawValue: 99))
        #expect(HeatLevel(future) == .serious)
        #expect(!HeatLevel(future).requiresPause)
    }

    @Test func previewSourceHoldsTheSession() {
        let session = AVCaptureSession()
        #expect(CaptureSessionPreviewSource(session: session).session === session)
    }

    @MainActor
    @Test func connectingALayerShowsTheSessionOnce() {
        let session = AVCaptureSession()
        let source = CaptureSessionPreviewSource(session: session)
        let layer = AVCaptureVideoPreviewLayer()
        source.connect(layer)
        #expect(layer.session === session)
        // Connecting the same layer again keeps the session and has no camera to rotate for.
        source.connect(layer)
        #expect(layer.session === session)
        #expect(source.rotation.captureAngle == nil)
    }

    @MainActor
    @Test func viewfinderPointsNeedALayerWithASize() throws {
        let source = CaptureSessionPreviewSource(session: AVCaptureSession())
        #expect(source.devicePoint(forViewfinderPoint: .center) == nil)
        let layer = AVCaptureVideoPreviewLayer()
        source.connect(layer)
        #expect(source.devicePoint(forViewfinderPoint: .center) == nil)
        layer.bounds = CGRect(x: 0, y: 0, width: 300, height: 400)
        // Without a camera connection the layer has no rotation to undo; the result is still a
        // point inside the camera's 0-to-1 frame. The real mapping is a device check.
        let point = try #require(source.devicePoint(forViewfinderPoint: FramePoint(x: 0.25, y: 0.75)))
        #expect((0...1).contains(point.x) && (0...1).contains(point.y))
    }
}

struct CaptureReadinessTests {
    @Test(arguments: [
        (AVCapturePhotoOutput.CaptureReadiness.ready, CaptureReadiness.ready),
        (.sessionNotRunning, .sessionNotRunning),
        (.notReadyMomentarily, .notReady),
        (.notReadyWaitingForCapture, .notReady),
        (.notReadyWaitingForProcessing, .notReady),
    ])
    func mapsSystemValues(value: AVCapturePhotoOutput.CaptureReadiness, expected: CaptureReadiness) {
        #expect(CaptureReadiness(value) == expected)
    }

    @Test func readyAtOnce() async throws {
        #expect(try await CaptureReadiness.waitUntilReady(timeout: 600, interval: 0.001) { .ready })
    }

    /// The timeout is far longer than the test can take, so a slow CI runner can't make it give
    /// up early (issue #59: with 5 s, the test failed intermittently while the other tests kept
    /// every thread busy). The ready answer comes on the fourth read whatever the timing.
    @Test func waitsUntilReady() async throws {
        let reads = Counter()
        let ready = try await CaptureReadiness.waitUntilReady(timeout: 600, interval: 0.001) {
            await reads.next() < 3 ? .notReady : .ready
        }
        #expect(ready)
        #expect(await reads.value == 4)
    }

    @Test func givesUpAfterTheTimeout() async throws {
        #expect(try await !CaptureReadiness.waitUntilReady(timeout: 0.01, interval: 0.002) { .notReady })
    }

    @Test func stopsWhenTheSessionIsntRunning() async {
        await #expect(throws: CaptureError.notRunning) {
            try await CaptureReadiness.waitUntilReady(timeout: 600, interval: 0.001) { .sessionNotRunning }
        }
    }
}

/// Counts calls across concurrency domains.
actor Counter {
    private(set) var value = 0

    /// Returns the count before this call, then increments it.
    func next() -> Int {
        defer { value += 1 }
        return value
    }
}

struct VideoStabilizationMappingTests {
    @Test(arguments: [
        (VideoStabilization.off, AVCaptureVideoStabilizationMode.off), (.standard, .standard), (.cinematic, .cinematic),
        (.cinematicExtended, .cinematicExtended), (.cinematicExtendedEnhanced, .cinematicExtendedEnhanced),
    ])
    func eachLevelIsOneMode(level: VideoStabilization, mode: AVCaptureVideoStabilizationMode) {
        #expect(level.captureMode == mode)
        #expect(VideoStabilization(mode) == level)
    }

    @Test(arguments: [AVCaptureVideoStabilizationMode.auto, .previewOptimized, .lowLatency])
    func aModeTheAppNeverAsksForHasNoLevel(mode: AVCaptureVideoStabilizationMode) {
        #expect(VideoStabilization(mode) == nil)
    }

    /// Two files recorded at once are described with the stronger level, and a mode without a name
    /// leaves it to the plan.
    @Test func whatIsReportedIsTheStrongest() {
        #expect(VideoStabilization.reported([.standard, .cinematic]) == .cinematic)
        #expect(VideoStabilization.reported([.off]) == .off)
        #expect(VideoStabilization.reported([.off, .lowLatency]) == nil)
        #expect(VideoStabilization.reported([]) == nil)
    }
}
