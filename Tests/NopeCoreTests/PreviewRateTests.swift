import Foundation
import Testing

@_spi(NopeInternals) @testable import NopeCore

/// The viewfinder rate rule (plan 3.56, part 6).
struct PreviewRateRuleTests {
    static func rate(
        idle: Duration, series: Bool = false, control: Bool = false, heat: HeatLevel = .nominal, lowPower: Bool = false
    ) -> PreviewRate {
        PreviewRateRule.rate(idleFor: idle, isSeriesRunning: series, isControlInUse: control, heat: heat, isLowPowerMode: lowPower, timing: .test)
    }

    static func wait(
        idle: Duration, series: Bool = false, control: Bool = false, heat: HeatLevel = .nominal, lowPower: Bool = false
    ) -> Duration? {
        PreviewRateRule.timeUntilReduced(
            idleFor: idle, isSeriesRunning: series, isControlInUse: control, heat: heat, isLowPowerMode: lowPower, timing: .test)
    }

    @Test func theRateDropsAfterTheIdleDelay() {
        #expect(Self.rate(idle: .zero) == .full)
        #expect(Self.rate(idle: TimingOptions.test.previewIdleDelay - .milliseconds(1)) == .full)
        #expect(Self.rate(idle: TimingOptions.test.previewIdleDelay) == .reduced)
    }

    @Test func aSeriesOrAControlKeepsTheFullRate() {
        #expect(Self.rate(idle: .seconds(600), series: true) == .full)
        #expect(Self.rate(idle: .seconds(600), control: true) == .full)
        #expect(Self.rate(idle: .seconds(600), heat: .critical, lowPower: true) == .reduced)
    }

    @Test(arguments: [(HeatLevel.serious, false), (.critical, false), (.nominal, true), (.fair, true)])
    func heatOrLowPowerLowersTheRateSooner(heat: HeatLevel, lowPower: Bool) {
        #expect(Self.rate(idle: TimingOptions.test.constrainedPreviewIdleDelay, heat: heat, lowPower: lowPower) == .reduced)
        #expect(Self.rate(idle: TimingOptions.test.constrainedPreviewIdleDelay, heat: .fair) == .full)
        #expect(TimingOptions.test.constrainedPreviewIdleDelay < TimingOptions.test.previewIdleDelay)
    }

    @Test func theWaitIsWhatIsLeftOfTheDelay() {
        #expect(Self.wait(idle: .seconds(4)) == TimingOptions.test.previewIdleDelay - .seconds(4))
        #expect(Self.wait(idle: .seconds(1), lowPower: true) == TimingOptions.test.constrainedPreviewIdleDelay - .seconds(1))
        #expect(Self.wait(idle: TimingOptions.test.previewIdleDelay) == nil)
        #expect(Self.wait(idle: .zero, series: true) == nil)
        #expect(Self.wait(idle: .zero, control: true) == nil)
    }
}
