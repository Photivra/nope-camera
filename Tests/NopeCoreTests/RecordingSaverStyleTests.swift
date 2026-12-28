import Foundation
import Testing

@testable import NopeCore

/// A recording made through a picture style, alone or beside the unmodified one: what is saved, what
/// it says and what is left behind (group VP of docs/plans/1.3.0.md, decisions V9 to V11).
struct RecordingSaverStyleTests {
    typealias B = MovieBuilder

    /// A second clean movie, for the recording with the style: its bytes differ from `B.clean`.
    static let styled = B.clean + B.box("free", [0, 0, 0, 0])

    /// What a save gave, and what the fakes saw.
    struct Outcome {
        let result: Result<SavedRecording, RecordingError>
        let added: [Data]
        let rewrites: [MovieRewrite]
        let steps: [RecordingSaveStep]
        let signedStyles: [AppliedPictureStyle?]
        let isLeft: Bool
    }

    /// Saves a recording with a style in use.
    ///
    /// - Parameters:
    ///   - bytes: The recording.
    ///   - hasLook: Whether the camera made it through the style.
    ///   - beside: The unmodified recording.
    ///   - copy: What a copy holds, or `nil` when none can be made.
    static func save(
        _ bytes: [UInt8] = styled, hasLook: Bool = true, beside: RecordingSaverTests.Beside = .none, copy: [UInt8]? = nil,
        format: VideoFormat = .standard, style: PictureStyle? = nil, namesStyle: Bool = false, signs: Bool = false,
        signer: RecordingSaverTests.FakeSigner = .init(), library: RecordingSaverTests.FakeMovieLibrary = .init(),
        selection: MovieFrameSelection? = nil
    ) async throws -> Outcome {
        let used = try style ?? PhotoSaverStyleTests.style()
        let rewriter = RecordingSaverTests.FakeRewriter(copy)
        let steps = RecordingSaverTests.Steps()
        let (result, isLeft) = try await RecordingSaverTests.save(
            bytes, library: library, rewriter: rewriter, format: format, signs: signs, signer: signer, steps: steps,
            selection: selection, hasLook: hasLook, beside: beside
        ) { settings in
            settings.pictureStyle = used
            settings.metadata.namesPictureStyle = namesStyle
        }
        return Outcome(
            result: result, added: await library.added, rewrites: await rewriter.rewrites, steps: steps.values,
            signedStyles: signer.styles.values, isLeft: isLeft)
    }

    /// The file is saved as the camera made it: no second pass, and nothing to wait for.
    @Test func aRecordingIsSavedWithItsStyleOnly() async throws {
        let style = try PhotoSaverStyleTests.style()
        let outcome = try await Self.save(style: style)
        let saved = try outcome.result.get()
        #expect(saved.style == .applied(name: style.name) && saved.unmodified == .off && !saved.style.isMissing)
        #expect(saved.byteCount == Int64(Self.styled.count) && saved.duration == 2)
        #expect(outcome.added == [Data(Self.styled)] && !outcome.isLeft)
        #expect(outcome.steps.isEmpty && outcome.rewrites.isEmpty)
    }

    /// The one with the style is added first, so it is what Last Photo shows.
    @Test func bothFilesAreSaved() async throws {
        let outcome = try await Self.save(beside: .file(B.clean))
        #expect(try outcome.result.get().unmodified == .saved(.off))
        #expect(outcome.added == [Data(Self.styled), Data(B.clean)] && !outcome.isLeft)
    }

    /// Only the styled file's signature says so, with the style's name only when that is on.
    @Test(arguments: [false, true])
    func bothAreSignedAndOnlyOneNamesAStyle(namesStyle: Bool) async throws {
        let style = try PhotoSaverStyleTests.style()
        let outcome = try await Self.save(beside: .file(B.clean), style: style, namesStyle: namesStyle, signs: true)
        let saved = try outcome.result.get()
        #expect(saved.signature == .signed && saved.unmodified == .saved(.signed))
        #expect(outcome.signedStyles == [AppliedPictureStyle(name: namesStyle ? style.name : nil), nil])
        let sign = RecordingSaverTests.FakeSigner().copy
        #expect(outcome.added == [Data(sign(Self.styled)), Data(sign(B.clean))] && !outcome.isLeft)
    }

    /// What was recorded is never lost for its style: when the file with it doesn't pass its check, the
    /// unmodified one is saved in its place, once, and says so.
    @Test func theUnmodifiedOneTakesThePlaceOfOneThatFails() async throws {
        for bytes in [RecordingSaverTests.located, [1]] {
            let outcome = try await Self.save(bytes, beside: .file(B.clean), signs: true)
            let saved = try outcome.result.get()
            #expect(saved.style == .failed && saved.style.isMissing && saved.unmodified == .off)
            #expect(saved.signature == .signed && outcome.signedStyles == [nil])
            #expect(outcome.added.count == 1 && !outcome.isLeft)
        }
    }

    /// The camera made no file with the style, only the unmodified one: it is the recording.
    @Test func aRecordingWithoutItsStyleSaysSo() async throws {
        let outcome = try await Self.save(B.clean, hasLook: false, signs: true)
        #expect(try outcome.result.get().style == .failed && outcome.signedStyles == [nil])
        #expect(outcome.added.count == 1 && !outcome.isLeft)
    }

    /// Fail closed as ever: neither file passes its check, so none is saved.
    @Test func whatFailsItsCheckIsNotSaved() async throws {
        for beside in [RecordingSaverTests.Beside.none, .failed, .file(RecordingSaverTests.located)] {
            let outcome = try await Self.save(RecordingSaverTests.located, beside: beside)
            #expect(outcome.result == .failure(.metadataNotAllowed) && outcome.added.isEmpty && !outcome.isLeft)
        }
    }

