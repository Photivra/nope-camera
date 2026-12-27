import AVFoundation
import NopeCore
import Testing

@testable import NopeCapture

/// Lens Stabilization for photos (`CaptureRequest.stabilizesLens`, new in 1.3): a photo that asks
/// is taken as a bracket of one frame with the lens held steady, only where the photo output
/// supports it and the flash is off; a bracket's frames are stabilized together; and the request's
/// choice reaches the hardware's plan without changing the session.
struct LensStabilizationCaptureTests {
    /// The camera's values at the moment of the photo, in the tests: ISO 400 at 1/30 s.
    static let iso = 400.0
    static let exposureDuration = 1.0 / 30.0

    /// The frame for a plan, with the camera's values above.
    static func frame(
        _ plan: PhotoSettingsPlan, supported: Bool = true, maxBracketedPhotoCount: Int = 3, iso: Double = iso,
        exposureDuration: Double = exposureDuration
    ) -> BracketFrame? {
        PhotoSettingsFactory.stabilizedFrame(
            for: plan, supported: supported, maxBracketedPhotoCount: maxBracketedPhotoCount, iso: iso,
            exposureDuration: exposureDuration)
    }

    // MARK: - The plan

    @Test func aPlanAsksOnlyWhenToldToAndKeepsItsChoice() throws {
        for plan in try ShutterSoundCaptureTests.plans() {
            #expect(!plan.stabilizesLens, "a plan doesn't ask unless told to, as a request doesn't")
            let asking = plan.askingForLensStabilization(true)
            #expect(asking.stabilizesLens)
            #expect(asking != plan)
            #expect(asking.askingForLensStabilization(false) == plan)
            // Through the camera, the silence and the flash.
            #expect(asking.forCamera("wide").stabilizesLens)
            #expect(asking.askingForSilence(false).stabilizesLens)
            #expect(CapturePolicy.photoSettings(asking, flashMode: .on).stabilizesLens)
            #expect(!CapturePolicy.photoSettings(plan, flashMode: .on).stabilizesLens)
            // Nothing else changes.
            #expect(asking.switches == plan.switches && asking.silent == plan.silent && asking.deviceID == plan.deviceID)
            #expect(asking.rawPixelFormat == plan.rawPixelFormat && asking.processedFormat == plan.processedFormat)
        }
    }

    // MARK: - A single photo

    @Test func aPhotoThatAsksIsOneFrameAtTheExposureInUse() throws {
        for plan in try ShutterSoundCaptureTests.plans() {
            let asking = plan.askingForLensStabilization(true)
            #expect(Self.frame(asking) == BracketFrame(iso: Self.iso, exposureDuration: Self.exposureDuration), "\(plan)")
            // A bracket of one is enough.
            #expect(Self.frame(asking, maxBracketedPhotoCount: 1) != nil)
        }
    }

    @Test func aPhotoIsPlainUnlessEveryConditionHolds() throws {
        for plan in try ShutterSoundCaptureTests.plans() {
            let asking = plan.askingForLensStabilization(true)
            #expect(Self.frame(plan) == nil, "the plan doesn't ask")
            #expect(Self.frame(asking, supported: false) == nil, "setting it where it isn't supported raises an exception")
            #expect(Self.frame(asking, maxBracketedPhotoCount: 0) == nil, "the output takes no bracket")
            // A bracket takes no flash, so a photo whose flash may fire is taken as before.
            for flash in [FlashMode.on, .auto] {
                #expect(Self.frame(CapturePolicy.photoSettings(asking, flashMode: flash)) == nil, "\(flash)")
            }
            #expect(Self.frame(CapturePolicy.photoSettings(asking, flashMode: .off)) != nil)
            // The camera's values must be numbers above zero.
            for value in [0, -1, Double.nan, .infinity] {
                #expect(Self.frame(asking, iso: value) == nil, "ISO \(value)")
                #expect(Self.frame(asking, exposureDuration: value) == nil, "shutter \(value)")
            }
        }
    }

