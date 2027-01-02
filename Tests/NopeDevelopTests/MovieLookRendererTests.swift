import CoreImage
import CoreVideo
import NopeCore
import Synchronization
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

    /// A frame drawn with the look's data made once has exactly the pixels of one drawn with the data
    /// made for it alone, from the first frame to the last.
    @Test func everyFrameIsDrawnAsWithItsOwnData() throws {
        let curve = try ToneCurve(points: [
            .init(input: 0, output: 0), .init(input: 0.5, output: 0.6), .init(input: 1, output: 1),
        ])
        let look = CopyLook(toneCurve: curve, colorTable: try CopyLookReference.halvingTable(), colorTableSpace: .sRGB)
        let renderer = MovieLookRenderer(look: look)
        let context = CIContext(options: [.cacheIntermediates: false])
        for value in [UInt16(64), 300, 502, 800, 940] {
            let frame = try Self.frame(luma: value)
            let target = try Self.frame(luma: 100), expected = try Self.frame(luma: 100)
            try renderer.render(frame, into: target)
            let image = CIImage(cvPixelBuffer: frame)
            let destination = CIRenderDestination(pixelBuffer: expected)
            destination.colorSpace = MovieLookRenderer.colorSpace(image.colorSpace)
            let ownData = image.applyingFilter(
                "CIColorCurves",
                parameters: [
                    "inputCurvesData": ToneCurveTable.curvesData(for: curve), "inputCurvesDomain": CIVector(x: 0, y: 1),
                    "inputColorSpace": CGColorSpace(name: CGColorSpace.linearDisplayP3) as Any,
                ]
            ).applyingFilter(
                "CIColorCubeWithColorSpace",
                parameters: [
                    "inputCubeDimension": try #require(look.colorTable).size,
                    "inputCubeData": try #require(look.colorTable).cubeData,
                    "inputColorSpace": CGColorSpace(name: CGColorSpace.sRGB) as Any,
                ])
            _ = try context.startTask(toRender: ownData, to: destination).waitUntilCompleted()
            #expect(try Self.luma(target) == Self.luma(expected), "\(value)")
            #expect(try Self.color(target) == Self.color(expected), "\(value)")
        }
    }

    /// A frame's own color space is used, and Rec. 709 for one that names none.
    @Test func aFrameWithoutAColorSpaceIsRec709() throws {
        let own = try #require(CGColorSpace(name: CGColorSpace.displayP3))
        #expect(MovieLookRenderer.colorSpace(own) == own)
        #expect(MovieLookRenderer.colorSpace(nil)?.name == CGColorSpace.itur_709)
    }

    /// A GPU that refuses everything given to one context from some frame on.
    private final class Refusals: Sendable {
        /// The contexts the frames were drawn with, in order, and the time.
        let state = Mutex<(contexts: [ObjectIdentifier], refused: ObjectIdentifier?, time: Double)>(([], nil, 0))
    }

    /// One frame that can't be drawn doesn't end the look for the rest of the recording: the context it was
    /// drawn with is replaced, and the next frame is drawn. With the old one kept, every later frame failed.
    @Test func aFailedFrameDoesNotSpoilTheNext() throws {
        let gpu = Refusals()
        let renderer = MovieLookRenderer(
            look: .none,
            drawing: { context, _, _ in
                let isRefused = gpu.state.withLock { state in
                    state.contexts.append(ObjectIdentifier(context))
                    return state.refused == ObjectIdentifier(context)
                }
                if isRefused { throw MovieLookRenderer.Failure.notDrawn }
            }, now: { gpu.state.withLock { $0.time } })
        let frame = try Self.frame(luma: 300), target = try Self.frame(luma: 100)
        try renderer.render(frame, into: target)
        try renderer.render(frame, into: target)
        // From here on the GPU refuses what the first context is given.
        gpu.state.withLock { $0.refused = $0.contexts[0]; $0.time = 5 }
        #expect(throws: MovieLookRenderer.Failure.notDrawn) { try renderer.render(frame, into: target) }
        try renderer.render(frame, into: target)
        try renderer.render(frame, into: target)
        let contexts = gpu.state.withLock { $0.contexts }
        #expect(contexts.count == 5 && Set(contexts[0...2]).count == 1 && contexts[3] != contexts[0] && contexts[4] == contexts[3])
    }

    @Test func aFrameOfWhichNothingWasDrawnIsAnError() throws {
        try MovieLookRenderer.checkDrawn(pixels: 1)
        #expect(throws: MovieLookRenderer.Failure.notDrawn) { try MovieLookRenderer.checkDrawn(pixels: 0) }
    }
}
