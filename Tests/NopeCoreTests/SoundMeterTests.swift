import Foundation
import Testing

@testable import NopeCore

/// The level meter's numbers: decibels, peak hold, the clip mark and the bar's length.
struct SoundMeterTests {
    private let start = ContinuousClock.now

    @Test func aMagnitudeBecomesDecibelsBelowFullScale() {
        #expect(SoundLevels.decibels(1) == 0)
        #expect(abs(SoundLevels.decibels(0.5) - -6.02) < 0.01)
        #expect(SoundLevels.decibels(0) == SoundLevels.silence)
        #expect(SoundLevels.decibels(1e-9) == SoundLevels.silence)
    }

    @Test func levelsStayInTheirRange() {
        let levels = SoundLevels(peaks: [.nan, -500, -20, 3], isClipping: false)
        #expect(levels.peaks == [SoundLevels.silence, SoundLevels.silence, -20, 0])
    }

    @Test func thePeakLineHoldsForTwoSeconds() {
        var meter = SoundMeter()
        #expect(meter.channels.isEmpty && meter.loudness == .normal)
        meter.show(SoundLevels(peaks: [-20, -30], isClipping: false), at: start)
        meter.show(SoundLevels(peaks: [-40, -25], isClipping: false), at: start + .milliseconds(1900))
        #expect(meter.channels.map(\.level) == [-40, -25])
        #expect(meter.channels.map(\.held) == [-20, -25], "the second bar got louder")
        meter.show(SoundLevels(peaks: [-40, -50], isClipping: false), at: start + .seconds(2))
        #expect(meter.channels.map(\.held) == [-40, -25], "only the first line is two seconds old")
    }

    @Test func otherChannelsStartNewBars() {
        var meter = SoundMeter()
        meter.show(SoundLevels(peaks: [-10], isClipping: false), at: start)
        meter.show(SoundLevels(peaks: [-40, -41], isClipping: false), at: start)
        #expect(meter.channels.map(\.held) == [-40, -41])
        meter.show(SoundLevels(peaks: [-40, -15, -30, -50], isClipping: false), at: start)
        #expect(meter.channels.map(\.level) == [-15], "more than two channels show one bar of the loudest")
    }

    @Test func theClipMarkStaysUntilCleared() {
        var meter = SoundMeter()
        meter.show(SoundLevels(peaks: [0], isClipping: true), at: start)
        meter.show(SoundLevels(peaks: [-50], isClipping: false), at: start + .seconds(60))
        #expect(meter.isClipped && meter.loudness == .clipping)
        meter.clearClipping()
        #expect(!meter.isClipped && meter.loudness == .normal)
        meter.show(SoundLevels(peaks: [-50, SoundMeter.mark], isClipping: false), at: start)
        #expect(meter.loudness == .loud)
    }

    @Test func aMeterCanStartWithLevels() {
        let meter = SoundMeter(levels: SoundLevels(peaks: [-3], isClipping: true))
        #expect(meter.channels.map(\.level) == [-3] && meter.isClipped)
    }

    @Test(arguments: [(-120.0, 0.0), (-60, 0), (-30, 0.5), (-12, 0.8), (0, 1), (5, 1)])
    func aLevelFallsOnTheBar(level: Double, fraction: Double) {
        #expect(abs(SoundMeter.fraction(of: level) - fraction) < 0.0001)
    }
}
