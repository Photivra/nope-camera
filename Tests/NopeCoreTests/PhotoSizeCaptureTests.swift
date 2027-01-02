import Foundation
import Testing

@testable import NopeCore

/// A manual and comparison backend that takes a photo only when its request configures the
/// camera as the last start did, as `AVFoundationCaptureBackend` does: it compares
/// `CapturePolicy.sessionConfiguration(for:options:)` of the two requests (lens, format and resolved
/// photo size) and throws ``CaptureError/notRunning`` when they differ. Everything else is
/// ``ScriptedManualBackend``'s.
actor SessionCheckingBackend: ManualCaptureBackend, ComparisonCaptureBackend {
    /// The app's capture preference: RAW where the lens has it, as 1.1.0 captures.
    nonisolated let capturePreference = CapturePreference.bayerRAWWhereAvailable

    nonisolated let inner: ScriptedManualBackend
    nonisolated var events: AsyncStream<CaptureEvent> { inner.events }
    nonisolated var exposureReadings: AsyncStream<ExposureReading> { inner.exposureReadings }
    nonisolated var previewSource: (any CameraPreviewSource)? { inner.previewSource }

    /// Each start's request.
    private(set) var startRequests: [CaptureRequest] = []
    /// The request the camera runs with: the last start's, `nil` once stopped, as the real
    /// backend's `activeConfiguration`.
    private var active: CaptureRequest?
    /// The errors the next photos throw after the check passes, in order; `nil` takes the photo.
    private var captureErrors: [CaptureError?]
    /// Each photo, bracket or comparison request, labeled "photo", "bracket" or "comparison".
    private(set) var requests: [(kind: String, request: CaptureRequest)] = []

    init(lenses: [Lens], captureErrors: [CaptureError?] = []) {
        inner = ScriptedManualBackend(lenses: lenses)
        self.captureErrors = captureErrors
    }

    /// The size the camera is configured with for a request, as
    /// `CapturePolicy.sessionConfiguration(for:options:)` resolves it: the request's size when the lens
    /// reports it, otherwise the lens's default.
    static func configuredSize(_ request: CaptureRequest) -> PhotoDimensions? {
        // A format the app added has its own sizes, and its own capture code configures them.
        if request.format.addedFormat != nil { return request.photoSize }
        return request.photoSize.flatMap { request.lens.photoDimensions.contains($0) ? $0 : nil } ?? request.lens.defaultPhotoSize
    }

    /// Throws ``CaptureError/notRunning`` unless `request` configures the camera as the last start.
    private func check(_ request: CaptureRequest) throws(CaptureError) {
        guard let start = active, start.lens.id == request.lens.id, start.format == request.format,
            Self.configuredSize(start) == Self.configuredSize(request)
        else { throw .notRunning }
    }

    func currentPermission() async -> CameraPermission { .authorized }
    func requestPermission() async -> CameraPermission { .authorized }
    func deviceCapabilities() async -> DeviceCapabilities { await inner.deviceCapabilities() }
    func startSession(_ request: CaptureRequest) async throws(CaptureError) {
        startRequests.append(request)
        try await inner.startSession(request)
        active = request
    }
    func stopSession() async { active = nil }
    func applyControls(_ controls: DeviceControls) async throws(CaptureError) { try await inner.applyControls(controls) }
    func setExposureReadingsEnabled(_ enabled: Bool) async { await inner.setExposureReadingsEnabled(enabled) }
    func setFocus(lensPosition: Double) async throws(CaptureError) -> Double { lensPosition }

    func capturePhoto(_ request: CaptureRequest) async throws(CaptureError) -> CapturedPhoto {
        requests.append(("photo", request))
        try check(request)
        let error = captureErrors.isEmpty ? nil : captureErrors.removeFirst()
        if let error { throw error }
        return try await inner.capturePhoto(request)
    }

    func captureBracket(_ request: CaptureRequest, frames: [BracketFrame]) async throws(CaptureError)
        -> [CapturedPhoto]
    {
        requests.append(("bracket", request))
        try check(request)
        return try await inner.captureBracket(request, frames: frames)
    }

    func captureComparison(_ request: CaptureRequest) async throws(CaptureError) -> PhoneProcessedPhoto {
        requests.append(("comparison", request))
        try check(request)
        return PhoneProcessedPhoto(
            data: Data("phone".utf8), format: .heif, dimensions: PhotoDimensions(width: 4, height: 3),
            metadata: MetadataInventory())
    }

    /// The photo sizes of the recorded requests of one kind.
    func sizes(_ kind: String) -> [PhotoDimensions?] {
        requests.filter { $0.kind == kind }.map(\.request.photoSize)
    }
}

