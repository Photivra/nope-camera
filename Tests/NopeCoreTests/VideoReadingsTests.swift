import Foundation
import Testing

@testable import NopeCore

/// What the live aids say about a recording: the histogram's signal and the shutter angle
/// (issue #22; docs/design/release-1.3.md, section 4b).
@MainActor
struct VideoReadingsTests {
    /// Exposure times, frame rates and their angles, with a written type: it isn't inferred in time.
    nonisolated static let angles: [(Double, VideoFrameRate, Double)] = [
        (1.0 / 60, 30, 180), (1.0 / 50, 25, 180), (1.0 / 24, 24, 360), (1.0 / 50, 24, 172.8),
        (1.0 / 60, .fps29_97, 179.8202),
    ]

    @Test(arguments: angles)
    func theAngleIsTheShareOfTheFrame(exposure: Double, rate: VideoFrameRate, angle: Double) throws {
        let degrees = try #require(ShutterAngle.degrees(exposureDuration: exposure, frameRate: rate))
        #expect(abs(degrees - angle) < 0.0001)
    }

    @Test(arguments: [0.0, -0.1, .nan, .infinity])
    func thereIsNoAngleWithoutAnExposure(exposure: Double) {
        #expect(ShutterAngle.degrees(exposureDuration: exposure, frameRate: 30) == nil)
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
    func falseColorIsApproximateForLogAndRAW(format: VideoFormat) async {
        let model = await model(format)
        #expect(!model.falseColorIsApproximate, "a photo")
        #expect(model.videoDimensions == nil)
        await model.send(.video(.setMode(.video)))
        #expect(model.falseColorIsApproximate == (format.picture != .standard))
        #expect(model.videoDimensions == model.video.plan?.option.dimensions)
        model.video.plan = nil
        #expect(!model.falseColorIsApproximate, "the camera isn't ready")
        #expect(model.histogramSignal == .preview)
    }

    @Test func aFormatsLiveFramesHoldLogOnlyWithALogCurve() {
        #expect(VideoFormat.allCases.filter { $0.liveSignal == .log } == VideoFormat.allCases.filter { $0.logCurve != nil })
    }

    // MARK: - The angle of the shutter in use

    /// A simulated camera whose shutter reads 1/120 s, that records at 30 frames a second.
    private func manualModel(supportsShutter: Bool = true) async -> CameraModel {
        let lens = Lens(
            id: "wide", kind: .wide, bayerRAWFormat: "bgg4", isoRange: 50...3200, exposureDurationRange: 0.0001...1,
            manualControls: ManualCapabilities(
                supportsManualExposure: supportsShutter, supportsShutterPriority: false, supportsISOPriority: false,
                supportsAperturePriority: false, exposureCompensationRange: nil, supportsExposureLock: false,
                supportsAutoFocus: false, supportsFocusLock: false, supportsManualFocus: false,
                supportsManualWhiteBalance: false, meteringModes: [.center]))
        let backend = SimulatedCaptureBackend(
            permission: .authorized, capabilities: DeviceCapabilities(lenses: [lens]),
            recordable: VideoCapabilities(options: ["wide": [VideoFixture.option(.appleLogProRes422)]]),
            capturePreference: .bayerRAWWhereAvailable)
        let model = CameraModel(driveOptions: .test, timingOptions: .test, backend: backend, saver: nil)
        model.video.options = VideoFixture.app
        await model.send(.start)
        await model.send(.manual(.setEnabled(true)))
        return model
    }

    /// Lets the camera's reading arrive.
    private func read(_ model: CameraModel) async {
        let readings = Task { await model.manual.observeReadings() }
        while model.manual.reading == nil { await Task.yield() }
        readings.cancel()
    }

    @Test func theShutterInUseHasAnAngleOnlyInVideo() async throws {
        let model = await manualModel()
        await model.send(.video(.setMode(.video)))
        #expect(model.shutterAngle == nil, "no reading yet")
        await read(model)
        let duration = try #require(model.manual.reading?.exposureDuration)
        #expect(model.shutterAngle == ShutterAngle.degrees(exposureDuration: duration, frameRate: 30), "the camera's own shutter")

        await model.send(.manual(.setValue(.shutter, 1.0 / 60)))
        let set = try #require(model.manual.value(of: .shutter))
        let angle = try #require(model.shutterAngle)
        #expect(abs(angle - set * 30 * 360) < 0.0001)
        #expect(abs(angle - 180) < 1)

        await model.send(.video(.setMode(.photo)))
        #expect(model.shutterAngle == nil, "a photo has no frame rate")
    }

    // MARK: - The aperture

    /// A camera whose lens opens from f/1.5 to f/4 for photos, and to `aperture` in Video.
    private func apertureModel(_ aperture: ApertureRange, priority: Bool = true, options: VideoOptions = VideoFixture.app) async -> CameraModel {
        let option = VideoFormatOption(
            format: .appleLogProRes422, resolution: .uhd4K, dimensions: VideoFixture.uhd, frameRates: [30],
            exposureSupport: FormatExposureSupport(
                aperture: aperture, supportsShutterPriority: true, supportsISOPriority: true,
                supportsAperturePriority: priority))
        let backend = SimulatedCaptureBackend(
            permission: .authorized, capabilities: DeviceCapabilities(lenses: [ManualFixtures.wide]),
            recordable: VideoCapabilities(options: ["wide": [option]]), capturePreference: .bayerRAWWhereAvailable)
        let model = CameraModel(driveOptions: .test, timingOptions: .test, backend: backend, saver: nil)
        model.video.options = options
        await model.send(.start)
        await model.send(.manual(.setEnabled(true)))
        return model
    }

    /// The dial offers the video format's stops. In an app whose modes share their values, an aperture
    /// set for photos reads as what the video takes, and photos get it back.
    @Test func theApertureHasTheVideoFormatsStops() async {
        let video = ApertureRange(minimumFNumber: 1.5, maximumFNumber: 2.8, recommendedStops: [1.5, 2, 2.8])
        let model = await apertureModel(video, options: ExposurePerModeTests.sharing)
        await model.send(.manual(.setValue(.aperture, 4)))
        #expect(model.manual.scale(for: .aperture)?.values == [1.5, 2, 2.8, 4])
        await model.send(.video(.setMode(.video)))
        #expect(model.manual.availability(of: .aperture) == .adjustable)
        #expect(model.manual.scale(for: .aperture)?.values == [1.5, 2, 2.8])
        #expect(model.manual.value(of: .aperture) == 2.8)
        await model.send(.video(.setMode(.photo)))
        #expect(model.manual.value(of: .aperture) == 4)
    }

    @Test func theApertureCanChangeWhileRecording() async {
        let model = await apertureModel(ManualFixtures.wide.aperture ?? .fixed(1.5))
        await model.send(.video(.setMode(.video)))
        await model.send(.video(.startRecording))
        #expect(model.video.state.isActive)
        await model.send(.manual(.setValue(.aperture, 2.8)))
        #expect(model.manual.settings.aperture == 2.8)
        #expect(model.manual.value(of: .aperture) == 2.8)
        #expect(model.video.state.isActive)
        await model.send(.manual(.setAuto(.aperture)))
        #expect(model.manual.settings.aperture == nil)
        await model.send(.manual(.setExposureMode(.aperturePriority)))
        #expect(model.manual.exposureMode == .aperturePriority)
    }

    @Test func theApertureIsHeldInVideoToo() async {
        let model = await apertureModel(ManualFixtures.wide.aperture ?? .fixed(1.5))
        await model.send(.manual(.setValue(.iso, 200)))
        await model.send(.manual(.setValue(.shutter, 0.01)))
        #expect(model.manual.holdsAutomaticAperture)
        await model.send(.video(.setMode(.video)))
        #expect(!model.manual.holdsAutomaticAperture, "Video starts on Auto")
        await model.send(.manual(.setValue(.iso, 200)))
        await model.send(.manual(.setValue(.shutter, 0.01)))
        #expect(model.manual.holdsAutomaticAperture)

        let fixed = await apertureModel(.fixed(1.5), priority: false)
        await fixed.send(.video(.setMode(.video)))
        await fixed.send(.manual(.setValue(.iso, 200)))
        await fixed.send(.manual(.setValue(.shutter, 0.01)))
        #expect(!fixed.manual.holdsAutomaticAperture, "the format's aperture is fixed")
    }

    @Test func aVideoFormatWithAFixedApertureSaysSo() async {
        let model = await apertureModel(.fixed(1.5), priority: false)
        #expect(model.manual.availability(of: .aperture) == .adjustable)
        await model.send(.video(.setMode(.video)))
        #expect(model.manual.availability(of: .aperture) == .fixed(1.5))
    }

    @Test func aShutterThatCannotBeSetHasNoAngle() async {
        let model = await manualModel(supportsShutter: false)
        await read(model)
        await model.send(.video(.setMode(.video)))
        #expect(model.shutterAngle == nil)
    }

    @Test func nothingToRecordHasNoAngle() async {
        let model = await manualModel()
        await read(model)
        await model.send(.video(.setMode(.video)))
        model.video.plan = nil
        #expect(model.shutterAngle == nil)
    }
}
