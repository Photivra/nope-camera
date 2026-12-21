import Foundation
import Testing

@_spi(NopeInternals) @testable import NopeCore

/// A camera whose photos return only when the test lets them, and which says when each
/// exposure starts, as the real camera's "will capture" moment does.
actor PacedBackend: CaptureBackend {
    /// The app's capture preference: RAW where the lens has it, as 1.1.0 captures.
    nonisolated let capturePreference = CapturePreference.bayerRAWWhereAvailable

    nonisolated let events: AsyncStream<CaptureEvent>
    nonisolated let previewSource: (any CameraPreviewSource)? = nil
    private nonisolated let continuation: AsyncStream<CaptureEvent>.Continuation

    /// The requests (1-based) that fail when they return, with `captureFailed`.
    private let failing: Set<Int>
    /// The requests (1-based) that fail with an error of their own when they return.
    private let errors: [Int: CaptureError]
    private var held: [CheckedContinuation<Void, Never>] = []
    private(set) var requests = 0
    private(set) var inFlight = 0
    private(set) var mostInFlight = 0

    init(failing: Set<Int> = [], errors: [Int: CaptureError] = [:]) {
        self.failing = failing
        self.errors = errors
        (events, continuation) = AsyncStream.makeStream(of: CaptureEvent.self)
    }

    /// How many requests wait to return.
    var heldCount: Int { held.count }

    /// Lets the oldest waiting request return.
    func releaseOldest() {
        held.removeFirst().resume()
    }

    nonisolated func finish() {
        continuation.finish()
    }

    func currentPermission() async -> CameraPermission { .authorized }
    func requestPermission() async -> CameraPermission { .authorized }
    func deviceCapabilities() async -> DeviceCapabilities {
        DeviceCapabilities(lenses: [Lens(id: "wide", kind: .wide, bayerRAWFormat: "bgg4")])
    }
    func startSession(_ request: CaptureRequest) async throws(CaptureError) {}
    func stopSession() async {}

    func capturePhoto(_ request: CaptureRequest) async throws(CaptureError) -> CapturedPhoto {
        requests += 1
        let number = requests
        inFlight += 1
        mostInFlight = max(mostInFlight, inFlight)
        continuation.yield(.exposureStarted)
        await withCheckedContinuation { held.append($0) }
        inFlight -= 1
        if let error = errors[number] { throw error }
        if failing.contains(number) { throw .captureFailed }
        let allowlist = request.metadata.allowlist(for: .raw, signed: false)
        return CapturedPhoto(
            data: CleanFiles.dng(for: allowlist), format: request.format, lensID: request.lens.id,
            dimensions: PhotoDimensions(width: 4, height: 3), exposureDuration: 0.01, iso: 64,
            rawImageData: Data(CleanFiles.rawImageData), isProcessedByChoice: false, mayMergeFrames: false)
    }
}

/// Makes a preview of exactly the size asked for (4:3), recording each size, and none at a
/// size it is told fails at.
final class SizingPreviewer: PhotoPreviewing, @unchecked Sendable {
    private let lock = NSLock()
    private var made: [Int] = []
    private let failsAt: Int?

    init(failsAt: Int? = nil) {
        self.failsAt = failsAt
    }

    /// The sizes asked for, in order.
    var sizes: [Int] { lock.withLock { made } }

    func preview(of file: PhotoFile, maximumPixelSize: Int) -> PhotoPreview? {
        lock.withLock { made.append(maximumPixelSize) }
        guard maximumPixelSize != failsAt else { return nil }
        return PhotoPreview(width: maximumPixelSize, height: maximumPixelSize * 3 / 4, data: Data([1]))
    }

    func decode(_ preview: PhotoPreview, maximumPixelSize: Int?) -> PhotoThumbnail? { nil }
}

