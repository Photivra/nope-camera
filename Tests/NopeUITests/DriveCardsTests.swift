import Foundation
import NopeCore
import Testing

@testable import NopeUI

/// Which mode card shows for each state of the drive modes, and the numbers on the cards
/// (docs/design/BUILD-SPEC.md, 3.5).
struct DriveCardsTests {
    /// The card for a state; every value not given is idle.
    private func card(
        mode: DriveMode = .single, countdown: Int? = nil, isCountdownToBurst: Bool = false, burst: BurstProgress? = nil,
        endedBurst: BurstResult? = nil, burstSpeed: BurstSpeed = .fast, interval: IntervalProgress? = nil,
        endedInterval: IntervalResult? = nil, isAstroOn: Bool = false, astroRun: AstroRun? = nil,
        estimate: AstroEstimate? = nil, endedAstro: BurstResult? = nil, showsControls: Bool = true
    ) -> ModeCardState? {
        ModeCardState.resolve(
            mode: mode, countdownRemaining: countdown, isCountdownToBurst: isCountdownToBurst, burst: burst, endedBurst: endedBurst, burstSpeed: burstSpeed,
            intervalProgress: interval,
            intervalSettings: .standard, endedInterval: endedInterval, isAstroOn: isAstroOn, astroRun: astroRun,
            astroStartDelay: .tenSeconds, astroEstimate: estimate, endedAstro: endedAstro, showsControls: showsControls)
    }

    /// Single has nothing to say or set; Timer's idle card names the delay and opens the
    /// Self-Timer sheet (issue #225).
    @Test func singleHasNoCardAndTimerHasAnIdleCard() {
        #expect(card(mode: .single) == nil)
        #expect(card(mode: .timer(.threeSeconds)) == .timerIdle(.threeSeconds))
        #expect(card(mode: .timer(.tenSeconds)) == .timerIdle(.tenSeconds))
        #expect(card(mode: .timer(.threeSeconds), showsControls: false) == nil, "the idle card hides in clean view")
        #expect(!ModeCardState.timerIdle(.threeSeconds).isRunning)
        // A countdown takes the idle card's place.
        #expect(card(mode: .timer(.threeSeconds), countdown: 2) == .timerCountdown(remaining: 2))
    }

    /// The Timer card's words (strings 441 to 443), and Stop's and Cancel's words and names
    /// (strings 440 and 449; decision 96 (a)).
    @MainActor
    @Test func timerCardAndStopWords() throws {
        #expect(ModeCardText.photoAfter(.threeSeconds) == "Photo after 3 seconds")
        #expect(ModeCardText.photoAfter(.tenSeconds) == "Photo after 10 seconds")
        #expect(ModeCardText.timerIdleDetail == "Press the shutter to start.")
        #expect(try FactWords.english(ModeCardText.timerSettings) == "Timer Settings")
        #expect(try FactWords.english(ModeCardText.stop) == "Stop")
        #expect(try FactWords.english(ModeCardText.cancel) == "Cancel")
        #expect(try FactWords.english(ModeCardText.stopInterval) == "Stop Interval")
        #expect(try FactWords.english(ModeCardText.stopBurst) == "Stop Burst")
        #expect(try FactWords.english(ModeCardText.stopFrames) == "Stop Frames")
        #expect(try FactWords.english(ModeCardText.cancelTimer) == "Cancel Timer")
    }

