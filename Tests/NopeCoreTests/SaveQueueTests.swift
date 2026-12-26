import Foundation
import Testing

@_spi(NopeInternals) @testable import NopeCore

/// A photo library whose adds, counted from 1, can each be held until released, or fail, so a
/// test can see the order of the saves.
actor QueueLibrary: PhotoLibrary {
    private var holding: Set<Int>
    private let failing: Set<Int>
    private var waiting: [Int: CheckedContinuation<Void, Never>] = [:]
    /// How many adds have started.
    private(set) var adds = 0

    init(holding: Set<Int> = [], failing: Set<Int> = []) {
        self.holding = holding
        self.failing = failing
    }

    func add(_ assets: [PhotoLibraryAsset]) async throws(CaptureError) {
        adds += 1
        let number = adds
        if holding.contains(number) { await withCheckedContinuation { waiting[number] = $0 } }
        if failing.contains(number) { throw .saveFailed }
    }

    /// Whether the add with this number is held now.
    func isHolding(_ number: Int) -> Bool {
        waiting[number] != nil
    }

    /// Lets the add with this number finish, now or when it comes.
    func release(_ number: Int) {
        holding.remove(number)
        waiting.removeValue(forKey: number)?.resume()
    }
}

/// Shooting during a save (issue #129, step 3; docs/design/release-1.1.md, 3.4; decision 10):
/// the queue's order, its limit, a failure in the middle, leaving the app with photos pending,
/// and the honesty rule that each photo is reported saved only after its own save.
@MainActor
struct SaveQueueTests {
    /// A lens whose photos are larger than 12 MP (48 MP).
    static let largeLens = Lens(
        id: "wide-48", kind: .wide, bayerRAWFormat: nil, photoDimensions: [PhotoDimensions(width: 8064, height: 6048)])

    /// A started camera on the capture status backend, its events observed.
    func makeModel(
        _ backend: StatusBackend = StatusBackend(), library: any PhotoLibrary = FakeLibrary(), clock: FakeClock = FakeClock()
    ) async -> CaptureStatusTests.Camera {
        await CaptureStatusTests().makeModel(backend, library: library, clock: clock)
    }

    /// Takes a photo in a task, as the shutter does, and waits until the camera has returned it.
    func press(_ model: CameraModel, until photos: Int) async -> Task<Void, Never> {
        let task = Task { await model.send(.capture) }
        await waitOrFail("photo \(photos) returned") { model.saveQueue.photoCount == photos && model.captureStatus != .capturing }
        return task
    }

    // MARK: - The queue's rules

    @Test func theLimitIsTwoUpTo12MPAndOneAbove() {
        let queue = SaveQueue()
        let small = PhotoDimensions(width: 4032, height: 3024)
        let large = PhotoDimensions(width: 5712, height: 4284)
        #expect(SaveQueue.mostSmallPhotos == 2)
        #expect(SaveQueue.mostLargePhotos == 1)
        #expect(!SaveQueue.isLarge(small), "4032 × 3024 is the 12 MP readout")
        #expect(!SaveQueue.isLarge(PhotoDimensions(width: 1, height: SaveQueue.largestSmallPhotoPixelCount)))
        #expect(SaveQueue.isLarge(PhotoDimensions(width: 1, height: SaveQueue.largestSmallPhotoPixelCount + 1)))
        #expect(SaveQueue.isLarge(large))
        #expect(queue.limit(nextPhotoSize: nil) == 2)
        #expect(queue.limit(nextPhotoSize: small) == 2)
        #expect(queue.limit(nextPhotoSize: large) == 1)
        _ = queue.enqueue(dimensions: small, pending: nil)
        #expect(queue.hasRoom(nextPhotoSize: small))
        #expect(!queue.hasRoom(nextPhotoSize: large), "the next photo is larger than 12 MP")
        _ = queue.enqueue(dimensions: large, pending: nil)
        #expect(queue.limit(nextPhotoSize: nil) == 1, "a waiting photo is larger than 12 MP")
        #expect(!queue.hasRoom(nextPhotoSize: nil))
    }

