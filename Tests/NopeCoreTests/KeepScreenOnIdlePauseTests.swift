import Foundation
import Testing

@_spi(NopeInternals) @testable import NopeCore

/// Keep Screen On and the idle pause together (issue #260; docs/design/release-1.2.md, section
/// 11; plan decision 168 (a)): while Keep Screen On holds the camera live it never pauses, and
/// when the screen dims at the Dim After time it pauses at once; in Low Power Mode and heat, and
/// with Keep Screen On off, the app's own idle pause applies as before.
extension IdleRulesTests {
    // MARK: - The idle pause's rule

    @Test func pausesNowPausesBeforeTheDeadlineWhenNothingBlocks() {
        let start = ContinuousClock.now
        var pause = IdlePause(lastActivity: start, pauseAfter: .seconds(180))
        #expect(pause.update(at: start + .seconds(10), blockers: [.saving], pausesNow: true) == .none, "a block wins")
        #expect(pause.update(at: start + .seconds(10), blockers: [], pausesNow: false) == .none)
        #expect(pause.update(at: start + .seconds(10), blockers: [], pausesNow: true) == .pause)
        #expect(pause.isPaused)
    }

    @Test func keepScreenOnIsABlocker() {
        let start = ContinuousClock.now
        var pause = IdlePause(lastActivity: start, pauseAfter: .seconds(180))
        #expect(pause.update(at: start + .seconds(600), blockers: [.keepScreenOn]) == .none)
        #expect(!pause.isPaused)
        #expect(IdlePause.Blockers.keepScreenOn.rawValue == 1 << 7)
        #expect(!CameraIntent.setKeepScreenOnHold(.holdsLive).isActivity, "the interface's report, not the person's action")
    }

    // MARK: - The camera

    @Test func whileHeldLiveTheCameraNeverPausesThenPausesWhenReleased() async {
        let setup = await setUp()
        await setup.model.send(.setKeepScreenOnHold(.holdsLive))
        #expect(setup.model.keepScreenOnHold == .holdsLive)
        #expect(setup.model.idlePauseBlockers.contains(.keepScreenOn))
        await waitForSleeps(setup.clock)
        await setup.advance(by: 900)
        #expect(setup.model.sessionStatus == .running, "past the 3-minute pause: Keep Screen On holds it")
        // The screen dims: the camera pauses with it, without another 3 minutes.
        await setup.model.send(.setKeepScreenOnHold(.released))
        await waitUntil { setup.model.sessionStatus == .pausedWhileIdle }
        #expect(setup.model.sessionStatus == .pausedWhileIdle)
        #expect(!setup.model.pausesForKeepScreenOn, "used up by the pause")
        await setup.end()
    }

    @Test func aReleaseWhileSomethingBlocksWaitsForTheBlockToEnd() async {
        let setup = await setUp()
        await setup.model.send(.setAssistiveTechnologyRunning(true))
        await setup.model.send(.setKeepScreenOnHold(.holdsLive))
        await setup.model.send(.setKeepScreenOnHold(.released))
        await waitForSleeps(setup.clock)
        await setup.advance(by: 600)
        #expect(setup.model.sessionStatus == .running, "VoiceOver keeps the camera running")
        #expect(setup.model.pausesForKeepScreenOn)
        await setup.model.send(.setAssistiveTechnologyRunning(false))
        await waitUntil { setup.model.sessionStatus == .pausedWhileIdle }
        #expect(setup.model.sessionStatus == .pausedWhileIdle)
        await setup.end()
    }

    @Test func activityAfterTheReleaseKeepsTheCameraLive() async {
        let setup = await setUp()
        await setup.model.send(.setAssistiveTechnologyRunning(true))
        await setup.model.send(.setKeepScreenOnHold(.holdsLive))
        await setup.model.send(.setKeepScreenOnHold(.released))
        // A photo from a button after the screen dimmed: activity, so no pause from the release.
        await setup.model.send(.manual(.setEnabled(false)))
        await waitUntil { !setup.model.pausesForKeepScreenOn }
        #expect(!setup.model.pausesForKeepScreenOn)
        await setup.model.send(.setAssistiveTechnologyRunning(false))
        await waitForSleeps(setup.clock)
        #expect(setup.model.sessionStatus == .running)
        await setup.end()
    }

    @Test func onlyTheChangeFromHeldToReleasedPausesAtOnce() async {
        let setup = await setUp()
        // Released without having held (a resume while the screen stays dimmed): no pause now.
        await setup.model.send(.setKeepScreenOnHold(.released))
        #expect(!setup.model.pausesForKeepScreenOn)
        await waitForSleeps(setup.clock)
        await setup.advance(by: 10)
        #expect(setup.model.sessionStatus == .running)
        // Back to none: the app's own pause, 3 minutes after the last activity.
        await setup.model.send(.setKeepScreenOnHold(.none))
        #expect(!setup.model.pausesForKeepScreenOn)
        await waitForSleeps(setup.clock)
        await setup.advance(by: 170)
        await waitUntil { setup.model.sessionStatus == .pausedWhileIdle }
        #expect(setup.model.sessionStatus == .pausedWhileIdle)
        await setup.end()
    }

