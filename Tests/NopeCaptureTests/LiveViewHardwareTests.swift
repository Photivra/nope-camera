import CoreVideo
import Foundation
@_spi(NopeInternals) import NopeCore
import Testing

@testable import NopeCapture

/// A fake camera with a live view that records what it is asked for.
actor FakeLiveHardware: CaptureHardware, LiveViewHardware {
    nonisolated let events: AsyncStream<CaptureEvent>
    nonisolated let exposureReadings: AsyncStream<ExposureReading>
    nonisolated let previewSource: any CameraPreviewSource = SimulatedPreviewSource()
    nonisolated let frameAnalyses: AsyncStream<FrameAnalysis>
    nonisolated let statsReadings: AsyncStream<CameraStatsReading>
    nonisolated let analysesContinuation: AsyncStream<FrameAnalysis>.Continuation
    nonisolated let statsContinuation: AsyncStream<CameraStatsReading>.Continuation
    private(set) var needsRequests: [LiveAnalysisNeeds] = []
    private(set) var statsSwitches: [Bool] = []

    init() {
        (events, _) = AsyncStream.makeStream(of: CaptureEvent.self)
        (exposureReadings, _) = AsyncStream.makeStream(of: ExposureReading.self)
        (frameAnalyses, analysesContinuation) = AsyncStream.makeStream(of: FrameAnalysis.self)
        (statsReadings, statsContinuation) = AsyncStream.makeStream(of: CameraStatsReading.self)
    }

    func setFrameAnalysis(_ needs: LiveAnalysisNeeds) async { needsRequests.append(needs) }
    func setStatsReadingsEnabled(_ enabled: Bool) async { statsSwitches.append(enabled) }

    func discoverCameras() async -> [CameraDeviceDescription] { [] }
    func shutterSoundSuppressionSupported() async -> Bool { true }
    func configure(_ configuration: SessionConfiguration) async throws(CaptureError) {}
    func stop() async {}
    func capture(_ plan: PhotoSettingsPlan, metadata: MetadataPlan) async throws(CaptureError) -> HardwarePhoto {
        throw .captureFailed
    }
    func apply(_ controls: DeviceControls) async throws(CaptureError) {}
    func setFocus(lensPosition: Double) async throws(CaptureError) -> Double { lensPosition }
    func setReadingsEnabled(_ enabled: Bool) async {}
    func setTorch(level: Double?) async -> TorchStatus { .off }
    func captureBracket(_ plan: PhotoSettingsPlan, frames: [BracketFrame], metadata: MetadataPlan)
        async throws(CaptureError) -> [HardwarePhoto]
    { [] }
}

struct LiveViewBackendTests {
    @Test func backendForwardsToTheHardwaresLiveView() async {
        let hardware = FakeLiveHardware()
        let backend = AVFoundationCaptureBackend(hardware: hardware, authorization: FakeAuthorization(current: .authorized, afterRequest: .authorized), capture: TestConfiguration.capture)
        await backend.setFrameAnalysis(.focusPeaking)
        await backend.setStatsReadingsEnabled(true)
        #expect(await hardware.needsRequests == [.focusPeaking])
        #expect(await hardware.statsSwitches == [true])

        let analysis = SimulatedCaptureBackend.placeholderAnalysis(for: .focusPeaking)
        hardware.analysesContinuation.yield(analysis)
        hardware.analysesContinuation.finish()
        hardware.statsContinuation.yield(SimulatedCaptureBackend.placeholderStats)
        hardware.statsContinuation.finish()
        var analyses: [FrameAnalysis] = []
        for await item in backend.frameAnalyses { analyses.append(item) }
        var stats: [CameraStatsReading] = []
        for await item in backend.statsReadings { stats.append(item) }
        #expect(analyses == [analysis])
        #expect(stats == [SimulatedCaptureBackend.placeholderStats])
    }

