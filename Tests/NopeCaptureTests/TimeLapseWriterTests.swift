import AVFoundation
@_spi(NopeInternals) import NopeCore
import Synchronization
import Testing

@testable import NopeCapture

/// A time-lapse's file, written from frames made here. Functional tests, as for the rewriter: only
/// the system's writer and reader show which frames a file holds and when they play. Which frames
/// are due is unit-tested in `NopeCoreTests` (`TimeLapseTests`).
struct TimeLapseWriterTests {
    static var settings: [String: Any] {
        [AVVideoCodecKey: AVVideoCodecType.hevc, AVVideoWidthKey: 64, AVVideoHeightKey: 64]
    }

    /// A camera frame at a time, in seconds, rounded to the clock's time units: 600 a second holds every
    /// frame of a whole rate, and a broadcast rate needs its own (30,000 a second at 29.97).
    static func frame(
        at seconds: Double, clock: CMTimeScale = 600, width: Int = 64, height: Int = 64, format: OSType = kCVPixelFormatType_32BGRA
    ) throws -> CMSampleBuffer {
        var pixels: CVPixelBuffer?
        CVPixelBufferCreate(nil, width, height, format, nil, &pixels)
        let buffer = try #require(pixels)
        // Rounded, because `CMTime(seconds:preferredTimescale:)` cuts off: 100 + 11/30 would be 100.365.
        let time = CMTime(value: CMTimeValue((seconds * Double(clock)).rounded()), timescale: clock)
        let timing = CMSampleTimingInfo(
            duration: CMTime(value: 1, timescale: 30), presentationTimeStamp: time, decodeTimeStamp: .invalid)
        return try CMSampleBuffer(
            imageBuffer: buffer, formatDescription: CMVideoFormatDescription(imageBuffer: buffer), sampleTiming: timing)
    }

    /// A writer into a new file.
    static func writer(
        _ url: URL, interval: Double? = 2, rate: Int = 25, settings: [String: Any] = settings, rotation: Double = 0,
        render: MovieFrameRenderer? = nil, freeBytes: @escaping () -> Int64? = { nil }
    ) -> TimeLapseWriter? {
        let timeLapse = TimeLapse(interval: interval, playbackRate: rate)
        return TimeLapseWriter(
            url, timeLapse: timeLapse, cameraFrameRate: 1,
            settings: TimeLapseWriter.videoSettings(settings, codec: .hevc, timeLapse: timeLapse, bitsPerSecond: nil), rotation: rotation,
            metadata: [MovieMetadataItem(key: "com.apple.quicktime.author", text: "Ann")], render: render, freeBytes: freeBytes)
    }

    /// Free space a test changes.
    final class Storage {
        var free = TimeLapseWriter.reservedBytes
    }

    static func newFile() -> URL { FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).mov") }

    static func finish(_ writer: TimeLapseWriter, end: RecordingEnd? = nil) async -> Result<RecordedMovie, RecordingError> {
        await withCheckedContinuation { continuation in writer.finish(end: end) { continuation.resume(returning: $0) } }
    }

    /// Appends a frame, again while the encoder isn't ready for it.
    static func append(_ seconds: Double, to writer: TimeLapseWriter, isDue: Bool = true) async throws -> FrameStep {
        let frame = try frame(at: seconds)
        for _ in 0..<1000 {
            let step = writer.append(frame)
            if !isDue || step != .skipped { return step }
            try await Task.sleep(for: .milliseconds(1))
        }
        return .skipped
    }

