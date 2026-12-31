import AVFoundation
import NopeCore
import Testing
import VideoToolbox

@testable import NopeCapture

/// Drawing the camera's frames through a look, and the settings they are encoded with (group VP of
/// docs/plans/1.3.0.md). Whole files are tested in ``LookMovieWriterTests``.
struct MovieFrameDrawerTests {
    /// A sample at this second: an 8-bit frame tagged with Rec. 709's matrix.
    static func sample(at seconds: Double) throws -> CMSampleBuffer {
        var made: CVPixelBuffer?
        CVPixelBufferCreate(nil, 16, 8, kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange, nil, &made)
        let buffer = try #require(made)
        CVBufferSetAttachment(buffer, kCVImageBufferYCbCrMatrixKey, kCVImageBufferYCbCrMatrix_ITU_R_709_2, .shouldPropagate)
        return try CMSampleBuffer(
            imageBuffer: buffer, formatDescription: CMVideoFormatDescription(imageBuffer: buffer),
            sampleTiming: CMSampleTimingInfo(
                duration: CMTime(value: 1, timescale: 30), presentationTimeStamp: CMTime(seconds: seconds, preferredTimescale: 600),
                decodeTimeStamp: .invalid))
    }

    /// Each frame goes into a new 10-bit buffer of its size and color, at its own time.
    @Test func eachFrameIsDrawnIntoANewBufferAtItsTime() throws {
        let drawer = MovieFrameDrawer { frame, target in
            #expect(frame !== target)
            #expect(CVPixelBufferGetPixelFormatType(target) == kCVPixelFormatType_420YpCbCr10BiPlanarVideoRange)
            #expect(CVPixelBufferGetWidth(target) == 16 && CVPixelBufferGetHeight(target) == 8)
            let matrix = CVBufferCopyAttachment(target, kCVImageBufferYCbCrMatrixKey, nil) as? String
            #expect(matrix == kCVImageBufferYCbCrMatrix_ITU_R_709_2 as String)
        }
        let first = try drawer.drawn(try Self.sample(at: 0)), second = try drawer.drawn(try Self.sample(at: 1))
        #expect(first.presentationTimeStamp == .zero && first.duration == CMTime(value: 1, timescale: 30))
        #expect(second.presentationTimeStamp.seconds == 1)
        #expect(first.imageBuffer != nil && first.imageBuffer !== second.imageBuffer)
    }

    @Test func whatCannotBeDrawnIsAnError() throws {
        let failing = MovieFrameDrawer { _, _ in throw SystemMovieRewriter.Failure.refused }
        #expect(throws: SystemMovieRewriter.Failure.refused) { try failing.drawn(try Self.sample(at: 0)) }
        let drawer = MovieFrameDrawer { _, _ in Issue.record("there is no frame to draw") }
        #expect(throws: NSError.self) { try drawer.drawn(try SystemMovieRewriterTests.sound()) }
    }

    /// A copy has the frame's format and pixels in a buffer of its own, however its rows are padded.
    @Test(arguments: [
        kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange, kCVPixelFormatType_420YpCbCr10BiPlanarVideoRange,
        kCVPixelFormatType_422YpCbCr10BiPlanarVideoRange,
    ]) func aCopyIsTheFrameInANewBuffer(format: OSType) throws {
        let sample = try TimeLapseWriterTests.frame(at: 2, width: 18, height: 6, format: format)
        let frame = try #require(sample.imageBuffer)
        Self.eachRow(of: frame) { plane, row, bytes in for index in bytes.indices { bytes[index] = UInt8((plane * 90 + row * 20 + index) % 251) } }
        let copy = try MovieFrameDrawer.copying().drawn(sample)
        let pixels = try #require(copy.imageBuffer)
        #expect(pixels !== frame && copy.presentationTimeStamp.seconds == 2 && CVPixelBufferGetPixelFormatType(pixels) == format)
        #expect(Self.rows(of: pixels) == Self.rows(of: frame))
        var padded: CVPixelBuffer?
        CVPixelBufferCreate(nil, 18, 6, format, [kCVPixelBufferBytesPerRowAlignmentKey: 256] as CFDictionary, &padded)
        let wide = try #require(padded)
        #expect(CVPixelBufferGetBytesPerRowOfPlane(wide, 0) != CVPixelBufferGetBytesPerRowOfPlane(frame, 0))
        try MovieFrameDrawer.copy(frame, wide)
        #expect(Self.rows(of: wide) == Self.rows(of: frame))
    }