    /// The styled one is saved, so the save succeeds and says that the other isn't.
    @Test func theUnmodifiedOneMayFail() async throws {
        for beside in [RecordingSaverTests.Beside.failed, .file(RecordingSaverTests.located)] {
            let outcome = try await Self.save(beside: beside)
            let saved = try outcome.result.get()
            #expect(saved.unmodified == .failed && !saved.style.isMissing)
            #expect(outcome.added == [Data(Self.styled)] && !outcome.isLeft)
        }
    }

    /// A library that refuses both refuses the save.
    @Test func aRefusedAddSavesNothing() async throws {
        let outcome = try await Self.save(beside: .file(B.clean), library: .init(error: .photosAccessDenied))
        #expect(outcome.result == .failure(.photosAccessDenied) && !outcome.isLeft)
    }

    /// Log and RAW video never take a style (decision V9), whatever the settings hold.
    @Test func whatTakesNoStyleIsSavedAsItIs() async throws {
        let log = B.movie(
            B.header("mvhd"), B.track("vide", entry: B.videoEntry("apcn", compressor: "Apple ProRes 422", B.box("colr", [2]))), B.sound)
        let outcome = try await Self.save(log, hasLook: false, format: .appleLogProRes422)
        let saved = try outcome.result.get()
        #expect(saved.style == .off && saved.unmodified == .off && outcome.added == [Data(log)])
    }

    /// A table that can't be read changes nothing, so the video isn't said to have the style.
    @Test func anUnreadableTableIsAMissingStyle() async throws {
        let unreadable = PictureStyle(
            id: PictureStyleLibraryTests.id(1), name: "A", isEnabled: true, source: PictureStyleTableSource(reading: { .unavailable }))
        let outcome = try await Self.save(style: unreadable, signs: true)
        #expect(try outcome.result.get().style == .failed && outcome.signedStyles == [nil] && !outcome.isLeft)
    }

    /// Each file of a time-lapse leaves its extra frames out by itself.
    @Test func bothFilesOfATimeLapseAreEvenedOut() async throws {
        let selection = RecordingSaverTests.selection
        let outcome = try await Self.save(beside: .file(B.clean), copy: Self.styled, selection: selection)
        let saved = try outcome.result.get()
        #expect(saved.duration == 0.1 && !saved.isUnevenlySpaced && saved.unmodified == .saved(.off))
        #expect(outcome.rewrites.map(\.selection) == [selection, selection] && !outcome.isLeft)
    }

    // MARK: - On a drive

    /// Saves a styled recording on a drive, beside this; returns what the drive holds.
    static func saveOnDrive(
        _ bytes: [UInt8] = styled, beside: RecordingSaverTests.Beside
    ) async throws -> (saved: SavedRecording, files: [String: Data], open: Int) {
        let drive = ExternalDriveTests.drive
        let storage = SimulatedExternalStorage(drives: [drive], allowsRenaming: true)
        defer { try? FileManager.default.removeItem(at: storage.root) }
        let url = try await storage.newFile(on: drive.id)
        try Data(bytes).write(to: url)
        var second = url
        if case .file = beside { second = try await storage.newFile(on: drive.id) }
        let plan = try #require(
            VideoPlan(
                settings: .neutral, options: [VideoFixture.option(.standard)], app: VideoFixture.app, hasDrive: true,
                microphoneIsAllowed: true))
        var settings = SaveSettings()
        settings.metadata.signsPhotos = false
        settings.pictureStyle = try PhotoSaverStyleTests.style()
        let saver = RecordingSaver(
            library: RecordingSaverTests.FakeMovieLibrary(), rewriter: RecordingSaverTests.FakeRewriter(nil), signer: nil, storage: storage)
        let saved = try await saver.save(
            RecordedMovie(
                url: url, duration: 2, byteCount: Int64(bytes.count), hasLook: true, unmodified: try beside.written(to: second)),
            plan: plan, end: .person, settings: settings,
            details: MovieMetadataPlanTests.plan([], codec: .hevc), to: .drive(drive, clipName: "A")) { _ in }
        let folder = url.deletingLastPathComponent()
        var files: [String: Data] = [:]
        for name in try FileManager.default.contentsOfDirectory(atPath: folder.path) {
            files[name] = try Data(contentsOf: folder.appendingPathComponent(name))
        }
        return (saved, files, storage.openFileCount)
    }

    @Test func aDriveKeepsTheStyledRecordingAndTheOther() async throws {
        let one = try await Self.saveOnDrive(beside: .none)
        #expect(one.files == ["A.mov": Data(Self.styled)] && one.open == 0)
        let both = try await Self.saveOnDrive(beside: .file(B.clean))
        #expect(both.files == ["A.mov": Data(Self.styled), "A 2.mov": Data(B.clean)] && both.open == 0)
        #expect(both.saved.unmodified == .saved(.off) && both.saved.unmodifiedFileName == "A 2.mov")
        #expect(one.saved.unmodifiedFileName == nil)
    }

    /// On a drive too, only what passes its check stays.
    @Test func aDriveKeepsOnlyTheOneThatPasses() async throws {
        let first = try await Self.saveOnDrive(RecordingSaverTests.located, beside: .file(B.clean))
        #expect(first.files == ["A.mov": Data(B.clean)] && first.open == 0 && first.saved.style == .failed)
        let second = try await Self.saveOnDrive(beside: .file(RecordingSaverTests.located))
        #expect(second.files == ["A.mov": Data(Self.styled)] && second.open == 0 && second.saved.unmodified == .failed)
    }
}
