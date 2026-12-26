import Foundation
import Testing

@_spi(NopeInternals) @testable import NopeCore

/// Holds a capture until the test opens it, so a burst can be looked at while it runs.
actor CaptureGate {
    private var waiters: [CheckedContinuation<Void, Never>] = []
    private var isOpen = false

    /// Waits until ``open()``; returns at once once it has been opened.
    func hold() async {
        guard !isOpen else { return }
        await withCheckedContinuation { waiters.append($0) }
    }

    /// Lets every held capture, and every later one, go on.
    func open() {
        isOpen = true
        waiters.forEach { $0.resume() }
        waiters = []
    }
}

/// The captures a burst has reached, read on the main actor.
@MainActor
final class CaptureProbe {
    var reached = 0
}

/// Start Burst from the watch (issue #181; docs/design/release-1.1.md, 26.5): the two commands,
/// the burst's statuses and summary, the delayed burst, and the guard that ends a burst when the
/// watch stays out of reach.
@MainActor
struct WatchBurstTests {
    /// A camera in Burst on a fake clock, whose captures stop at `heldCapture` until the gate
    /// opens.
    func makeModel(
        clock: FakeClock, gate: CaptureGate = CaptureGate(), heldCapture: Int = 3,
        backend: ScriptedBackend = ScriptedBackend(capabilities: CameraModelTests.oneLens),
        reader: (any DeviceStatusReading)? = nil
    ) async -> (CameraModel, CaptureProbe) {
        let hooked = HookedBackend(backend)
        let probe = CaptureProbe()
        await hooked.setOnCapture { [probe, gate] count in
            await MainActor.run { probe.reached = count }
            if count == heldCapture { await gate.hold() }
        }
        let model = CameraModel(driveOptions: .test, timingOptions: .test, backend: hooked, saver: CameraModelTests.saver(), clock: clock.clock, deviceStatusReader: reader)
        await model.send(.start)
        await model.send(.drive(.setMode(.burst)))
        return (model, probe)
    }

    func update(_ data: Data) -> PhoneUpdate? {
        try? WatchMessageCoding.decodeUpdate(data)
    }

    func command(_ command: WatchCommand) -> Data {
        WatchMessageCoding.encode(command)
    }

    // MARK: - Messages

    @Test(arguments: [WatchCommand.startBurst(delay: .none), .startBurst(delay: .threeSeconds), .stopBurst])
    func burstCommandsRoundTrip(command: WatchCommand) throws {
        #expect(try WatchMessageCoding.decodeCommand(WatchMessageCoding.encode(command)) == command)
    }

    @Test(arguments: [
        PhoneUpdate(status: .burstReady),
        PhoneUpdate(status: .countingDownToBurst(secondsLeft: 7)),
        PhoneUpdate(status: .burstRunning(count: 12)),
        PhoneUpdate(status: .burstSaving(count: 12)),
        PhoneUpdate(
            status: .burstReady,
            result: .savedBurst(WatchBurstSummary(saved: 12, allSigned: true, seconds: 4.9, rate: 2.4))),
        PhoneUpdate(
            status: .burstReady,
            result: .savedBurst(WatchBurstSummary(saved: 2, allSigned: false, seconds: 0.4, rate: nil, endedByLostLink: true)),
            unsignedReason: .turnedOff),
    ])
    func burstUpdatesRoundTrip(update: PhoneUpdate) throws {
        #expect(try WatchMessageCoding.decodeUpdate(WatchMessageCoding.encode(update)) == update)
    }

    @Test func theProtocolIsVersionTwo() {
        #expect(WatchMessageCoding.version == 2)
        #expect(!WatchBurstSummary(saved: 2, allSigned: true, seconds: 1, rate: nil).endedByLostLink)
    }

