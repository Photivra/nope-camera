import AVFoundation
import Synchronization
import Testing
import VideoToolbox

@testable import NopeCapture

/// Drawing a movie's frames through a look, and the settings the copy is decoded and encoded with
/// (group VP of docs/plans/1.3.0.md). The whole copy is tested in ``SystemMovieRewriterTests``.
struct MovieFrameStylerTests {
    /// A sample at this second: a frame tagged with Rec. 709's matrix, or one without a picture.
    static func sample(at seconds: Double, hasFrame: Bool = true) throws -> CMSampleBuffer {
        guard hasFrame else {
            var empty: CMSampleBuffer?
            CMSampleBufferCreateReady(
                allocator: nil, dataBuffer: nil, formatDescription: nil, sampleCount: 0, sampleTimingEntryCount: 0,
                sampleTimingArray: nil, sampleSizeEntryCount: 0, sampleSizeArray: nil, sampleBufferOut: &empty)
            return try #require(empty)
        }
        var made: CVPixelBuffer?
        CVPixelBufferCreate(nil, 16, 8, kCVPixelFormatType_420YpCbCr10BiPlanarVideoRange, nil, &made)
        let buffer = try #require(made)
        CVBufferSetAttachment(buffer, kCVImageBufferYCbCrMatrixKey, kCVImageBufferYCbCrMatrix_ITU_R_709_2, .shouldPropagate)
        return try CMSampleBuffer(
            imageBuffer: buffer, formatDescription: CMVideoFormatDescription(imageBuffer: buffer),
            sampleTiming: CMSampleTimingInfo(
                duration: CMTime(value: 1, timescale: 30), presentationTimeStamp: CMTime(seconds: seconds, preferredTimescale: 600),
                decodeTimeStamp: .invalid))
    }

    @Test func eachFrameIsDrawnIntoANewBufferAtItsTime() throws {
        var source = [try Self.sample(at: 0, hasFrame: false), try Self.sample(at: 0), try Self.sample(at: 1)]
        let original = source[1].imageBuffer
        let parts = Mutex<[Double]>([])
        let styler = MovieFrameStyler(
            render: { frame, target in
                #expect(frame !== target)
                #expect(CVPixelBufferGetPixelFormatType(target) == CVPixelBufferGetPixelFormatType(frame))
                #expect(CVPixelBufferGetWidth(target) == 16 && CVPixelBufferGetHeight(target) == 8)
                let matrix = CVBufferCopyAttachment(target, kCVImageBufferYCbCrMatrixKey, nil) as? String
                #expect(matrix == kCVImageBufferYCbCrMatrix_ITU_R_709_2 as String)
            }, duration: 2, progress: { part in parts.withLock { $0.append(part) } },
            next: { source.isEmpty ? nil : source.removeFirst() }, didFail: { Issue.record("nothing fails") })
        let first = try #require(styler.next())
        #expect(first.presentationTimeStamp == .zero && first.duration == CMTime(value: 1, timescale: 30))
        #expect(first.imageBuffer != nil && first.imageBuffer !== original)
        #expect(styler.next()?.presentationTimeStamp.seconds == 1)
        #expect(styler.next() == nil && styler.error == nil)
        #expect(parts.withLock { $0 } == [0.5], "each percent once, and not 0")
    }

    @Test func aFrameThatCannotBeDrawnEndsTheCopy() throws {
        var source = [try Self.sample(at: 0), try Self.sample(at: 1)], failures = 0
        let styler = MovieFrameStyler(
            render: { _, _ in throw SystemMovieRewriter.Failure.refused }, duration: 2, progress: { _ in },
            next: { source.isEmpty ? nil : source.removeFirst() }, didFail: { failures += 1 })
        #expect(styler.next() == nil && styler.next() == nil)
        #expect(styler.error is SystemMovieRewriter.Failure && failures == 1 && source.count == 1)
    }

    /// A length of zero gives no part done, rather than a value that isn't a number.
    @Test func aRecordingWithoutALengthReportsNothing() throws {
        var source = [try Self.sample(at: 0)]
        let styler = MovieFrameStyler(
            render: { _, _ in }, duration: 0, progress: { _ in Issue.record("no part is known") },
            next: { source.isEmpty ? nil : source.removeFirst() }, didFail: {})
        #expect(styler.next() != nil)
    }

    /// A system call that made nothing is an error with its result.
    @Test func whatTheSystemDidNotMakeIsAnError() throws {
        #expect(try MovieFrameStyler.required(7, 0) == 7)
        #expect(throws: NSError(domain: NSOSStatusErrorDomain, code: -6660)) {
            try MovieFrameStyler.required(Int?.none, -6660)
        }
    }

    // MARK: - Settings

    @Test func theProfileIsVideoToolboxsOwn() {
        #expect(MovieFrameStyler.hevcMain10 == kVTProfileLevel_HEVC_Main10_AutoLevel as String)
    }

    /// A format of this size with these color names.
    static func format(_ extensions: [CFString: CFString]) throws -> CMFormatDescription {
        var format: CMFormatDescription?
        CMVideoFormatDescriptionCreate(
            allocator: nil, codecType: kCMVideoCodecType_HEVC, width: 1920, height: 1080, extensions: extensions as CFDictionary,
            formatDescriptionOut: &format)
        return try #require(format)
    }

    @Test func theCopyKeepsTheSizeTheColorAndTheDataRate() throws {
        let format = try Self.format([
            kCMFormatDescriptionExtension_ColorPrimaries: kCMFormatDescriptionColorPrimaries_P3_D65,
            kCMFormatDescriptionExtension_TransferFunction: kCMFormatDescriptionTransferFunction_ITU_R_709_2,
            kCMFormatDescriptionExtension_YCbCrMatrix: kCMFormatDescriptionYCbCrMatrix_ITU_R_709_2,
        ])
        let settings = MovieFrameStyler.encodedSettings(format, bitRate: 25_000_000)
        #expect(settings[AVVideoCodecKey] as? AVVideoCodecType == .hevc)
        #expect(settings[AVVideoWidthKey] as? Int == 1920 && settings[AVVideoHeightKey] as? Int == 1080)
        let compression = try #require(settings[AVVideoCompressionPropertiesKey] as? [String: Any])
        #expect(compression[AVVideoAverageBitRateKey] as? Int == 25_000_000)
        #expect(compression[AVVideoProfileLevelKey] as? String == MovieFrameStyler.hevcMain10)
        #expect(
            settings[AVVideoColorPropertiesKey] as? [String: String] == [
                AVVideoColorPrimariesKey: AVVideoColorPrimaries_P3_D65, AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2,
                AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2,
            ])
    }

    /// An unknown data rate or color is left to the encoder.
    @Test func whatIsNotKnownIsLeftOut() throws {
        let format = try Self.format([kCMFormatDescriptionExtension_ColorPrimaries: kCMFormatDescriptionColorPrimaries_P3_D65])
        for rate in [Float.nan, .infinity, 0, -1] {
            let settings = MovieFrameStyler.encodedSettings(format, bitRate: rate)
            #expect(settings[AVVideoColorPropertiesKey] == nil)
            #expect((settings[AVVideoCompressionPropertiesKey] as? [String: Any])?[AVVideoAverageBitRateKey] == nil)
        }
    }
}
