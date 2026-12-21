import Foundation
import Testing

@_spi(NopeInternals) @testable import NopeCore

/// A gate a test opens: whatever waits at it continues once it is open.
actor Gate {
    private var isOpen = false
    private var waiting: [CheckedContinuation<Void, Never>] = []

    /// How many are waiting.
    var waitingCount: Int { waiting.count }

    /// Waits until the gate is open.
    func pass() async {
        if isOpen { return }
        await withCheckedContinuation { waiting.append($0) }
    }

    /// Opens the gate for good.
    func open() {
        isOpen = true
        waiting.forEach { $0.resume() }
        waiting = []
    }
}

/// A camera for the capture status tests (issue #129): like a device, it sends
/// `exposureStarted` for each photo before returning it, and returns each photo with its own
/// preview. A test can hold each photo after its exposure starts, script errors, and take
/// brackets and the comparison shot's second photo.
actor StatusBackend: ManualCaptureBackend, ComparisonCaptureBackend {
    /// The app's capture preference: RAW where the lens has it, as 1.1.0 captures.
    nonisolated let capturePreference = CapturePreference.bayerRAWWhereAvailable

    nonisolated let events: AsyncStream<CaptureEvent>
    nonisolated let exposureReadings: AsyncStream<ExposureReading>
    nonisolated let previewSource: (any CameraPreviewSource)? = nil
    private nonisolated let continuation: AsyncStream<CaptureEvent>.Continuation
    private nonisolated let readingsContinuation: AsyncStream<ExposureReading>.Continuation

    let capabilities: DeviceCapabilities
    let deliversPreview: Bool
    private var captureErrors: [CaptureError?]
    private var startErrors: [CaptureError?]
    /// Holds each photo after its exposure starts until it opens, or `nil` for no hold.
    let hold: Gate?
    private(set) var captures = 0

    init(
        lenses: [Lens] = [ManualFixtures.wide], deliversPreview: Bool = true, captureErrors: [CaptureError?] = [],
        startErrors: [CaptureError?] = [], hold: Gate? = nil
    ) {
        self.startErrors = startErrors
        capabilities = DeviceCapabilities(lenses: lenses)
        self.deliversPreview = deliversPreview
        self.captureErrors = captureErrors
        self.hold = hold
        (events, continuation) = AsyncStream.makeStream(of: CaptureEvent.self)
        (exposureReadings, readingsContinuation) = AsyncStream.makeStream(of: ExposureReading.self)
    }

    /// The preview of the photo with this number, from 1: one pixel whose red value is the
    /// number, so a test can tell the frames apart.
    static func preview(_ number: Int) -> PhotoThumbnail? {
        PhotoThumbnail(width: 1, height: 1, rgba: Data([UInt8(number), 0, 0, 255]))
    }

    nonisolated func finish() {
        continuation.finish()
        readingsContinuation.finish()
    }

    func currentPermission() async -> CameraPermission { .authorized }
    func requestPermission() async -> CameraPermission { .authorized }
    func deviceCapabilities() async -> DeviceCapabilities { capabilities }
    func startSession(_ request: CaptureRequest) async throws(CaptureError) {
        let error = startErrors.isEmpty ? nil : startErrors.removeFirst()
        if let error { throw error }
    }
    func stopSession() async {}
    func applyControls(_ controls: DeviceControls) async throws(CaptureError) {}
    func setExposureReadingsEnabled(_ enabled: Bool) async {}
    func setFocus(lensPosition: Double) async throws(CaptureError) -> Double { lensPosition }

    /// A clean photo for the request, with the preview of its number.
    private func photo(for request: CaptureRequest) -> CapturedPhoto {
        captures += 1
        let clean = ScriptedManualBackend.photo(for: request, exposureDuration: 0.01, iso: 100)
        return CapturedPhoto(
            data: clean.data, format: clean.format, lensID: clean.lensID, dimensions: clean.dimensions,
            exposureDuration: clean.exposureDuration, iso: clean.iso, rawImageData: clean.rawImageData,
            preview: deliversPreview ? Self.preview(captures) : nil, isProcessedByChoice: false, mayMergeFrames: false)
    }

    func capturePhoto(_ request: CaptureRequest) async throws(CaptureError) -> CapturedPhoto {
        let error = captureErrors.isEmpty ? nil : captureErrors.removeFirst()
        if let error { throw error }
        continuation.yield(.exposureStarted)
        await hold?.pass()
        return photo(for: request)
    }

    func captureBracket(_ request: CaptureRequest, frames: [BracketFrame]) async throws(CaptureError) -> [CapturedPhoto] {
        for _ in frames { continuation.yield(.exposureStarted) }
        return frames.map { _ in photo(for: request) }
    }

    func captureComparison(_ request: CaptureRequest) async throws(CaptureError) -> PhoneProcessedPhoto {
        PhoneProcessedPhoto(
            data: Data("phone".utf8), format: .heif, dimensions: PhotoDimensions(width: 4, height: 3),
            metadata: MetadataInventory())
    }
}

