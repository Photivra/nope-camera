import CoreImage
import CoreVideo
import NopeCore
import Testing

@testable import NopeDevelop

/// Drawing a video frame through a look (group VP of docs/plans/1.3.0.md). The filters' own colors are
/// tested in ``CopyLookFilterTests``.
struct MovieLookRendererTests {
    /// A gray 10-bit frame, tagged with Rec. 709 or untagged.
    static func frame(luma: UInt16, isTagged: Bool = true) throws -> CVPixelBuffer {
        var made: CVPixelBuffer?
        CVPixelBufferCreate(
            nil, 16, 16, kCVPixelFormatType_420YpCbCr10BiPlanarVideoRange,
            [kCVPixelBufferIOSurfacePropertiesKey: [:] as [CFString: Any]] as CFDictionary, &made)
        let buffer = try #require(made)
        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
        for (plane, value) in [(0, luma), (1, 512)] {
            let base = try #require(CVPixelBufferGetBaseAddressOfPlane(buffer, plane))
            let count = CVPixelBufferGetBytesPerRowOfPlane(buffer, plane) * CVPixelBufferGetHeightOfPlane(buffer, plane) / 2
            for index in 0..<count { base.storeBytes(of: value << 6, toByteOffset: index * 2, as: UInt16.self) }
        }
        if isTagged {
            for (key, value) in [
                (kCVImageBufferColorPrimariesKey, kCVImageBufferColorPrimaries_ITU_R_709_2),
                (kCVImageBufferTransferFunctionKey, kCVImageBufferTransferFunction_ITU_R_709_2),
                (kCVImageBufferYCbCrMatrixKey, kCVImageBufferYCbCrMatrix_ITU_R_709_2),
            ] { CVBufferSetAttachment(buffer, key, value, .shouldPropagate) }
        }
        return buffer
    }

    /// The first brightness value of a frame, in ten bits.
    static func luma(_ buffer: CVPixelBuffer) throws -> Int {
        CVPixelBufferLockBaseAddress(buffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
        return Int(try #require(CVPixelBufferGetBaseAddressOfPlane(buffer, 0)).load(as: UInt16.self) >> 6)
    }

    /// The first pixel of a frame in sRGB.
    static func color(_ buffer: CVPixelBuffer) throws -> SIMD3<Float> {
        let sRGB = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        return try #require(CopyLookReference.colors(of: CIImage(cvPixelBuffer: buffer), count: 1, in: sRGB).first)
    }

    /// A look with no change gives the frame back.
    @Test(arguments: [true, false])
    func noLookChangesNothing(isTagged: Bool) throws {
        for value in [UInt16(64), 300, 502, 800, 940] {
            let frame = try Self.frame(luma: value, isTagged: isTagged), target = try Self.frame(luma: 100, isTagged: isTagged)
            try MovieLookRenderer(look: .none).render(frame, into: target)
            #expect(abs(try Self.luma(target) - Int(value)) <= 2, "\(value)")
        }
    }

    /// The table is applied in the look's space, as on a photo's copy: half of every sRGB value.
    @Test func theTableIsAppliedInItsSpace() throws {
        let look = CopyLook(toneCurve: nil, colorTable: try CopyLookReference.halvingTable(), colorTableSpace: .sRGB)
        let renderer = MovieLookRenderer(look: look)
        for value in [UInt16(300), 502, 800, 940] {
            let frame = try Self.frame(luma: value), target = try Self.frame(luma: 100)
            try renderer.render(frame, into: target)
            let before = try Self.color(frame), after = try Self.color(target)
            for index in 0..<3 { #expect(abs(after[index] - before[index] / 2) < 0.01, "\(value): \(before) \(after)") }
        }
    }

    /// A frame's own color space is used, and Rec. 709 for one that names none.
    @Test func aFrameWithoutAColorSpaceIsRec709() throws {
        let own = try #require(CGColorSpace(name: CGColorSpace.displayP3))
        #expect(MovieLookRenderer.colorSpace(own) == own)
        #expect(MovieLookRenderer.colorSpace(nil)?.name == CGColorSpace.itur_709)
    }

    @Test func aFrameOfWhichNothingWasDrawnIsAnError() throws {
        try MovieLookRenderer.checkDrawn(pixels: 1)
        #expect(throws: MovieLookRenderer.Failure.notDrawn) { try MovieLookRenderer.checkDrawn(pixels: 0) }
    }
}
