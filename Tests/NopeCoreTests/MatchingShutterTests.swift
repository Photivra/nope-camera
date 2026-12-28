import Testing

@testable import NopeCore

/// The 180° shutter: half of each frame's time, exactly, as a choice and as a step (issue #22).
@MainActor
struct MatchingShutterTests {
    /// Every rate the camera can offer, and its 180° speed as cameras write it.
    nonisolated static let speeds: [(VideoFrameRate, Double)] = [
        (.fps23_98, 47.952047952), (.fps29_97, 59.94005994), (.fps59_94, 119.88011988), (24, 48), (25, 50), (30, 60), (48, 96), (50, 100), (60, 120), (100, 200), (120, 240), (240, 480),
    ]

    @Test(arguments: speeds)
    func halfOfEachFrame(rate: VideoFrameRate, speed: Double) throws {
        let duration = try #require(ShutterAngle.exposureDuration(degrees: ShutterAngle.halfTurn, frameRate: rate))
        #expect(abs(duration * speed - 1) < 1e-9)
        let angle = try #require(ShutterAngle.degrees(exposureDuration: duration, frameRate: rate))
        #expect(abs(angle - 180) < 1e-9)
    }

    @Test func anAngleThatIsNoneHasNoTime() {
        #expect(ShutterAngle.exposureDuration(degrees: 0, frameRate: 24) == nil)
        #expect(ShutterAngle.exposureDuration(degrees: .infinity, frameRate: 24) == nil)
        #expect(ShutterAngle.exposureDuration(degrees: .nan, frameRate: 24) == nil)
    }

    // MARK: - The step

    @Test func theSpeedIsAStepBetweenTheMarkedOnes() throws {
        let scale = ControlScale.bounded(ControlScale.nominalShutterValues, to: 0.0005...1.0 / 24)
        let with = scale.including(speed: 1.0 / 48)
        #expect(with.values.count == scale.values.count + 1)
        #expect(with.range == scale.range)
        #expect(with.value(from: 1.0 / 50, steppedBy: 1) == 1.0 / 48)
        #expect(with.value(from: 1.0 / 48, steppedBy: 1) == 1.0 / 40)
    }

    @Test func aMarkedSpeedIsNotListedTwice() {
        let scale = ControlScale.bounded(ControlScale.nominalShutterValues, to: 0.0005...1.0 / 24)
        #expect(scale.including(speed: 1.0 / 60) == scale)
        // Written 1/60 too, so it takes the marked speed's place.
        let near = scale.including(speed: 1.0 / 59.94)
        #expect(near.values.count == scale.values.count)
        #expect(near.values.contains(1.0 / 59.94) && !near.values.contains(1.0 / 60))
    }

    @Test func aSpeedTheCameraLacksIsNoStep() {
        let scale = ControlScale.bounded(ControlScale.nominalShutterValues, to: 0.0005...1.0 / 60)
        #expect(scale.including(speed: 1.0 / 48) == scale)
        #expect(scale.including(speed: nil) == scale)
        #expect(ControlScale.bounded([], to: 0.01...0.01).including(speed: 0.01).values == [0.01])
    }

    // MARK: - The choice

    /// A camera in Video at a frame rate, with Manual Controls on.
    private func model(
        rate: VideoFrameRate, longest: Double = 1, shutterPriority: Bool = true, timeLapse: Bool = false
    ) async -> CameraModel {
        let controls = ManualCapabilities(
            supportsManualExposure: true, supportsShutterPriority: shutterPriority, supportsISOPriority: shutterPriority,
            supportsAperturePriority: false, exposureCompensationRange: nil, supportsExposureLock: false,
            supportsAutoFocus: false, supportsFocusLock: false, supportsManualFocus: false,
            supportsManualWhiteBalance: false, meteringModes: [.center])
        let lens = Lens(
            id: "wide", kind: .wide, bayerRAWFormat: "bgg4", isoRange: 50...3200, exposureDurationRange: 0.0005...longest,
            manualControls: controls)
        let option = VideoFormatOption(
            format: .appleLogProRes422, resolution: .uhd4K, dimensions: VideoFixture.uhd, frameRates: [.fps23_98, 24, 30, 60, 120])
        let backend = SimulatedCaptureBackend(
            permission: .authorized, capabilities: DeviceCapabilities(lenses: [lens]),
            recordable: VideoCapabilities(options: ["wide": [option]]), capturePreference: .bayerRAWWhereAvailable)
        let model = CameraModel(driveOptions: .test, timingOptions: .test, backend: backend, saver: nil)
        model.video.options = VideoFixture.app
        await model.send(.start)
        await model.send(.manual(.setEnabled(true)))
        await model.send(.video(.setSettings(Self.settings(rate: rate, timeLapse: timeLapse))))
        await model.send(.video(.setMode(.video)))
        return model
    }