/// Capture feedback and save status (issue #129, steps 1 and 2; docs/design/release-1.1.md,
/// section 3): the dimming rule, the pending photo in every path, and the honesty rule that
/// nothing says "saved" before the save is confirmed.
@MainActor
struct CaptureStatusTests {
    /// A started camera with the capture status backend, its events observed.
    func makeModel(
        _ backend: StatusBackend = StatusBackend(), library: any PhotoLibrary = FakeLibrary(), clock: FakeClock = FakeClock()
    ) async -> Camera {
        let saver = PhotoSaver(developer: FakeDeveloper(), signer: nil, reader: BytesReader(), library: library, appVersion: "0.2.0", softwareName: TestBrand.softwareName, metadataPolicy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview, viewer: TestConfiguration.viewer)
        let model = CameraModel(driveOptions: .test, timingOptions: .test, backend: backend, saver: saver, clock: clock.clock)
        await model.send(.start)
        let events = Task { await model.observeEvents() }
        return Camera(model: model, backend: backend, events: events)
    }

    /// A started camera and its event loop.
    struct Camera {
        let model: CameraModel
        let backend: StatusBackend
        let events: Task<Void, Never>

        /// Ends the model's event loop once it has applied every event sent so far.
        func finish() async {
            backend.finish()
            await events.value
        }
    }

    // MARK: - The dimming rule

    @Test func thePictureNeverDimsTwiceWithinHalfASecond() {
        let start = ContinuousClock.now
        #expect(CaptureDimming.minimumSpacing == .milliseconds(500))
        #expect(CaptureDimming.dims(exposureAt: start, lastDimming: nil, isBurstRunning: false))
        #expect(!CaptureDimming.dims(exposureAt: start + .milliseconds(499), lastDimming: start, isBurstRunning: false))
        #expect(CaptureDimming.dims(exposureAt: start + .milliseconds(500), lastDimming: start, isBurstRunning: false))
        let times = [0, 0.1, 0.4, 0.5, 0.6, 0.99, 1.0, 1.2, 2.5].map { start + .seconds($0) }
        #expect(CaptureDimming.dimmings(of: times, isBurstRunning: false) == [0, 0.5, 1.0, 2.5].map { start + .seconds($0) })
    }

    @Test func aFastSeriesDimsAtMostTwiceInAnySecond() {
        // A photo every tenth of a second for five seconds, as fast as any series could go.
        let start = ContinuousClock.now
        let times = (0..<50).map { start + .milliseconds($0 * 100) }
        let dimmed = CaptureDimming.dimmings(of: times, isBurstRunning: false)
        #expect(dimmed.count == 10)
        for (index, time) in dimmed.enumerated() {
            let inTheNextSecond = dimmed[index...].prefix { $0 < time + .seconds(1) }
            #expect(inTheNextSecond.count <= 2)
        }
    }

    @Test func aBurstNeverDimsAtAnySpeed() {
        let start = ContinuousClock.now
        #expect(!CaptureDimming.dims(exposureAt: start, lastDimming: nil, isBurstRunning: true))
        for spacing in [100, 500, 1000, 3000] {
            let times = (0..<10).map { start + .milliseconds($0 * spacing) }
            #expect(CaptureDimming.dimmings(of: times, isBurstRunning: true).isEmpty)
        }
    }

