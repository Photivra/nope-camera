import Foundation
import Testing

@testable import NopeCore

/// The viewfinder rate rule (plan 3.56, part 6).
struct PreviewRateRuleTests {
    static func rate(
        idle: Duration, series: Bool = false, control: Bool = false, heat: HeatLevel = .nominal, lowPower: Bool = false
    ) -> PreviewRate {
        PreviewRateRule.rate(idleFor: idle, isSeriesRunning: series, isControlInUse: control, heat: heat, isLowPowerMode: lowPower)
    }

    static func wait(
        idle: Duration, series: Bool = false, control: Bool = false, heat: HeatLevel = .nominal, lowPower: Bool = false
    ) -> Duration? {
        PreviewRateRule.timeUntilReduced(
            idleFor: idle, isSeriesRunning: series, isControlInUse: control, heat: heat, isLowPowerMode: lowPower)
    }

    @Test func theRateDropsAfterTheIdleDelay() {
        #expect(Self.rate(idle: .zero) == .full)
        #expect(Self.rate(idle: PreviewRateRule.idleDelay - .milliseconds(1)) == .full)
        #expect(Self.rate(idle: PreviewRateRule.idleDelay) == .reduced)
    }

    @Test func aSeriesOrAControlKeepsTheFullRate() {
        #expect(Self.rate(idle: .seconds(600), series: true) == .full)
        #expect(Self.rate(idle: .seconds(600), control: true) == .full)
        #expect(Self.rate(idle: .seconds(600), heat: .critical, lowPower: true) == .reduced)
    }

    @Test(arguments: [(HeatLevel.serious, false), (.critical, false), (.nominal, true), (.fair, true)])
    func heatOrLowPowerLowersTheRateSooner(heat: HeatLevel, lowPower: Bool) {
        #expect(Self.rate(idle: PreviewRateRule.constrainedIdleDelay, heat: heat, lowPower: lowPower) == .reduced)
        #expect(Self.rate(idle: PreviewRateRule.constrainedIdleDelay, heat: .fair) == .full)
        #expect(PreviewRateRule.constrainedIdleDelay < PreviewRateRule.idleDelay)
    }

    @Test func theWaitIsWhatIsLeftOfTheDelay() {
        #expect(Self.wait(idle: .seconds(4)) == PreviewRateRule.idleDelay - .seconds(4))
        #expect(Self.wait(idle: .seconds(1), lowPower: true) == PreviewRateRule.constrainedIdleDelay - .seconds(1))
        #expect(Self.wait(idle: PreviewRateRule.idleDelay) == nil)
        #expect(Self.wait(idle: .zero, series: true) == nil)
        #expect(Self.wait(idle: .zero, control: true) == nil)
    }
}
