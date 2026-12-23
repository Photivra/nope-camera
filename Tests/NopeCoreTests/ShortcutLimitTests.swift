import Foundation
import Testing

@testable import NopeCore

/// The waits of a Siri, Shortcuts or Apple Watch request: what each records, and which end at
/// once. A wait of an accepted length ends at once, as if its limit passed. Any other wait lasts
/// until it is canceled, as a request that ends by its result cancels it; one that is still
/// waiting after ``unlistedWaitBound`` records a failure and ends, so a test whose expected wait
/// was never asked for fails instead of hanging.
actor WaitLog {
    /// How long a wait of a length the test didn't accept may run before it records a failure
    /// and ends, in seconds of real time. No test here waits this long for a request that ends
    /// by its result; the waits it bounds would otherwise last until the test run is killed.
    static let unlistedWaitBound: Double = 60

    /// The lengths waited for, in seconds, in order.
    private(set) var seconds: [Double] = []

    /// Records a wait.
    ///
    /// - Parameter value: Its length, in seconds.
    func record(_ value: Double) {
        seconds.append(value)
    }

    /// An inbox sleep that records each wait in `log` and ends those of a length in `ending`.
    ///
    /// - Parameters:
    ///   - log: Where the waits are recorded.
    ///   - ending: The lengths that end at once.
    /// - Returns: The sleep.
    static func sleep(_ log: WaitLog, ending: Set<Double>) -> @Sendable (Double) async throws -> Void {
        sleep(log, ends: { ending.contains($0) }, failsAfter: unlistedWaitBound)
    }

    /// An inbox sleep that records each wait in `log` and ends at once those whose length lies
    /// in `accepted`, for a wait whose exact length depends on how the model's tasks were
    /// scheduled; any other wait fails after ``unlistedWaitBound``.
    ///
    /// - Parameters:
    ///   - log: Where the waits are recorded.
    ///   - accepted: The lengths that end at once, in seconds.
    /// - Returns: The sleep.
    static func sleep(_ log: WaitLog, endingWithin accepted: ClosedRange<Double>) -> @Sendable (Double) async throws -> Void {
        sleep(log, ends: { accepted.contains($0) }, failsAfter: unlistedWaitBound)
    }

    /// An inbox sleep that records each wait in `log` and ends those `ends` says.
    ///
    /// - Parameters:
    ///   - log: Where the waits are recorded.
    ///   - ends: Whether a wait of this length ends at once.
    ///   - bound: After how many seconds any other wait records a failure and ends, or `nil` for
    ///     a test whose waits are all meant to last until the request cancels them.
    /// - Returns: The sleep.
    static func sleep(
        _ log: WaitLog, ends: @escaping @Sendable (Double) -> Bool, failsAfter bound: Double? = nil
    ) -> @Sendable (Double) async throws -> Void {
        { seconds in
            await log.record(seconds)
            if ends(seconds) { return }
            guard let bound else {
                try await Task.sleep(for: .seconds(3600))
                return
            }
            try await Task.sleep(for: .seconds(bound))
            Issue.record("A wait of \(seconds) s that the test didn't accept was still waiting after \(bound) s")
        }
    }

    /// The length of a wait capped by the request's whole wait (``CameraModel/shortcutTotalWaitSeconds``,
    /// 20 s), less the time the model's clock passed first (a countdown's sleeps). The tests that use it run the model
    /// on a ``ManualClock``, which moves only by the model's own sleeps, so the length is exact
    /// however busy the Mac is.
    ///
    /// - Parameter countdownSeconds: The seconds the model's clock passed before the wait.
    /// - Returns: The wait's length, in seconds.
    static func cappedByTheWholeWait(after countdownSeconds: Double = 0) -> Double {
        CameraModel.shortcutTotalWaitSeconds - countdownSeconds
    }
}

