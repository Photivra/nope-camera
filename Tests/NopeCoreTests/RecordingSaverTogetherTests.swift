import Foundation
import Testing

@testable import NopeCore

/// A recording with a picture style and the unmodified one beside it, both of which need a copy: the
/// copies are made at the same time where there is room for both, and nothing else about the save changes.
struct RecordingSaverTogetherTests {
    typealias B = MovieBuilder

    /// The names of the two recorded files.
    enum Name: String, CaseIterable, Sendable { case styled = "a.mov", unmodified = "b.mov" }

    /// A rewriter that writes a movie for each file, says how many copies were made at once, and can end
    /// them in a given order or fail one.
    actor Rewriter: MovieRewriting {
        /// The file whose copy ends last when both are made at once, or `nil` when either may.
        private let last: Name?
        /// The files whose copy fails.
        private let failing: Set<Name>
        /// How long a copy waits for the other one to start, in rounds of 5 ms.
        private let patience: Int
        private var running = 0
        private var ended = 0
        private(set) var mostAtOnce = 0
        private(set) var sources: [String] = []

        init(last: Name? = nil, failing: Set<Name> = [], waits: Bool) {
            self.last = last
            self.failing = failing
            patience = waits ? 1000 : 4
        }

        func rewrite(_ source: URL, to target: URL, as rewrite: MovieRewrite) async throws(RecordingError) {
            let name = Name(rawValue: source.lastPathComponent)
            sources.append(source.lastPathComponent)
            running += 1
            mostAtOnce = max(mostAtOnce, running)
            for _ in 0..<patience where mostAtOnce < 2 { try? await Task.sleep(for: .milliseconds(5)) }
            if mostAtOnce == 2, let last, name == last {
                for _ in 0..<patience where ended == 0 { try? await Task.sleep(for: .milliseconds(5)) }
            }
            running -= 1
            ended += 1
            guard FileManager.default.fileExists(atPath: source.path) else { throw .saveFailed }
            if let name, failing.contains(name) { throw .saveFailed }
            let bytes = name == .unmodified ? B.clean : RecordingSaverStyleTests.styled
            _ = FileManager.default.createFile(atPath: target.path, contents: Data(bytes))
        }
    }

    /// What a save gave.
    struct Outcome {
        let result: Result<SavedRecording, RecordingError>
        let added: [Data]
        let isLeft: Bool
    }

    /// What both files hold: a place, which a copy leaves out.
    static let recorded = RecordingSaverTests.located

    /// The free space at which both copies just fit.
    static let enough = Int64(recorded.count * 2) + RecordingFiles.reservedBytes

