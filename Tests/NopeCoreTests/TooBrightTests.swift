import Foundation
import Testing

@testable import NopeCore

/// The hint that the video is too bright for the shutter set by hand: when a reading counts, that it
/// must last, and when a closed hint returns.
@MainActor
struct TooBrightTests {
    typealias Fixtures = ManualFixtures

    /// A camera in Video with the shutter set to 1/50 s, whose app keeps a closed hint away for 4
    /// minutes (``TestConfiguration/secondTiming``), and its clock.
    func makeModel(
        lens: Lens = Fixtures.basicLens, settings: VideoSettings = .neutral, isOn: Bool = true
    ) async -> (CameraModel, FakeClock) {
        let clock = FakeClock()
        let model = CameraModel(
            driveOptions: .test, timingOptions: TestConfiguration.secondTiming, backend: ManualVideoBackend(lens: lens),
            saver: CameraModelTests.saver(), clock: clock.clock)
        model.video.options = VideoFixture.app
        await model.send(.start)
        await model.send(.video(.setSettings(settings)))
        if isOn { await model.send(.video(.setMode(.video))) }
        await model.send(.manual(.setEnabled(true)))
        await model.send(.manual(.setValue(.shutter, 1.0 / 50)))
        return (model, clock)
    }

    /// A reading at 1/50 s, at the lowest ISO of ``ManualFixtures/basicLens`` unless told otherwise.
    static func reading(_ offset: Double, iso: Double = 20, aperture: Double = 2.2) -> ExposureReading {
        ExposureReading(
            iso: iso, exposureDuration: 1.0 / 50, exposureOffset: offset, lensPosition: 0.5, aperture: aperture, whiteBalance: nil)
    }

    /// Two stops over.
    static let bright = reading(2)

    /// On the meter.
    static let even = reading(0)

    /// Records a bright reading and lets its two seconds pass.
    func makeTooBright(_ model: CameraModel, _ clock: FakeClock) async {
        await model.manual.record(Self.bright)
        await waitForSleeps(clock)
        clock.advance(by: 2)
        await waitUntil { model.manual.findsTooBright }
    }

    // MARK: - The reading

    /// Whether a reading counts on a lens.
    static func applies(
        _ reading: ExposureReading, lens: Lens = Fixtures.basicLens, closesAperture: Bool = false, isFound: Bool = false
    ) -> Bool {
        TooBrightRule.applies(to: reading, lens: lens, closesAperture: closesAperture, isFound: isFound)
    }

    @Test func oneStopOverAtTheLowestISOCounts() {
        #expect(Self.applies(Self.reading(1)))
        #expect(!Self.applies(Self.reading(0.9)))
        #expect(Self.applies(Self.reading(0.9), isFound: true), "a third of a stop less before it leaves")
        #expect(!Self.applies(Self.reading(0.6), isFound: true))
        // Within a sixth of a stop of the lowest ISO, 20.
        #expect(Self.applies(Self.reading(1, iso: 22)))
        #expect(!Self.applies(Self.reading(1, iso: 23)))
        #expect(!Self.applies(Self.reading(.nan)))
        #expect(!Self.applies(Self.bright, lens: Fixtures.bare), "no ISO range")
    }

    /// An aperture the camera can still close comes first.
    @Test func anApertureThatCanCloseComesFirst() {
        let open = Self.reading(2, iso: 50, aperture: 1.5)
        #expect(!Self.applies(open, lens: Fixtures.wide, closesAperture: true))
        #expect(Self.applies(open, lens: Fixtures.wide))
        #expect(Self.applies(Self.reading(2, iso: 50, aperture: 4), lens: Fixtures.wide, closesAperture: true))
        #expect(Self.applies(Self.reading(2, iso: 50, aperture: 3.8), lens: Fixtures.wide, closesAperture: true), "a sixth of a stop")
        let unknown = Lens(id: "u", kind: .wide, bayerRAWFormat: nil, isoRange: 50...800)
        #expect(Self.applies(open, lens: unknown, closesAperture: true))
    }

    // MARK: - The hint

    @Test func itShowsAfterTwoSecondsWithoutABreak() async {
        let (model, clock) = await makeModel()
        await model.manual.record(Self.bright)
        await waitForSleeps(clock)
        #expect(!model.showsTooBrightHint)
        // Another reading as bright doesn't start the time again.
        clock.advance(by: 1.5)
        await model.manual.record(Self.reading(1.5))
        #expect(clock.pendingSleeps == 1)
        #expect(!model.showsTooBrightHint)
        clock.advance(by: 0.5)
        await waitUntil { model.manual.findsTooBright }
        #expect(model.showsTooBrightHint)
        await model.manual.record(Self.even)
        #expect(!model.showsTooBrightHint)
    }

    /// A pan past a window: the time starts again after a break.
    @Test func aBreakStartsTheTimeAgain() async {
        let (model, clock) = await makeModel()
        await model.manual.record(Self.bright)
        await waitForSleeps(clock)
        clock.advance(by: 1)
        await model.manual.record(Self.even)
        await waitUntil { clock.pendingSleeps == 0 }
        await model.manual.record(Self.bright)
        await waitForSleeps(clock)
        clock.advance(by: 1.5)
        for _ in 0..<100 { await Task.yield() }
        #expect(!model.showsTooBrightHint)
        clock.advance(by: 0.5)
        await waitUntil { model.manual.findsTooBright }
        #expect(model.showsTooBrightHint)
    }

