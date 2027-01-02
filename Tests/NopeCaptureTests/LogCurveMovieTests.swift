import AVFoundation
import Testing

@testable import NopeCapture
@_spi(NopeInternals) @testable import NopeCore

/// The box that names a picture's log curve, in files the system's own writer makes (docs/PRIVACY.md,
/// "The log curve"). A functional test, because only these files show that the system writes the box
/// and that a copy keeps it; a test build refused an iPhone's Apple Log recordings because the read-back
/// didn't know it. The decisions are unit-tested in `NopeCoreTests`.
struct LogCurveMovieTests {
    /// The codecs written. The Simulator has no ProRes encoder (`AVAssetWriter` ends with "The encoder
    /// required for this media cannot be found", iOS 27.2), so there it is HEVC, whose sample entry holds the same
    /// box (compared on a Mac, 2026-12-28); a device writes both.
    static let codecs: [VideoFormat.Codec] = {
        #if targetEnvironment(simulator)
            [.hevc]
        #else
            [.proRes422HQ, .hevc]
        #endif
    }()

    /// Writes a movie of ten frames marked with a log curve, as the camera marks its frames, or as HLG.
    static func movie(_ codec: VideoFormat.Codec, curve: VideoFormat.LogCurve?) async throws -> URL {
        let url = SystemMovieRewriterTests.newFile()
        let writer = try AVAssetWriter(outputURL: url, fileType: .mov)
        let type: AVVideoCodecType = codec == .hevc ? .hevc : .proRes422HQ
        let settings: [String: Any] = [AVVideoCodecKey: type, AVVideoWidthKey: 640, AVVideoHeightKey: 360]
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: settings)
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input)
        writer.add(input)
        try #require(writer.startWriting(), "\(String(describing: writer.error))")
        writer.startSession(atSourceTime: .zero)
        for frame in 0..<10 {
            var buffer: CVPixelBuffer?
            CVPixelBufferCreate(
                nil, 640, 360, kCVPixelFormatType_422YpCbCr10BiPlanarVideoRange,
                [kCVPixelBufferIOSurfacePropertiesKey: [:]] as CFDictionary, &buffer)
            let picture = try #require(buffer)
            CVBufferSetAttachment(picture, kCVImageBufferColorPrimariesKey, kCVImageBufferColorPrimaries_ITU_R_2020, .shouldPropagate)
            CVBufferSetAttachment(picture, kCVImageBufferYCbCrMatrixKey, kCVImageBufferYCbCrMatrix_ITU_R_2020, .shouldPropagate)
            switch curve {
            case .appleLog:
                CVBufferSetAttachment(
                    picture, kCVImageBufferLogTransferFunctionKey, kCVImageBufferLogTransferFunction_AppleLog, .shouldPropagate)
            case .appleLog2:
                CVBufferSetAttachment(
                    picture, kCVImageBufferLogTransferFunctionKey, kCVImageBufferLogTransferFunction_AppleLog2, .shouldPropagate)
            case nil:
                CVBufferSetAttachment(
                    picture, kCVImageBufferTransferFunctionKey, kCVImageBufferTransferFunction_ITU_R_2100_HLG, .shouldPropagate)
            }
            while !input.isReadyForMoreMediaData { try await Task.sleep(for: .milliseconds(1)) }
            try #require(
                adaptor.append(picture, withPresentationTime: CMTime(value: CMTimeValue(frame), timescale: 30)),
                "\(String(describing: writer.error))")
        }
        input.markAsFinished()
        await writer.finishWriting()
        try #require(writer.status == .completed, "\(String(describing: writer.error))")
        return url
    }

    /// The plan of a recording with every detail off, in a codec and with a curve.
    static func plan(_ codec: VideoFormat.Codec, curve: VideoFormat.LogCurve?, timecode: MovieTimecode? = nil) -> MovieMetadataPlan {
        var plan = MovieMetadataPlan(
            settings: MetadataSettings(),
            options: MovieMetadataOptions(
                policy: .documented, softwareName: "", appVersion: "", systemVersion: "", timecodeWithoutDate: .omitted),
            codec: codec, startedAt: Date(timeIntervalSince1970: 0), timeZone: .gmt, location: nil, logCurve: curve)
        plan.timecode = timecode
        return plan
    }

    /// A Log recording is saved, copied with its timecode: the copy names the curve, and nothing else that
    /// isn't allowed is in it. Without the curve in its plan, or with the other curve, it is refused.
    @Test(arguments: Self.codecs, [VideoFormat.LogCurve.appleLog, .appleLog2])
    func aLogRecordingIsSavedWithItsCurvesNameOnly(codec: VideoFormat.Codec, curve: VideoFormat.LogCurve) async throws {
        let source = try await Self.movie(codec, curve: curve)
        defer { try? FileManager.default.removeItem(at: source) }
        let recorded = MovieHeaderTimesTests.self
        let before = try recorded.inventory(source)
        #expect(before.tracks.flatMap(\.entries).map(\.logCurveName) == [curve.movieName])

        var unmarked = Self.plan(codec, curve: nil).allowlist()
        unmarked.allowsHeaderDates = true
        #expect(unmarked.violations(in: before) == [.unexpectedBox("logs")])
        var other = Self.plan(codec, curve: curve == .appleLog ? .appleLog2 : .appleLog).allowlist()
        other.allowsHeaderDates = true
        #expect(other.violations(in: before) == [.unexpectedName(curve.movieName)])
        await #expect(throws: RecordingError.metadataNotAllowed) {
            try await MoviePreparer(rewriter: SystemMovieRewriterTests.rewriter)
                .prepare(source, plan: Self.plan(codec, curve: nil), files: recorded.files)
        }

        let picture = try await SystemMovieRewriterTests.samples(source)
        let timecode = MovieTimecode(frameNumber: 108_005, frameRate: 30)
        let prepared = try await MoviePreparer(rewriter: SystemMovieRewriterTests.rewriter)
            .prepare(source, plan: Self.plan(codec, curve: curve, timecode: timecode), files: recorded.files)
        defer { try? FileManager.default.removeItem(at: prepared.url) }
        #expect(prepared.url != source && prepared.hasPlannedTimecode)
        try await recorded.expectBlankAndPlayable(prepared, tracks: ["tmcd", "vide"])
        let after = try recorded.inventory(prepared.url).tracks.filter { $0.handler == "vide" }.flatMap(\.entries)
        #expect(after.map(\.logCurveName) == [curve.movieName])
        #expect(try await SystemMovieRewriterTests.samples(prepared.url) == picture)
    }

    /// A recording that isn't Log has no such box, and is saved as before.
    @Test(arguments: Self.codecs) func aRecordingThatIsNotLogNamesNoCurve(codec: VideoFormat.Codec) async throws {
        let source = try await Self.movie(codec, curve: nil)
        defer { try? FileManager.default.removeItem(at: source) }
        let prepared = try await MoviePreparer(rewriter: nil)
            .prepare(source, plan: Self.plan(codec, curve: nil), files: MovieHeaderTimesTests.files)
        #expect(prepared.url == source)
        #expect(prepared.inventory.tracks.flatMap(\.entries).allSatisfy { $0.logCurveName == nil && !$0.extensions.contains("logs") })
    }
}