    @Test func hardwareWithoutALiveViewSendsNothing() async {
        let backend = AVFoundationCaptureBackend(hardware: FakeHardware(cameras: []), authorization: FakeAuthorization(current: .authorized, afterRequest: .authorized), capture: TestConfiguration.capture)
        await backend.setFrameAnalysis(.histogram)
        await backend.setStatsReadingsEnabled(true)
        var count = 0
        for await _ in backend.frameAnalyses { count += 1 }
        for await _ in backend.statsReadings { count += 1 }
        #expect(count == 0)
    }
}

struct LumaSamplerTests {
    /// A plane whose pixels are given by a function of their position, with padding at the end
    /// of each row; it records every offset read.
    final class Recorder: @unchecked Sendable {
        var offsets: [Int] = []
    }

    static func plane(
        width: Int, height: Int, padding: Int = 3, isVideoRange: Bool = false, recorder: Recorder = Recorder(),
        pixel: @escaping (Int, Int) -> UInt8
    ) -> LumaPlane {
        let bytesPerRow = width + padding
        return LumaPlane(width: width, height: height, bytesPerRow: bytesPerRow, isVideoRange: isVideoRange) { offset in
            recorder.offsets.append(offset)
            return pixel(offset % bytesPerRow, offset / bytesPerRow)
        }
    }

    @Test func samplesAGridWithinThePlane() {
        let recorder = Recorder()
        let plane = Self.plane(width: 1920, height: 1440, recorder: recorder) { x, _ in UInt8(x * 255 / 1919) }
        let frame = LumaSampler.sample(plane)
        #expect(frame.width == 160 && frame.height == 120)
        #expect(frame.luma.count == 160 * 120 && frame.edges.count == 160 * 120)
        // A smooth ramp: dark on the left, bright on the right, and no sharp edges.
        #expect(frame.luma.first! < 10 && frame.luma[159] > 245)
        #expect(frame.edges.allSatisfy { $0 < 5 })
        let lastPixel = 1439 * plane.bytesPerRow + 1919
        #expect(recorder.offsets.allSatisfy { $0 >= 0 && $0 <= lastPixel && $0 % plane.bytesPerRow < 1920 })
    }

    @Test func sharpEdgesAreFoundAtFullResolution() {
        // A one-pixel checkerboard: very sharp everywhere.
        let frame = LumaSampler.sample(Self.plane(width: 640, height: 480) { x, y in (x + y) % 2 == 0 ? 0 : 255 })
        #expect(frame.edges.allSatisfy { $0 == 255 })
    }

    @Test func videoRangeIsStretchedToFullRange() {
        let black = LumaSampler.sample(Self.plane(width: 8, height: 8, isVideoRange: true) { _, _ in 16 })
        #expect(black.luma.allSatisfy { $0 == 0 })
        let white = LumaSampler.sample(Self.plane(width: 8, height: 8, isVideoRange: true) { _, _ in 240 })
        #expect(white.luma.allSatisfy { $0 == 255 })
        let below = LumaSampler.sample(Self.plane(width: 8, height: 8, isVideoRange: true) { _, _ in 4 })
        #expect(below.luma.allSatisfy { $0 == 0 })
    }

    /// A color plane half the size of a brightness plane each way (4:2:0), whose pairs of blue and
    /// red differences are given by a function of the color sample's position; it records every
    /// offset read.
    static func chromaPlane(
        width: Int, height: Int, padding: Int = 4, isVideoRange: Bool = false, matrix: YCbCrMatrix = .bt709,
        recorder: Recorder = Recorder(), pair: @escaping (Int, Int) -> (cb: UInt8, cr: UInt8)
    ) -> ChromaPlane {
        let bytesPerRow = 2 * width + padding
        return ChromaPlane(width: width, height: height, bytesPerRow: bytesPerRow, isVideoRange: isVideoRange, matrix: matrix) { offset in
            recorder.offsets.append(offset)
            let column = offset % bytesPerRow
            let values = pair(column / 2, offset / bytesPerRow)
            return column.isMultiple(of: 2) ? values.cb : values.cr
        }
    }

