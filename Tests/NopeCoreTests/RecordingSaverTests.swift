import Foundation
import Testing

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
        func rewrite(_ source: URL, as rewrite: MovieRewrite) async throws(RecordingError) -> URL {
            rewrites.append(rewrite)
            guard let bytes else { throw .storageFull }
            let url = RecordingSaverTests.newURL()
            _ = FileManager.default.createFile(atPath: url.path, contents: Data(bytes))
            copies.append(url)
            return url
        }
    }

    static func newURL() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).mov")
    }

    /// Saves a file with these bytes; returns the result and whether the file is left.
    static func save(
        _ bytes: [UInt8]?, library: FakeMovieLibrary, rewriter: FakeRewriter? = nil, format: VideoFormat = .appleLogHEVC,
        signs: Bool = false, items: Set<MetadataItem> = [], timecode: MovieTimecode? = nil
    ) async throws -> (result: Result<SavedRecording, RecordingError>, isLeft: Bool) {
        let url = newURL()
        if let bytes { try Data(bytes).write(to: url) }
        let plan = try #require(
            VideoPlan(
                settings: .neutral, options: [VideoFixture.option(format)], app: VideoFixture.app, hasDrive: false,
                microphoneIsAllowed: true))
        var settings = SaveSettings()
        settings.metadata.signsPhotos = signs
        var details = MovieMetadataPlanTests.plan(items, codec: format.codec)
        details.timecode = timecode
        let movie = RecordedMovie(url: url, duration: 2, byteCount: 5)
        let result: Result<SavedRecording, RecordingError>
        do throws(RecordingError) {
            let saver = RecordingSaver(library: library, rewriter: rewriter)
            result = .success(try await saver.save(movie, plan: plan, end: .person, settings: settings, details: details))
        } catch {
            result = .failure(error)
        }
        return (result, FileManager.default.fileExists(atPath: url.path))
    }

    /// A clean movie with its creation date.
    static func dated(_ text: String) -> [UInt8] {
        B.movie(B.header("mvhd"), B.picture, B.metadata([("com.apple.quicktime.creationdate", text)]))
    }
    static let located = B.movie(
        B.header("mvhd"), B.picture, B.metadata([("com.apple.quicktime.location.ISO6709", "+1+1/")]))

    @Test(arguments: [(false, RecordingSignature.off), (true, .failed)])
    func aCleanRecordingIsAddedAsItIs(signs: Bool, signature: RecordingSignature) async throws {
        let library = FakeMovieLibrary()
        let rewriter = FakeRewriter(nil)
        let (result, isLeft) = try await Self.save(B.clean, library: library, rewriter: rewriter, signs: signs)
        let saved = try result.get()
        #expect(saved.duration == 2 && saved.byteCount == Int64(B.clean.count) && saved.end == .person)
        #expect(saved.signature == signature && !saved.isMissingTimecode)
        #expect(saved.plan.format == .appleLogHEVC)
        #expect(await library.added == [Data(B.clean)])
        #expect(await library.names.first?.count == 12, "a random name and .mov")
        #expect(await rewriter.rewrites.isEmpty)
        #expect(!isLeft)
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
            (Self.located, .appleLogHEVC), (B.clean, .appleLogProRes), ([1, 2, 3], .appleLogHEVC), (nil, .appleLogHEVC),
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

    @Test func aFailedAddLeavesNoFile() async throws {
        for (bytes, rewriter) in [(B.clean, FakeRewriter(nil)), (Self.located, FakeRewriter(B.clean))] {
            let (result, isLeft) = try await Self.save(
                bytes, library: FakeMovieLibrary(error: .photosAccessDenied), rewriter: rewriter)
            #expect(result == .failure(.photosAccessDenied))
            #expect(await rewriter.copies.allSatisfy { !FileManager.default.fileExists(atPath: $0.path) })
            #expect(!isLeft)
        }
    }
}
