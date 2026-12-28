import Foundation
import Testing

@testable @_spi(NopeInternals) import NopeCore

/// Marking a recording on a drive as a good take, by its file's name (issue #22).
@Suite(.timeLimit(.minutes(1)))
@MainActor
struct GoodTakeTests {
    nonisolated static let drive = ExternalDriveTests.drive

    /// Names each recording's files on the drive as the app's saver does, and says where they are.
    struct NamingSaver: RecordingSaving {
        let storage: any ExternalStorage

        func save(
            _ movie: RecordedMovie, plan: VideoPlan, end: RecordingEnd, settings: SaveSettings, details: MovieMetadataPlan,
            to destination: RecordingDestination, progress: @escaping @Sendable (RecordingSaveStep) -> Void
        ) async throws(RecordingError) -> SavedRecording {
            var place = SavedRecordingPlace.photos, unmodifiedName: String?
            if case .drive(let drive, let clipName) = destination {
                let name = clipName ?? "2026-12-28 14.03.07"
                place = .drive(drive, fileName: await storage.finish(movie.url, named: name), clipName: clipName)
                if case .recorded(let second, _) = movie.unmodified {
                    unmodifiedName = await storage.finish(second, named: name)
                }
            }
            return SavedRecording(
                duration: 1, byteCount: 1, plan: plan, end: end, signature: .off, unmodifiedFileName: unmodifiedName, place: place)
        }
    }

    /// A camera that has just saved a recording to the drive.
    struct Recorded {
        let model: CameraModel
        let backend: ScriptedVideoBackend
        let events: Task<Void, Never>
        /// The drive's folder.
        let folder: URL

        /// The names of the drive's files.
        var names: [String] { (try? FileManager.default.contentsOfDirectory(atPath: folder.path).sorted()) ?? [] }
        /// The names Last Photo has for the newest recording's files.
        @MainActor var shownNames: [String?] {
            let video = model.sessionPhotos.photos.last?.photo.video
            return [video?.place.fileName, video?.unmodifiedFileName]
        }
    }

    /// Records to the drive and waits for the save.
    static func record(
        _ storage: SimulatedExternalStorage, through wrapped: (any ExternalStorage)? = nil, clip: String? = "Kitchen",
        withUnmodified: Bool = false
    ) async throws -> Recorded {
        let backend = ScriptedVideoBackend(recordable: ExternalDriveTests.recordable)
        let used = wrapped ?? storage
        let model = VideoModelTests.model(backend, saver: NamingSaver(storage: used))
        model.video.storage = used
        await model.send(.video(.setSettings(ExternalDriveTests.settings(clip: clip))))
        await model.send(.start)
        await model.send(.video(.setMode(.video)))
        let events = Task { await model.observeEvents() }
        await model.send(.video(.startRecording))
        let file = try #require(await backend.recordingFiles.first ?? nil)
        try Data([1]).write(to: file)
        var unmodified = UnmodifiedMovie.none
        if withUnmodified {
            let second = try await storage.newFile(on: drive.id)
            try Data([2]).write(to: second)
            unmodified = .recorded(second, selection: nil)
        }
        backend.emit(.recordingFinished(RecordedMovie(url: file, duration: 1, byteCount: 1, unmodified: unmodified)))
        await waitUntil { if case .saved = model.video.state { true } else { false } }
        return Recorded(model: model, backend: backend, events: events, folder: file.deletingLastPathComponent())
    }

    /// The mark is in the name only: what the file holds, a signature included, stays byte for byte.
    @Test func aGoodTakesNameEndsWithTheMark() async throws {
        let storage = SimulatedExternalStorage(drives: [Self.drive])
        defer { try? FileManager.default.removeItem(at: storage.root) }
        let recorded = try await Self.record(storage)
        defer { recorded.events.cancel() }
        let video = recorded.model.video, state = video.state
        #expect(video.goodTake == .offered && recorded.names == ["Kitchen_T1.mov"])
        await recorded.model.send(.video(.markGoodTake))
        #expect(video.goodTake == .marked && recorded.names == ["Kitchen_T1_G.mov"])
        #expect(try Data(contentsOf: recorded.folder.appendingPathComponent("Kitchen_T1_G.mov")) == Data([1]))
        #expect(recorded.shownNames == ["Kitchen_T1_G.mov", nil])
        #expect(recorded.model.sessionPhotos.photos.last?.photo.video?.place.isMissingClipName == false)
        #expect(video.state == state, "the result is announced, and the take counted, once")
        await recorded.model.send(.video(.markGoodTake))
        #expect(recorded.names == ["Kitchen_T1_G.mov"], "marked once")
        await recorded.model.send(.video(.dismissResult))
        #expect(video.goodTake == nil && video.state == .idle)
        await recorded.model.send(.video(.markGoodTake))
        #expect(video.goodTake == nil)
    }

