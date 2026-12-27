import AVFoundation
import NopeCore
import Testing

@testable import NopeCapture

/// Decision 211, item A7 (the camera's geometric distortion correction) and question 9 (the
/// signed source type), as decided by the maintainer on 2026-12-19: what the request asks for,
/// what the session and the photo plan carry, and what a delivered photo reports.
struct DistortionAndSourceTypeTests {
    /// A lens with Bayer RAW whose camera lets apps turn the correction off.
    static let rawLens = Lens(id: "ultra", kind: .ultraWide, bayerRAWFormat: "bgg4", distortionCorrection: .turnedOff)
    /// A lens without Bayer RAW whose camera lets apps turn the correction off.
    static let switchable = Lens(id: "front", kind: .front, bayerRAWFormat: nil, distortionCorrection: .turnedOff)
    /// A lens without Bayer RAW whose camera offers no switch.
    static let fixed = Lens(id: "tele", kind: .telephoto, bayerRAWFormat: nil, distortionCorrection: .notSwitchable)

    /// The session configuration of a request.
    static func session(_ lens: Lens, correctsDistortion: Bool, options: CaptureOptions = TestConfiguration.capture)
        throws -> SessionConfiguration
    {
        try #require(
            CapturePolicy.sessionConfiguration(
                for: CaptureRequest(lens: lens, correctsDistortion: correctsDistortion, preference: options.preference),
                options: options))
    }

    // MARK: - Distortion correction (A7)

    /// The correction is on only for a processed photo, on a lens with the switch, when asked.
    @Test(arguments: [false, true])
    func theCorrectionFollowsTheRequestOnlyWhereItCanApply(isOn: Bool) {
        let preference = CapturePreference.bayerRAWWhereAvailable
        #expect(CapturePolicy.correctsDistortion(for: CaptureRequest(lens: Self.switchable, correctsDistortion: isOn, preference: preference)) == isOn)
        #expect(!CapturePolicy.correctsDistortion(for: CaptureRequest(lens: Self.fixed, correctsDistortion: isOn, preference: preference)))
        #expect(!CapturePolicy.correctsDistortion(for: CaptureRequest(lens: Self.rawLens, correctsDistortion: isOn, preference: preference)))
        // A lens with Bayer RAW that an app captures processed follows the request too.
        #expect(
            CapturePolicy.correctsDistortion(
                for: CaptureRequest(lens: Self.rawLens, correctsDistortion: isOn, preference: .processedAlways)) == isOn)
        // A diagnostic request never asks for it.
        #expect(!CaptureRequest(lens: Self.switchable, format: .processedFallback(.heif)).correctsDistortion)
    }

    /// With the correction on, the session and the photo plan carry it, and nothing else changes;
    /// with it off, the session is 1.1.0's.
    @Test func aProcessedSessionCarriesTheCorrection() throws {
        let off = try Self.session(Self.switchable, correctsDistortion: false)
        #expect(off.switches == .leastProcessing)
        #expect(off.photoSettings.switches == .leastProcessing)
        let on = try Self.session(Self.switchable, correctsDistortion: true)
        #expect(on.switches.geometricDistortionCorrection)
        #expect(on.photoSettings.switches.geometricDistortionCorrection)
        #expect(on.switches == ProcessingSwitches.leastProcessing.correctingDistortion(true))
        #expect(on.photoSettings == off.photoSettings.withSwitches(ProcessingSwitches.leastProcessing.correctingDistortion(true)))
        #expect(on.deviceID == off.deviceID)
        #expect(on.maxPhotoDimensions == off.maxPhotoDimensions)
        #expect(on != off)
    }

    /// A lens without the switch, and every Bayer RAW session, are configured the same whatever
    /// is asked for: so the DNG and its lens correction instructions don't change with the
    /// setting, and the camera isn't reconfigured.
    @Test func aBayerRAWSessionAndALensWithoutTheSwitchIgnoreIt() throws {
        #expect(try Self.session(Self.fixed, correctsDistortion: true) == Self.session(Self.fixed, correctsDistortion: false))
        let rawOn = try Self.session(Self.rawLens, correctsDistortion: true)
        #expect(rawOn == (try Self.session(Self.rawLens, correctsDistortion: false)))
        #expect(rawOn.switches == .bayerRAWSession)
        #expect(!rawOn.photoSettings.switches.geometricDistortionCorrection)
    }

    /// The copy keeps every other switch.
    @Test(arguments: [false, true])
    func correctingDistortionChangesOnlyThatSwitch(isOn: Bool) {
        let switches = ProcessingSwitches.bayerRAWSession.correctingDistortion(isOn)
        #expect(switches.geometricDistortionCorrection == isOn)
        #expect(switches.correctingDistortion(false) == .bayerRAWSession)
    }

    /// The backend configures the hardware with the request's correction, and a photo asked for
    /// with the same request is taken; one asked for with the other value is refused until the
    /// camera is started again.
    @Test func theBackendConfiguresTheCorrection() async throws {
        let hardware = FakeHardware(cameras: [camera("tele", .telephoto, raw: [], hevc: true, distortionSwitch: true)])
        let backend = AVFoundationCaptureBackendTests.makeBackend(hardware)
        let lens = try await AVFoundationCaptureBackendTests.lens(backend, "tele")
        #expect(lens.distortionCorrection == .turnedOff)
        let on = CaptureRequest(lens: lens, correctsDistortion: true, preference: backend.capturePreference)
        try await backend.startSession(on)
        #expect(await hardware.configurations.last?.switches.geometricDistortionCorrection == true)
        _ = try await backend.capturePhoto(on)
        let off = CaptureRequest(lens: lens, correctsDistortion: false, preference: backend.capturePreference)
        await #expect(throws: CaptureError.notRunning) { try await backend.capturePhoto(off) }
        try await backend.startSession(off)
        #expect(await hardware.configurations.last?.switches.geometricDistortionCorrection == false)
        // No metadata records the setting: the hardware writes both photos with the same plan,
        // and each photo's own settings differ in nothing a file carries.
        _ = try await backend.capturePhoto(off)
        let plans = await hardware.plans
        let metadataPlans = await hardware.metadataPlans
        #expect(metadataPlans.count == 2 && metadataPlans[0] == metadataPlans[1])
        #expect(plans.count == 2 && plans[0].withSwitches(plans[1].switches) == plans[1])
        #expect(plans[0].switches.correctingDistortion(false) == plans[1].switches)
    }

    // MARK: - The source type (question 9)

    /// Only a processed plan at balanced or quality may merge frames; Bayer RAW never does.
    @Test(arguments: CaptureQuality.allCases)
    func aProcessedPlanMayMergeFramesAboveSpeed(quality: CaptureQuality) throws {
        let options = CaptureOptionsMappingTests.options(processed: CaptureOptionsMappingTests.processed(quality: quality))
        let processed = try #require(CapturePolicy.photoSettings(for: .processedFallback(.heif), options: options))
        #expect(CapturePolicy.mayMergeFrames(processed) == (quality != .speed))
        let raw = try #require(CapturePolicy.photoSettings(for: .bayerRAW(pixelFormat: "bgg4"), options: options))
        #expect(!CapturePolicy.mayMergeFrames(raw))
    }

    /// A photo and a bracket report what their capture asked for: a processed photo at balanced
    /// or quality may merge frames; at speed, and on a lens with Bayer RAW, it doesn't. Photivra
    /// Nope Camera's options (1.1.0's, at speed) never give a photo that may.
    @Test(arguments: CaptureQuality.allCases, CapturePreference.allCases)
    func theBackendReportsWhetherAPhotoMayMergeFrames(quality: CaptureQuality, preference: CapturePreference) async throws {
        let hardware = FakeHardware(cameras: AVFoundationCaptureBackendTests.cameras)
        let backend = AVFoundationCaptureBackend(
            hardware: hardware, authorization: FakeAuthorization(current: .authorized, afterRequest: .authorized),
            capture: CaptureOptionsMappingTests.options(
                processed: CaptureOptionsMappingTests.processed(quality: quality), preference: preference))
        for id in ["wide", "tele"] {
            let lens = try #require(await backend.deviceCapabilities().lens(withID: id))
            let request = CaptureRequest(lens: lens, preference: backend.capturePreference)
            try await backend.startSession(request)
            let expected = !request.format.isBayerRAW && quality != .speed
            #expect(try await backend.capturePhoto(request).mayMergeFrames == expected)
            let bracket = try await backend.captureBracket(request, frames: [BracketFrame(iso: 100, exposureDuration: 0.01)])
            #expect(bracket.map(\.mayMergeFrames) == [expected])
        }
    }
}

extension PhotoSettingsPlan {
    /// The same plan with other switches, for comparing plans in tests.
    ///
    /// - Parameter switches: The switches.
    /// - Returns: The plan with ``switches`` replaced.
    func withSwitches(_ switches: ProcessingSwitches) -> PhotoSettingsPlan {
        PhotoSettingsPlan(
            rawPixelFormat: rawPixelFormat, processedFormat: processedFormat, switches: switches, deviceID: deviceID,
            silent: silent)
    }
}
