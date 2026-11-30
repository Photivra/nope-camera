import AVFoundation
import NopeCore
import Testing

@testable import NopeCapture

/// Shutter Sound in the photo settings (issue #128; docs/plans/1.1.0.md, 3.3): the factory asks
/// for silence exactly when the photo asks for it and the photo output supports it, for single
/// photos, bracket settings and the comparison photo; it never sets suppression where it isn't
/// supported, which `AVCapturePhotoOutput.h` says throws an `NSInvalidArgumentException`.
struct ShutterSoundCaptureTests {
    /// Every combination of the photo's request (silent or not) and the output's support.
    static let combinations: [(Bool, Bool)] = [
        (true, true), (true, false), (false, true), (false, false),
    ]

    /// A RAW plan, a HEIF plan and a JPEG plan, as the session plans them.
    static func plans() throws -> [PhotoSettingsPlan] {
        [
            try #require(CapturePolicy.photoSettings(for: .bayerRAW(pixelFormat: "bgg4"))),
            try #require(CapturePolicy.photoSettings(for: .processedFallback(.heif))),
            try #require(CapturePolicy.photoSettings(for: .processedFallback(.jpeg))),
        ]
    }

    /// The bracket's frames.
    static let frames = [BracketFrame(iso: 100, exposureDuration: 0.01), BracketFrame(iso: 200, exposureDuration: 0.02)]

    @Test(arguments: combinations)
    func theDecisionIsSilenceAndSupportTogether(silent: Bool, supported: Bool) {
        let plan = PhotoSettingsPlan(rawPixelFormat: nil, processedFormat: .heif, switches: .leastProcessing, silent: silent)
        #expect(PhotoSettingsFactory.suppressesShutterSound(plan, supported: supported) == (silent && supported))
    }

    @Test(arguments: combinations)
    func aSinglePhotoSuppressesTheSoundOnlyWhereAskedAndSupported(silent: Bool, supported: Bool) throws {
        for plan in try Self.plans() {
            let settings = PhotoSettingsFactory.makeSettings(
                for: plan.askingForSilence(silent), maxPhotoDimensions: nil, shutterSoundSuppressionSupported: supported)
            #expect(settings.isShutterSoundSuppressionEnabled == (silent && supported), "\(plan)")
        }
    }

    @Test(arguments: combinations)
    func everyFrameOfABracketSuppressesTheSoundOnlyWhereAskedAndSupported(silent: Bool, supported: Bool) throws {
        for plan in try Self.plans() {
            let settings = PhotoSettingsFactory.makeBracketSettings(
                for: plan.askingForSilence(silent), frames: Self.frames, maxPhotoDimensions: nil,
                shutterSoundSuppressionSupported: supported)
            #expect(settings.isShutterSoundSuppressionEnabled == (silent && supported), "\(plan)")
        }
    }

    @Test(arguments: combinations)
    func theComparisonPhotoFollowsTheRequest(silent: Bool, supported: Bool) {
        for lens in [Lens(id: "wide", kind: .wide, bayerRAWFormat: "bgg4"), Lens(id: "front", kind: .front, bayerRAWFormat: nil)] {
            let plan = CapturePolicy.comparisonPlan(for: CaptureRequest(lens: lens, silent: silent))
            #expect(plan.silent == silent)
            let settings = PhotoSettingsFactory.makeSettings(
                for: plan, maxPhotoDimensions: nil, shutterSoundSuppressionSupported: supported)
            #expect(settings.isShutterSoundSuppressionEnabled == (silent && supported))
        }
    }

    @Test func withoutTheOutputsAnswerNothingIsSuppressed() throws {
        // The default is the one that can never throw: suppression stays off.
        for plan in try Self.plans() {
            #expect(plan.silent)
            #expect(!PhotoSettingsFactory.makeSettings(for: plan, maxPhotoDimensions: nil).isShutterSoundSuppressionEnabled)
            #expect(
                !PhotoSettingsFactory.makeBracketSettings(for: plan, frames: Self.frames, maxPhotoDimensions: nil)
                    .isShutterSoundSuppressionEnabled)
        }
    }

    @Test func aPlanKeepsItsSilenceThroughTheCameraAndTheFlash() throws {
        let plan = try #require(CapturePolicy.photoSettings(for: .bayerRAW(pixelFormat: "bgg4")))
        #expect(plan.silent, "a plan asks for silence unless told otherwise, as a request does")
        for silent in [true, false] {
            let asked = plan.askingForSilence(silent)
            #expect(asked.silent == silent)
            #expect(asked.forCamera("wide").silent == silent)
            #expect(CapturePolicy.photoSettings(asked, flashMode: .on).silent == silent)
            // Nothing else changes.
            #expect(asked.rawPixelFormat == plan.rawPixelFormat)
            #expect(asked.processedFormat == plan.processedFormat)
            #expect(asked.switches == plan.switches)
            #expect(asked.deviceID == plan.deviceID)
        }
    }

    @Test func theSessionIsNeverConfiguredBySilence() throws {
        // A change applies from the next photo: the session's configuration is the same either
        // way, so a capture with either choice matches the running session.
        let lens = Lens(id: "wide", kind: .wide, bayerRAWFormat: "bgg4")
        let silent = try #require(CapturePolicy.sessionConfiguration(for: CaptureRequest(lens: lens, silent: true)))
        let sound = try #require(CapturePolicy.sessionConfiguration(for: CaptureRequest(lens: lens, silent: false)))
        #expect(silent == sound)
    }
}