    /// A watch or phone of 1.0.0 sends version 1: the phone answers "not understood", which the
    /// watch shows as "Update the app on your phone and watch".
    @Test func aVersionOneMessageIsNotUnderstood() async {
        let (model, _) = await makeModel(clock: FakeClock())
        let server = WatchCommandServer(model: model, inbox: ShortcutInbox(), link: FakeWatchLink())
        let versionOne = Data(#"{"version":1,"body":{"takePhoto":{"delay":0}}}"#.utf8)
        #expect(update(await server.reply(to: versionOne)) == PhoneUpdate(status: .burstReady, result: .notUnderstood))
    }

    // MARK: - The camera's status in Burst

    @Test func theStatusInBurst() async {
        let clock = FakeClock()
        let gate = CaptureGate()
        let (model, probe) = await makeModel(clock: clock, gate: gate)
        #expect(model.watchStatus == .burstReady)
        #expect(model.isWatchBurstMode)
        let burst = Task { await model.send(.drive(.startBurst)) }
        await waitUntil { probe.reached == 3 }
        #expect(model.watchStatus == .burstRunning(count: 2))
        model.drive.beginSaving()
        #expect(model.watchStatus == .burstSaving(count: 2))
        await gate.open()
        await burst.value
        #expect(model.watchStatus == .burstReady)
        // With the astro helper on, the shutter starts an astro run: no Start Burst.
        let astroModel = CameraModel(
            driveOptions: .test, timingOptions: .test, backend: ScriptedManualBackend(lenses: [AstroTests.wide]), saver: CameraModelTests.saver(), sleep: { _ in },
            deviceStatusReader: FakeStatusReader(bytes: nil))
        await astroModel.send(.start)
        await astroModel.send(.astro(.setOn(true)))
        await astroModel.send(.drive(.setMode(.burst)))
        #expect(astroModel.astro.isOn && astroModel.drive.mode == .burst)
        #expect(!astroModel.isWatchBurstMode)
        #expect(astroModel.watchStatus == .ready)
    }

    @Test func refusals() {
        #expect(WatchResult(refusing: .burstReady) == nil, "a photo is still taken in Burst")
        for status in [WatchStatus.countingDownToBurst(secondsLeft: 2), .burstRunning(count: 3), .burstSaving(count: 3)] {
            #expect(WatchResult(refusing: status) == .busy)
            #expect(WatchResult(refusingBurst: status) == .busy)
        }
        #expect(WatchResult(refusingBurst: .burstReady) == nil)
        #expect(WatchResult(refusingBurst: .ready) == .notInBurst, "no longer in Burst")
        #expect(!WatchResult.notInBurst.includesUnsignedPhotos)
        #expect(WatchResult(refusingBurst: .countingDown(secondsLeft: 3)) == .busy)
        #expect(WatchResult(refusingBurst: .busy) == .busy)
        #expect(WatchResult(refusingBurst: .unavailable(.notRunning)) == .notTaken(.notRunning))
    }

    @Test func aBurstResultNamesItsPhotosAndSignatures() async {
        let clock = ManualClock()
        let model = CameraModel(
            driveOptions: .test, timingOptions: .test, backend: ScriptedBackend(capabilities: CameraModelTests.oneLens), saver: CameraModelTests.saver(),
            sleep: { clock.sleep($0) }, now: { clock.now() })
        func photo(_ signature: SignatureStatus) -> SavedPhoto {
            SavedPhoto(formats: [.raw], isProcessedFallback: false, signature: signature, metadata: [:])
        }
        func result(_ photos: [SavedPhoto]) -> (WatchResult, SignatureStatus.UnsignedReason?) {
            model.lastPressPhotos = photos
            let ending = model.watchBurstResult(endedByLostLink: false)
            return (ending.result, ending.unsignedReason)
        }
        #expect(result([]).0 == .notSaved)
        #expect(result([]).1 == nil)
        #expect(result([photo(.signed)]).0 == .saved(isSigned: true))
        #expect(result([photo(.signed)]).1 == nil)
        #expect(result([photo(.unsigned(.failed))]).0 == .saved(isSigned: false))
        #expect(result([photo(.unsigned(.failed))]).1 == .failed)
        // Two photos and no burst recorded (not reachable from the server): no time, no rate.
        model.lastPressPhotos = [photo(.signed), photo(.signed)]
        #expect(
            model.watchBurstResult(endedByLostLink: false).result
                == .savedBurst(WatchBurstSummary(saved: 2, allSigned: true, seconds: 0, rate: nil)))
        // A burst of three over two seconds: one a second.
        model.drive.prepareBurst(start: .started)
        model.drive.beginBurst()
        for _ in 0..<3 {
            model.drive.recordTaken()
            model.drive.recordSaved()
            clock.advance(by: .seconds(1))
        }
        model.drive.endBurst(.stopped)
        model.lastPressPhotos = [photo(.signed), photo(.unsigned(.turnedOff)), photo(.signed)]
        let ending = model.watchBurstResult(endedByLostLink: true)
        #expect(ending.result == .savedBurst(WatchBurstSummary(saved: 3, allSigned: false, seconds: 2, rate: 1, endedByLostLink: true)))
        #expect(ending.unsignedReason == .turnedOff)
        #expect(ending.result.includesUnsignedPhotos)
        model.lastPressPhotos = [photo(.signed), photo(.signed)]
        #expect(!model.watchBurstResult(endedByLostLink: false).result.includesUnsignedPhotos)
    }