    @Test func onlyAnExposureThatDimsIsRecorded() {
        let start = ContinuousClock.now
        var rule = CaptureDimming()
        #expect(rule.lastDimming == nil)
        let inABurst = rule.exposureStarted(at: start, isBurstRunning: true)
        #expect(!inABurst)
        #expect(rule.lastDimming == nil)
        let first = rule.exposureStarted(at: start, isBurstRunning: false)
        let tooSoon = rule.exposureStarted(at: start + .milliseconds(300), isBurstRunning: false)
        #expect(first)
        #expect(!tooSoon)
        #expect(rule.lastDimming == start)
        let later = rule.exposureStarted(at: start + .milliseconds(600), isBurstRunning: false)
        #expect(later)
        #expect(rule.lastDimming == start + .milliseconds(600))
    }

    // MARK: - The pending photo's rules

    @Test func aSlowSaveIsAnnouncedAfterOneSecondOnly() {
        var pending = PendingPhoto(number: 1, preview: StatusBackend.preview(1))
        #expect(PendingPhoto.savingAnnouncementDelay == .seconds(1))
        #expect(pending.phase == .saving)
        #expect(pending.announcesSlowSave)
        #expect(!pending.announcesSaving(after: .zero))
        #expect(!pending.announcesSaving(after: .milliseconds(999)))
        #expect(pending.announcesSaving(after: .seconds(1)))
        // A save that failed in the meantime isn't announced as saving.
        pending.fail(dropsPreview: false)
        #expect(pending.phase == .notSaved)
        #expect(pending.preview == StatusBackend.preview(1))
        #expect(!pending.announcesSaving(after: .seconds(2)))
        // A series' photo is never announced (BURST.md: no per-photo speech).
        let series = PendingPhoto(number: 2, preview: nil, announcesSlowSave: false)
        #expect(!series.announcesSaving(after: .seconds(5)))
    }

    @Test func aMetadataFailureDropsThePreview() {
        var pending = PendingPhoto(number: 1, preview: StatusBackend.preview(1))
        pending.fail(dropsPreview: true)
        #expect(pending.phase == .notSaved)
        #expect(pending.preview == nil)
    }

    // MARK: - The simulated camera

    @Test func theSimulatedCameraSendsExposuresAndPreviewsLikeADevice() async throws {
        let lens = ManualFixtures.wide
        let request = CaptureRequest(lens: lens, preference: .bayerRAWWhereAvailable)
        let frames = [BracketFrame(iso: 100, exposureDuration: 0.01), BracketFrame(iso: 200, exposureDuration: 0.01)]
        let with = SimulatedCaptureBackend(permission: .authorized, capturePreference: .bayerRAWWhereAvailable)
        #expect(with.deliversPreview)
        #expect(try await with.capturePhoto(request).preview == SimulatedCaptureBackend.placeholderPreview)
        #expect(try await with.captureBracket(request, frames: frames).map(\.preview) == [SimulatedCaptureBackend.placeholderPreview, SimulatedCaptureBackend.placeholderPreview])
        with.finishEvents()
        var events: [CaptureEvent] = []
        for await event in with.events { events.append(event) }
        #expect(events == [.exposureStarted, .exposureStarted, .exposureStarted])
        let without = SimulatedCaptureBackend(permission: .authorized, deliversPreview: false, capturePreference: .bayerRAWWhereAvailable)
        #expect(try await without.capturePhoto(request).preview == nil)
        #expect(try await without.captureBracket(request, frames: frames).allSatisfy { $0.preview == nil })
        // A photo that fails is never exposed.
        let failing = SimulatedCaptureBackend(permission: .authorized, captureError: .captureFailed, capturePreference: .bayerRAWWhereAvailable)
        _ = try? await failing.capturePhoto(request)
        failing.finishEvents()
        var none: [CaptureEvent] = []
        for await event in failing.events { none.append(event) }
        #expect(none.isEmpty)
        #expect(SimulatedCaptureBackend.placeholderPreview?.width == 4)
    }

    // MARK: - The order of events for a photo

