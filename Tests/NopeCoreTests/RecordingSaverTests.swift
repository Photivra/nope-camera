import Foundation
import Testing
import os

@testable import NopeCore

/// A recording is made to hold only what its details allow before it is saved, and none of its
/// files stays behind.
struct RecordingSaverTests {
    typealias B = MovieBuilder

    /// A library that records what each file held when it was added, or fails.
    actor FakeMovieLibrary: MovieLibrary {
        private let error: RecordingError?
        private(set) var added: [Data] = []
        private(set) var names: [String] = []
        init(error: RecordingError? = nil) { self.error = error }
        func add(_ url: URL, named fileName: String) async throws(RecordingError) {
            if let error { throw error }
            added.append((try? Data(contentsOf: url)) ?? Data())
            names.append(fileName)
        }
    }

    /// A rewriter that writes the bytes a test gives it, or fails without them.
    actor FakeRewriter: MovieRewriting {
        private let bytes: [UInt8]?
        private(set) var rewrites: [MovieRewrite] = []
        private(set) var copies: [URL] = []
        init(_ bytes: [UInt8]?) { self.bytes = bytes }
        func rewrite(_ source: URL, to target: URL, as rewrite: MovieRewrite) async throws(RecordingError) {
            rewrites.append(rewrite)
            guard let bytes else { throw .storageFull }
            _ = FileManager.default.createFile(atPath: target.path, contents: Data(bytes))
            copies.append(target)
        }
    }

    /// A signer that writes a copy with a box after `ftyp`, or something else, or fails.
    struct FakeSigner: RecordingSigning {
        /// What the copy is, from the recording's bytes.
        var copy: @Sendable ([UInt8]) -> [UInt8] = { bytes in
            let end = MovieBuilder.ftyp.count
            return Array(bytes[..<end]) + FakeSigner.box + Array(bytes[end...])
        }
        var error: RecordingSigningError?
        /// The box a signature adds.
        static let box = MovieBuilder.box(
            "uuid", [0xD8, 0xFE, 0xC3, 0xD6, 0x1B, 0x0E, 0x48, 0x3C, 0x92, 0x97, 0x58, 0x28, 0x87, 0x7E, 0xC4, 0x81], [1, 2, 3])

        /// The picture style each signature was told of.
        let styles = Log<AppliedPictureStyle?>()

        func sign(
            _ movie: URL, to destination: URL, plan: VideoPlan, pictureStyle: AppliedPictureStyle?,
            progress: @escaping @Sendable (Double) -> Void
        ) async throws(RecordingSigningError) {
            styles.add(pictureStyle)
            progress(0.5)
            // What was written before the error is left there, as a full disk leaves it.
            try? Data(copy([UInt8]((try? Data(contentsOf: movie)) ?? Data()))).write(to: destination)
            if let error { throw error }
        }
    }

    /// What a test records, in order.
    final class Log<Value: Sendable>: @unchecked Sendable {
        private let lock = NSLock()
        private var added: [Value] = []
        var values: [Value] { lock.withLock { added } }
        func add(_ value: Value) { lock.withLock { added.append(value) } }
    }
    /// The steps a save reported.
    typealias Steps = Log<RecordingSaveStep>

    /// The unmodified recording beside one with a picture style.
    enum Beside {
        case none, failed
        /// One that holds these bytes.
        case file([UInt8])

        /// What the camera reports of it, after its file is written.
        func written(to url: URL, selection: MovieFrameSelection? = nil) throws -> UnmodifiedMovie {
            switch self {
            case .none: return .none
            case .failed: return .failed
            case .file(let bytes):
                try Data(bytes).write(to: url)
                return .recorded(url, selection: selection)
            }
        }
    }

