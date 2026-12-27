import Foundation
import Testing

@_spi(NopeInternals) @testable import NopeCore

/// Records what a share staged and removed, or fails.
final class RecordingStaging: SharedFileStaging, @unchecked Sendable {
    private let lock = NSLock()
    private var stagedFiles: [[PhotoFile]] = []
    private var stagedNames: [ExportFileName] = []
    private var removedURLs: [[URL]] = []
    let fails: Bool

    init(fails: Bool = false) {
        self.fails = fails
    }

    var staged: [[PhotoFile]] { lock.withLock { stagedFiles } }
    var names: [ExportFileName] { lock.withLock { stagedNames } }
    var removed: [[URL]] { lock.withLock { removedURLs } }

    func stage(_ files: [PhotoFile], name: ExportFileName) throws -> [URL] {
        if fails { throw CocoaError(.fileWriteOutOfSpace) }
        lock.withLock {
            stagedFiles.append(files)
            stagedNames.append(name)
        }
        return files.map { URL(fileURLWithPath: "/share/\(name.fileName(for: $0.format))") }
    }

    func remove(_ urls: [URL]) {
        lock.withLock { removedURLs.append(urls) }
    }
}

/// The saved files held for sharing (decision 36 (a) of docs/plans/1.1.0.md): only the newest
/// within the limit, released when the app leaves the foreground and on a memory warning.
@MainActor
struct HeldFilesTests {
    static func file(_ format: PhotoFormat = .heif, bytes: Int) -> PhotoFile {
        PhotoFile(format: format, data: Data(repeating: 1, count: bytes))
    }

    static func list(limit: Int) -> SessionPhotos {
        let photos = SessionPhotos(decoder: nil, countLimit: 10, previewLimit: 10, heldFileLimit: limit)
        for _ in 0..<4 {
            photos.add(SessionPhotosTests.saved(), lens: nil, takenAt: SessionPhotosTests.noon, preview: nil)
        }
        return photos
    }

    /// 1.1.0's limit is 128 MiB; another app's is its own (decision 211, item A16).
    @Test func theLimitIsTheApps() {
        #expect(TestConfiguration.viewer.maximumHeldFileBytes == 134_217_728)
        #expect(SessionPhotos(decoder: nil, limits: TestConfiguration.viewer).heldFileLimit == 134_217_728)
        let second = SessionPhotos(decoder: nil, limits: TestConfiguration.secondViewer)
        #expect(second.heldFileLimit == 1000)
        for _ in 0..<2 { second.add(SessionPhotosTests.saved(), lens: nil, takenAt: SessionPhotosTests.noon, preview: nil) }
        let ids = second.photos.map(\.id)
        second.hold([Self.file(bytes: 1001)], of: ids[1])
        #expect(second.heldFiles(of: ids[1]).isEmpty, "files larger than the app's limit aren't held")
        second.hold([Self.file(bytes: 600)], of: ids[0])
        second.hold([Self.file(bytes: 600)], of: ids[1])
        #expect(second.heldFiles(of: ids[0]).isEmpty && second.heldFileBytes == 600)
    }

    @Test func aPhotosFilesAreHeldAndRead() {
        let photos = Self.list(limit: 100)
        let ids = photos.photos.map(\.id)
        #expect(photos.photos.allSatisfy { !$0.holdsFiles })
        photos.hold([Self.file(bytes: 10), Self.file(.raw, bytes: 20)], of: ids[3])
        #expect(photos.heldFiles(of: ids[3]).map(\.format) == [.heif, .raw])
        #expect(photos.photos[3].holdsFiles)
        #expect(photos.heldFileBytes == 30)
        #expect(photos.heldFiles(of: ids[0]).isEmpty)
        #expect(photos.heldFiles(of: 999).isEmpty)
    }

    @Test func pastTheLimitTheOldestHeldFilesGo() {
        let photos = Self.list(limit: 100)
        let ids = photos.photos.map(\.id)
        photos.hold([Self.file(bytes: 40)], of: ids[0])
        photos.hold([Self.file(bytes: 40)], of: ids[1])
        photos.hold([Self.file(bytes: 40)], of: ids[2])
        #expect(photos.photos.map(\.holdsFiles) == [false, true, true, false])
        #expect(photos.heldFileBytes == 80)
        photos.hold([Self.file(bytes: 100)], of: ids[3])
        #expect(photos.photos.map(\.holdsFiles) == [false, false, false, true])
    }

