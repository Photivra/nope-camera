import AVFoundation
@_spi(NopeInternals) import NopeCore
import Synchronization
import Testing
import VideoToolbox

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

    /// 48 kHz mono sound, one second unless told otherwise, whose samples count up, so no two parts are
    /// alike.
    static func sound(sampleCount: Int = 48_000) throws -> CMSampleBuffer {
        let format = try CMAudioFormatDescription(
            audioStreamBasicDescription: AudioStreamBasicDescription(
                mSampleRate: 48_000, mFormatID: kAudioFormatLinearPCM,
                mFormatFlags: kAudioFormatFlagIsSignedInteger | kAudioFormatFlagIsPacked, mBytesPerPacket: 2, mFramesPerPacket: 1,
                mBytesPerFrame: 2, mChannelsPerFrame: 1, mBitsPerChannel: 16, mReserved: 0))
        let bytes = (0..<sampleCount).flatMap { value in withUnsafeBytes(of: Int16(truncatingIfNeeded: value).littleEndian, Array.init) }
        let data = try CMBlockBuffer(length: bytes.count)
        try bytes.withUnsafeBytes { try data.replaceDataBytes(with: $0) }
        return try CMSampleBuffer(
            dataBuffer: data, formatDescription: format, numSamples: sampleCount, presentationTimeStamp: .zero, packetDescriptions: [])
    }

    /// Writes an HEVC movie with one second of picture and these items, and returns its file. The
    /// encoder chooses the bits a channel, unless 8 are asked for. Sound may last longer than the
    /// picture, or end before it.
    static func movie(
        _ items: [MovieMetadataItem], hasSound: Bool = false, soundSampleCount: Int = 48_000, isEightBit: Bool = false
    ) async throws -> URL {
        let url = newFile()
        let writer = try AVAssetWriter(outputURL: url, fileType: .mov)
        writer.metadata = MovieMetadataMapping.items(items)
        var settings: [String: Any] = [AVVideoCodecKey: AVVideoCodecType.hevc, AVVideoWidthKey: 64, AVVideoHeightKey: 64]
        if isEightBit {
            settings[AVVideoCompressionPropertiesKey] = [AVVideoProfileLevelKey: kVTProfileLevel_HEVC_Main_AutoLevel as String]
        }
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
            try await Self.rewriter.rewrite(source, to: copy, as: Mapping.rewrite(items)) { _ in }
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
        try await Self.rewriter.rewrite(source, to: copy, as: Mapping.rewrite([], timecode: timecode)) { _ in }
        let inventory = MovieInventory(reading: try MovieFile(url: copy))
        #expect(inventory.problems.isEmpty)
        #expect(inventory.tracks.map(\.handler).sorted() == ["tmcd", "vide"])
        let found = inventory.tracks.compactMap(\.timecode)
        #expect(found.map(\.frameRate) == [30] && found.map(\.sampleCount) == [1] && found.map(\.firstFrame) == [108_005])
        #expect(inventory.boxes.contains("moov/trak/tref/tmcd"), "the picture refers to it")
        Self.expectListedNames(in: inventory)
    }

    // MARK: - A look

    /// The look handed to the tests' renderers, which don't read it.
    static let look = CopyLook(toneCurve: nil, colorTable: nil, colorTableSpace: .sRGB)

    /// The rewrite of a movie with a look.
    static func styled(selection: MovieFrameSelection? = nil, timecode: MovieTimecode? = nil) -> MovieRewrite {
        MovieRewrite(keptKeys: [], items: [], timecode: timecode, selection: selection, look: look)
    }

    /// A rewriter whose look makes every frame the brightest gray.
    static let whitening = SystemMovieRewriter(brand: brand) { _ in
        { frame, target in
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
    }

    /// The first brightness value of every frame, in ten bits, and the frames' times.
    static func frames(_ url: URL) async throws -> [(luma: Int, time: Double)] {
        let asset = AVURLAsset(url: url)
        let track = try #require(try await asset.loadTracks(withMediaType: .video).first)
        let reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: MovieFrameStyler.decodedSettings)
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

    /// Every frame is drawn, at its own time, and the file passes the read-back with its timecode.
    @Test func aLookChangesEveryFrame() async throws {
        let source = try await Self.movie([MovieMetadataItem(key: "com.apple.quicktime.model", text: "iPhone")])
        let copy = Self.newFile()
        defer { for file in [source, copy] { try? FileManager.default.removeItem(at: file) } }
        let parts = Mutex<[Double]>([])
        try await Self.whitening.rewrite(
            source, to: copy, as: Self.styled(timecode: MovieTimecode(frameNumber: 5, frameRate: 30))
        ) { part in parts.withLock { $0.append(part) } }
        let (before, after) = (try await Self.frames(source), try await Self.frames(copy))
        #expect(before.map(\.time) == after.map(\.time) && after.count == 30)
        #expect(after.allSatisfy { abs($0.luma - 940) <= 8 }, "\(after.map(\.luma))")
        #expect(before.allSatisfy { $0.luma < 500 })
        let inventory = MovieInventory(reading: try MovieFile(url: copy))
        #expect(inventory.problems.isEmpty && inventory.items.isEmpty)
        #expect(inventory.tracks.map(\.handler).sorted() == ["tmcd", "vide"])
        Self.expectListedNames(in: inventory)
        let reported = parts.withLock { $0 }
        #expect(reported == reported.sorted() && Set(reported).count == reported.count)
        #expect(reported.allSatisfy { (0...1).contains($0) } && (reported.last ?? 0) > 0.9)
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

    /// Standard video may have 8 bits a channel; its copy with a look has 10, and passes the same
    /// check as any copy.
    @Test func anEightBitRecordingsLookIsWrittenInTenBits() async throws {
        let source = try await Self.movie(
            [MovieMetadataItem(key: "com.apple.quicktime.model", text: "iPhone")], isEightBit: true)
        let copy = Self.newFile()
        defer { for file in [source, copy] { try? FileManager.default.removeItem(at: file) } }
        #expect(try await Self.hevcProfile(source) == 1)
        try await Self.whitening.rewrite(source, to: copy, as: Self.styled()) { _ in }
        #expect(try await Self.hevcProfile(copy) == 2)
        var list = MovieAllowlist.playable(.hevc)
        // The writer puts the time into the headers, as with Date and Time Taken on. What a video holds
        // with it off is device check VS1's question (docs/plans/notes-1.3/VM-VN.md).
        list.allowsHeaderDates = true
        let violations = list.violations(in: MovieInventory(reading: try MovieFile(url: copy)))
        #expect(violations.isEmpty, "\(violations)")
    }

    /// The sound of a copy, with a look or without, is the recording's, byte for byte.
    @Test func aCopyLeavesTheSoundAlone() async throws {
        let source = try await Self.movie([], hasSound: true)
        defer { try? FileManager.default.removeItem(at: source) }
        let sound = try await Self.samples(source, .audio).reduce(Data(), +)
        #expect(sound.count == 96_000)
        for (rewriter, rewrite) in [(Self.whitening, Self.styled()), (Self.rewriter, Mapping.rewrite([]))] {
            let copy = Self.newFile()
            defer { try? FileManager.default.removeItem(at: copy) }
            try await rewriter.rewrite(source, to: copy, as: rewrite) { _ in }
            #expect(try await Self.samples(copy, .audio).reduce(Data(), +) == sound)
            #expect(MovieInventory(reading: try MovieFile(url: copy)).tracks.map(\.handler).sorted() == ["soun", "vide"])
        }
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
        for (rewriter, rewrite) in [
            (Self.rewriter, Mapping.rewrite([])), (Self.rewriter, Mapping.rewrite([], timecode: timecode)),
            (Self.whitening, Self.styled(timecode: timecode)),
        ] {
            let copy = Self.newFile()
            defer { try? FileManager.default.removeItem(at: copy) }
            try await rewriter.rewrite(source, to: copy, as: rewrite) { _ in }
            #expect(try await Ends(of: copy, .video) == picture)
            #expect(try await Ends(of: copy, .audio) == sound)
            let timecodeEnd = try await Ends(of: copy, .timecode)
            #expect(timecodeEnd?.track.duration == (rewrite.timecode == nil ? nil : picture.movie))
        }
    }

    /// The copy of a time-lapse with chosen frames ends after the last of them.
    @Test func aCopyOfChosenFramesEndsAfterTheLast() async throws {
        let source = try await Self.movie([])
        defer { try? FileManager.default.removeItem(at: source) }
        let selection = MovieFrameSelection(frames: [0, 10, 20], playbackRate: 25)
        let timecode = MovieTimecode(frameNumber: 5, frameRate: 25)
        for (rewriter, look) in [(Self.rewriter, nil), (Self.whitening, Self.look)] {
            let copy = Self.newFile()
            defer { try? FileManager.default.removeItem(at: copy) }
            let rewrite = MovieRewrite(keptKeys: [], items: [], timecode: timecode, selection: selection, look: look)
            try await rewriter.rewrite(source, to: copy, as: rewrite) { _ in }
            for type in [AVMediaType.video, .timecode] {
                let ends = try #require(try await Ends(of: copy, type))
                #expect(ends.movie.seconds == 0.12 && ends.track.duration.seconds == 0.12)
            }
            let picture = try #require(try await Ends(of: copy, .video))
            #expect(picture.sampleCount == 3 && picture.last.seconds == 0.04)
        }
    }

    /// The frames a selection leaves out aren't drawn.
    @Test func aLookIsDrawnOnTheChosenFramesOnly() async throws {
        let source = try await Self.movie([]), copy = Self.newFile()
        defer { for file in [source, copy] { try? FileManager.default.removeItem(at: file) } }
        let drawn = Mutex(0)
        let rewriter = SystemMovieRewriter(brand: Self.brand) { _ in { _, _ in drawn.withLock { $0 += 1 } } }
        try await rewriter.rewrite(
            source, to: copy, as: Self.styled(selection: MovieFrameSelection(frames: [0, 10, 20], playbackRate: 25))) { _ in }
        #expect(drawn.withLock { $0 } == 3)
        #expect(try await Self.frames(copy).map(\.time) == [0, 0.04, 0.08])
    }

    /// One frame that can't be drawn, or an app that draws none: no copy.
    @Test func aLookThatCannotBeDrawnIsNoCopy() async throws {
        let source = try await Self.movie([])
        defer { try? FileManager.default.removeItem(at: source) }
        let drawn = Mutex(0)
        let failing = SystemMovieRewriter(brand: Self.brand) { _ in
            { _, _ in
                if drawn.withLock({ $0 += 1; return $0 }) == 3 { throw RecordingError.saveFailed }
            }
        }
        for rewriter in [failing, Self.rewriter] {
            let copy = Self.newFile()
            defer { try? FileManager.default.removeItem(at: copy) }
            await #expect(throws: RecordingError.saveFailed) {
                try await rewriter.rewrite(source, to: copy, as: Self.styled()) { _ in }
            }
        }
        #expect(drawn.withLock { $0 } == 3, "none after the one that failed")
    }

    @Test func aFileThatIsNoMovieIsNotCopied() async throws {
        let (url, copy) = (Self.newFile(), Self.newFile())
        try Data("not a movie".utf8).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        await #expect(throws: RecordingError.saveFailed) {
            try await Self.rewriter.rewrite(url, to: copy, as: Mapping.rewrite([])) { _ in }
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
