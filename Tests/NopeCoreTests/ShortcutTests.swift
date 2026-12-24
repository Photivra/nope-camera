import Foundation
import Testing

@testable import NopeCore

/// Siri and Shortcuts requests through `ShortcutInbox` and `CameraModel` (issue #62).
@MainActor
struct ShortcutTests {
    /// A sleep that never ends unless cancelled, so timeouts don't pass during a test.
    static let neverTimesOut: @Sendable (Double) async throws -> Void = { _ in
        try await Task.sleep(for: .seconds(3600))
    }

    /// A sleep in which the inbox's start timeout (``ShortcutInbox/startTimeoutSeconds``) passes
    /// at once and every other wait, such as a request's limit for its photos (issue #149), never
    /// does.
    static let startTimeoutPassesAtOnce = WaitLog.sleep(WaitLog(), ending: [ShortcutInbox.startTimeoutSeconds])

    /// A model that has started, with the fake save pipeline (no signer, so photos are unsigned).
    func makeModel(
        _ backend: ScriptedBackend = ScriptedBackend(capabilities: CameraModelTests.oneLens),
        sleep: @escaping @Sendable (Double) async throws -> Void = { _ in }, start: Bool = true
    ) async -> CameraModel {
        let model = CameraModel(driveOptions: .test, timingOptions: .test, backend: backend, saver: CameraModelTests.saver(), sleep: sleep)
        if start { await model.send(.start) }
        return model
    }

    /// Submits a request and serves it, returning the outcome.
    func run(
        _ request: ShortcutRequest, on model: CameraModel, inbox: ShortcutInbox = ShortcutInbox(sleep: neverTimesOut)
    ) async -> ShortcutOutcome {
        let server = Task { await model.serveShortcuts(from: inbox) }
        defer { server.cancel() }
        // As in the app, where the camera screen serves the inbox before Siri's request arrives.
        await waitUntil { inbox.isServed }
        return await inbox.submit(request)
    }

    static func photo(_ signature: SignatureStatus) -> SavedPhoto {
        SavedPhoto(formats: [.raw], isProcessedFallback: false, signature: signature, metadata: [:])
    }

    // MARK: - Values

    @Test func delaysAreCheckedAndCustomReplacesThePreset() {
        #expect(PhotoShortcut().delaySeconds == 0)
        #expect(PhotoShortcut().lens == nil)
        #expect(PhotoShortcut(delaySeconds: -4).delaySeconds == 0)
        #expect(PhotoShortcut(delaySeconds: 25, lens: .front).delaySeconds == 25)
        #expect(PhotoShortcut(delaySeconds: 25, lens: .front).lens == .front)
        #expect(PhotoShortcut(delaySeconds: 600).delaySeconds == PhotoShortcut.maximumDelaySeconds)
        #expect(PhotoShortcut(timer: nil, customDelaySeconds: nil).delaySeconds == 0)
        #expect(PhotoShortcut(timer: .threeSeconds, customDelaySeconds: nil).delaySeconds == 3)
        #expect(PhotoShortcut(timer: .tenSeconds, customDelaySeconds: 7, lens: .wide).delaySeconds == 7)
        #expect(PhotoShortcut(timer: .tenSeconds, customDelaySeconds: 0).delaySeconds == 0)
        #expect(PhotoShortcut(timer: .tenSeconds, customDelaySeconds: 7, lens: .wide).lens == .wide)
    }

