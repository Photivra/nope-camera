import C2PA
import Foundation
import Testing

@_spi(NopeInternals) import NopeCore
@_spi(NopeInternals) @testable import NopeSigning

/// A recording signed from file to file, and what its manifest says.
@Suite(.timeLimit(.minutes(1)))
struct RecordingSigningTests {
    static let mediaType = ContentCredentialsManifest.recordingMediaType

    static func signer(_ provider: any SigningKeyProvider = SimulatorSoftwareKeyProvider()) -> ContentCredentialsSigner {
        ContentCredentialsSigner(
            keyProvider: provider, generator: ClaimGenerator(name: TestBrand.signerName, version: "1.3.0"),
            certificateName: TestBrand.certificateName)
    }

    /// A new folder, deleted afterwards, with the recording in it.
    static func withRecording<Result>(
        _ bytes: [UInt8], _ body: (_ movie: URL, _ copy: URL) async throws -> Result
    ) async throws -> Result {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let movie = folder.appendingPathComponent("a.mov")
        try Data(bytes).write(to: movie)
        return try await body(movie, folder.appendingPathComponent("b.mov"))
    }

    static func sign(
        _ bytes: [UInt8] = FixtureMovie.movie(), _ format: VideoFormat = .appleLogProRes, stabilization: VideoStabilization = .off,
        pictureStyle: AppliedPictureStyle? = nil, with signer: ContentCredentialsSigner = signer()
    ) async throws -> Data {
        try await withRecording(bytes) { movie, copy in
            try await signer.sign(movie, to: copy, plan: FixtureMovie.plan(format, stabilization: stabilization), pictureStyle: pictureStyle) { _ in }
            #expect(try Data(contentsOf: movie) == Data(bytes), "the recording isn't changed")
            #expect(try FileManager.default.contentsOfDirectory(atPath: movie.deletingLastPathComponent().path).count == 2)
            return try Data(contentsOf: copy)
        }
    }

    @Test(arguments: VideoFormat.allCases)
    func aSignedRecordingIsValidAndStillPlays(format: VideoFormat) async throws {
        let signed = try await Self.sign(FixtureMovie.movie(width: format == .standard ? 8 : 4), format)
        let report = Report(try validate(signed, mediaType: Self.mediaType))
        #expect(report.codes("success").contains("claimSignature.validated"))
        #expect(report.codes("success").contains("assertion.bmffHash.match"))
        // No trusted authority vouches for the anonymous certificate; nothing else may be wrong.
        #expect(report.codes("failure").allSatisfy { $0 == "signingCredential.untrusted" })
        let places = FixtureMovie.places(in: [UInt8](signed))
        for (place, chunk) in zip(places, FixtureMovie.chunks) {
            #expect(Array(signed[place..<place + chunk.count]) == chunk)
        }
    }

    /// The signature adds one box after `ftyp`, and no time, place, device or picture.
    @Test func theCopyHoldsTheRecordingAndOneBox() async throws {
        let bytes = FixtureMovie.movie()
        let signed = try await Self.sign(bytes)
        let before = MovieInventory(reading: MovieData(bytes)), after = MovieInventory(reading: MovieData([UInt8](signed)))
        #expect(before.problems.isEmpty && after.problems.isEmpty)
        #expect(after.boxes == [before.boxes[0], "uuid:d8fec3d61b0e483c92975828877ec481"] + before.boxes[1...])
        let manifest = Report(try validate(signed, mediaType: Self.mediaType)).manifest
        #expect(manifest["thumbnail"] == nil && manifest["title"] == nil)
        #expect((manifest["ingredients"] as? [Any] ?? []).isEmpty)
        #expect((manifest["signature_info"] as? [String: Any])?["time"] == nil)
        let labels = (manifest["assertions"] as? [[String: Any]] ?? []).compactMap { $0["label"] as? String }
        #expect(labels.allSatisfy { $0.hasPrefix("c2pa.actions") || $0.hasPrefix("c2pa.hash.bmff") })
    }

    @Test func aChangedByteIsFound() async throws {
        let signed = try await Self.sign()
        let place = try #require(FixtureMovie.places(in: [UInt8](signed)).first)
        let changed = flippingBit(of: signed, at: place)
        #expect(Report(try validate(changed, mediaType: Self.mediaType)).codes("failure").contains("assertion.bmffHash.mismatch"))
    }

    @Test func everyRecordingHasItsOwnKey() async throws {
        let keys = CountingKeyProvider()
        let signer = Self.signer(keys)
        #expect(try await Self.sign(with: signer) != Self.sign(with: signer))
        #expect(keys.count == 2)
    }

