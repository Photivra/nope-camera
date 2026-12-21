import Foundation
import Testing

@_spi(NopeInternals) @testable import NopeCore

/// Issue #150: the Live Activity's stale date for each phase, its last count when out of date,
/// and the coordinator sending the stale date with each start and update
/// (docs/design/release-1.1.md, 21.2).
@MainActor
struct LiveActivityStaleTests {
    typealias Content = LiveActivityContent

    /// When the content is sent in these tests.
    static let sent = Date(timeIntervalSince1970: 1_800_000_000)

    /// The margin after the next expected change: 30 s, provisional until device check 23.
    static let margin = TimingOptions.test.liveActivityStaleMarginSeconds

    // MARK: - The stale date, by phase

    @Test func theProvisionalAndDecidedValues() {
        #expect(TimingOptions.test.liveActivityStaleMarginSeconds == 30)
        #expect(TimingOptions.test.liveActivitySavingStaleSeconds == 60)
        // Decision 66: ten minutes after the app left the screen.
        #expect(TimingOptions.test.liveActivityUnattendedStaleSeconds == 600)
    }

    @Test func aCountdownGoesOutOfDateAfterItsEnd() {
        let end = Self.sent.addingTimeInterval(10)
        let countdown = Content(kind: .timer, phase: .countingDown, countdownEnd: end)
        #expect(countdown.staleDate(sentAt: Self.sent, nextChange: nil, changeSeconds: 0, leftScreenAt: nil, timing: .test) == end.addingTimeInterval(Self.margin))
        // Without an end (it always has one), from when it was sent.
        let bare = Content(kind: .astro, phase: .countingDown, total: 20)
        #expect(bare.staleDate(sentAt: Self.sent, nextChange: nil, changeSeconds: 0, leftScreenAt: nil, timing: .test) == Self.sent.addingTimeInterval(Self.margin))
    }