    /// The words of the Self-Timer and Burst sheets (strings 444 to 448).
    @MainActor
    @Test func modeOptionsWords() throws {
        #expect(try FactWords.english(ModeOptionsText.selfTimerTitle) == "Self-Timer")
        #expect(try FactWords.english(ModeOptionsText.delay) == "Delay")
        #expect(
            try FactWords.english(ModeOptionsText.delayFooter) == "The delay goes back to 3 seconds when the app is opened again.")
        #expect(try FactWords.english(ModeOptionsText.burstTitle) == "Burst")
        #expect(try FactWords.english(ModeOptionsText.speed) == "Speed")
    }

    /// Stop is the filled stop mark in every theme and the filled night red in night mode;
    /// Cancel is the neutral capsule (docs/design/release-1.1-final.md, section 7).
    @Test func stopIsFilledAndCancelIsNeutral() {
        #expect(ModeCardActionStyle.appearance(of: .stop, isNightMode: false, increaseContrast: false) == .stopFilled)
        #expect(ModeCardActionStyle.appearance(of: .stop, isNightMode: false, increaseContrast: true) == .stopFilled)
        #expect(ModeCardActionStyle.appearance(of: .stop, isNightMode: true, increaseContrast: false) == .filled(isNightMode: true))
        #expect(
            ModeCardActionStyle.appearance(of: .cancel, isNightMode: false, increaseContrast: true)
                == NopeControlAppearance.resolve(isSelected: false, idleFill: .tile, isNightMode: false, increaseContrast: true))
        #expect(
            ModeCardActionStyle.appearance(of: .cancel, isNightMode: true, increaseContrast: false)
                == NopeControlAppearance.resolve(isSelected: false, idleFill: .tile, isNightMode: true, increaseContrast: false))
        #expect(ModeCardMetrics.actionMinWidth == 88)
        #expect(ModeCardMetrics.barHeight == 4)
    }

    @Test func burstIdleCardShowsTheSpeedAndHidesInCleanView() {
        #expect(card(mode: .burst) == .burstIdle(.fast))
        #expect(card(mode: .burst, burstSpeed: .slow) == .burstIdle(.slow))
        #expect(card(mode: .burst, showsControls: false) == nil)
        #expect(!ModeCardState.burstIdle(.fast).isRunning)
    }

    @Test func burstCardsResolveRunningThenSavingThenEndedThenIdle() {
        let running = BurstProgress(taken: 12, saved: 11, start: .held, rate: 2.6)
        let summary = BurstResult(end: .stopped, saved: 12, start: .held, duration: .seconds(4.2), rate: 2.6)
        #expect(card(mode: .burst, burst: running, endedBurst: summary) == .burstRunning(running))
        let saving = BurstProgress(taken: 12, saved: 9, start: .held, isSaving: true)
        #expect(card(mode: .burst, burst: saving, endedBurst: summary) == .burstSaving(saved: 9, taken: 12))
        #expect(card(mode: .burst, burst: saving, showsControls: false) == .burstSaving(saved: 9, taken: 12))
        #expect(ModeCardState.burstSaving(saved: 9, taken: 12).isRunning)
        #expect(card(mode: .burst, endedBurst: summary) == .burstEnded(summary))
        #expect(card(mode: .burst, endedBurst: summary, showsControls: false) == nil)
    }

    @MainActor
    @Test func aBurstKeepsAnEndCardForASummaryOrAStopByItself() {
        #expect(ModeCardState.showsEnd(BurstResult(end: .stopped, saved: 12, start: .held)))
        #expect(ModeCardState.showsEnd(BurstResult(end: .limitReached, saved: 50, start: .counted)))
        #expect(ModeCardState.showsEnd(BurstResult(end: .storageFull, saved: 0, start: .held)))
        #expect(!ModeCardState.showsEnd(BurstResult(end: .stopped, saved: 1, start: .held)), "one photo is a photo")
        #expect(!ModeCardState.showsEnd(BurstResult(end: .countReached, saved: 3, start: .counted)), "Siri says it")
        #expect(!ModeCardState.showsEnd(BurstResult(end: .failed, saved: 3, start: .held)))
    }

    @Test func runningModesShowTheirProgress() {
        #expect(card(mode: .timer(.threeSeconds), countdown: 3) == .timerCountdown(remaining: 3))
        let burst = BurstProgress(taken: 12, saved: 11)
        #expect(card(mode: .burst, burst: burst) == .burstRunning(burst))
        let progress = IntervalProgress(taken: 3, total: 10)
        #expect(card(mode: .interval, interval: progress) == .intervalRunning(progress))
        // A series started from Siri or a preset shows whatever the mode.
        #expect(card(mode: .single, interval: progress) == .intervalRunning(progress))
    }

    @Test func anIntervalSeriesStartDelayShowsItsCountdownInPlaceOfItsProgress() {
        let progress = IntervalProgress(taken: 0, total: 10)
        #expect(card(mode: .interval, countdown: 3, interval: progress) == .intervalCountdown(remaining: 3))
        #expect(card(mode: .interval, countdown: 3, interval: progress, showsControls: false) == .intervalCountdown(remaining: 3))
    }

    @Test func anIntervalSeriesEndKeepsItsCardUntilTheNextAction() {
        let ended = IntervalResult(end: .batteryLow, taken: 4)
        #expect(card(mode: .interval, endedInterval: ended) == .intervalIdle(.standard, ended: ended))
        #expect(card(mode: .interval, endedInterval: ended, showsControls: false) == nil)
    }

    /// An astro run that ended by itself keeps its end on Astro's card until the next action, as
    /// an interval series does (owner decision, 2026-12-06); a countdown or a run comes first.
    @Test func anAstroRunsEndKeepsItsCardUntilTheNextAction() {
        let ended = BurstResult(end: .storageFull, saved: 12)
        let estimate = AstroEstimate(frameCount: 20, shutter: 1, bytes: 486_000_000, framesThatFit: nil)
        #expect(
            card(isAstroOn: true, estimate: estimate, endedAstro: ended)
                == .astroReady(frameCount: 20, startDelay: .tenSeconds, estimate: estimate, ended: ended))
        #expect(card(isAstroOn: true, endedAstro: ended, showsControls: false) == nil)
        #expect(card(countdown: 8, isAstroOn: true, endedAstro: ended) == .astroCountdown(remaining: 8))
        let run = AstroRun(taken: 1, frameCount: 20, isPaused: false, shutter: 1)
        #expect(card(isAstroOn: true, astroRun: run, endedAstro: ended) == .astroRunning(run))
        #expect(!ModeCardState.astroReady(frameCount: 20, startDelay: .tenSeconds, estimate: nil, ended: ended).isRunning)
    }

    /// The Astro card's second line is the sentence VoiceOver hears at the end of a run, while
    /// the card keeps it, and otherwise the summary; a run the person stopped, or whose frame
    /// failed, keeps the summary.
    @MainActor
    @Test func theAstroCardsSecondLineSaysHowTheRunEnded() {
        let estimate = AstroEstimate(frameCount: 20, shutter: 1, bytes: 486_000_000, framesThatFit: nil)
        let summary = ModeCardText.astroSummary(startDelay: .tenSeconds, estimate: estimate)
        #expect(summary != nil)
        #expect(ModeCardText.astroDetail(startDelay: .tenSeconds, estimate: estimate, ended: nil) == summary)
        #expect(ModeCardText.astroDetail(startDelay: .tenSeconds, estimate: nil, ended: nil) == nil)
        let cases: [(BurstEnd, String)] = [
            (.limitReached, "Astro finished. Frames saved: 5"),
            (.storageFull, "Astro stopped: storage is full. Frames saved: 5"),
            (.batteryLow, "Astro stopped: the battery is low. Frames saved: 5"),
            (.cameraStopped, "Astro stopped: the camera stopped. Frames saved: 5"),
        ]
        for (end, sentence) in cases {
            let ended = BurstResult(end: end, saved: 5)
            #expect(ModeCardText.astroDetail(startDelay: .tenSeconds, estimate: estimate, ended: ended) == sentence)
            #expect(AstroText.endMessage(ended) == sentence, "the card and VoiceOver say the same")
        }
        for end in [BurstEnd.stopped, .failed] {
            #expect(ModeCardText.astroDetail(startDelay: .tenSeconds, estimate: estimate, ended: BurstResult(end: end, saved: 5)) == summary)
        }
    }

    /// The delay before a burst the Apple Watch started names the burst; the self-timer's own
    /// countdown, in any mode, still names a photo.
    @Test func aWatchBurstsDelayNamesTheBurst() {
        #expect(card(mode: .burst, countdown: 10, isCountdownToBurst: true) == .burstCountdown(remaining: 10))
        #expect(card(mode: .burst, countdown: 9, isCountdownToBurst: true, showsControls: false) == .burstCountdown(remaining: 9))
        #expect(card(mode: .burst, countdown: 10) == .timerCountdown(remaining: 10))
        #expect(card(mode: .timer(.tenSeconds), countdown: 10) == .timerCountdown(remaining: 10))
        // Astro's start delay stays Astro's, and no countdown has no countdown card.
        #expect(card(countdown: 8, isCountdownToBurst: true, isAstroOn: true) == .astroCountdown(remaining: 8))
        #expect(card(mode: .burst, isCountdownToBurst: true) == .burstIdle(.fast))
        #expect(ModeCardState.burstCountdown(remaining: 1).isRunning)
    }

    @MainActor
    @Test func theBurstCountdownSaysBurstAndTheSeconds() {
        #expect(ModeCardText.burstIn(10) == "Burst in \(DriveText.shortSeconds(10))")
        #expect(ModeCardText.burstIn(10).hasPrefix("Burst in 10"))
        #expect(ModeCardText.burstIn(3).hasPrefix("Burst in 3"))
    }

    @Test func idleCardsOpenTheirSettingsAndHideInCleanView() {
        #expect(card(mode: .interval) == .intervalIdle(.standard, ended: nil))
        #expect(card(mode: .interval, showsControls: false) == nil)
        let estimate = AstroEstimate(frameCount: 20, shutter: 1, bytes: 486_000_000, framesThatFit: nil)
        #expect(card(isAstroOn: true, estimate: estimate) == .astroReady(frameCount: 20, startDelay: .tenSeconds, estimate: estimate))
        #expect(card(isAstroOn: true, showsControls: false) == nil)
    }

    @Test func runningCardsStayInCleanView() {
        #expect(card(mode: .timer(.tenSeconds), countdown: 9, showsControls: false) == .timerCountdown(remaining: 9))
        let run = AstroRun(taken: 6, frameCount: 20, isPaused: false, shutter: 1)
        #expect(card(isAstroOn: true, astroRun: run, showsControls: false) == .astroRunning(run))
        #expect(ModeCardState.timerCountdown(remaining: 1).isRunning)
        #expect(ModeCardState.astroRunning(run).isRunning)
        #expect(!ModeCardState.intervalIdle(.standard, ended: nil).isRunning)
        #expect(ModeCardState.intervalCountdown(remaining: 3).isRunning)
        #expect(!ModeCardState.astroReady(frameCount: 20, startDelay: .tenSeconds, estimate: nil).isRunning)
        #expect(!ModeCardState.burstEnded(BurstResult(end: .storageFull, saved: 2)).isRunning)
        #expect(ModeCardState.astroCountdown(remaining: 2).isRunning)
        #expect(ModeCardState.burstRunning(BurstProgress(taken: 1, saved: 0)).isRunning)
        #expect(ModeCardState.intervalRunning(IntervalProgress(taken: 0, total: 2)).isRunning)
    }

    @Test func astroCountsDownToItsFirstFrameThenKeepsItsProgress() {
        #expect(card(countdown: 8, isAstroOn: true) == .astroCountdown(remaining: 8))
        // After a pause the start delay runs again; the card keeps the run's frame count.
        let run = AstroRun(taken: 7, frameCount: 20, isPaused: false, shutter: 1)
        #expect(card(countdown: 10, isAstroOn: true, astroRun: run) == .astroRunning(run))
    }

    @Test func aBurstThatStoppedByItselfSaysWhyInBurstMode() {
        let ended = BurstResult(end: .limitReached, saved: 50)
        #expect(card(mode: .burst, endedBurst: ended) == .burstEnded(ended))
        #expect(card(mode: .single, endedBurst: ended) == nil)
        #expect(card(mode: .burst, endedBurst: ended, showsControls: false) == nil)
    }

    @Test func astroRunNumbers() {
        let run = AstroRun(taken: 6, frameCount: 20, isPaused: false, shutter: 1)
        #expect(run.frameNumber == 7)
        #expect(run.fractionDone == 0.3)
        #expect(run.exposureSecondsLeft == 14)
        let last = AstroRun(taken: 20, frameCount: 20, isPaused: false, shutter: 2)
        #expect(last.frameNumber == 20)
        #expect(last.exposureSecondsLeft == 0)
        #expect(AstroRun(taken: 0, frameCount: 5, isPaused: true, shutter: nil).exposureSecondsLeft == nil)
        #expect(AstroRun(taken: 0, frameCount: 0, isPaused: false, shutter: 1).fractionDone == 0)
    }

    @Test func nextPhotoCountsDownInWholeSeconds() {
        let start = ContinuousClock.now
        let timing = NextPhotoTiming(due: start + .seconds(10))
        #expect(timing.secondsLeft(at: start) == 10)
        #expect(timing.secondsLeft(at: start + .seconds(4.2)) == 6)
        #expect(timing.secondsLeft(at: start + .seconds(9.99)) == 1)
        // Once due, the photo is being taken or waits for the camera: no time is shown.
        #expect(timing.secondsLeft(at: start + .seconds(10)) == nil)
        #expect(timing.secondsLeft(at: start + .seconds(12)) == nil)
    }

    @MainActor
    @Test func cardWordsUseSystemFormatting() {
        #expect(ModeCardText.intervalSummary(.standard) == "Every 10 seconds, 10 photos")
        #expect(ModeCardText.astroFrames(20) == "Astro frames: 20")
        let estimate = AstroEstimate(frameCount: 20, shutter: 1, bytes: 486_000_000, framesThatFit: nil)
        let summary = ModeCardText.astroSummary(startDelay: .tenSeconds, estimate: estimate)
        #expect(summary?.hasPrefix("After 10 seconds · 20") == true)
        #expect(summary?.contains("486") == true)
        #expect(ModeCardText.astroSummary(startDelay: .tenSeconds, estimate: nil) == nil)
        #expect(
            ModeCardText.astroSummary(
                startDelay: .threeSeconds, estimate: AstroEstimate(frameCount: 5, shutter: nil, bytes: 1, framesThatFit: nil)) == nil)
        #expect(ModeCardText.shortDuration(13).contains("13"))
        #expect(ModeCardText.spokenDuration(120) == "2 minutes")
        #expect(AstroText.turnedOn(isNightModeOn: true) == "Astro on. Manual controls and night mode are on.")
        // Night mode is named only while it is on (Astro from a preset doesn't turn it on).
        #expect(AstroText.turnedOn(isNightModeOn: false) == "Astro on. Manual controls are on.")
    }
}
