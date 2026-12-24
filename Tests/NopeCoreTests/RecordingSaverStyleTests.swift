import Foundation
import Testing

@testable import NopeCore

/// A recording with a picture style: what is saved, what it says and what is left behind (group VP
/// of docs/plans/1.3.0.md, decisions V9 to V11).
struct RecordingSaverStyleTests {
    typealias B = MovieBuilder

    /// A second clean movie, for the copy with the style: its bytes differ from `B.clean`.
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
    ///   - copy: What the copy with the style holds, or why it fails; `nil` for no rewriter.
    ///   - plain: What a copy without a style holds, or `nil` when that fails.
    static func save(
        _ bytes: [UInt8] = B.clean, copy: Result<[UInt8], RecordingError>? = .success(styled), plain: [UInt8]? = nil,
        format: VideoFormat = .standard, style: PictureStyle? = nil, options: PictureStyleRenderingOptions? = PhotoSaverStyleTests.options,
        alsoSaveUnmodified: Bool = false, namesStyle: Bool = false, signs: Bool = false,
        signer: RecordingSaverTests.FakeSigner = .init(), library: RecordingSaverTests.FakeMovieLibrary = .init(),
        selection: MovieFrameSelection? = nil
    ) async throws -> Outcome {
        let used = try style ?? PhotoSaverStyleTests.style()
        let rewriter = copy.map { RecordingSaverTests.FakeRewriter(plain, styled: $0) }
        let steps = RecordingSaverTests.Steps()
        let (result, isLeft) = try await RecordingSaverTests.save(
            bytes, library: library, rewriter: rewriter, format: format, signs: signs, signer: signer, steps: steps,
            selection: selection, styleOptions: options
        ) { settings in
            settings.pictureStyle = used
            settings.alsoSaveUnmodified = alsoSaveUnmodified
            settings.metadata.namesPictureStyle = namesStyle
        }
        return Outcome(
            result: result, added: await library.added, rewrites: await rewriter?.rewrites ?? [], steps: steps.values,
            signedStyles: signer.styles.values, isLeft: isLeft)
    }

    @Test func aRecordingIsSavedWithItsStyleOnly() async throws {
        let style = try PhotoSaverStyleTests.style()
        let outcome = try await Self.save(style: style)
        let saved = try outcome.result.get()
        #expect(saved.style == .applied(name: style.name) && saved.unmodified == .off && !saved.style.isMissing)
        #expect(saved.byteCount == Int64(Self.styled.count) && saved.duration == 2)
        #expect(outcome.added == [Data(Self.styled)] && !outcome.isLeft)
        #expect(outcome.steps == [.styling(0), .styling(0.5), .saving])
        #expect(outcome.rewrites.count == 1 && outcome.rewrites.first?.look?.changesCopies == true)
    }

    /// The one with the style is added first, so it is what Last Photo shows.
    @Test func alsoSaveUnmodifiedSavesBoth() async throws {
        let outcome = try await Self.save(alsoSaveUnmodified: true)
        #expect(try outcome.result.get().unmodified == .saved(.off))
        #expect(outcome.added == [Data(Self.styled), Data(B.clean)] && !outcome.isLeft)
    }

    /// Only the styled file's signature says so, with the style's name only when that is on.
    @Test(arguments: [false, true])
    func bothAreSignedAndOnlyOneNamesAStyle(namesStyle: Bool) async throws {
        let style = try PhotoSaverStyleTests.style()
        let outcome = try await Self.save(style: style, alsoSaveUnmodified: true, namesStyle: namesStyle, signs: true)
        let saved = try outcome.result.get()
        #expect(saved.signature == .signed && saved.unmodified == .saved(.signed))
        #expect(outcome.signedStyles == [AppliedPictureStyle(name: namesStyle ? style.name : nil), nil])
        let sign = RecordingSaverTests.FakeSigner().copy
        #expect(outcome.added == [Data(sign(Self.styled)), Data(sign(B.clean))] && !outcome.isLeft)
    }

    /// A recording is never lost for its style: without the copy, or with one that doesn't pass its
    /// check, it is saved as it is, once, and says why.
    @Test func aFailedCopySavesTheRecordingUnmodified() async throws {
        let cases: [(Result<[UInt8], RecordingError>?, RecordingStyle)] = [
            (nil, .failed), (.failure(.saveFailed), .failed), (.failure(.storageFull), .noRoom),
            (.success(RecordingSaverTests.located), .failed), (.success([1]), .failed),
        ]
        for (copy, style) in cases {
            for both in [false, true] {
                let outcome = try await Self.save(copy: copy, alsoSaveUnmodified: both, signs: true)
                let saved = try outcome.result.get()
                #expect(saved.style == style && saved.style.isMissing && saved.unmodified == .off)
                #expect(saved.signature == .signed && outcome.signedStyles == [nil])
                #expect(outcome.added.count == 1 && !outcome.isLeft)
                #expect(outcome.steps.contains(.saving))
            }
        }
    }

    /// Fail closed as ever: a recording that doesn't pass its own check isn't saved for want of a style.
    @Test func aRecordingThatFailsItsCheckIsStillNotSaved() async throws {
        let outcome = try await Self.save(RecordingSaverTests.located, copy: .failure(.saveFailed))
        #expect(outcome.result == .failure(.metadataNotAllowed) && outcome.added.isEmpty && !outcome.isLeft)
    }

