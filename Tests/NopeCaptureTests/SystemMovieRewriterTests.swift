import AVFoundation
@_spi(NopeInternals) import NopeCore
import Testing

@testable import NopeCapture

/// Copying a recording with the system's movie writer, and reading the copy back with the project's
/// own reader. A functional test, because only the system's reader and writer show that a copy holds
/// the same samples and nothing else; the decisions are unit-tested in `NopeCoreTests`.
struct SystemMovieRewriterTests {
    typealias Mapping = MovieMetadataMappingTests

    static let brand = NopeBrand(
        fullName: "A", signerName: "B", certificateName: "C", softwareName: "D", logSubsystem: "test.movies")
    static let rewriter = SystemMovieRewriter(brand: brand)

    /// A place for a new movie.
    static func newFile() -> URL {
        FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).mov")
    }

    /// 48 kHz mono sound, one second from zero unless told otherwise, whose samples count up, so no two
    /// parts are alike.
    static func sound(at seconds: Double = 0, sampleCount: Int = 48_000) throws -> CMSampleBuffer {
        let format = try CMAudioFormatDescription(
            audioStreamBasicDescription: AudioStreamBasicDescription(
                mSampleRate: 48_000, mFormatID: kAudioFormatLinearPCM,
                mFormatFlags: kAudioFormatFlagIsSignedInteger | kAudioFormatFlagIsPacked, mBytesPerPacket: 2, mFramesPerPacket: 1,
                mBytesPerFrame: 2, mChannelsPerFrame: 1, mBitsPerChannel: 16, mReserved: 0))
        let bytes = (0..<sampleCount).flatMap { value in withUnsafeBytes(of: Int16(truncatingIfNeeded: value).littleEndian, Array.init) }
        let data = try CMBlockBuffer(length: bytes.count)
        try bytes.withUnsafeBytes { try data.replaceDataBytes(with: $0) }
        return try CMSampleBuffer(
            dataBuffer: data, formatDescription: format, numSamples: sampleCount,
            presentationTimeStamp: CMTime(seconds: seconds, preferredTimescale: 48_000), packetDescriptions: [])
    }

    /// Writes an HEVC movie with one second of picture and these items, and returns its file. Sound may
    /// last longer than the picture, or end before it.
    static func movie(
        _ items: [MovieMetadataItem], hasSound: Bool = false, soundSampleCount: Int = 48_000
    ) async throws -> URL {
        let url = newFile()
        let writer = try AVAssetWriter(outputURL: url, fileType: .mov)
        writer.metadata = MovieMetadataMapping.items(items)
        let settings: [String: Any] = [AVVideoCodecKey: AVVideoCodecType.hevc, AVVideoWidthKey: 64, AVVideoHeightKey: 64]
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: settings)
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input)
        writer.add(input)
        let sound = hasSound ? try Self.sound(sampleCount: soundSampleCount) : nil
        let soundInput = AVAssetWriterInput(mediaType: .audio, outputSettings: nil, sourceFormatHint: sound?.formatDescription)
        if sound != nil { writer.add(soundInput) }
        try #require(writer.startWriting())
        writer.startSession(atSourceTime: .zero)
        if let sound {
            #expect(soundInput.append(sound))
            soundInput.markAsFinished()
        }
        for frame in 0..<30 {
            var buffer: CVPixelBuffer?
            CVPixelBufferCreate(nil, 64, 64, kCVPixelFormatType_32BGRA, nil, &buffer)
            // Black: a new buffer's memory holds anything.
            let black = try #require(buffer)
            CVPixelBufferLockBaseAddress(black, [])
            memset(CVPixelBufferGetBaseAddress(black), 0, CVPixelBufferGetDataSize(black))
            CVPixelBufferUnlockBaseAddress(black, [])
            while !input.isReadyForMoreMediaData { try await Task.sleep(for: .milliseconds(1)) }
            #expect(adaptor.append(try #require(buffer), withPresentationTime: CMTime(value: CMTimeValue(frame), timescale: 30)))
        }
        input.markAsFinished()
        writer.endSession(
            atSourceTime: CMTimeMaximum(
                CMTime(value: 30, timescale: 30), CMTime(value: hasSound ? CMTimeValue(soundSampleCount) : 0, timescale: 48_000)))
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

    /// The bytes of a movie's picture or sound samples.
    static func samples(_ url: URL, _ type: AVMediaType = .video) async throws -> [Data] {
        let asset = AVURLAsset(url: url)
        let track = try #require(try await asset.loadTracks(withMediaType: type).first)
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

    /// The timecode is there as the read-back expects it: one sample with the first frame's number, and
    /// at 29.97 the flag for drop-frame timecode.
    @Test(arguments: [30, .fps29_97, .fps23_98] as [VideoFrameRate]) func aCopyHasTheTimecode(rate: VideoFrameRate) async throws {
        let source = try await Self.movie([])
        defer { try? FileManager.default.removeItem(at: source) }
        let timecode = MovieTimecode(frameNumber: 108_005, frameRate: rate)
        let copy = Self.newFile()
        defer { try? FileManager.default.removeItem(at: copy) }
        try await Self.rewriter.rewrite(source, to: copy, as: Mapping.rewrite([], timecode: timecode))
        let inventory = MovieInventory(reading: try MovieFile(url: copy))
        #expect(inventory.problems.isEmpty)
        #expect(inventory.tracks.map(\.handler).sorted() == ["tmcd", "vide"])
        let found = inventory.tracks.compactMap(\.timecode)
        #expect(found.map(\.frameRate) == [rate.countedFrames] && found.map(\.isDropFrame) == [rate.usesDropFrameTimecode])
        #expect(found.map(\.sampleCount) == [1] && found.map(\.firstFrame) == [108_005])
        #expect(inventory.boxes.contains("moov/trak/tref/tmcd"), "the picture refers to it")
        Self.expectListedNames(in: inventory)
    }

    /// Makes a drawn frame the brightest gray, whatever the camera's was.
    static let whiten: MovieFrameRenderer = { frame, target in
        #expect(CVPixelBufferGetWidth(frame) == CVPixelBufferGetWidth(target))
        CVPixelBufferLockBaseAddress(target, [])
        defer { CVPixelBufferUnlockBaseAddress(target, []) }
        for (plane, value) in [(0, UInt16(940)), (1, 512)] {
            let base = try #require(CVPixelBufferGetBaseAddressOfPlane(target, plane))
            let count = CVPixelBufferGetBytesPerRowOfPlane(target, plane) * CVPixelBufferGetHeightOfPlane(target, plane) / 2
            // Ten bits, in the high bits of each value (kCVPixelFormatType_420YpCbCr10BiPlanarVideoRange).
            for index in 0..<count { base.storeBytes(of: value << 6, toByteOffset: index * 2, as: UInt16.self) }
        }
    }

    /// Decodes one movie at a time, away from the threads that run the tests.
    ///
    /// `copyNextSampleBuffer()` waits for the decoder. With three tests waiting on a runner's three
    /// test threads, the decoder's own work never ran and the run hung (GitHub, 2026-12-28).
    private static let decoding = DispatchQueue(label: "SystemMovieRewriterTests.decoding")

    /// The first brightness value of every frame, in ten bits, and the frames' times.
    static func frames(_ url: URL) async throws -> [(luma: Int, time: Double)] {
        let asset = AVURLAsset(url: url)
        // Not Sendable; from here on only the decoding queue uses it.
        nonisolated(unsafe) let track = try #require(try await asset.loadTracks(withMediaType: .video).first)
        return try await withCheckedThrowingContinuation { continuation in
            decoding.async { continuation.resume(with: Result { try decodedFrames(of: track, in: asset) }) }
        }
    }

    /// Decodes a track's frames; waits for the decoder.
    private static func decodedFrames(of track: AVAssetTrack, in asset: AVAsset) throws -> [(luma: Int, time: Double)] {
        let reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(
            track: track,
            outputSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr10BiPlanarVideoRange])
        reader.add(output)
        reader.startReading()
        var result: [(luma: Int, time: Double)] = []
        while let sample = output.copyNextSampleBuffer() {
            guard let frame = sample.imageBuffer else { continue }
            CVPixelBufferLockBaseAddress(frame, .readOnly)
            defer { CVPixelBufferUnlockBaseAddress(frame, .readOnly) }
            let base = try #require(CVPixelBufferGetBaseAddressOfPlane(frame, 0))
            result.append((Int(base.load(as: UInt16.self) >> 6), sample.presentationTimeStamp.seconds))
        }
        return result
    }

    /// The HEVC profile of a movie's picture, from its decoder's setup (`hvcC`, ISO/IEC 14496-15): 1 is
    /// Main, with 8 bits a channel, and 2 is Main 10.
    static func hevcProfile(_ url: URL) async throws -> Int {
        let track = try #require(try await AVURLAsset(url: url).loadTracks(withMediaType: .video).first)
        let format = try #require(try await track.load(.formatDescriptions).first)
        #expect(format.mediaSubType == .hevc)
        let atoms = try #require(
            CMFormatDescriptionGetExtension(
                format, extensionKey: kCMFormatDescriptionExtension_SampleDescriptionExtensionAtoms) as? [String: Any])
        let setup = try #require(atoms["hvcC"] as? Data)
        return Int(setup[setup.startIndex + 1] & 0x1F)
    }

    /// The sound of a copy is the recording's, byte for byte.
    @Test func aCopyLeavesTheSoundAlone() async throws {
        let source = try await Self.movie([], hasSound: true), copy = Self.newFile()
        defer { for file in [source, copy] { try? FileManager.default.removeItem(at: file) } }
        let sound = try await Self.samples(source, .audio).reduce(Data(), +)
        #expect(sound.count == 96_000)
        try await Self.rewriter.rewrite(source, to: copy, as: Mapping.rewrite([]))
        #expect(try await Self.samples(copy, .audio).reduce(Data(), +) == sound)
        #expect(MovieInventory(reading: try MovieFile(url: copy)).tracks.map(\.handler).sorted() == ["soun", "vide"])
    }

    /// Where a movie and one of its tracks end: the movie's length, the track's length and edits, its
    /// number of samples, and the length of the last one.
    struct Ends: Equatable {
        let movie: CMTime
        let track: CMTimeRange
        let edits: [[CMTimeRange]]
        let sampleCount: Int
        let last: CMTime

        /// Reads them from a movie, or returns `nil` without such a track.
        init?(of url: URL, _ type: AVMediaType) async throws {
            let asset = AVURLAsset(url: url, options: [AVURLAssetPreferPreciseDurationAndTimingKey: true])
            guard let track = try await asset.loadTracks(withMediaType: type).first else { return nil }
            movie = try await asset.load(.duration)
            self.track = try await track.load(.timeRange)
            edits = try await track.load(.segments).map { [$0.timeMapping.source, $0.timeMapping.target] }
            let reader = try AVAssetReader(asset: asset)
            let output = AVAssetReaderTrackOutput(track: track, outputSettings: nil)
            reader.add(output)
            reader.startReading()
            var (count, last) = (0, CMTime.zero)
            while let sample = output.copyNextSampleBuffer() {
                guard sample.numSamples > 0 else { continue }
                count += sample.numSamples
                last = sample.duration
            }
            (sampleCount, self.last) = (count, last)
        }
    }

    /// A copy ends where the recording ends, also when the sound ends 0.4 seconds later or half a
    /// second earlier than the picture: nothing is cut off and nothing is added. The writer is told no
    /// end (`SystemMovieRewriter`).
    @Test(arguments: [48_000, 67_200, 24_000])
    func aCopyEndsWhereTheRecordingEnds(soundSampleCount: Int) async throws {
        let source = try await Self.movie([], hasSound: true, soundSampleCount: soundSampleCount)
        defer { try? FileManager.default.removeItem(at: source) }
        let timecode = MovieTimecode(frameNumber: 5, frameRate: 30)
        let picture = try #require(try await Ends(of: source, .video)), sound = try #require(try await Ends(of: source, .audio))
        #expect(picture.movie.seconds == max(1, Double(soundSampleCount) / 48_000))
        for rewrite in [Mapping.rewrite([]), Mapping.rewrite([], timecode: timecode)] {
            let copy = Self.newFile()
            defer { try? FileManager.default.removeItem(at: copy) }
            try await Self.rewriter.rewrite(source, to: copy, as: rewrite)
            #expect(try await Ends(of: copy, .video) == picture)
            #expect(try await Ends(of: copy, .audio) == sound)
            let timecodeEnd = try await Ends(of: copy, .timecode)
            #expect(timecodeEnd?.track.duration == (rewrite.timecode == nil ? nil : picture.movie))
        }
    }

    /// The copy of a time-lapse with chosen frames ends after the last of them.
    @Test func aCopyOfChosenFramesEndsAfterTheLast() async throws {
        let source = try await Self.movie([]), copy = Self.newFile()
        defer { for file in [source, copy] { try? FileManager.default.removeItem(at: file) } }
        let rewrite = MovieRewrite(
            keptKeys: [], items: [], timecode: MovieTimecode(frameNumber: 5, frameRate: 25),
            selection: MovieFrameSelection(frames: [0, 10, 20], playbackRate: 25))
        try await Self.rewriter.rewrite(source, to: copy, as: rewrite)
        for type in [AVMediaType.video, .timecode] {
            let ends = try #require(try await Ends(of: copy, type))
            #expect(ends.movie.seconds == 0.12 && ends.track.duration.seconds == 0.12)
        }
        let picture = try #require(try await Ends(of: copy, .video))
        #expect(picture.sampleCount == 3 && picture.last.seconds == 0.04)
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
