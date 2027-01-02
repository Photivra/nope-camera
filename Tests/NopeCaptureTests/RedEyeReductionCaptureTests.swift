import AVFoundation
import NopeCore
import Testing

@testable import NopeCapture

/// Red-eye reduction of flash photos (`CaptureRequest.reducesRedEye`, new in 1.3): every photo's
/// settings say whether it is wanted, so the camera never decides. It is on only for a processed
/// photo whose request allows it, where the photo output supports it; never for Bayer RAW and
/// never for a bracket.
struct RedEyeReductionCaptureTests {
    // MARK: - The plan

    @Test func aPlanAllowsItOnlyWhenToldToAndKeepsItsChoice() throws {
        for plan in try ShutterSoundCaptureTests.plans() {
            #expect(!plan.reducesRedEye, "a plan doesn't allow it unless told to, as a request doesn't")
            let allowing = plan.allowingRedEyeReduction(true)
            #expect(allowing.reducesRedEye)
            #expect(allowing != plan)
            #expect(allowing.allowingRedEyeReduction(false) == plan)
            // Through the camera, the silence, the lens stabilization and the flash.
            #expect(allowing.forCamera("wide").reducesRedEye)
            #expect(allowing.askingForSilence(false).reducesRedEye)
            #expect(allowing.askingForLensStabilization(true).reducesRedEye)
            #expect(CapturePolicy.photoSettings(allowing, flashMode: .on).reducesRedEye)
            #expect(!CapturePolicy.photoSettings(plan, flashMode: .on).reducesRedEye)
            // Nothing else changes.
            #expect(allowing.switches == plan.switches && allowing.silent == plan.silent && allowing.deviceID == plan.deviceID)
            #expect(allowing.rawPixelFormat == plan.rawPixelFormat && allowing.processedFormat == plan.processedFormat)
            #expect(allowing.stabilizesLens == plan.stabilizesLens)
        }
    }

    // MARK: - A photo's settings

    /// On only where the plan allows it, the photo is processed and the output supports it.
    @Test(arguments: [false, true], [false, true])
    func aPhotoAsksOnlyWhereAllowedProcessedAndSupported(allows: Bool, supported: Bool) throws {
        for plan in try ShutterSoundCaptureTests.plans() {
            let asking = plan.allowingRedEyeReduction(allows)
            let expected = allows && supported && plan.rawPixelFormat == nil
            #expect(PhotoSettingsFactory.reducesRedEye(asking, supported: supported) == expected, "\(plan)")
            let settings = PhotoSettingsFactory.makeSettings(
                for: asking, maxPhotoDimensions: nil, redEyeReductionSupported: supported)
            #expect(settings.isAutoRedEyeReductionEnabled == expected, "\(plan)")
        }
    }

    /// Without the output's answer, and without a request that allows it, the settings say no:
    /// the camera's own default is never left in place.
    @Test func aPhotoSaysNoByDefault() throws {
        for plan in try ShutterSoundCaptureTests.plans() {
            #expect(!PhotoSettingsFactory.makeSettings(for: plan, maxPhotoDimensions: nil).isAutoRedEyeReductionEnabled)
            #expect(
                !PhotoSettingsFactory.makeSettings(for: plan.allowingRedEyeReduction(true), maxPhotoDimensions: nil)
                    .isAutoRedEyeReductionEnabled)
        }
    }

    @Test func aBracketNeverAsks() throws {
        for plan in try ShutterSoundCaptureTests.plans() {
            let settings = PhotoSettingsFactory.makeBracketSettings(
                for: plan.allowingRedEyeReduction(true), frames: ShutterSoundCaptureTests.frames, maxPhotoDimensions: nil,
                lensStabilizationSupported: false)
            #expect(!settings.isAutoRedEyeReductionEnabled, "\(plan)")
        }
    }

    // MARK: - The backend

    /// The request's choice reaches the hardware's plan for a photo, and the session it was
    /// started with still matches: nothing is reconfigured.
    @Test(arguments: [false, true])
    func theBackendPassesTheRequestsChoiceToTheHardware(allows: Bool) async throws {
        let hardware = FakeHardware(cameras: [ManualCaptureBackendTests.manualCamera])
        let backend = AVFoundationCaptureBackendTests.makeBackend(hardware)
        let lens = try await AVFoundationCaptureBackendTests.lens(backend, "wide")
        try await backend.startSession(CaptureRequest(lens: lens, preference: .bayerRAWWhereAvailable))
        let request = CaptureRequest(lens: lens, reducesRedEye: allows, preference: .bayerRAWWhereAvailable)
        _ = try await backend.capturePhoto(request)
        let plans = await hardware.plans
        #expect(plans.count == 1)
        #expect(plans.allSatisfy { $0.reducesRedEye == allows })
        #expect(await hardware.configurations.count == 1)
        #expect(await hardware.configurations.allSatisfy { !$0.photoSettings.reducesRedEye })
    }
}