    /// Larger than one part of the copy, with `moov` across the edge of two parts.
    @Test func aLargeRecordingIsCopiedInParts() async throws {
        let size = ContentCredentialsSigner.copySize
        let end = FixtureMovie.ftyp.count + 8 + 20
        let bytes = FixtureMovie.ftyp + FixtureMovie.box("mdat", Array(repeating: 7, count: 2 * size - end - 8))
            + FixtureMovie.movieBox(FixtureMovie.offsets([28]))
        let progress = ProgressRecorder()
        try await Self.withRecording(bytes) { movie, copy in
            try await Self.signer().sign(movie, to: copy, plan: FixtureMovie.plan(.standard), pictureStyle: nil) { progress.add($0) }
            let signed = try Data(contentsOf: copy)
            #expect(Report(try validate(signed, mediaType: Self.mediaType)).codes("success").contains("assertion.bmffHash.match"))
        }
        let values = progress.values
        #expect(values == values.sorted() && Set(values).count == values.count && values.last == 1)
        #expect(values.contains { $0 < 0.5 } || values.contains(0.5))
    }

    final class ProgressRecorder: @unchecked Sendable {
        private let lock = NSLock()
        private var added: [Double] = []
        var values: [Double] { lock.withLock { added } }
        func add(_ value: Double) { lock.withLock { added.append(value) } }
    }

    // MARK: - Failures

    @Test func whatCannotBeSignedSaysSo() async throws {
        let cases: [([UInt8], any SigningKeyProvider)] = [
            (FixtureMovie.movie(), FailingKeyProvider()), (FixtureMovie.movie(), FailingClaimKeyProvider()),
            ([1, 2, 3], SimulatorSoftwareKeyProvider()), (FixtureMovie.movie() + FixtureMovie.box("moof"), SimulatorSoftwareKeyProvider()),
        ]
        for (bytes, keys) in cases {
            await #expect(throws: RecordingSigningError.signingFailed) { try await Self.sign(bytes, with: Self.signer(keys)) }
        }
    }