    // MARK: - The phone's server

    @Test func startBurstAndStopFromTheWatch() async {
        let clock = FakeClock()
        let gate = CaptureGate()
        let (model, probe) = await makeModel(clock: clock, gate: gate)
        let link = FakeWatchLink()
        let server = WatchCommandServer(model: model, inbox: ShortcutInbox(), link: link)
        let reply = update(await server.reply(to: command(.startBurst(delay: .none))))
        #expect(reply?.result == nil)
        await waitUntil { probe.reached == 3 }
        #expect(model.drive.burstProgress?.start == .started, "the phone's own Start Burst")
        #expect(server.status == .burstRunning(count: 2))
        #expect(server.burstGuard.isGuarding)
        let stopReply = update(await server.reply(to: command(.stopBurst)))
        #expect(stopReply?.status == .burstRunning(count: 2))
        await gate.open()
        await waitUntil { !link.sent.isEmpty }
        // Signing is off by default (issue #80).
        guard case .savedBurst(let summary) = link.sent.last?.result else {
            Issue.record("a burst result: \(String(describing: link.sent.last))")
            return
        }
        #expect(summary.saved == 3)
        #expect(!summary.allSigned)
        #expect(!summary.endedByLostLink)
        #expect(link.sent.last?.unsignedReason == .turnedOff)
        #expect(link.sent.last?.status == .burstReady)
        #expect(model.drive.lastBurst?.end == .stopped)
        #expect(!server.burstGuard.isGuarding)
        // Stop with no burst running changes nothing.
        #expect(update(await server.reply(to: command(.stopBurst))) == PhoneUpdate(status: .burstReady))
    }