/// A photo is taken at a chosen photo size (issue #57). Every capture path builds its request with
/// the size the camera was started with (`CameraModel.captureRequest(for:metadata:flashMode:)`).
/// Before, only the start carried the size, so with a size other than the lens's default every
/// photo failed with "The camera is paused." while the viewfinder ran; the iPad's front cameras
/// offer such sizes (7 MP and 12 MP).
@MainActor
struct PhotoSizeCaptureTests {
    static let small = CaptureSettingValueTests.small
    static let large = CaptureSettingValueTests.large

    /// A front lens without Bayer RAW, so it offers photo sizes, with the manual controls an
    /// exposure bracket and a focus bracket need.
    static let front = Lens(
        id: "front", kind: .front, bayerRAWFormat: nil, isoRange: 25...3200, exposureDurationRange: 0.0001...1,
        aperture: .fixed(2.2), maxBracketedPhotoCount: 5, photoDimensions: [small, large],
        manualControls: ManualFixtures.full)

    /// A started camera on ``front`` at its large, non-default size, with a reading for brackets.
    func makeModel(lenses: [Lens] = [front], captureErrors: [CaptureError?] = []) async -> (
        CameraModel, SessionCheckingBackend
    ) {
        let backend = SessionCheckingBackend(lenses: lenses, captureErrors: captureErrors)
        let model = CameraModel(driveOptions: .test, timingOptions: .test, backend: backend, saver: CameraModelTests.saver(), sleep: { _ in })
        model.pauseAfterErrorSleep = {}
        await model.send(.setPhotoSizes([Self.front.id: Self.large]))
        await model.send(.start)
        await model.manual.record(ManualFixtures.reading)
        return (model, backend)
    }