    /// The RGB waveform and the vectorscope (issue #417) read each cell's color from the frame's
    /// second plane, inside it, and only when asked.
    @Test func colorIsSampledFromTheColorPlaneOnlyWhenAsked() throws {
        let luma = Self.plane(width: 1920, height: 1440) { _, _ in 100 }
        #expect(LumaSampler.sample(luma).chroma == nil)

        let recorder = Recorder()
        // Blue difference rises from left to right, red difference from top to bottom.
        let chroma = Self.chromaPlane(width: 960, height: 720, matrix: .bt601, recorder: recorder) { x, y in
            (UInt8(x * 255 / 959), UInt8(y * 255 / 719))
        }
        let frame = LumaSampler.sample(luma, chroma: chroma)
        let color = try #require(frame.chroma)
        #expect(color.matrix == .bt601)
        #expect(color.cb.count == 160 * 120 && color.cr.count == 160 * 120)
        #expect(color.cb[0] < 5 && color.cb[159] > 250)
        #expect(color.cr[0] < 5 && color.cr[119 * 160] > 250)
        // The same in every row, and in every column.
        #expect(color.cb[159] == color.cb[119 * 160 + 159] && color.cr[119 * 160] == color.cr[119 * 160 + 159])
        let lastValue = 719 * chroma.bytesPerRow + 2 * 960 - 1
        #expect(recorder.offsets.allSatisfy { $0 >= 0 && $0 <= lastValue && $0 % chroma.bytesPerRow < 2 * 960 })
    }

    @Test func aColorPlaneWithNoSamplesGivesNoColor() {
        let luma = Self.plane(width: 8, height: 8) { _, _ in 100 }
        #expect(LumaSampler.sample(luma, chroma: Self.chromaPlane(width: 0, height: 4) { _, _ in (128, 128) }).chroma == nil)
        #expect(LumaSampler.sample(luma, chroma: Self.chromaPlane(width: 4, height: 0) { _, _ in (128, 128) }).chroma == nil)
        // 4:2:2 frames have a color row for every brightness row.
        let tall = LumaSampler.sample(luma, chroma: Self.chromaPlane(width: 4, height: 8) { _, y in (UInt8(y), 128) })
        #expect(tall.chroma?.cb.last == 6, "the last cell's pixel is one inside the bottom edge")
    }

    @Test func videoRangeColorIsStretchedToFullRange() {
        let luma = Self.plane(width: 8, height: 8) { _, _ in 100 }
        let sample = { (cb: UInt8, cr: UInt8) in
            LumaSampler.sample(luma, chroma: Self.chromaPlane(width: 4, height: 4, isVideoRange: true) { _, _ in (cb, cr) }).chroma
        }
        #expect(sample(128, 128)?.cb.allSatisfy { $0 == 128 } == true, "no color stays in the middle")
        #expect(sample(16, 240)?.cb.allSatisfy { $0 == 1 } == true)
        #expect(sample(16, 240)?.cr.allSatisfy { $0 == 255 } == true)
        #expect(sample(0, 255)?.cb.allSatisfy { $0 == 0 } == true, "values below the range stay at the end")
        #expect(sample(0, 255)?.cr.allSatisfy { $0 == 255 } == true)
    }

    @Test func tenBitColorIsReadFromItsHighBytes() {
        let recorder = Recorder()
        let luma = Self.plane(width: 8, height: 8) { _, _ in 100 }
        let bytesPerRow = 20
        // Little endian pairs of two-byte values: low byte, high byte of Cb, then of Cr.
        let chroma = ChromaPlane(width: 4, height: 4, bytesPerRow: bytesPerRow, isVideoRange: false, bytesPerSample: 2, matrix: .bt2020) {
            offset in
            recorder.offsets.append(offset)
            return [0, 60, 0, 200][(offset % bytesPerRow) % 4]
        }
        let color = LumaSampler.sample(luma, chroma: chroma).chroma
        #expect(color?.cb.allSatisfy { $0 == 60 } == true)
        #expect(color?.cr.allSatisfy { $0 == 200 } == true)
        #expect(recorder.offsets.allSatisfy { !($0 % bytesPerRow).isMultiple(of: 2) && $0 % bytesPerRow < 16 })
    }

