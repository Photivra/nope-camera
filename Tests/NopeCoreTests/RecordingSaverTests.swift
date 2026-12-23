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

        func sign(
            _ movie: URL, to destination: URL, plan: VideoPlan, progress: @escaping @Sendable (Double) -> Void
        ) async throws(RecordingSigningError) {
            progress(0.5)
            // What was written before the error is left there, as a full disk leaves it.
            try? Data(copy([UInt8]((try? Data(contentsOf: movie)) ?? Data()))).write(to: destination)
            if let error { throw error }
        }
    }

    /// The steps a save reported.
    final class Steps: @unchecked Sendable {
        private let lock = NSLock()
        private var added: [RecordingSaveStep] = []
        var values: [RecordingSaveStep] { lock.withLock { added } }
        func add(_ step: RecordingSaveStep) { lock.withLock { added.append(step) } }
    }

    /// Saves a file with these bytes; returns the result and whether any file is left.
    static func save(
        _ bytes: [UInt8]?, library: FakeMovieLibrary, format: VideoFormat = .appleLogHEVC, signs: Bool = false,
        signer: FakeSigner? = nil, steps: Steps = Steps()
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
        let movie = RecordedMovie(url: url, duration: 2, byteCount: 5)
        let result: Result<SavedRecording, RecordingError>
        do throws(RecordingError) {
            let saver = RecordingSaver(library: library, signer: signer)
            result = .success(
                try await saver.save(movie, plan: plan, end: .person, settings: settings) { steps.add($0) })
        } catch {
            result = .failure(error)
        }
        return (result, try !FileManager.default.contentsOfDirectory(atPath: folder.path).isEmpty)
    }

    /// With signing off the signer isn't asked.
    @Test func aCleanRecordingIsAdded() async throws {
        let library = FakeMovieLibrary(), steps = Steps()
        let (result, isLeft) = try await Self.save(MovieBuilder.clean, library: library, signer: FakeSigner(), steps: steps)
        let saved = try result.get()
        #expect(saved.duration == 2 && saved.byteCount == 5 && saved.end == .person && saved.signature == .off)
        #expect(saved.plan.format == .appleLogHEVC)
        #expect(await library.added == [Data(MovieBuilder.clean)])
        #expect(!isLeft && steps.values.isEmpty)
    }

    @Test func aSignedRecordingIsAddedInsteadOfTheOther() async throws {
        let library = FakeMovieLibrary(), steps = Steps()
        let (result, isLeft) = try await Self.save(
            MovieBuilder.clean, library: library, signs: true, signer: FakeSigner(), steps: steps)
        let signed = Data(FakeSigner().copy(MovieBuilder.clean))
        #expect(await library.added == [signed])
        let saved = try result.get()
        #expect(saved.signature == .signed && saved.byteCount == Int64(signed.count) && saved.duration == 2)
        #expect(!isLeft)
        #expect(steps.values == [.signing(0), .signing(0.5), .saving])
    }

    /// Signing is on and there is no signed copy: the recording itself is saved, and says so.
    @Test(arguments: [(RecordingSigningError.signingFailed, RecordingSignature.failed), (.storageFull, .noRoom)])
    func aRecordingThatCannotBeSignedIsSavedUnsigned(error: RecordingSigningError, signature: RecordingSignature) async throws {
        let library = FakeMovieLibrary(), steps = Steps()
        let (result, isLeft) = try await Self.save(
            MovieBuilder.clean, library: library, signs: true, signer: FakeSigner(error: error), steps: steps)
        let saved = try result.get()
        #expect(saved.signature == signature && saved.signature.isMissing && saved.byteCount == 5)
        #expect(await library.added == [Data(MovieBuilder.clean)])
        #expect(!isLeft && steps.values.last == .saving)
        let none = try await Self.save(MovieBuilder.clean, library: FakeMovieLibrary(), signs: true).result.get()
        #expect(none.signature == .failed, "an app without a signer")
    }

    /// A signed copy that holds anything but the recording and one signature is never saved.
    @Test func aSignedCopyWithAnythingElseIsNotSaved() async throws {
        let box = FakeSigner.box, end = MovieBuilder.ftyp.count
        let copies: [@Sendable ([UInt8]) -> [UInt8]] = [
            { $0 }, { _ in [] }, { $0 + box }, { Array($0[..<end]) + box + box + Array($0[end...]) },
            { Array($0[..<end]) + box + Array($0[end...]) + MovieBuilder.box("uuid", Array(repeating: 1, count: 16)) },
            { _ in MovieBuilder.ftyp + box + MovieBuilder.box("mdat") + MovieBuilder.box("moov", MovieBuilder.picture) },
        ]
        for copy in copies {
            let library = FakeMovieLibrary()
            let (result, isLeft) = try await Self.save(
                MovieBuilder.clean, library: library, signs: true, signer: FakeSigner(copy: copy))
            #expect(try result.get().signature == .failed)
            #expect(await library.added == [Data(MovieBuilder.clean)])
            #expect(!isLeft)
        }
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

    @Test func onlyAMissingSignatureNeedsSaying() {
        #expect(RecordingSignature.allCases.filter(\.isMissing) == [.failed, .noRoom])
    }

    @Test(arguments: [false, true])
    func aFailedAddLeavesNoFile(signs: Bool) async throws {
        let (result, isLeft) = try await Self.save(
            MovieBuilder.clean, library: FakeMovieLibrary(error: .photosAccessDenied), signs: signs, signer: FakeSigner())
        #expect(result == .failure(.photosAccessDenied))
        #expect(!isLeft)
    }
}