    /// Checks that the camera started at the large size and that every request of `kind` asked
    /// for it.
    func expectLargeSize(_ backend: SessionCheckingBackend, _ kind: String, count: Int? = nil) async {
        #expect(await backend.startRequests.last?.photoSize == Self.large)
        let sizes = await backend.sizes(kind)
        #expect(!sizes.isEmpty)
        if let count { #expect(sizes.count == count) }
        #expect(sizes.allSatisfy { $0 == Self.large })
    }

    /// Waits for the interval series to end (the model's sleeps end at once), then checks that
    /// it took every photo, each at the large size. A series takes at least two photos
    /// (`IntervalSettings.countRange`).
    func expectSeriesTakenAtTheLargeSize(_ model: CameraModel, _ backend: SessionCheckingBackend) async {
        await waitUntil { model.manual.intervalProgress == nil }
        #expect(model.manual.intervalProgress == nil)
        await expectLargeSize(backend, "photo", count: model.manual.interval.count)
        #expect(await backend.inner.captureCount == model.manual.interval.count)
    }

    @Test func theLensOffersALargeSizeThatIsNotItsDefault() {
        #expect(Self.front.photoSizeChoices == [Self.small, Self.large])
        #expect(Self.front.defaultPhotoSize == Self.small)
    }

    @Test func theFakeRefusesARequestWithoutTheSessionsSize() async {
        let backend = SessionCheckingBackend(lenses: [Self.front])
        await #expect(throws: CaptureError.notRunning) { try await backend.capturePhoto(CaptureRequest(lens: Self.front, preference: .bayerRAWWhereAvailable)) }
        try? await backend.startSession(CaptureRequest(lens: Self.front, photoSize: Self.large, preference: .bayerRAWWhereAvailable))
        await #expect(throws: CaptureError.notRunning) { try await backend.capturePhoto(CaptureRequest(lens: Self.front, preference: .bayerRAWWhereAvailable)) }
        await #expect(throws: CaptureError.notRunning) {
            try await backend.captureBracket(CaptureRequest(lens: Self.front, preference: .bayerRAWWhereAvailable), frames: [BracketFrame(iso: 100, exposureDuration: 0.01)])
        }
        await #expect(throws: CaptureError.notRunning) {
            try await backend.captureComparison(CaptureRequest(lens: Self.front, preference: .bayerRAWWhereAvailable))
        }
        let other = Lens(id: "other", kind: .wide, bayerRAWFormat: nil, photoDimensions: [Self.small, Self.large])
        await #expect(throws: CaptureError.notRunning) {
            try await backend.capturePhoto(CaptureRequest(lens: other, photoSize: Self.large, preference: .bayerRAWWhereAvailable))
        }
        await #expect(throws: CaptureError.notRunning) {
            try await backend.capturePhoto(CaptureRequest(lens: Self.front, format: .processedFallback(.jpeg)))
        }
        _ = try? await backend.capturePhoto(CaptureRequest(lens: Self.front, photoSize: Self.large, preference: .bayerRAWWhereAvailable))
        #expect(await backend.inner.captureCount == 1)
        await backend.stopSession()
        await #expect(throws: CaptureError.notRunning) {
            try await backend.capturePhoto(CaptureRequest(lens: Self.front, photoSize: Self.large, preference: .bayerRAWWhereAvailable))
        }
        #expect(await backend.inner.captureCount == 1)
    }

    @Test func theDefaultSizeIsStillTaken() async {
        let backend = SessionCheckingBackend(lenses: [Self.front])
        let model = CameraModel(driveOptions: .test, timingOptions: .test, backend: backend, saver: CameraModelTests.saver(), sleep: { _ in })
        await model.send(.start)
        await model.send(.capture)
        guard case .saved = model.captureStatus else {
            Issue.record("expected a saved photo, got \(model.captureStatus)")
            return
        }
        #expect(await backend.sizes("photo") == [Self.small])
    }

    @Test func aSinglePhotoIsTakenAtTheChosenSize() async {
        let (model, backend) = await makeModel()
        await model.send(.capture)
        guard case .saved = model.captureStatus else {
            Issue.record("expected a saved photo, got \(model.captureStatus)")
            return
        }
        await expectLargeSize(backend, "photo", count: 1)
    }

    @Test func aBlankPhotoIsTakenAgainAtTheChosenSize() async {
        let (model, backend) = await makeModel(captureErrors: [.blankPicture])
        await model.send(.capture)
        guard case .saved = model.captureStatus else {
            Issue.record("expected a saved photo, got \(model.captureStatus)")
            return
        }
        // The camera was stopped and started again at the chosen size, and the photo retaken.
        #expect(await backend.startRequests.map(\.photoSize) == [Self.large, Self.large])
        await expectLargeSize(backend, "photo", count: 2)
        #expect(await backend.inner.captureCount == 1)
    }

    @Test func aSizeChosenWhileTheCameraRunsIsUsedForTheNextPhoto() async {
        let (model, backend) = await makeModel()
        await model.send(.setPhotoSizes([:]))
        #expect(await backend.startRequests.map(\.photoSize) == [Self.large, Self.small])
        await model.send(.capture)
        guard case .saved = model.captureStatus else {
            Issue.record("expected a saved photo, got \(model.captureStatus)")
            return
        }
        #expect(await backend.sizes("photo") == [Self.small])
    }

    @Test func eachLensTakesItsOwnChosenSize() async {
        let other = Lens(id: "front-ultra-wide", kind: .front, bayerRAWFormat: nil, photoDimensions: [Self.small, Self.large])
        let (model, backend) = await makeModel(lenses: [Self.front, other])
        await model.send(.capture)
        await model.send(.selectLens(other.id))
        await model.send(.capture)
        guard case .saved = model.captureStatus else {
            Issue.record("expected a saved photo, got \(model.captureStatus)")
            return
        }
        #expect(await backend.requests.map(\.request.lens.id) == [Self.front.id, other.id])
        #expect(await backend.sizes("photo") == [Self.large, Self.small])
        #expect(await backend.inner.captureCount == 2)
    }

    @Test func aHeldBurstIsTakenAtTheChosenSize() async {
        let (model, backend) = await makeModel()
        await model.send(.drive(.setMode(.burst)))
        let release = Task { @MainActor in
            await waitUntil { (model.drive.burstProgress?.taken ?? 0) >= 3 }
            await model.send(.drive(.hardwareButton(.released)))
        }
        await model.send(.drive(.hardwareButton(.pressed)))
        await release.value
        guard case .savedBurst(let photos) = model.captureStatus else {
            Issue.record("expected a saved burst, got \(model.captureStatus)")
            return
        }
        #expect(photos.count >= 3)
        await expectLargeSize(backend, "photo", count: await backend.inner.captureCount)
    }

    @Test func aBurstIsTakenAtTheChosenSize() async {
        let (model, backend) = await makeModel()
        await model.send(.drive(.setMode(.burst)))
        await model.send(.capture)
        await waitUntil { if case .savedBurst = model.captureStatus { true } else { false } }
        guard case .savedBurst(let photos) = model.captureStatus else {
            Issue.record("expected a saved burst, got \(model.captureStatus)")
            return
        }
        #expect(!photos.isEmpty)
        await expectLargeSize(backend, "photo", count: photos.count)
    }

    @Test func theSelfTimerTakesItsPhotoAtTheChosenSize() async {
        let (model, backend) = await makeModel()
        await model.send(.drive(.setMode(.timer(.threeSeconds))))
        await model.send(.capture)
        await waitUntil { if case .saved = model.captureStatus { true } else { false } }
        guard case .saved = model.captureStatus else {
            Issue.record("expected a saved photo, got \(model.captureStatus)")
            return
        }
        await expectLargeSize(backend, "photo", count: 1)
    }

    @Test func anIntervalSeriesIsTakenAtTheChosenSize() async {
        let (model, backend) = await makeModel()
        await model.send(.manual(.setInterval(IntervalSettings(interval: 1, count: 1))))
        await model.send(.manual(.startInterval))
        await expectSeriesTakenAtTheLargeSize(model, backend)
    }

    @Test func anExposureBracketIsTakenAtTheChosenSize() async {
        let (model, backend) = await makeModel()
        await model.send(.manual(.setBracket(.standard)))
        await model.send(.capture)
        guard case .savedBracket(let photos) = model.captureStatus else {
            Issue.record("expected a saved bracket, got \(model.captureStatus)")
            return
        }
        #expect(photos.count == 3)
        await expectLargeSize(backend, "bracket", count: 1)
    }

    @Test func aFocusBracketIsTakenAtTheChosenSize() async {
        let (model, backend) = await makeModel()
        await model.send(.bracket(.setFocus(FocusBracketSettings(nearest: 0.2, farthest: 0.6, frameCount: 3))))
        await model.send(.bracket(.setFocusStartDelay(nil)))
        await model.send(.bracket(.setType(.focus)))
        await model.send(.bracket(.setOn(true)))
        await model.send(.capture)
        guard case .savedBracket(let photos) = model.captureStatus else {
            Issue.record("expected a saved focus bracket, got \(model.captureStatus)")
            return
        }
        #expect(photos.count == 3)
        await expectLargeSize(backend, "photo", count: 3)
    }

    @Test func theComparisonShotIsTakenAtTheChosenSize() async {
        let (model, backend) = await makeModel()
        model.comparison.renderer = RecordingRenderer()
        await model.send(.comparison(.setOn(true)))
        await model.send(.capture)
        await expectLargeSize(backend, "photo", count: 1)
        await expectLargeSize(backend, "comparison", count: 1)
    }

    @Test func theShortcutsPhotoIsTakenAtTheChosenSize() async {
        let (model, backend) = await makeModel()
        let outcome = await ShortcutTests().run(.takePhoto(PhotoShortcut()), on: model)
        #expect(outcome == .saved(isSigned: false))
        await expectLargeSize(backend, "photo", count: 1)
    }

    @Test func theShortcutsDelayedPhotoIsTakenAtTheChosenSize() async {
        let (model, backend) = await makeModel()
        let outcome = await ShortcutTests().run(.takePhoto(PhotoShortcut(delaySeconds: 2)), on: model)
        #expect(outcome == .saved(isSigned: false))
        await expectLargeSize(backend, "photo", count: 1)
    }

    @Test func theShortcutsExposureBracketIsTakenAtTheChosenSize() async {
        let (model, backend) = await makeModel()
        let outcome = await ShortcutTests().run(.takeBracket(BracketShortcut(frameCount: 3, step: 1)), on: model)
        #expect(outcome == .savedSeveral(count: 3, allSigned: false))
        await expectLargeSize(backend, "bracket", count: 1)
    }

    @Test func theShortcutsFocusBracketIsTakenAtTheChosenSize() async {
        let (model, backend) = await makeModel()
        let request = BracketShortcut(type: .focus, focusFrameCount: 3, frameCount: 3, step: 1)
        let outcome = await ShortcutTests().run(.takeBracket(request), on: model)
        #expect(outcome == .savedSeveral(count: 3, allSigned: false))
        await expectLargeSize(backend, "photo", count: 3)
    }

    @Test func theShortcutsIntervalSeriesIsTakenAtTheChosenSize() async {
        let (model, backend) = await makeModel()
        let outcome = await ShortcutTests().run(.startInterval(IntervalShortcut(intervalSeconds: 1, count: 1)), on: model)
        #expect(outcome == .intervalStarted)
        await expectSeriesTakenAtTheLargeSize(model, backend)
    }
}
