import Testing

@_spi(NopeInternals) @testable import NopeCore

/// Keep Shutter Angle: a shutter speed set by hand follows the frame rate (issue #22).
@MainActor
struct KeptShutterAngleTests {
    /// An exposure time, the rate it is used at, the new rate, and the time with the same angle.
    nonisolated static let durations: [(Double, VideoFrameRate, VideoFrameRate, Double)] = [
        (1.0 / 60, 30, 60, 1.0 / 120), (1.0 / 60, 30, 24, 1.0 / 48), (1.0 / 48, 24, .fps23_98, 1.001 / 48), (1.0 / 1000, 30, 120, 1.0 / 4000),
        (1.0 / 30, 30, 60, 1.0 / 60),
        // Longer than a frame: the whole frame, before and after.
        (1.0 / 4, 30, 60, 1.0 / 4), (1.0 / 50, 60, 24, 1.0 / 24),
    ]

    @Test(arguments: durations)
    func theAngleStays(duration: Double, rate: VideoFrameRate, newRate: VideoFrameRate, kept: Double) {
        #expect(abs(ShutterAngle.duration(duration, keptFrom: rate, to: newRate) - kept) < 1e-9)
    }

    /// A camera in Video at 30 frames a second with Manual Controls on, whose wide lens records at
    /// 23.98, 24, 30, 60 and 120 and whose telephoto only at 24.
    private func model(keeps: Bool = true, options: VideoOptions = VideoFixture.app) async -> CameraModel {
        let controls = ManualCapabilities(
            supportsManualExposure: true, supportsShutterPriority: true, supportsISOPriority: true,
            supportsAperturePriority: false, exposureCompensationRange: nil, supportsExposureLock: false,
            supportsAutoFocus: false, supportsFocusLock: false, supportsManualFocus: false,
            supportsManualWhiteBalance: false, meteringModes: [.center])
        let lens = { (id: String, kind: Lens.Kind) in
            Lens(
                id: id, kind: kind, bayerRAWFormat: "bgg4", isoRange: 50...3200, exposureDurationRange: 0.0005...1,
                manualControls: controls)
        }
        let option = { (rates: [VideoFrameRate]) in
            VideoFormatOption(format: .appleLogProRes422, resolution: .uhd4K, dimensions: VideoFixture.uhd, frameRates: rates)
        }
        let backend = SimulatedCaptureBackend(
            permission: .authorized, capabilities: DeviceCapabilities(lenses: [lens("wide", .wide), lens("tele", .telephoto)]),
            recordable: VideoCapabilities(options: ["wide": [option([.fps23_98, 24, 30, 60, 120])], "tele": [option([24])]]),
            capturePreference: .bayerRAWWhereAvailable)
        let model = CameraModel(driveOptions: .test, timingOptions: .test, backend: backend, saver: nil)
        model.video.options = options
        await model.send(.start)
        await model.send(.manual(.setEnabled(true)))
        await model.send(.video(.setSettings(Self.settings(rate: 30, keeps: keeps))))
        await model.send(.video(.setMode(.video)))
        return model
    }

    /// Video settings with a frame rate.
    private static func settings(rate: VideoFrameRate, keeps: Bool = true) -> VideoSettings {
        var settings = VideoSettings()
        settings.frameRate = rate
        settings.keepsShutterAngle = keeps
        return settings
    }

    /// Whether the shutter reads a time.
    private func reads(_ model: CameraModel, _ seconds: Double) -> Bool {
        model.manual.value(of: .shutter).map { abs($0 - seconds) < 1e-9 } ?? false
    }

    @Test func aShutterSetByHandFollowsTheFrameRate() async throws {
        let model = await model()
        await model.send(.manual(.setValue(.shutter, 1.0 / 60)))
        let steps: [(VideoFrameRate, Double)] = [
            (60, 1.0 / 120), (24, 1.0 / 48), (.fps23_98, 1.001 / 48), (120, 1.0 / 240), (30, 1.0 / 60),
        ]
        for (rate, shutter) in steps {
            await model.send(.video(.setSettings(Self.settings(rate: rate))))
            #expect(model.video.plan?.frameRate == rate)
            #expect(reads(model, shutter), "\(rate) fps")
            #expect(abs(try #require(model.shutterAngle) - 180) < 0.0001)
        }
    }

    @Test func aShutterSetByHandStaysWhileTheSettingIsOff() async {
        let model = await model(keeps: false)
        await model.send(.manual(.setValue(.shutter, 1.0 / 60)))
        await model.send(.video(.setSettings(Self.settings(rate: 60, keeps: false))))
        #expect(reads(model, 1.0 / 60))
        // Longer than the new frame: the camera's limit, as before.
        await model.send(.video(.setSettings(Self.settings(rate: 120, keeps: false))))
        #expect(reads(model, 1.0 / 120))
    }