    /// The styled video and the unmodified one are the same take.
    @Test func bothFilesOfARecordingAreMarked() async throws {
        let storage = SimulatedExternalStorage(drives: [Self.drive])
        defer { try? FileManager.default.removeItem(at: storage.root) }
        let recorded = try await Self.record(storage, withUnmodified: true)
        defer { recorded.events.cancel() }
        #expect(recorded.names == ["Kitchen_T1 2.mov", "Kitchen_T1.mov"])
        await recorded.model.send(.video(.markGoodTake))
        #expect(recorded.names == ["Kitchen_T1 2_G.mov", "Kitchen_T1_G.mov"])
        #expect(recorded.shownNames == ["Kitchen_T1_G.mov", "Kitchen_T1 2_G.mov"])
    }

    /// Only a file that has the person's clip name is offered the mark.
    @Test func theMarkIsOnlyForClipNames() async throws {
        let refusing = SimulatedExternalStorage(drives: [Self.drive], allowsRenaming: false)
        for (storage, clip) in [(SimulatedExternalStorage(drives: [Self.drive]), nil), (refusing, "Kitchen")] {
            let recorded = try await Self.record(storage, clip: clip)
            #expect(recorded.model.video.goodTake == nil)
            recorded.events.cancel()
            try FileManager.default.removeItem(at: storage.root)
        }
        // An app whose pattern has no mark, and one without drives.
        let storage = SimulatedExternalStorage(drives: [Self.drive])
        let recorded = try await Self.record(storage)
        defer { recorded.events.cancel() }
        guard case .saved(let saved) = recorded.model.video.state else { return }
        recorded.model.video.options = VideoOptions(
            offeredFormats: [], preferredFormats: [], hevcDataRate: .system,
            clipNames: ClipNamePattern(reelDigits: 1, takePrefix: "", goodTakeSuffix: ""))
        #expect(recorded.model.video.goodTakeOffer(for: saved) == nil)
        recorded.model.video.options = VideoFixture.app
        #expect(recorded.model.video.goodTakeOffer(for: saved) == .offered)
        recorded.model.video.storage = nil
        #expect(recorded.model.video.goodTakeOffer(for: saved) == nil)
        try FileManager.default.removeItem(at: storage.root)
    }

    /// Without the drive nothing changes, and it can be tried again once the drive is back.
    @Test func aMissingDriveChangesNothing() async throws {
        let storage = SimulatedExternalStorage(drives: [Self.drive])
        defer { try? FileManager.default.removeItem(at: storage.root) }
        let recorded = try await Self.record(storage)
        defer { recorded.events.cancel() }
        storage.connect([])
        await recorded.model.send(.video(.markGoodTake))
        #expect(recorded.model.video.goodTake == .driveNotConnected && recorded.names == ["Kitchen_T1.mov"])
        #expect(recorded.shownNames == ["Kitchen_T1.mov", nil])
        storage.connect([Self.drive])
        await recorded.model.send(.video(.markGoodTake))
        #expect(recorded.model.video.goodTake == .marked && recorded.names == ["Kitchen_T1_G.mov"])
    }

    /// Both files are marked or neither: a file that is gone leaves the other's name alone.
    @Test func aFileThatCantBeRenamedLeavesBothNames() async throws {
        let storage = SimulatedExternalStorage(drives: [Self.drive])
        defer { try? FileManager.default.removeItem(at: storage.root) }
        let recorded = try await Self.record(storage, withUnmodified: true)
        defer { recorded.events.cancel() }
        try FileManager.default.removeItem(at: recorded.folder.appendingPathComponent("Kitchen_T1 2.mov"))
        await recorded.model.send(.video(.markGoodTake))
        #expect(recorded.model.video.goodTake == .failed && recorded.names == ["Kitchen_T1.mov"])
        await recorded.model.send(.video(.markGoodTake))
        #expect(recorded.model.video.goodTake == .failed, "it isn't offered again")
    }