/// A manual backend whose exposure bracket waits until the test lets it go, for a bracket that
/// isn't taken within its request's limit.
actor HeldBracketBackend: ManualCaptureBackend {
    /// The app's capture preference: RAW where the lens has it, as 1.1.0 captures.
    nonisolated let capturePreference = CapturePreference.bayerRAWWhereAvailable

    nonisolated let inner: ScriptedManualBackend
    nonisolated var events: AsyncStream<CaptureEvent> { inner.events }
    nonisolated var exposureReadings: AsyncStream<ExposureReading> { inner.exposureReadings }
    nonisolated var previewSource: (any CameraPreviewSource)? { nil }

    /// Holds each bracket until it ticks.
    let release = Ticker()

    init(_ inner: ScriptedManualBackend) {
        self.inner = inner
    }

    func currentPermission() async -> CameraPermission { .authorized }
    func requestPermission() async -> CameraPermission { .authorized }
    func deviceCapabilities() async -> DeviceCapabilities { await inner.deviceCapabilities() }
    func startSession(_ request: CaptureRequest) async throws(CaptureError) { try await inner.startSession(request) }
    func stopSession() async {}
    func applyControls(_ controls: DeviceControls) async throws(CaptureError) { try await inner.applyControls(controls) }
    func setExposureReadingsEnabled(_ enabled: Bool) async { await inner.setExposureReadingsEnabled(enabled) }

    func captureBracket(_ request: CaptureRequest, frames: [BracketFrame]) async throws(CaptureError) -> [CapturedPhoto] {
        await release.sleep()
        return try await inner.captureBracket(request, frames: frames)
    }

    func capturePhoto(_ request: CaptureRequest) async throws(CaptureError) -> CapturedPhoto {
        try await inner.capturePhoto(request)
    }
}

/// Issue #149: a shot refused when its countdown reaches zero, and the limits of a request's
/// waits (docs/design/release-1.1.md, 21.1).
@MainActor
struct ShortcutLimitTests {
    /// The limit of one photo on a lens that reports no exposure range: the save allowance and
    /// the margin.
    static let onePhotoWithoutRange = CameraModel.photoSaveAllowanceSeconds + CameraModel.shortcutWaitMarginSeconds

    /// A started model whose first photo waits until `release` ticks.
    ///
    /// - Parameters:
    ///   - release: Lets the first photo go.
    ///   - capabilities: The device's capabilities.
    ///   - sleep: The model's sleep.
    ///   - clock: A clock that moves only by the model's sleeps, so the time left of a request's
    ///     whole wait doesn't depend on how busy the Mac is; `nil` for the system's.
    func heldModel(
        _ release: Ticker, capabilities: DeviceCapabilities = CameraModelTests.oneLens,
        sleep: @escaping @Sendable (Double) async throws -> Void = { _ in }, clock: ManualClock? = nil
    ) async -> (CameraModel, HookedBackend) {
        let hooked = HookedBackend(ScriptedBackend(capabilities: capabilities))
        await hooked.setOnCapture { count in
            if count == 1 { await release.sleep() }
        }
        let model =
            if let clock {
                CameraModel(
                    driveOptions: .test, timingOptions: .test, backend: hooked, saver: CameraModelTests.saver(), sleep: { clock.sleep($0) }, now: { clock.now() })
            } else {
                CameraModel(driveOptions: .test, timingOptions: .test, backend: hooked, saver: CameraModelTests.saver(), sleep: sleep)
            }
        await model.send(.start)
        return (model, hooked)
    }

    /// Serves the inbox for the model until the returned task is cancelled.
    func serve(_ model: CameraModel, _ inbox: ShortcutInbox) async -> Task<Void, Never> {
        let server = Task { await model.serveShortcuts(from: inbox) }
        await waitUntil { inbox.isServed }
        return server
    }

    // MARK: - The limits