    /// Pixels that can't be read are an error, never an empty picture.
    @Test func aFrameWithoutPlanesIsNotCopied() throws {
        let packed = try #require(try TimeLapseWriterTests.frame(at: 0).imageBuffer)
        let planar = try #require(try Self.sample(at: 0).imageBuffer)
        #expect(throws: NSError(domain: NSOSStatusErrorDomain, code: Int(kCVReturnInvalidPixelFormat))) {
            try MovieFrameDrawer.copy(packed, packed)
        }
        #expect(throws: NSError.self) { try MovieFrameDrawer.copy(planar, packed) }
    }

    /// Calls with the bytes of each row that hold pixels, without the padding.
    private static func eachRow(of buffer: CVPixelBuffer, _ body: (_ plane: Int, _ row: Int, UnsafeMutableRawBufferPointer) -> Void) {
        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
        let bytesPerSample = CVPixelBufferGetPixelFormatType(buffer) == kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange ? 1 : 2
        for plane in 0..<CVPixelBufferGetPlaneCount(buffer) {
            guard let base = CVPixelBufferGetBaseAddressOfPlane(buffer, plane) else { continue }
            let count = CVPixelBufferGetWidthOfPlane(buffer, plane) * bytesPerSample * (plane == 0 ? 1 : 2)
            for row in 0..<CVPixelBufferGetHeightOfPlane(buffer, plane) {
                body(plane, row, UnsafeMutableRawBufferPointer(start: base + row * CVPixelBufferGetBytesPerRowOfPlane(buffer, plane), count: count))
            }
        }
    }

    /// The pixels, row by row.
    private static func rows(of buffer: CVPixelBuffer) -> [[UInt8]] {
        var rows: [[UInt8]] = []
        eachRow(of: buffer) { _, _, bytes in rows.append(Array(bytes)) }
        return rows
    }

    /// A system call that made nothing is an error with its result.
    @Test func whatTheSystemDidNotMakeIsAnError() throws {
        #expect(try MovieFrameDrawer.required(7, 0) == 7)
        #expect(throws: NSError(domain: NSOSStatusErrorDomain, code: -6660)) {
            try MovieFrameDrawer.required(Int?.none, -6660)
        }
    }

    // MARK: - Settings

    @Test func theProfileIsVideoToolboxsOwn() {
        #expect(MovieFrameDrawer.hevcMain10 == kVTProfileLevel_HEVC_Main10_AutoLevel as String)
    }

    /// iOS's own settings, with 10 bits and the plan's data rate, which is never less than iOS's.
    @Test func theEncoderHasTenBitsAndTheDataRate() throws {
        let recommended: [String: Any] = [
            AVVideoWidthKey: 1920,
            AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 5, AVVideoProfileLevelKey: "8", AVVideoExpectedSourceFrameRateKey: 30],
        ]
        for (rate, expected) in [(Int?.none, 5), (4, 5), (9, 9)] {
            let settings = MovieFrameDrawer.videoSettings(recommended, codec: .hevc, bitsPerSecond: rate)
            #expect(settings[AVVideoWidthKey] as? Int == 1920)
            let compression = try #require(settings[AVVideoCompressionPropertiesKey] as? [String: Any])
            #expect(compression[AVVideoAverageBitRateKey] as? Int == expected && compression[AVVideoExpectedSourceFrameRateKey] as? Int == 30)
            #expect(compression[AVVideoProfileLevelKey] as? String == MovieFrameDrawer.hevcMain10)
        }
        let bare = MovieFrameDrawer.videoSettings([:], codec: .hevc, bitsPerSecond: nil)[AVVideoCompressionPropertiesKey] as? [String: Any]
        #expect(bare?.count == 1)
    }

    /// A ProRes codec has one profile and its own data rate: the system's settings are used as they
    /// are, whatever rate the plan names.
    @Test(arguments: VideoFormat.Codec.allCases.filter { $0 != .hevc })
    func aProResEncoderHasTheSystemsSettings(codec: VideoFormat.Codec) throws {
        let recommended: [String: Any] = [AVVideoCodecKey: "apcn", AVVideoWidthKey: 1920, AVVideoHeightKey: 1080]
        let settings = MovieFrameDrawer.videoSettings(recommended, codec: codec, bitsPerSecond: 9)
        #expect(settings.count == 3 && settings[AVVideoCompressionPropertiesKey] == nil)
        #expect(settings[AVVideoCodecKey] as? String == "apcn" && settings[AVVideoWidthKey] as? Int == 1920)
    }
}
