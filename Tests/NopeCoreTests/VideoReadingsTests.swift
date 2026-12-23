import Foundation
import Testing

@testable import NopeCore

/// What the live aids say about a recording: the histogram's signal and the shutter angle
/// (issue #22; docs/design/release-1.3.md, section 4b).
@MainActor
struct VideoReadingsTests {
    @Test(arguments: [(1.0 / 60, 30, 180.0), (1.0 / 50, 25, 180), (1.0 / 24, 24, 360), (1.0 / 50, 24, 172.8)])
    func theAngleIsTheShareOfTheFrame(exposure: Double, rate: Int, angle: Double) throws {
        let degrees = try #require(ShutterAngle.degrees(exposureDuration: exposure, frameRate: rate))
        #expect(abs(degrees - angle) < 0.0001)
    }

    @Test(arguments: [(0.0, 30), (-0.1, 30), (.nan, 30), (.infinity, 30), (0.01, 0), (0.01, -30)])
    func thereIsNoAngleWithoutAnExposureAndARate(exposure: Double, rate: Int) {
        #expect(ShutterAngle.degrees(exposureDuration: exposure, frameRate: rate) == nil)
    }

    /// A camera model with a format chosen.
    private func model(_ format: VideoFormat) async -> CameraModel {
        let capabilities = VideoCapabilities(options: ["wide": [VideoFixture.option(format)]])
        let model = CameraModel(
            driveOptions: .test, timingOptions: .test, backend: ScriptedVideoBackend(recordable: capabilities), saver: nil)
        model.video.options = VideoFixture.app
        await model.send(.start)
        return model
    }

    @Test(arguments: VideoFormat.allCases)
    func theHistogramMeasuresTheLogSignalOnlyForLogVideo(format: VideoFormat) async {
        let model = await model(format)
        #expect(model.histogramSignal == .preview, "a photo")
        await model.send(.video(.setMode(.video)))
        #expect(model.video.plan?.format == format)
        #expect(model.histogramSignal == (format.logCurve == nil ? .preview : .log))
        await model.send(.video(.setMode(.photo)))
        #expect(model.histogramSignal == .preview)
    }

    @Test(arguments: VideoFormat.allCases)
    func falseColorIsApproximateForEveryVideoButStandard(format: VideoFormat) async {
        let model = await model(format)
        #expect(!model.falseColorIsApproximate, "a photo")
        #expect(model.videoDimensions == nil)
        await model.send(.video(.setMode(.video)))
        #expect(model.falseColorIsApproximate == (format != .standard))
        #expect(model.videoDimensions == model.video.plan?.option.dimensions)
        model.video.plan = nil
        #expect(!model.falseColorIsApproximate, "the camera isn't ready")
        #expect(model.histogramSignal == .preview)
    }

    @Test func aFormatsLiveFramesHoldLogOnlyWithALogCurve() {
        #expect(VideoFormat.allCases.filter { $0.liveSignal == .log } == VideoFormat.allCases.filter { $0.logCurve != nil })
    }
}