    @Test func aShutterOnAutoStaysTheCameras() async {
        let model = await model()
        await model.send(.video(.setSettings(Self.settings(rate: 60))))
        #expect(model.manual.settings.shutter == nil)
    }

    /// The camera's shortest time cuts the angle, and the next rate has it again.
    @Test func anAngleTheCameraCannotHaveIsNotLost() async {
        let model = await model()
        await model.send(.manual(.setValue(.shutter, 1.0 / 1000)))
        await model.send(.video(.setSettings(Self.settings(rate: 120))))
        #expect(reads(model, 0.0005))
        await model.send(.video(.setSettings(Self.settings(rate: 30))))
        #expect(reads(model, 1.0 / 1000))
    }

    /// Another lens can change the camera's rate too; a time-lapse's rate doesn't count.
    @Test func anotherLensCountsAndATimeLapseDoesNot() async {
        let model = await model()
        await model.send(.manual(.setValue(.shutter, 1.0 / 60)))
        await model.send(.selectLens("tele"))
        #expect(reads(model, 1.0 / 48))
        await model.send(.selectLens("wide"))
        #expect(reads(model, 1.0 / 60))
        var timeLapse = Self.settings(rate: 30)
        timeLapse.isTimeLapse = true
        timeLapse.timeLapsePlaybackRate = 24
        await model.send(.video(.setSettings(timeLapse)))
        #expect(model.video.plan?.frameRate == 24)
        #expect(reads(model, 1.0 / 60))
        await model.send(.video(.setSettings(Self.settings(rate: 30))))
        #expect(reads(model, 1.0 / 60))
    }

    /// The rate can change while the camera is in Photo, where Video's shutter waits.
    @Test func aRateChangedInPhotoCountsToo() async {
        let model = await model()
        await model.send(.manual(.setValue(.shutter, 1.0 / 60)))
        await model.send(.video(.setMode(.photo)))
        await model.send(.manual(.setValue(.shutter, 1.0 / 1000)))
        await model.send(.video(.setSettings(Self.settings(rate: 60))))
        #expect(reads(model, 1.0 / 1000), "Photo's own stays")
        await model.send(.video(.setMode(.video)))
        #expect(reads(model, 1.0 / 120))
        await model.send(.video(.setMode(.photo)))
        #expect(reads(model, 1.0 / 1000))
        #expect(model.video.planOfWaitingShutter?.frameRate == 60)
    }

    /// A preset's shutter for Video is taken as it is, whatever the rate was before.
    @Test func aPresetsShutterIsNotConverted() async {
        let model = await model()
        await model.send(.manual(.setValue(.shutter, 1.0 / 60)))
        await model.send(.video(.setMode(.photo)))
        await model.send(.video(.setSettings(Self.settings(rate: 60))))
        var setup = model.cameraSetup
        setup.videoShutter = 1.0 / 240
        #expect(await model.applyCameraSetup(setup, manualControlsOn: true) == [])
        await model.send(.video(.setMode(.video)))
        #expect(reads(model, 1.0 / 240))
    }

    /// A change that isn't the rate's leaves the shutter as it is, and so does a visit to Photo in an app
    /// whose modes share one shutter.
    @Test func otherChangesLeaveTheShutter() async {
        let model = await model(options: ExposurePerModeTests.sharing)
        await model.send(.manual(.setValue(.shutter, 1.0 / 60)))
        var silent = Self.settings(rate: 30)
        silent.recordsSound = false
        await model.send(.video(.setSettings(silent)))
        #expect(reads(model, 1.0 / 60))
        await model.send(.video(.setMode(.photo)))
        await model.send(.video(.setSettings(Self.settings(rate: 60))))
        await model.send(.video(.setMode(.video)))
        #expect(reads(model, 1.0 / 60), "chosen as a time in Photo, with no frame rate")
    }

    /// A preset's own shutter and frame rate come back together: its shutter isn't changed again.
    @Test func aPresetsShutterIsKeptAsSaved() async throws {
        let model = await model()
        let settings = NopeSettings(store: InMemorySettingsStore(), configuration: .test)
        settings.setShowsManualControls(true)
        settings.setCameraMode(.video)
        settings.setVideo(Self.settings(rate: 60))
        await model.send(.video(.setSettings(settings.video)))
        await model.send(.manual(.setValue(.shutter, 1.0 / 125)))
        let presets = SettingsPresets(settings: settings)
        let preset = try presets.saveCurrent(named: "60", camera: model)
        settings.setVideo(Self.settings(rate: 30))
        await model.send(.video(.setSettings(settings.video)))
        #expect(reads(model, 2.0 / 125))
        #expect(await presets.apply(.saved(preset.id), camera: model, location: nil).isApplied)
        #expect(model.video.plan?.frameRate == 60)
        #expect(reads(model, 1.0 / 125))
    }
}