    /// Saves a file with these bytes; returns the result and whether any file is left.
    static func save(
        _ bytes: [UInt8]?, library: FakeMovieLibrary, rewriter: FakeRewriter? = nil, format: VideoFormat = .standard,
        signs: Bool = false, signer: FakeSigner? = nil, steps: Steps = Steps(), items: Set<MetadataItem> = [],
        timecode: MovieTimecode? = nil, selection: MovieFrameSelection? = nil, pictures: MoviePictures? = nil,
        hasLook: Bool = false, beside: Beside = .none, options: MovieMetadataOptions = MovieMetadataPlanTests.options(),
        change: (inout SaveSettings) -> Void = { _ in }, keeps: (@Sendable ([HeldDetail]) async -> Bool)? = nil
    ) async throws -> (result: Result<SavedRecording, RecordingError>, isLeft: Bool) {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("a.mov")
        if let bytes { try Data(bytes).write(to: url) }
        let plan = try #require(
            VideoPlan(
                settings: .neutral, options: [VideoFixture.option(format)], app: VideoFixture.app, hasDrive: false,
                microphoneIsAllowed: true))
        var settings = SaveSettings()
        settings.metadata.signsPhotos = signs
        change(&settings)
        var details = MovieMetadataPlanTests.plan(items, options: options, codec: format.codec)
        details.timecode = timecode
        let second = folder.appendingPathComponent("b.mov")
        let movie = RecordedMovie(
            url: url, duration: 2, byteCount: 5, selection: selection, hasLook: hasLook,
            unmodified: try beside.written(to: second, selection: selection))
        let result: Result<SavedRecording, RecordingError>
        do throws(RecordingError) {
            let saver = RecordingSaver(
                library: library, rewriter: rewriter, signer: signer, pictures: pictures)
            result = .success(
                try await saver.save(
                    movie, plan: plan, end: .person, settings: settings, details: details, to: .photos, keeps: keeps,
                    progress: { steps.add($0) }))
        } catch {
            result = .failure(error)
        }
        return (result, try !FileManager.default.contentsOfDirectory(atPath: folder.path).isEmpty)
    }

    /// A clean movie whose headers hold a time, as iOS writes them.
    static func timed(_ time: Int, _ more: [UInt8] = []) -> [UInt8] {
        B.movie(B.header("mvhd", created: time, modified: time), B.track("vide", entry: B.videoEntry(), dated: time), more)
    }

    /// The headers' times alone need no copy: they are set to zero, unless both of their switches are
    /// on. The same goes for the times in a copy made for another reason.
    @Test func theHeadersTimesAreBlankedUnlessTheDateIsKept() async throws {
        let zero = Data(Self.timed(0)), time = 3_900_000_000
        for items: Set<MetadataItem> in [[], [.dateAndTime], [.timeZone]] {
            let library = FakeMovieLibrary(), rewriter = FakeRewriter(nil)
            _ = try await Self.save(Self.timed(time), library: library, rewriter: rewriter, items: items).result.get()
            #expect(await library.added == [zero])
            #expect(await rewriter.rewrites.isEmpty)
        }
        let kept = FakeMovieLibrary()
        _ = try await Self.save(Self.timed(time), library: kept, items: [.dateAndTime, .timeZone]).result.get()
        #expect(await kept.added == [Data(Self.timed(time))])

        let copied = FakeMovieLibrary()
        _ = try await Self.save(Self.located, library: copied, rewriter: FakeRewriter(Self.timed(time))).result.get()
        #expect(await copied.added == [zero])
    }

    /// Nothing is written into a file that holds anything else it may not: it isn't saved either.
    @Test func aFileWithMoreThanTimesIsRefused() async throws {
        let library = FakeMovieLibrary()
        let more = B.metadata([("com.apple.quicktime.location.ISO6709", "+1+1/")])
        let (result, isLeft) = try await Self.save(Self.timed(5, more), library: library)
        #expect(result == .failure(.metadataNotAllowed) && !isLeft)
        #expect(await library.added.isEmpty)
    }

    /// A clean movie with its creation date.
    static func dated(_ text: String) -> [UInt8] {
        B.movie(B.header("mvhd"), B.picture, B.metadata([("com.apple.quicktime.creationdate", text)]))
    }
    static let located = B.movie(
        B.header("mvhd"), B.picture, B.metadata([("com.apple.quicktime.location.ISO6709", "+1+1/")]))

    /// With signing off the signer isn't asked.
    @Test func aCleanRecordingIsAddedAsItIs() async throws {
        let library = FakeMovieLibrary(), steps = Steps()
        let rewriter = FakeRewriter(nil)
        let (result, isLeft) = try await Self.save(B.clean, library: library, rewriter: rewriter, signer: FakeSigner(), steps: steps)
        let saved = try result.get()
        #expect(saved.duration == 2 && saved.byteCount == Int64(B.clean.count) && saved.end == .person)
        #expect(saved.signature == .off && !saved.isMissingTimecode)
        #expect(saved.plan.format == .standard)
        #expect(await library.added == [Data(B.clean)])
        #expect(await library.names.first?.count == 12, "a random name and .mov")
        #expect(await rewriter.rewrites.isEmpty)
        #expect(!isLeft && steps.values.isEmpty)
    }

    /// The date a file keeps names it.
    @Test func aDatedRecordingIsNamedByItsDate() async throws {
        let library = FakeMovieLibrary()
        _ = try await Self.save(Self.dated("2026-12-23T14:03:07"), library: library, items: [.dateAndTime]).result.get()
        #expect(await library.names == ["2026-12-23 14.03.07.mov"])
    }

    /// What isn't allowed, or isn't the app's text, is removed by a copy, which alone is saved.
    @Test func aCopyReplacesWhatIsNotAllowed() async throws {
        for bytes in [Self.located, Self.dated("2001-01-01T00:00:00")] {
            let library = FakeMovieLibrary()
            let rewriter = FakeRewriter(B.clean)
            let (result, isLeft) = try await Self.save(bytes, library: library, rewriter: rewriter, items: [.dateAndTime])
            #expect(try result.get().byteCount == Int64(B.clean.count))
            #expect(await library.added == [Data(B.clean)])
            #expect(await rewriter.rewrites.map(\.keptKeys) == [["com.apple.quicktime.creationdate"]])
            #expect(await rewriter.rewrites.first?.items.map(\.text) == ["2026-12-23T14:03:07"])
            #expect(await rewriter.copies.allSatisfy { !FileManager.default.fileExists(atPath: $0.path) })
            #expect(!isLeft)
        }
    }

    /// A location, another codec, or a file that can't be read is never added, and neither is a
    /// copy that still holds it.
    @Test func anythingElseIsNotSaved() async throws {
        let cases: [([UInt8]?, VideoFormat)] = [
            (Self.located, .standard), (B.clean, .appleLogProRes), ([1, 2, 3], .standard), (nil, .standard),
        ]
        for (bytes, format) in cases {
            for rewriter in [nil, FakeRewriter(nil), FakeRewriter(Self.located)] {
                let library = FakeMovieLibrary()
                let (result, isLeft) = try await Self.save(bytes, library: library, rewriter: rewriter, format: format)
                #expect(result == .failure(.metadataNotAllowed))
                #expect(await library.added.isEmpty)
                #expect(await rewriter?.copies.allSatisfy { !FileManager.default.fileExists(atPath: $0.path) } ?? true)
                #expect(!isLeft)
            }
        }
    }

    // MARK: - An automatic time-lapse

    static let selection = MovieFrameSelection(frames: [0, 2, 4], playbackRate: 30)

    /// A recording that would pass is still copied, to leave its extra frames out.
    @Test func anAutomaticTimeLapseIsCopiedWithTheFramesItKeeps() async throws {
        let library = FakeMovieLibrary(), rewriter = FakeRewriter(B.clean)
        let (result, isLeft) = try await Self.save(B.clean, library: library, rewriter: rewriter, selection: Self.selection)
        let saved = try result.get()
        #expect(saved.duration == 0.1 && !saved.isUnevenlySpaced && !saved.isMissingTimecode)
        #expect(await rewriter.rewrites.map(\.selection) == [Self.selection])
        #expect(await library.added.count == 1 && !isLeft)
    }

    /// It isn't lost when the copy can't be made or doesn't pass: every frame is saved, and it says so.
    @Test func aTimeLapseThatCannotBeCopiedIsSavedWithEveryFrame() async throws {
        for rewriter in [nil, FakeRewriter(nil), FakeRewriter(Self.located)] {
            for timecode in [nil, MovieTimecode(frameNumber: 0, frameRate: 30)] {
                let library = FakeMovieLibrary()
                let (result, isLeft) = try await Self.save(
                    B.clean, library: library, rewriter: rewriter, timecode: timecode, selection: Self.selection)
                let saved = try result.get()
                #expect(saved.duration == 2 && saved.isUnevenlySpaced && saved.isMissingTimecode == (timecode != nil))
                #expect(await library.added == [Data(B.clean)])
                #expect(!isLeft)
            }
        }
    }

    // MARK: - Signing

    @Test func aSignedRecordingIsAddedInsteadOfTheOther() async throws {
        let library = FakeMovieLibrary(), steps = Steps()
        let (result, isLeft) = try await Self.save(
            B.clean, library: library, signs: true, signer: FakeSigner(), steps: steps)
        let signed = Data(FakeSigner().copy(B.clean))
        #expect(await library.added == [signed])
        let saved = try result.get()
        #expect(saved.signature == .signed && saved.byteCount == Int64(signed.count) && saved.duration == 2)
        #expect(!isLeft)
        #expect(steps.values == [.signing(0), .signing(0.5), .saving])
        #expect(await library.names.first?.hasSuffix(".mov") == true)
    }

    /// What is signed is the file without the details that are off.
    @Test func theCheckedCopyIsWhatIsSigned() async throws {
        let library = FakeMovieLibrary(), checked = B.clean
        let (result, isLeft) = try await Self.save(
            Self.located, library: library, rewriter: FakeRewriter(checked), signs: true, signer: FakeSigner())
        #expect(await library.added == [Data(FakeSigner().copy(checked))])
        #expect(try result.get().signature == .signed && !isLeft)
    }

    /// The fake signer doesn't move the places of the media, so the copy's timecode is read from
    /// the wrong bytes: the read-back finds that too.
    @Test func aCopyWhoseMediaIsElsewhereIsNotSaved() async throws {
        let library = FakeMovieLibrary(), timed = B.movie(startingAt: 5)
        let (result, isLeft) = try await Self.save(
            timed, library: library, signs: true, signer: FakeSigner(), timecode: Self.timecode)
        #expect(await library.added == [Data(timed)])
        #expect(try result.get().signature == .failed && !isLeft)
    }

    /// Signing is on and there is no signed copy: the recording itself is saved, and says so.
    @Test(arguments: [(RecordingSigningError.signingFailed, RecordingSignature.failed), (.storageFull, .noRoom)])
    func aRecordingThatCannotBeSignedIsSavedUnsigned(error: RecordingSigningError, signature: RecordingSignature) async throws {
        let library = FakeMovieLibrary(), steps = Steps()
        let (result, isLeft) = try await Self.save(
            B.clean, library: library, signs: true, signer: FakeSigner(error: error), steps: steps)
        let saved = try result.get()
        #expect(saved.signature == signature && saved.signature.isMissing && saved.byteCount == Int64(B.clean.count))
        #expect(await library.added == [Data(B.clean)])
        #expect(!isLeft && steps.values.last == .saving)
        let none = try await Self.save(B.clean, library: FakeMovieLibrary(), signs: true).result.get()
        #expect(none.signature == .failed, "an app without a signer")
    }

    /// A signed copy that holds anything but the recording and one signature is never saved.
    @Test func aSignedCopyWithAnythingElseIsNotSaved() async throws {
        let box = FakeSigner.box, end = B.ftyp.count
        let copies: [@Sendable ([UInt8]) -> [UInt8]] = [
            { $0 }, { _ in [] }, { $0 + box }, { Array($0[..<end]) + box + box + Array($0[end...]) },
            { Array($0[..<end]) + box + Array($0[end...]) + B.box("uuid", Array(repeating: 1, count: 16)) },
            { _ in B.ftyp + box + B.box("mdat") + B.box("moov", B.picture) },
        ]
        for copy in copies {
            let library = FakeMovieLibrary()
            let (result, isLeft) = try await Self.save(
                B.clean, library: library, signs: true, signer: FakeSigner(copy: copy))
            #expect(try result.get().signature == .failed)
            #expect(await library.added == [Data(B.clean)])
            #expect(!isLeft)
        }
    }

    @Test func onlyAMissingSignatureNeedsSaying() {
        #expect(RecordingSignature.allCases.filter(\.isMissing) == [.failed, .noRoom])
    }

    // MARK: - Timecode

    static let timecode = MovieTimecode(frameNumber: 5, frameRate: 30)

    @Test func aTimecodeIsAddedByTheCopy() async throws {
        let library = FakeMovieLibrary()
        let rewriter = FakeRewriter(B.movie(startingAt: 5))
        let saved = try await Self.save(B.clean, library: library, rewriter: rewriter, timecode: Self.timecode).result.get()
        #expect(!saved.isMissingTimecode)
        #expect(await library.added == [Data(B.movie(startingAt: 5))])
        #expect(await rewriter.rewrites.map(\.timecode) == [Self.timecode])
    }

    /// A recording is never lost for its timecode: without a copy, or with a wrong one, it is saved
    /// without and says so.
    @Test func aRecordingWithoutItsTimecodeIsStillSaved() async throws {
        for rewriter in [nil, FakeRewriter(nil), FakeRewriter(B.movie(startingAt: 6))] {
            let library = FakeMovieLibrary()
            let (result, isLeft) = try await Self.save(B.clean, library: library, rewriter: rewriter, timecode: Self.timecode)
            #expect(try result.get().isMissingTimecode)
            #expect(await library.added == [Data(B.clean)])
            #expect(!isLeft)
        }
        // Never one with something else in it.
        let (result, _) = try await Self.save(Self.located, library: FakeMovieLibrary(), timecode: Self.timecode)
        #expect(result == .failure(.metadataNotAllowed))
    }

    @Test(arguments: [false, true])
    func aFailedAddLeavesNoFile(signs: Bool) async throws {
        for (bytes, rewriter) in [(B.clean, FakeRewriter(nil)), (Self.located, FakeRewriter(B.clean))] {
            let (result, isLeft) = try await Self.save(
                bytes, library: FakeMovieLibrary(error: .photosAccessDenied), rewriter: rewriter, signs: signs, signer: FakeSigner())
            #expect(result == .failure(.photosAccessDenied))
            #expect(await rewriter.copies.allSatisfy { !FileManager.default.fileExists(atPath: $0.path) })
            #expect(!isLeft)
        }
    }

    // MARK: - On a drive

    /// Saves a recording that is on a drive; returns the result, the drive's files afterwards and the
    /// files still open.
    static func saveOnDrive(
        _ bytes: [UInt8], clipName: String? = nil, rewriter: FakeRewriter? = nil, signs: Bool = false,
        signer: FakeSigner? = FakeSigner(), allowsRenaming: Bool = true, items: Set<MetadataItem> = [],
        selection: MovieFrameSelection? = nil
    ) async throws -> (result: Result<SavedRecording, RecordingError>, files: [String: Data], open: Int) {
        let drive = ExternalDriveTests.drive
        let storage = SimulatedExternalStorage(drives: [drive], allowsRenaming: allowsRenaming)
        defer { try? FileManager.default.removeItem(at: storage.root) }
        let url = try await storage.newFile(on: drive.id)
        try Data(bytes).write(to: url)
        let plan = try #require(
            VideoPlan(
                settings: .neutral, options: [VideoFixture.option(.standard)], app: VideoFixture.app, hasDrive: true,
                microphoneIsAllowed: true))
        var settings = SaveSettings()
        settings.metadata.signsPhotos = signs
        let library = FakeMovieLibrary()
        let saver = RecordingSaver(library: library, rewriter: rewriter, signer: signer, storage: storage)
        let result: Result<SavedRecording, RecordingError>
        do throws(RecordingError) {
            result = .success(
                try await saver.save(
                    RecordedMovie(url: url, duration: 2, byteCount: 5, selection: selection), plan: plan, end: .person,
                    settings: settings,
                    details: MovieMetadataPlanTests.plan(items, codec: .hevc), to: .drive(drive, clipName: clipName)) { _ in })
        } catch {
            result = .failure(error)
        }
        #expect(await library.added.isEmpty, "never in Photos")
        let folder = url.deletingLastPathComponent()
        var files: [String: Data] = [:]
        for name in try FileManager.default.contentsOfDirectory(atPath: folder.path) {
            files[name] = try Data(contentsOf: folder.appendingPathComponent(name))
        }
        return (result, files, storage.openFileCount)
    }

    @Test func aRecordingOnADriveStaysThere() async throws {
        let named = try await Self.saveOnDrive(B.clean, clipName: "Kitchen_T1")
        #expect(named.files == ["Kitchen_T1.mov": Data(B.clean)] && named.open == 0)
        #expect(
            try named.result.get().place
                == .drive(ExternalDriveTests.drive, fileName: "Kitchen_T1.mov", clipName: "Kitchen_T1"))
        let dated = try await Self.saveOnDrive(Self.dated("2026-12-23T14:03:07"), items: [.dateAndTime])
        #expect(Array(dated.files.keys) == ["2026-12-23 14.03.07.mov"])
        let refused = try await Self.saveOnDrive(B.clean, clipName: "Kitchen_T1", allowsRenaming: false)
        #expect(refused.files == ["IMG_0001.MOV": Data(B.clean)] && refused.open == 0)
        #expect(try refused.result.get().place.isMissingClipName)
    }

    /// The copies are made on the drive, and only the last one is left there.
    @Test func copiesOnADriveReplaceTheRecording() async throws {
        let copied = try await Self.saveOnDrive(Self.located, clipName: "A", rewriter: FakeRewriter(B.clean))
        #expect(copied.files == ["A.mov": Data(B.clean)] && copied.open == 0)
        let signed = try await Self.saveOnDrive(Self.located, clipName: "A", rewriter: FakeRewriter(B.clean), signs: true)
        #expect(signed.files == ["A.mov": Data(FakeSigner().copy(B.clean))] && signed.open == 0)
        #expect(try signed.result.get().signature == .signed)
        let unsigned = try await Self.saveOnDrive(
            B.clean, clipName: "A", signs: true, signer: FakeSigner(error: .storageFull))
        #expect(unsigned.files == ["A.mov": Data(B.clean)] && unsigned.open == 0)
        #expect(try unsigned.result.get().signature == .noRoom)
    }

    /// A drive that gives no file for the signed copy is full only when it says so.
    @Test(arguments: [(Int64?.some(1), RecordingSignature.noRoom), (.some(1_000_000), .failed), (nil, .failed)])
    func aDriveWithoutAFileForTheSignedCopy(freeBytes: Int64?, signature: RecordingSignature) async throws {
        let drive = ExternalDrive(id: "ssd", name: "T7", freeBytes: freeBytes)
        let storage = OneFileStorage(drive)
        defer { try? FileManager.default.removeItem(at: storage.base.root) }
        let url = try await storage.newFile(on: drive.id)
        try Data(B.clean).write(to: url)
        let plan = try #require(
            VideoPlan(
                settings: .neutral, options: [VideoFixture.option(.standard)], app: VideoFixture.app, hasDrive: true,
                microphoneIsAllowed: true))
        var settings = SaveSettings()
        settings.metadata.signsPhotos = true
        let saver = RecordingSaver(library: FakeMovieLibrary(), rewriter: nil, signer: FakeSigner(), storage: storage)
        let saved = try await saver.save(
            RecordedMovie(url: url, duration: 2, byteCount: 5), plan: plan, end: .person, settings: settings,
            details: MovieMetadataPlanTests.plan([], codec: .hevc), to: .drive(drive, clipName: "A")) { _ in }
        #expect(saved.signature == signature && saved.byteCount == Int64(B.clean.count))
        #expect(storage.base.openFileCount == 0)
    }

    /// An automatic time-lapse is evened out on the drive, or kept there with every frame.
    @Test func aTimeLapseOnADriveIsEvenedOutThere() async throws {
        for (rewriter, isUneven) in [(FakeRewriter(Self.dated("2026-12-23T14:03:07")), false), (FakeRewriter(nil), true)] {
            let (result, files, open) = try await Self.saveOnDrive(
                B.clean, clipName: "A", rewriter: rewriter, items: [.dateAndTime], selection: Self.selection)
            #expect(files == ["A.mov": isUneven ? Data(B.clean) : Data(Self.dated("2026-12-23T14:03:07"))] && open == 0)
            let saved = try result.get()
            #expect(saved.isUnevenlySpaced == isUneven && saved.duration == (isUneven ? 2 : 0.1))
            #expect(saved.place.savedClipName == "A")
        }
    }

    /// Fail closed on a drive too: what can't be checked doesn't stay.
    @Test func aRecordingThatFailsItsCheckIsDeletedFromTheDrive() async throws {
        for rewriter in [nil, FakeRewriter(nil), FakeRewriter(Self.located)] {
            let (result, files, open) = try await Self.saveOnDrive(Self.located, rewriter: rewriter)
            #expect(result == .failure(.metadataNotAllowed))
            #expect(files.isEmpty && open == 0)
        }
    }

    @Test func aDriveNeedsStorage() async throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let second = url.appendingPathExtension("mov")
        for file in [url, second] { try Data(B.clean).write(to: file) }
        let plan = try #require(
            VideoPlan(
                settings: .neutral, options: [VideoFixture.option(.standard)], app: VideoFixture.app, hasDrive: true,
                microphoneIsAllowed: true))
        let saver = RecordingSaver(library: FakeMovieLibrary(), rewriter: nil, signer: nil)
        await #expect(throws: RecordingError.savingUnavailable) {
            try await saver.save(
                RecordedMovie(url: url, duration: 1, byteCount: 1, hasLook: true, unmodified: .recorded(second, selection: nil)), plan: plan, end: .person, settings: SaveSettings(),
                details: MovieMetadataPlanTests.plan([]), to: .drive(ExternalDriveTests.drive, clipName: nil)) { _ in }
        }
        for file in [url, second] { #expect(!FileManager.default.fileExists(atPath: file.path)) }
    }
}