    @Test func exposureThenReturnedThenSavedAndNothingSaysSavedBefore() async {
        let clock = FakeClock()
        let hold = Gate()
        let backend = StatusBackend(hold: hold)
        let library = HeldLibrary()
        let camera = await makeModel(backend, library: library, clock: clock)
        let model = camera.model
        let inbox = ShortcutInbox(sleep: ShortcutTests.neverTimesOut)
        // Siri's Take Photo, so its answer can be checked too.
        let answer = Task { await model.perform(.takePhoto(PhotoShortcut()), inbox: inbox, settings: nil, presets: nil) }

        // 1. The exposure: the picture dims; nothing is returned yet.
        await waitOrFail("the exposure") { model.exposureDimmings == 1 }
        #expect(model.captureStatus == .capturing)
        #expect(model.pendingPhoto == nil)

        // 2. Returned: the photo's own preview, saving; not in the session, not reported saved.
        await hold.open()
        await waitForActor { await library.isHeld }
        #expect(model.captureStatus == .saving)
        #expect(model.pendingPhoto == PendingPhoto(number: 1, preview: StatusBackend.preview(1)))
        #expect(model.sessionPhotos.photos.isEmpty)
        #expect(model.lastPressPhotos.isEmpty)
        #expect(model.watchStatus == .busy)
        #expect(model.outcome(of: model.captureStatus, planned: 1) == .notSaved(.notRunning))

        // 3. Saved: only now does anything say so, once.
        await library.release()
        let outcome = await answer.value
        #expect(outcome == .saved(isSigned: false))
        guard case .saved = model.captureStatus else {
            Issue.record("expected a saved photo")
            return
        }
        #expect(model.pendingPhoto == nil)
        #expect(model.sessionPhotos.photos.count == 1)
        #expect(model.lastPressPhotos.count == 1)
        #expect(model.exposureDimmings == 1)
        await camera.finish()
    }

    @Test func exposureThenReturnedThenFailed() async {
        let camera = await makeModel(library: FakeLibrary(error: .saveFailed))
        let model = camera.model
        await model.send(.capture)
        #expect(model.captureStatus == .failed(.saveFailed))
        // Marked not saved, still with its preview, until the next capture; never in the session.
        #expect(model.pendingPhoto?.phase == .notSaved)
        #expect(model.pendingPhoto?.preview == StatusBackend.preview(1))
        #expect(model.sessionPhotos.photos.isEmpty)
        #expect(model.lastPressPhotos.isEmpty)
        await waitOrFail("the exposure was seen") { model.exposureDimmings == 1 }
        // The next photo starts afresh: its own pending photo, then not saved again.
        await model.send(.capture)
        #expect(model.pendingPhoto?.number == 2)
        #expect(model.pendingPhoto?.preview == StatusBackend.preview(2))
        await camera.finish()
    }

    @Test func closingTheMessageDropsTheNotSavedPhotoOnly() async {
        // Nothing pending: nothing to drop.
        let library = HeldLibrary()
        let camera = await makeModel(library: library)
        let model = camera.model
        model.dropNotSavedPhoto()
        #expect(model.pendingPhoto == nil)
        // Saving: kept, a single photo, not a bracket.
        let capture = Task { await model.send(.capture) }
        await waitForActor { await library.isHeld }
        model.dropNotSavedPhoto()
        #expect(model.pendingPhoto?.phase == .saving)
        #expect(model.pendingPhoto?.isBracket == false)
        await library.release()
        await capture.value
        await camera.finish()
        // Not saved: dropped once the message closes.
        let failing = await makeModel(library: FakeLibrary(error: .saveFailed))
        await failing.model.send(.capture)
        #expect(failing.model.pendingPhoto?.phase == .notSaved)
        failing.model.dropNotSavedPhoto()
        #expect(failing.model.pendingPhoto == nil)
        await failing.finish()
    }

