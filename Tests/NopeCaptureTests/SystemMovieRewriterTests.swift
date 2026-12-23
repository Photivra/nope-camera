import AVFoundation
@_spi(NopeInternals) import NopeCore
import Testing

@testable import NopeCapture

/// Copying a recording with the system's movie writer, and reading the copy back with the project's
/// own reader. A functional test, because only the system's reader and writer show that a copy holds
/// the same samples and nothing else; the decisions are unit-tested in `NopeCoreTests`.
struct SystemMovieRewriterTests {
    typealias Mapping = MovieMetadataMappingTests

    static let rewriter = SystemMovieRewriter(
        brand: NopeBrand(fullName: "A", signerName: "B", certificateName: "C", softwareName: "D", logSubsystem: "test.movies"))

    /// A place for a new movie.
    static func newFile() -> URL {
        FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).mov")
    }

    /// Writes a one-second HEVC movie with these items, and returns its file.
    static func movie(_ items: [MovieMetadataItem]) async throws -> URL {
        let url = newFile()
        let writer = try AVAssetWriter(outputURL: url, fileType: .mov)
        writer.metadata = MovieMetadataMapping.items(items)
        let input = AVAssetWriterInput(
            mediaType: .video, outputSettings: [AVVideoCodecKey: AVVideoCodecType.hevc, AVVideoWidthKey: 64, AVVideoHeightKey: 64])
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input)
        writer.add(input)
        try #require(writer.startWriting())
        writer.startSession(atSourceTime: .zero)
        for frame in 0..<30 {
            var buffer: CVPixelBuffer?
            CVPixelBufferCreate(nil, 64, 64, kCVPixelFormatType_32BGRA, nil, &buffer)
            while !input.isReadyForMoreMediaData { try await Task.sleep(for: .milliseconds(1)) }
            #expect(adaptor.append(try #require(buffer), withPresentationTime: CMTime(value: CMTimeValue(frame), timescale: 30)))
        }
        input.markAsFinished()
        writer.endSession(atSourceTime: CMTime(value: 30, timescale: 30))
        await writer.finishWriting()
        try #require(writer.status == .completed)
        return url
    }

    /// The names the system's movie writer gives its handlers and its encoder are the ones the
    /// read-back allows, so a copy never fails for its names.
    static func expectListedNames(in inventory: MovieInventory) {
        let list = MovieAllowlist.playable(.hevc)
        #expect(Set(inventory.handlerNames).isSubset(of: list.handlerNames), "\(inventory.handlerNames)")
        let encoders = inventory.tracks.flatMap(\.entries).map(\.compressorName).filter { !$0.isEmpty }
        #expect(Set(encoders).isSubset(of: list.compressorNames), "\(encoders)")
    }

    /// The bytes of a movie's picture samples.
    static func samples(_ url: URL) async throws -> [Data] {
        let asset = AVURLAsset(url: url)
        let track = try #require(try await asset.loadTracks(withMediaType: .video).first)
        let reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: nil)
        reader.add(output)
        reader.startReading()
        var result: [Data] = []
        while let sample = output.copyNextSampleBuffer() {
            if let bytes = try sample.dataBuffer?.dataBytes() { result.append(bytes) }
        }
        return result
    }

    /// The copy has the same samples and the timecode, without the location and the model.
    @Test func aCopyHoldsOnlyWhatIsAllowed() async throws {
        let source = try await Self.movie([
            MovieMetadataItem(key: "com.apple.quicktime.location.ISO6709", text: "+1.0+1.0/"),
            MovieMetadataItem(key: "com.apple.quicktime.model", text: "iPhone"),
        ])
        defer { try? FileManager.default.removeItem(at: source) }
        let named = ["mdta:com.apple.quicktime.model", "mdta:com.apple.quicktime.author"]
        let cases: [(Set<MetadataItem>, [String])] = [([], []), ([.cameraMakeAndModel, .nameAndCopyright], named)]
        for (items, keys) in cases {
            let copy = Self.newFile()
            defer { try? FileManager.default.removeItem(at: copy) }
            try await Self.rewriter.rewrite(source, to: copy, as: Mapping.rewrite(items))
            let inventory = MovieInventory(reading: try MovieFile(url: copy))
            #expect(inventory.problems.isEmpty)
            #expect(inventory.tracks.map(\.handler) == ["vide"])
            #expect(Set(inventory.items.map(\.key)) == Set(keys))
            Self.expectListedNames(in: inventory)
            #expect(try await Self.samples(copy) == Self.samples(source))
        }
    }

    /// The timecode is there as the read-back expects it: one sample with the first frame's number.
    @Test func aCopyHasTheTimecode() async throws {
        let source = try await Self.movie([])
        defer { try? FileManager.default.removeItem(at: source) }
        let timecode = MovieTimecode(frameNumber: 108_005, frameRate: 30)
        let copy = Self.newFile()
        defer { try? FileManager.default.removeItem(at: copy) }
        try await Self.rewriter.rewrite(source, to: copy, as: Mapping.rewrite([], timecode: timecode))
        let inventory = MovieInventory(reading: try MovieFile(url: copy))
        #expect(inventory.problems.isEmpty)
        #expect(inventory.tracks.map(\.handler).sorted() == ["tmcd", "vide"])
        let found = inventory.tracks.compactMap(\.timecode)
        #expect(found.map(\.frameRate) == [30] && found.map(\.sampleCount) == [1] && found.map(\.firstFrame) == [108_005])
        #expect(inventory.boxes.contains("moov/trak/tref/tmcd"), "the picture refers to it")
        Self.expectListedNames(in: inventory)
    }

    @Test func aFileThatIsNoMovieIsNotCopied() async throws {
        let (url, copy) = (Self.newFile(), Self.newFile())
        try Data("not a movie".utf8).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        await #expect(throws: RecordingError.saveFailed) {
            try await Self.rewriter.rewrite(url, to: copy, as: Mapping.rewrite([]))
        }
    }

    @Test func aFullDiskIsSaid() {
        let full = NSError(domain: AVFoundationErrorDomain, code: AVError.Code.diskFull.rawValue)
        #expect(SystemMovieRewriter.recordingError(for: full) == .storageFull)
        #expect(SystemMovieRewriter.recordingError(for: NSError(domain: "other", code: full.code)) == .saveFailed)
        #expect(SystemMovieRewriter.recordingError(for: NSError(domain: full.domain, code: 1)) == .saveFailed)
    }

    @Test func aRefusalIsAnError() throws {
        try SystemMovieRewriter.require(true)
        #expect(throws: SystemMovieRewriter.Failure.refused) { try SystemMovieRewriter.require(false) }
        #expect(throws: RecordingError.storageFull) { try SystemMovieRewriter.require(false, else: RecordingError.storageFull) }
    }
}