    @Test func aResumeForgetsALeftOverRelease() async {
        let setup = await setUp()
        await setup.model.send(.setAssistiveTechnologyRunning(true))
        await setup.model.send(.setKeepScreenOnHold(.holdsLive))
        await setup.model.send(.setKeepScreenOnHold(.released))
        #expect(setup.model.pausesForKeepScreenOn)
        // Not paused: a resume changes nothing but forgets the release.
        #expect(await setup.model.resumeFromIdlePause(by: .watchRequest) == false)
        #expect(!setup.model.pausesForKeepScreenOn)
        await setup.end()
    }
}

/// Keep Screen On's conditions and keeper with a camera paused by it (issue #260).
@MainActor
struct KeepScreenOnPausedCameraTests {
    /// The conditions of ``KeepScreenOnTests/conditions(_:)``.
    static func conditions(_ change: (inout KeepScreenOnConditions) -> Void = { _ in }) -> KeepScreenOnConditions {
        KeepScreenOnTests.conditions(change)
    }

    @Test func aCameraPausedByKeepScreenOnStillUsesIt() {
        let paused = Self.conditions { $0.isCameraRunning = false; $0.isCameraPausedWhileIdle = true }
        #expect(paused.isUsed)
        #expect(!Self.conditions { $0.isCameraRunning = false }.isUsed)
        // In Low Power Mode and heat the pause is the app's own: Keep Screen On ends with it.
        #expect(!Self.conditions { $0.isCameraRunning = false; $0.isCameraPausedWhileIdle = true; $0.isLowPowerMode = true }.isUsed)
        #expect(!Self.conditions { $0.isCameraRunning = false; $0.isCameraPausedWhileIdle = true; $0.heatLevel = .serious }.isUsed)
        #expect(!KeepScreenOnConditions.off.isCameraPausedWhileIdle)
    }

    @Test func theKeeperDimsAndReleasesThenStaysDimmedWhilePausedUntilATouch() async {
        let (keeper, screen, clock) = KeepScreenOnTests.keeper(brightness: 0.8)
        keeper.update(isSeriesRunning: false, isInForeground: true, keepScreenOn: Self.conditions())
        #expect(keeper.idleHold == .holdsLive)
        await KeepScreenOnTests.advance(clock, by: .seconds(120))
        #expect(keeper.isDimmed)
        #expect(keeper.idleHold == .released)
        // The camera pauses: the screen stays dimmed and awake.
        keeper.update(
            isSeriesRunning: false, isInForeground: true,
            keepScreenOn: Self.conditions { $0.isCameraRunning = false; $0.isCameraPausedWhileIdle = true })
        #expect(keeper.isDimmed)
        #expect(screen.isIdleTimerDisabled)
        // A touch brightens it and holds the camera live again.
        keeper.brighten()
        #expect(!keeper.isDimmed)
        #expect(keeper.idleHold == .holdsLive)
        #expect(screen.brightness == 0.8)
        clock.wakeAll()
    }

    @Test func aCameraPausedBeforeKeepScreenOnWasUsedDoesntStartIt() {
        let (keeper, screen, _) = KeepScreenOnTests.keeper()
        keeper.update(
            isSeriesRunning: false, isInForeground: true,
            keepScreenOn: Self.conditions { $0.isCameraRunning = false; $0.isCameraPausedWhileIdle = true })
        #expect(!screen.isIdleTimerDisabled)
        #expect(keeper.idleHold == .none)
    }

    @Test func aSeriesAsksNothingOfTheIdlePause() {
        let (keeper, _, clock) = KeepScreenOnTests.keeper()
        keeper.update(isSeriesRunning: false, isInForeground: true, keepScreenOn: Self.conditions())
        #expect(keeper.idleHold == .holdsLive)
        keeper.update(isSeriesRunning: true, isInForeground: true, keepScreenOn: Self.conditions())
        #expect(keeper.idleHold == .none)
        clock.wakeAll()
    }

    @Test func lowPowerModeAsksNothingOfTheIdlePause() {
        let (keeper, _, clock) = KeepScreenOnTests.keeper()
        keeper.update(isSeriesRunning: false, isInForeground: true, keepScreenOn: Self.conditions { $0.isLowPowerMode = true })
        #expect(keeper.isKeepingAwake)
        #expect(keeper.idleHold == .none)
        keeper.update(isSeriesRunning: false, isInForeground: true, keepScreenOn: .off)
        #expect(keeper.idleHold == .none)
        clock.wakeAll()
    }
}
