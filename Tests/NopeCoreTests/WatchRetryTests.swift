import Foundation
import Testing

@_spi(NopeInternals) @testable import NopeCore

/// The watch connects faster (issue #170; docs/design/release-1.1.md, 26.4): the watch asks again
/// on a schedule while it hasn't reached the camera, and the phone sends its status when the
/// watch becomes reachable.
@MainActor
struct WatchRetryTests {
    /// What `WCSession.sendMessageData` reports when the phone doesn't reply in time
    /// (`WCError.messageReplyTimedOut`); any error is handled the same way.
    struct ReplyTimedOut: Error {}

    /// A watch model on a fake clock, active, whose link fails until `answersFrom` requests were
    /// sent, then replies that the camera is ready.
    func makeRemote(answersFrom answer: Int = .max, clock: FakeClock) -> (WatchRemote, FakePhoneLink) {
        var count = 0
        let link = FakePhoneLink { _ in
            count += 1
            guard count >= answer else { throw ReplyTimedOut() }
            return WatchMessageCoding.encode(PhoneUpdate(status: .ready))
        }
        let remote = WatchRemote(link: link, clock: clock.clock)
        remote.isActive = true
        return (remote, link)
    }

    /// The seconds from the clock's start to each wake the asking asked for.
    func wakes(_ clock: FakeClock) -> [Double] {
        clock.requestedWakes.map { clock.seconds(at: $0) }
    }

    @Test func theScheduleIsOneTwoAndFourSecondsThenEveryFive() {
        var schedule = WatchRetrySchedule()
        let delays = (0..<6).map { _ in schedule.nextDelay() }
        #expect(delays == [.seconds(1), .seconds(2), .seconds(4), .seconds(5), .seconds(5), .seconds(5)])
        #expect(schedule.given == 6)
        #expect(WatchRetrySchedule() == WatchRetrySchedule())
    }

    @Test func aTimedOutRequestShowsConnectingAndIsAskedAgainOnTheSchedule() async {
        let clock = FakeClock()
        let (remote, link) = makeRemote(clock: clock)
        await remote.refresh()
        // A request that fails or times out is not the session reporting the phone unreachable.
        #expect(remote.display == .connecting)
        #expect(remote.asksAgain)
        let asking = Task { await remote.keepAsking() }
        for expected in 2...5 {
            await waitForSleeps(clock)
            clock.advanceToNextWake()
            await waitUntil { link.sent.count == expected }
            #expect(link.sent.count == expected)
        }
        #expect(wakes(clock).prefix(4) == [1, 3, 7, 12], "then every 5 seconds")
        #expect(wakes(clock).dropFirst(4).allSatisfy { $0 == 17 })
        #expect(remote.display == .connecting)
        asking.cancel()
        await asking.value
    }

    @Test func theAskingStopsWhenThePhoneAnswers() async {
        let clock = FakeClock()
        let (remote, link) = makeRemote(answersFrom: 2, clock: clock)
        let asking = Task { await remote.keepAsking() }
        await waitForSleeps(clock)
        clock.advanceToNextWake()
        await waitForSleeps(clock)
        clock.advanceToNextWake()
        await asking.value
        #expect(link.sent == [.requestStatus, .requestStatus])
        #expect(remote.display == .ready)
        #expect(!remote.asksAgain)
        #expect(clock.pendingSleeps == 0)
        // Nothing more is asked once the phone answered.
        await remote.keepAsking()
        #expect(link.sent.count == 2)
    }

    @Test func theAskingStopsWhenTheAppIsNoLongerActive() async {
        let clock = FakeClock()
        let (remote, link) = makeRemote(clock: clock)
        let asking = Task { await remote.keepAsking() }
        await waitForSleeps(clock)
        // The app becomes inactive, or the wrist goes down and the screen turns off: the scene is
        // inactive in both cases, so the interface clears `isActive`.
        remote.isActive = false
        #expect(!remote.asksAgain)
        clock.advanceToNextWake()
        await asking.value
        #expect(link.sent.isEmpty)
        // An inactive app doesn't start asking.
        await remote.keepAsking()
        #expect(link.sent.isEmpty)
        #expect(clock.pendingSleeps == 0)
    }

