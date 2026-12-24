import Testing

@testable import NopeUI

/// A camera notice is announced once, also when its view is rebuilt (issue #275).
@MainActor
struct NoticeArrivalsTests {
    /// The new view may appear before or after the old one leaves.
    @Test func aRebuiltNoticeIsNotNew() async {
        let arrivals = NoticeArrivals(rebuildTime: .zero)
        #expect(arrivals.appear("Hint"))
        #expect(!arrivals.appear("Hint"))
        await arrivals.leave("Hint").value
        #expect(!arrivals.appear("Hint"), "one view still shows it")

        let other = NoticeArrivals(rebuildTime: .zero)
        #expect(other.appear("Hint"))
        let wait = other.leave("Hint")
        #expect(!other.appear("Hint"), "within the rebuild time")
        await wait.value
        #expect(!other.appear("Hint"), "it was not forgotten")
    }

    @Test func aNoticeThatReturnsLaterIsNew() async {
        let arrivals = NoticeArrivals(rebuildTime: .zero)
        #expect(arrivals.appear("Hint"))
        #expect(arrivals.appear("Another hint"))
        await arrivals.leave("Hint").value
        #expect(arrivals.appear("Hint"))
        #expect(!arrivals.appear("Another hint"))
    }

    /// Two views show the notice and both leave: the first wait forgets it, the second finds it gone.
    @Test func aNoticeShownTwiceIsForgottenWhenBothViewsLeft() async {
        let arrivals = NoticeArrivals(rebuildTime: .zero)
        #expect(arrivals.appear("Hint"))
        #expect(!arrivals.appear("Hint"))
        let waits = [arrivals.leave("Hint"), arrivals.leave("Hint")]
        for wait in waits { await wait.value }
        #expect(arrivals.appear("Hint"))
    }

    @Test func aNoticeThatNeverAppearedLeavesNothing() async {
        let arrivals = NoticeArrivals(rebuildTime: .zero)
        await arrivals.leave("Hint").value
        #expect(arrivals.appear("Hint"))
        #expect(NoticeArrivals.rebuildTime == .milliseconds(500))
    }
}