/// A signer that holds one call until ``open()`` and fails another, counting its calls.
actor CountingSigner: PhotoSigning {
    let heldCall: Int?
    let failingCall: Int?
    private(set) var calls = 0
    private var gate: CheckedContinuation<Void, Never>?
    private var isOpen = false

    init(heldCall: Int? = nil, failingCall: Int? = nil) {
        self.heldCall = heldCall
        self.failingCall = failingCall
    }

    /// Whether the held call waits.
    var isHolding: Bool { gate != nil }

    /// Lets the held call go on.
    func open() {
        isOpen = true
        gate?.resume()
        gate = nil
    }

    func sign(_ file: PhotoFile) async throws -> PhotoFile {
        calls += 1
        let call = calls
        if call == heldCall, !isOpen { await withCheckedContinuation { gate = $0 } }
        if call == failingCall { throw FakeSigner.Failure() }
        return try await FakeSigner().sign(file)
    }
}

/// Waits on the real clock, up to five seconds, until an asynchronous condition holds.
@MainActor
func waitUntilAsync(_ condition: () async -> Bool) async -> Bool {
    for _ in 0..<1000 {
        if await condition() { return true }
        try? await Task.sleep(for: .milliseconds(5))
    }
    return false
}

/// Overlapping requests, the save buffer and signing off the critical path (issue #179; plan
/// 1.1.0, 3.56, parts 1 to 4).
// A time limit, so a wait that never ends fails the test instead of hanging the run.
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct CaptureQueueTests {
    // MARK: - The queue

    @Test func onlyAFastRunOfMoreThanOneFrameOverlaps() {
        #expect(CaptureQueue.mostInFlight == 2)
        #expect(CaptureQueue(limit: 50, minimumInterval: nil, pausesWithCamera: false).overlaps)
        #expect(!CaptureQueue(limit: 50, minimumInterval: .milliseconds(500), pausesWithCamera: false).overlaps, "Slow")
        #expect(!CaptureQueue(limit: 50, minimumInterval: nil, pausesWithCamera: true).overlaps, "astro")
        #expect(!CaptureQueue(limit: 1, minimumInterval: nil, pausesWithCamera: false).overlaps, "one frame")
    }

    @Test func atMostTwoRequestsAreInFlightAndAStopStartsNoMore() {
        var queue = CaptureQueue(limit: 3, minimumInterval: nil, pausesWithCamera: false)
        #expect(queue.inFlight == 0)
        queue.start()
        #expect(queue.mayStartNext)
        queue.start()
        #expect(queue.inFlight == 2)
        #expect(!queue.mayStartNext, "two in flight")
        queue.finish()
        #expect(queue.mayStartNext)
        queue.start()
        #expect(!queue.mayStartNext, "the limit is reached")
        queue.finish()
        queue.finish()
        queue.finish()
        #expect(queue.returned == 3, "never more returned than started")
        var stopped = CaptureQueue(limit: 50, minimumInterval: nil, pausesWithCamera: false)
        stopped.start()
        stopped.stop()
        #expect(stopped.isStopped)
        #expect(!stopped.mayStartNext)
        #expect(!CaptureQueue(limit: 50, minimumInterval: .seconds(1), pausesWithCamera: false).mayStartNext)
    }

    @Test func theBufferIsBoundedByMemory() {
        #expect(SaveBufferPolicy.memoryShare == 1.0 / 16)
        #expect(SaveBufferPolicy.fewestFrames == 1)
        // 8 GB of memory and 50 MB frames: 512 MB for the buffer, 10 frames.
        #expect(SaveBufferPolicy.depth(frameBytes: 50_000_000, physicalMemory: 8_000_000_000, isMemoryLow: false) == 10)
        #expect(SaveBufferPolicy.depth(frameBytes: 50_000_000, physicalMemory: 8_000_000_000, isMemoryLow: true) == 1)
        #expect(SaveBufferPolicy.depth(frameBytes: 50_000_000, physicalMemory: 1, isMemoryLow: false) == 1)
        #expect(SaveBufferPolicy.depth(frameBytes: 0, physicalMemory: 8_000_000_000, isMemoryLow: false) == 1)
    }

    @Test func aFrameHoldsItsFileAndItsReferenceRAWData() {
        func photo(raw: Data?) -> CapturedPhoto {
            CapturedPhoto(
                data: Data(count: 100), format: .bayerRAW(pixelFormat: "bgg4"), lensID: "wide",
                dimensions: PhotoDimensions(width: 4, height: 3), exposureDuration: nil, iso: nil, rawImageData: raw, isProcessedByChoice: false, mayMergeFrames: false)
        }
        #expect(CameraModel.bufferBytes(of: photo(raw: Data(count: 40)), previewLongestSide: nil) == 140)
        #expect(CameraModel.bufferBytes(of: photo(raw: nil), previewLongestSide: nil) == 100)
        // A 4 × 3 preview's pixels, 4 bytes each, while it is made.
        #expect(CameraModel.bufferBytes(of: photo(raw: nil), previewLongestSide: 4) == 148)
    }

    // MARK: - Burst preview sizes

    @Test func aFramesPreviewIsTheScreensLongSideAndTheLastFramesTheFullSize() {
        let full = TestConfiguration.viewer.previewMaximumPixelSize
        #expect(full == 3072)
        #expect(BurstPreviewSize.frame(screenLongSide: 2556, fullSize: full) == 2556)
        #expect(BurstPreviewSize.frame(screenLongSide: 4000, fullSize: full) == 3072, "never more than the full size")
        #expect(BurstPreviewSize.frame(screenLongSide: 0, fullSize: full) == 1)
        #expect(BurstPreviewSize.frame(screenLongSide: nil, fullSize: full) == 3072, "the full size when the screen is unknown")
        // Another app's full size.
        #expect(BurstPreviewSize.frame(screenLongSide: 2556, fullSize: 1024) == 1024)
        #expect(BurstPreviewSize.frame(screenLongSide: nil, fullSize: 1024) == 1024)
        #expect(BurstPreviewSize.bytes(longestSide: 2556) == 2556 * 1917 * 4)
    }

    /// A burst with the screen's size: every frame's preview is screen-size, then the last
    /// frame's is replaced by a full-size one, made from its saved files after the burst.
    @Test func aBurstsFramesGetScreenSizePreviewsAndItsLastFrameAFullSizeOne() async {
        let previewer = SizingPreviewer()
        let model = await Self.previewModel(previewer)
        model.screenPixelSize = 2556
        await model.send(.drive(.startBurst))
        let frames = DriveOptions.test.maximumBurstFrames
        #expect(model.drive.lastBurst?.saved == frames)
        #expect(previewer.sizes == Array(repeating: 2556, count: frames) + [3072])
        let kept = model.sessionPhotos.photos.compactMap(\.preview).map(\.longestSide)
        #expect(kept == Array(repeating: 2556, count: TestConfiguration.viewer.maximumPreviews - 1) + [3072])
    }

    /// Without a screen size every frame gets the full size, and no second preview is made.
    @Test func withoutAScreenSizeEveryFrameGetsTheFullSize() async {
        let previewer = SizingPreviewer()
        let model = await Self.previewModel(previewer)
        await model.send(.drive(.startBurst))
        #expect(previewer.sizes == Array(repeating: 3072, count: DriveOptions.test.maximumBurstFrames))
    }

    /// When the last frame's full-size preview can't be made, its screen-size one stays.
    @Test func aLastFrameWhoseFullSizePreviewFailsKeepsItsScreenSizeOne() async {
        let previewer = SizingPreviewer(failsAt: 3072)
        let model = await Self.previewModel(previewer)
        model.screenPixelSize = 2556
        await model.send(.drive(.startBurst))
        #expect(previewer.sizes.last == 3072)
        #expect(model.sessionPhotos.newest?.preview?.longestSide == 2556)
    }

    /// A save pipeline that makes no previews: none for the frames, none for the last.
    @Test func aBurstWithPreviewsOffMakesNone() async {
        let previewer = SizingPreviewer()
        let saver = PhotoSaver(
            developer: FakeDeveloper(), signer: nil, reader: BytesReader(), library: FakeLibrary(), appVersion: "0.2.0", softwareName: TestBrand.softwareName,
            previewer: previewer, makesPreviews: false, metadataPolicy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview, viewer: TestConfiguration.viewer)
        let model = CameraModel(driveOptions: .test, timingOptions: .test, backend: ScriptedBackend(capabilities: CameraModelTests.oneLens), saver: saver, sleep: { _ in })
        await model.send(.start)
        await model.send(.drive(.setMode(.burst)))
        model.screenPixelSize = 2556
        await model.send(.drive(.startBurst))
        #expect(model.drive.lastBurst?.saved == DriveOptions.test.maximumBurstFrames)
        #expect(previewer.sizes.isEmpty)
    }

    /// The saver's preview of saved files: none without files.
    @Test func noFilesMakeNoPreview() {
        let saver = SessionPhotosTests.saver()
        #expect(saver.preview(of: [], maximumPixelSize: 3072) == nil)
        #expect(saver.preview(of: [PhotoFile(format: .heif, data: Data([1]))], maximumPixelSize: 3072) != nil)
    }

    /// Another app's full preview size (decision 211, item A16): a single photo's preview and
    /// every burst frame's are at most that size, and with frames already at the full size no
    /// second preview is made.
    @Test func anotherAppsFullSizeIsThePreviewsSize() async throws {
        let single = SizingPreviewer()
        let saver = PhotoSaver(
            developer: FakeDeveloper(), signer: nil, reader: BytesReader(), library: FakeLibrary(), appVersion: "0.2.0",
            softwareName: TestBrand.softwareName, previewer: single, metadataPolicy: .documented,
            metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview,
            viewer: TestConfiguration.secondViewer)
        _ = try await saver.saveWithPreview(PhotoSaverTests.rawPhoto(), settings: SaveSettings.rawPlusHEIFSigned)
        #expect(single.sizes == [1024])
        let previewer = SizingPreviewer()
        let model = await Self.previewModel(previewer, viewer: TestConfiguration.secondViewer)
        model.screenPixelSize = 2556
        await model.send(.drive(.startBurst))
        let frames = DriveOptions.test.maximumBurstFrames
        #expect(model.drive.lastBurst?.saved == frames)
        #expect(previewer.sizes == Array(repeating: 1024, count: frames))
        #expect(model.sessionPhotos.photos.count == 3)
        #expect(model.sessionPhotos.photos.compactMap(\.preview).count == 2)
    }

    /// A model in Burst whose saves make previews with the previewer.
    static func previewModel(_ previewer: SizingPreviewer, viewer: ViewerLimits = TestConfiguration.viewer) async -> CameraModel {
        let saver = PhotoSaver(
            developer: FakeDeveloper(), signer: nil, reader: BytesReader(), library: FakeLibrary(), appVersion: "0.2.0", softwareName: TestBrand.softwareName,
            previewer: previewer, metadataPolicy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview, viewer: viewer)
        let model = CameraModel(driveOptions: .test, timingOptions: .test, backend: ScriptedBackend(capabilities: CameraModelTests.oneLens), saver: saver, sleep: { _ in })
        await model.send(.start)
        await model.send(.drive(.setMode(.burst)))
        return model
    }

    // MARK: - Overlapping requests

    static func saver(_ library: any PhotoLibrary) -> PhotoSaver {
        PhotoSaver(developer: FakeDeveloper(), signer: nil, reader: BytesReader(), library: library, appVersion: "0.2.0", softwareName: TestBrand.softwareName, metadataPolicy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview, viewer: TestConfiguration.viewer)
    }

    func burstModel(_ backend: any CaptureBackend, saver: PhotoSaver? = CameraModelTests.saver()) async -> CameraModel {
        let clock = ManualClock()
        let model = CameraModel(driveOptions: .test, timingOptions: .test, backend: backend, saver: saver, sleep: { clock.sleep($0) }, now: { clock.now() })
        await model.send(.start)
        await model.send(.drive(.setMode(.burst)))
        return model
    }

    @Test func atFastTheNextRequestStartsOnceTheExposureHasBegun() async {
        let backend = PacedBackend()
        let model = await burstModel(backend)
        let events = Task { await model.observeEvents() }
        let burst = Task { await model.send(.drive(.startBurst)) }
        #expect(await waitUntilAsync { await backend.heldCount == 2 }, "the second request is in flight beside the first")
        #expect(model.drive.burstProgress?.taken == 0, "neither photo has returned")
        await backend.releaseOldest()
        #expect(await waitUntilAsync {
            let requests = await backend.requests
            let held = await backend.heldCount
            return requests == 3 && held == 2
        })
        await model.send(.drive(.stopBurst))
        // A stop starts no new request; the two in flight are finished and saved.
        await backend.releaseOldest()
        #expect(await waitUntilAsync { await backend.heldCount == 1 })
        await backend.releaseOldest()
        await burst.value
        #expect(await backend.requests == 3)
        #expect(await backend.mostInFlight == 2)
        #expect(model.drive.lastBurst.outcome == BurstOutcome(end: .stopped, saved: 3))
        #expect(model.lastPressPhotos.count == 3)
        backend.finish()
        await events.value
    }

    @Test func aSlowBurstKeepsOneRequestInFlight() async {
        let backend = PacedBackend()
        let model = await burstModel(backend)
        let events = Task { await model.observeEvents() }
        await model.send(.drive(.setBurstSpeed(.slow)))
        let burst = Task { await model.send(.drive(.startBurst)) }
        #expect(await waitUntilAsync { await backend.heldCount == 1 })
        for _ in 0..<20 { await Task.yield() }
        #expect(await backend.requests == 1)
        await backend.releaseOldest()
        #expect(await waitUntilAsync { await backend.requests == 2 })
        await model.send(.drive(.stopBurst))
        await backend.releaseOldest()
        await burst.value
        #expect(await backend.mostInFlight == 1)
        #expect(model.drive.lastBurst.outcome == BurstOutcome(end: .stopped, saved: 2))
        backend.finish()
        await events.value
    }

    @Test func aFrameThatFailsEndsTheRunAndTheFrameInFlightIsStillSaved() async {
        let backend = PacedBackend(failing: [2])
        let library = FakeLibrary()
        let model = await burstModel(backend, saver: Self.saver(library))
        let events = Task { await model.observeEvents() }
        let burst = Task { await model.send(.drive(.startBurst)) }
        #expect(await waitUntilAsync { await backend.heldCount == 2 })
        await backend.releaseOldest()
        #expect(await waitUntilAsync {
            let requests = await backend.requests
            let held = await backend.heldCount
            return requests == 3 && held == 2
        })
        await backend.releaseOldest()
        #expect(await waitUntilAsync { await backend.heldCount == 1 })
        for _ in 0..<20 { await Task.yield() }
        #expect(await backend.requests == 3, "no request starts after the failure")
        await backend.releaseOldest()
        await burst.value
        #expect(model.captureStatus == .failed(.captureFailed))
        #expect(model.drive.lastBurst.outcome == BurstOutcome(end: .failed, saved: 2))
        #expect(await library.added.count == 2)
        backend.finish()
        await events.value
    }

    /// A tap on the shutter in Burst still takes one photo: a held burst starts no second request
    /// until its first photo has returned, so a release before then leaves one photo.
    @Test func aHeldBurstOverlapsOnlyAfterItsFirstPhoto() async {
        let backend = PacedBackend()
        let model = await burstModel(backend)
        let events = Task { await model.observeEvents() }
        let tap = model.shutter(.pressed, from: .onScreen)
        #expect(await waitUntilAsync { await backend.heldCount == 1 })
        for _ in 0..<20 { await Task.yield() }
        #expect(await backend.requests == 1, "no second request before the first photo, though still held")
        model.shutter(.released, from: .onScreen)
        await backend.releaseOldest()
        await tap?.value
        #expect(await backend.requests == 1)
        #expect(model.drive.lastBurst.outcome == BurstOutcome(end: .stopped, saved: 1))
        // Held on: after the first photo, two requests are in flight.
        let hold = model.shutter(.pressed, from: .onScreen)
        #expect(await waitUntilAsync { await backend.heldCount == 1 })
        await backend.releaseOldest()
        #expect(await waitUntilAsync { await backend.heldCount == 2 })
        model.shutter(.released, from: .onScreen)
        await backend.releaseOldest()
        #expect(await waitUntilAsync { await backend.heldCount == 1 })
        await backend.releaseOldest()
        await hold?.value
        #expect(model.drive.lastBurst.outcome == BurstOutcome(end: .stopped, saved: 3))
        backend.finish()
        await events.value
    }

    // MARK: - The save buffer

    @Test func framesAreTakenWhileAnEarlierFrameSavesAndSavesRunOneAtATime() async {
        let backend = ScriptedBackend(capabilities: CameraModelTests.oneLens)
        let library = GatedLibrary(gatedAdd: 1)
        let model = await burstModel(backend, saver: Self.saver(library))
        let burst = Task { await model.send(.drive(.startBurst)) }
        #expect(await waitUntilAsync { await library.isHolding })
        #expect(await waitUntilAsync { await backend.captureRequests.count >= 10 }, "the burst goes on while frame 1 saves")
        #expect(await library.adds == 1, "the next save waits for the one before it")
        #expect(model.drive.burstProgress?.saved == 0)
        await library.release()
        await burst.value
        #expect(model.drive.lastBurst.outcome == BurstOutcome(end: .limitReached, saved: DriveOptions.test.maximumBurstFrames))
        #expect(await library.adds == DriveOptions.test.maximumBurstFrames)
    }

    @Test func aFullBufferWaitsForTheOldestSaveAndDropsNothing() async {
        let backend = ScriptedBackend(capabilities: CameraModelTests.oneLens)
        let library = GatedLibrary(gatedAdd: 1)
        let model = await burstModel(backend, saver: Self.saver(library))
        // So little memory that one frame fills the buffer.
        model.physicalMemory = 1
        let burst = Task { await model.send(.drive(.startBurst)) }
        #expect(await waitUntilAsync { await library.isHolding })
        for _ in 0..<5 { try? await Task.sleep(for: .milliseconds(10)) }
        // Frame 1 saving, frame 2 waiting in the buffer, frame 3's request in flight at most.
        #expect(await backend.captureRequests.count <= 3)
        await library.release()
        await burst.value
        #expect(model.drive.lastBurst.outcome == BurstOutcome(end: .limitReached, saved: DriveOptions.test.maximumBurstFrames))
    }

    /// The Lock Screen camera keeps one frame waiting, whatever the device's memory.
    @Test func theLockScreenCameraKeepsOneFrameWaiting() async {
        let backend = ScriptedBackend(capabilities: CameraModelTests.oneLens)
        let library = GatedLibrary(gatedAdd: 1)
        let model = await burstModel(backend, saver: Self.saver(library))
        model.keepsOneBurstFrameWaiting = true
        let burst = Task { await model.send(.drive(.startBurst)) }
        #expect(await waitUntilAsync { await library.isHolding })
        for _ in 0..<5 { try? await Task.sleep(for: .milliseconds(10)) }
        // Frame 1 saving, frame 2 waiting in the buffer, frame 3's request in flight at most.
        #expect(await backend.captureRequests.count <= 3)
        await library.release()
        await burst.value
        #expect(model.drive.lastBurst.outcome == BurstOutcome(end: .limitReached, saved: DriveOptions.test.maximumBurstFrames))
    }

    @Test func storageCountsTheFramesNotYetSaved() async {
        let backend = ScriptedBackend(capabilities: CameraModelTests.oneLens)
        let library = GatedLibrary(gatedAdd: 1)
        let reader = FakeStatusReader(bytes: 0)
        let clock = ManualClock()
        let model = CameraModel(
            driveOptions: .test, timingOptions: .test, backend: backend, saver: Self.saver(library), sleep: { clock.sleep($0) },
            now: { clock.now() }, deviceStatusReader: reader)
        await model.send(.start)
        await model.send(.drive(.setMode(.burst)))
        let perPhoto = PhotoSizeEstimate.bytes(for: CameraModelTests.wideRAW, settings: model.saveSettings)
        // Room for three photos, and the free space doesn't shrink while nothing is saved.
        reader.bytes = perPhoto * 3
        let burst = Task { await model.send(.drive(.startBurst)) }
        #expect(await waitUntilAsync { await library.isHolding })
        #expect(await waitUntilAsync { await backend.captureRequests.count == 3 })
        for _ in 0..<20 { await Task.yield() }
        #expect(await backend.captureRequests.count == 3, "a fourth frame wouldn't fit beside the three not yet saved")
        await library.release()
        await burst.value
        #expect(model.drive.lastBurst.outcome == BurstOutcome(end: .storageFull, saved: 3))
    }

    @Test func aFailedSaveStopsTheRunAndEveryFrameTakenIsStillSaved() async {
        let backend = ScriptedBackend(capabilities: CameraModelTests.oneLens)
        let library = FailingLibrary(failingAdd: 2)
        let saver = PhotoSaver(developer: FakeDeveloper(), signer: nil, reader: BytesReader(), library: library, appVersion: "0.2.0", softwareName: TestBrand.softwareName, metadataPolicy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview, viewer: TestConfiguration.viewer)
        let model = await burstModel(backend, saver: saver)
        await model.send(.drive(.startBurst))
        let taken = await backend.captureRequests.count
        #expect(model.captureStatus == .failed(.saveFailed))
        #expect(model.drive.lastBurst?.saved == taken - 1)
        #expect(await library.adds == taken)
    }

    // MARK: - Signing

    /// Each frame is signed in its own save, after the one before it; none counts as saved
    /// before its signature is written; a failed signature is only that frame's result.
    @Test func eachFrameIsSignedInItsOwnSave() async {
        let signer = CountingSigner(heldCall: 1, failingCall: 2)
        let library = FakeLibrary()
        let saver = PhotoSaver(developer: FakeDeveloper(), signer: signer, reader: BytesReader(), library: library, appVersion: "0.2.0", softwareName: TestBrand.softwareName, metadataPolicy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview, viewer: TestConfiguration.viewer)
        var settings = SaveSettings.rawPlusHEIFSigned
        settings.setFormat(.heif, isSelected: false)
        let model = CameraModel(driveOptions: .test, timingOptions: .test, backend: ScriptedBackend(capabilities: CameraModelTests.oneLens), saver: saver)
        var run = FrameRun(
            saver: saver, settings: settings, lens: CameraModelTests.wideRAW,
            previewPixelSize: TestConfiguration.viewer.previewMaximumPixelSize)
        #expect(!run.keepsNewestFiles)
        for _ in 0..<3 {
            run.save(PhotoSaverTests.rawPhoto(), captureDuration: .milliseconds(10), takenAt: Date(), model: model)
        }
        #expect(await waitUntilAsync { await signer.isHolding })
        for _ in 0..<20 { await Task.yield() }
        #expect(run.waiting.allSatisfy { !$0.ended.value }, "no frame is saved before its signature is written")
        #expect(await signer.calls == 1, "the next frame's signing waits for the one before it")
        #expect(await library.added.isEmpty)
        await signer.open()
        var signatures: [SignatureStatus] = []
        for frame in run.waiting {
            if case .success(let result) = await frame.save.value { signatures.append(result.saved.signature) }
            #expect(frame.ended.value)
        }
        #expect(signatures == [.signed, .unsigned(.failed), .signed])
        #expect(await library.added.count == 3)
    }

    // MARK: - The files

    /// The RAW files a run saves, with a scripted camera that returns the same clean DNG for
    /// every request (`SimulatedCaptureBackend`'s placeholder isn't a DNG the read-back accepts).
    ///
    /// - Parameters:
    ///   - burst: Whether to take a burst, at this speed; `nil` for a single photo.
    ///   - inForeground: Whether the app is in the foreground.
    func savedRAWFiles(burst: BurstSpeed?, inForeground: Bool = true) async -> [PhotoFile] {
        let library = FakeLibrary()
        let clock = ManualClock()
        let model = CameraModel(
            driveOptions: .test, timingOptions: .test, backend: ScriptedBackend(capabilities: CameraModelTests.oneLens),
            saver: PhotoSaver(
                developer: FakeDeveloper(), signer: nil, reader: BytesReader(), library: library, appVersion: "0.2.0", softwareName: TestBrand.softwareName,
                previewer: RecordingPreviewer(), metadataPolicy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview, viewer: TestConfiguration.viewer),
            sleep: { clock.sleep($0) }, now: { clock.now() })
        model.wallClock = { SessionPhotosTests.noon }
        await model.send(.start)
        await model.send(.setInForeground(inForeground))
        if let burst {
            await model.send(.drive(.setMode(.burst)))
            await model.send(.drive(.setBurstSpeed(burst)))
            await model.send(.drive(.startBurst))
        } else {
            await model.send(.capture)
        }
        return await library.added.flatMap { $0 }.map(\.primary).filter { $0.format == .raw }
    }

    /// Overlap, the deeper buffer, signing in each frame's own save and no preview in the
    /// background leave every frame's RAW file the same as a single photo's: the same bytes, so the
    /// same RAW data and tags (plan 1.1.0, 3.56, "Each must leave the files unchanged").
    @Test func everyFrameKeepsItsRAWBytesAndTags() async throws {
        let single = try #require(await savedRAWFiles(burst: nil).first)
        for (speed, inForeground) in [(BurstSpeed.fast, true), (.slow, true), (.fast, false)] {
            let frames = await savedRAWFiles(burst: speed, inForeground: inForeground)
            #expect(frames.count == DriveOptions.test.maximumBurstFrames)
            #expect(frames.allSatisfy { $0 == single }, "\(speed), in the foreground: \(inForeground)")
        }
    }

    /// Where the camera turns zero shutter lag and responsive capture on, the live readout's
    /// "Processing Off" line doesn't list them: it lists what the output reports off.
    @Test func processingOffLeavesOutZeroShutterLagAndResponsiveCaptureWhereOn() {
        var stats = SimulatedCaptureBackend.placeholderStats
        stats.processingOn = [.zeroShutterLag, .responsiveCapture]
        #expect(!stats.processingOff.contains(.zeroShutterLag))
        #expect(!stats.processingOff.contains(.responsiveCapture))
        #expect(stats.processingOff.contains(.appleProRAW))
    }

    // MARK: - Previews

    /// A frame that waits in the buffer while the app leaves the foreground gets no preview: the
    /// save decides when it starts, not when the photo returned.
    @Test func aFrameWhoseSaveStartsInTheBackgroundGetsNoPreview() async {
        let previewer = SizingPreviewer()
        let library = GatedLibrary(gatedAdd: 1)
        let backend = ScriptedBackend(capabilities: CameraModelTests.oneLens)
        let saver = PhotoSaver(
            developer: FakeDeveloper(), signer: nil, reader: BytesReader(), library: library, appVersion: "0.2.0", softwareName: TestBrand.softwareName,
            previewer: previewer, metadataPolicy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview, viewer: TestConfiguration.viewer)
        let model = await burstModel(backend, saver: saver)
        let burst = Task { await model.send(.drive(.startBurst)) }
        #expect(await waitUntilAsync { await library.isHolding })
        #expect(await waitUntilAsync { await backend.captureRequests.count >= 3 }, "frames wait behind frame 1's save")
        await model.send(.setInForeground(false))
        await library.release()
        await burst.value
        #expect(model.drive.lastBurst?.saved == DriveOptions.test.maximumBurstFrames)
        #expect(previewer.sizes.count == 1, "only frame 1, whose save started in the foreground")
        #expect(model.sessionPhotos.photos.allSatisfy { $0.preview == nil && $0.previewWasReleased })
    }

    @Test func aBurstInTheBackgroundMakesNoPreviews() async {
        let previewer = RecordingPreviewer()
        let model = CameraModel(
            driveOptions: .test, timingOptions: .test, backend: ScriptedBackend(capabilities: CameraModelTests.oneLens),
            saver: SessionPhotosTests.saver(previewer: previewer), sleep: { _ in })
        await model.send(.start)
        await model.send(.drive(.setMode(.burst)))
        await model.send(.setInForeground(false))
        model.screenPixelSize = 2556
        await model.send(.drive(.startBurst))
        #expect(model.drive.lastBurst?.saved == DriveOptions.test.maximumBurstFrames)
        #expect(previewer.requested.isEmpty, "no frame's preview and no last full-size one")
        #expect(model.sessionPhotos.photos.allSatisfy { $0.preview == nil && $0.previewWasReleased })
    }
}
