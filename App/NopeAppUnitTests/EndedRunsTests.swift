import NopeCore
import Testing

@testable import NopeUI

/// Which ended run a mode card still shows, and what clears it (issue #275).
@MainActor
struct EndedRunsTests {
    /// A burst with a summary.
    private let burst = BurstResult(end: .stopped, saved: 12, start: .held, duration: .seconds(4.2), rate: 2.6)

    /// A series that stopped by itself.
    private let interval = IntervalResult(end: .batteryLow, taken: 5)

    /// An astro run that finished.
    private let astro = BurstResult(end: .limitReached, saved: 20)

    /// A saved exposure bracket.
    private var savedBracket: CaptureStatus {
        let frame = BracketFramePlan(
            number: 1, requestedOffset: 0, offset: 0, frame: BracketFrame(iso: 100, exposureDuration: 0.01),
            limitingFrameNumber: nil)
        let place = BracketPlace(type: .exposure, frame: frame, count: 3, offsets: [0, -1, 1], order: .meteredFirst)
        let photo = SavedPhoto(formats: [.raw], isProcessedFallback: false, signature: .signed, metadata: [:], bracket: place)
        return .savedBracket([photo, photo, photo])
    }

    /// Every end at once.
    private func all() -> EndedRuns {
        var ended = EndedRuns()
        ended.burstEnded(burst)
        _ = ended.intervalEnded(interval)
        ended.astroEnded(astro)
        ended.captureChanged(to: savedBracket, focusRun: nil)
        return ended
    }

    /// Which ends show: burst, interval, astro, bracket.
    private func shown(_ ended: EndedRuns) -> [Bool] {
        [ended.burst != nil, ended.interval != nil, ended.astro != nil, ended.bracket != nil]
    }

    @Test func endsWithSomethingToSayAreKept() {
        let ended = all()
        #expect(ended.burst == burst)
        #expect(ended.interval == interval)
        #expect(ended.astro == astro)
        #expect(ended.bracket == .saved(count: 3, offsets: [0, -1, 1]))
        #expect(shown(EndedRuns()) == [false, false, false, false])
    }

    @Test func endsWithNothingToSayAndNewRunsClearTheirOwnCard() {
        var ended = all()
        ended.burstEnded(BurstResult(end: .stopped, saved: 1, start: .held))
        #expect(shown(ended) == [false, true, true, true], "one photo is a photo")
        #expect(ended.intervalEnded(IntervalResult(end: .finished, taken: 10)) == nil)
        #expect(shown(ended) == [false, false, true, true])
        ended.astroEnded(BurstResult(end: .stopped, saved: 3))
        #expect(shown(ended) == [false, false, false, true])
        ended = all()
        ended.burstEnded(nil)
        #expect(ended.intervalEnded(nil) == nil)
        ended.astroEnded(nil)
        ended.captureChanged(to: .capturing, focusRun: nil)
        #expect(shown(ended) == [false, false, false, false])
    }

    @Test func theIntervalsMessageIsReturnedForVoiceOver() {
        var ended = EndedRuns()
        #expect(ended.intervalEnded(interval) == ModeCardText.intervalEndMessage(interval))
    }

    /// The guard's burst shows although it is too short for a summary, and only when it is the
    /// camera's last one.
    @Test func aWatchBurstEndedForALostLinkIsKept() {
        let short = BurstResult(end: .stopped, saved: 1)
        var ended = EndedRuns()
        ended.watchBurstEnded(nil, lastBurst: nil)
        ended.watchBurstEnded(short, lastBurst: burst)
        #expect(ended.burst == nil)
        ended.watchBurstEnded(short, lastBurst: short)
        #expect(ended.burst == short)
    }

    @Test func theNextActionClears() {
        var ended = all()
        ended.photoStarted(isBurstPhoto: true)
        #expect(shown(ended) == [true, true, true, true])
        ended.photoStarted(isBurstPhoto: false)
        #expect(shown(ended) == [false, true, true, true])
        ended = all()
        ended.driveModeChanged()
        #expect(shown(ended) == [false, false, true, false])
        ended = all()
        ended.bracketChanged()
        #expect(shown(ended) == [true, true, true, false])
        ended.intervalChanged()
        #expect(shown(ended) == [true, false, true, false])
        ended.astroChanged()
        #expect(shown(ended) == [true, false, false, false])
        ended = all()
        ended.clear()
        #expect(shown(ended) == [false, false, false, false])
    }
}
