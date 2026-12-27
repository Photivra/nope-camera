import Foundation
import Testing

@_spi(NopeInternals) @testable import NopeCore

/// The lists and limits are the app's (decision 211, item A17): each list is checked when the
/// options are made, and the model offers and accepts what the app passes, not 1.1.0's values.
@MainActor
struct DriveOptionsTests {
    typealias Fixtures = ManualFixtures

    /// The second options: values other than 1.1.0's.
    static let second = TestConfiguration.secondDrive

    /// Options with one value changed from 1.1.0's.
    static func options(
        exposureBracketFrameCounts: [Int] = DriveOptions.test.exposureBracketFrameCounts,
        exposureBracketSteps: [Double] = DriveOptions.test.exposureBracketSteps,
        focusBracketFrameCounts: [Int] = DriveOptions.test.focusBracketFrameCounts,
        astroFrameCounts: [Int] = DriveOptions.test.astroFrameCounts,
        listedIntervals: [Double] = DriveOptions.test.listedIntervals,
        listedPhotoCounts: [Int] = DriveOptions.test.listedPhotoCounts,
        maximumBurstFrames: Int = DriveOptions.test.maximumBurstFrames,
        torchLevels: [Double] = DriveOptions.test.torchLevels,
        maximumPresetNameLength: Int = DriveOptions.test.maximumPresetNameLength
    ) -> DriveOptions? {
        DriveOptions(
            exposureBracketFrameCounts: exposureBracketFrameCounts, exposureBracketSteps: exposureBracketSteps,
            focusBracketFrameCounts: focusBracketFrameCounts, astroFrameCounts: astroFrameCounts,
            listedIntervals: listedIntervals, listedPhotoCounts: listedPhotoCounts, maximumBurstFrames: maximumBurstFrames,
            torchLevels: torchLevels, maximumPresetNameLength: maximumPresetNameLength)
    }

    // MARK: - Bounds

    @Test func theOptionsKeepWhatTheyAreGiven() throws {
        let options = try #require(Self.options())
        #expect(options == .test)
        #expect(Self.second.exposureBracketFrameCounts == [2, 5])
        #expect(Self.second.exposureBracketSteps == [0.5, 1.5])
        #expect(Self.second.focusBracketFrameCounts == [4, 8, 16])
        #expect(Self.second.astroFrameCounts == [7, 70])
        #expect(Self.second.listedIntervals == [4, 40])
        #expect(Self.second.listedPhotoCounts == [6, 60])
        #expect(Self.second.maximumBurstFrames == 16)
        #expect(Self.second.torchLevels == [0.3, 0.9])
        #expect(Self.second.maximumPresetNameLength == 12)
        #expect(DriveOptions.minimumBracketFrameCount == 2)
        #expect(DriveOptions.minimumBurstFrames == 2)
    }

    @Test func eachValueOutsideItsBoundsIsRefused() {
        #expect(Self.options(maximumBurstFrames: 1) == nil)
        #expect(Self.options(maximumPresetNameLength: 0) == nil)
        #expect(Self.options(exposureBracketFrameCounts: []) == nil)
        #expect(Self.options(exposureBracketFrameCounts: [1, 3]) == nil)
        #expect(Self.options(exposureBracketFrameCounts: [5, 3]) == nil)
        #expect(Self.options(exposureBracketFrameCounts: [3, 3]) == nil)
        #expect(Self.options(exposureBracketSteps: [0, 1]) == nil)
        #expect(Self.options(exposureBracketSteps: [1, .infinity]) == nil)
        #expect(Self.options(exposureBracketSteps: [.nan]) == nil)
        #expect(Self.options(focusBracketFrameCounts: [3, 60]) == nil)
        #expect(Self.options(focusBracketFrameCounts: [3, 20], maximumBurstFrames: 10) == nil)
        #expect(Self.options(focusBracketFrameCounts: [1]) == nil)
        #expect(Self.options(astroFrameCounts: [0, 5]) == nil)
        #expect(Self.options(listedIntervals: [0.5, 1]) == nil)
        #expect(Self.options(listedIntervals: [1, 7200]) == nil)
        #expect(Self.options(listedPhotoCounts: [1, 2]) == nil)
        #expect(Self.options(listedPhotoCounts: [2, 1000]) == nil)
        #expect(Self.options(torchLevels: [0, 1]) == nil)
        #expect(Self.options(torchLevels: [0.5, 1.5]) == nil)
        // The bounds themselves are allowed.
        #expect(Self.options(focusBracketFrameCounts: [2, 50], maximumBurstFrames: 50) != nil)
        #expect(Self.options(astroFrameCounts: [1]) != nil)
        #expect(Self.options(listedIntervals: [1, 3600], listedPhotoCounts: [2, 999]) != nil)
        #expect(Self.options(maximumBurstFrames: 2, maximumPresetNameLength: 1) == nil, "focus counts above 2")
        #expect(Self.options(focusBracketFrameCounts: [2], maximumBurstFrames: 2, maximumPresetNameLength: 1) != nil)
    }

    @Test func aLensLimitsTheExposureBracketsFrames() {
        #expect(DriveOptions.test.exposureBracketFrameCounts(for: Fixtures.wide) == [3, 5])
        #expect(Self.second.exposureBracketFrameCounts(for: Fixtures.wide) == [2, 5])
        #expect(Self.second.exposureBracketFrameCounts(for: Fixtures.bare).isEmpty)
    }

    @Test func theConfigurationCarriesTheOptions() {
        #expect(NopeConfiguration.test.drive == .test)
    }