/// A drive that gives the recording's file and then no other, as one without room may.
struct OneFileStorage: ExternalStorage {
    let base: SimulatedExternalStorage
    /// The files asked for so far.
    private let asked = OSAllocatedUnfairLock(initialState: 0)

    init(_ drive: ExternalDrive) { base = SimulatedExternalStorage(drives: [drive]) }

    var isSupported: Bool { base.isSupported }
    func changes() -> AsyncStream<Void> { base.changes() }
    func access() async -> DriveAccess { await base.access() }
    func requestAccess() async -> DriveAccess { await base.requestAccess() }
    func drives() async -> [ExternalDrive] { await base.drives() }
    func newFile(on driveID: String) async throws(RecordingError) -> URL {
        let count = asked.withLock { $0 += 1; return $0 }
        guard count == 1 else { throw .startFailed }
        return try await base.newFile(on: driveID)
    }
    func finish(_ file: URL, named name: String) async -> String { await base.finish(file, named: name) }
    func append(_ suffix: String, toNamesOf fileNames: [String], on driveID: String) async throws(RecordingError) -> [String] {
        try await base.append(suffix, toNamesOf: fileNames, on: driveID)
    }
    func newFiles(on driveID: String, extensions: [String]) async throws(RecordingError) -> [URL] {
        try await base.newFiles(on: driveID, extensions: extensions)
    }
    func finish(_ files: [URL], named name: String) async -> [String] { await base.finish(files, named: name) }
    func discard(_ file: URL) { base.discard(file) }
    func leave(_ file: URL) { base.leave(file) }
}
