import NopeCore
import Testing

@testable import NopeCapture

/// The iOS 26 fallbacks of the capture adapter's iOS 27 checks (issue #287). They are plain
/// values, so they are checked here on every iOS version, and the release's iOS 26 run
/// (docs/RELEASING.md) runs them where the fallback is the path taken.
struct OlderSystemFallbacksTests {
    @Test func autoBecomesTheCurrentValueAndTheOthersStay() {
        #expect(OlderSystemFallbacks.parameter(.auto) == .current)
        #expect(OlderSystemFallbacks.parameter(.current) == .current)
        #expect(OlderSystemFallbacks.parameter(.value(400)) == .value(400))
    }

    @Test func aCustomExposureNeedsAFixedISOAndDuration() throws {
        let fixed = try #require(OlderSystemFallbacks.customExposure(iso: .value(400), duration: .value(0.01)))
        #expect(fixed.iso == 400)
        #expect(fixed.seconds == 0.01)
        #expect(OlderSystemFallbacks.customExposure(iso: .auto, duration: .value(0.01)) == nil)
        #expect(OlderSystemFallbacks.customExposure(iso: .value(400), duration: .current) == nil)
    }

    @Test func withoutTheIOS27RangeTheApertureIsTheLenssFixedValue() {
        #expect(OlderSystemFallbacks.aperture(minimum: nil, maximum: nil, stops: [], lensAperture: 1.78) == .fixed(1.78))
        #expect(OlderSystemFallbacks.aperture(minimum: 2.8, maximum: nil, stops: [], lensAperture: 1.78) == .fixed(1.78))
        #expect(OlderSystemFallbacks.aperture(minimum: 0, maximum: 0, stops: [], lensAperture: 1.78) == .fixed(1.78))
        #expect(OlderSystemFallbacks.aperture(minimum: 4, maximum: 2, stops: [], lensAperture: 1.78) == .fixed(1.78))
    }

    @Test func theIOS27RangeIsUsedWhenValid() {
        let range = OlderSystemFallbacks.aperture(minimum: 1.4, maximum: 8, stops: [1.4, 2, 4, 8], lensAperture: 1.4)
        #expect(range == ApertureRange(minimumFNumber: 1.4, maximumFNumber: 8, recommendedStops: [1.4, 2, 4, 8]))
        let noStops = OlderSystemFallbacks.aperture(minimum: 1.8, maximum: 1.8, stops: [], lensAperture: 1.8)
        #expect(noStops == ApertureRange(minimumFNumber: 1.8, maximumFNumber: 1.8, recommendedStops: [1.8]))
    }

    /// iOS 26 has no `supportsExposureModeCustom(lensAperture:duration:iso:)`, so the adapter reports
    /// no priority modes there; manual exposure stays.
    @Test func onIOS26ManualExposureStaysAndThePriorityModesAreUnavailable() {
        let iOS26 = ManualControlSupport(
            customExposure: true, continuousAutoExposure: true, lockedExposure: true, shutterPriority: false,
            isoPriority: false, aperturePriority: false, exposureBiasRange: -8...8, continuousAutoFocus: true,
            lockedFocus: true, lensPositionFocus: true, customWhiteBalance: true, exposureRegion: true,
            focusPoint: true, exposurePoint: true, focusRangeRestriction: true)
        let capabilities = iOS26.capabilities
        #expect(capabilities.supportsManualExposure)
        #expect(!capabilities.supportsShutterPriority)
        #expect(!capabilities.supportsISOPriority)
        #expect(!capabilities.supportsAperturePriority)
    }
}
