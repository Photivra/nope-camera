import Foundation
import Testing

@testable import NopeCore

/// The hint that lights may flicker in the video (docs/design/release-1.3-additions.md, section 8):
/// which shutters show the flicker of mains light, which even it out, and when the hint is wanted.
@MainActor
struct LightFlickerTests {
    /// A camera in Video whose app keeps a closed hint away for 5 minutes
    /// (``TestConfiguration/secondTiming``), and the clock that measures them.
    func makeModel(
        settings: VideoSettings = .neutral, isOn: Bool = true
    ) async -> (CameraModel, ManualClock) {
        let clock = ManualClock()
        let model = CameraModel(
            driveOptions: .test, timingOptions: TestConfiguration.secondTiming, backend: ScriptedVideoBackend(),
            saver: CameraModelTests.saver(), now: { clock.now() })
        model.video.options = VideoFixture.app
        await model.send(.start)
        await model.send(.video(.setSettings(settings)))
        if isOn { await model.send(.video(.setMode(.video))) }
        return (model, clock)
    }

    /// A reading of light that flickers, or doesn't, at a shutter speed.
    static func reading(_ duration: Double, flickers: Bool = true) -> ExposureReading {
        ExposureReading(
            iso: 400, exposureDuration: duration, exposureOffset: 0, lensPosition: 0.5, aperture: 1.8, whiteBalance: nil,
            findsFlicker: flickers)
    }

    /// Bands at both mains frequencies.
    static let banding = reading(1.0 / 250)

    /// Whole pulses at 60 Hz.
    static let even = reading(1.0 / 60)

    // MARK: - The shutter

    /// Whole pulses leave no ripple, half a pulse leaves 2/π of it (sin(π/2) / (π/2)).
    @Test func rippleIsWhatIsLeftOfASineWave() {
        for frequency in LightFlicker.mainsFrequencies {
            #expect(LightFlicker.ripple(exposureDuration: 1 / frequency, mainsFrequency: frequency) < 1e-9)
            #expect(LightFlicker.ripple(exposureDuration: 1 / (2 * frequency), mainsFrequency: frequency) < 1e-9)
            let half = LightFlicker.ripple(exposureDuration: 1 / (4 * frequency), mainsFrequency: frequency)
            #expect(abs(half - 2 / Double.pi) < 1e-9)
        }
        for invalid in [0, -1, Double.nan, .infinity] {
            #expect(LightFlicker.ripple(exposureDuration: invalid, mainsFrequency: 50) == 1)
        }
    }

    /// The speeds that even out either frequency, and film's 1/48 s, don't count.
    @Test(arguments: [24, 25, 30, 48, 50, 60, 100, 120, 125])
    func aSpeedThatFitsEitherFrequencyShowsNone(denominator: Int) {
        #expect(!LightFlicker.showsFlicker(exposureDuration: 1 / Double(denominator)))
    }

    @Test(arguments: [55, 70, 90, 180, 250, 500, 8000])
    func aSpeedThatFitsNeitherShowsIt(denominator: Int) {
        #expect(LightFlicker.showsFlicker(exposureDuration: 1 / Double(denominator)))
    }

