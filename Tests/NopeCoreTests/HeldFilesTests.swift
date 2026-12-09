import Foundation
import Testing

@testable import NopeCore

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

    @Test func theStandardLimitIs128MiB() {
        #expect(SessionPhotos.maximumHeldFileBytes == 134_217_728)
        #expect(SessionPhotos(decoder: nil).heldFileLimit == SessionPhotos.maximumHeldFileBytes)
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
            developer: developer, signer: nil, reader: BytesReader(), library: FakeLibrary(), appVersion: "0.2.0",
            shareStaging: staging)
        return CameraModel(backend: SimulatedCaptureBackend(permission: .authorized), saver: saver)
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

        let noSaver = CameraModel(backend: SimulatedCaptureBackend(permission: .authorized))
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
        #expect(!ShareWithoutDetails.holdsAnOptionalDetail(MetadataFileReader.read(staged.data, format: .jpeg).inventory))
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
        let id = Self.keep([PhotoFile(format: .jpeg, data: CleanFiles.jpeg(for: MetadataPlan(settings: MetadataSettings()).allowlist(for: .jpeg, signed: false)))], in: model)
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
}
