import Foundation
import Testing

/// The tests' wait helpers end when their condition never holds (issue #199), so a test that
/// waits for something that doesn't happen fails instead of hanging the run. The tests pass small
/// bounds: a wait with the helpers' own bounds takes five seconds or more, and several times that
/// on a busy runner.
@Suite(.timeLimit(.minutes(1)))
@MainActor
struct WaitUntilTests {
    @Test func aConditionThatNeverHoldsEndsTheWait() async {
        let clock = ContinuousClock()
        let start = clock.now
        var checks = 0
        await waitUntil(yields: 50, sleeps: 3) {
            checks += 1
            return false
        }
        #expect(checks == 53, "one check before each yield and each sleep, then the wait ends")
        #expect(clock.now - start >= .milliseconds(30), "the three sleeps were on the clock")
    }

    @Test func aConditionThatHoldsEndsTheWaitAtOnce() async {
        var checks = 0
        await waitUntil {
            checks += 1
            return true
        }
        #expect(checks == 1)
    }

    @Test func aConditionThatComesToHoldEndsTheWaitThen() async {
        var checks = 0
        await waitUntil(yields: 50, sleeps: 3) {
            checks += 1
            return checks == 52
        }
        #expect(checks == 52, "it held at the second sleep's check, and wasn't checked again")
    }

    @Test func waitOrFailReportsAConditionThatNeverHolds() async {
        await withKnownIssue {
            await waitOrFail("a condition that never holds", yields: 50, sleeps: 3) { false }
        }
    }
}