    /// Saves both files.
    ///
    /// - Parameters:
    ///   - free: The free space, or `nil` when the system doesn't say.
    ///   - hasStyled: Whether the file with the picture style is there.
    static func save(
        _ rewriter: Rewriter, free: Int64? = enough, hasStyled: Bool = true, signer: RecordingSaverTests.FakeSigner? = nil,
        keeps: (@Sendable ([HeldDetail]) async -> Bool)? = nil
    ) async throws -> Outcome {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent(Name.styled.rawValue)
        let second = folder.appendingPathComponent(Name.unmodified.rawValue)
        if hasStyled { try Data(recorded).write(to: url) }
        try Data(recorded).write(to: second)
        let plan = try #require(
            VideoPlan(
                settings: .neutral, options: [VideoFixture.option(.standard)], app: VideoFixture.app, hasDrive: false,
                microphoneIsAllowed: true))
        var settings = SaveSettings()
        settings.metadata.signsPhotos = signer != nil
        settings.pictureStyle = try PhotoSaverStyleTests.style()
        let library = RecordingSaverTests.FakeMovieLibrary()
        var saver = RecordingSaver(library: library, rewriter: rewriter, signer: signer)
        saver.freeBytes = { _ in free }
        let result: Result<SavedRecording, RecordingError>
        do throws(RecordingError) {
            result = .success(
                try await saver.save(
                    RecordedMovie(
                        url: url, duration: 2, byteCount: 5, hasLook: true, unmodified: .recorded(second, selection: nil)),
                    plan: plan, end: .person, settings: settings, details: MovieMetadataPlanTests.plan([], codec: .hevc),
                    to: .photos, keeps: keeps, progress: { _ in }))
        } catch {
            result = .failure(error)
        }
        return Outcome(
            result: result, added: await library.added, isLeft: try !FileManager.default.contentsOfDirectory(atPath: folder.path).isEmpty)
    }

    /// Whichever copy ends first, the one with the picture style is added first.
    @Test(arguments: Name.allCases)
    func bothCopiesAreMadeAtOnceAndAddedInOrder(last: Name) async throws {
        let rewriter = Rewriter(last: last, waits: true)
        let outcome = try await Self.save(rewriter)
        let saved = try outcome.result.get()
        #expect(await rewriter.mostAtOnce == 2)
        #expect(!saved.style.isMissing && saved.unmodified == .saved(.off))
        #expect(outcome.added == [Data(RecordingSaverStyleTests.styled), Data(B.clean)] && !outcome.isLeft)
    }

    /// A copy that fails takes nothing from the other file, and leaves nothing behind.
    @Test(arguments: Name.allCases, Name.allCases)
    func oneFailureLeavesTheOther(failing: Name, last: Name) async throws {
        let rewriter = Rewriter(last: last, failing: [failing], waits: true)
        let outcome = try await Self.save(rewriter)
        let saved = try outcome.result.get()
        #expect(await rewriter.mostAtOnce == 2)
        #expect(await rewriter.sources.count == 2, "no file is copied twice")
        if failing == .styled {
            #expect(saved.style == .failed && saved.unmodified == .off && outcome.added == [Data(B.clean)])
        } else {
            #expect(saved.unmodified == .failed && !saved.style.isMissing)
            #expect(outcome.added == [Data(RecordingSaverStyleTests.styled)])
        }
        #expect(!outcome.isLeft)
    }

    /// Fail closed: when neither can be copied, none is saved.
    @Test func twoFailuresSaveNothing() async throws {
        let outcome = try await Self.save(Rewriter(failing: Set(Name.allCases), waits: true))
        #expect(outcome.result == .failure(.metadataNotAllowed) && outcome.added.isEmpty && !outcome.isLeft)
    }

    /// With a byte too little for both copies, or no word on the free space, they are made one after the other.
    @Test(arguments: [enough - 1, nil])
    func withoutRoomForBothTheyAreCopiedInTurn(free: Int64?) async throws {
        let rewriter = Rewriter(waits: false)
        let outcome = try await Self.save(rewriter, free: free)
        #expect(try outcome.result.get().unmodified == .saved(.off))
        #expect(await rewriter.mostAtOnce == 1)
        #expect(await rewriter.sources == Name.allCases.map(\.rawValue))
        #expect(outcome.added == [Data(RecordingSaverStyleTests.styled), Data(B.clean)] && !outcome.isLeft)
    }

    /// A file with the style that isn't there has no size, so the other one is copied in its turn.
    @Test func aMissingFileLeavesTheOther() async throws {
        let outcome = try await Self.save(Rewriter(waits: false), hasStyled: false)
        #expect(try outcome.result.get().style == .failed && outcome.added == [Data(B.clean)] && !outcome.isLeft)
    }

    /// Each file is signed as before, from its own checked copy.
    @Test func bothAreSigned() async throws {
        let outcome = try await Self.save(Rewriter(last: .styled, waits: true), signer: .init())
        let saved = try outcome.result.get()
        #expect(saved.signature == .signed && saved.unmodified == .saved(.signed))
        #expect(outcome.added.count == 2 && !outcome.isLeft)
    }

    /// Counts the questions open at once.
    actor Person {
        private var open = 0
        private(set) var asked = 0
        private(set) var mostAtOnce = 0
        func keep() async -> Bool {
            open += 1
            asked += 1
            mostAtOnce = max(mostAtOnce, open)
            try? await Task.sleep(for: .milliseconds(20))
            open -= 1
            return true
        }
    }

    /// The person is asked about one file at a time.
    @Test func theQuestionsComeInTurn() async throws {
        let person = Person()
        let outcome = try await Self.save(Rewriter(failing: Set(Name.allCases), waits: true), keeps: { _ in await person.keep() })
        #expect(try outcome.result.get().unmodified == .saved(.off))
        #expect(await person.asked == 2)
        #expect(await person.mostAtOnce == 1)
        #expect(outcome.added == [Data(Self.recorded), Data(Self.recorded)] && !outcome.isLeft)
    }

    /// On a drive files are copied one after the other, whatever is free.
    @Test func aDriveCopiesInTurn() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let storage = SimulatedExternalStorage(drives: [ExternalDriveTests.drive], allowsRenaming: true)
        defer { try? FileManager.default.removeItem(at: storage.root) }
        #expect(!RecordingFiles(drive: (ExternalDriveTests.drive.id, storage)).haveRoomForCopies(of: [folder]) { _ in .max })
    }

    /// The system says how much is free where a file is, and nothing for a folder that isn't there.
    @Test func theFreeSpaceIsRead() throws {
        let folder = FileManager.default.temporaryDirectory
        #expect(try #require(RecordingFiles.freeBytes(at: folder.appendingPathComponent("a.mov"))) > 0)
        #expect(RecordingFiles.freeBytes(at: folder.appendingPathComponent(UUID().uuidString).appendingPathComponent("a.mov")) == nil)
        let saver = RecordingSaver(library: RecordingSaverTests.FakeMovieLibrary(), rewriter: nil, signer: nil)
        #expect(saver.freeBytes(folder.appendingPathComponent("a.mov")) != nil)
    }
}