    /// The styled one is saved, so the save succeeds and says that the other isn't.
    @Test func theUnmodifiedOneMayFail() async throws {
        let outcome = try await Self.save(RecordingSaverTests.located, alsoSaveUnmodified: true)
        let saved = try outcome.result.get()
        #expect(saved.unmodified == .failed && !saved.style.isMissing)
        #expect(outcome.added == [Data(Self.styled)] && !outcome.isLeft)
    }

    /// A library that refuses the first refuses the save.
    @Test func aRefusedAddSavesNothing() async throws {
        let outcome = try await Self.save(alsoSaveUnmodified: true, library: .init(error: .photosAccessDenied))
        #expect(outcome.result == .failure(.photosAccessDenied) && !outcome.isLeft)
    }

    /// Log and RAW video never take a style (decision V9), and neither does an app without styles.
    @Test func whatTakesNoStyleIsSavedAsItIs() async throws {
        for (format, options) in [(VideoFormat.appleLogHEVC, PictureStyleRenderingOptions?.some(PhotoSaverStyleTests.options)), (.standard, nil)] {
            let outcome = try await Self.save(format: format, options: options, alsoSaveUnmodified: true)
            let saved = try outcome.result.get()
            #expect(saved.style == .off && saved.unmodified == .off)
            #expect(outcome.added == [Data(B.clean)] && outcome.rewrites.isEmpty && outcome.steps.isEmpty)
        }
    }

    /// A table that can't be read changes nothing, so the video isn't said to have the style.
    @Test func anUnreadableTableIsAMissingStyle() async throws {
        let unreadable = PictureStyle(
            id: PictureStyleLibraryTests.id(1), name: "A", isEnabled: true, source: PictureStyleTableSource(reading: { .unavailable }))
        let outcome = try await Self.save(style: unreadable)
        #expect(try outcome.result.get().style == .failed)
        #expect(outcome.added == [Data(B.clean)] && outcome.rewrites.isEmpty && !outcome.isLeft)
    }

    /// The copy with the style leaves a time-lapse's extra frames out in the same step.
    @Test func aTimeLapseIsEvenedOutInTheSameCopy() async throws {
        let outcome = try await Self.save(selection: RecordingSaverTests.selection)
        let saved = try outcome.result.get()
        #expect(saved.duration == 0.1 && !saved.isUnevenlySpaced)
        #expect(outcome.rewrites.map(\.selection) == [RecordingSaverTests.selection])
    }

    // MARK: - On a drive

    /// Saves a styled recording on a drive with this much free; returns what the drive holds.
    static func saveOnDrive(
        copy: Result<[UInt8], RecordingError>, freeBytes: Int64?, alsoSaveUnmodified: Bool
    ) async throws -> (saved: SavedRecording, files: [Data], open: Int) {
        let drive = ExternalDrive(id: "ssd", name: "T7", freeBytes: freeBytes)
        let storage = SimulatedExternalStorage(drives: [drive], allowsRenaming: true)
        defer { try? FileManager.default.removeItem(at: storage.root) }
        let url = try await storage.newFile(on: drive.id)
        try Data(B.clean).write(to: url)
        let plan = try #require(
            VideoPlan(
                settings: .neutral, options: [VideoFixture.option(.standard)], app: VideoFixture.app, hasDrive: true,
                microphoneIsAllowed: true))
        var settings = SaveSettings()
        settings.metadata.signsPhotos = false
        settings.pictureStyle = try PhotoSaverStyleTests.style()
        settings.alsoSaveUnmodified = alsoSaveUnmodified
        let saver = RecordingSaver(
            library: RecordingSaverTests.FakeMovieLibrary(), rewriter: RecordingSaverTests.FakeRewriter(nil, styled: copy), signer: nil,
            storage: storage, pictureStyleOptions: PhotoSaverStyleTests.options)
        let saved = try await saver.save(
            RecordedMovie(url: url, duration: 2, byteCount: Int64(B.clean.count)), plan: plan, end: .person, settings: settings,
            details: MovieMetadataPlanTests.plan([], codec: .hevc), to: .drive(drive, clipName: "A")) { _ in }
        let folder = url.deletingLastPathComponent()
        let files = try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted()
            .map { try Data(contentsOf: folder.appendingPathComponent($0)) }
        return (saved, files, storage.openFileCount)
    }

    @Test func aDriveKeepsTheStyledRecordingAndTheOtherWhenAsked() async throws {
        let one = try await Self.saveOnDrive(copy: .success(Self.styled), freeBytes: nil, alsoSaveUnmodified: false)
        #expect(one.files == [Data(Self.styled)] && one.open == 0)
        let both = try await Self.saveOnDrive(copy: .success(Self.styled), freeBytes: nil, alsoSaveUnmodified: true)
        #expect(Set(both.files) == [Data(Self.styled), Data(B.clean)] && both.open == 0)
        #expect(both.saved.unmodified == .saved(.off))
    }

    /// A drive may only fail the write; how much it has free says whether that is why.
    @Test(arguments: [(Int64?.some(1), RecordingStyle.noRoom), (.some(1_000_000), .failed), (nil, .failed)])
    func aDriveWithoutRoomForTheCopy(freeBytes: Int64?, style: RecordingStyle) async throws {
        let outcome = try await Self.saveOnDrive(copy: .failure(.saveFailed), freeBytes: freeBytes, alsoSaveUnmodified: true)
        #expect(outcome.saved.style == style && outcome.files == [Data(B.clean)] && outcome.open == 0)
    }
}