    @Test func theWholeWaitIsCappedUnderTheSystemsTimeout() {
        // Owner decision, 2026-11-29: the app always gives its own answer before the system's
        // timeout of about 30 seconds (31 s measured), so each wait is capped by what is left
        // of 20 seconds.
        #expect(CameraModel.shortcutTotalWaitSeconds == 20)
        #expect(CameraModel.shortcutTotalWaitSeconds < 30)
        #expect(CameraModel.cappedWaitSeconds(28, secondsLeft: 20) == 20)
        #expect(CameraModel.cappedWaitSeconds(15, secondsLeft: 20) == 15)
        #expect(CameraModel.cappedWaitSeconds(15, secondsLeft: -3) == 0, "nothing left: it ends at once")
    }

    @Test func theLimitCoversEachPhotosExposureAndSaveAllowanceAndTheMarginOnce() {
        // Provisional values until research step R3 (design, 21.1).
        #expect(CameraModel.photoSaveAllowanceSeconds == 5)
        #expect(CameraModel.shortcutWaitMarginSeconds == 10)
        #expect(CameraModel.shortcutPhotoWaitSeconds(photos: 3, exposureSeconds: 1) == 28)
        #expect(CameraModel.shortcutPhotoWaitSeconds(photos: 1, exposureSeconds: 0) == Self.onePhotoWithoutRange)
        #expect(CameraModel.shortcutPhotoWaitSeconds(photos: 0, exposureSeconds: 2) == 17, "at least one photo")
    }

    @Test func theExposureIsTheManualShutterOrTheLongestTheLensOffers() async {
        let tests = ShortcutTests()
        let (model, _) = await tests.makeBracketModel()
        // Full auto: the longest the camera may choose, the lens's longest (1 s).
        #expect(model.longestPhotoExposureSeconds(bracketed: false) == 1)
        await model.send(.manual(.setEnabled(true)))
        #expect(model.longestPhotoExposureSeconds(bracketed: false) == 1, "manual controls on, the shutter on Auto")
        await model.send(.manual(.setValue(.shutter, 0.5)))
        #expect(model.manual.settings.shutter == 0.5)
        #expect(model.longestPhotoExposureSeconds(bracketed: false) == 0.5)
        // A bracket's frames reach beyond the shutter time.
        #expect(model.longestPhotoExposureSeconds(bracketed: true) == 1)
        // A lens that reports no range.
        let plain = await tests.makeModel()
        #expect(plain.longestPhotoExposureSeconds(bracketed: false) == 0)
    }