    /// A file already at the destination is never written over.
    @Test func anotherFileIsNotReplaced() async throws {
        try await Self.withRecording(FixtureMovie.movie()) { movie, copy in
            try Data([5]).write(to: copy)
            await #expect(throws: RecordingSigningError.signingFailed) {
                try await Self.signer().sign(movie, to: copy, plan: FixtureMovie.plan(.standard), pictureStyle: nil) { _ in }
            }
            #expect(try Data(contentsOf: copy) == Data([5]))
        }
    }

    /// The person is told that there was no room, not only that signing failed.
    @Test func aFullDiskIsNamed() async {
        struct FullDisk: SigningKeyProvider {
            func makeKey() throws -> any PerPhotoSigningKey { throw CocoaError(.fileWriteOutOfSpace) }
        }
        await #expect(throws: RecordingSigningError.storageFull) { try await Self.sign(with: Self.signer(FullDisk())) }
    }

    // MARK: - The manifest

    @Test func theManifestSaysWhatWasRecordedAndWhatTheCameraDid() throws {
        let log = "The device's camera reduced noise and developed each frame."
        let raw = "the sensor's data, one frame at a time, with as little processing as the device allows."
        let processed = "and processed by the device's camera: noise reduction, sharpening and tone."
        let expected: [VideoFormat: String] = [
            .proResRAWHQ: "Recorded by App in ProRes RAW HQ: \(raw)", .proResRAW: "Recorded by App in ProRes RAW: \(raw)",
            .appleLog2ProRes: "Recorded by App in Apple Log 2, ProRes 422 HQ. \(log)",
            .appleLog2ProRes422: "Recorded by App in Apple Log 2, ProRes 422. \(log)",
            .appleLog2ProResLT: "Recorded by App in Apple Log 2, ProRes 422 LT. \(log)",
            .appleLog2ProResProxy: "Recorded by App in Apple Log 2, ProRes 422 Proxy. \(log)",
            .appleLogProRes: "Recorded by App in Apple Log, ProRes 422 HQ. \(log)",
            .appleLogProRes422: "Recorded by App in Apple Log, ProRes 422. \(log)",
            .appleLogProResLT: "Recorded by App in Apple Log, ProRes 422 LT. \(log)",
            .appleLogProResProxy: "Recorded by App in Apple Log, ProRes 422 Proxy. \(log)",
            .standardProRes: "Recorded by App in ProRes 422 HQ \(processed)", .standardProRes422: "Recorded by App in ProRes 422 \(processed)",
            .standardProResLT: "Recorded by App in ProRes 422 LT \(processed)",
            .standardProResProxy: "Recorded by App in ProRes 422 Proxy \(processed)", .standard: "Recorded by App in HEVC \(processed)",
        ]
        #expect(expected.count == VideoFormat.allCases.count)
        for format in VideoFormat.allCases {
            let manifest = ContentCredentialsManifest(
                recording: FixtureMovie.plan(format), generator: ClaimGenerator(name: "App", version: "1"), instanceID: UUID())
            let action = try #require(manifest.assertions.first?.data.actions.first)
            #expect(manifest.assertions.count == 1 && manifest.assertions[0].data.actions.count == 1)
            #expect(action.action == "c2pa.created" && action.parameters == nil && action.description == expected[format])
            #expect(action.digitalSourceType?.hasSuffix(format.isRAW ? "/digitalCapture" : "/computationalCapture") == true)
            #expect(manifest.format == "video/quicktime" && manifest.instanceID.hasPrefix("xmp:iid:"))
            #expect(manifest.claimGeneratorInfo == [.init(name: "App", version: "1")])
        }
    }

    /// A recording with a LUT says so after the creation, as a photo's copy does, with its name only
    /// when the file carries it.
    @Test(arguments: [nil, "Warm"])
    func aStyledRecordingRecordsAColorAdjustment(name: String?) async throws {
        let manifest = ContentCredentialsManifest(
            recording: FixtureMovie.plan(.standard), generator: ClaimGenerator(name: "App", version: "1"), instanceID: UUID(),
            pictureStyle: AppliedPictureStyle(name: name))
        let actions = try #require(manifest.assertions.first?.data.actions)
        #expect(actions.map(\.action) == ["c2pa.created", "c2pa.color_adjustments"])
        #expect(actions.last?.description == "A LUT the person chose was applied to the video while it was recorded.")
        #expect(actions.last?.parameters?.name == name && actions.last?.digitalSourceType == nil)
        let signed = try await Self.sign(FixtureMovie.movie(width: 8), .standard, pictureStyle: AppliedPictureStyle(name: name))
        let report = Report(try validate(signed, mediaType: Self.mediaType))
        #expect(report.codes("success").contains("claimSignature.validated"))
        #expect(report.codes("failure").allSatisfy { $0 == "signingCredential.untrusted" })
    }

    @Test(arguments: [
        (VideoStabilization.standard, "Standard"), (.cinematic, "Cinematic"), (.cinematicExtended, "Cinematic Extended"),
        (.cinematicExtendedEnhanced, "Cinematic Extended Enhanced"),
    ])
    func stabilizationIsStatedOnlyWhenItWasOn(level: VideoStabilization, name: String) {
        let sentence = " Stabilization was on (\(name)): the camera cropped and warped each frame."
        for format in VideoFormat.allCases {
            let off = ContentCredentialsManifest.description(of: FixtureMovie.plan(format), by: "App")
            #expect(!off.contains("Stabilization"))
            #expect(ContentCredentialsManifest.description(of: FixtureMovie.plan(format, stabilization: level), by: "App") == off + sentence)
        }
    }

    /// A recording with a pause in it isn't one unbroken take, so the claim says so, in every format.
    @Test func aPausedRecordingIsStated() {
        for format in VideoFormat.allCases {
            var plan = FixtureMovie.plan(format, stabilization: .standard)
            let unbroken = ContentCredentialsManifest.description(of: plan, by: "App")
            #expect(!unbroken.contains("paused"))
            plan.timePaused = .seconds(3)
            #expect(
                ContentCredentialsManifest.description(of: plan, by: "App")
                    == unbroken + " The recording was paused and resumed, so it is not one unbroken take.")
        }
    }

    /// The speed of a time-lapse isn't the scene's, so the claim says how it was made.
    @Test func aTimeLapseIsStated() {
        let cases: [(Double?, String)] = [
            (2, "one frame every 2 s"), (0.5, "one frame every 0.5 s"), (nil, "single frames, spaced by the app"),
        ]
        for (interval, spacing) in cases {
            let text = ContentCredentialsManifest.description(
                of: FixtureMovie.plan(.appleLogProRes, timeLapse: TimeLapse(interval: interval, playbackRate: 25)), by: "App")
            #expect(text.hasSuffix(" A time-lapse: \(spacing), played at 25 frames per second."))
        }
        #expect(!ContentCredentialsManifest.description(of: FixtureMovie.plan(.standard), by: "App").contains("time-lapse"))
    }
}

/// The file on disk that a recording is signed in, and its connection to the C2PA library.
struct DiskFileTests {
    static func withFile<Result>(_ body: (URL) throws -> Result) throws -> Result {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        return try body(url)
    }