    /// The times a movie's frames play at, in frames of its rate.
    static func times(_ url: URL, rate: Int) async throws -> [Double] {
        let asset = AVURLAsset(url: url)
        let track = try #require(try await asset.loadTracks(withMediaType: .video).first)
        let reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: nil)
        reader.add(output)
        reader.startReading()
        var times: [Double] = []
        while let sample = output.copyNextSampleBuffer() {
            if sample.numSamples > 0 { times.append((sample.presentationTimeStamp.seconds * Double(rate)).rounded()) }
        }
        return times
    }

    /// One frame every two seconds plays 25 a second, upright and with its details.
    @Test func theFramesThatAreDuePlayOneAfterTheOther() async throws {
        let url = Self.newFile()
        defer { try? FileManager.default.removeItem(at: url) }
        let writer = try #require(Self.writer(url, rotation: 90))
        for second in 0..<10 {
            // A time-lapse can't be paused: both change nothing.
            if second == 4 { writer.pause() }
            if second == 6 { writer.resume() }
            let isDue = second.isMultiple(of: 2)
            // The camera's clock doesn't start at zero.
            #expect(try await Self.append(100 + Double(second), to: writer, isDue: isDue) == (isDue ? .written : .skipped))
        }
        let movie = try await Self.finish(writer).get()
        #expect(movie.url == url && movie.duration == 0.2 && movie.byteCount > 0)
        #expect(movie.systemEnd == nil && movie.selection == nil && movie.missedFrames == 0)
        #expect(try await Self.times(url, rate: 25) == [0, 1, 2, 3, 4])
        let asset = AVURLAsset(url: url)
        let track = try #require(try await asset.loadTracks(withMediaType: .video).first)
        #expect(try await track.load(.preferredTransform).b == 1)
        #expect(try await asset.load(.metadata).contains { $0.identifier == .quickTimeMetadataAuthor })
    }

    /// With a look, each frame that is due is drawn, and only those; sound has no place in the file.
    @Test func aLookIsDrawnOnTheFramesThatAreDue() async throws {
        let url = Self.newFile(), drawn = Mutex(0)
        defer { try? FileManager.default.removeItem(at: url) }
        let render: MovieFrameRenderer = { frame, target in
            drawn.withLock { $0 += 1 }
            try SystemMovieRewriterTests.whiten(frame, target)
        }
        let writer = try #require(
            Self.writer(url, settings: MovieFrameDrawer.videoSettings(Self.settings, codec: .hevc, bitsPerSecond: nil), render: render))
        writer.append(sound: try SystemMovieRewriterTests.sound())
        for second in 0..<6 {
            let isDue = second.isMultiple(of: 2)
            #expect(try await Self.append(Double(second), to: writer, isDue: isDue) == (isDue ? .written : .skipped))
        }
        _ = try await Self.finish(writer).get()
        #expect(drawn.withLock { $0 } == 3)
        let frames = try await SystemMovieRewriterTests.frames(url)
        #expect(frames.count == 3 && frames.allSatisfy { abs($0.luma - 940) <= 8 }, "\(frames.map(\.luma))")
        #expect(MovieInventory(reading: try MovieFile(url: url)).tracks.map(\.handler) == ["vide"])
    }

    /// A due frame that can't be drawn ends the time-lapse: one left out would shift all the others.
    @Test func aFrameThatCannotBeDrawnEndsTheTimeLapse() throws {
        let url = Self.newFile()
        defer { try? FileManager.default.removeItem(at: url) }
        let refuse: MovieFrameRenderer = { _, _ in throw SystemMovieRewriter.Failure.refused }
        let writer = try #require(Self.writer(url, render: refuse))
        #expect(writer.append(try Self.frame(at: 0)) == .full(nil))
    }

    /// One picture track and no fragments, which the read-back refuses.
    @Test func theFileIsWhole() async throws {
        let url = Self.newFile()
        defer { try? FileManager.default.removeItem(at: url) }
        let writer = try #require(Self.writer(url))
        #expect(try await Self.append(0, to: writer) == .written)
        _ = try await Self.finish(writer).get()
        let inventory = MovieInventory(reading: try MovieFile(url: url))
        #expect(inventory.problems.isEmpty)
        #expect(inventory.tracks.map(\.handler) == ["vide"])
        #expect(!inventory.boxes.contains { $0.contains("moof") || $0.contains("mvex") }, "no movie fragments")
    }

    @Test func aTimeLapseEndsBeforeTheStorageIsFull() async throws {
        let url = Self.newFile()
        defer { try? FileManager.default.removeItem(at: url) }
        let storage = Storage()
        let writer = try #require(Self.writer(url, freeBytes: { storage.free }))
        #expect(try await Self.append(0, to: writer) == .written)
        storage.free -= 1
        #expect(try await Self.append(2, to: writer) == .full(.storageFull))
        let movie = try await Self.finish(writer, end: .storageFull).get()
        #expect(movie.systemEnd == .storageFull)
        #expect(try await Self.times(url, rate: 25) == [0])
    }

    /// Without a frame there is no recording.
    @Test func nothingWrittenIsNoRecording() async throws {
        for (end, error) in [(nil, RecordingError.recordingFailed), (RecordingEnd.storageFull, .storageFull)] {
            let url = Self.newFile()
            defer { try? FileManager.default.removeItem(at: url) }
            let writer = try #require(Self.writer(url))
            #expect(await Self.finish(writer, end: end) == .failure(error))
            #expect(try Self.frameIsRefused(by: writer))
        }
    }

    /// Whether a finished writer takes no more frames.
    static func frameIsRefused(by writer: TimeLapseWriter) throws -> Bool { writer.append(try frame(at: 0)) == .full(nil) }

    @Test func aFileThatCannotBeStartedIsRefused() throws {
        #expect(Self.writer(URL(filePath: "/nowhere/a.mov")) == nil)
        #expect(Self.writer(Self.newFile(), settings: [AVVideoCodecKey: "none", AVVideoWidthKey: 64, AVVideoHeightKey: 64]) == nil)
    }

    /// Settings of another kind of media are refused before the file is started.
    @Test func settingsThatAreNoPicturesAreRefused() {
        #expect(Self.writer(Self.newFile(), settings: [AVFormatIDKey: kAudioFormatMPEG4AAC]) == nil)
    }

    /// While the encoder isn't ready a due frame is left out, and a later one takes its place.
    @Test func aFrameTheEncoderIsNotReadyForIsSkipped() async throws {
        let url = Self.newFile()
        defer { try? FileManager.default.removeItem(at: url) }
        let settings: [String: Any] = [AVVideoCodecKey: AVVideoCodecType.hevc, AVVideoWidthKey: 3840, AVVideoHeightKey: 2160]
        let writer = try #require(Self.writer(url, settings: settings))
        var written = 0
        var last = FrameStep.written
        while last == .written, written < 300 {
            last = writer.append(try Self.frame(at: Double(written) * 2, width: 3840, height: 2160))
            if last == .written { written += 1 }
        }
        #expect(last == .skipped)
        #expect(try await Self.append(Double(written) * 2 + 1, to: writer) == .written)
        _ = try await Self.finish(writer).get()
        #expect(try await Self.times(url, rate: 25).count == written + 1)
    }

    /// A frame the encoder can't read ends the recording without a file.
    ///
    /// The encoder refuses the frame a moment after it was appended, so the writer can fail at any
    /// point of `finish`, also between its look at the writer's status and the calls after it. This
    /// test ended with a crash in `endSession(atSourceTime:)` in about 1 of 300 runs (iOS 27.2
    /// Simulator, 2026-12-24) while `finish` called it.
    @Test func aFrameTheEncoderCannotReadIsNoRecording() async throws {
        let url = Self.newFile()
        defer { try? FileManager.default.removeItem(at: url) }
        let writer = try #require(Self.writer(url))
        #expect(try await Self.append(0, to: writer) == .written)
        _ = writer.append(try Self.frame(at: 2, format: kCVPixelFormatType_16Gray))
        #expect(await Self.finish(writer) == .failure(.recordingFailed))
    }

    /// A file that was deleted while it was written is not reported as a recording.
    @Test func aFileThatIsGoneIsNoRecording() async throws {
        let url = Self.newFile()
        let writer = try #require(Self.writer(url))
        #expect(try await Self.append(0, to: writer) == .written)
        try FileManager.default.removeItem(at: url)
        #expect(await Self.finish(writer) == .failure(.recordingFailed))
    }

    @Test func onlyAFullDiskIsCalledSo() {
        let full = NSError(domain: AVFoundationErrorDomain, code: AVError.Code.diskFull.rawValue)
        #expect(TimeLapseWriter.error(for: full) == .storageFull)
        #expect(TimeLapseWriter.error(for: NSError(domain: "x", code: 1)) == .recordingFailed)
        #expect(TimeLapseWriter.error(for: nil) == .recordingFailed)
    }

    /// HEVC holds no frame back, and an automatic time-lapse's frames stand alone; ProRes is as the
    /// system recommends.
    @Test func theEncoderKeepsFramesInOrder() throws {
        let recommended: [String: Any] = [AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 5]]
        func compression(_ settings: [String: Any], _ codec: VideoFormat.Codec, _ interval: Double?, _ rate: Int? = nil) -> [String: Any]? {
            TimeLapseWriter.videoSettings(
                settings, codec: codec, timeLapse: TimeLapse(interval: interval, playbackRate: 30), bitsPerSecond: rate)[
                    AVVideoCompressionPropertiesKey] as? [String: Any]
        }
        let fixed = try #require(compression(recommended, .hevc, 2))
        #expect(fixed[AVVideoAverageBitRateKey] as? Int == 5)
        #expect(fixed[AVVideoAllowFrameReorderingKey] as? Bool == false && fixed[AVVideoMaxKeyFrameIntervalKey] == nil)
        #expect(compression([:], .hevc, nil)?[AVVideoMaxKeyFrameIntervalKey] as? Int == 1)
        #expect(compression(recommended, .proRes422HQ, nil)?.count == 1)
        let raised = try #require(compression(recommended, .hevc, 2, 9))
        #expect(raised[AVVideoAverageBitRateKey] as? Int == 9 && raised[AVVideoAllowFrameReorderingKey] as? Bool == false)
        #expect(compression(recommended, .hevc, 2, 4)?[AVVideoAverageBitRateKey] as? Int == 5, "never less than iOS's own")
    }

    // MARK: - Leaving frames out

    /// An automatic time-lapse's copy holds the chosen frames, unchanged, and a timecode as long.
    @Test func aCopyKeepsTheChosenFrames() async throws {
        let url = Self.newFile()
        defer { try? FileManager.default.removeItem(at: url) }
        let writer = try #require(Self.writer(url, interval: nil))
        for index in 0..<6 { #expect(try await Self.append(Double(index), to: writer) == .written) }
        _ = try await Self.finish(writer).get()
        let selection = MovieFrameSelection(frames: [0, 2, 5], playbackRate: 25)
        let copy = Self.newFile()
        defer { try? FileManager.default.removeItem(at: copy) }
        try await SystemMovieRewriterTests.rewriter.rewrite(
            url, to: copy,
            as: MovieRewrite(
                keptKeys: [], items: [], timecode: MovieTimecode(frameNumber: 0, frameRate: 25), selection: selection))
        #expect(try await Self.times(copy, rate: 25) == [0, 1, 2])
        #expect(try await AVURLAsset(url: copy).load(.duration).seconds == selection.duration)
        let all = try await SystemMovieRewriterTests.samples(url)
        #expect(try await SystemMovieRewriterTests.samples(copy) == [all[0], all[2], all[5]])
    }

    /// A recording longer than the writer takes at once is copied whole.
    @Test func aLongRecordingIsCopiedWhole() async throws {
        let (url, copy) = (Self.newFile(), Self.newFile())
        defer { for file in [url, copy] { try? FileManager.default.removeItem(at: file) } }
        let writer = try #require(Self.writer(url, interval: nil))
        for index in 0..<600 { #expect(try await Self.append(Double(index), to: writer) == .written) }
        _ = try await Self.finish(writer).get()
        try await SystemMovieRewriterTests.rewriter.rewrite(
            url, to: copy,
            as: MovieRewrite(
                keptKeys: [], items: [], timecode: MovieTimecode(frameNumber: 0, frameRate: 25), selection: nil))
        #expect(try await SystemMovieRewriterTests.samples(copy) == SystemMovieRewriterTests.samples(url))
    }

    /// A frame the recording doesn't have: no copy, rather than one without it.
    @Test func aMissingFrameIsNoCopy() async throws {
        let url = try await SystemMovieRewriterTests.movie([])
        let copy = Self.newFile()
        defer { for file in [url, copy] { try? FileManager.default.removeItem(at: file) } }
        await #expect(throws: RecordingError.saveFailed) {
            try await SystemMovieRewriterTests.rewriter.rewrite(
                url, to: copy,
                as: MovieRewrite(
                    keptKeys: [], items: [], timecode: nil, selection: MovieFrameSelection(frames: [0, 99], playbackRate: 25)))
        }
    }

    /// Buffers without a frame aren't counted.
    @Test func emptyBuffersAreNotFrames() throws {
        var empty: CMSampleBuffer?
        CMSampleBufferCreateReady(
            allocator: nil, dataBuffer: nil, formatDescription: nil, sampleCount: 0, sampleTimingEntryCount: 0,
            sampleTimingArray: nil, sampleSizeEntryCount: 0, sampleSizeArray: nil, sampleBufferOut: &empty)
        var source = [try #require(empty), try Self.frame(at: 0), try Self.frame(at: 1)]
        let selector = FrameSelector(MovieFrameSelection(frames: [1], playbackRate: 25)) {
            source.isEmpty ? nil : source.removeFirst()
        }
        #expect(!selector.isComplete)
        #expect(try selector.next()?.presentationTimeStamp.seconds == 0)
        #expect(selector.isComplete && source.isEmpty)
        #expect(try selector.next() == nil)
    }
}