    @Test func theFramesStandardIsRecognized() {
        #expect(YCbCrMatrix(attachment: kCVImageBufferYCbCrMatrix_ITU_R_601_4 as String) == .bt601)
        #expect(YCbCrMatrix(attachment: kCVImageBufferYCbCrMatrix_ITU_R_709_2 as String) == .bt709)
        #expect(YCbCrMatrix(attachment: kCVImageBufferYCbCrMatrix_ITU_R_2020 as String) == .bt2020)
        #expect(YCbCrMatrix(attachment: kCVImageBufferYCbCrMatrix_SMPTE_240M_1995 as String) == nil, "never guessed")
        #expect(YCbCrMatrix(attachment: nil) == nil)
    }

    @Test func tenBitFramesAreReadFromTheirHighBytes() {
        let recorder = Recorder()
        let (width, height, bytesPerRow) = (8, 8, 20)
        // Little endian: the low byte first, which must not be read.
        let plane = LumaPlane(width: width, height: height, bytesPerRow: bytesPerRow, isVideoRange: true, bytesPerSample: 2) { offset in
            recorder.offsets.append(offset)
            return (offset % bytesPerRow).isMultiple(of: 2) ? 0 : 235
        }
        #expect(LumaSampler.sample(plane).luma.allSatisfy { $0 == 255 })
        #expect(recorder.offsets.allSatisfy { $0 % bytesPerRow < 2 * width && $0 < height * bytesPerRow })
    }

    @Test(arguments: [
        (kCVPixelFormatType_420YpCbCr8BiPlanarFullRange, LumaFormat.fullRange8),
        (kCVPixelFormatType_422YpCbCr8BiPlanarFullRange, .fullRange8),
        (kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange, .videoRange8),
        (kCVPixelFormatType_422YpCbCr8BiPlanarVideoRange, .videoRange8),
        (kCVPixelFormatType_420YpCbCr10BiPlanarFullRange, .fullRange10),
        (kCVPixelFormatType_422YpCbCr10BiPlanarFullRange, .fullRange10),
        (kCVPixelFormatType_420YpCbCr10BiPlanarVideoRange, .videoRange10),
        (kCVPixelFormatType_422YpCbCr10BiPlanarVideoRange, .videoRange10),
    ])
    func framesWithABrightnessPlaneCanBeRead(pixelFormat: OSType, format: LumaFormat) {
        #expect(LumaFormat(pixelFormat: pixelFormat) == format)
    }

    @Test func aFormatSaysItsRangeAndItsBytes() {
        #expect(LumaFormat.allCases.map(\.isVideoRange) == [false, true, false, true])
        #expect(LumaFormat.allCases.map(\.bytesPerSample) == [1, 1, 2, 2])
        #expect(LumaFormat(pixelFormat: kCVPixelFormatType_32BGRA) == nil, "no brightness plane")
    }

    @Test func smallPlanesStayInBoundsAndTinyOnesAreEmpty() {
        let small = LumaSampler.sample(Self.plane(width: 6, height: 3) { _, _ in 9 })
        #expect(small.width == 4 && small.height == 2)
        #expect(small.luma.allSatisfy { $0 == 9 })
        #expect(LumaSampler.sample(Self.plane(width: 2, height: 9) { _, _ in 0 }).width == 0)
        #expect(LumaSampler.sample(Self.plane(width: 9, height: 2) { _, _ in 0 }).height == 0)
        #expect(LumaSampler.position(of: 0, count: 4, length: 6) == 1)
        #expect(LumaSampler.position(of: 3, count: 4, length: 6) == 4)
    }
}