    @Test func theAskingStartsAgainFromTheFirstDelay() async {
        let clock = FakeClock()
        let (remote, link) = makeRemote(clock: clock)
        var asking = Task { await remote.keepAsking() }
        for expected in 1...2 {
            await waitForSleeps(clock)
            clock.advanceToNextWake()
            await waitUntil { link.sent.count == expected }
        }
        // The screen turns off and on again: a new schedule.
        await waitForSleeps(clock)
        asking.cancel()
        await asking.value
        asking = Task { await remote.keepAsking() }
        await waitForSleeps(clock)
        let start = clock.seconds(at: clock.now)
        clock.advanceToNextWake()
        await waitUntil { link.sent.count == 3 }
        #expect(clock.seconds(at: clock.now) - start == 1)
        asking.cancel()
        await asking.value
    }

    @Test func aCancelledAskingSendsNothingMore() async {
        let clock = FakeClock()
        let (remote, link) = makeRemote(clock: clock)
        let asking = Task { await remote.keepAsking() }
        await waitForSleeps(clock)
        asking.cancel()
        await asking.value
        clock.advance(by: 60)
        await settle()
        #expect(link.sent.isEmpty)
    }

    @Test func anUnreachablePhoneShowsTheWarningAndIsAskedAgainWithoutSending() async {
        let clock = FakeClock()
        let (remote, link) = makeRemote(answersFrom: 1, clock: clock)
        link.isPhoneReachable = false
        await remote.refresh()
        #expect(remote.display == .phoneNotReachable)
        #expect(remote.asksAgain)
        let asking = Task { await remote.keepAsking() }
        await waitForSleeps(clock)
        clock.advanceToNextWake()
        await waitForSleeps(clock)
        // Asked again, but nothing is sent while the session reports the phone unreachable.
        #expect(link.sent.isEmpty)
        #expect(remote.display == .phoneNotReachable)
        // The phone becomes reachable: the next request is answered.
        link.isPhoneReachable = true
        clock.advanceToNextWake()
        await asking.value
        #expect(link.sent == [.requestStatus])
        #expect(remote.display == .ready)
    }

    // MARK: - The end of the asking (decision 144 (a))

    @Test func theScheduleEndsAfterAboutThirtySeconds() {
        var schedule = WatchRetrySchedule()
        var delays: [Duration] = []
        while let delay = schedule.nextDelay() { delays.append(delay) }
        #expect(delays == [.seconds(1), .seconds(2), .seconds(4), .seconds(5), .seconds(5), .seconds(5), .seconds(5)])
        #expect(schedule.elapsed == .seconds(27))
        #expect(schedule.elapsed <= WatchRetrySchedule.askingTime)
        #expect(schedule.given == 7)
        #expect(schedule.nextDelay() == nil, "it stays ended")
        #expect(schedule.given == 7)
    }

    /// Runs the whole schedule against a phone that never answers, and returns when the asking
    /// has stopped.
    func runTheWholeSchedule(_ remote: WatchRemote, _ link: FakePhoneLink, _ clock: FakeClock) async {
        let asking = Task { await remote.keepAsking() }
        for expected in 1...7 {
            await waitForSleeps(clock)
            clock.advanceToNextWake()
            await waitUntil { link.sent.count == expected }
        }
        await asking.value
    }

    @Test func theAskingStopsAfterThirtySecondsAndShowsTryAgain() async {
        let clock = FakeClock()
        let (remote, link) = makeRemote(clock: clock)
        await remote.refresh()
        #expect(link.sent.count == 1)
        #expect(!remote.hasStoppedAsking)
        let asking = Task { await remote.keepAsking() }
        for expected in 2...8 {
            await waitForSleeps(clock)
            clock.advanceToNextWake()
            await waitUntil { link.sent.count == expected }
        }
        await asking.value
        #expect(wakes(clock) == [1, 3, 7, 12, 17, 22, 27], "no request after about 30 seconds")
        #expect(remote.hasStoppedAsking)
        #expect(!remote.asksAgain, "the interface's task ends")
        #expect(clock.pendingSleeps == 0, "no timer keeps running")
        #expect(remote.display == .connecting)
        // A new call asks nothing until something starts the asking again.
        await remote.keepAsking()
        clock.advance(by: 60)
        await settle()
        #expect(link.sent.count == 8)
    }

