import Testing

@testable import NopeUI

/// "Starting the camera…" shows only when a start of the camera lasts longer than a moment.
@MainActor
struct SlowStartTests {
    @Test func aStartThatLastsShowsTheMessage() async {
        let start = SlowStart(wait: .zero)
        #expect(!start.isSlow)
        await start.follow(isStarting: true)?.value
        #expect(start.isSlow)
        #expect(start.follow(isStarting: false) == nil)
        #expect(!start.isSlow, "the message leaves when the camera runs")
    }

    @Test func aStartThatEndsSoonerShowsNone() async {
        let start = SlowStart(wait: .seconds(3600))
        let wait = start.follow(isStarting: true)
        start.follow(isStarting: false)
        await wait?.value
        #expect(!start.isSlow)
    }

    /// The status is reported again while the camera is still starting: the wait isn't begun again.
    @Test func aStartReportedTwiceWaitsOnce() async {
        let start = SlowStart(wait: .zero)
        let wait = start.follow(isStarting: true)
        #expect(start.follow(isStarting: true) == wait)
        await wait?.value
        #expect(start.isSlow)
        #expect(start.follow(isStarting: true) == wait, "still the same start")
        #expect(start.isSlow)
    }

    @Test func aCameraThatIsNotStartingHasNothingToEnd() {
        let start = SlowStart()
        #expect(start.follow(isStarting: false) == nil)
        #expect(!start.isSlow)
        #expect(SlowStart.wait == .seconds(1))
    }

    /// The camera screen is gone before the wait ends: nothing is left to tell.
    @Test func aWaitOutlivesItsScreen() async {
        var start: SlowStart? = SlowStart(wait: .zero)
        let wait = start?.follow(isStarting: true)
        start = nil
        await wait?.value
    }
}