    // MARK: - Through the model

    /// A started camera made with the second options.
    func makeModel(
        _ options: DriveOptions = DriveOptionsTests.second, backend: (any CaptureBackend)? = nil,
        reader: (any DeviceStatusReading)? = FakeStatusReader(bytes: nil)
    ) async -> CameraModel {
        let backend = backend ?? ScriptedManualBackend(lenses: [Fixtures.wide, Fixtures.bare])
        let model = CameraModel(
            driveOptions: options, timingOptions: .test, backend: backend, saver: CameraModelTests.saver(), sleep: { _ in },
            deviceStatusReader: reader)
        await model.send(.start)
        return model
    }

    @Test func theModelKeepsTheOptions() async {
        let model = await makeModel()
        #expect(model.driveOptions == Self.second)
        #expect(model.manual.driveOptions == Self.second)
    }

    @Test func theExposureBracketOffersAndAcceptsTheAppsLists() async {
        let model = await makeModel()
        await model.manual.record(Fixtures.reading)
        #expect(model.manual.bracketFrameCounts == [2, 5])
        #expect(model.manual.canBracket(BracketSettings(frameCount: 2, step: 0.5)))
        #expect(!model.manual.canBracket(BracketSettings(frameCount: 3, step: 0.5)))
        #expect(!model.manual.canBracket(BracketSettings(frameCount: 2, step: 1)))
        await model.send(.manual(.setBracket(BracketSettings(frameCount: 3, step: 1))))
        #expect(model.manual.bracket == nil, "1.1.0's values aren't the app's")
        await model.send(.manual(.setBracket(BracketSettings(frameCount: 5, step: 1.5))))
        #expect(model.manual.bracket == BracketSettings(frameCount: 5, step: 1.5))
        #expect(model.deviceOffersBracket)
    }

    @Test func aDeviceWithoutABracketingLensOffersNoBracketWithTheAppsLists() async {
        let options = Self.options(exposureBracketFrameCounts: [7])!
        let model = await makeModel(options, backend: SimulatedCaptureBackend(
            permission: .authorized,
            capabilities: DeviceCapabilities(lenses: [Lens(id: "w", kind: .wide, bayerRAWFormat: "bgg4", maxBracketedPhotoCount: 5)]),
            capturePreference: .bayerRAWWhereAvailable))
        #expect(!model.deviceOffersBracket)
        let fits = await makeModel(.test, backend: SimulatedCaptureBackend(
            permission: .authorized,
            capabilities: DeviceCapabilities(lenses: [Lens(id: "w", kind: .wide, bayerRAWFormat: "bgg4", maxBracketedPhotoCount: 5)]),
            capturePreference: .bayerRAWWhereAvailable))
        #expect(fits.deviceOffersBracket)
    }

    @Test func theAstroRunTakesTheAppsCounts() async {
        let model = await makeModel(reader: FakeStatusReader(bytes: 10_000_000_000))
        await model.send(.astro(.setOn(true)))
        await model.send(.astro(.setFrameCount(5)))
        #expect(model.astro.frameCount == AstroModel.defaultFrameCount, "1.1.0's count isn't the app's")
        await model.send(.astro(.setFrameCount(70)))
        #expect(model.astro.frameCount == 70)
    }

    @Test func aFocusBracketsFramesMoveToTheAppsNearest() async {
        let model = await makeModel()
        await model.send(.bracket(.setFocus(FocusBracketSettings(nearest: 0.2, farthest: 0.8, frameCount: 10))))
        #expect(model.bracketing.focus.frameCount == 8)
        #expect(model.bracketing.focus.nearest == 0.2)
        await model.send(.bracket(.setFocus(FocusBracketSettings(nearest: 0, farthest: 1, frameCount: 50))))
        #expect(model.bracketing.focus.frameCount == 16)
    }

    @Test func aBurstStopsAtTheAppsMostFrames() async {
        let clock = ManualClock()
        let model = CameraModel(
            driveOptions: Self.second, timingOptions: .test, backend: ScriptedBackend(capabilities: CameraModelTests.oneLens),
            saver: CameraModelTests.saver(), sleep: { clock.sleep($0) }, now: { clock.now() })
        await model.send(.start)
        await model.send(.drive(.setMode(.burst)))
        await model.send(.drive(.startBurst))
        #expect(model.drive.lastBurst.outcome == BurstOutcome(end: .limitReached, saved: 16))
    }

    @Test func intervalShootingListsTheAppsValues() {
        let standard = IntervalSettings.standard
        let listed = standard.with(interval: 4).with(count: 60)
        #expect(listed.intervalChoices(Self.second) == [4, 40])
        #expect(listed.countChoices(Self.second) == [6, 60])
        #expect(standard.with(interval: 10).intervalChoices(Self.second) == [4, 10, 40])
        #expect(standard.with(count: 100).countChoices(Self.second) == [6, 60, 100])
    }

    @Test func aPresetsNameIsLimitedByTheAppsLength() throws {
        let scratch = ScratchDefaults()
        var configuration = NopeConfiguration.test
        configuration.drive = Self.second
        let presets = SettingsPresets(
            settings: NopeSettings(store: UserDefaultsSettingsStore(scratch.defaults), configuration: configuration))
        #expect(presets.maximumNameLength == 12)
        #expect(presets.problem(withName: String(repeating: "a", count: 12)) == nil)
        #expect(presets.problem(withName: String(repeating: "a", count: 13)) == .tooLong)
    }
}