    @Test func lowMemoryAllowsOnePhotoUntilTheAppLeaves() {
        let queue = SaveQueue()
        queue.memoryIsLow()
        #expect(queue.isMemoryLow)
        #expect(queue.limit(nextPhotoSize: nil) == 1)
        queue.dropPreviews()
        #expect(!queue.isMemoryLow)
        #expect(queue.limit(nextPhotoSize: nil) == 2)
    }

    @Test func aPressWithoutAPhotoIsNotCountedAsSaving() {
        let queue = SaveQueue()
        let pending = PendingPhoto(number: 4, preview: StatusBackend.preview(4))
        _ = queue.enqueue(dimensions: PhotoDimensions(width: 4, height: 3), pending: pending)
        let noPhoto = queue.enqueue(dimensions: nil, pending: nil)
        #expect(queue.photoCount == 1)
        #expect(queue.entries.count == 2)
        #expect(queue.contains(number: 4))
        #expect(!queue.contains(number: 5))
        #expect(queue.entries.last?.isSaveFinished == true, "it has nothing to save")
        // An unknown ticket changes nothing.
        queue.saveFinished(noPhoto + 1)
        #expect(queue.entries.first?.isSaveFinished == false)
        queue.dropPreviews()
        #expect(queue.entries.first?.pending?.preview == nil)
        #expect(queue.entries.first?.pending?.number == 4)
    }

    @Test func savesTakeTurnsAndResultsWaitForTheCamera() async {
        let queue = SaveQueue()
        let first = queue.enqueue(dimensions: PhotoDimensions(width: 4, height: 3), pending: nil)
        let second = queue.enqueue(dimensions: PhotoDimensions(width: 4, height: 3), pending: nil)
        await queue.waitForTurnToSave(first)
        let secondSave = Task { await queue.waitForTurnToSave(second) }
        let secondReport = Task { await queue.waitForTurnToReport(second) }
        await settle()
        queue.saveFinished(first)
        await secondSave.value
        // The first result waits while the camera takes a photo.
        queue.isCameraBusy = true
        var firstReported = false
        let firstReport = Task {
            await queue.waitForTurnToReport(first)
            firstReported = true
        }
        await settle()
        #expect(!firstReported)
        queue.isCameraBusy = false
        await firstReport.value
        queue.reportedSaved(first)
        await secondReport.value
        queue.reportedSaved(second)
        #expect(queue.isEmpty)
    }

    @Test func aResultWokenAsTheCameraStartsTheNextPhotoWaitsForThatPhotoToo() async {
        let queue = SaveQueue()
        let first = queue.enqueue(dimensions: PhotoDimensions(width: 4, height: 3), pending: nil)
        queue.isCameraBusy = true
        var reported = false
        let report = Task {
            await queue.waitForTurnToReport(first)
            reported = true
        }
        await settle()
        // The camera returns its photo, which wakes the result, and starts the next photo before
        // the woken task has run.
        queue.isCameraBusy = false
        queue.isCameraBusy = true
        await settle()
        #expect(!reported, "no result is reported while the camera is taking a photo")
        queue.isCameraBusy = false
        await report.value
        #expect(reported)
    }

    @Test func aFailedPressLeavesNoRoomUntilItIsReported() {
        let queue = SaveQueue()
        let small = PhotoDimensions(width: 4032, height: 3024)
        _ = queue.enqueue(dimensions: small, pending: nil)
        #expect(!queue.holdsFailedPress)
        #expect(queue.hasRoom(nextPhotoSize: small))
        let failedPress = queue.enqueue(dimensions: nil, pending: nil)
        #expect(queue.holdsFailedPress)
        #expect(!queue.hasRoom(nextPhotoSize: small), "one photo waits, under the limit, but a press failed")
        queue.reportedFailure(failedPress, error: .captureFailed, notSavedPhoto: nil)
        #expect(!queue.holdsFailedPress)
        #expect(!queue.hasRoom(nextPhotoSize: small), "the failure is held")
    }