    @Test func aBurstAndTheWatchsBracketWaitForEachOfTheirPhotos() async throws {
        let log = WaitLog()
        let (model, backend) = await ShortcutTests().makeBracketModel(enabled: true, clock: ManualClock())
        let inbox = ShortcutInbox(sleep: WaitLog.sleep(log, ends: { _ in false }))
        let server = await serve(model, inbox)
        defer { server.cancel() }
        #expect(await inbox.submit(.takePhoto(PhotoShortcut(count: 3))) == .savedSeveral(count: 3, allSigned: false))
        // The watch's photo takes the bracket on in the app (BRACKETING.md, 6).
        await model.send(.manual(.setBracket(.standard)))
        #expect(
            await inbox.submit(.takePhoto(PhotoShortcut(appliesBracketInApp: true, waitsForTheResult: true)))
                == .savedSeveral(count: 3, allSigned: false))
        #expect(await backend.brackets.count == 1)
        // Three photos of up to 1 s each, with 5 s each to save, and the margin once: 28 s. The
        // burst's wait is capped by the request's whole wait of 20 s; the watch's isn't.
        #expect(CameraModel.shortcutPhotoWaitSeconds(photos: 3, exposureSeconds: model.longestPhotoExposureSeconds(bracketed: true)) == 28)
        let waits = await log.seconds
        #expect(waits.filter { $0 == WaitLog.cappedByTheWholeWait() }.count == 1, "\(waits)")
        #expect(waits.contains(28), "the watch's photos wait their own limit: \(waits)")
    }

    /// Owner decision on the 1.1.0 review: the Apple Watch waits for the real result, so its
    /// request has no whole-wait ceiling; Siri and Shortcuts keep theirs. Three photos wait 25 s
    /// (5 s each to save and the 10 s margin): a Siri request's wait is capped by what is left
    /// of 20 s, the watch's isn't, and the watch's request ends with the photos' result.
    @Test func theWatchWaitsPastTheWholeWaitCeilingAndSiriDoesNot() async {
        #expect(CameraModel.shortcutPhotoWaitSeconds(photos: 3, exposureSeconds: 0) == 25)
        for waitsForTheResult in [false, true] {
            let log = WaitLog()
            let release = Ticker()
            // The model's clock moves only by its own sleeps, so no time passes between the
            // request's start and its wait however busy the Mac is: Siri's wait is the whole 20 s.
            let clock = ManualClock()
            let (model, _) = await heldModel(release, clock: clock)
            let inbox = ShortcutInbox(sleep: WaitLog.sleep(log, ends: { _ in false }))
            let server = await serve(model, inbox)
            let request = Task { await inbox.submit(.takePhoto(PhotoShortcut(count: 3, waitsForTheResult: waitsForTheResult))) }
            // The inbox's own wait for a camera screen may be recorded first, before the model
            // takes the request; it isn't the one checked here.
            let startTimeout = ShortcutInbox.startTimeoutSeconds
            let isPhotoWait: @Sendable (Double) -> Bool = { $0 != startTimeout }
            #expect(await waitUntilAsync { await log.seconds.contains(where: isPhotoWait) })
            let wait = await log.seconds.last(where: isPhotoWait) ?? 0
            #expect(clock.recordedSleeps.isEmpty, "the model didn't sleep before the wait: \(clock.recordedSleeps)")
            if waitsForTheResult {
                #expect(wait == 25, "the watch's photos wait their own limit")
            } else {
                #expect(wait == CameraModel.shortcutTotalWaitSeconds, "Siri's wait is capped by the whole wait")
            }
            await tick(release)
            #expect(await request.value == .savedSeveral(count: 3, allSigned: false))
            server.cancel()
        }
        // The cap itself, on a clock that doesn't move: no deadline leaves the limit as it is.
        let clock = ManualClock()
        let model = CameraModel(
            driveOptions: .test, timingOptions: .test, backend: ScriptedBackend(capabilities: CameraModelTests.oneLens), sleep: { clock.sleep($0) }, now: { clock.now() })
        #expect(model.secondsLeft(of: 28, before: nil) == 28)
        #expect(model.secondsLeft(of: 28, before: model.shortcutDeadline) == CameraModel.shortcutTotalWaitSeconds)
    }

    // MARK: - A wait that runs out (string 150)

    @Test func aPhotoNotTakenWithinItsLimitIsNotConfirmedAndTheCameraIsFreeForTheNextRequest() async {
        let release = Ticker()
        let (model, _) = await heldModel(release)
        let inbox = ShortcutInbox(sleep: WaitLog.sleep(WaitLog(), ending: [Self.onePhotoWithoutRange]))
        let server = await serve(model, inbox)
        defer { server.cancel() }
        let outcome = await inbox.submit(.takePhoto(PhotoShortcut()))
        #expect(outcome == .photoNotConfirmed)
        #expect(outcome.photosSaved == 0, "none confirmed")
        // Nothing was canceled: the photo is still being taken.
        #expect(model.captureStatus == .capturing)
        // The next request isn't answered "still doing an earlier request": a photo request gets
        // the camera's own answer, and a request that takes no photo is carried out.
        #expect(await inbox.submit(.takePhoto(PhotoShortcut())) == .busy)
        #expect(await inbox.submit(.setFocusRange(.unlimited)) == .focusRangeSet(.unlimited))
        // The photo is saved later, as usual, and no second answer is sent.
        await tick(release)
        await waitUntil { model.captureStatus != .capturing && model.captureStatus != .saving }
        #expect(model.captureStatus.isSaved)
    }

    /// The test sleep itself: an accepted wait ends at once, and one the test didn't accept
    /// records a failure after its bound and ends, instead of hanging.
    @Test func aWaitTheTestDidNotAcceptFailsInsteadOfHanging() async throws {
        let log = WaitLog()
        try await WaitLog.sleep(log, endingWithin: 18...20)(19)
        let unlisted = WaitLog.sleep(log, ends: { _ in false }, failsAfter: 0.05)
        await withKnownIssue {
            try await unlisted(7)
        }
        #expect(await log.seconds == [19, 7])
    }

    @Test func theWaitForTheCountdownEndsAtTheDelayPlusTheMargin() async {
        // A countdown that never moves on: its wait ends at 2 s plus the 10 s margin.
        let model = await ShortcutTests().makeModel(sleep: { _ in try await Task.sleep(for: .seconds(3600)) })
        let log = WaitLog()
        let inbox = ShortcutInbox(sleep: WaitLog.sleep(log, ending: [12]))
        let server = await serve(model, inbox)
        defer { server.cancel() }
        #expect(await inbox.submit(.takePhoto(PhotoShortcut(delaySeconds: 2))) == .photoNotConfirmed)
        #expect(model.drive.countdown.isRunning, "nothing was canceled")
        #expect(await log.seconds.contains(12))
        model.drive.countdown.cancel()
    }

    @Test func theWaitForThePhotoAfterTheCountdownEndsAtItsLimit() async {
        let release = Ticker()
        let (model, _) = await heldModel(release)
        let inbox = ShortcutInbox(sleep: WaitLog.sleep(WaitLog(), ending: [Self.onePhotoWithoutRange]))
        let server = await serve(model, inbox)
        defer { server.cancel() }
        #expect(await inbox.submit(.takePhoto(PhotoShortcut(delaySeconds: 1))) == .photoNotConfirmed)
        #expect(model.captureStatus == .capturing)
        await tick(release)
    }

    @Test func aBracketNotTakenWithinItsLimitIsNotConfirmed() async {
        let backend = HeldBracketBackend(ScriptedManualBackend(lenses: [ManualFixtures.wide]))
        let clock = ManualClock()
        let model = CameraModel(driveOptions: .test, timingOptions: .test, backend: backend, saver: CameraModelTests.saver(), sleep: { clock.sleep($0) }, now: { clock.now() })
        await model.send(.start)
        await model.manual.record(ManualFixtures.reading)
        // Three frames of up to 1 s, each with its save allowance, and the margin: 28 s, capped
        // by the whole wait: 20 s in the first request, and 18 s in the second, whose 1 s
        // countdown moved the model's clock 2 s by its sleeps before the wait. Its two sleeps run
        // in separate tasks, so on a busy Mac the wait can start after only one of them: 19 s
        // (seen in the 13th of 60 runs of this suite with six cores kept busy; the wait never ended
        // and the test hung). Any of 18 to 20 s is the whole wait's cap, and any other wait fails
        // after ``WaitLog/unlistedWaitBound`` instead of hanging.
        let inbox = ShortcutInbox(
            sleep: WaitLog.sleep(
                WaitLog(), endingWithin: WaitLog.cappedByTheWholeWait(after: 2)...WaitLog.cappedByTheWholeWait()))
        let server = await serve(model, inbox)
        defer { server.cancel() }
        #expect(await inbox.submit(.takeBracket(BracketShortcut(frameCount: 3, step: 1))) == .photoNotConfirmed)
        await backend.release.tick()
        await waitUntil { model.bracketProgress == nil }
        #expect(await inbox.submit(.takeBracket(BracketShortcut(frameCount: 3, step: 1, delaySeconds: 1))) == .photoNotConfirmed)
        await backend.release.tick()
    }

    @Test func aFocusBracketNotTakenWithinItsLimitIsNotConfirmed() async {
        let release = Ticker()
        let (model, backend) = await CameraModelFocusBracketTests().makeModel(turnOn: false, clock: ManualClock())
        await backend.setOnCapture { (count: Int) async -> CaptureError? in
            if count == 1 { await release.sleep() }
            return nil
        }
        let inbox = ShortcutInbox(sleep: WaitLog.sleep(WaitLog(), ending: [WaitLog.cappedByTheWholeWait()]))
        let request = BracketShortcut(type: .focus, focusFrameCount: 3, frameCount: 3, step: 1)
        #expect(await model.perform(.takeBracket(request), inbox: inbox, settings: nil, presets: nil) == .photoNotConfirmed)
        await tick(release)
    }

    @Test func aFocusBracketWhoseCountdownWaitRunsOutIsNotConfirmed() async {
        let (model, backend) = await CameraModelFocusBracketTests().makeModel(
            sleep: { _ in try await Task.sleep(for: .seconds(3600)) }, turnOn: false)
        let inbox = ShortcutInbox(sleep: WaitLog.sleep(WaitLog(), ending: [13]))
        let request = BracketShortcut(type: .focus, focusFrameCount: 3, frameCount: 3, step: 1, delaySeconds: 3)
        #expect(await model.perform(.takeBracket(request), inbox: inbox, settings: nil, presets: nil) == .photoNotConfirmed)
        #expect(await backend.captures == 0)
        model.drive.countdown.cancel()
    }

    @Test func aRequestWhoseCameraScreenGoesAwayCancelsItsPhotosTaskAndEnds() async {
        let release = Ticker()
        let (model, _) = await heldModel(release)
        let inbox = ShortcutInbox(sleep: ShortcutTests.neverTimesOut)
        let server = await serve(model, inbox)
        let request = Task { await inbox.submit(.takePhoto(PhotoShortcut())) }
        await waitUntil { model.captureStatus == .capturing }
        server.cancel()
        await tick(release)
        #expect(await request.value == .saved(isSigned: false))
    }

    @Test func aBracketWhoseCameraBecameBusyBeforeItsTimerSaysSo() async {
        // F5: the camera became busy while the request waited for its reading, so the timer
        // didn't start; the answer is that the camera is busy, not a canceled timer.
        let backend = ScriptedManualBackend(lenses: [ManualFixtures.wide])
        let model = CameraModel(driveOptions: .test, timingOptions: .test, backend: backend, saver: CameraModelTests.saver(), sleep: { _ in })
        await model.send(.start)
        let inbox = ShortcutInbox(sleep: ShortcutTests.neverTimesOut)
        let request = BracketShortcut(frameCount: 3, step: 1, delaySeconds: 2)
        let task = Task { await model.perform(.takeBracket(request), inbox: inbox, settings: nil, presets: nil) }
        await settle()
        model.captureStatus = .capturing
        await model.manual.record(ManualFixtures.reading)
        #expect(await task.value == .busy)
        #expect(!model.drive.countdown.isRunning)
        #expect(await backend.brackets.isEmpty)
        model.captureStatus = .idle
    }

    // MARK: - Refused at zero (string 149)

    /// Makes the camera unable to take a photo when the countdown reaches zero, as a photo still
    /// being saved does: waits for the last second, then marks a save in progress and lets the
    /// countdown reach zero.
    func refuseAtZero(_ model: CameraModel, ticker: Ticker) async {
        await waitUntil { model.drive.countdown.remainingSeconds == 1 }
        model.captureStatus = .saving
        await tick(ticker)
    }

    @Test func aCountdownThatReachesZeroWithTheShotRefusedSaysTheTimerFinished() async {
        let ticker = Ticker()
        let backend = ScriptedBackend(capabilities: CameraModelTests.oneLens)
        let model = await ShortcutTests().makeModel(backend, sleep: { _ in await ticker.sleep() })
        let inbox = ShortcutInbox(sleep: ShortcutTests.neverTimesOut)
        let server = await serve(model, inbox)
        defer { server.cancel() }
        let request = Task { await inbox.submit(.takePhoto(PhotoShortcut(delaySeconds: 1))) }
        await refuseAtZero(model, ticker: ticker)
        let outcome = await request.value
        #expect(outcome == .timerFinishedWithoutPhoto)
        #expect(outcome.photosSaved == 0)
        #expect(model.drive.countdown.lastEnd == .reachedZero)
        #expect(await backend.captureRequests.isEmpty)
        // A burst refused at zero answers the same.
        model.captureStatus = .idle
        let burst = Task { await inbox.submit(.takePhoto(PhotoShortcut(delaySeconds: 1, count: 3))) }
        await refuseAtZero(model, ticker: ticker)
        #expect(await burst.value == .timerFinishedWithoutPhoto)
        #expect(await backend.captureRequests.isEmpty)
    }

    @Test func aCanceledCountdownKeepsItsAnswer() async {
        let ticker = Ticker()
        let model = await ShortcutTests().makeModel(sleep: { _ in await ticker.sleep() })
        let inbox = ShortcutInbox(sleep: ShortcutTests.neverTimesOut)
        let server = await serve(model, inbox)
        defer { server.cancel() }
        let request = Task { await inbox.submit(.takePhoto(PhotoShortcut(delaySeconds: 3))) }
        await waitUntil { model.drive.countdown.isRunning }
        await model.send(.drive(.cancelTimer))
        #expect(await request.value == .cancelled)
        #expect(model.drive.countdown.lastEnd == .canceled)
    }

    @Test func aBracketRefusedAtZeroSaysTheTimerFinished() async {
        let ticker = Ticker()
        let (model, backend) = await ShortcutTests().makeBracketModel(sleep: { _ in await ticker.sleep() })
        let inbox = ShortcutInbox(sleep: ShortcutTests.neverTimesOut)
        let server = await serve(model, inbox)
        defer { server.cancel() }
        let request = Task { await inbox.submit(.takeBracket(BracketShortcut(frameCount: 3, step: 1, delaySeconds: 1))) }
        await refuseAtZero(model, ticker: ticker)
        #expect(await request.value == .timerFinishedWithoutPhoto)
        #expect(await backend.brackets.isEmpty)
    }

    @Test func aFocusBracketRefusedAtZeroSaysTheTimerFinished() async {
        let ticker = Ticker()
        let (model, backend) = await CameraModelFocusBracketTests().makeModel(
            sleep: { _ in await ticker.sleep() }, turnOn: false)
        let inbox = ShortcutInbox(sleep: ShortcutTests.neverTimesOut)
        let request = BracketShortcut(type: .focus, focusFrameCount: 3, frameCount: 3, step: 1, delaySeconds: 1)
        let task = Task { await model.perform(.takeBracket(request), inbox: inbox, settings: nil, presets: nil) }
        await refuseAtZero(model, ticker: ticker)
        #expect(await task.value == .timerFinishedWithoutPhoto)
        #expect(await backend.captures == 0)
        #expect(model.bracketing.lastRun == nil)
    }

    // MARK: - The watch (decision 68)

    @Test func theWatchSaysTheCameraWasBusyForAShotRefusedAtZero() {
        #expect(WatchResult(ShortcutOutcome.timerFinishedWithoutPhoto) == .busy)
        #expect(WatchResult(ShortcutOutcome.photoNotConfirmed) == .notConfirmed)
    }

    // MARK: - How a countdown ended

    @Test func theCountdownRecordsHowItEnded() async {
        let ticker = Ticker()
        let countdown = Countdown(sleep: { _ in await ticker.sleep() })
        #expect(countdown.lastEnd == nil)
        countdown.cancel()
        #expect(countdown.lastEnd == nil, "nothing ran")
        countdown.start(seconds: 1) {}
        #expect(countdown.lastEnd == nil, "while it runs")
        await tick(ticker)
        await waitUntil { countdown.lastEnd != nil }
        #expect(countdown.lastEnd == .reachedZero)
        countdown.start(seconds: 2) {}
        #expect(countdown.lastEnd == nil, "a new countdown starts afresh")
        countdown.cancel()
        #expect(countdown.lastEnd == .canceled)
    }
}

extension CaptureStatus {
    /// Whether the status reports saved photos.
    var isSaved: Bool {
        switch self {
        case .saved, .savedBracket, .savedBurst: true
        case .idle, .capturing, .saving, .failed: false
        }
    }
}