    @Test func aRunningSeriesGoesOutOfDateOneChangeAfterTheNextUpdateOrAfterTheNextPhoto() {
        let running = Content(kind: .interval, phase: .running, taken: 3, total: 10)
        let nextUpdate = Self.sent.addingTimeInterval(TimingOptions.test.liveActivityMinimumUpdateInterval)
        // Between photos of a series five minutes apart.
        #expect(
            running.staleDate(
                sentAt: Self.sent, nextChange: Self.sent.addingTimeInterval(300), changeSeconds: 300, leftScreenAt: nil, timing: .test)
                == nextUpdate.addingTimeInterval(300 + Self.margin))
        // During a long exposure of 60 s: its end and its save.
        #expect(
            running.staleDate(sentAt: Self.sent, nextChange: Self.sent.addingTimeInterval(65), changeSeconds: 65, leftScreenAt: nil, timing: .test)
                == nextUpdate.addingTimeInterval(65 + Self.margin))
        // A burst's frames, each 1 s and 5 s to save.
        let burst = Content(kind: .burst, phase: .running, taken: 4)
        #expect(
            burst.staleDate(sentAt: Self.sent, nextChange: Self.sent.addingTimeInterval(6), changeSeconds: 6, leftScreenAt: nil, timing: .test)
                == nextUpdate.addingTimeInterval(6 + Self.margin))
        #expect(burst.staleDate(sentAt: Self.sent, nextChange: nil, changeSeconds: 6, leftScreenAt: nil, timing: .test) == nextUpdate.addingTimeInterval(6 + Self.margin))
        // A next change later than one change after the next update decides.
        #expect(
            running.staleDate(sentAt: Self.sent, nextChange: Self.sent.addingTimeInterval(600), changeSeconds: 6, leftScreenAt: nil, timing: .test)
                == Self.sent.addingTimeInterval(600 + Self.margin))
    }

    @Test func aThirtySecondSeriesWithASkippedUpdateStaysCurrent() {
        // Review F1: photos every 30 s, sent at 0 s; the photo just before 30 s is a change of
        // the counts alone within the minimum interval, so it is skipped and never sent; the next
        // update goes with the photo at about 60 s. The content must still be current then.
        let interval = 30.0
        let running = Content(kind: .interval, phase: .running, taken: 1, total: 100)
        let stale = running.staleDate(
            sentAt: Self.sent, nextChange: Self.sent.addingTimeInterval(interval), changeSeconds: interval, leftScreenAt: nil, timing: .test)
        let skipped = Self.sent.addingTimeInterval(interval - 0.1)
        #expect(skipped.timeIntervalSince(Self.sent) < TimingOptions.test.liveActivityMinimumUpdateInterval, "skipped")
        let nextSent = skipped.addingTimeInterval(interval)
        #expect((stale ?? .distantPast) > nextSent, "still current when the next update is sent")
        #expect((stale ?? .distantPast) > nextSent.addingTimeInterval(Self.margin - 1))
    }

    @Test func theChangePeriodIsTheSeriesIntervalOrOneFrame() async {
        let tests = LiveActivityTests()
        let model = await tests.makeModel(sleep: { _ in try await Task.sleep(for: .seconds(3600)) })
        // The lens's longest exposure (1 s) and the save allowance (5 s).
        #expect(model.liveActivityChangeSeconds == 6)
        await tests.startInterval(model)
        #expect(model.liveActivityChangeSeconds == 60, "the series' interval")
        await model.send(.manual(.stopInterval))
    }

    @Test func savingGoesOutOfDateAMinuteAfterEachUpdate() {
        let saving = Content(kind: .burst, phase: .saving, taken: 12, saved: 7)
        let left = Self.sent.addingTimeInterval(-100)
        #expect(saving.staleDate(sentAt: Self.sent, nextChange: nil, changeSeconds: 0, leftScreenAt: left, timing: .test) == Self.sent.addingTimeInterval(60))
    }

    @Test func aPausedSeriesThatStopsAfterATimeGoesOutOfDateAfterItsEnd() {
        let time = Self.sent.addingTimeInterval(-600)...Self.sent.addingTimeInterval(3600)
        let paused = Content(kind: .interval, phase: .paused, taken: 42, seriesTime: time)
        #expect(
            paused.staleDate(sentAt: Self.sent, nextChange: nil, changeSeconds: 0, leftScreenAt: Self.sent, timing: .test)
                == time.upperBound.addingTimeInterval(Self.margin))
    }

    @Test func aPausedSeriesWithASetNumberAndSavingPausedGoOutOfDateTenMinutesAfterTheAppLeft() {
        let left = Self.sent.addingTimeInterval(-120)
        for content in [
            Content(kind: .interval, phase: .paused, taken: 42, total: 120),
            Content(kind: .astro, phase: .paused, taken: 6, total: 20, saved: 6),
            Content(kind: .astro, phase: .savingPaused, taken: 9, total: 20, saved: 6),
        ] {
            #expect(content.staleDate(sentAt: Self.sent, nextChange: nil, changeSeconds: 0, leftScreenAt: left, timing: .test) == left.addingTimeInterval(600))
            // Still on screen (the camera paused): from when it was sent.
            #expect(content.staleDate(sentAt: Self.sent, nextChange: nil, changeSeconds: 0, leftScreenAt: nil, timing: .test) == Self.sent.addingTimeInterval(600))
        }
    }

    @Test func anEndedRunHasNoStaleDate() {
        for phase in [Content.Phase.finished, .stopped, .failed] {
            let content = Content(kind: .burst, phase: phase, taken: 3, saved: 3)
            #expect(content.staleDate(sentAt: Self.sent, nextChange: Self.sent, changeSeconds: 6, leftScreenAt: Self.sent, timing: .test) == nil)
        }
    }

    @Test func theStaleDateIsNeverBeforeTheNextExpectedChangeWhileOneIsExpected() {
        let next = Self.sent.addingTimeInterval(45)
        let left = Self.sent.addingTimeInterval(-30)
        for kind in Content.Kind.allCases {
            for phase in Content.Phase.allCases {
                let content = Content(
                    kind: kind, phase: phase, taken: 2, total: 5, saved: 1,
                    countdownEnd: phase == .countingDown ? next : nil)
                let stale = content.staleDate(sentAt: Self.sent, nextChange: next, changeSeconds: 6, leftScreenAt: left, timing: .test)
                guard !content.hasEnded else {
                    #expect(stale == nil)
                    continue
                }
                let date = stale ?? .distantPast
                #expect(date > Self.sent, "\(kind) \(phase): never nil while something is expected")
                if phase == .countingDown || phase == .running { #expect(date > next, "\(kind) \(phase)") }
            }
        }
    }

    // MARK: - The last count

    @Test func theLastCountForEachKindAndPhase() {
        // A series with a set number of photos (string 195).
        #expect(Content(kind: .interval, phase: .running, taken: 12, total: 120).staleCountLine == .photosTakenOf(taken: 12, total: 120))
        #expect(Content(kind: .interval, phase: .paused, taken: 42, total: 120).staleCountLine == .photosTakenOf(taken: 42, total: 120))
        // A series that stops after a time, and a burst (196).
        let time = Self.sent...Self.sent.addingTimeInterval(60)
        #expect(Content(kind: .interval, phase: .paused, taken: 108, seriesTime: time).staleCountLine == .photosTaken(108))
        #expect(Content(kind: .interval, phase: .running, taken: 4).staleCountLine == .photosTaken(4), "no set number")
        #expect(Content(kind: .burst, phase: .running, taken: 9).staleCountLine == .photosTaken(9))
        // An astro run and a focus bracket (197).
        #expect(Content(kind: .astro, phase: .running, taken: 4, total: 20).staleCountLine == .framesTaken(taken: 4, total: 20))
        #expect(Content(kind: .focusBracket, phase: .paused, taken: 3, total: 12).staleCountLine == .framesTaken(taken: 3, total: 12))
        #expect(Content(kind: .astro, phase: .running, taken: 4).staleCountLine == .framesTaken(taken: 4, total: 4))
        // Saving (198).
        #expect(Content(kind: .burst, phase: .saving, taken: 12, saved: 7).staleCountLine == .photosSaved(saved: 7, taken: 12))
        #expect(
            Content(kind: .astro, phase: .savingPaused, taken: 9, total: 20, saved: 6).staleCountLine
                == .photosSaved(saved: 6, taken: 9))
        // A self-timer or a start delay that had saved nothing (199).
        #expect(Content(kind: .timer, phase: .countingDown).staleCountLine == .noPhotoSaved)
        #expect(Content(kind: .timer, phase: .running, taken: 1).staleCountLine == .noPhotoSaved)
        #expect(Content(kind: .timer, phase: .saving, taken: 1).staleCountLine == .noPhotoSaved)
        #expect(Content(kind: .astro, phase: .countingDown, total: 20).staleCountLine == .noPhotoSaved)
        #expect(Content(kind: .focusBracket, phase: .countingDown, total: 12).staleCountLine == .noPhotoSaved)
        // An ended run has none.
        #expect(Content(kind: .burst, phase: .finished, taken: 3, saved: 3).staleCountLine == nil)
    }

    // MARK: - The next expected change

    @Test func theNextChangeIsTheSeriesNextPhotoOrThePhotoBeingTaken() async {
        let tests = LiveActivityTests()
        let model = await tests.makeModel(sleep: { _ in try await Task.sleep(for: .seconds(3600)) })
        let now = Date()
        // Nothing scheduled: the photo being taken, at the lens's longest exposure (1 s) and the
        // save allowance (5 s).
        #expect(model.liveActivityNextChange(at: now) == now.addingTimeInterval(6))
        // An interval series a minute apart: its next photo.
        await tests.startInterval(model)
        let next = model.liveActivityNextChange(at: Date())
        let expected = Date().addingTimeInterval(60)
        #expect(abs(next.timeIntervalSince(expected)) < 5, "\(next) \(expected)")
        await model.send(.manual(.stopInterval))
    }

    // MARK: - The coordinator

    @Test func eachStartAndUpdateCarriesItsStaleDate() async {
        let ticker = Ticker()
        let model = await LiveActivityTests().makeModel(sleep: { _ in await ticker.sleep() })
        let presenter = FakeLiveActivities()
        let clock = FakeClock()
        let coordinator = LiveActivityTests().makeCoordinator(presenter: presenter, clock: clock)
        // A burst running in the foreground: the next update, one frame (1 s and 5 s to save),
        // then the margin.
        model.drive.beginBurst()
        coordinator.apply(model)
        #expect(presenter.staleDates == [clock.date.addingTimeInterval(30 + 6 + 30)])
        // Out of the foreground it is saving: a minute after each update.
        coordinator.isInForeground = false
        coordinator.apply(model)
        #expect(presenter.updates.last?.phase == .saving)
        #expect(presenter.staleDates.last == clock.date.addingTimeInterval(60))
        clock.advance(by: 20)
        model.drive.recordSaved()
        coordinator.apply(model)
        #expect(presenter.staleDates.last == clock.date.addingTimeInterval(60))
        // The final content has none (the fake records only starts and updates).
        model.drive.endBurst(.stopped)
        coordinator.apply(model)
        #expect(presenter.ends.count == 1)
        #expect(presenter.staleDates.count == 3)
    }

    @Test func leavingTheScreenSendsTheContentOnceMoreSoTheStaleDateCountsFromThen() async {
        let ticker = Ticker()
        let model = await LiveActivityTests().makeModel(sleep: { _ in await ticker.sleep() })
        let presenter = FakeLiveActivities()
        let clock = FakeClock()
        let coordinator = LiveActivityTests().makeCoordinator(presenter: presenter, clock: clock)
        model.drive.countdown.start(seconds: 10) {}
        coordinator.apply(model)
        #expect(presenter.started.count == 1)
        clock.advance(by: 2)
        coordinator.isInForeground = false
        coordinator.apply(model)
        // The countdown didn't change, but the app left: sent once more, and only once.
        #expect(presenter.updates.count == 1)
        coordinator.apply(model)
        #expect(presenter.updates.count == 1)
        // Back on screen and away again: once more.
        coordinator.isInForeground = true
        coordinator.apply(model)
        #expect(presenter.updates.count == 1, "nothing changed on screen")
        clock.advance(by: 1)
        coordinator.isInForeground = false
        coordinator.apply(model)
        #expect(presenter.updates.count == 2)
        model.drive.countdown.cancel()
    }

    @Test func aPausedSeriesWithASetNumberGoesOutOfDateTenMinutesAfterTheAppLeft() async {
        let model = await LiveActivityTests().makeModel(sleep: { _ in try await Task.sleep(for: .seconds(3600)) })
        let presenter = FakeLiveActivities()
        let clock = FakeClock()
        let coordinator = LiveActivityTests().makeCoordinator(presenter: presenter, clock: clock)
        await LiveActivityTests().startInterval(model)
        coordinator.apply(model)
        #expect(presenter.started.last?.phase == .running)
        clock.advance(by: 5)
        let left = clock.date
        coordinator.isInForeground = false
        coordinator.apply(model)
        #expect(presenter.updates.last?.phase == .paused)
        #expect(presenter.staleDates.last == left.addingTimeInterval(600))
        // A later update keeps counting from when the app left.
        clock.advance(by: 100)
        coordinator.isNightMode = true
        coordinator.apply(model)
        #expect(presenter.updates.last?.isNightMode == true)
        #expect(presenter.staleDates.last == left.addingTimeInterval(600))
        await model.send(.manual(.stopInterval))
    }

    @Test func theStaleDateIsWorkedOutAgainAfterAChangeOfTheClock() async {
        let presenter = FakeLiveActivities()
        let clock = FakeClock()
        let model2 = CameraModel(
            driveOptions: .test, timingOptions: .test, backend: ScriptedManualBackend(lenses: [ManualFixtures.wide]), saver: CameraModelTests.saver(),
            clock: clock.clock)
        await model2.send(.start)
        let coordinator = LiveActivityTests().makeCoordinator(presenter: presenter, clock: clock)
        model2.drive.countdown.start(seconds: 10) {}
        coordinator.apply(model2)
        let end = clock.date.addingTimeInterval(10)
        #expect(presenter.staleDates == [end.addingTimeInterval(Self.margin)])
        // The device's time moves an hour ahead: the countdown's end, and its stale date, follow.
        clock.moveDate(by: 3600)
        coordinator.clockChanged(model2)
        #expect(presenter.staleDates.last == end.addingTimeInterval(3600 + Self.margin))
        model2.drive.countdown.cancel()
    }
}
