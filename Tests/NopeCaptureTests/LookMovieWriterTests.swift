import AVFoundation
import Synchronization
import Testing

@testable import NopeCapture
@testable @_spi(NopeInternals) import NopeCore

/// A video recorded through a look, written from frames and sound made here. Functional tests, as for
/// the time-lapse: only the system's writer and reader show which frames and which sound a file holds
/// and when they play.
struct LookMovieWriterTests {
    typealias Movies = SystemMovieRewriterTests

    static var videoSettings: [String: Any] { MovieFrameDrawer.videoSettings(TimeLapseWriterTests.settings, codec: .hevc, bitsPerSecond: nil) }
    static var soundSettings: [String: Any] {
        [AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 48_000, AVNumberOfChannelsKey: 1]
    }

    /// Leaves the frame as it is, for the tests that don't look at the picture.
    static let drawNothing: MovieFrameRenderer = { _, _ in }

    /// A writer into a new file, whose look makes every frame the brightest gray.
    static func writer(
        _ url: URL, settings: [String: Any] = videoSettings, hasSound: Bool = false, soundSettings: [[String: Any]] = [soundSettings],
        rate: VideoFrameRate = 30, rotation: Double = 0, metadata: [MovieMetadataItem] = [], render: @escaping MovieFrameRenderer = Movies.whiten,
        freeBytes: @escaping () -> Int64? = { nil }, prepare: (AVAssetWriter) -> Void = { _ in }
    ) -> LookMovieWriter? {
        LookMovieWriter(
            url, drawer: MovieFrameDrawer(render: render), settings: settings, soundSettings: hasSound ? soundSettings : [], frameRate: rate, rotation: rotation,
            metadata: metadata, freeBytes: freeBytes, prepare: prepare)
    }

    static func finish(_ writer: LookMovieWriter, end: RecordingEnd? = nil) async -> Result<RecordedMovie, RecordingError> {
        await withCheckedContinuation { continuation in writer.finish(end: end) { continuation.resume(returning: $0) } }
    }

    /// Appends a frame, again while the encoder isn't ready for it.
    static func append(_ seconds: Double, clock: CMTimeScale = 600, to writer: LookMovieWriter) async throws -> FrameStep {
        try await append(try TimeLapseWriterTests.frame(at: seconds, clock: clock), to: writer)
    }

    /// Appends a frame made elsewhere, in the same way.
    static func append(_ frame: CMSampleBuffer, to writer: LookMovieWriter) async throws -> FrameStep {
        for _ in 0..<1000 {
            let step = writer.append(frame)
            if step != .skipped { return step }
            try await Task.sleep(for: .milliseconds(1))
        }
        return .skipped
    }

    /// The microphone's sound from one time to another, in seconds, in parts of 20 milliseconds.
    static func appendSound(from start: Double, to end: Double, to writer: LookMovieWriter) throws {
        for part in 0..<Int(((end - start) * 50).rounded()) {
            writer.append(sound: try Movies.sound(at: start + Double(part) / 50, sampleCount: 960))
        }
    }

    /// Records this many frames at 30 a second. The sound starts half a second before the first, comes
    /// before its picture as it does from the camera, and ends half a second after the last.
    static func record(_ count: Int, from start: Double, hasSound: Bool = false, to writer: LookMovieWriter) async throws {
        if hasSound { try appendSound(from: start - 0.5, to: start, to: writer) }
        for index in 0..<count {
            let time = start + Double(index) / 30
            if hasSound, index.isMultiple(of: 3) { try appendSound(from: time, to: time + 0.1, to: writer) }
            #expect(try await append(time, to: writer) == .written)
        }
        if hasSound {
            let end = start + Double(count) / 30
            try appendSound(from: end, to: end + 0.5, to: writer)
        }
    }