    @Test func itReadsWritesAndSeeksAsAFileInMemoryDoes() throws {
        try Self.withFile { url in
            var read = 0
            let file = try DiskFile(creating: url) { read += $0 }
            let memory = InMemoryFile()
            try file.write(Data(0..<100))
            memory.write(0..<100)
            for (offset, origin) in [(10, 0), (5, 1), (-3, 1), (-20, 2), (0, 2), (-1, 0), (-200, 1), (.max, 1), (0, 9)] {
                #expect(file.seek(by: offset, from: origin) == memory.seek(by: offset, from: origin), "\(offset) \(origin)")
                #expect(try file.read(upTo: 7) == Data(memory.read(upTo: 7)))
            }
            #expect(read > 0)
            #expect(try Data(contentsOf: url) == memory.data)
            #expect(throws: (any Error).self) { try DiskFile(creating: url) }
        }
    }

    @Test func theLibraryReadsIt() throws {
        try Self.withFile { url in
            let file = try DiskFile(creating: url)
            try file.write(Data([1, 2, 3]))
            #expect(file.seek(by: 0, from: 0) == 0)
            var buffer = [UInt8](repeating: 0, count: 8)
            let count = buffer.withUnsafeMutableBytes { InMemoryStream.read(file, into: $0.baseAddress!, count: 8) }
            #expect(count == 3 && buffer.prefix(4) == [1, 2, 3, 0])
            let atEnd = buffer.withUnsafeMutableBytes { InMemoryStream.read(file, into: $0.baseAddress!, count: 8) }
            #expect(atEnd == 0)
            let negative = buffer.withUnsafeMutableBytes { InMemoryStream.read(file, into: $0.baseAddress!, count: -1) }
            #expect(negative == InMemoryFile.failure)
        }
    }

    @Test func bytesAreReplacedOnlyByAsMany() throws {
        try Self.withFile { url in
            let file = try DiskFile(creating: url)
            try file.write(Data([1, 2, 3, 4]))
            try file.replace(2, at: 1, with: Data([8, 9]))
            #expect(throws: DiskFile.Failure.notReplaceable) { try file.replace(2, at: 1, with: Data([7])) }
            #expect(throws: DiskFile.Failure.notReplaceable) { try file.replace(1, at: -1, with: Data([7])) }
            #expect(try Data(contentsOf: url) == Data([1, 8, 9, 4]))
        }
    }

    /// The hash of a signed copy starts at its first byte, or signing fails.
    @Test func itGoesBackToTheFirstByteOrFails() throws {
        try Self.withFile { url in
            let file = try DiskFile(creating: url)
            try file.write(Data([1, 2, 3]))
            try file.rewind()
            #expect(try file.read(upTo: 2) == Data([1, 2]))
            try file.close()
            #expect(throws: (any Error).self) { try file.rewind() }
        }
    }

    @Test func aClosedFileFailsInsteadOfEnding() throws {
        try Self.withFile { url in
            let file = try DiskFile(creating: url)
            try file.close()
            #expect(file.seek(by: 0, from: 1) == InMemoryFile.failure)
            var byte: UInt8 = 0
            #expect(withUnsafeMutableBytes(of: &byte) { InMemoryStream.read(file, into: $0.baseAddress!, count: 1) } == InMemoryFile.failure)
        }
    }

    @Test func aFullDiskIsRecognizedAlsoUnderneathAnotherError() {
        let posix = NSError(domain: NSPOSIXErrorDomain, code: Int(ENOSPC))
        #expect(DiskFile.isOutOfSpace(posix) && DiskFile.isOutOfSpace(CocoaError(.fileWriteOutOfSpace)))
        #expect(DiskFile.isOutOfSpace(NSError(domain: NSCocoaErrorDomain, code: 512, userInfo: [NSUnderlyingErrorKey: posix])))
        #expect(!DiskFile.isOutOfSpace(NSError(domain: NSPOSIXErrorDomain, code: Int(EIO))))
        #expect(!DiskFile.isOutOfSpace(NSError(domain: NSCocoaErrorDomain, code: 512)))
    }

    @Test func progressIsReportedOncePerPercent() {
        var reported: [Double] = []
        let progress = PercentProgress(total: 1000) { reported.append($0) }
        for _ in 0..<300 { progress.advance(by: 4) }
        #expect(reported == (1...100).map { Double($0) / 100 })
        let empty = PercentProgress(total: 0) { reported.append($0) }
        empty.advance(by: 0)
        #expect(reported.count == 100)
    }
}