    @Test func aFailureIsHeldUntilThePhotosBehindItHaveTheirResults() async {
        let queue = SaveQueue()
        #expect(queue.heldFailure == nil)
        await queue.waitForFailureReport()
        let first = queue.enqueue(dimensions: PhotoDimensions(width: 4, height: 3), pending: nil)
        let second = queue.enqueue(dimensions: PhotoDimensions(width: 4, height: 3), pending: nil)
        var notSaved = PendingPhoto(number: 1, preview: nil)
        notSaved.fail(dropsPreview: false)
        queue.reportedFailure(first, error: .saveFailed, notSavedPhoto: notSaved)
        #expect(queue.holdsFailure)
        #expect(!queue.hasRoom(nextPhotoSize: nil), "no photo until the failure is reported")
        #expect(queue.heldFailure?.notSaved == 1)
        let waiter = Task { await queue.waitForFailureReport() }
        await settle()
        queue.reportedFailure(second, error: .developmentFailed, notSavedPhoto: nil)
        let failure = queue.heldFailure
        #expect(queue.isEmpty)
        #expect(failure?.firstError == .saveFailed)
        #expect(failure?.total == 2)
        #expect(failure?.notSaved == 2)
        #expect(failure?.newestNotSaved == notSaved, "the second press returned no photo")
        queue.failureReported()
        #expect(!queue.holdsFailure)
        await waiter.value
    }

    // MARK: - The model

    @Test func theNextPhotoIsTakenWhileTheLastSavesAndSavesKeepCaptureOrder() async {
        let clock = FakeClock()
        let backend = StatusBackend()
        let library = QueueLibrary(holding: [1, 2])
        let camera = await makeModel(backend, library: library, clock: clock)
        let model = camera.model
        let start = clock.date
        let first = await press(model, until: 1)
        await waitForActor { await library.isHolding(1) }
        #expect(model.captureStatus == .saving)
        #expect(!model.canCapture, "Siri, the watch, brackets and bursts wait for the save")
        #expect(model.canTakeNextPhoto)
        #expect(model.canPressShutter)
        #expect(!model.canChangeLens)
        #expect(model.watchStatus == .busy)
        clock.advance(by: 1)
        let second = await press(model, until: 2)
        #expect(await backend.captures == 2)
        #expect(model.pendingPhoto == PendingPhoto(number: 2, preview: StatusBackend.preview(2)))
        // At the limit: the shutter is unavailable, and a press takes nothing.
        #expect(!model.canPressShutter)
        await model.send(.capture)
        #expect(await backend.captures == 2)
        // The second save waits for the first: Photos gets them in the order taken.
        await settle()
        #expect(await library.adds == 1)
        #expect(model.sessionPhotos.photos.isEmpty)
        await library.release(1)
        await first.value
        guard case .saved = model.captureStatus else {
            Issue.record("expected the first photo saved, got \(model.captureStatus)")
            return
        }
        #expect(model.sessionPhotos.photos.count == 1)
        #expect(model.lastPressPhotos.count == 1)
        #expect(model.pendingPhoto?.number == 2, "the newer photo still shows as saving")
        #expect(model.saveQueue.photoCount == 1)
        #expect(model.canPressShutter, "room for another photo")
        #expect(model.watchStatus == .busy)
        await waitForActor { await library.isHolding(2) }
        await library.release(2)
        await second.value
        guard case .saved = model.captureStatus else {
            Issue.record("expected the second photo saved, got \(model.captureStatus)")
            return
        }
        #expect(model.sessionPhotos.photos.map(\.takenAt) == [start, start.addingTimeInterval(1)], "in the order taken")
        #expect(model.pendingPhoto == nil)
        #expect(model.saveQueue.isEmpty)
        #expect(model.canCapture)
        await camera.finish()
    }