    @Test func tryAgainAsksAtOnceAndStartsTheAskingAgain() async {
        let clock = FakeClock()
        let (remote, link) = makeRemote(answersFrom: 9, clock: clock)
        await runTheWholeSchedule(remote, link, clock)
        #expect(remote.hasStoppedAsking)
        // Try Again: one request now, which still fails, so the asking starts again.
        await remote.tryAgain()
        #expect(link.sent.count == 8)
        #expect(!remote.hasStoppedAsking)
        #expect(remote.asksAgain)
        let asking = Task { await remote.keepAsking() }
        let start = clock.seconds(at: clock.now)
        await waitForSleeps(clock)
        clock.advanceToNextWake()
        await asking.value
        #expect(clock.seconds(at: clock.now) - start == 1, "from the schedule's first delay")
        #expect(link.sent.count == 9)
        #expect(remote.display == .ready)
        #expect(!remote.hasStoppedAsking)
    }

    @Test func tryAgainThatIsAnsweredShowsTheCamera() async {
        let clock = FakeClock()
        let (remote, link) = makeRemote(answersFrom: 8, clock: clock)
        await runTheWholeSchedule(remote, link, clock)
        #expect(remote.hasStoppedAsking)
        await remote.tryAgain()
        #expect(remote.display == .ready)
        #expect(!remote.hasStoppedAsking)
        #expect(!remote.asksAgain)
    }

    @Test func becomingActiveStartsTheAskingAgain() async {
        let clock = FakeClock()
        let (remote, link) = makeRemote(clock: clock)
        await runTheWholeSchedule(remote, link, clock)
        #expect(remote.hasStoppedAsking)
        remote.isActive = true
        #expect(remote.hasStoppedAsking, "staying active changes nothing")
        remote.isActive = false
        #expect(remote.hasStoppedAsking)
        remote.isActive = true
        #expect(!remote.hasStoppedAsking)
        #expect(remote.asksAgain)
    }

    @Test func thePhoneBecomingReachableStartsTheAskingAgain() async {
        let clock = FakeClock()
        let (remote, link) = makeRemote(clock: clock)
        await runTheWholeSchedule(remote, link, clock)
        #expect(remote.hasStoppedAsking)
        await remote.reachabilityChanged(isReachable: true)
        #expect(link.sent.count == 8, "asked at once")
        #expect(!remote.hasStoppedAsking)
        #expect(remote.asksAgain)
    }

    @Test func aMessageFromThePhoneEndsTheStop() async {
        let clock = FakeClock()
        let (remote, link) = makeRemote(clock: clock)
        await runTheWholeSchedule(remote, link, clock)
        #expect(remote.hasStoppedAsking)
        remote.receive(WatchMessageCoding.encode(PhoneUpdate(status: .ready)))
        #expect(!remote.hasStoppedAsking)
        #expect(remote.display == .ready)
    }

    // MARK: - The phone

    @Test func thePhoneSendsItsStatusWhenTheWatchBecomesReachableOnlyWhileServing() async {
        let model = await WatchTests().makeModel()
        let link = FakeWatchLink()
        let server = WatchCommandServer(model: model, inbox: ShortcutInbox(), link: link)
        // No camera screen serves the watch: nothing is sent.
        server.watchReachabilityChanged()
        await settle()
        #expect(link.sent.isEmpty)
        #expect(!server.isServing)
        let updates = Task { await server.sendStatusChanges() }
        await waitUntil { link.sent.count == 1 }
        #expect(server.isServing)
        // Reachable again: the same status is sent again, because the watch app may have just
        // started.
        server.watchReachabilityChanged()
        await waitUntil { link.sent.count == 2 }
        #expect(link.sent == [PhoneUpdate(status: .ready), PhoneUpdate(status: .ready)])
        // Not reachable: nothing is sent.
        link.isWatchReachable = false
        server.watchReachabilityChanged()
        await settle()
        #expect(link.sent.count == 2)
        updates.cancel()
        await updates.value
        #expect(!server.isServing)
        link.isWatchReachable = true
        server.watchReachabilityChanged()
        await settle()
        #expect(link.sent.count == 2)
    }
}
