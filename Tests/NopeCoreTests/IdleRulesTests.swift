import Foundation
import Testing

@_spi(NopeInternals) @testable import NopeCore

/// A camera with a viewfinder rate and live aids, that records what it is asked.
actor IdleBackend: PreviewRateBackend, LiveViewBackend {
    /// The app's capture preference: RAW where the lens has it, as 1.1.0 captures.
    nonisolated let capturePreference = CapturePreference.bayerRAWWhereAvailable

    nonisolated let events: AsyncStream<CaptureEvent>
    nonisolated let previewSource: (any CameraPreviewSource)? = nil
    nonisolated let frameAnalyses: AsyncStream<FrameAnalysis>
    nonisolated let statsReadings: AsyncStream<CameraStatsReading>
    private nonisolated let continuation: AsyncStream<CaptureEvent>.Continuation

    private(set) var rates: [PreviewRate] = []
    private(set) var needsRequests: [LiveAnalysisNeeds] = []
    private(set) var starts = 0
    private(set) var stops = 0
    private(set) var captures = 0
    /// The starts and stops, in the order they reached the camera.
    private(set) var calls: [String] = []
    private var holdsStops = false
    private var heldStop: CheckedContinuation<Void, Never>?

    /// Whether a stop waits to be let go.
    var isHoldingAStop: Bool { heldStop != nil }

    /// Makes every stop wait for ``releaseStop()``.
    func holdStops() { holdsStops = true }

    /// Lets the waiting stop go on, and later ones too.
    func releaseStop() {
        holdsStops = false
        heldStop?.resume()
        heldStop = nil
    }

    init() {
        (events, continuation) = AsyncStream.makeStream(of: CaptureEvent.self)
        (frameAnalyses, _) = AsyncStream.makeStream(of: FrameAnalysis.self)
        (statsReadings, _) = AsyncStream.makeStream(of: CameraStatsReading.self)
    }

    nonisolated func emit(_ event: CaptureEvent) { continuation.yield(event) }
    nonisolated func finish() { continuation.finish() }

    func setPreviewRate(_ rate: PreviewRate) async { rates.append(rate) }
    func setFrameAnalysis(_ needs: LiveAnalysisNeeds) async { needsRequests.append(needs) }
    func setStatsReadingsEnabled(_ enabled: Bool) async {}
    func currentPermission() async -> CameraPermission { .authorized }
    func requestPermission() async -> CameraPermission { .authorized }
    func deviceCapabilities() async -> DeviceCapabilities {
        DeviceCapabilities(lenses: [Lens(id: "wide", kind: .wide, bayerRAWFormat: "bgg4")])
    }
    func startSession(_ request: CaptureRequest) async throws(CaptureError) {
        starts += 1
        calls.append("start")
    }
    func stopSession() async {
        if holdsStops { await withCheckedContinuation { heldStop = $0 } }
        stops += 1
        calls.append("stop")
    }

    func capturePhoto(_ request: CaptureRequest) async throws(CaptureError) -> CapturedPhoto {
        captures += 1
        let allowlist = request.metadata.allowlist(for: .raw, signed: false)
        return CapturedPhoto(
            data: CleanFiles.dng(for: allowlist), format: request.format, lensID: request.lens.id,
            dimensions: PhotoDimensions(width: 4, height: 3), exposureDuration: 0.01, iso: 64,
            rawImageData: Data(CleanFiles.rawImageData), isProcessedByChoice: false, mayMergeFrames: false)
    }
}