    @Test func aPhotoThatFailsTheMetadataCheckKeepsNoPreview() async {
        let backend = StatusBackend()
        let saver = PhotoSaver(
            developer: FakeDeveloper(), signer: nil, reader: BytesReader(error: .metadataNotAllowed), library: FakeLibrary(),
            appVersion: "0.2.0", softwareName: TestBrand.softwareName, metadataPolicy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview, viewer: TestConfiguration.viewer)
        let model = CameraModel(driveOptions: .test, timingOptions: .test, backend: backend, saver: saver)
        await model.send(.start)
        await model.send(.capture)
        #expect(model.captureStatus == .failed(.metadataNotAllowed))
        #expect(model.pendingPhoto?.phase == .notSaved)
        #expect(model.pendingPhoto?.preview == nil)
        #expect(model.sessionPhotos.photos.isEmpty)
    }

    @Test func withoutASaverThePhotoIsNotSaved() async {
        let model = CameraModel(driveOptions: .test, timingOptions: .test, backend: StatusBackend())
        await model.send(.start)
        await model.send(.capture)
        #expect(model.captureStatus == .failed(.savingUnavailable))
        #expect(model.pendingPhoto?.phase == .notSaved)
    }

    @Test func aCameraWithoutAPreviewShowsTheNeutralTile() async {
        let library = HeldLibrary()
        let camera = await makeModel(StatusBackend(deliversPreview: false), library: library)
        let model = camera.model
        let capture = Task { await model.send(.capture) }
        await waitForActor { await library.isHeld }
        #expect(model.pendingPhoto?.phase == .saving)
        #expect(model.pendingPhoto?.preview == nil)
        await library.release()
        await capture.value
        #expect(model.pendingPhoto == nil)
        await camera.finish()
    }

    @Test func nothingIsPendingWhenNoPhotoIsReturned() async {
        let camera = await makeModel(StatusBackend(captureErrors: [.captureFailed]))
        let model = camera.model
        await model.send(.capture)
        #expect(model.captureStatus == .failed(.captureFailed))
        #expect(model.pendingPhoto == nil)
        #expect(model.exposureDimmings == 0)
        await camera.finish()
    }

    // MARK: - Every path

    @Test func theBlankPictureRetryIsPendingOnlyOnceItsPhotoReturns() async {
        let library = HeldLibrary()
        let camera = await makeModel(StatusBackend(captureErrors: [.blankPicture]), library: library)
        let model = camera.model
        let capture = Task { await model.send(.capture) }
        await waitForActor { await library.isHeld }
        #expect(model.pendingPhoto?.number == 1, "the blank picture was never returned, so the retry is the first")
        #expect(model.pendingPhoto?.phase == .saving)
        await library.release()
        await capture.value
        #expect(model.pendingPhoto == nil)
        guard case .saved = model.captureStatus else {
            Issue.record("expected the retry to be saved")
            return
        }
        await camera.finish()
    }

    @Test func aBracketShowsItsNewestFrameUntilEveryFrameIsSaved() async {
        let library = HeldLibrary()
        let camera = await makeModel(library: library)
        let model = camera.model
        await model.manual.record(ManualFixtures.reading)
        await model.send(.manual(.setBracket(.standard)))
        let capture = Task { await model.send(.capture) }
        await waitForActor { await library.isHeld }
        #expect(model.pendingPhoto?.preview == StatusBackend.preview(3), "the newest of the three frames")
        #expect(model.pendingPhoto?.phase == .saving)
        #expect(model.pendingPhoto?.isBracket == true, "a slow save is announced in the plural")
        await library.release()
        await capture.value
        guard case .savedBracket(let photos) = model.captureStatus else {
            Issue.record("expected a saved bracket")
            return
        }
        #expect(photos.count == 3)
        #expect(model.pendingPhoto == nil)
        // The three frames' exposures started together: the picture dimmed once.
        await waitOrFail("the bracket's exposures") { model.exposureDimmings == 1 }
        await camera.finish()
    }

    @Test func aBracketThatStopsPartWayShowsItsSavedFrames() async {
        let camera = await makeModel(library: FakeLibrary(error: .saveFailed, failsAfter: 1))
        let model = camera.model
        await model.manual.record(ManualFixtures.reading)
        await model.send(.manual(.setBracket(.standard)))
        await model.send(.capture)
        #expect(model.captureStatus == .failed(.saveFailed))
        #expect(model.pendingPhoto == nil, "the saved frame shows as Last Photo, as in 1.0.0")
        #expect(model.lastPressPhotos.count == 1, "only saved frames are kept")
        await camera.finish()
    }