    @Test func aTimeThatIsNoneShowsNone() {
        for invalid in [0, -1, Double.nan, .infinity] { #expect(!LightFlicker.showsFlicker(exposureDuration: invalid)) }
    }

    /// The speeds to suggest fit the frame and the lens, and none of them shows flicker itself.
    @Test func suggestedSpeedsFitTheFrameAndTheLens() {
        let rates: [(VideoFrameRate, [Double])] = [
            (24, [50, 60]), (.fps29_97, [50, 60]), (.fps59_94, [60, 100]), (30, [50, 60]), (50, [50, 60]), (60, [60, 100]), (100, [100, 120]), (120, [120]), (240, []),
        ]
        for (rate, expected) in rates {
            let speeds = LightFlicker.evenShutters(frameRate: rate, in: nil)
            #expect(speeds == expected.map { 1 / $0 }, "\(rate) fps")
            #expect(speeds.allSatisfy { !LightFlicker.showsFlicker(exposureDuration: $0) })
        }
        #expect(LightFlicker.evenShutters(frameRate: 30, in: 0.0001...0.018) == [1.0 / 60, 1.0 / 100])
        #expect(LightFlicker.evenShutters(frameRate: 30, in: 0.0001...0.001).isEmpty)
    }

    // MARK: - The hint

    @Test func itShowsInVideoWhileTheShutterShowsTheFlicker() async {
        let (model, _) = await makeModel()
        #expect(!model.showsFlickerHint)
        await model.manual.record(Self.banding)
        #expect(model.showsFlickerHint)
        #expect(model.evenShutters == [1.0 / 50, 1.0 / 60])
        await model.manual.record(Self.even)
        #expect(!model.showsFlickerHint)
        await model.manual.record(Self.reading(1.0 / 250, flickers: false))
        #expect(!model.showsFlickerHint, "steady light")
    }

    @Test func inPhotoThereIsNone() async {
        let (model, _) = await makeModel(isOn: false)
        await model.manual.record(Self.banding)
        #expect(!model.showsFlickerHint)
        #expect(model.evenShutters.isEmpty)
    }

    /// Off hides the hint only: on again, it shows at once.
    @Test func theSettingTurnsItOff() async {
        var settings = VideoSettings.neutral
        settings.showsFlickerHint = false
        let (model, _) = await makeModel(settings: settings)
        await model.manual.record(Self.banding)
        #expect(!model.showsFlickerHint)
        settings.showsFlickerHint = true
        await model.send(.video(.setSettings(settings)))
        await model.manual.record(Self.banding)
        #expect(model.showsFlickerHint)
    }

    /// Without a format to record there is nothing to say.
    @Test func withoutAPlanThereIsNone() async {
        let (model, _) = await makeModel()
        await model.manual.record(Self.banding)
        model.video.plan = nil
        #expect(!model.showsFlickerHint)
        #expect(model.evenShutters.isEmpty)
    }

    @Test func recordingKeepsTheHint() async {
        let (model, _) = await makeModel()
        model.video.saver = FakeRecordingSaver()
        await model.manual.record(Self.banding)
        await model.send(.capture)
        #expect(model.video.state.isActive)
        #expect(model.showsFlickerHint)
    }

    // MARK: - Closing it

    /// Closed, it stays away for the app's quiet time whatever the light and the shutter do.
    @Test func aClosedHintStaysAwayForTheQuietTime() async {
        let (model, clock) = await makeModel()
        await model.manual.record(Self.banding)
        await model.send(.auto(.dismissFlickerHint))
        #expect(!model.showsFlickerHint)
        for reading in [Self.even, Self.banding] { await model.manual.record(reading) }
        #expect(!model.showsFlickerHint)
        clock.advance(by: .seconds(299))
        for reading in [Self.even, Self.banding] { await model.manual.record(reading) }
        #expect(!model.showsFlickerHint)
        clock.advance(by: .seconds(1))
        await model.manual.record(Self.banding)
        #expect(!model.showsFlickerHint, "not in the same light and shutter it was closed in")
        for reading in [Self.even, Self.banding] { await model.manual.record(reading) }
        #expect(model.showsFlickerHint)
    }

    /// The quiet time also ends on a reading that follows a pause in them.
    @Test func theQuietTimeEndsBeforeTheNextReading() async {
        let (model, clock) = await makeModel()
        await model.manual.record(Self.banding)
        await model.send(.auto(.dismissFlickerHint))
        await model.manual.record(Self.even)
        clock.advance(by: .seconds(300))
        await model.manual.record(Self.banding)
        #expect(model.showsFlickerHint)
    }

    /// Changing the mode starts the readings over; it doesn't end the quiet time.
    @Test func theModeDoesNotBringItBack() async {
        let (model, _) = await makeModel()
        await model.manual.record(Self.banding)
        await model.send(.auto(.dismissFlickerHint))
        for mode in [CameraMode.photo, .video] { await model.send(.video(.setMode(mode))) }
        await model.manual.record(Self.banding)
        #expect(!model.showsFlickerHint)
    }

    /// Closing a hint that isn't there hides no later one, and the steady hint's closing is apart.
    @Test func closingWithoutAHintDoesNothing() async {
        let (model, _) = await makeModel()
        await model.send(.auto(.dismissFlickerHint))
        await model.send(.auto(.dismissSteadyHint))
        await model.manual.record(Self.banding)
        #expect(model.showsFlickerHint)
    }

    /// A reading taken before the lens or the mode changed says nothing about the new one.
    @Test func theHintLeavesWhenTheReadingsStartOver() async {
        let (model, _) = await makeModel()
        await model.manual.record(Self.banding)
        model.manual.updateFlicker(nil)
        #expect(!model.showsFlickerHint)
    }
}