/// The idle pause, the viewfinder rate and the live aids' rest, as the model runs them (issue
/// #179; plan 1.1.0, 3.56, part 6; design release-1.1.md, 37.2 and 37.3).
// A time limit, so a wait that never ends fails the test instead of hanging the run.
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct IdleRulesTests {
    struct Setup {
        let backend: IdleBackend
        let clock: FakeClock
        let model: CameraModel
        let rules: Task<Void, Never>
        let reader: FakeStatusReader

        /// Moves the fake clock on, then waits until the rules have applied and wait again.
        func advance(by seconds: Double) async {
            clock.advance(by: seconds)
            for _ in 0..<50 { await Task.yield() }
        }

        func end() async {
            rules.cancel()
            await rules.value
        }
    }

    func setUp(battery: BatteryReading? = nil) async -> Setup {
        let backend = IdleBackend()
        let clock = FakeClock()
        let reader = FakeStatusReader(bytes: nil, battery: battery)
        let model = CameraModel(
            driveOptions: .test, timingOptions: .test, backend: backend, saver: CameraModelTests.saver(), clock: clock.clock, deviceStatusReader: reader)
        await model.send(.start)
        let rules = Task { await model.runIdleRules(pauseAfter: model.timingOptions.idlePause) }
        await waitForSleeps(clock)
        return Setup(backend: backend, clock: clock, model: model, rules: rules, reader: reader)
    }

    // MARK: - The idle pause

    @Test func theCameraPausesAfterThreeMinutesWithoutActivity() async {
        let setup = await setUp()
        await setup.advance(by: 179)
        #expect(setup.model.sessionStatus == .running)
        await setup.advance(by: 1)
        await waitUntil { setup.model.sessionStatus == .pausedWhileIdle }
        #expect(setup.model.sessionStatus == .pausedWhileIdle)
        // The status changes before the session stops and the analysis rests, so wait for both.
        #expect(await waitUntilAsync { await setup.backend.stops == 1 })
        await waitUntil { setup.model.live.isResting }
        #expect(setup.model.live.isResting)
        await setup.end()
    }

    @Test func activityRestartsTheIdleTime() async {
        let setup = await setUp()
        await setup.advance(by: 100)
        await setup.model.send(.capture)
        // The photo is activity at second 100; wait until the rules have seen it and the save has
        // ended, so the clock moves on only from there.
        await waitUntil {
            guard case .saved = setup.model.captureStatus else { return false }
            return setup.model.idlePause.lastActivity == setup.clock.now
        }
        await waitForSleeps(setup.clock)
        await setup.advance(by: 179)
        // The rules woke for the lower viewfinder rate; wait until they wait again.
        await waitForSleeps(setup.clock)
        #expect(setup.model.sessionStatus == .running)
        await setup.advance(by: 1)
        await waitUntil { setup.model.sessionStatus == .pausedWhileIdle }
        #expect(setup.model.sessionStatus == .pausedWhileIdle)
        await setup.end()
    }

    /// A touch resumes the camera and does nothing else: no photo.
    @Test func aTouchResumesAndTakesNoPhoto() async {
        let setup = await setUp()
        await setup.advance(by: 180)
        await waitUntil { setup.model.sessionStatus == .pausedWhileIdle }
        let starts = await setup.backend.starts
        await setup.model.send(.resumeCamera)
        #expect(setup.model.sessionStatus == .running)
        #expect(await setup.backend.starts == starts + 1)
        #expect(await setup.backend.captures == 0)
        #expect(setup.model.captureStatus == .idle)
        await waitUntil { !setup.model.live.isResting }
        #expect(!setup.model.live.isResting)
        // The idle time counts from the touch.
        await waitForSleeps(setup.clock)
        await setup.advance(by: 179)
        #expect(setup.model.sessionStatus == .running)
        await setup.end()
    }

    /// A touch that comes while the camera is still stopping for the pause starts it only after
    /// the stop, so the stop can't end the camera the touch started.
    @Test func aResumeWhileTheCameraStillStopsStartsItAfterTheStop() async {
        let setup = await setUp()
        await setup.backend.holdStops()
        await setup.advance(by: 180)
        #expect(await waitUntilAsync { await setup.backend.isHoldingAStop })
        #expect(setup.model.sessionStatus == .pausedWhileIdle)
        let resume = Task { await setup.model.send(.resumeCamera) }
        for _ in 0..<50 { await Task.yield() }
        #expect(await setup.backend.calls == ["start"], "the start waits for the stop")
        await setup.backend.releaseStop()
        await resume.value
        #expect(await setup.backend.calls == ["start", "stop", "start"])
        #expect(setup.model.sessionStatus == .running)
        #expect(setup.model.idlePauseStop == nil)
        await setup.end()
    }

    /// A watch, Siri or Shortcuts request resumes the camera and is then carried out.
    @Test(arguments: [IdlePause.ResumeCause.watchRequest, .assistantRequest])
    func aRequestResumesAndIsCarriedOut(cause: IdlePause.ResumeCause) async {
        let setup = await setUp()
        await setup.advance(by: 180)
        await waitUntil { setup.model.sessionStatus == .pausedWhileIdle }
        #expect(await setup.model.resumeFromIdlePause(by: cause) == false, "the request isn't used up")
        #expect(setup.model.sessionStatus == .running)
        // Asked again while running: nothing starts.
        let starts = await setup.backend.starts
        #expect(await setup.model.resumeFromIdlePause(by: .touch) == false)
        #expect(await setup.backend.starts == starts)
        await setup.end()
    }

    @Test func aWatchPhotoResumesThePausedCameraAndTakesThePhoto() async {
        let setup = await setUp()
        let inbox = ShortcutInbox(sleep: ShortcutTests.neverTimesOut)
        let shortcuts = Task { await setup.model.serveShortcuts(from: inbox) }
        defer { shortcuts.cancel() }
        let server = WatchCommandServer(model: setup.model, inbox: inbox, link: FakeWatchLink())
        await setup.advance(by: 180)
        await waitUntil { setup.model.sessionStatus == .pausedWhileIdle }
        _ = await server.reply(to: WatchMessageCoding.encode(.takePhoto(delay: .none)))
        #expect(setup.model.sessionStatus == .running)
        #expect(await waitUntilAsync { await setup.backend.captures == 1 })
        await setup.end()
    }

    @Test func aSiriPhotoResumesThePausedCamera() async {
        let setup = await setUp()
        await setup.advance(by: 180)
        await waitUntil { setup.model.sessionStatus == .pausedWhileIdle }
        #expect(await setup.model.cameraProblem(inbox: ShortcutInbox()) == nil)
        #expect(setup.model.sessionStatus == .running)
        await setup.end()
    }

    /// While the watch app is in use, the Light Meter page is open or VoiceOver or Switch Control
    /// runs, the camera never pauses; the idle time counts again from the end of the block.
    @Test(arguments: [0, 1, 2])
    func aBlockKeepsTheCameraRunningAndItsEndRestartsTheIdleTime(kind: Int) async {
        let setup = await setUp()
        func block(_ isOn: Bool) async {
            switch kind {
            case 0: await setup.model.send(.setLightMeterOpen(isOn))
            case 1: await setup.model.send(.setAssistiveTechnologyRunning(isOn))
            default: setup.model.isWatchInUse = isOn
            }
        }
        await block(true)
        #expect(!setup.model.idlePauseBlockers.isEmpty)
        await waitOrFail("the rules see the block") { setup.model.idleWasHeld }
        await setup.advance(by: 400)
        #expect(setup.model.sessionStatus == .running)
        await block(false)
        // Until the rules have run without the block and taken its end as activity, not just
        // until some sleep is pending: one already waiting (the viewfinder rate's) let the clock
        // move on before the rules had seen the end.
        let end = setup.clock.now
        await waitOrFail("the rules see the block's end") {
            !setup.model.idleWasHeld && setup.model.idlePause.lastActivity == end
        }
        await setup.advance(by: 179)
        #expect(setup.model.sessionStatus == .running, "the idle time counts from the end of the block")
        await setup.advance(by: 1)
        await waitUntil { setup.model.sessionStatus == .pausedWhileIdle }
        #expect(setup.model.sessionStatus == .pausedWhileIdle)
        await setup.end()
    }

    @Test func eachBlockerIsRead() async {
        let setup = await setUp()
        let model = setup.model
        #expect(model.idlePauseBlockers.isEmpty)
        await model.send(.setLightMeterOpen(true))
        await model.send(.setAssistiveTechnologyRunning(true))
        model.isWatchInUse = true
        #expect(model.idlePauseBlockers == [.lightMeter, .assistiveTechnology, .watchInUse])
        await model.send(.setLightMeterOpen(false))
        await model.send(.setAssistiveTechnologyRunning(false))
        model.isWatchInUse = false
        await model.send(.drive(.setMode(.timer(.threeSeconds))))
        let countdown = Task { await model.send(.capture) }
        await waitUntil { model.drive.countdown.isRunning }
        #expect(model.idlePauseBlockers.contains(.countdown))
        await model.send(.drive(.cancelTimer))
        await countdown.value
        model.drive.beginBurst()
        #expect(model.idlePauseBlockers == [.series])
        model.drive.endBurst(.stopped)
        #expect(model.idlePauseBlockers.isEmpty)
        await setup.end()
    }

    /// Compare open blocks the pause, as on its page (a failed second photo keeps it open).
    @Test func compareOpenBlocksThePause() async {
        let backend = ScriptedComparisonBackend(capabilities: ComparisonTests.lenses, comparisonError: .captureFailed)
        let model = await ComparisonTests.model(backend)
        await model.send(.comparison(.setOn(true)))
        await model.send(.capture)
        #expect(model.idlePauseBlockers == [.compare])
        await model.send(.comparison(.close))
        #expect(model.idlePauseBlockers.isEmpty)
    }

    /// VoiceOver or Switch Control turned on while the camera is paused resumes it. Voice Control
    /// doesn't block the pause (owner, 2026-12-05): with no assistive technology the camera pauses,
    /// as the first test shows.
    @Test func anAssistiveTechnologyTurnedOnWhilePausedResumes() async {
        let setup = await setUp()
        await setup.advance(by: 180)
        await waitUntil { setup.model.sessionStatus == .pausedWhileIdle }
        await setup.model.send(.setAssistiveTechnologyRunning(true))
        await waitUntil { setup.model.sessionStatus == .running }
        #expect(setup.model.sessionStatus == .running)
        await setup.end()
    }

    /// While the camera isn't running (starting, interrupted, paused for heat), the idle time
    /// doesn't run: it counts from the moment the camera runs again.
    @Test func timeWhileTheCameraIsNotRunningDoesNotCount() async {
        let setup = await setUp()
        setup.model.sessionStatus = .interrupted(.inUseElsewhere)
        for _ in 0..<50 { await Task.yield() }
        await setup.advance(by: 400)
        #expect(setup.model.sessionStatus == .interrupted(.inUseElsewhere))
        setup.model.sessionStatus = .running
        await waitForSleeps(setup.clock)
        await setup.advance(by: 179)
        #expect(setup.model.sessionStatus == .running)
        await setup.advance(by: 1)
        await waitUntil { setup.model.sessionStatus == .pausedWhileIdle }
        #expect(setup.model.sessionStatus == .pausedWhileIdle)
        await setup.end()
    }

    /// Something else that starts the camera while it is paused (a lens change) ends the pause.
    @Test func aCameraStartedElsewhereEndsThePause() async {
        let setup = await setUp()
        await setup.advance(by: 180)
        await waitUntil { setup.model.sessionStatus == .pausedWhileIdle }
        await setup.model.startSession()
        await waitForSleeps(setup.clock)
        #expect(setup.model.sessionStatus == .running)
        #expect(!setup.model.idlePause.isPaused)
        await setup.advance(by: 179)
        #expect(setup.model.sessionStatus == .running)
        await setup.end()
    }

    /// The camera screen shown again starts a camera left paused by the screen before it.
    @Test func aCameraScreenShownAgainStartsAPausedCamera() async {
        let setup = await setUp()
        await setup.advance(by: 180)
        await waitUntil { setup.model.sessionStatus == .pausedWhileIdle }
        await setup.end()
        #expect(setup.model.sessionStatus == .pausedWhileIdle)
        let again = Task { await setup.model.runIdleRules(pauseAfter: setup.model.timingOptions.idlePause) }
        await waitUntil { setup.model.sessionStatus == .running }
        #expect(setup.model.sessionStatus == .running)
        again.cancel()
        await again.value
    }

    /// A pause asked for while the camera doesn't run stops nothing.
    @Test func aPauseDueWhileTheCameraStopsIsNotApplied() async {
        let model = CameraModel(driveOptions: .test, timingOptions: .test, backend: IdleBackend(), saver: nil, clock: FakeClock().clock)
        model.idlePause = IdlePause(lastActivity: model.now() - .seconds(500), pauseAfter: model.timingOptions.idlePause)
        await model.applyIdleRules()
        #expect(model.sessionStatus != .pausedWhileIdle)
        #expect(!model.idlePause.isPaused)
    }

    /// A wait that starts after the loop has ended returns at once, so a cancellation never
    /// leaves the loop waiting.
    @Test func aWaitAfterTheEndReturnsAtOnce() async {
        let waiter = IdleRuleWaiter()
        waiter.end()
        #expect(waiter.isEnded)
        await waiter.waitForWake()
    }

    /// A change while the rules run, not while they wait, isn't missed: the next wait returns at
    /// once.
    @Test func aWakeWhileNotWaitingEndsTheNextWait() async {
        let waiter = IdleRuleWaiter()
        waiter.wake()
        await waiter.waitForWake()
        let wait = Task { await waiter.waitForWake() }
        await waitUntil { waiter.isWaiting }
        waiter.wake()
        await wait.value
    }

    // MARK: - The viewfinder rate

    @Test func theViewfinderRateIsLoweredAfterTenSecondsAndRestoredByActivity() async {
        let setup = await setUp()
        await setup.advance(by: 9)
        #expect(await setup.backend.rates.isEmpty)
        await setup.advance(by: 1)
        await waitUntil { setup.model.previewRate == .reduced }
        #expect(await setup.backend.rates == [.reduced])
        await setup.model.send(.resumeCamera)
        await waitUntil { setup.model.previewRate == .full }
        #expect(await setup.backend.rates == [.reduced, .full])
        await setup.end()
    }

    @Test func lowPowerModeLowersTheRateAfterThreeSeconds() async {
        let setup = await setUp(battery: BatteryReading(level: 0.5, isCharging: false, isLowPowerMode: true))
        setup.model.deviceStatus.refresh()
        await waitForSleeps(setup.clock)
        await setup.advance(by: 3)
        await waitUntil { setup.model.previewRate == .reduced }
        #expect(await setup.backend.rates == [.reduced])
        await setup.end()
    }

    @Test func aSeriousHeatLevelLowersTheRateAfterThreeSeconds() async {
        let setup = await setUp()
        let events = Task { await setup.model.observeEvents() }
        setup.backend.emit(.heat(.serious))
        await waitUntil { setup.model.heatLevel == .serious }
        await waitForSleeps(setup.clock)
        await setup.advance(by: 3)
        await waitUntil { setup.model.previewRate == .reduced }
        #expect(setup.model.previewRate == .reduced)
        setup.backend.finish()
        await events.value
        await setup.end()
    }

    @Test func theRuleKeepsTheFullRateDuringASeriesOrWhileAControlIsInUse() async {
        let model = CameraModel(driveOptions: .test, timingOptions: .test, backend: IdleBackend(), saver: nil, clock: FakeClock().clock)
        let later = model.now() + .seconds(60)
        model.lastActivityInstant = model.now()
        #expect(model.previewRateRule(at: later) == .reduced)
        await model.send(.auto(.setMagnifier(true)))
        #expect(model.previewRateRule(at: later) == .full)
        await model.send(.auto(.setMagnifier(false)))
        model.captureStatus = .saving
        #expect(model.previewRateRule(at: later) == .full)
    }

    @Test func everyStartPutsTheRateBackToFull() async {
        let setup = await setUp()
        await setup.advance(by: 10)
        await waitUntil { setup.model.previewRate == .reduced }
        await setup.model.startSession()
        #expect(setup.model.previewRate == .full)
        await setup.end()
    }

    // MARK: - The live aids

    @Test func theLiveAidsRestInTheBackgroundAndInCompare() async {
        let setup = await setUp()
        let model = setup.model
        await model.live.setNeeds(.histogram)
        await model.send(.setInForeground(false))
        await waitUntil { model.live.isResting }
        #expect(await setup.backend.needsRequests.last == [])
        #expect(model.live.analysis == nil)
        // A change of needs while resting waits for the end of the rest.
        await model.live.setNeeds([.histogram, .focusPeaking])
        #expect(await setup.backend.needsRequests.last == [])
        await model.send(.setInForeground(true))
        await waitUntil { !model.live.isResting }
        #expect(await setup.backend.needsRequests.last == [.histogram, .focusPeaking])
        await setup.end()
    }

    @Test func restingWithoutNeedsAsksTheCameraForNothing() async {
        let backend = ScriptedLiveBackend()
        let live = LiveViewModel(backend: backend)
        await live.setResting(true)
        await live.setResting(true)
        #expect(live.isResting)
        await live.setResting(false)
        #expect(await backend.needsRequests.isEmpty)
    }

    @Test func anAnalysisArrivingWhileRestingIsDropped() async {
        let backend = ScriptedLiveBackend()
        let live = LiveViewModel(backend: backend)
        await live.setNeeds(.histogram)
        await live.setResting(true)
        backend.send(FrameAnalysis(frame: SimulatedCaptureBackend.placeholderFrame, needs: .histogram))
        backend.finish()
        await live.observeAnalyses()
        #expect(live.analysis == nil)
    }
}