    @Test func outcomesReportOnlyWhetherPhotosWereSavedAndSigned() async {
        let model = await makeModel(start: false)
        #expect(model.outcome(of: .saved(Self.photo(.signed))) == .saved(isSigned: true))
        #expect(model.outcome(of: .saved(Self.photo(.unsigned(.turnedOff)))) == .saved(isSigned: false))
        #expect(
            model.outcome(of: .savedBracket([Self.photo(.signed), Self.photo(.signed)])) == .savedSeveral(count: 2, allSigned: true))
        #expect(
            model.outcome(of: .savedBurst([Self.photo(.signed), Self.photo(.unsigned(.failed))]))
                == .savedSeveral(count: 2, allSigned: false))
        #expect(model.outcome(of: .failed(.saveFailed)) == .notSaved(.saveFailed))
        #expect(model.outcome(of: .idle) == .notSaved(.notRunning))
        #expect(model.outcome(of: .capturing) == .notSaved(.notRunning))
        // Nothing saved before the failure: not saved, whatever was planned.
        #expect(model.outcome(of: .failed(.saveFailed), planned: 3) == .notSaved(.saveFailed))
        #expect(model.outcome(of: .saved(Self.photo(.signed)), planned: 1) == .saved(isSigned: true))
        #expect(ShortcutOutcome.savedSome(saved: 2, total: 5).photosSaved == 2)
        #expect(ShortcutOutcome.focusBracketBlockedByAstro.photosSaved == 0)
    }

    // MARK: - Taking photos

    @Test func takesOnePhotoAtOnceWhateverTheDriveMode() async {
        let backend = ScriptedBackend(capabilities: CameraModelTests.oneLens)
        let model = await makeModel(backend)
        await model.send(.drive(.setMode(.burst)))
        let outcome = await run(.takePhoto(PhotoShortcut()), on: model)
        #expect(outcome == .saved(isSigned: false))
        #expect(await backend.captureRequests.count == 1)
        #expect(model.drive.mode == .burst)
    }

    @Test func aDelayRunsTheSelfTimerThenTakesThePhoto() async {
        let ticker = Ticker()
        let backend = ScriptedBackend(capabilities: CameraModelTests.oneLens)
        let model = await makeModel(backend, sleep: { _ in await ticker.sleep() })
        let inbox = ShortcutInbox(sleep: Self.neverTimesOut)
        let server = Task { await model.serveShortcuts(from: inbox) }
        defer { server.cancel() }
        let request = Task { await inbox.submit(.takePhoto(PhotoShortcut(delaySeconds: 2))) }
        await waitUntil { model.drive.countdown.remainingSeconds == 2 }
        #expect(model.drive.countdown.remainingSeconds == 2)
        #expect(await backend.captureRequests.isEmpty)
        await tick(ticker)
        // The next tick only after the countdown has moved on, so it isn't lost on a busy Mac.
        await waitUntil { model.drive.countdown.remainingSeconds == 1 }
        await tick(ticker)
        #expect(await request.value == .saved(isSigned: false))
        #expect(await backend.captureRequests.count == 1)
    }

    @Test func aCancelledCountdownTakesNoPhoto() async {
        let ticker = Ticker()
        let backend = ScriptedBackend(capabilities: CameraModelTests.oneLens)
        let model = await makeModel(backend, sleep: { _ in await ticker.sleep() })
        let inbox = ShortcutInbox(sleep: Self.neverTimesOut)
        let server = Task { await model.serveShortcuts(from: inbox) }
        defer { server.cancel() }
        let request = Task { await inbox.submit(.takePhoto(PhotoShortcut(delaySeconds: 10))) }
        await waitUntil { model.drive.countdown.isRunning }
        await model.send(.drive(.cancelTimer))
        #expect(await request.value == .cancelled)
        #expect(await backend.captureRequests.isEmpty)
    }

    @Test func aCameraThatStopsDuringTheCountdownIsReported() async {
        let ticker = Ticker()
        let backend = ScriptedBackend(capabilities: CameraModelTests.oneLens)
        let model = await makeModel(backend, sleep: { _ in await ticker.sleep() })
        let events = Task { await model.observeEvents() }
        defer { events.cancel() }
        let inbox = ShortcutInbox(sleep: Self.neverTimesOut)
        let server = Task { await model.serveShortcuts(from: inbox) }
        defer { server.cancel() }
        let request = Task { await inbox.submit(.takePhoto(PhotoShortcut(delaySeconds: 1))) }
        await waitUntil { model.drive.countdown.isRunning }
        backend.emit(.interrupted(.inUseElsewhere))
        await waitUntil { model.sessionStatus == .interrupted(.inUseElsewhere) }
        await tick(ticker)
        #expect(await request.value == .cameraUnavailable(.notRunning))
        #expect(await backend.captureRequests.isEmpty)
    }

    @Test func aFailedPhotoIsReported() async {
        let backend = ScriptedBackend(capabilities: CameraModelTests.oneLens, captureError: .captureFailed)
        let model = await makeModel(backend)
        #expect(await run(.takePhoto(PhotoShortcut()), on: model) == .notSaved(.captureFailed))
    }

    @Test func aRunningCountdownMakesTheRequestBusy() async {
        let ticker = Ticker()
        let backend = ScriptedBackend(capabilities: CameraModelTests.oneLens)
        let model = await makeModel(backend, sleep: { _ in await ticker.sleep() })
        await model.send(.drive(.startTimer(seconds: 5)))
        #expect(await run(.takePhoto(PhotoShortcut()), on: model) == .busy)
        model.drive.countdown.cancel()
    }

    // MARK: - Lenses

    @Test func switchesToTheLensAskedFor() async {
        let backend = ScriptedBackend(capabilities: CameraModelTests.twoLenses)
        let model = await makeModel(backend)
        #expect(model.selectedLens?.kind == .wide)
        let outcome = await run(.takePhoto(PhotoShortcut(lens: .telephoto)), on: model)
        #expect(outcome == .saved(isSigned: false))
        #expect(model.selectedLens?.kind == .telephoto)
        #expect(await backend.captureRequests.last?.lens.kind == .telephoto)
        // The lens already in use is kept.
        #expect(await run(.takePhoto(PhotoShortcut(lens: .telephoto)), on: model) == .saved(isSigned: false))
        #expect(await backend.startRequests.count == 2)
    }

    @Test func aMissingLensTakesNoPhoto() async {
        let backend = ScriptedBackend(capabilities: CameraModelTests.twoLenses)
        let model = await makeModel(backend)
        #expect(await run(.takePhoto(PhotoShortcut(lens: .front)), on: model) == .lensUnavailable)
        #expect(await backend.captureRequests.isEmpty)
    }

    @Test func aLensThatFailsToStartIsReported() async {
        let backend = ScriptedBackend(capabilities: CameraModelTests.twoLenses, startErrors: [nil, .configurationFailed])
        let model = await makeModel(backend)
        let outcome = await run(.takePhoto(PhotoShortcut(lens: .telephoto)), on: model)
        #expect(outcome == .cameraUnavailable(.notRunning))
        #expect(await backend.captureRequests.isEmpty)
    }

    // MARK: - Camera states

    @Test(arguments: [
        (CameraPermission.notDetermined, CameraUnavailability.needsPermission),
        (.denied, .permissionDenied),
        (.restricted, .permissionDenied),
    ])
    func permissionProblemsAreReported(permission: CameraPermission, reason: CameraUnavailability) async {
        let backend = ScriptedBackend(permission: permission, capabilities: CameraModelTests.oneLens)
        let model = await makeModel(backend)
        #expect(await run(.takePhoto(PhotoShortcut()), on: model) == .cameraUnavailable(reason))
    }

    @Test func aDeviceWithoutACameraIsReported() async {
        let model = await makeModel(ScriptedBackend(capabilities: DeviceCapabilities(lenses: [])))
        #expect(model.state == .unavailable)
        #expect(await run(.takePhoto(PhotoShortcut()), on: model) == .cameraUnavailable(.noCamera))
    }

    @Test func aPausedCameraIsReported() async {
        let backend = ScriptedBackend(capabilities: CameraModelTests.oneLens)
        let model = await makeModel(backend)
        let events = Task { await model.observeEvents() }
        defer { events.cancel() }
        backend.emit(.interrupted(.inUseElsewhere))
        await waitUntil { model.sessionStatus == .interrupted(.inUseElsewhere) }
        #expect(await run(.takePhoto(PhotoShortcut()), on: model) == .cameraUnavailable(.notRunning))
    }

    /// Siri brought the app back from the background: its request arrives before the system ends the
    /// camera's background interruption, and the photo is taken once it does (issue #126).
    @Test func waitsForTheCameraToComeBackFromTheBackground() async {
        let backend = ScriptedBackend(capabilities: CameraModelTests.oneLens)
        let model = await makeModel(backend)
        let events = Task { await model.observeEvents() }
        defer { events.cancel() }
        backend.emit(.interrupted(.backgrounded))
        await waitUntil { model.sessionStatus == .interrupted(.backgrounded) }
        var outcome: ShortcutOutcome?
        let request = Task { outcome = await run(.takePhoto(PhotoShortcut()), on: model) }
        // Yields on the main actor, where the request runs, so it reaches its wait before the
        // interruption ends. An answer by now means that it didn't wait.
        await waitUntil(sleeps: 0) { outcome != nil }
        #expect(outcome == nil)
        #expect(await backend.captureRequests.isEmpty)
        backend.emit(.interruptionEnded)
        await request.value
        #expect(outcome == .saved(isSigned: false))
        #expect(await backend.captureRequests.count == 1)
    }

    /// The camera doesn't come back in time: the request ends with the app's own answer.
    @Test func aCameraThatStaysInTheBackgroundTimesOut() async {
        let backend = ScriptedBackend(capabilities: CameraModelTests.oneLens)
        let model = await makeModel(backend)
        let events = Task { await model.observeEvents() }
        defer { events.cancel() }
        backend.emit(.interrupted(.backgrounded))
        await waitUntil { model.sessionStatus == .interrupted(.backgrounded) }
        let outcome = await run(
            .takePhoto(PhotoShortcut()), on: model, inbox: ShortcutInbox(sleep: Self.startTimeoutPassesAtOnce))
        #expect(outcome == .cameraUnavailable(.notRunning))
        #expect(await backend.captureRequests.isEmpty)
    }

    @Test func waitsForTheCameraToStart() async {
        let backend = ScriptedBackend(capabilities: CameraModelTests.oneLens)
        let model = await makeModel(backend, start: false)
        let inbox = ShortcutInbox(sleep: Self.neverTimesOut)
        let server = Task { await model.serveShortcuts(from: inbox) }
        defer { server.cancel() }
        let request = Task { await inbox.submit(.takePhoto(PhotoShortcut())) }
        await settle()
        #expect(await backend.captureRequests.isEmpty)
        await model.send(.start)
        #expect(await request.value == .saved(isSigned: false))
    }

    @Test func aCameraThatNeverStartsTimesOut() async {
        let model = await makeModel(start: false)
        let outcome = await run(.takePhoto(PhotoShortcut()), on: model, inbox: ShortcutInbox(sleep: { _ in }))
        #expect(outcome == .cameraUnavailable(.notRunning))
    }

    // MARK: - Inbox

    @Test func aRequestNoCameraScreenTakesTimesOut() async {
        let inbox = ShortcutInbox(sleep: { _ in })
        #expect(await inbox.submit(.takePhoto(PhotoShortcut())) == .cameraUnavailable(.notRunning))
    }

    @Test func requestsWaitForTheCameraScreenInOrder() async {
        let backend = ScriptedBackend(capabilities: CameraModelTests.twoLenses)
        let model = await makeModel(backend)
        let inbox = ShortcutInbox(sleep: Self.neverTimesOut)
        let first = Task { await inbox.submit(.takePhoto(PhotoShortcut(lens: .telephoto))) }
        await settle()
        let second = Task { await inbox.submit(.takePhoto(PhotoShortcut(lens: .front))) }
        await settle()
        let server = Task { await model.serveShortcuts(from: inbox) }
        defer { server.cancel() }
        #expect(await first.value == .saved(isSigned: false))
        #expect(await second.value == .lensUnavailable)
    }

    @Test func aCancelledServerStopsWaiting() async {
        let inbox = ShortcutInbox(sleep: Self.neverTimesOut)
        let server = Task { await inbox.next() }
        await settle()
        server.cancel()
        #expect(await server.value == nil)
        // A server whose task is already cancelled stops at once.
        let cancelled = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return await inbox.next()
        }
        #expect(await cancelled.value == nil)
    }

    @Test func aSecondServerReplacesTheFirst() async {
        let inbox = ShortcutInbox(sleep: Self.neverTimesOut)
        let first = Task { await inbox.next() }
        await settle()
        let second = Task { await inbox.next() }
        #expect(await first.value == nil)
        let request = Task { await inbox.submit(.takePhoto(PhotoShortcut(delaySeconds: 3))) }
        let pending = await second.value
        #expect(pending?.request == .takePhoto(PhotoShortcut(delaySeconds: 3)))
        pending?.finish(.busy)
        pending?.finish(.cancelled)
        #expect(await request.value == .busy)
    }

    @Test func aCancelledServerDoesNotEndTheServerThatReplacedIt() async {
        let inbox = ShortcutInbox(sleep: Self.neverTimesOut)
        let first = Task { await inbox.next() }
        await waitUntil { inbox.isServed }
        // The first server's cancellation ends its wait in a main-actor task, which runs only
        // after the second server has taken over.
        let second = Task { @MainActor in
            first.cancel()
            return await inbox.next()
        }
        #expect(await first.value == nil)
        #expect(inbox.isServed)
        let request = Task { await inbox.submit(.takePhoto(PhotoShortcut())) }
        let pending = await second.value
        #expect(pending?.request == .takePhoto(PhotoShortcut()))
        guard let pending else { return request.cancel() }
        pending.finish(.busy)
        #expect(await request.value == .busy)
    }

    @Test func aCancelledCallerLeavesTheWaitingServerAlone() async {
        let inbox = ShortcutInbox(sleep: Self.neverTimesOut)
        let server = Task { await inbox.next() }
        await waitUntil { inbox.isServed }
        let cancelled = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return await inbox.next()
        }
        #expect(await cancelled.value == nil)
        #expect(inbox.isServed)
        let request = Task { await inbox.submit(.selectLens(.front)) }
        let pending = await server.value
        #expect(pending?.request == .selectLens(.front))
        guard let pending else { return request.cancel() }
        pending.finish(.lensUnavailable)
        #expect(await request.value == .lensUnavailable)
    }

    @Test func stoppingDoesNotWaitBehindALongerRequest() async {
        let ticker = Ticker()
        let backend = ScriptedBackend(capabilities: CameraModelTests.oneLens)
        let model = await makeModel(backend, sleep: { _ in await ticker.sleep() })
        // The start timeouts pass at once: a request left waiting in the queue would end at once.
        let inbox = ShortcutInbox(sleep: Self.startTimeoutPassesAtOnce)
        let server = Task { await model.serveShortcuts(from: inbox) }
        defer { server.cancel() }
        await waitUntil { inbox.isServed }
        let photo = Task { await inbox.submit(.takePhoto(PhotoShortcut(delaySeconds: 10))) }
        await waitUntil { model.drive.countdown.isRunning }
        #expect(ShortcutRequest.setLight(isOn: false).isInstant && ShortcutRequest.stopInterval.isInstant)
        #expect(await inbox.submit(.setLight(isOn: false)) == .lightOff)
        #expect(await inbox.submit(.stopInterval) == .noIntervalRunning)
        #expect(model.drive.countdown.isRunning, "the countdown goes on")
        await model.send(.drive(.cancelTimer))
        #expect(await photo.value == .cancelled)
    }

    @Test func aRequestLeftWaitingBehindAnotherSaysSo() async {
        let ticker = Ticker()
        let backend = ScriptedBackend(capabilities: CameraModelTests.twoLenses)
        let model = await makeModel(backend, sleep: { _ in await ticker.sleep() })
        let inbox = ShortcutInbox(sleep: Self.startTimeoutPassesAtOnce)
        let server = Task { await model.serveShortcuts(from: inbox) }
        defer { server.cancel() }
        await waitUntil { inbox.isServed }
        let photo = Task { await inbox.submit(.takePhoto(PhotoShortcut(delaySeconds: 10))) }
        await waitUntil { model.drive.countdown.isRunning }
        #expect(!ShortcutRequest.selectLens(.telephoto).isInstant)
        // The camera is running; it is busy with the countdown, so the request isn't taken.
        #expect(await inbox.submit(.selectLens(.telephoto)) == .busyWithEarlierRequest)
        #expect(model.selectedLens?.kind != .telephoto)
        await model.send(.drive(.cancelTimer))
        #expect(await photo.value == .cancelled)
        // Once the earlier request ended, the next one is taken.
        #expect(await inbox.submit(.selectLens(.telephoto)) == .lensSelected(.telephoto))
    }

    /// Final review of 1.0.0, S9: the system ended the intent while its request waited.
    @Test func aCancelledRequestStillQueuedIsNeverPerformed() async {
        let inbox = ShortcutInbox(sleep: Self.neverTimesOut)
        let withdrawn = Task { await inbox.submit(.takePhoto(PhotoShortcut(lens: .telephoto))) }
        await settle()
        withdrawn.cancel()
        #expect(await withdrawn.value == .cameraUnavailable(.notRunning))
        // The camera screen that opens later gets only the next request.
        let server = Task { await inbox.next() }
        let next = Task { await inbox.submit(.takePhoto(PhotoShortcut())) }
        let pending = await server.value
        #expect(pending?.request == .takePhoto(PhotoShortcut()))
        guard let pending else { return next.cancel() }
        pending.finish(.busy)
        #expect(await next.value == .busy)
    }

    @Test func aCancelledRequestAlreadyTakenRunsToItsEnd() async {
        let inbox = ShortcutInbox(sleep: Self.neverTimesOut)
        let server = Task { await inbox.next() }
        await waitUntil { inbox.isServed }
        let request = Task { await inbox.submit(.takePhoto(PhotoShortcut())) }
        let pending = await server.value
        request.cancel()
        await settle()
        guard let pending else { return }
        pending.finish(.saved(isSigned: false))
        #expect(await request.value == .saved(isSigned: false))
    }

    @Test func aRequestTakenAtOnceDoesNotTimeOut() async {
        let backend = ScriptedBackend(capabilities: CameraModelTests.oneLens)
        let model = await makeModel(backend)
        // The start timeouts pass at once, but the camera screen already waits for the request.
        let inbox = ShortcutInbox(sleep: Self.startTimeoutPassesAtOnce)
        let server = Task { await model.serveShortcuts(from: inbox) }
        defer { server.cancel() }
        await settle()
        #expect(await inbox.submit(.takePhoto(PhotoShortcut())) == .saved(isSigned: false))
    }

    @Test func theDefaultTimeoutSleeps() async {
        let inbox = ShortcutInbox()
        #expect(await inbox.wait(timeoutSeconds: 0.01) { false } == false)
    }

    @Test func aWaitEndsAtItsTimeout() async {
        let inbox = ShortcutInbox(sleep: { _ in })
        let model = await makeModel(start: false)
        #expect(await inbox.wait(timeoutSeconds: 1) { model.state != .starting } == false)
        await model.send(.start)
        #expect(await inbox.wait(timeoutSeconds: 1) { model.state != .starting })
    }

    // MARK: - Count

    @Test func countsAreChecked() {
        #expect(PhotoShortcut().count == 1)
        #expect(PhotoShortcut(count: 0).count == 1)
        #expect(PhotoShortcut(count: 7).count == 7)
        #expect(PhotoShortcut(count: 500).count == 500)
        #expect(PhotoShortcut(count: 500).limited(by: .test).count == DriveOptions.test.maximumBurstFrames)
        #expect(PhotoShortcut(count: 7).limited(by: TestConfiguration.secondDrive).count == 7)
        let watch = PhotoShortcut(delaySeconds: 3, lens: .front, count: 40, appliesBracketInApp: true, waitsForTheResult: true)
        #expect(
            watch.limited(by: TestConfiguration.secondDrive)
                == PhotoShortcut(delaySeconds: 3, lens: .front, count: 16, appliesBracketInApp: true, waitsForTheResult: true))
        #expect(PhotoShortcut(timer: nil, customDelaySeconds: nil).count == 1)
        #expect(PhotoShortcut(timer: .threeSeconds, customDelaySeconds: nil, count: 4).count == 4)
    }

    @Test func aCountTakesABurstOfThatManyFrames() async {
        let backend = ScriptedBackend(capabilities: CameraModelTests.oneLens)
        let model = await makeModel(backend)
        let outcome = await run(.takePhoto(PhotoShortcut(count: 3)), on: model)
        #expect(outcome == .savedSeveral(count: 3, allSigned: false))
        #expect(await backend.captureRequests.count == 3)
        #expect(model.drive.lastBurst.outcome == BurstOutcome(end: .countReached, saved: 3))
        #expect(model.drive.mode == .single)
    }

    @Test func theLargestCountEndsAtTheMaximum() async {
        let backend = ScriptedBackend(capabilities: CameraModelTests.oneLens)
        let model = await makeModel(backend)
        let outcome = await run(.takePhoto(PhotoShortcut(count: DriveOptions.test.maximumBurstFrames)), on: model)
        #expect(outcome == .savedSeveral(count: DriveOptions.test.maximumBurstFrames, allSigned: false))
        #expect(model.drive.lastBurst.outcome == BurstOutcome(end: .limitReached, saved: DriveOptions.test.maximumBurstFrames))
    }

    @Test func aDelayWithACountTakesTheBurstAfterTheCountdown() async {
        let ticker = Ticker()
        let backend = ScriptedBackend(capabilities: CameraModelTests.oneLens)
        let model = await makeModel(backend, sleep: { _ in await ticker.sleep() })
        let inbox = ShortcutInbox(sleep: Self.neverTimesOut)
        let server = Task { await model.serveShortcuts(from: inbox) }
        defer { server.cancel() }
        let request = Task { await inbox.submit(.takePhoto(PhotoShortcut(delaySeconds: 1, count: 2))) }
        await waitUntil { model.drive.countdown.isRunning }
        #expect(await backend.captureRequests.isEmpty)
        await tick(ticker)
        #expect(await request.value == .savedSeveral(count: 2, allSigned: false))
        #expect(await backend.captureRequests.count == 2)
    }

    // MARK: - Switching lenses

    @Test func switchesLenses() async {
        let backend = ScriptedBackend(capabilities: CameraModelTests.twoLenses)
        let model = await makeModel(backend)
        #expect(await run(.selectLens(.telephoto), on: model) == .lensSelected(.telephoto))
        #expect(model.selectedLens?.kind == .telephoto)
        // The lens in use is kept, without restarting the camera.
        #expect(await run(.selectLens(.telephoto), on: model) == .lensSelected(.telephoto))
        #expect(await backend.startRequests.count == 2)
        #expect(await run(.selectLens(.front), on: model) == .lensUnavailable)
        #expect(await backend.captureRequests.isEmpty)
    }

    @Test func switchingLensesWaitsForACountdown() async {
        let ticker = Ticker()
        let backend = ScriptedBackend(capabilities: CameraModelTests.twoLenses)
        let model = await makeModel(backend, sleep: { _ in await ticker.sleep() })
        await model.send(.drive(.startTimer(seconds: 5)))
        #expect(await run(.selectLens(.telephoto), on: model) == .lensBusy)
        #expect(model.selectedLens?.kind == .wide)
        model.drive.countdown.cancel()
    }

    @Test func aLensSwitchTheCameraCanNotDoIsReported() async {
        let denied = ScriptedBackend(permission: .denied, capabilities: CameraModelTests.twoLenses)
        #expect(await run(.selectLens(.telephoto), on: await makeModel(denied)) == .cameraUnavailable(.permissionDenied))
        let failing = ScriptedBackend(capabilities: CameraModelTests.twoLenses, startErrors: [nil, .configurationFailed])
        #expect(await run(.selectLens(.telephoto), on: await makeModel(failing)) == .cameraUnavailable(.notRunning))
    }

    // MARK: - Light

    @Test func turnsTheLightOnAndOff() async {
        let (model, backend) = await LightModelTests.running()
        #expect(await run(.setLight(isOn: true), on: model) == .lightOn)
        #expect(model.light.isTorchOn)
        #expect(await run(.setLight(isOn: false), on: model) == .lightOff)
        #expect(!model.light.isTorchOn)
        #expect(await backend.torchRequests.count == 2)
    }

    @Test func aLightTheSystemRefusesIsReported() async {
        let (model, backend) = await LightModelTests.running()
        await backend.setAvailable(false)
        #expect(await run(.setLight(isOn: true), on: model) == .lightUnavailable)
    }

    @Test func aLensWithoutALightSaysSo() async {
        let model = await makeModel(ScriptedBackend(capabilities: CameraModelTests.oneLens))
        #expect(await run(.setLight(isOn: true), on: model) == .noLight)
        let denied = await makeModel(ScriptedBackend(permission: .denied, capabilities: CameraModelTests.oneLens))
        #expect(await run(.setLight(isOn: true), on: denied) == .cameraUnavailable(.permissionDenied))
    }

    // MARK: - Interval shooting

    /// A started camera with manual controls, on or off, whose interval sleeps never end.
    func makeManualModel(enabled: Bool = true) async -> (CameraModel, ScriptedManualBackend) {
        let backend = ScriptedManualBackend(lenses: [ManualFixtures.wide])
        let model = CameraModel(driveOptions: .test, timingOptions: .test, backend: backend, saver: CameraModelTests.saver(), sleep: Self.neverTimesOut)
        await model.send(.start)
        if enabled { await model.send(.manual(.setEnabled(true))) }
        return (model, backend)
    }

    @Test func intervalValuesKeepWhatIsNotGiven() {
        let chosen = IntervalSettings(interval: 30, count: 20)
        #expect(IntervalShortcut().settings(over: chosen) == chosen)
        #expect(IntervalShortcut(intervalSeconds: 5).settings(over: chosen) == IntervalSettings(interval: 5, count: 20))
        #expect(IntervalShortcut(count: 4).settings(over: chosen) == IntervalSettings(interval: 30, count: 4))
        #expect(IntervalShortcut(intervalSeconds: 0, count: 5000).settings(over: chosen) == IntervalSettings(interval: 1, count: 999))
    }

    /// Issue #213: a request has no parameter for the series' options, so it keeps the chosen ones.
    @Test func intervalValuesKeepTheSeriesOptions() {
        let chosen = IntervalSettings(
            interval: 30, count: 20, startDelay: .threeSeconds, stopsOnLowBattery: true, checksStorage: false,
            retakesInterruptedPhotos: false, showsEstimate: false)
        #expect(IntervalShortcut().settings(over: chosen) == chosen)
        let timed = IntervalShortcut(intervalSeconds: 5, durationSeconds: 600).settings(over: chosen)
        #expect(
            timed
                == IntervalSettings(
                    interval: 5, count: 20, stopAfter: .time, duration: 600, startDelay: .threeSeconds, stopsOnLowBattery: true,
                    checksStorage: false, retakesInterruptedPhotos: false, showsEstimate: false))
        let counted = IntervalShortcut(count: 4).settings(over: timed)
        #expect(counted.stopAfter == .numberOfPhotos)
        #expect(counted.count == 4)
        #expect(counted.startDelay == .threeSeconds)
        #expect(!counted.retakesInterruptedPhotos)
    }

    @Test func startsAndStopsAnIntervalSeries() async {
        let (model, backend) = await makeManualModel()
        let outcome = await run(.startInterval(IntervalShortcut(intervalSeconds: 5, count: 3)), on: model)
        #expect(outcome == .intervalStarted)
        #expect(model.manual.interval == IntervalSettings(interval: 5, count: 3))
        #expect(model.manual.intervalProgress != nil)
        await waitUntil { model.manual.intervalProgress?.taken == 1 }
        #expect(await backend.captureCount == 1)
        // A running series makes other requests busy.
        #expect(await run(.startInterval(IntervalShortcut()), on: model) == .busy)
        #expect(await run(.takePhoto(PhotoShortcut()), on: model) == .busy)
        #expect(await run(.stopInterval, on: model) == .intervalStopped)
        #expect(model.manual.intervalProgress == nil)
        #expect(await run(.stopInterval, on: model) == .noIntervalRunning)
    }

    @Test func intervalIsRefusedWhileAstroIsOn() async {
        let backend = ScriptedManualBackend(lenses: [ManualFixtures.wide])
        let model = CameraModel(
            driveOptions: .test, timingOptions: .test, backend: backend, saver: CameraModelTests.saver(), sleep: Self.neverTimesOut,
            deviceStatusReader: FakeStatusReader(bytes: nil))
        await model.send(.start)
        await model.send(.astro(.setOn(true)))
        #expect(model.astro.isOn)
        #expect(await run(.startInterval(IntervalShortcut(count: 2)), on: model) == .intervalBlockedByAstro)
        #expect(model.manual.intervalProgress == nil)
        #expect(await backend.captureCount == 0)
    }

    @Test func intervalShootingRunsInFullAutoWithoutTurningOnManualControls() async {
        let (model, backend) = await makeManualModel(enabled: false)
        #expect(await run(.startInterval(IntervalShortcut(count: 2)), on: model) == .intervalStarted)
        #expect(!model.manual.isEnabled)
        await waitUntil { model.manual.intervalProgress?.taken == 1 }
        #expect(await backend.captureCount == 1)
        #expect(await backend.applied.isEmpty)
        #expect(await run(.stopInterval, on: model) == .intervalStopped)
        let denied = await makeModel(ScriptedBackend(permission: .denied, capabilities: CameraModelTests.oneLens))
        #expect(await run(.startInterval(IntervalShortcut()), on: denied) == .cameraUnavailable(.permissionDenied))
    }

    // MARK: - Brackets

    @Test func bracketValuesMoveToTheNearestOffered() {
        #expect(BracketShortcut(frameCount: 5, step: 1).offered(by: .test).bracket == BracketSettings(frameCount: 5, step: 1))
        #expect(BracketShortcut(frameCount: 1, step: 0).offered(by: .test).bracket == BracketSettings(frameCount: 3, step: 1.0 / 3.0))
        #expect(BracketShortcut(frameCount: 4, step: 1.6).offered(by: .test).bracket == BracketSettings(frameCount: 3, step: 2))
        #expect(BracketShortcut(frameCount: 99, step: 9).offered(by: .test).bracket == BracketSettings(frameCount: 7, step: 2))
        #expect(BracketShortcut(frameCount: 3, step: 0.7).offered(by: .test).bracket.step == 2.0 / 3.0)
        // As asked until the app's lists are applied; another app's lists give other values.
        #expect(BracketShortcut(frameCount: 4, step: 1.6).bracket == BracketSettings(frameCount: 4, step: 1.6))
        let second = BracketShortcut(frameCount: 4, step: 1.6, order: .brightestFirst, delaySeconds: 2, lens: .wide)
            .offered(by: TestConfiguration.secondDrive)
        #expect(second.bracket == BracketSettings(frameCount: 5, step: 1.5, order: .brightestFirst))
        #expect(second.delaySeconds == 2)
        #expect(second.lens == .wide)
        let delayed = BracketShortcut(frameCount: 3, step: 1, delaySeconds: 500, lens: .wide)
        #expect(delayed.delaySeconds == PhotoShortcut.maximumDelaySeconds)
        #expect(delayed.lens == .wide)
        #expect(BracketShortcut(frameCount: 3, step: 1, delaySeconds: -1).delaySeconds == 0)
        #expect(ShortcutRequest.takeBracket(delayed).outcomeWithoutCameraScreen == nil)
    }

    /// A started manual-capable camera that has reported an exposure.
    func makeBracketModel(
        enabled: Bool = false, lenses: [Lens] = [ManualFixtures.wide],
        sleep: @escaping @Sendable (Double) async throws -> Void = { _ in }, clock: ManualClock? = nil
    ) async -> (CameraModel, ScriptedManualBackend) {
        let backend = ScriptedManualBackend(lenses: lenses)
        // With `clock`, the model's time moves only by its own sleeps, as a test of a request's
        // whole wait needs (`ShortcutLimitTests`).
        let model =
            if let clock {
                CameraModel(driveOptions: .test, timingOptions: .test, backend: backend, saver: CameraModelTests.saver(), sleep: { clock.sleep($0) }, now: { clock.now() })
            } else {
                CameraModel(driveOptions: .test, timingOptions: .test, backend: backend, saver: CameraModelTests.saver(), sleep: sleep)
            }
        await model.send(.start)
        if enabled { await model.send(.manual(.setEnabled(true))) }
        await model.manual.record(ManualFixtures.reading)
        return (model, backend)
    }

    @Test func takesABracketOnceInFullAutoWithoutChangingSettings() async {
        let (model, backend) = await makeBracketModel()
        let outcome = await run(.takeBracket(BracketShortcut(frameCount: 3, step: 1)), on: model)
        #expect(outcome == .savedSeveral(count: 3, allSigned: false))
        let frames = await backend.brackets
        #expect(frames.count == 1)
        #expect(frames.first?.count == 3)
        #expect(model.manual.bracket == nil)
        #expect(!model.manual.isEnabled)
        // The next shutter press takes one photo again.
        await model.send(.capture)
        #expect(await backend.brackets.count == 1)
        #expect(await backend.captureCount == 1)
    }

    @Test func aBracketRequestLeavesThePersonsBracketAsItIs() async {
        let (model, backend) = await makeBracketModel(enabled: true)
        let chosen = BracketSettings(frameCount: 5, step: 2.0 / 3.0)
        await model.send(.manual(.setBracket(chosen)))
        #expect(await run(.takeBracket(BracketShortcut(frameCount: 3, step: 1)), on: model) == .savedSeveral(count: 3, allSigned: false))
        #expect(await backend.brackets.last?.count == 3)
        #expect(model.manual.bracket == chosen)
    }

    @Test func aBracketTheLensCanNotTakeIsReported() async {
        // The wide fixture takes at most 5 frames; the bare lens has no manual exposure.
        let (model, backend) = await makeBracketModel()
        #expect(await run(.takeBracket(BracketShortcut(frameCount: 7, step: 1)), on: model) == .bracketUnavailable)
        #expect(model.manual.bracketFrames(once: BracketSettings(frameCount: 7, step: 1)) == nil)
        #expect(model.manual.bracketFrames(once: BracketSettings(frameCount: 3, step: 1))?.count == 3)
        let (bare, _) = await makeBracketModel(lenses: [ManualFixtures.bare])
        #expect(await run(.takeBracket(BracketShortcut(frameCount: 3, step: 1)), on: bare) == .bracketUnavailable)
        #expect(await backend.brackets.isEmpty)
        #expect(await backend.captureCount == 0)
    }

    @Test func aBracketWaitsForAnExposureReading() async {
        let backend = ScriptedManualBackend(lenses: [ManualFixtures.wide])
        let model = CameraModel(driveOptions: .test, timingOptions: .test, backend: backend, saver: CameraModelTests.saver())
        await model.send(.start)
        // The reading never comes, and the timeout passes at once.
        let outcome = await run(
            .takeBracket(BracketShortcut(frameCount: 3, step: 1)), on: model, inbox: ShortcutInbox(sleep: { _ in }))
        #expect(outcome == .cameraUnavailable(.notRunning))
        #expect(await backend.brackets.isEmpty)
        #expect(model.manual.bracketFrames(once: BracketSettings(frameCount: 3, step: 1)) == nil)
    }

    @Test func aBracketAfterADelayAndOnAnotherLens() async {
        let ticker = Ticker()
        let (model, backend) = await makeBracketModel(
            lenses: [ManualFixtures.wide, ManualFixtures.basicLens], sleep: { _ in await ticker.sleep() })
        let inbox = ShortcutInbox(sleep: Self.neverTimesOut)
        let server = Task { await model.serveShortcuts(from: inbox) }
        defer { server.cancel() }
        await waitUntil { inbox.isServed }
        let request = Task {
            await inbox.submit(.takeBracket(BracketShortcut(frameCount: 3, step: 1, delaySeconds: 1, lens: .ultraWide)))
        }
        // Switching lenses clears the last reading; the new lens reports its own.
        await waitUntil { model.selectedLens?.kind == .ultraWide && model.sessionStatus == .running }
        await model.manual.record(ManualFixtures.reading)
        await waitUntil { model.drive.countdown.isRunning }
        #expect(model.selectedLens?.kind == .ultraWide)
        await tick(ticker)
        #expect(await request.value == .savedSeveral(count: 3, allSigned: false))
        #expect(await backend.brackets.count == 1)
    }

    // MARK: - Third review of 1.0.0

    @Test func takePhotoTakesOnePhotoWithABracketOnInTheApp() async {
        // Question 7: Siri and Shortcuts' Take Photo always takes one photo; Take Bracket takes
        // brackets. The person's bracket stays on.
        let (model, backend) = await makeBracketModel(enabled: true)
        await model.send(.manual(.setBracket(.standard)))
        let outcome = await run(.takePhoto(PhotoShortcut()), on: model)
        #expect(outcome == .saved(isSigned: false))
        #expect(outcome.photosSaved == 1)
        #expect(await backend.brackets.isEmpty)
        #expect(await backend.captureCount == 1)
        #expect(model.manual.bracket == .standard)
        #expect(!PhotoShortcut().appliesBracketInApp)
        // The shutter still takes the bracket.
        await model.send(.capture)
        #expect(await backend.brackets.count == 1)
    }

    @Test func theWatchsPhotoTakesTheBracketOnInTheApp() async {
        // The watch's shutter takes what the phone's drive strip says (BRACKETING.md, 6).
        let (model, backend) = await makeBracketModel(enabled: true)
        await model.send(.manual(.setBracket(.standard)))
        let outcome = await run(.takePhoto(PhotoShortcut(appliesBracketInApp: true)), on: model)
        #expect(outcome == .savedSeveral(count: 3, allSigned: false))
        #expect(await backend.brackets.count == 1)
    }

    /// A started manual-capable camera with a reading, whose library fails after two photos.
    func makeFailingModel(enabled: Bool = false) async -> (CameraModel, ScriptedManualBackend) {
        let backend = ScriptedManualBackend(lenses: [ManualFixtures.wide])
        let library = FakeLibrary(error: .saveFailed, failsAfter: 2)
        let model = CameraModel(driveOptions: .test, timingOptions: .test, backend: backend, saver: CameraModelTests.saver(library: library), sleep: { _ in })
        await model.send(.start)
        if enabled { await model.send(.manual(.setEnabled(true))) }
        await model.manual.record(ManualFixtures.reading)
        return (model, backend)
    }

    @Test func aBurstThatFailsPartWayGivesTheSavedCount() async {
        // Question 6: "2 of 5 photos saved", and Photos Saved is 2.
        let (model, _) = await makeFailingModel()
        let outcome = await run(.takePhoto(PhotoShortcut(count: 5)), on: model)
        #expect(outcome == .savedSome(saved: 2, total: 5))
        #expect(outcome.photosSaved == 2)
        #expect(model.lastPressPhotos.count == 2)
    }

    @Test func aBracketThatFailsPartWayGivesTheSavedCount() async {
        let (model, _) = await makeFailingModel()
        let outcome = await run(.takeBracket(BracketShortcut(frameCount: 5, step: 1)), on: model)
        #expect(outcome == .savedSome(saved: 2, total: 5))
        #expect(outcome.photosSaved == 2)
        // After a countdown, too.
        let (delayed, _) = await makeFailingModel()
        let afterDelay = await run(.takeBracket(BracketShortcut(frameCount: 3, step: 1, delaySeconds: 1)), on: delayed)
        #expect(afterDelay == .savedSome(saved: 2, total: 3))
        // The watch's photo with the app's bracket on.
        let (watch, _) = await makeFailingModel(enabled: true)
        await watch.send(.manual(.setBracket(BracketSettings(frameCount: 5, step: 1))))
        let fromTheWatch = await run(.takePhoto(PhotoShortcut(appliesBracketInApp: true)), on: watch)
        #expect(fromTheWatch == .savedSome(saved: 2, total: 5))
    }

    @Test func aBracketRequestIsBusyDuringACountdownAndChecksTheLens() async {
        let ticker = Ticker()
        let (model, _) = await makeBracketModel(sleep: { _ in await ticker.sleep() })
        await model.send(.drive(.startTimer(seconds: 5)))
        #expect(await run(.takeBracket(BracketShortcut(frameCount: 3, step: 1)), on: model) == .busy)
        model.drive.countdown.cancel()
        #expect(await run(.takeBracket(BracketShortcut(frameCount: 3, step: 1, lens: .front)), on: model) == .lensUnavailable)
        let denied = await makeModel(ScriptedBackend(permission: .denied, capabilities: CameraModelTests.oneLens))
        #expect(await run(.takeBracket(BracketShortcut(frameCount: 3, step: 1)), on: denied) == .cameraUnavailable(.permissionDenied))
    }

    // MARK: - Without a camera screen

    @Test func requestsThatNeedNoCameraEndAtOnceWithoutACameraScreen() async {
        // The timeouts never pass: a request that waited would never end.
        let inbox = ShortcutInbox(sleep: Self.neverTimesOut)
        #expect(!inbox.isServed)
        #expect(await inbox.submit(.setLight(isOn: false)) == .lightOff)
        #expect(await inbox.submit(.stopInterval) == .noIntervalRunning)
        let waiting: [ShortcutRequest] = [
            .takePhoto(PhotoShortcut()), .selectLens(.wide), .setLight(isOn: true), .startInterval(IntervalShortcut()),
        ]
        #expect(waiting.allSatisfy { $0.outcomeWithoutCameraScreen == nil })
    }

    @Test func theInboxKnowsWhenACameraScreenServesIt() async {
        let model = await makeModel()
        let inbox = ShortcutInbox(sleep: Self.neverTimesOut)
        let server = Task { await model.serveShortcuts(from: inbox) }
        await waitUntil { inbox.isServed }
        #expect(inbox.isServed)
        // With a camera screen, turning the light off is performed by it.
        #expect(await inbox.submit(.setLight(isOn: false)) == .lightOff)
        #expect(inbox.isServed)
        server.cancel()
        await waitUntil { !inbox.isServed }
        #expect(!inbox.isServed)
    }

    // MARK: - Focus range

    @Test func setsTheFocusRange() async {
        let backend = ScriptedManualBackend(lenses: [AutoFixtures.handheld])
        let model = CameraModel(driveOptions: .test, timingOptions: .test, backend: backend, saver: CameraModelTests.saver())
        await model.send(.start)
        #expect(await run(.setFocusRange(.closeUp), on: model) == .focusRangeSet(.closeUp))
        #expect(model.manual.nearFocusLimit && !model.manual.farFocusLimit)
        #expect(await run(.setFocusRange(.far), on: model) == .focusRangeSet(.far))
        #expect(model.manual.farFocusLimit && !model.manual.nearFocusLimit)
        #expect(await run(.setFocusRange(.unlimited), on: model) == .focusRangeSet(.unlimited))
        #expect(!model.manual.farFocusLimit && !model.manual.nearFocusLimit)
        // Manual values stay as they were.
        #expect(model.manual.settings == .automatic)
        #expect(!model.manual.isEnabled)
    }

    @Test func aLensThatCanNotLimitItsFocusSaysSo() async {
        let (model, _) = await makeManualModel(enabled: false)
        #expect(await run(.setFocusRange(.closeUp), on: model) == .focusRangeUnavailable)
        #expect(await run(.setFocusRange(.far), on: model) == .focusRangeUnavailable)
        #expect(!model.manual.nearFocusLimit && !model.manual.farFocusLimit)
        let denied = await makeModel(ScriptedBackend(permission: .denied, capabilities: CameraModelTests.oneLens))
        #expect(await run(.setFocusRange(.closeUp), on: denied) == .cameraUnavailable(.permissionDenied))
        #expect(ShortcutRequest.setFocusRange(.far).outcomeWithoutCameraScreen == nil)
    }

    // MARK: - Photo size

    /// A camera with a RAW wide lens and a front lens without RAW that offers two sizes.
    func makeSizeModel(
        sleep: @escaping @Sendable (Double) async throws -> Void = { _ in }
    ) async -> (CameraModel, NopeSettings) {
        let front = CaptureSettingValueTests.fallbackLens
        let capabilities = DeviceCapabilities(lenses: [CameraModelTests.wideRAW, front])
        let model = CameraModel(driveOptions: .test, timingOptions: .test, backend: ScriptedBackend(capabilities: capabilities), saver: CameraModelTests.saver(), sleep: sleep)
        await model.send(.start)
        let store = ScratchDefaults().defaults
        return (model, NopeSettings(defaults: store))
    }

    /// Submits a request to a camera screen that serves the inbox with the settings.
    func run(_ request: ShortcutRequest, on model: CameraModel, settings: NopeSettings?) async -> ShortcutOutcome {
        let inbox = ShortcutInbox(sleep: Self.neverTimesOut)
        let server = Task { await model.serveShortcuts(from: inbox, settings: settings) }
        defer { server.cancel() }
        await waitUntil { inbox.isServed }
        return await inbox.submit(request)
    }

    @Test func choosesALensPhotoSize() async {
        let (model, settings) = await makeSizeModel()
        let front = CaptureSettingValueTests.fallbackLens
        let largest = PhotoSizeShortcut(lens: .front, size: .largest)
        #expect(largest.dimensions(on: front) == CaptureSettingValueTests.large)
        #expect(await run(.setPhotoSize(largest), on: model, settings: settings) == .photoSizeSet)
        #expect(settings.photoSize(for: front) == CaptureSettingValueTests.large)
        let standard = PhotoSizeShortcut(lens: .front, size: .standard)
        #expect(await run(.setPhotoSize(standard), on: model, settings: settings) == .photoSizeSet)
        #expect(settings.photoSizes.isEmpty)
        #expect(ShortcutRequest.setPhotoSize(standard).outcomeWithoutCameraScreen == nil)
    }

    @Test func aLensWithOneSizeOrNoSettingsSaysThereIsNoChoice() async {
        let (model, settings) = await makeSizeModel()
        // The lens in use, the wide lens with Bayer RAW, always takes its full-size RAW.
        let inUse = PhotoSizeShortcut(size: .largest)
        #expect(inUse.dimensions(on: CameraModelTests.wideRAW) == nil)
        #expect(await run(.setPhotoSize(inUse), on: model, settings: settings) == .noPhotoSizeChoice)
        let front = PhotoSizeShortcut(lens: .front, size: .largest)
        #expect(await run(.setPhotoSize(front), on: model, settings: nil) == .noPhotoSizeChoice)
        #expect(await run(.setPhotoSize(PhotoSizeShortcut(lens: .telephoto, size: .largest)), on: model, settings: settings)
            == .lensUnavailable)
        #expect(settings.photoSizes.isEmpty)
    }

    @Test func aPhotoSizeWaitsForARunningCountdownAndNeedsTheCamera() async {
        let ticker = Ticker()
        let (model, settings) = await makeSizeModel(sleep: { _ in await ticker.sleep() })
        await model.send(.drive(.startTimer(seconds: 5)))
        let front = PhotoSizeShortcut(lens: .front, size: .largest)
        #expect(await run(.setPhotoSize(front), on: model, settings: settings) == .busy)
        model.drive.countdown.cancel()
        #expect(settings.photoSizes.isEmpty)
        let denied = await makeModel(ScriptedBackend(permission: .denied, capabilities: CameraModelTests.oneLens))
        #expect(await run(.setPhotoSize(front), on: denied, settings: settings) == .cameraUnavailable(.permissionDenied))
    }

    // MARK: - Delays longer than Siri waits (issue #126)

    @Test func onlyADelayOverTenSecondsIsAnsweredWhenTheTimerStarts() {
        #expect(PhotoShortcut.longestDelayAnsweredAfterPhoto == 10)
        #expect(!PhotoShortcut.answersWhenTimerStarts(delaySeconds: 0))
        #expect(!PhotoShortcut.answersWhenTimerStarts(delaySeconds: 10))
        #expect(PhotoShortcut.answersWhenTimerStarts(delaySeconds: 11))
        #expect(PhotoShortcut.answersWhenTimerStarts(delaySeconds: PhotoShortcut.maximumDelaySeconds))
        #expect(ShortcutOutcome.timerStarted(seconds: 20).photosSaved == 0)
    }

    @Test func aLongDelayIsAnsweredWhenTheTimerStartsAndThePhotoIsTakenAfterIt() async {
        let ticker = Ticker()
        let backend = ScriptedBackend(capabilities: CameraModelTests.oneLens)
        let model = await makeModel(backend, sleep: { _ in await ticker.sleep() })
        let inbox = ShortcutInbox(sleep: Self.neverTimesOut)
        let server = Task { await model.serveShortcuts(from: inbox) }
        defer { server.cancel() }
        await waitUntil { inbox.isServed }
        let before = model.captureStatus
        // The answer comes before any second of the countdown has passed.
        #expect(await inbox.submit(.takePhoto(PhotoShortcut(delaySeconds: 12))) == .timerStarted(seconds: 12))
        #expect(model.drive.countdown.remainingSeconds == 12)
        #expect(await backend.captureRequests.isEmpty)
        // Another request while the countdown runs is told the camera is busy.
        #expect(await inbox.submit(.takePhoto(PhotoShortcut())) == .busy)
        for remaining in stride(from: 12, to: 0, by: -1) {
            await waitUntil { model.drive.countdown.remainingSeconds == remaining }
            await tick(ticker)
        }
        // The photo is taken when the timer ends, as with the camera's own self-timer.
        await waitUntil { model.captureStatus != before && !model.isTakingPhoto }
        #expect(await backend.captureRequests.count == 1)
    }

    @Test func aTenSecondDelayStillWaitsForThePhoto() async {
        let backend = ScriptedBackend(capabilities: CameraModelTests.oneLens)
        let model = await makeModel(backend)
        #expect(await run(.takePhoto(PhotoShortcut(delaySeconds: 10)), on: model) == .saved(isSigned: false))
        #expect(await backend.captureRequests.count == 1)
    }

    @Test func aLongDelayBeforeABracketIsAnsweredWhenTheTimerStarts() async {
        let (model, backend) = await makeBracketModel(sleep: { _ in try await Task.sleep(for: .seconds(3600)) })
        let outcome = await run(.takeBracket(BracketShortcut(frameCount: 3, step: 1, delaySeconds: 30)), on: model)
        #expect(outcome == .timerStarted(seconds: 30))
        #expect(model.drive.countdown.isRunning)
        #expect(await backend.brackets.isEmpty)
        model.drive.countdown.cancel()
    }
}

