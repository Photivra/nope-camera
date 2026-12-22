import Foundation
import Testing

@testable import NopeCore

/// The copies' development options (decision 210; decision 211, item A12): every amount is kept
/// in its range at both ends, as made and as changed, and the neutral options turn every step off.
struct DevelopmentOptionsTests {
    @Test func theNeutralOptionsTurnEveryStepOff() {
        let neutral = DevelopmentOptions.neutral
        #expect(neutral.luminanceNoiseReduction == 0 && neutral.colorNoiseReduction == 0 && neutral.sharpness == 0)
        #expect(!neutral.lensCorrection)
        #expect(neutral.detail == 0 && neutral.moireReduction == 0)
        #expect(neutral.localContrast == 0 && neutral.localToneMapping == 0)
        #expect(neutral.toneCurveAmount == 0)
        #expect(neutral.isNeutral)
        var sharpened = neutral
        sharpened.sharpness = 0.5
        #expect(!sharpened.isNeutral)
        var curved = neutral
        curved.toneCurveAmount = 1
        #expect(!curved.isNeutral)
    }

    @Test func eachAmountIsKeptInItsRangeWhenMade() {
        let low = DevelopmentOptions(
            luminanceNoiseReduction: -1, colorNoiseReduction: -1, sharpness: -1, lensCorrection: false, detail: -1,
            moireReduction: -1, localContrast: -1, localToneMapping: -1, toneCurveAmount: -1, look: .none)
        #expect(low == .neutral)
        let high = DevelopmentOptions(
            luminanceNoiseReduction: 2, colorNoiseReduction: 2, sharpness: 2, lensCorrection: true, detail: 5,
            moireReduction: 2, localContrast: 2, localToneMapping: 2, toneCurveAmount: 2, look: .none)
        #expect(high.luminanceNoiseReduction == 1 && high.colorNoiseReduction == 1 && high.sharpness == 1)
        #expect(high.detail == DevelopmentOptions.maximumDetail)
        #expect(high.moireReduction == 1 && high.localContrast == 1 && high.localToneMapping == 1)
        #expect(high.toneCurveAmount == 1)
        let middle = DevelopmentOptions(
            luminanceNoiseReduction: 0.5, colorNoiseReduction: 0.5, sharpness: 0.5, lensCorrection: true, detail: 0.5,
            moireReduction: 0.5, localContrast: 0.5, localToneMapping: 0.5, toneCurveAmount: 0.5, look: .none)
        #expect(middle.sharpness == 0.5 && middle.detail == 0.5 && middle.lensCorrection)
        #expect(middle.toneCurveAmount == 0.5)
        let notANumber = DevelopmentOptions(
            luminanceNoiseReduction: .nan, colorNoiseReduction: 0, sharpness: 0, lensCorrection: false, detail: .nan,
            moireReduction: 0, localContrast: 0, localToneMapping: 0, toneCurveAmount: .nan, look: .none)
        #expect(notANumber == .neutral)
    }

    @Test func eachAmountIsKeptInItsRangeWhenChanged() {
        var options = DevelopmentOptions.neutral
        options.luminanceNoiseReduction = 2
        options.colorNoiseReduction = -1
        options.sharpness = 3
        options.detail = 9
        options.moireReduction = -2
        options.localContrast = 1.5
        options.localToneMapping = 0.25
        options.toneCurveAmount = 4
        #expect(options.toneCurveAmount == 1)
        options.toneCurveAmount = -4
        #expect(options.toneCurveAmount == 0)
        options.toneCurveAmount = 0.5
        #expect(options.toneCurveAmount == 0.5)
        #expect(options.luminanceNoiseReduction == 1)
        #expect(options.colorNoiseReduction == 0)
        #expect(options.sharpness == 1)
        #expect(options.detail == DevelopmentOptions.maximumDetail)
        #expect(options.moireReduction == 0)
        #expect(options.localContrast == 1)
        #expect(options.localToneMapping == 0.25)
    }
}