    @Test func filesLargerThanTheLimitAreNotHeld() {
        let photos = Self.list(limit: 100)
        let ids = photos.photos.map(\.id)
        photos.hold([Self.file(bytes: 50)], of: ids[0])
        photos.hold([Self.file(bytes: 101)], of: ids[3])
        #expect(photos.photos.map(\.holdsFiles) == [true, false, false, false], "nothing else is released for them")
    }

    @Test func aDroppedPhotoHoldsNothing() {
        let photos = Self.list(limit: 100)
        photos.hold([Self.file(bytes: 1)], of: 999)
        #expect(photos.heldFileBytes == 0)
    }

    @Test func releasingPreviewsReleasesTheFiles() {
        let photos = Self.list(limit: 100)
        let ids = photos.photos.map(\.id)
        photos.hold([Self.file(bytes: 1)], of: ids[2])
        photos.releasePreviews()
        #expect(photos.heldFileBytes == 0)
        #expect(photos.photos.count == 4, "the records stay")
        #expect(photos.photos.allSatisfy { !$0.previewWasReleased }, "no preview was released")
    }

    // MARK: - The model

    static func model(staging: (any SharedFileStaging)? = RecordingStaging(), developer: CopyingDeveloper = CopyingDeveloper())
        -> CameraModel
    {
        let saver = PhotoSaver(
            developer: developer, signer: nil, reader: BytesReader(), library: FakeLibrary(), appVersion: "0.2.0", softwareName: TestBrand.softwareName,
            shareStaging: staging, metadataPolicy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview, viewer: TestConfiguration.viewer)
        return CameraModel(driveOptions: .test, timingOptions: .test, backend: SimulatedCaptureBackend(permission: .authorized, capturePreference: .bayerRAWWhereAvailable), saver: saver)
    }

    /// Adds a photo to the model's session with its read-back, and holds its files.
    static func keep(_ files: [PhotoFile], in model: CameraModel, signature: SignatureStatus = .unsigned(.turnedOff)) -> Int {
        var metadata: [PhotoFormat: MetadataInventory] = [:]
        for file in files { metadata[file.format] = MetadataFileReader.read(file.data, format: file.format).inventory }
        let saved = SavedPhoto(formats: files.map(\.format), isProcessedFallback: false, signature: signature, metadata: metadata)
        model.keepInSession((saved, nil), lens: SessionPhotosTests.wide, takenAt: SessionPhotosTests.noon)
        model.holdSavedFiles(files)
        return model.sessionPhotos.photos.last?.id ?? -1
    }

    @Test func theModelHoldsTheNewestPhotosFiles() {
        let model = Self.model()
        #expect(model.canShare)
        let files = PhotoSaverShareTests.savedFiles([.raw, .jpeg])
        let id = Self.keep(files, in: model)
        #expect(model.sessionPhotos.heldFiles(of: id) == files)
    }

    @Test func nothingIsHeldInTheBackgroundOrWithoutStaging() async {
        let background = Self.model()
        await background.send(.setInForeground(false))
        let id = Self.keep(PhotoSaverShareTests.savedFiles([.jpeg]), in: background)
        #expect(background.sessionPhotos.heldFiles(of: id).isEmpty)

        let noStaging = Self.model(staging: nil)
        #expect(!noStaging.canShare)
        let other = Self.keep(PhotoSaverShareTests.savedFiles([.jpeg]), in: noStaging)
        #expect(noStaging.sessionPhotos.heldFiles(of: other).isEmpty)
        #expect(noStaging.beginShare(of: other) == nil)

        let noSaver = CameraModel(driveOptions: .test, timingOptions: .test, backend: SimulatedCaptureBackend(permission: .authorized, capturePreference: .bayerRAWWhereAvailable))
        #expect(!noSaver.canShare)
        noSaver.holdSavedFiles(PhotoSaverShareTests.savedFiles([.jpeg]))
        #expect(await noSaver.perform(.makeCopies([])) == .copiesMade(.failed(.couldNotMake)))
        #expect(await noSaver.perform(.stage([], name: ExportFileName(base: "A", isDated: false))) == .stagingFailed)
        #expect(await noSaver.perform(.remove([])) == nil)
    }

    @Test(arguments: [CameraIntent.setInForeground(false), .releasePhotoPreviews])
    func leavingTheForegroundOrAMemoryWarningReleasesTheFiles(intent: CameraIntent) async {
        let model = Self.model()
        let id = Self.keep(PhotoSaverShareTests.savedFiles([.jpeg]), in: model)
        await model.send(intent)
        #expect(model.sessionPhotos.heldFiles(of: id).isEmpty)
        #expect(model.beginShare(of: id) == nil, "Share… is unavailable (string 106)")
        #expect(!model.canShare(id))
    }