    /// The settings the hardware makes from that frame: one frame, lens stabilization on, the same
    /// format and switches as a plain photo's.
    @Test func theSettingsOfAStabilizedPhotoAreABracketOfOne() throws {
        for plan in try ShutterSoundCaptureTests.plans() {
            let asking = plan.askingForLensStabilization(true)
            let frame = try #require(Self.frame(asking))
            let settings = PhotoSettingsFactory.makeBracketSettings(
                for: asking, frames: [frame], maxPhotoDimensions: nil, lensStabilizationSupported: true)
            #expect(settings.isLensStabilizationEnabled)
            #expect(settings.bracketedSettings.count == 1)
            let manual = try #require(settings.bracketedSettings.first as? AVCaptureManualExposureBracketedStillImageSettings)
            #expect(manual.iso == Float(Self.iso))
            #expect(abs(manual.exposureDuration.seconds - Self.exposureDuration) < 1e-9)
            let plain = PhotoSettingsFactory.makeSettings(for: plan, maxPhotoDimensions: nil)
            #expect(settings.rawPhotoPixelFormatType == plain.rawPhotoPixelFormatType)
            #expect(settings.photoQualityPrioritization == plain.photoQualityPrioritization)
            #expect(settings.isAutoContentAwareDistortionCorrectionEnabled == plain.isAutoContentAwareDistortionCorrectionEnabled)
            #expect(settings.isConstantColorEnabled == plain.isConstantColorEnabled)
        }
    }

    // MARK: - A bracket

    /// A bracket is stabilized when the app's options ask for it for brackets or the photo's
    /// request asks, and only where the output supports it.
    @Test(arguments: [false, true], [false, true])
    func aBracketIsStabilizedWhereTheOptionsOrTheRequestAsk(options: Bool, request: Bool) throws {
        let capture = CaptureOptionsMappingTests.options(stabilizesBrackets: options)
        for lens in [CaptureOptionsMappingTests.wide, CaptureOptionsMappingTests.tele] {
            let session = try CaptureOptionsMappingTests.session(lens, capture)
            let plan = session.photoSettings.askingForLensStabilization(request)
            for supported in [false, true] {
                let expected = (options || request) && supported
                #expect(PhotoSettingsFactory.stabilizesBracket(plan, supported: supported) == expected)
                let settings = PhotoSettingsFactory.makeBracketSettings(
                    for: plan, frames: ShutterSoundCaptureTests.frames, maxPhotoDimensions: nil,
                    lensStabilizationSupported: supported)
                #expect(settings.isLensStabilizationEnabled == expected)
            }
        }
    }

    // MARK: - The backend

    /// The request's choice reaches the hardware's plan for a photo and for a bracket, and the
    /// session it was started with still matches: nothing is reconfigured.
    @Test(arguments: [false, true])
    func theBackendPassesTheRequestsChoiceToTheHardware(asks: Bool) async throws {
        let hardware = FakeHardware(cameras: [ManualCaptureBackendTests.manualCamera])
        let backend = AVFoundationCaptureBackendTests.makeBackend(hardware)
        let lens = try await AVFoundationCaptureBackendTests.lens(backend, "wide")
        try await backend.startSession(CaptureRequest(lens: lens, preference: .bayerRAWWhereAvailable))
        let request = CaptureRequest(lens: lens, stabilizesLens: asks, preference: .bayerRAWWhereAvailable)
        _ = try await backend.capturePhoto(request)
        _ = try await backend.captureBracket(request, frames: ManualCaptureBackendTests.frames)
        let plans = await hardware.plans
        #expect(plans.count == 2)
        #expect(plans.allSatisfy { $0.stabilizesLens == asks })
        #expect(await hardware.configurations.count == 1)
        #expect(await hardware.configurations.allSatisfy { !$0.photoSettings.stabilizesLens })
    }
}