    /// Video settings with a frame rate, with Keep Shutter Angle on.
    private static func settings(rate: VideoFrameRate, timeLapse: Bool = false) -> VideoSettings {
        var settings = VideoSettings()
        settings.frameRate = rate
        settings.keepsShutterAngle = true
        settings.isTimeLapse = timeLapse
        return settings
    }

    @Test func theChoiceSetsTheExactSpeed() async throws {
        let model = await model(rate: 24)
        #expect(!model.manual.isShutterMatched, "Auto is still the start")
        await model.send(.manual(.matchShutterToFrameRate))
        #expect(model.manual.settings.shutter == model.manual.matchingShutter)
        #expect(abs(try #require(model.manual.value(of: .shutter)) - 1.0 / 48) < 1e-12)
        #expect(model.manual.settings.iso == nil, "ISO stays on Auto with shutter priority")
        #expect(model.manual.isShutterMatched)
    }

    @Test func steppingAwayAndBackReturnsToIt() async {
        let model = await model(rate: 24)
        await model.send(.manual(.matchShutterToFrameRate))
        for steps in [1, -1] {
            await model.send(.manual(.step(.shutter, by: steps)))
            #expect(!model.manual.isShutterMatched)
            await model.send(.manual(.step(.shutter, by: -steps)))
            #expect(model.manual.settings.shutter == model.manual.matchingShutter)
        }
        await model.send(.manual(.setAuto(.shutter)))
        #expect(!model.manual.isShutterMatched)
    }

    @Test func itStaysMatchedWhenTheRateChanges() async throws {
        let model = await model(rate: 24)
        await model.send(.manual(.matchShutterToFrameRate))
        for rate: VideoFrameRate in [60, 120, 30, .fps23_98, 24] {
            await model.send(.video(.setSettings(Self.settings(rate: rate))))
            #expect(model.manual.isShutterMatched, "\(rate) fps")
            let speed = try #require(ShutterAngle.exposureDuration(degrees: ShutterAngle.halfTurn, frameRate: rate))
            #expect(model.manual.scale(for: .shutter)?.values.contains(speed) == true)
        }
    }

    @Test func withoutShutterPriorityISOIsFixedToo() async {
        let model = await model(rate: 24, shutterPriority: false)
        await model.send(.manual(.matchShutterToFrameRate))
        #expect(model.manual.isShutterMatched)
        #expect(model.manual.settings.iso != nil)
    }

    @Test func aSpeedTheCameraLacksGivesTheNearest() async {
        let model = await model(rate: 24, longest: 1.0 / 60)
        await model.send(.manual(.matchShutterToFrameRate))
        #expect(model.manual.settings.shutter == 1.0 / 60)
        #expect(!model.manual.isShutterMatched)
    }

    /// Photo has no frame rate, and a time-lapse's frames follow the interval.
    @Test func photoAndATimeLapseHaveNone() async {
        let model = await model(rate: 24)
        await model.send(.video(.setMode(.photo)))
        #expect(model.manual.matchingShutter == nil)
        await model.send(.manual(.matchShutterToFrameRate))
        #expect(model.manual.settings.shutter == nil)
        #expect(model.manual.scale(for: .shutter)?.values.contains(1.0 / 48) == false)

        let timeLapse = await self.model(rate: 24, timeLapse: true)
        #expect(timeLapse.video.plan?.timeLapse != nil)
        #expect(timeLapse.manual.matchingShutter == nil)
    }
}