    @Test func eachPhotoIsReportedSavedOnlyAfterItsOwnSave() async {
        let library = QueueLibrary(holding: [1, 2])
        let camera = await makeModel(library: library)
        let model = camera.model
        var saved: [CaptureStatus] = []
        let watcher = Task { @MainActor in
            var last = model.captureStatus
            while !Task.isCancelled {
                if model.captureStatus != last {
                    last = model.captureStatus
                    if case .saved = last { saved.append(last) }
                }
                await Task.yield()
            }
        }
        let first = await press(model, until: 1)
        let second = await press(model, until: 2)
        await settle()
        // Nothing says "saved" while both are held.
        #expect(saved.isEmpty)
        #expect(model.sessionPhotos.photos.isEmpty)
        #expect(model.lastPressPhotos.isEmpty)
        #expect(model.outcome(of: model.captureStatus, planned: 1) == .notSaved(.notRunning))
        await library.release(1)
        await first.value
        await settle()
        #expect(saved.count == 1, "the first photo, once")
        #expect(model.saveQueue.photoCount == 1)
        await waitForActor { await library.isHolding(2) }
        await library.release(2)
        await second.value
        await settle()
        #expect(saved.count == 2, "then the second, once")
        watcher.cancel()
        await camera.finish()
    }

    @Test func largePhotosWaitOneAtATime() async {
        let library = QueueLibrary(holding: [1])
        let backend = StatusBackend(lenses: [Self.largeLens])
        let camera = await makeModel(backend, library: library)
        let model = camera.model
        let first = await press(model, until: 1)
        #expect(!model.canTakeNextPhoto, "a 48 MP photo waits alone")
        #expect(!model.canPressShutter)
        await model.send(.capture)
        #expect(await backend.captures == 1)
        await waitForActor { await library.isHolding(1) }
        await library.release(1)
        await first.value
        #expect(model.canPressShutter)
        await camera.finish()
    }

    @Test func lowMemoryAllowsOnePhotoWaiting() async {
        let library = QueueLibrary(holding: [1])
        let backend = StatusBackend()
        let camera = await makeModel(backend, library: library)
        let model = camera.model
        await model.send(.releasePhotoPreviews)
        let first = await press(model, until: 1)
        #expect(!model.canTakeNextPhoto)
        await model.send(.capture)
        #expect(await backend.captures == 1)
        await waitForActor { await library.isHolding(1) }
        await library.release(1)
        await first.value
        await camera.finish()
    }

    @Test func onlyAPlainSinglePhotoIsTakenDuringASave() async {
        let library = QueueLibrary(holding: [1])
        let backend = StatusBackend()
        let camera = await makeModel(backend, library: library)
        let model = camera.model
        await model.manual.record(ManualFixtures.reading)
        let first = await press(model, until: 1)
        // A bracket, the self-timer, a burst and a comparison shot each wait for the save.
        await model.send(.manual(.setBracket(.standard)))
        #expect(!model.canTakeNextPhoto)
        await model.send(.capture)
        await model.send(.manual(.setBracket(nil)))
        await model.send(.drive(.setMode(.timer(.threeSeconds))))
        #expect(!model.canTakeNextPhoto)
        await model.send(.drive(.setMode(.burst)))
        #expect(!model.canPressShutter)
        await model.send(.drive(.startBurst))
        #expect(!(await model.takeFrames(limit: 1, tracker: model.drive, stopsOnLowBattery: false)), "a burst doesn't begin")
        await model.send(.drive(.setMode(.single)))
        model.comparison.renderer = RecordingRenderer()
        await model.send(.comparison(.setOn(true)))
        #expect(!model.canTakeNextPhoto)
        await model.send(.comparison(.setOn(false)))
        #expect(model.canTakeNextPhoto)
        #expect(await backend.captures == 1)
        await waitForActor { await library.isHolding(1) }
        await library.release(1)
        await first.value
        await camera.finish()
    }