    /// A wait that ends just as the picture stopped being too bright finds nothing.
    @Test func aWaitThatEndsTooLateFindsNothing() async {
        let (model, clock) = await makeModel()
        await model.manual.record(Self.bright)
        await waitForSleeps(clock)
        clock.advance(by: 2)
        await model.manual.record(Self.even)
        for _ in 0..<100 { await Task.yield() }
        #expect(!model.manual.findsTooBright)
    }

    @Test func inPhotoAndOnAutoThereIsNone() async {
        let (photo, photoClock) = await makeModel(isOn: false)
        await photo.manual.record(Self.bright)
        #expect(photoClock.pendingSleeps == 0)
        #expect(photo.manual.tooBrightSince == nil)
        let (auto, _) = await makeModel()
        await auto.send(.manual(.allAuto))
        await auto.manual.record(Self.bright)
        #expect(auto.manual.tooBrightSince == nil, "the camera sets the shutter")
    }

    /// Back on Auto the hint leaves at once, before the next reading.
    @Test func theShutterOnAutoEndsIt() async {
        let (model, clock) = await makeModel()
        await makeTooBright(model, clock)
        #expect(model.showsTooBrightHint)
        await model.send(.manual(.setAuto(.shutter)))
        #expect(!model.showsTooBrightHint)
    }

    /// Off hides the hint only: on again, it shows at once.
    @Test func theSettingTurnsItOff() async {
        var settings = VideoSettings.neutral
        settings.showsTooBrightHint = false
        let (model, clock) = await makeModel(settings: settings)
        await makeTooBright(model, clock)
        #expect(!model.showsTooBrightHint)
        settings.showsTooBrightHint = true
        await model.send(.video(.setSettings(settings)))
        #expect(model.showsTooBrightHint)
    }

    /// Without a format to record there is nothing to say.
    @Test func withoutAPlanThereIsNone() async {
        let (model, clock) = await makeModel()
        await makeTooBright(model, clock)
        model.video.plan = nil
        #expect(!model.showsTooBrightHint)
    }

    /// On a lens whose aperture the camera sets, the picture isn't too bright until it is closed; an
    /// aperture set by hand can't be closed by the camera.
    @Test func theApertureTheCameraSetsClosesFirst() async {
        let (model, _) = await makeModel(lens: Fixtures.wide)
        let open = Self.reading(2, iso: 50, aperture: 1.5)
        await model.manual.record(open)
        #expect(model.manual.tooBrightSince == nil)
        await model.manual.record(Self.reading(2, iso: 50, aperture: 4))
        #expect(model.manual.tooBrightSince != nil)
        await model.manual.record(open)
        #expect(model.manual.tooBrightSince == nil)
        await model.send(.manual(.setValue(.aperture, 1.5)))
        await model.manual.record(open)
        #expect(model.manual.tooBrightSince != nil)
    }

    // MARK: - Closing it

    /// Closed, it stays away for the app's quiet time whatever the light does, and after it until the
    /// picture was not too bright once.
    @Test func aClosedHintStaysAwayForTheQuietTime() async {
        let (model, clock) = await makeModel()
        await makeTooBright(model, clock)
        await model.send(.auto(.dismissTooBrightHint))
        #expect(!model.showsTooBrightHint)
        await model.manual.record(Self.even)
        await makeTooBright(model, clock)
        #expect(!model.showsTooBrightHint)
        clock.advance(by: 240)
        await model.manual.record(Self.bright)
        #expect(!model.showsTooBrightHint, "not in the same light it was closed in")
        await model.manual.record(Self.even)
        await makeTooBright(model, clock)
        #expect(model.showsTooBrightHint)
    }

    /// The quiet time also ends on a reading that follows a pause in them.
    @Test func theQuietTimeEndsBeforeTheNextReading() async {
        let (model, clock) = await makeModel()
        await makeTooBright(model, clock)
        await model.send(.auto(.dismissTooBrightHint))
        await model.manual.record(Self.even)
        clock.advance(by: 240)
        await makeTooBright(model, clock)
        #expect(model.showsTooBrightHint)
    }

    /// Closing a hint that isn't there hides no later one, and the flicker hint's closing is apart.
    @Test func closingWithoutAHintDoesNothing() async {
        let (model, clock) = await makeModel()
        await model.send(.auto(.dismissTooBrightHint))
        await model.send(.auto(.dismissFlickerHint))
        await makeTooBright(model, clock)
        #expect(model.showsTooBrightHint)
    }

    /// A model that is gone doesn't answer its wait.
    @Test func aWaitDoesNotKeepTheModel() async {
        let clock = FakeClock()
        var manual: ManualControlsModel? = ManualControlsModel(driveOptions: .test, backend: nil, clock: clock.clock)
        manual?.lensWillStart(Fixtures.basicLens)
        manual?.setLimitsAutoShutter(false)
        manual?.settings.shutter = 1.0 / 50
        await manual?.record(Self.bright)
        await waitForSleeps(clock)
        weak let released = manual
        let wait = manual?.tooBrightWait
        manual = nil
        #expect(released == nil)
        clock.advance(by: 2)
        await wait?.value
    }
}
