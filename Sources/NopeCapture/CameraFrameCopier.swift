import CoreVideo
import Foundation

/// Copies the camera's frames, so that the GPU never reads a buffer the encoder of the unmodified video
/// may be reading.
///
/// With Also Save Unmodified, `AVCaptureMovieFileOutput` encodes the same camera frames that
/// ``SystemFrameRecorder`` has drawn through a look, and nothing orders the two. Apple says that the
/// camera's sample buffers may "directly reference pools of memory" shared with the device's other
/// capture inputs, and advises a copy for longer use:
/// <https://developer.apple.com/documentation/avfoundation/avcapturevideodataoutputsamplebufferdelegate/captureoutput(_:didoutput:from:)>.
/// On an iPad with an A13 chip, in a speed test with made-up frames, drawing a 4K or 4032 × 3024 frame
/// that an encoder had just been given made the GPU give up after 5 to 17 seconds; with frames that had
/// rested, hundreds were drawn.
///
/// **Assumption** until a device shows it: that the movie output shares the buffer, which Apple doesn't
/// say, and that the processor can read a frame while an encoder does.
///
/// Not `Sendable`: one recording uses it, from one queue.
struct CameraFrameCopier {
    /// The pixel formats it copies: 8 or 10 bits, in a plane of brightness and one of color, in rows of
    /// plain samples. A compressed format's bytes aren't laid out in rows.
    static let formats: Set<OSType> = [
        kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange, kCVPixelFormatType_420YpCbCr8BiPlanarFullRange,
        kCVPixelFormatType_420YpCbCr10BiPlanarVideoRange, kCVPixelFormatType_420YpCbCr10BiPlanarFullRange,
        kCVPixelFormatType_422YpCbCr10BiPlanarVideoRange, kCVPixelFormatType_422YpCbCr10BiPlanarFullRange,
    ]

    /// The buffers frames are copied into, made with the first frame's size and format.
    private var pool: CVPixelBufferPool?

    /// Copies a frame, with its color.
    ///
    /// - Parameter frame: The camera's frame. Every frame has the first one's size and format.
    /// - Returns: The copy, or the frame itself in a format that isn't one of ``formats``.
    /// - Throws: Core Video's error.
    mutating func copy(_ frame: CVPixelBuffer) throws -> CVPixelBuffer {
        let format = CVPixelBufferGetPixelFormatType(frame)
        guard Self.formats.contains(format) else { return frame }
        let pool = try pool ?? MovieFrameDrawer.makePool(for: frame, format: format)
        self.pool = pool
        var made: CVPixelBuffer?
        let status = CVPixelBufferPoolCreatePixelBuffer(nil, pool, &made)
        let copy = try MovieFrameDrawer.required(made, status)
        CVBufferPropagateAttachments(frame, copy)
        try Self.check(CVPixelBufferLockBaseAddress(frame, .readOnly))
        defer { CVPixelBufferUnlockBaseAddress(frame, .readOnly) }
        try Self.check(CVPixelBufferLockBaseAddress(copy, []))
        defer { CVPixelBufferUnlockBaseAddress(copy, []) }
        for plane in 0..<CVPixelBufferGetPlaneCount(frame) {
            let source = try MovieFrameDrawer.required(CVPixelBufferGetBaseAddressOfPlane(frame, plane), kCVReturnError)
            let target = try MovieFrameDrawer.required(CVPixelBufferGetBaseAddressOfPlane(copy, plane), kCVReturnError)
            let sourceRow = CVPixelBufferGetBytesPerRowOfPlane(frame, plane)
            let targetRow = CVPixelBufferGetBytesPerRowOfPlane(copy, plane)
            // Both rows hold the same samples and may differ in the padding after them, so the shorter
            // one holds them all, and nothing outside either buffer is touched.
            let length = min(sourceRow, targetRow)
            for row in 0..<min(CVPixelBufferGetHeightOfPlane(frame, plane), CVPixelBufferGetHeightOfPlane(copy, plane)) {
                (target + row * targetRow).copyMemory(from: source + row * sourceRow, byteCount: length)
            }
        }
        return copy
    }

    /// Refuses a failed system call.
    ///
    /// - Parameter status: The call's result.
    /// - Throws: The result as an error, unless it is success.
    static func check(_ status: CVReturn) throws {
        if status != kCVReturnSuccess { throw NSError(domain: NSOSStatusErrorDomain, code: Int(status)) }
    }
}