    /// The next recording may start while a slow drive renames: its own mark isn't touched.
    @Test func aRecordingThatStartsMeanwhileHasItsOwnMark() async throws {
        let storage = SimulatedExternalStorage(drives: [Self.drive])
        defer { try? FileManager.default.removeItem(at: storage.root) }
        let slow = SlowStorage(base: storage)
        let recorded = try await Self.record(storage, through: slow)
        defer { recorded.events.cancel() }
        let model = recorded.model
        let marking = Task { await model.send(.video(.markGoodTake)) }
        await waitUntil { model.video.goodTake == .marking }
        await model.send(.video(.startRecording))
        #expect(model.video.goodTake == nil)
        await slow.gate.open()
        await marking.value
        #expect(model.video.goodTake == nil && model.video.state.isActive)
        #expect(recorded.shownNames == ["Kitchen_T1_G.mov", nil], "the first recording is marked all the same")
    }

    // MARK: - The files

    @Test func onlyTheNewestFilesCanBeRenamed() async throws {
        let storage = SimulatedExternalStorage(drives: [Self.drive])
        defer { try? FileManager.default.removeItem(at: storage.root) }
        for name in ["A", "B", "C"] {
            let file = try await storage.newFile(on: "ssd")
            try Data([1]).write(to: file)
            _ = await storage.finish(file, named: name)
        }
        await #expect(throws: RecordingError.saveFailed) { try await storage.append("_G", toNamesOf: ["A.mov"], on: "ssd") }
        #expect(try await storage.append("_G", toNamesOf: ["C.mov", "B.mov"], on: "ssd") == ["C_G.mov", "B_G.mov"])
        #expect(try await storage.append("_G", toNamesOf: ["C_G.mov"], on: "ssd") == ["C_G_G.mov"], "found by its new name")
        await #expect(throws: RecordingError.driveNotConnected) { try await storage.append("_G", toNamesOf: ["B_G.mov"], on: "no") }
        let refusing = SimulatedExternalStorage(drives: [Self.drive], allowsRenaming: false)
        await #expect(throws: RecordingError.saveFailed) { try await refusing.append("_G", toNamesOf: [], on: "ssd") }
    }

    /// No file is replaced, and a text can't lead to another folder.
    @Test func aTakenOrUnsafeNameIsNotUsed() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appendingPathComponent("A.mov")
        for name in ["A.mov", "A_G.mov"] { try Data(name.utf8).write(to: folder.appendingPathComponent(name)) }
        #expect(DriveFileName.append("/../B", to: [file]) == nil)
        #expect(DriveFileName.append("_G", to: [file]) == ["A_G 2.mov"])
        #expect(try Data(contentsOf: folder.appendingPathComponent("A_G.mov")) == Data("A_G.mov".utf8))
    }

    @Test func theRecordOfARecordingFollowsItsNames() throws {
        let plan = try #require(
            VideoPlan(
                settings: .neutral, options: [VideoFixture.option(.standard)], app: VideoFixture.app, hasDrive: true,
                microphoneIsAllowed: true))
        let photos = SavedRecording(duration: 1, byteCount: 1, plan: plan, end: .person, signature: .off)
        #expect(photos.renamed(["A.mov"]) == photos, "a video in Photos has no name on a drive")
        let session = SessionPhotos(decoder: nil, limits: TestConfiguration.viewer)
        session.replaceRecording(photos, with: photos)
        #expect(session.photos.isEmpty)
    }

    @Test func aMarkCanBeTriedUntilItIsMadeOrRefused() {
        #expect(GoodTakeMark.allCases.filter(\.canMark) == [.offered, .driveNotConnected])
    }
}

/// A drive that renames finished files only once the test lets it.
private struct SlowStorage: ExternalStorage {
    let base: SimulatedExternalStorage
    let gate = Gate()

    var isSupported: Bool { base.isSupported }
    func changes() -> AsyncStream<Void> { base.changes() }
    func access() async -> DriveAccess { await base.access() }
    func requestAccess() async -> DriveAccess { await base.requestAccess() }
    func drives() async -> [ExternalDrive] { await base.drives() }
    func newFile(on driveID: String) async throws(RecordingError) -> URL { try await base.newFile(on: driveID) }
    func newFiles(on driveID: String, extensions: [String]) async throws(RecordingError) -> [URL] {
        try await base.newFiles(on: driveID, extensions: extensions)
    }
    func finish(_ file: URL, named name: String) async -> String { await base.finish(file, named: name) }
    func append(_ suffix: String, toNamesOf fileNames: [String], on driveID: String) async throws(RecordingError) -> [String] {
        await gate.pass()
        return try await base.append(suffix, toNamesOf: fileNames, on: driveID)
    }
    func finish(_ files: [URL], named name: String) async -> [String] { await base.finish(files, named: name) }
    func discard(_ file: URL) { base.discard(file) }
    func leave(_ file: URL) { base.leave(file) }
}