    /// Every frame is drawn and plays at its own time, upright, in 10 bits, with the file's details.
    @Test func everyFrameIsDrawnAtItsTime() async throws {
        let url = Movies.newFile()
        defer { try? FileManager.default.removeItem(at: url) }
        let author = MovieMetadataItem(key: "com.apple.quicktime.author", text: "Ann")
        let writer = try #require(Self.writer(url, rotation: 90, metadata: [author]))
        // The camera's clock doesn't start at zero.
        try await Self.record(30, from: 100, to: writer)
        // Sound has no place in a video recorded without it: the file below holds the picture alone.
        writer.append(sound: try Movies.sound(at: 100, sampleCount: 960))
        let movie = try await Self.finish(writer).get()
        #expect(movie.url == url && abs(movie.duration - 1) < 0.001 && movie.byteCount > 0 && movie.systemEnd == nil)
        let frames = try await Movies.frames(url)
        #expect(frames.count == 30 && frames.allSatisfy { abs($0.luma - 940) <= 8 }, "\(frames.map(\.luma))")
        #expect(frames.enumerated().allSatisfy { abs($1.time - Double($0) / 30) < 0.001 }, "\(frames.map(\.time))")
        #expect(try await Movies.hevcProfile(url) == 2)
        let asset = AVURLAsset(url: url)
        let track = try #require(try await asset.loadTracks(withMediaType: .video).first)
        #expect(try await track.load(.preferredTransform).b == 1)
        #expect(try await asset.load(.metadata).contains { $0.identifier == .quickTimeMetadataAuthor })
        let inventory = MovieInventory(reading: try MovieFile(url: url))
        #expect(inventory.problems.isEmpty && inventory.tracks.map(\.handler) == ["vide"])
        #expect(!inventory.boxes.contains { $0.contains("moof") || $0.contains("mvex") }, "no movie fragments")
        Movies.expectListedNames(in: inventory)
    }

    /// What only the device knows (whether the file goes to Pro Video Storage) is set on the writer
    /// once, after its tracks and before it starts: AVFoundation takes no such change later.
    @Test func theWriterIsPreparedBeforeItStarts() async throws {
        let url = Movies.newFile()
        defer { try? FileManager.default.removeItem(at: url) }
        var seen: [(status: AVAssetWriter.Status, inputs: Int)] = []
        let writer = try #require(Self.writer(url, hasSound: true, prepare: { seen.append(($0.status, $0.inputs.count)) }))
        #expect(seen.count == 1 && seen.first?.status == .unknown && seen.first?.inputs == 2)
        try await Self.record(3, from: 0, hasSound: true, to: writer)
        _ = try await Self.finish(writer).get()
    }

