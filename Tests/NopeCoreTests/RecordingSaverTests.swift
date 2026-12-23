import Foundation
import Testing

@testable import NopeCore

/// A recording is checked before it is saved, and its file never stays behind.
struct RecordingSaverTests {
    /// A library that records what the file held when it was added, or fails.
    actor FakeMovieLibrary: MovieLibrary {
        private let error: RecordingError?
        private(set) var added: [Data] = []
        init(error: RecordingError? = nil) { self.error = error }
        func add(_ url: URL) async throws(RecordingError) {
            if let error { throw error }
            added.append((try? Data(contentsOf: url)) ?? Data())
        }
    }

    /// Saves a file with these bytes; returns the result and whether the file is left.
    static func save(
        _ bytes: [UInt8]?, library: FakeMovieLibrary, format: VideoFormat = .appleLogHEVC, signs: Bool = false
    ) async throws -> (result: Result<SavedRecording, RecordingError>, isLeft: Bool) {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).mov")
        if let bytes { try Data(bytes).write(to: url) }
        let plan = try #require(
            VideoPlan(
                settings: .neutral, options: [VideoFixture.option(format)], app: VideoFixture.app, hasDrive: false,
                microphoneIsAllowed: true))
        var settings = SaveSettings()
        settings.metadata.signsPhotos = signs
        let movie = RecordedMovie(url: url, duration: 2, byteCount: 5)
        let result: Result<SavedRecording, RecordingError>
        do throws(RecordingError) {
            result = .success(
                try await RecordingSaver(library: library).save(movie, plan: plan, end: .person, settings: settings))
        } catch {
            result = .failure(error)
        }
        return (result, FileManager.default.fileExists(atPath: url.path))
    }

    @Test(arguments: [(false, RecordingSignature.off), (true, .failed)])
    func aCleanRecordingIsAdded(signs: Bool, signature: RecordingSignature) async throws {
        let library = FakeMovieLibrary()
        let (result, isLeft) = try await Self.save(MovieBuilder.clean, library: library, signs: signs)
        let saved = try result.get()
        #expect(saved.duration == 2 && saved.byteCount == 5 && saved.end == .person && saved.signature == signature)
        #expect(saved.plan.format == .appleLogHEVC)
        #expect(await library.added == [Data(MovieBuilder.clean)])
        #expect(!isLeft)
    }

    /// A location, another codec, or a file that can't be read is never added.
    @Test func anythingElseIsNotSaved() async throws {
        let located = MovieBuilder.movie(
            MovieBuilder.header("mvhd"), MovieBuilder.picture,
            MovieBuilder.metadata([("com.apple.quicktime.location.ISO6709", "+1+1/")]))
        let cases: [([UInt8]?, VideoFormat)] = [
            (located, .appleLogHEVC), (MovieBuilder.clean, .appleLogProRes), ([1, 2, 3], .appleLogHEVC), (nil, .appleLogHEVC),
        ]
        for (bytes, format) in cases {
            let library = FakeMovieLibrary()
            let (result, isLeft) = try await Self.save(bytes, library: library, format: format)
            #expect(result == .failure(.metadataNotAllowed))
            #expect(await library.added.isEmpty)
            #expect(!isLeft)
        }
    }

    @Test func aFailedAddLeavesNoFile() async throws {
        let (result, isLeft) = try await Self.save(
            MovieBuilder.clean, library: FakeMovieLibrary(error: .photosAccessDenied))
        #expect(result == .failure(.photosAccessDenied))
        #expect(!isLeft)
    }
}
