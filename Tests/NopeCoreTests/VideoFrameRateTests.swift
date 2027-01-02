import Foundation
import Testing

@testable import NopeCore

/// Whole frame rates and television's fractions (issue #22).
struct VideoFrameRateTests {
    @Test(arguments: [
        (.fps23_98, 24, 24_000, 23.976024, "23.98"), (.fps29_97, 30, 30_000, 29.970030, "29.97"),
        (.fps59_94, 60, 60_000, 59.940060, "59.94"),
    ] as [(VideoFrameRate, Int, Int, Double, String)])
    func aBroadcastRateIsAnExactFraction(rate: VideoFrameRate, counted: Int, units: Int, perSecond: Double, name: String) {
        #expect(rate.isBroadcast && rate.countedFrames == counted)
        #expect(rate.unitsPerSecond == units && rate.unitsPerFrame == 1001)
        #expect(abs(rate.framesPerSecond - perSecond) < 1e-6)
        #expect(rate.description == name)
    }

    @Test func aWholeRateIsItsNumber() {
        let rate: VideoFrameRate = 25
        #expect(rate == VideoFrameRate(25) && !rate.isBroadcast && rate.countedFrames == 25)
        #expect(rate.unitsPerSecond == 25 && rate.unitsPerFrame == 1 && rate.framesPerSecond == 25)
        #expect("\(rate)" == "25")
    }

    @Test func aNumberThatIsNoRateIsBroughtIntoRange() {
        #expect(VideoFrameRate(0) == 1 && VideoFrameRate(-30) == 1)
        #expect(VideoFrameRate(.max) == 1000)
    }

    @Test func broadcastRatesLieJustBelowTheWholeOnes() {
        let rates: [VideoFrameRate] = [60, .fps59_94, 30, 25, .fps29_97, 24, .fps23_98]
        #expect(rates.sorted() == [.fps23_98, 24, 25, .fps29_97, 30, .fps59_94, 60])
        #expect(Set(rates).count == rates.count && VideoFrameRate.fps29_97 != 30)
    }

    /// Numbers are left out only at 29.97 and 59.94.
    @Test func onlyTwoRatesUseDropFrameTimecode() {
        let rates = VideoFrameRate.broadcastRates + [24, 30, 60]
        #expect(rates.filter(\.usesDropFrameTimecode) == [.fps29_97, .fps59_94])
    }
}