    @Test func aFailureInTheMiddleIsReportedOnceForThePhotosWaiting() async {
        // The second save is held too, so it can't finish (and the held failure be reported)
        // before the checks of the held state below, however the tasks are scheduled.
        let library = QueueLibrary(holding: [1, 2], failing: [1])
        let camera = await makeModel(library: library)
        let model = camera.model
        let first = await press(model, until: 1)
        let second = await press(model, until: 2)
        await library.release(1)
        // The first failed: held, and the shutter is unavailable until the second has its result.
        await waitOrFail("the failure is held") { model.saveQueue.holdsFailure }
        #expect(!model.canPressShutter)
        #expect(model.captureStatus == .saving)
        await library.release(2)
        await first.value
        await second.value
        #expect(model.captureStatus == .failed(.saveFailed))
        #expect(model.saveFailures == SaveFailureCount(notSaved: 1, total: 2))
        // The saved one is in the session; the spot shows the one not saved, with its preview.
        #expect(model.sessionPhotos.photos.count == 1)
        #expect(model.lastPressPhotos.isEmpty)
        #expect(model.pendingPhoto?.number == 1)
        #expect(model.pendingPhoto?.phase == .notSaved)
        #expect(model.pendingPhoto?.preview == StatusBackend.preview(1))
        #expect(model.canPressShutter)
        // The next capture starts afresh.
        await model.send(.capture)
        #expect(model.saveFailures == nil)
        await camera.finish()
    }

    @Test func noCaptureStartsBetweenTheLastResultAndTheHeldFailuresReport() async {
        let backend = StatusBackend()
        let camera = await makeModel(backend)
        let model = camera.model
        #expect(model.canCapture)
        // The state between the last waiting photo's "saved" and the report of the failure held
        // for the photo before it, set step by step as `save` does: the first photo failed, the
        // second was reported saved, nothing waits, and the failure is still to be reported.
        let queue = model.saveQueue
        let size = PhotoDimensions(width: 4032, height: 3024)
        let first = queue.enqueue(dimensions: size, pending: nil)
        let second = queue.enqueue(dimensions: size, pending: nil)
        queue.reportedFailure(first, error: .saveFailed, notSavedPhoto: nil)
        queue.reportedSaved(second)
        model.captureStatus = .saved(ShortcutTests.photo(.signed))
        #expect(queue.isEmpty)
        #expect(queue.holdsFailure)
        // Nothing can start then, so the failure never lands on a running capture.
        #expect(!model.canCapture)
        #expect(!model.canTakeNextPhoto)
        #expect(!model.canPressShutter)
        await model.send(.capture)
        #expect(await backend.captures == 0)
        #expect(model.captureStatus == .saved(ShortcutTests.photo(.signed)))
        // Once the failure is reported the shutter is free again.
        model.captureStatus = .failed(.saveFailed)
        queue.failureReported()
        #expect(model.canCapture)
        #expect(model.canPressShutter)
        await camera.finish()
    }

    @Test func photosStillWaitingAfterAnEarlierResultAreStillBeingFinished() async {
        let library = QueueLibrary(holding: [1, 2])
        let camera = await makeModel(library: library)
        let model = camera.model
        let first = await press(model, until: 1)
        let second = await press(model, until: 2)
        await library.release(1)
        await first.value
        guard case .saved = model.captureStatus else {
            Issue.record("expected the first photo saved, got \(model.captureStatus)")
            return
        }
        // Leaving the app now must still ask iOS for time to finish the second save.
        #expect(model.isFinishingPhotos)
        await waitForActor { await library.isHolding(2) }
        await library.release(2)
        await second.value
        #expect(!model.isFinishingPhotos)
        await camera.finish()
    }