    @Test func aStartOutsideBurstOrWithTheCameraStoppedIsRefused() async {
        let clock = FakeClock()
        let (model, _) = await makeModel(clock: clock)
        await model.send(.drive(.setMode(.single)))
        let server = WatchCommandServer(model: model, inbox: ShortcutInbox(), link: FakeWatchLink())
        #expect(update(await server.reply(to: command(.startBurst(delay: .none)))) == PhoneUpdate(status: .ready, result: .notInBurst))
        let stopped = CameraModel(driveOptions: .test, timingOptions: .test, backend: ScriptedBackend(capabilities: CameraModelTests.oneLens), saver: CameraModelTests.saver())
        await stopped.send(.drive(.setMode(.burst)))
        let stoppedServer = WatchCommandServer(model: stopped, inbox: ShortcutInbox(), link: FakeWatchLink())
        #expect(
            update(await stoppedServer.reply(to: command(.startBurst(delay: .none))))
                == PhoneUpdate(status: .unavailable(.notRunning), result: .notTaken(.notRunning)))
        await settle()
        #expect(model.drive.lastBurst == nil)
        #expect(stopped.drive.lastBurst == nil)
    }

    @Test func aDelayCountsDownOnTheSelfTimerThenTakesTheBurst() async {
        let clock = FakeClock()
        let gate = CaptureGate()
        let (model, probe) = await makeModel(clock: clock, gate: gate)
        let link = FakeWatchLink()
        let server = WatchCommandServer(model: model, inbox: ShortcutInbox(), link: link)
        _ = await server.reply(to: command(.startBurst(delay: .threeSeconds)))
        await waitUntil { model.drive.countdown.remainingSeconds == 3 }
        #expect(server.status == .countingDownToBurst(secondsLeft: 3))
        #expect(model.watchStatus == .countingDown(secondsLeft: 3))
        // A photo's countdown, not the watch's burst, stays a photo's.
        #expect(server.isCountingDownToBurst)
        for _ in 0..<3 {
            await waitForSleeps(clock)
            clock.advanceToNextWake()
        }
        await waitUntil { probe.reached == 3 }
        #expect(!server.isCountingDownToBurst)
        #expect(server.status == .burstRunning(count: 2))
        _ = await server.reply(to: command(.stopBurst))
        await gate.open()
        await waitUntil { !link.sent.isEmpty }
        #expect(model.drive.lastBurst?.start == .started)
        guard case .savedBurst = link.sent.last?.result else {
            Issue.record("a burst result")
            return
        }
    }

    /// The guard the app keeps says when the countdown is before the watch's burst, so the
    /// phone's card says "Burst in 10s", and stops saying it when the countdown ends.
    @Test func theGuardKnowsTheCountdownIsBeforeTheWatchsBurst() async {
        let clock = FakeClock()
        let (model, _) = await makeModel(clock: clock)
        let burstGuard = WatchBurstGuard(clock: clock.clock)
        let server = WatchCommandServer(model: model, inbox: ShortcutInbox(), link: FakeWatchLink(), burstGuard: burstGuard)
        #expect(!burstGuard.isCountingDownToBurst)
        _ = await server.reply(to: command(.startBurst(delay: .tenSeconds)))
        await waitUntil { model.drive.countdown.isRunning }
        #expect(burstGuard.isCountingDownToBurst)
        #expect(server.isCountingDownToBurst)
        _ = await server.reply(to: command(.cancelTimer))
        await waitUntil { !burstGuard.isCountingDownToBurst }
        #expect(!model.drive.countdown.isRunning)
        #expect(!server.isCountingDownToBurst)
    }

    /// The Live Activity names the burst during the delay, as the phone's card does, and stays the
    /// burst's activity when the burst begins. It can be seen while the countdown runs: the
    /// countdown is cancelled only in the background, not while Notification Center or Control
    /// Center covers the app, and the Apple Watch's Smart Stack shows the phone's activities.
    @Test func theLiveActivityNamesTheBurstDuringTheWatchsDelay() async {
        let clock = FakeClock()
        let gate = CaptureGate()
        let (model, probe) = await makeModel(clock: clock, gate: gate)
        let burstGuard = WatchBurstGuard(clock: clock.clock)
        let link = FakeWatchLink()
        let server = WatchCommandServer(model: model, inbox: ShortcutInbox(), link: link, burstGuard: burstGuard)
        let presenter = FakeLiveActivities()
        let coordinator = LiveActivityCoordinator(presenter: presenter, backgroundTime: FakeBackgroundTime(), clock: clock.clock)
        coordinator.isEnabled = true
        coordinator.watchBurstGuard = burstGuard
        _ = await server.reply(to: command(.startBurst(delay: .threeSeconds)))
        await waitUntil { model.drive.countdown.remainingSeconds == 3 }
        coordinator.apply(model)
        #expect(presenter.started.last?.kind == .burst)
        #expect(presenter.started.last?.statusLine == .burstIn)
        #expect(presenter.started.last?.countdownEnd != nil)
        // Covered by Notification Center, the app is still in the foreground: nothing changes.
        coordinator.isActive = false
        coordinator.apply(model)
        #expect(presenter.started.count == 1)
        #expect(presenter.ends.isEmpty)
        coordinator.isActive = true
        for _ in 0..<3 {
            await waitForSleeps(clock)
            clock.advanceToNextWake()
        }
        await waitUntil { probe.reached == 3 }
        coordinator.apply(model)
        // The burst's own activity, with its count.
        #expect(coordinator.shown?.kind == .burst)
        #expect(coordinator.shown?.statusLine == .burstPhotosTaken(2))
        _ = await server.reply(to: command(.stopBurst))
        await gate.open()
        await waitUntil { !link.sent.isEmpty }
        // Without the guard, as before it was given, the same delay is the self-timer's.
        coordinator.watchBurstGuard = nil
        coordinator.apply(model)
        #expect(coordinator.shown == nil)
        _ = await server.reply(to: command(.startBurst(delay: .tenSeconds)))
        await waitUntil { model.drive.countdown.isRunning }
        coordinator.apply(model)
        #expect(coordinator.shown?.statusLine == .photoIn)
        _ = await server.reply(to: command(.cancelTimer))
        await waitUntil { !burstGuard.isCountingDownToBurst }
    }

    @Test func cancelTimerEndsTheDelayedBurstBeforeItStarts() async {
        let clock = FakeClock()
        let (model, probe) = await makeModel(clock: clock)
        let link = FakeWatchLink()
        let server = WatchCommandServer(model: model, inbox: ShortcutInbox(), link: link)
        _ = await server.reply(to: command(.startBurst(delay: .tenSeconds)))
        await waitUntil { model.drive.countdown.isRunning }
        #expect(server.status == .countingDownToBurst(secondsLeft: 10))
        let reply = update(await server.reply(to: command(.cancelTimer)))
        #expect(reply?.status == .burstReady)
        await waitUntil { !link.sent.isEmpty }
        #expect(link.sent.last == PhoneUpdate(status: .burstReady, result: .cancelled))
        #expect(probe.reached == 0)
        #expect(!server.isCountingDownToBurst)
    }

    /// A burst that doesn't begin never reports the photos of an earlier press (review F1).
    @Test func aBurstThatDoesNotBeginReportsNoEarlierPhotos() async {
        let clock = FakeClock()
        let (model, probe) = await makeModel(clock: clock)
        let earlier = SavedPhoto(formats: [.raw], isProcessedFallback: false, signature: .signed, metadata: [:])
        model.lastPressPhotos = [earlier, earlier]
        let link = FakeWatchLink()
        let server = WatchCommandServer(model: model, inbox: ShortcutInbox(), link: link)
        // A held press has asked for a burst that hasn't begun: Start Burst would be ignored.
        model.drive.prepareBurst(start: .held)
        _ = await server.reply(to: command(.startBurst(delay: .none)))
        await waitUntil { !link.sent.isEmpty }
        #expect(link.sent.last?.result == .busy)
        #expect(probe.reached == 0)
        model.drive.abandonPreparedBurst()
        #expect(model.drive.lastBurst == nil)
        // A burst that begins reports only its own photos.
        let gate = CaptureGate()
        let (fresh, freshProbe) = await makeModel(clock: clock, gate: gate, heldCapture: 2)
        fresh.lastPressPhotos = [earlier, earlier, earlier]
        let freshLink = FakeWatchLink()
        let freshServer = WatchCommandServer(model: fresh, inbox: ShortcutInbox(), link: freshLink)
        _ = await freshServer.reply(to: command(.startBurst(delay: .none)))
        await waitUntil { freshProbe.reached == 2 }
        _ = await freshServer.reply(to: command(.stopBurst))
        await gate.open()
        await waitUntil { !freshLink.sent.isEmpty }
        guard case .savedBurst(let summary) = freshLink.sent.last?.result else {
            Issue.record("a burst result")
            return
        }
        #expect(summary.saved == 2)
        #expect(!summary.allSigned, "its own unsigned photos, not the earlier signed ones")
    }

    @Test func aCameraThatStopsDuringTheDelayTakesNoBurst() async {
        let clock = FakeClock()
        let backend = ScriptedBackend(capabilities: CameraModelTests.oneLens)
        let (model, probe) = await makeModel(clock: clock, backend: backend)
        let events = Task { await model.observeEvents() }
        defer { events.cancel() }
        let link = FakeWatchLink()
        let server = WatchCommandServer(model: model, inbox: ShortcutInbox(), link: link)
        _ = await server.reply(to: command(.startBurst(delay: .threeSeconds)))
        await waitUntil { model.drive.countdown.isRunning }
        backend.emit(.interrupted(.inUseElsewhere))
        await waitUntil { model.sessionStatus == .interrupted(.inUseElsewhere) }
        for _ in 0..<3 {
            await waitForSleeps(clock)
            clock.advanceToNextWake()
        }
        await waitUntil { !link.sent.isEmpty }
        #expect(link.sent.last == PhoneUpdate(status: .unavailable(.notRunning), result: .notTaken(.notRunning)))
        #expect(probe.reached == 0)
        #expect(!server.burstGuard.isGuarding)
    }

    @Test func theCameraStillEndsAWatchBurstAtItsLimits() async {
        let clock = FakeClock()
        // No capture is held: the burst runs to the most a burst takes.
        let (model, _) = await makeModel(clock: clock, heldCapture: .max)
        let link = FakeWatchLink()
        link.isWatchReachable = false
        let server = WatchCommandServer(model: model, inbox: ShortcutInbox(), link: link)
        _ = await server.reply(to: command(.startBurst(delay: .none)))
        await waitUntil { server.undeliveredResult != nil }
        #expect(model.drive.lastBurst?.end == .limitReached)
        #expect(model.drive.lastBurst?.saved == DriveOptions.test.maximumBurstFrames)
        guard case .savedBurst(let summary) = server.undeliveredResult else {
            Issue.record("a burst result")
            return
        }
        #expect(!summary.endedByLostLink)
        #expect(!server.burstGuard.isWaiting)
        #expect(clock.pendingSleeps == 0)
        #expect(!server.burstGuard.endedByLostLink(model.drive.lastBurst))
    }

    @Test func lowStorageStillEndsAWatchBurst() async {
        let clock = FakeClock()
        let reader = FakeStatusReader(bytes: 0)
        let (model, _) = await makeModel(clock: clock, heldCapture: .max, reader: reader)
        let perPhoto = PhotoSizeEstimate.bytes(for: CameraModelTests.wideRAW, settings: model.saveSettings)
        reader.bytes = perPhoto * 3
        reader.shrinkPerRead = perPhoto / 2
        let link = FakeWatchLink()
        let server = WatchCommandServer(model: model, inbox: ShortcutInbox(), link: link)
        _ = await server.reply(to: command(.startBurst(delay: .none)))
        await waitUntil { !link.sent.isEmpty }
        #expect(model.drive.lastBurst?.end == .storageFull)
        #expect(link.sent.last?.result != nil)
    }

    // MARK: - The guard

    @Test func theGuardEndsTheBurstAtTheGracePeriodNotBefore() async {
        #expect(WatchBurstGuard.gracePeriod == .seconds(5))
        let clock = FakeClock()
        let gate = CaptureGate()
        let (model, probe) = await makeModel(clock: clock, gate: gate)
        let link = FakeWatchLink()
        let server = WatchCommandServer(model: model, inbox: ShortcutInbox(), link: link)
        _ = await server.reply(to: command(.startBurst(delay: .none)))
        await waitUntil { probe.reached == 3 }
        link.isWatchReachable = false
        let lostAt = clock.now
        server.watchReachabilityChanged()
        await waitForSleeps(clock)
        #expect(server.burstGuard.isWaiting)
        // The guard reads its length from `gracePeriod` only.
        #expect(clock.requestedWakes.last == lostAt + WatchBurstGuard.gracePeriod)
        clock.advance(by: 4.9)
        await settle()
        #expect(!model.drive.isBurstStopRequested, "not before the grace period")
        clock.advance(by: 0.1)
        await waitUntil { model.drive.isBurstStopRequested }
        #expect(model.drive.isBurstStopRequested)
        await gate.open()
        await waitUntil { server.undeliveredResult != nil }
        // The burst ends as Stop ends it, and every photo taken is saved.
        #expect(model.drive.lastBurst?.end == .stopped)
        #expect(model.drive.lastBurst?.saved == 3)
        guard case .savedBurst(let summary) = server.undeliveredResult else {
            Issue.record("a burst result")
            return
        }
        #expect(summary.endedByLostLink)
        // Its own reason, which the phone's burst card shows (string 168).
        #expect(server.burstGuard.lastEndedBurst == model.drive.lastBurst)
        #expect(server.burstGuard.endedByLostLink(model.drive.lastBurst))
        #expect(!server.burstGuard.endedByLostLink(nil))
        #expect(!server.burstGuard.isGuarding)
        // The watch hears it with its next request.
        link.isWatchReachable = true
        let next = update(await server.reply(to: command(.requestStatus)))
        guard case .savedBurst(let heard) = next?.result else {
            Issue.record("the result with the next reply")
            return
        }
        #expect(heard.endedByLostLink)
    }

    @Test func aWatchBackWithinTheGracePeriodKeepsTheBurst() async {
        let clock = FakeClock()
        let gate = CaptureGate()
        let (model, probe) = await makeModel(clock: clock, gate: gate)
        let link = FakeWatchLink()
        let server = WatchCommandServer(model: model, inbox: ShortcutInbox(), link: link)
        _ = await server.reply(to: command(.startBurst(delay: .none)))
        await waitUntil { probe.reached == 3 }
        link.isWatchReachable = false
        server.watchReachabilityChanged()
        await waitForSleeps(clock)
        // A second report of the same thing doesn't start a second wait.
        server.watchReachabilityChanged()
        clock.advance(by: 4)
        link.isWatchReachable = true
        server.watchReachabilityChanged()
        #expect(!server.burstGuard.isWaiting)
        clock.advance(by: 10)
        await settle()
        #expect(!model.drive.isBurstStopRequested)
        #expect(model.drive.burstProgress != nil, "the burst continues")
        _ = await server.reply(to: command(.stopBurst))
        await gate.open()
        await waitUntil { link.sent.contains { $0.result != nil } }
        guard case .savedBurst(let summary) = link.sent.last(where: { $0.result != nil })?.result else {
            Issue.record("a burst result")
            return
        }
        #expect(!summary.endedByLostLink)
        #expect(server.burstGuard.lastEndedBurst == nil)
    }

    @Test func aWatchAlreadyOutOfReachWhenTheBurstStartsStartsTheGracePeriod() async {
        let clock = FakeClock()
        let gate = CaptureGate()
        let (model, probe) = await makeModel(clock: clock, gate: gate)
        let link = FakeWatchLink()
        let server = WatchCommandServer(model: model, inbox: ShortcutInbox(), link: link)
        _ = await server.reply(to: command(.startBurst(delay: .threeSeconds)))
        await waitUntil { model.drive.countdown.isRunning }
        // Out of reach during the countdown: nothing is guarded yet.
        link.isWatchReachable = false
        server.watchReachabilityChanged()
        #expect(!server.burstGuard.isWaiting)
        for _ in 0..<3 {
            await waitForSleeps(clock)
            clock.advanceToNextWake()
        }
        await waitUntil { probe.reached == 3 }
        #expect(server.burstGuard.isWaiting)
        await waitForSleeps(clock)
        clock.advance(by: 5)
        await waitUntil { model.drive.isBurstStopRequested }
        await gate.open()
        await waitUntil { server.undeliveredResult != nil }
        #expect(server.burstGuard.endedByLostLink(model.drive.lastBurst))
    }

    @Test func theGuardDoesNothingWithoutAWatchBurst() async {
        let clock = FakeClock()
        let burstGuard = WatchBurstGuard(clock: clock.clock)
        burstGuard.reachabilityChanged(isWatchReachable: false)
        #expect(!burstGuard.isWaiting)
        #expect(!burstGuard.end(nil))
        #expect(burstGuard.lastEndedBurst == nil)
        // The guard of a server made without one uses the model's clock.
        let (model, _) = await makeModel(clock: clock)
        let server = WatchCommandServer(model: model, inbox: ShortcutInbox(), link: FakeWatchLink(), burstGuard: burstGuard)
        #expect(server.burstGuard === burstGuard)
    }

    // MARK: - The watch's model

    @Test func theWatchsButtonInBurst() async {
        let link = FakePhoneLink(update: PhoneUpdate(status: .burstReady))
        let remote = WatchRemote(link: link)
        await remote.refresh()
        #expect(remote.display == .burstReady)
        #expect(remote.mainAction == .startBurst && remote.isMainActionEnabled)
        #expect(!remote.canTakePhoto && !remote.canStopBurst && !remote.canCancelTimer)
        // Take Photo and Stop do nothing in Burst.
        await remote.takePhoto()
        await remote.stopBurst()
        #expect(link.sent == [.requestStatus])
        remote.delay = .tenSeconds
        await remote.startBurst()
        #expect(link.sent.last == .startBurst(delay: .tenSeconds))
        #expect(remote.isAwaitingResult && remote.isAwaitingBurst)
        // Sent and not begun yet: Start Burst stays, disabled.
        #expect(remote.display == .burstReady)
        #expect(!remote.isMainActionEnabled)
        await remote.startBurst()
        #expect(link.sent.count == 2)
        let states: [(WatchStatus, WatchRemote.Display, WatchRemote.MainAction, Bool)] = [
            (.countingDownToBurst(secondsLeft: 9), .countingDownToBurst(secondsLeft: 9), .cancelTimer, true),
            (.burstRunning(count: 4), .burstRunning(count: 4), .stopBurst, true),
            (.burstSaving(count: 4), .burstSaving(count: 4), .startBurst, false),
            (.countingDown(secondsLeft: 3), .countingDown(secondsLeft: 3), .cancelTimer, true),
            (.busy, .waiting, .takePhoto, false),
            (.unavailable(.notRunning), .unavailable(.notRunning), .takePhoto, false),
            // Unavailable with no result ended the wait, so a ready camera takes a photo again.
            (.ready, .ready, .takePhoto, true),
        ]
        for (status, display, action, isEnabled) in states {
            remote.receive(WatchMessageCoding.encode(PhoneUpdate(status: status)))
            #expect(remote.display == display)
            #expect(remote.mainAction == action)
            #expect(remote.isMainActionEnabled == isEnabled)
        }
        remote.receive(WatchMessageCoding.encode(PhoneUpdate(status: .countingDownToBurst(secondsLeft: 9))))
        await remote.performMainAction()
        #expect(link.sent.last == .cancelTimer)
        remote.receive(WatchMessageCoding.encode(PhoneUpdate(status: .burstRunning(count: 4))))
        await remote.performMainAction()
        #expect(link.sent.last == .stopBurst)
    }

    @Test func aPhotoAskedForInBurstWaitsAsAPhoto() async {
        var replies = [PhoneUpdate(status: .ready), PhoneUpdate(status: .burstReady)]
        let link = FakePhoneLink { _ in WatchMessageCoding.encode(replies.removeFirst()) }
        let remote = WatchRemote(link: link)
        await remote.refresh()
        await remote.performMainAction()
        #expect(link.sent.last == .takePhoto(delay: .none))
        // The phone changed to Burst before it answered: the watch still waits for the photo.
        #expect(remote.display == .waiting)
    }

    @Test func aLostLinkDuringTheWatchsBurstSaysTheBurstEnds() async {
        let link = FakePhoneLink(update: PhoneUpdate(status: .burstReady))
        let remote = WatchRemote(link: link)
        await remote.refresh()
        await remote.startBurst()
        remote.receive(WatchMessageCoding.encode(PhoneUpdate(status: .burstRunning(count: 6))))
        await remote.reachabilityChanged(isReachable: false)
        #expect(remote.display == .phoneNotReachableDuringBurst)
        #expect(remote.mainAction == .stopBurst)
        #expect(!remote.isMainActionEnabled)
        #expect(remote.isAwaitingBurst)
        // Back within the grace period: the running burst, with the phone's count.
        link.reply = { _ in WatchMessageCoding.encode(PhoneUpdate(status: .burstRunning(count: 9))) }
        await remote.reachabilityChanged(isReachable: true)
        #expect(remote.display == .burstRunning(count: 9))
        // After it: Burst ready, with the result.
        let summary = WatchBurstSummary(saved: 9, allSigned: true, seconds: 3, rate: 2.7, endedByLostLink: true)
        link.reply = { _ in WatchMessageCoding.encode(PhoneUpdate(status: .burstReady, result: .savedBurst(summary))) }
        await remote.reachabilityChanged(isReachable: false)
        await remote.reachabilityChanged(isReachable: true)
        #expect(remote.display == .burstReady)
        #expect(remote.lastResult == .savedBurst(summary))
        #expect(!remote.isAwaitingBurst)
        // A lost link with no burst of the watch's is the plain warning.
        link.reply = { _ in WatchMessageCoding.encode(PhoneUpdate(status: .burstReady)) }
        await remote.startBurst()
        remote.receive(WatchMessageCoding.encode(PhoneUpdate(status: .burstRunning(count: 2))))
        await remote.reachabilityChanged(isReachable: false)
        #expect(remote.isAwaitingBurst)
        // Back with a status that shows no burst and no result (review F2): no longer awaited.
        link.reply = { _ in WatchMessageCoding.encode(PhoneUpdate(status: .burstSaving(count: 2))) }
        await remote.reachabilityChanged(isReachable: true)
        #expect(remote.isAwaitingBurst, "still under way")
        link.reply = { _ in WatchMessageCoding.encode(PhoneUpdate(status: .burstReady)) }
        await remote.refresh()
        #expect(!remote.isAwaitingBurst)
        #expect(remote.display == .burstReady && remote.canStartBurst)
        await remote.reachabilityChanged(isReachable: false)
        #expect(remote.display == .phoneNotReachable)
    }

    // MARK: - Both sides together

    @Test func theWatchStartsAndStopsABurstOnThePhone() async {
        let clock = FakeClock()
        let gate = CaptureGate()
        let (model, probe) = await makeModel(clock: clock, gate: gate)
        let watchLink = FakeWatchLink()
        let server = WatchCommandServer(model: model, inbox: ShortcutInbox(), link: watchLink)
        let remote = WatchRemote(link: FakePhoneLink { await server.reply(to: $0) })
        watchLink.onDelivery = { remote.receive($0) }
        let updates = Task { await server.sendStatusChanges() }
        defer { updates.cancel() }
        await remote.refresh()
        #expect(remote.display == .burstReady)
        #expect(remote.mainAction == .startBurst)
        #expect(remote.isMainActionEnabled)
        await remote.performMainAction()
        await waitUntil { probe.reached == 3 }
        await waitUntil { remote.display == .burstRunning(count: 2) }
        #expect(remote.display == .burstRunning(count: 2))
        #expect(remote.mainAction == .stopBurst)
        #expect(remote.isMainActionEnabled)
        #expect(remote.isAwaitingBurst)
        await remote.performMainAction()
        await gate.open()
        await waitUntil { remote.lastResult != nil }
        guard case .savedBurst(let summary) = remote.lastResult else {
            Issue.record("a burst result")
            return
        }
        #expect(summary.saved == 3)
        #expect(remote.lastUnsignedReason == .turnedOff)
        #expect(!remote.isAwaitingBurst)
        await waitUntil { remote.display == .burstReady }
        #expect(remote.display == .burstReady)
    }
}