    @Test func aShareAsSavedStagesAndRemovesTheSavedFiles() async throws {
        let staging = RecordingStaging()
        let model = Self.model(staging: staging)
        let files = PhotoSaverShareTests.savedFiles([.raw, .heif])
        let id = Self.keep(files, in: model)
        #expect(model.canShare(id))
        var (share, effects) = try #require(model.beginShare(of: id))
        // The test files hold a location: Share in the confirmation.
        #expect(share.screen == .confirmLocation(fileCount: 2))
        #expect(effects.isEmpty)
        effects = share.handle(.confirmLocation)
        let first = try #require(effects.first)
        let event = try #require(await model.perform(first))
        effects = share.handle(event)
        #expect(staging.staged == [files])
        guard case .sheet(let shared) = share.screen else {
            Issue.record("no sheet: \(share.screen)")
            return
        }
        effects = share.handle(.sheetClosed)
        let removal = try #require(effects.first)
        #expect(await model.perform(removal) == nil)
        #expect(staging.removed == [shared.urls])
    }

    @Test func aShareWithoutOptionalDetailsStagesTheCopies() async throws {
        let staging = RecordingStaging()
        let model = Self.model(staging: staging)
        var save = model.saveSettings
        save.neutralFileNames = true
        save.whenSharing = .withoutOptionalDetails
        model.saveSettings = save
        let files = PhotoSaverShareTests.savedFiles([.jpeg])
        let id = Self.keep(files, in: model, signature: .signed)
        var (share, effects) = try #require(model.beginShare(of: id))
        #expect(share.screen == .makingCopy)
        let making = try #require(effects.first)
        let made = try #require(await model.perform(making))
        effects = share.handle(made)
        guard case .summary(let summary) = share.screen else {
            Issue.record("no summary: \(share.screen)")
            return
        }
        #expect(summary.savedWasSigned)
        effects = share.handle(.proceed)
        let staging2 = try #require(effects.first)
        effects = share.handle(try #require(await model.perform(staging2)))
        let staged = try #require(staging.staged.first?.first)
        #expect(staged != files[0])
        #expect(!ShareWithoutDetails.holdsAnOptionalDetail(
            MetadataFileReader.read(staged.data, format: .jpeg).inventory, appName: TestBrand.softwareName, genericCameraModel: TestConfiguration.metadataText.genericCameraModel))
        #expect(staging.names == [summary.name])
    }

    /// The share's random name comes from the model's name maker: ``NeutralFileName/make()``,
    /// or the one a test sets.
    @Test func theShareNameComesFromTheModelsNameMaker() throws {
        let model = Self.model(staging: RecordingStaging())
        let id = Self.keep(PhotoSaverShareTests.savedFiles([.jpeg]), in: model)
        let made = try #require(model.beginShare(of: id)).share.name(for: .withoutOptionalDetails).base
        #expect(made.count == NeutralFileName.length)
        #expect(made.allSatisfy { NeutralFileName.alphabet.contains($0) })
        model.makesShareName = { "KHDSGXUT" }
        let share = try #require(model.beginShare(of: id)).share
        #expect(share.name(for: .withoutOptionalDetails) == ExportFileName(base: "KHDSGXUT", isDated: false))
    }

    @Test func aFailedStagingReportsIt() async throws {
        let model = Self.model(staging: RecordingStaging(fails: true))
        let id = Self.keep([PhotoFile(format: .jpeg, data: CleanFiles.jpeg(for: MetadataPlan(settings: MetadataSettings(), policy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview).allowlist(for: .jpeg, signed: false)))], in: model)
        var (share, effects) = try #require(model.beginShare(of: id))
        let first = try #require(effects.first)
        let event = try #require(await model.perform(first))
        #expect(event == .stagingFailed)
        effects = share.handle(event)
        #expect(share.screen == .failed(.couldNotMake))
    }

    @Test func anUnknownPhotoCantBeShared() {
        #expect(Self.model().beginShare(of: 42) == nil)
        #expect(!Self.model().canShare(42))
    }

    // MARK: - Series frames (decision of 2026-12-09, item 32: hold them)

    /// A save pipeline that holds files for sharing, as the app's.
    static func sharingSaver() -> PhotoSaver {
        PhotoSaver(
            developer: FakeDeveloper(), signer: nil, reader: BytesReader(), library: FakeLibrary(), appVersion: "0.2.0", softwareName: TestBrand.softwareName,
            shareStaging: RecordingStaging(), metadataPolicy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview, viewer: TestConfiguration.viewer)
    }

    /// Runs a held burst of three frames on a model with share staging.
    static func burstOfThree(memoryLow: Bool = false) async -> CameraModel {
        let hooked = HookedBackend(ScriptedBackend(capabilities: CameraModelTests.oneLens))
        let model = await BurstTests().makeModel(backend: hooked, saver: Self.sharingSaver())
        if memoryLow { await model.send(.releasePhotoPreviews) }
        await hooked.setOnCapture { [model] count in
            guard count == 3 else { return }
            await model.send(.drive(.shutter(.released)))
        }
        await model.send(.drive(.shutter(.pressed)))
        return model
    }

    @Test func eachBurstFrameHoldsItsFilesTheNewestIncluded() async throws {
        let model = await Self.burstOfThree()
        guard case .savedBurst(let saved) = model.captureStatus else {
            Issue.record("expected a saved burst")
            return
        }
        #expect(saved.count == 3)
        let frames = model.sessionPhotos.photos.suffix(3)
        #expect(frames.count == 3)
        #expect(frames.allSatisfy { $0.holdsFiles })
        let newest = try #require(frames.last)
        #expect(model.canShare(newest.id))
        #expect(model.beginShare(of: newest.id) != nil)
    }

    /// Nothing is held while memory is low; in the background ``CameraModel/holdSavedFiles(_:)``
    /// holds nothing for any photo (``nothingIsHeldInTheBackgroundOrWithoutStaging()``).
    @Test func noBurstFrameIsHeldWhileMemoryIsLow() async {
        let low = await Self.burstOfThree(memoryLow: true)
        #expect(low.sessionPhotos.photos.count == 3)
        #expect(low.sessionPhotos.photos.allSatisfy { !$0.holdsFiles })
    }

    @Test func eachExposureBracketFrameHoldsItsFiles() async throws {
        let (model, _) = await CameraModelBracketTests().makeModel(saver: Self.sharingSaver())
        await model.send(.manual(.setBracket(BracketSettings(frameCount: 3, step: 1, order: .meteredFirst))))
        await model.send(.capture)
        guard case .savedBracket(let photos) = model.captureStatus else {
            Issue.record("expected a saved bracket")
            return
        }
        #expect(photos.count == 3)
        let frames = model.sessionPhotos.photos.suffix(3)
        #expect(frames.count == 3)
        #expect(frames.allSatisfy { $0.holdsFiles })
        let newest = try #require(frames.last)
        #expect(model.canShare(newest.id))
    }

    @Test func noExposureBracketFrameIsHeldWhileMemoryIsLow() async {
        let (model, _) = await CameraModelBracketTests().makeModel(saver: Self.sharingSaver())
        await model.send(.releasePhotoPreviews)
        await model.send(.manual(.setBracket(BracketSettings(frameCount: 3, step: 1, order: .meteredFirst))))
        await model.send(.capture)
        #expect(model.sessionPhotos.photos.count == 3)
        #expect(model.sessionPhotos.photos.allSatisfy { !$0.holdsFiles })
    }

    @Test func eachFocusBracketFrameHoldsItsFiles() async throws {
        let (model, _) = await CameraModelFocusBracketTests().makeModel(saver: Self.sharingSaver())
        await model.send(.capture)
        guard case .savedBracket(let photos) = model.captureStatus else {
            Issue.record("expected a saved focus bracket")
            return
        }
        #expect(photos.count == 3)
        let frames = model.sessionPhotos.photos.suffix(3)
        #expect(frames.allSatisfy { $0.holdsFiles })
        let newest = try #require(frames.last)
        #expect(model.canShare(newest.id))
    }

    @Test func noFocusBracketFrameIsHeldWhileMemoryIsLow() async {
        let (model, _) = await CameraModelFocusBracketTests().makeModel(saver: Self.sharingSaver())
        await model.send(.releasePhotoPreviews)
        await model.send(.capture)
        #expect(model.sessionPhotos.photos.count == 3)
        #expect(model.sessionPhotos.photos.allSatisfy { !$0.holdsFiles })
    }

    /// Series frames go through the same hold as a single photo, so the 128 MiB limit releases the
    /// oldest held files first (``SessionPhotos/hold(_:of:)``): the frames of a series and the
    /// photo before them, at a limit that fits two.
    @Test func pastTheLimitASeriesReleasesTheOldestHeldFiles() {
        let photos = Self.list(limit: 250)
        let ids = photos.photos.map(\.id)
        for id in ids { photos.hold([Self.file(.raw, bytes: 100)], of: id) }
        #expect(photos.photos.map(\.holdsFiles) == [false, false, true, true])
        #expect(photos.heldFileBytes == 200)
    }
}