    @Test func aPhotoSiriAskedForIsNotJoinedByAShutterPhoto() async {
        let library = QueueLibrary(holding: [1])
        let backend = StatusBackend()
        let camera = await makeModel(backend, library: library)
        let model = camera.model
        let inbox = ShortcutInbox(sleep: ShortcutTests.neverTimesOut)
        let server = Task { await model.serveShortcuts(from: inbox) }
        defer { server.cancel() }
        await waitUntil { inbox.isServed }
        let request = Task { await inbox.submit(.takePhoto(PhotoShortcut())) }
        await waitOrFail("the request's photo returned") { model.saveQueue.photoCount == 1 && model.captureStatus == .saving }
        // The request reads its own photo's result from the capture status, so the shutter waits
        // for the save, as in 1.0.0.
        #expect(!model.canTakeNextPhoto)
        #expect(!model.canPressShutter)
        await model.send(.capture)
        #expect(await backend.captures == 1)
        await waitForActor { await library.isHolding(1) }
        await library.release(1)
        #expect(await request.value == .saved(isSigned: false))
        #expect(model.sessionPhotos.photos.count == 1)
        // Once the request is answered, the shutter's photos may wait together again.
        await waitOrFail("the request ended") { model.ownResultCaptures == 0 }
        #expect(model.canPressShutter)
        await camera.finish()
    }

    @Test func twoFailuresShowTheNewestAndCountBoth() async {
        let library = QueueLibrary(holding: [1], failing: [1, 2])
        let camera = await makeModel(library: library)
        let model = camera.model
        let first = await press(model, until: 1)
        let second = await press(model, until: 2)
        await library.release(1)
        await second.value
        await first.value
        #expect(model.captureStatus == .failed(.saveFailed))
        #expect(model.saveFailures == SaveFailureCount(notSaved: 2, total: 2))
        #expect(model.pendingPhoto?.number == 2)
        #expect(model.sessionPhotos.photos.isEmpty)
        await camera.finish()
    }

    @Test func aLaterFailureAloneIsReportedAsForOnePhoto() async {
        let library = QueueLibrary(holding: [1], failing: [2])
        let camera = await makeModel(library: library)
        let model = camera.model
        let first = await press(model, until: 1)
        let second = await press(model, until: 2)
        await library.release(1)
        await first.value
        guard case .saved = model.captureStatus else {
            Issue.record("expected the first photo saved, got \(model.captureStatus)")
            return
        }
        await second.value
        #expect(model.captureStatus == .failed(.saveFailed))
        #expect(model.saveFailures == nil, "one photo on its own: the 1.0.0 message")
        #expect(model.pendingPhoto?.number == 2)
        #expect(model.pendingPhoto?.phase == .notSaved)
        #expect(model.sessionPhotos.photos.count == 1)
        await camera.finish()
    }

    @Test func aCaptureFailureBehindASaveIsReportedAfterIt() async {
        let library = QueueLibrary(holding: [1])
        let backend = StatusBackend(captureErrors: [nil, .captureFailed])
        let camera = await makeModel(backend, library: library)
        let model = camera.model
        let first = await press(model, until: 1)
        let second = Task { await model.send(.capture) }
        await waitOrFail("the failed press waits") { model.saveQueue.entries.count == 2 }
        #expect(model.saveQueue.photoCount == 1, "a press with no photo isn't counted as saving")
        #expect(model.captureStatus == .saving)
        #expect(model.pendingPhoto?.number == 1)
        // After a failure no photo is taken until the photos waiting have their results.
        #expect(!model.canTakeNextPhoto)
        #expect(!model.canPressShutter)
        await model.send(.capture)
        #expect(await backend.captures == 1, "the press is refused: only the first photo was returned")
        await library.release(1)
        await first.value
        await second.value
        #expect(model.captureStatus == .failed(.captureFailed))
        #expect(model.saveFailures == nil)
        #expect(model.pendingPhoto == nil, "no photo was returned for it")
        #expect(model.sessionPhotos.photos.count == 1)
        await camera.finish()
    }