    /// Without anything to prepare the writer starts as it is set up.
    @Test func aWriterNeedsNoPreparation() async throws {
        let url = Movies.newFile()
        defer { try? FileManager.default.removeItem(at: url) }
        let writer = try #require(
            LookMovieWriter(
                url, drawer: MovieFrameDrawer(render: Self.drawNothing), settings: Self.videoSettings, soundSettings: [], frameRate: 30, rotation: 0, metadata: [],
                freeBytes: { nil }))
        try await Self.record(3, from: 0, to: writer)
        #expect(try await Self.finish(writer).get().byteCount > 0)
    }

    /// The unmodified file, written from copies of the frames or from the camera's own buffers: the same
    /// boxes, tags, times and pixels either way, only entries every video may hold, and the frames' own 8
    /// bits.
    @Test func theUnmodifiedFileIsTheSameFromCopiesAndFromTheCamerasBuffers() async throws {
        let format = kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange
        var inventories: [MovieInventory] = [], pictures: [[Int]] = [], times: [[Double]] = [], colors: [[String]] = []
        for drawer in [MovieFrameDrawer.copying(), nil] {
            let url = Movies.newFile()
            defer { try? FileManager.default.removeItem(at: url) }
            let writer = try #require(
                LookMovieWriter(
                    url, drawer: drawer, settings: TimeLapseWriterTests.settings, soundSettings: [Self.soundSettings], frameRate: 60,
                    rotation: 90, metadata: [], timescale: 600, freeBytes: { nil }))
            for index in 0..<30 {
                let plain = try TimeLapseWriterTests.frame(at: 100 + Double(index) / 60, format: format)
                let buffer = try #require(plain.imageBuffer)
                Self.fill(buffer, UInt8(40 + index * 5))
                // Described anew: the camera's description holds the frame's color.
                let frame = try CMSampleBuffer(
                    imageBuffer: buffer, formatDescription: CMVideoFormatDescription(imageBuffer: buffer),
                    sampleTiming: plain.sampleTimingInfo(at: 0))
                #expect(try await Self.append(frame, to: writer) == .written)
                if index.isMultiple(of: 6) { try Self.appendSound(from: 100 + Double(index) / 60, to: 100.1 + Double(index) / 60, to: writer) }
            }
            #expect(abs(try await Self.finish(writer).get().duration - 0.5) < 0.001)
            let frames = try await Movies.frames(url)
            pictures.append(frames.map(\.luma))
            times.append(frames.map(\.time))
            inventories.append(MovieInventory(reading: try MovieFile(url: url)))
            #expect(try await Movies.hevcProfile(url) == 1, "8 bits stay 8 bits")
            let track = try #require(try await AVURLAsset(url: url).loadTracks(withMediaType: .video).first)
            #expect(try await track.load(.naturalTimeScale) == 600)
            let description = try #require(try await track.load(.formatDescriptions).first)
            colors.append(
                [kCMFormatDescriptionExtension_ColorPrimaries, kCMFormatDescriptionExtension_TransferFunction, kCMFormatDescriptionExtension_YCbCrMatrix]
                    .compactMap { CMFormatDescriptionGetExtension(description, extensionKey: $0) as? String })
        }
        #expect(inventories[0] == inventories[1])
        #expect(pictures[0] == pictures[1])
        #expect(times[0] == times[1])
        #expect(colors[0] == colors[1])
        #expect(times[0].enumerated().allSatisfy { abs($1 - Double($0) / 60) < 0.0001 } && times[0].count == 30)
        #expect(colors[0].count == 3 && Set(colors[0]) == [kCVImageBufferColorPrimaries_ITU_R_709_2 as String], "\(colors)")
        // As the camera gave them, in 10 bits here: each frame is brighter than the one before.
        #expect(zip(pictures[0], pictures[0].dropFirst()).allSatisfy { $0 < $1 }, "\(pictures[0])")
        let list = MovieAllowlist.playable(.hevc), inventory = inventories[0]
        #expect(inventory.problems.isEmpty && inventory.tracks.map(\.handler) == ["vide", "soun"])
        #expect(Set(inventory.boxes).isSubset(of: list.boxes), "\(Set(inventory.boxes).subtracting(list.boxes))")
        #expect(Set(inventory.tracks.flatMap(\.entries).flatMap(\.extensions)).isSubset(of: list.entryExtensions))
        Movies.expectListedNames(in: inventory)
    }

    /// Fills a frame with one gray in Rec. 709.
    private static func fill(_ buffer: CVPixelBuffer, _ luma: UInt8) {
        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
        for plane in 0..<2 {
            let size = CVPixelBufferGetBytesPerRowOfPlane(buffer, plane) * CVPixelBufferGetHeightOfPlane(buffer, plane)
            memset(CVPixelBufferGetBaseAddressOfPlane(buffer, plane), plane == 0 ? Int32(luma) : 128, size)
        }
        for (key, value) in [
            (kCVImageBufferColorPrimariesKey, kCVImageBufferColorPrimaries_ITU_R_709_2),
            (kCVImageBufferTransferFunctionKey, kCVImageBufferTransferFunction_ITU_R_709_2),
            (kCVImageBufferYCbCrMatrixKey, kCVImageBufferYCbCrMatrix_ITU_R_709_2),
        ] { CVBufferSetAttachment(buffer, key, value, .shouldPropagate) }
    }

    /// The sound starts and ends with the picture; what was heard before the first frame or after the
    /// last isn't in it.
    @Test func theSoundIsInStepWithThePicture() async throws {
        let url = Movies.newFile()
        defer { try? FileManager.default.removeItem(at: url) }
        let writer = try #require(Self.writer(url, hasSound: true))
        try await Self.record(30, from: 100, hasSound: true, to: writer)
        _ = try await Self.finish(writer).get()
        let asset = AVURLAsset(url: url)
        for type in [AVMediaType.video, .audio] {
            let track = try #require(try await asset.loadTracks(withMediaType: type).first)
            let range = try await track.load(.timeRange)
            #expect(abs(range.start.seconds) < 0.05 && abs(range.duration.seconds - 1) < 0.05, "\(type.rawValue) \(range)")
        }
        Movies.expectListedNames(in: MovieInventory(reading: try MovieFile(url: url)))
    }

    /// A pause leaves no gap: the picture goes on right after its last frame, the sound with it, and what
    /// came during the pause isn't in the file. Nothing counts as missing.
    @Test func aPauseLeavesNoGap() async throws {
        let url = Movies.newFile()
        defer { try? FileManager.default.removeItem(at: url) }
        let writer = try #require(Self.writer(url, hasSound: true))
        // Nothing is paused: nothing changes.
        writer.resume()
        try await Self.record(15, from: 100, hasSound: true, to: writer)
        writer.pause()
        #expect(writer.append(try TimeLapseWriterTests.frame(at: 103)) == .skipped)
        try Self.appendSound(from: 103, to: 104, to: writer)
        writer.resume()
        // The sound comes before its picture, some of it from the time paused.
        try await Self.record(15, from: 110, hasSound: true, to: writer)
        writer.pause()
        writer.resume()
        try await Self.record(15, from: 120.013, hasSound: true, to: writer)
        let movie = try await Self.finish(writer).get()
        #expect(abs(movie.duration - 1.5) < 0.01 && movie.pauses.isEmpty)
        let times = try await Movies.frames(url).map(\.time)
        #expect(times.count == 45 && times.enumerated().allSatisfy { abs($1 - Double($0) / 30) < 0.005 }, "\(times)")
        #expect(MovieReader.frameTimes(in: try MovieFile(url: url))?.droppedFrames(frameRate: 30) == 0)
        let asset = AVURLAsset(url: url)
        let track = try #require(try await asset.loadTracks(withMediaType: .audio).first)
        let range = try await track.load(.timeRange)
        #expect(abs(range.start.seconds) < 0.05 && abs(range.duration.seconds - 1.5) < 0.05, "\(range)")
        Movies.expectListedNames(in: MovieInventory(reading: try MovieFile(url: url)))
    }

    /// Paused before its first frame, a file starts with the first after it.
    @Test func aPauseBeforeTheFirstFrameMovesNothing() async throws {
        let url = Movies.newFile()
        defer { try? FileManager.default.removeItem(at: url) }
        let writer = try #require(Self.writer(url))
        writer.pause()
        #expect(writer.append(try TimeLapseWriterTests.frame(at: 1)) == .skipped)
        writer.resume()
        #expect(try await Self.append(2, to: writer) == .written)
        #expect(abs(try await Self.finish(writer).get().duration - 1.0 / 30) < 0.001)
    }

    /// Linear PCM and Apple Lossless are stored as they were asked for, settings the writer refuses give way
    /// to the next, and every name the sound gets in the file is on the allowlist, so the video is saved.
    @Test func soundIsStoredAsAskedUnderAListedName() async throws {
        let microphone = try Movies.sound(at: 0, sampleCount: 960).formatDescription?.audioStreamBasicDescription
        let compressed = SoundEncoding.compressedAttempts(
            system: Self.soundSettings, source: microphone, highestBitRate: SoundEncoding.highestAACBitRate)
        for (settings, isUncompressed, isLossless) in [
            (SoundEncoding.writerAttempts(uncompressed: true, recommended: Self.soundSettings, source: microphone), true, false),
            (SoundEncoding.writerAttempts(uncompressed: false, recommended: Self.soundSettings, source: microphone), false, true),
            (Array(compressed.dropFirst()) + [Self.soundSettings], false, false),
            ([Self.videoSettings, Self.soundSettings], false, false),
        ] {
            let url = Movies.newFile()
            defer { try? FileManager.default.removeItem(at: url) }
            let writer = try #require(Self.writer(url, hasSound: true, soundSettings: settings))
            try await Self.record(30, from: 100, hasSound: true, to: writer)
            _ = try await Self.finish(writer).get()
            let inventory = MovieInventory(reading: try MovieFile(url: url))
            let sound = try #require(inventory.tracks.lazy.flatMap(\.entries).compactMap(\.sound).first)
            #expect(sound.isUncompressed == isUncompressed && sound.isLossless == isLossless)
            #expect(sound.channelCount == 1 && sound.sampleRate == 48_000)
            Movies.expectListedNames(in: inventory)
            #expect(MovieAllowlist.playable(.hevc).codecs.contains(sound.codec), "\(sound.codec)")
            let extensions = Set(inventory.tracks.flatMap(\.entries).flatMap(\.extensions))
            #expect(extensions.isSubset(of: MovieAllowlist.playable(.hevc).entryExtensions), "\(extensions)")
        }
    }

    /// One frame that can't be drawn is left out, and the others keep their times.
    @Test func aFrameThatCannotBeDrawnIsLeftOut() async throws {
        let url = Movies.newFile(), drawn = Mutex(0)
        defer { try? FileManager.default.removeItem(at: url) }
        let writer = try #require(
            Self.writer(url) { frame, target in
                if drawn.withLock({ $0 += 1; return $0 }) == 2 { throw SystemMovieRewriter.Failure.refused }
                try Movies.whiten(frame, target)
            })
        #expect(try await Self.append(0, to: writer) == .written)
        #expect(writer.append(try TimeLapseWriterTests.frame(at: 1.0 / 30)) == .skipped)
        #expect(try await Self.append(2.0 / 30, to: writer) == .written)
        let movie = try await Self.finish(writer).get()
        #expect(abs(movie.duration - 0.1) < 0.001)
        #expect(try await TimeLapseWriterTests.times(url, rate: 30) == [0, 2])
    }

    /// At 29.97 every frame lasts exactly 1001/30000 s: a minute's clock would show a whole rate's drift,
    /// so the file's own time units are read.
    @Test func aBroadcastRateIsExactInTheFile() async throws {
        let url = Movies.newFile()
        defer { try? FileManager.default.removeItem(at: url) }
        let writer = try #require(Self.writer(url, rate: .fps29_97))
        for frame in 0..<6 {
            #expect(try await Self.append(100 + Double(frame) * 1001 / 30_000, clock: 30_000, to: writer) == .written)
        }
        let movie = try await Self.finish(writer).get()
        #expect(abs(movie.duration - 6 * 1001.0 / 30_000) < 1e-4)
        let track = try #require(try await AVURLAsset(url: url).loadTracks(withMediaType: .video).first)
        #expect(try await track.load(.naturalTimeScale) == 30_000)
        #expect(MovieReader.frameTimes(in: try MovieFile(url: url))?.droppedFrames(frameRate: .fps29_97) == 0)
    }

    /// The files AVFoundation writes show the frames that were left out, also in a copy: here two of six.
    @Test(arguments: [[0, 1, 2, 3, 4, 5], [0, 1, 4, 5]]) func aFileSaysHowManyFramesAreMissing(frames: [Int]) async throws {
        let url = Movies.newFile(), copy = Movies.newFile()
        defer { for file in [url, copy] { try? FileManager.default.removeItem(at: file) } }
        let writer = try #require(Self.writer(url))
        // The camera's clock doesn't start at zero.
        for frame in frames { #expect(try await Self.append(100 + Double(frame) / 30, to: writer) == .written) }
        _ = try await Self.finish(writer).get()
        try await Movies.rewriter.rewrite(
            url, to: copy, as: MovieRewrite(keptKeys: [], items: [], timecode: nil))
        for file in [url, copy] {
            #expect(MovieReader.frameTimes(in: try MovieFile(url: file))?.droppedFrames(frameRate: 30) == 6 - frames.count)
        }
    }

    /// The app draws nothing any more: after a second the recording ends, with what it has.
    @Test func aSecondWithoutADrawnFrameEndsTheRecording() async throws {
        let url = Movies.newFile(), drawn = Mutex(0)
        defer { try? FileManager.default.removeItem(at: url) }
        let writer = try #require(
            Self.writer(url, rate: 3) { _, _ in
                if drawn.withLock({ $0 += 1; return $0 }) > 1 { throw SystemMovieRewriter.Failure.refused }
            })
        #expect(try await Self.append(0, to: writer) == .written)
        // Until the encoder is ready again nothing is drawn, so nothing fails.
        var steps: [FrameStep] = []
        while drawn.withLock({ $0 }) < 4 {
            let before = drawn.withLock { $0 }
            let step = writer.append(try TimeLapseWriterTests.frame(at: Double(before)))
            if drawn.withLock({ $0 }) > before { steps.append(step) } else { try await Task.sleep(for: .milliseconds(1)) }
        }
        #expect(steps == [.skipped, .skipped, .full(.cameraStopped)])
        let movie = try await Self.finish(writer, end: .cameraStopped).get()
        #expect(movie.systemEnd == .cameraStopped)
        #expect(try await TimeLapseWriterTests.times(url, rate: 3) == [0])
    }

    /// The free space is read once a second.
    @Test func aRecordingEndsBeforeTheStorageIsFull() async throws {
        let url = Movies.newFile(), storage = TimeLapseWriterTests.Storage()
        defer { try? FileManager.default.removeItem(at: url) }
        // At one frame a second, that is before every frame.
        let writer = try #require(Self.writer(url, rate: 1, freeBytes: { storage.free }))
        #expect(try await Self.append(0, to: writer) == .written)
        storage.free -= 1
        #expect(writer.append(try TimeLapseWriterTests.frame(at: 1)) == .full(.storageFull))
        #expect(try await Self.finish(writer, end: .storageFull).get().systemEnd == .storageFull)
        var reads = 0
        let rarely = try #require(Self.writer(Movies.newFile(), rate: 30, render: Self.drawNothing, freeBytes: { reads += 1; return nil }))
        for index in 0..<31 { _ = rarely.append(try TimeLapseWriterTests.frame(at: Double(index) / 30)) }
        #expect(reads == 2)
        if case .success(let movie) = await Self.finish(rarely) { try FileManager.default.removeItem(at: movie.url) }
    }

    /// Without a frame there is no recording, and a finished writer takes nothing more.
    @Test func nothingWrittenIsNoRecording() async throws {
        for (end, error) in [(nil, RecordingError.recordingFailed), (RecordingEnd.storageFull, .storageFull)] {
            let url = Movies.newFile()
            defer { try? FileManager.default.removeItem(at: url) }
            let writer = try #require(Self.writer(url, hasSound: true))
            writer.append(sound: try Movies.sound())
            #expect(await Self.finish(writer, end: end) == .failure(error))
            #expect(writer.append(try TimeLapseWriterTests.frame(at: 0)) == .full(nil))
        }
    }

    /// A file that was deleted while it was written is not reported as a recording.
    @Test func aFileThatIsGoneIsNoRecording() async throws {
        let url = Movies.newFile()
        let writer = try #require(Self.writer(url))
        #expect(try await Self.append(0, to: writer) == .written)
        try FileManager.default.removeItem(at: url)
        #expect(await Self.finish(writer) == .failure(.recordingFailed))
    }

    @Test func whatAVFoundationRefusesIsNoWriter() {
        #expect(Self.writer(URL(filePath: "/nowhere/a.mov")) == nil)
        #expect(Self.writer(Movies.newFile(), settings: Self.soundSettings) == nil)
        #expect(Self.writer(Movies.newFile(), hasSound: true, soundSettings: [Self.videoSettings]) == nil)
    }

    /// While the encoder isn't ready a frame is left out, and a later one is taken again.
    @Test func aFrameTheEncoderIsNotReadyForIsSkipped() async throws {
        let url = Movies.newFile()
        defer { try? FileManager.default.removeItem(at: url) }
        let settings: [String: Any] = [AVVideoCodecKey: AVVideoCodecType.hevc, AVVideoWidthKey: 3840, AVVideoHeightKey: 2160]
        let writer = try #require(
            Self.writer(url, settings: MovieFrameDrawer.videoSettings(settings, codec: .hevc, bitsPerSecond: nil), render: Self.drawNothing))
        var written = 0, last = FrameStep.written
        while last == .written, written < 300 {
            last = writer.append(try TimeLapseWriterTests.frame(at: Double(written) / 30, width: 3840, height: 2160))
            if last == .written { written += 1 }
        }
        #expect(last == .skipped)
        _ = try await Self.finish(writer).get()
        #expect(try await TimeLapseWriterTests.times(url, rate: 30).count == written)
    }
}