    @Test func theComparisonShotShowsOnlyTheAppsOwnPhoto() async {
        let library = HeldLibrary()
        let camera = await makeModel(library: library)
        let model = camera.model
        model.comparison.renderer = RecordingRenderer()
        await model.send(.comparison(.setOn(true)))
        let capture = Task { await model.send(.capture) }
        await waitForActor { await library.isHeld }
        // The app's photo, saving; the phone's version is never shown in the spot.
        #expect(model.pendingPhoto?.number == 1)
        #expect(model.pendingPhoto?.preview == StatusBackend.preview(1))
        await library.release()
        await capture.value
        #expect(model.pendingPhoto == nil)
        #expect(model.sessionPhotos.photos.count == 1)
        await camera.finish()
    }

    @Test func aBurstShowsNoPreviewAndNeverDims() async {
        let clock = FakeClock()
        let camera = await makeModel(clock: clock)
        let model = camera.model
        await model.send(.drive(.setMode(.burst)))
        let burst = Task { await model.takeBurst(frames: 3) }
        await burst.value
        #expect(model.pendingPhoto == nil)
        guard case .savedBurst(let photos) = model.captureStatus else {
            Issue.record("expected a saved burst")
            return
        }
        #expect(photos.count == 3)
        // Every frame's exposure was seen during the burst, and none dimmed the picture.
        await settle()
        #expect(model.exposureDimmings == 0)
        await camera.finish()
    }

    @Test func anIntervalPhotoIsPendingButNotAnnounced() async {
        let library = HeldLibrary()
        let camera = await makeModel(library: library)
        let model = camera.model
        await model.send(.manual(.setInterval(IntervalSettings(interval: 60, count: 2))))
        await model.send(.manual(.startInterval))
        await waitForActor { await library.isHeld }
        #expect(model.pendingPhoto?.phase == .saving)
        #expect(model.pendingPhoto?.announcesSlowSave == false)
        await model.send(.manual(.stopInterval))
        await library.release()
        await camera.finish()
    }

    @Test func spacedPhotosDimEachAndQuickOnesDimOnce() async {
        let clock = FakeClock()
        let backend = StatusBackend()
        let camera = await makeModel(backend, clock: clock)
        let model = camera.model
        await model.send(.capture)
        await waitOrFail("the first exposure") { model.exposureDimmings == 1 }
        clock.advance(by: 0.2)
        await model.send(.capture)
        await waitForActor { await backend.captures == 2 }
        await settle()
        #expect(model.exposureDimmings == 1, "0.2 s after the last dimming")
        clock.advance(by: 0.4)
        await model.send(.capture)
        await waitOrFail("the third exposure") { model.exposureDimmings == 2 }
        await camera.finish()
    }

    // MARK: - Leaving the app

    @Test func leavingTheAppDropsThePreviewAndAPhotoTakenAwayHasNone() async {
        let library = HeldLibrary()
        let camera = await makeModel(library: library)
        let model = camera.model
        let capture = Task { await model.send(.capture) }
        await waitForActor { await library.isHeld }
        #expect(model.pendingPhoto?.preview != nil)
        await model.send(.setInForeground(false))
        #expect(model.pendingPhoto?.preview == nil)
        #expect(model.pendingPhoto?.phase == .saving)
        await library.release()
        await capture.value
        #expect(model.pendingPhoto == nil)
        // A photo taken while the app is away (Siri, the watch) keeps no preview.
        let heldAgain = HeldLibrary()
        let awayCamera = await makeModel(library: heldAgain)
        let away = awayCamera.model
        await away.send(.setInForeground(false))
        let awayCapture = Task { await away.send(.capture) }
        await waitForActor { await heldAgain.isHeld }
        #expect(away.pendingPhoto?.phase == .saving)
        #expect(away.pendingPhoto?.preview == nil)
        await heldAgain.release()
        await awayCapture.value
        await camera.finish()
        await awayCamera.finish()
    }
}