    @Test func aFailedSaveAndAFailedPressBehindItAreCountedTogether() async {
        let library = QueueLibrary(holding: [1], failing: [1])
        let backend = StatusBackend(captureErrors: [nil, .captureFailed])
        let camera = await makeModel(backend, library: library)
        let model = camera.model
        let first = await press(model, until: 1)
        let second = Task { await model.send(.capture) }
        await waitOrFail("the failed press waits") { model.saveQueue.entries.count == 2 }
        await library.release(1)
        await first.value
        await second.value
        #expect(model.captureStatus == .failed(.saveFailed), "the first failure's reason")
        #expect(model.saveFailures == SaveFailureCount(notSaved: 2, total: 2))
        #expect(model.pendingPhoto?.number == 1, "the newest photo not saved")
        await camera.finish()
    }

    @Test func aBlankPictureBehindASaveIsRetriedInTurn() async {
        let library = QueueLibrary(holding: [1])
        let backend = StatusBackend(captureErrors: [nil, .blankPicture, .blankPicture])
        let camera = await makeModel(backend, library: library)
        let model = camera.model
        let first = await press(model, until: 1)
        let second = Task { await model.send(.capture) }
        await waitOrFail("the blank retry waits") { model.saveQueue.entries.count == 2 }
        #expect(model.sessionStatus == .noPicture)
        await library.release(1)
        await first.value
        await second.value
        #expect(model.captureStatus == .failed(.blankPicture))
        #expect(model.sessionPhotos.photos.count == 1)
        await camera.finish()
    }

    @Test func aBlankPictureWhoseRestartFailsBehindASaveIsReportedInTurn() async {
        let library = QueueLibrary(holding: [1])
        let backend = StatusBackend(captureErrors: [nil, .blankPicture], startErrors: [nil, .configurationFailed])
        let camera = await makeModel(backend, library: library)
        let model = camera.model
        let first = await press(model, until: 1)
        let second = Task { await model.send(.capture) }
        await waitOrFail("the failed restart waits") { model.saveQueue.entries.count == 2 }
        await library.release(1)
        await first.value
        await second.value
        #expect(model.captureStatus == .failed(.blankPicture))
        await camera.finish()
    }

    @Test func aBlankPictureBehindASaveThatComesBackIsSavedInTurn() async {
        let library = QueueLibrary(holding: [1])
        let backend = StatusBackend(captureErrors: [nil, .blankPicture])
        let camera = await makeModel(backend, library: library)
        let model = camera.model
        let first = await press(model, until: 1)
        let second = Task { await model.send(.capture) }
        await waitOrFail("the retry is returned") { model.saveQueue.photoCount == 2 }
        await library.release(1)
        await first.value
        await second.value
        #expect(model.sessionPhotos.photos.count == 2)
        await camera.finish()
    }

    @Test func leavingTheAppWithPhotosPendingSavesThemAndKeepsNoPreview() async {
        let library = QueueLibrary(holding: [1])
        let camera = await makeModel(library: library)
        let model = camera.model
        await model.send(.releasePhotoPreviews)
        #expect(model.saveQueue.isMemoryLow)
        await model.send(.setInForeground(true))
        let first = await press(model, until: 1)
        await model.send(.setInForeground(false))
        #expect(model.pendingPhoto?.preview == nil)
        #expect(model.saveQueue.entries.allSatisfy { $0.pending?.preview == nil })
        #expect(!model.saveQueue.isMemoryLow, "a new visit starts with the usual limit")
        await waitForActor { await library.isHolding(1) }
        await library.release(1)
        await first.value
        guard case .saved = model.captureStatus else {
            Issue.record("expected the photo saved, got \(model.captureStatus)")
            return
        }
        #expect(model.sessionPhotos.photos.count == 1)
        await camera.finish()
    }

    @Test func withoutASaverEveryPhotoIsReportedNotSavedInTurn() async {
        let model = CameraModel(driveOptions: .test, timingOptions: .test, backend: StatusBackend())
        await model.send(.start)
        await model.send(.capture)
        #expect(model.captureStatus == .failed(.savingUnavailable))
        #expect(model.saveQueue.isEmpty)
    }
}
