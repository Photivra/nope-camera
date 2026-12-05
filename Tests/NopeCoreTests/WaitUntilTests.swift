import Foundation
import Testing

/// The tests' wait helpers end when their condition never holds (issue #199), so a test that
/// waits for something that doesn't happen fails instead of hanging the run.
@Suite(.timeLimit(.minutes(1)))
@MainActor
struct WaitUntilTests {
    @Test func aConditionThatNeverHoldsEndsTheWait() async {
        let clock = ContinuousClock()
        let start = clock.now
        var checks = 0
        await waitUntil {
            checks += 1
            return false
        }
        // 10,000 yields and 500 sleeps of 10 ms: about five seconds, more on a busy runner.
        #expect(clock.now - start < .seconds(40))
        #expect(checks == 10_500)
    }

    @Test func aConditionThatHoldsEndsTheWaitAtOnce() async {
        var checks = 0
        await waitUntil {
            checks += 1
            return true
        }
        #expect(checks == 1)
    }

    @Test func waitOrFailReportsAConditionThatNeverHolds() async {
        await withKnownIssue {
            await waitOrFail("a condition that never holds") { false }
        }
    }
}
