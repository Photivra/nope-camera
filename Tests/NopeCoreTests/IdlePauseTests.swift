import Foundation
import Testing

@testable import NopeCore

/// The idle pause (issue #179; design release-1.1.md, 37.2 and 37.3; plan, decision 73).
struct IdlePauseTests {
    static let start = ContinuousClock.now
    static let period = TimingOptions.test.idlePause

    @Test func thePeriodIsThreeMinutes() {
        #expect(Self.period == .seconds(180))
    }

    @Test func itPausesOnlyAfterTheFullPeriodWithoutActivity() {
        var pause = IdlePause(lastActivity: Self.start, pauseAfter: Self.period)
        #expect(pause.deadline == Self.start + Self.period)
        #expect(pause.update(at: Self.start + Self.period - .seconds(1), blockers: []) == .none)
        #expect(!pause.isPaused)
        #expect(pause.update(at: Self.start + Self.period, blockers: []) == .pause)
        #expect(pause.isPaused)
        #expect(pause.deadline == nil)
        // Asked again while paused with nothing new: nothing changes.
        #expect(pause.update(at: Self.start + Self.period * 2, blockers: []) == .none)
    }

    @Test func activityRestartsTheIdleTime() {
        var pause = IdlePause(lastActivity: Self.start, pauseAfter: Self.period)
        pause.noteActivity(at: Self.start + .seconds(100))
        #expect(pause.deadline == Self.start + .seconds(100) + Self.period)
        #expect(pause.update(at: Self.start + Self.period, blockers: []) == .none)
        // An earlier moment never moves the idle time back.
        pause.noteActivity(at: Self.start)
        #expect(pause.lastActivity == Self.start + .seconds(100))
    }

    /// Never paused during a countdown, a series, a save, watch use, Compare, the Light Meter, or
    /// with VoiceOver or Switch Control running; the idle time counts again from the end of the block.
    @Test(arguments: [
        IdlePause.Blockers.countdown, .series, .saving, .watchInUse, .compare, .lightMeter, .assistiveTechnology,
    ])
    func eachBlockerKeepsTheCameraRunning(blocker: IdlePause.Blockers) {
        var pause = IdlePause(lastActivity: Self.start, pauseAfter: Self.period)
        let blockedAt = Self.start + Self.period * 2
        #expect(pause.update(at: blockedAt, blockers: blocker) == .none)
        #expect(!pause.isPaused)
        #expect(pause.deadline == blockedAt + Self.period)
        #expect(pause.update(at: blockedAt + Self.period - .seconds(1), blockers: []) == .none)
        #expect(pause.update(at: blockedAt + Self.period, blockers: []) == .pause)
    }

    /// A touch resumes and is used up: it presses nothing and takes no photo.
    @Test func aTouchResumesAndDoesNothingElse() {
        var pause = IdlePause(lastActivity: Self.start, pauseAfter: Self.period)
        _ = pause.update(at: Self.start + Self.period, blockers: [])
        let resumedAt = Self.start + Self.period + .seconds(30)
        let outcome = pause.resume(at: resumedAt, by: .touch)
        #expect(outcome == IdlePause.ResumeOutcome(startsCamera: true, consumesInput: true))
        #expect(!pause.isPaused)
        #expect(pause.deadline == resumedAt + Self.period)
    }

    /// A watch, Siri or Shortcuts request resumes and is then carried out.
    @Test(arguments: [IdlePause.ResumeCause.watchRequest, .assistantRequest])
    func aRequestResumesAndIsCarriedOut(cause: IdlePause.ResumeCause) {
        var pause = IdlePause(lastActivity: Self.start, pauseAfter: Self.period)
        _ = pause.update(at: Self.start + Self.period, blockers: [])
        #expect(pause.resume(at: Self.start + Self.period, by: cause) == IdlePause.ResumeOutcome(startsCamera: true, consumesInput: false))
    }

    /// While the camera runs, a resume changes nothing and uses nothing up.
    @Test func aResumeWhileRunningIsOrdinaryActivity() {
        var pause = IdlePause(lastActivity: Self.start, pauseAfter: Self.period)
        let outcome = pause.resume(at: Self.start + .seconds(10), by: .touch)
        #expect(outcome == IdlePause.ResumeOutcome(startsCamera: false, consumesInput: false))
        #expect(pause.deadline == Self.start + .seconds(10) + Self.period)
    }

    /// Turning on VoiceOver or Switch Control while paused resumes the camera;
    /// other blockers don't change a paused camera, and activity notes are ignored while paused.
    @Test func anAssistiveTechnologyResumesAPausedCamera() {
        var pause = IdlePause(lastActivity: Self.start, pauseAfter: Self.period)
        _ = pause.update(at: Self.start + Self.period, blockers: [])
        pause.noteActivity(at: Self.start + Self.period + .seconds(1))
        #expect(pause.isPaused)
        #expect(pause.update(at: Self.start + Self.period + .seconds(2), blockers: .saving) == .none)
        #expect(pause.isPaused)
        let turnedOnAt = Self.start + Self.period + .seconds(5)
        #expect(pause.update(at: turnedOnAt, blockers: [.assistiveTechnology, .saving]) == .resume)
        #expect(!pause.isPaused)
        #expect(pause.deadline == turnedOnAt + Self.period)
    }

    @Test func blockersAreDistinct() {
        let all: [IdlePause.Blockers] = [.countdown, .series, .saving, .watchInUse, .compare, .lightMeter, .assistiveTechnology]
        #expect(Set(all.map(\.rawValue)).count == all.count)
        #expect(IdlePause.Blockers(rawValue: 0).isEmpty)
    }
}
