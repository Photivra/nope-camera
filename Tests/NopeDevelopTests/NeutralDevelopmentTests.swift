@testable import NopeCore
import Testing

@testable import NopeDevelop

/// The decoder settings behind "turns off noise reduction, sharpening and local tone mapping"
/// for the HEIF and JPEG copies (issue #1, "Formats"), and an app's own development options
/// (decision 210). A fake decoder records what is set; the opt-in test with a camera DNG
/// (`ImageIOTests.ToneCurveTests`) reads the same values back from Core Image's own filter.
struct NeutralDevelopmentTests {
    /// A decoder whose settings all start away from neutral.
    final class FakeDecoder: RAWDecoderOptions {
        let isLuminanceNoiseReductionSupported: Bool
        var luminanceNoiseReductionAmount: Float = 0.5
        let isColorNoiseReductionSupported: Bool
        var colorNoiseReductionAmount: Float = 0.5
        let isSharpnessSupported: Bool
        var sharpnessAmount: Float = 0.5
        let isContrastSupported: Bool
        var contrastAmount: Float = 0.5
        let isDetailSupported: Bool
        var detailAmount: Float = 0.5
        let isMoireReductionSupported: Bool
        var moireReductionAmount: Float = 0.5
        let isLocalToneMapSupported: Bool
        var localToneMapAmount: Float = 0.5
        let isLensCorrectionSupported: Bool
        var isLensCorrectionEnabled = true
        var boostAmount: Float = 0.5

        init(supportsEverything: Bool) {
            isLuminanceNoiseReductionSupported = supportsEverything
            isColorNoiseReductionSupported = supportsEverything
            isSharpnessSupported = supportsEverything
            isContrastSupported = supportsEverything
            isDetailSupported = supportsEverything
            isMoireReductionSupported = supportsEverything
            isLocalToneMapSupported = supportsEverything
            isLensCorrectionSupported = supportsEverything
        }
    }

    /// Every step on, at amounts no decoder has by default.
    static let everyStepOn = DevelopmentOptions(
        luminanceNoiseReduction: 0.25, colorNoiseReduction: 0.75, sharpness: 1, lensCorrection: true, detail: 0.5,
        moireReduction: 0.125, localContrast: 0.375, localToneMapping: 0.625, toneCurveAmount: 0.875,
        look: .none)

    /// Each copy's tone curve amount reaches `boostAmount`: 0, 1 and a value between.
    @Test(arguments: [0.0, 0.5, 1])
    func everyProcessingStepIsOffWhereTheDecoderOffersIt(toneCurveAmount: Double) {
        let decoder = FakeDecoder(supportsEverything: true)
        NeutralDevelopment.apply(to: decoder, toneCurveAmount: toneCurveAmount, options: .neutral)
        #expect(decoder.luminanceNoiseReductionAmount == 0)
        #expect(decoder.colorNoiseReductionAmount == 0)
        #expect(decoder.sharpnessAmount == 0)
        #expect(decoder.contrastAmount == 0)
        #expect(decoder.detailAmount == 0)
        #expect(decoder.moireReductionAmount == 0)
        #expect(decoder.localToneMapAmount == 0)
        #expect(!decoder.isLensCorrectionEnabled)
        #expect(decoder.boostAmount == Float(toneCurveAmount))
    }

    @Test func settingsTheDecoderDoesNotOfferAreLeftAlone() {
        let decoder = FakeDecoder(supportsEverything: false)
        NeutralDevelopment.apply(to: decoder, toneCurveAmount: 0, options: Self.everyStepOn)
        #expect(decoder.luminanceNoiseReductionAmount == 0.5)
        #expect(decoder.colorNoiseReductionAmount == 0.5)
        #expect(decoder.sharpnessAmount == 0.5)
        #expect(decoder.contrastAmount == 0.5)
        #expect(decoder.detailAmount == 0.5)
        #expect(decoder.moireReductionAmount == 0.5)
        #expect(decoder.localToneMapAmount == 0.5)
        #expect(decoder.isLensCorrectionEnabled)
        #expect(decoder.boostAmount == 0)
    }

    /// An app's amounts reach the decoder, each to its own setting; lens correction follows its
    /// switch, on and off; the tone follows the copy's tone curve amount.
    @Test(arguments: [0.0, 1])
    func anAppsOptionsReachTheDecoder(toneCurveAmount: Double) {
        let decoder = FakeDecoder(supportsEverything: true)
        NeutralDevelopment.apply(to: decoder, toneCurveAmount: toneCurveAmount, options: Self.everyStepOn)
        #expect(decoder.luminanceNoiseReductionAmount == 0.25)
        #expect(decoder.colorNoiseReductionAmount == 0.75)
        #expect(decoder.sharpnessAmount == 1)
        #expect(decoder.detailAmount == 0.5)
        #expect(decoder.moireReductionAmount == 0.125)
        #expect(decoder.contrastAmount == 0.375)
        #expect(decoder.localToneMapAmount == 0.625)
        #expect(decoder.isLensCorrectionEnabled)
        #expect(decoder.boostAmount == Float(toneCurveAmount))

        var lensOnly = DevelopmentOptions.neutral
        lensOnly.lensCorrection = true
        let other = FakeDecoder(supportsEverything: true)
        other.isLensCorrectionEnabled = false
        NeutralDevelopment.apply(to: other, toneCurveAmount: toneCurveAmount, options: lensOnly)
        #expect(other.isLensCorrectionEnabled)
        #expect(other.sharpnessAmount == 0 && other.luminanceNoiseReductionAmount == 0)
    }

    /// The neutral options set the values of 1.1.0's development, without its tone curve (issue
    /// #353): every step 0 or off, and `boostAmount` 0.
    @Test func theNeutralOptionsTurnEveryStepAndTheCurveOff() {
        let decoder = FakeDecoder(supportsEverything: true)
        let rendering = CopyRendering(DevelopmentOptions.neutral)
        NeutralDevelopment.apply(to: decoder, toneCurveAmount: rendering.toneCurveAmount, options: .neutral)
        let amounts = [
            decoder.luminanceNoiseReductionAmount, decoder.colorNoiseReductionAmount, decoder.sharpnessAmount,
            decoder.contrastAmount, decoder.detailAmount, decoder.moireReductionAmount, decoder.localToneMapAmount,
        ]
        #expect(amounts == [0, 0, 0, 0, 0, 0, 0])
        #expect(!decoder.isLensCorrectionEnabled)
        #expect(decoder.boostAmount == 0)
    }
}
