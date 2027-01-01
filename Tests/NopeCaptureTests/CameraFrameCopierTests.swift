import CoreMedia
import CoreVideo
import Foundation
import Testing

@testable import NopeCapture

/// Copying the camera's frames before they are drawn, so that the GPU and the unmodified video's
/// encoder never read one buffer.
struct CameraFrameCopierTests {
    /// A frame whose every byte follows from its plane, row and place.
    static func frame(_ format: OSType, width: Int = 48, height: Int = 32, seed: Int = 0) throws -> CVPixelBuffer {
        var made: CVPixelBuffer?
        // Long rows, so that they needn't be as long as the copy's.
        let attributes = [kCVPixelBufferBytesPerRowAlignmentKey: 512] as CFDictionary
        CVPixelBufferCreate(nil, width, height, format, attributes, &made)
        let buffer = try #require(made)
        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
        for plane in 0..<CVPixelBufferGetPlaneCount(buffer) {
            let base = try #require(CVPixelBufferGetBaseAddressOfPlane(buffer, plane))
            for row in 0..<CVPixelBufferGetHeightOfPlane(buffer, plane) {
                for byte in 0..<CVPixelBufferGetBytesPerRowOfPlane(buffer, plane) {
                    base.storeBytes(
                        of: UInt8(truncatingIfNeeded: seed + plane * 101 + row * 7 + byte),
                        toByteOffset: row * CVPixelBufferGetBytesPerRowOfPlane(buffer, plane) + byte, as: UInt8.self)
                }
            }
        }
        CVBufferSetAttachment(buffer, kCVImageBufferYCbCrMatrixKey, kCVImageBufferYCbCrMatrix_ITU_R_709_2, .shouldPropagate)
        return buffer
    }

    /// The samples of every plane, without the padding at the end of a row.
    static func samples(_ buffer: CVPixelBuffer, bytesPerSample: Int) throws -> [[UInt8]] {
        CVPixelBufferLockBaseAddress(buffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
        return try (0..<CVPixelBufferGetPlaneCount(buffer)).map { plane in
            let base = try #require(CVPixelBufferGetBaseAddressOfPlane(buffer, plane))
            // The second plane has two samples, blue and red, for each of its places.
            let length = CVPixelBufferGetWidthOfPlane(buffer, plane) * (plane + 1) * bytesPerSample
            return (0..<CVPixelBufferGetHeightOfPlane(buffer, plane)).flatMap { row in
                let start = row * CVPixelBufferGetBytesPerRowOfPlane(buffer, plane)
                return (start..<start + length).map { base.load(fromByteOffset: $0, as: UInt8.self) }
            }
        }
    }

    /// Every sample and the color are in the copy, which is another buffer for each frame.
    @Test(arguments: CameraFrameCopier.formats)
    func aCopyHoldsEverySampleAndTheColor(format: OSType) throws {
        let is8Bit = [kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange, kCVPixelFormatType_420YpCbCr8BiPlanarFullRange].contains(format)
        var copier = CameraFrameCopier()
        var copies: [CVPixelBuffer] = []
        for seed in [0, 50] {
            let frame = try Self.frame(format, seed: seed)
            let copy = try copier.copy(frame)
            #expect(copy !== frame && CVPixelBufferGetPixelFormatType(copy) == format)
            #expect(CVPixelBufferGetWidth(copy) == 48 && CVPixelBufferGetHeight(copy) == 32)
            let bytes = is8Bit ? 1 : 2
            #expect(try Self.samples(copy, bytesPerSample: bytes) == Self.samples(frame, bytesPerSample: bytes))
            let matrix = CVBufferCopyAttachment(copy, kCVImageBufferYCbCrMatrixKey, nil) as? String
            #expect(matrix == kCVImageBufferYCbCrMatrix_ITU_R_709_2 as String)
            copies.append(copy)
        }
        #expect(copies[0] !== copies[1])
    }

    /// A format that isn't laid out in two planes of plain rows is drawn from the camera's own buffer.
    @Test func anotherFormatIsNotCopied() throws {
        let sample = try TimeLapseWriterTests.frame(at: 0)
        let frame = try #require(sample.imageBuffer)
        var copier = CameraFrameCopier()
        let result = try copier.copy(frame)
        #expect(result === frame)
    }

    @Test func aFailedCallIsAnErrorWithItsResult() throws {
        try CameraFrameCopier.check(kCVReturnSuccess)
        #expect(throws: NSError(domain: NSOSStatusErrorDomain, code: Int(kCVReturnError))) {
            try CameraFrameCopier.check(kCVReturnError)
        }
    }
}
