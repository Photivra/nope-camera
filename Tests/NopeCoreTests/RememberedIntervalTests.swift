import Foundation
import Testing

@_spi(NopeInternals) @testable import NopeCore

/// The interval series remembered across launches (issue #274; docs/design/release-1.2.md,
/// section 1): stored when the camera's series changes, given back to the camera at launch, never
/// reopening Interval as the mode, kept apart from what presets and Shortcuts apply, and removed
/// by Factory Defaults.
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct RememberedIntervalTests {
    /// A series unlike the default in every value.
    static let chosen = IntervalSettings(
        interval: 30, count: 120, stopAfter: .time, duration: 7200, startDelay: .tenSeconds, stopsOnLowBattery: true,
        checksStorage: false, retakesInterruptedPhotos: false, showsEstimate: false)

    /// A started camera.
    static func makeModel() async -> CameraModel {
        await RememberedDriveTests.makeModel()
    }

    // MARK: - Stored form

    @Test func eachValueSurvivesTheStoredForm() throws {
        let data = try #require(StoredIntervalSettings.data(of: Self.chosen))
        #expect(StoredIntervalSettings.settings(from: data) == Self.chosen)
        let standard = try #require(StoredIntervalSettings.data(of: .standard))
        #expect(StoredIntervalSettings.settings(from: standard) == .standard)
    }

    @Test func missingFieldsReadAsTheDefaultSeries() throws {
        let data = Data(#"{"interval": 5}"#.utf8)
        #expect(StoredIntervalSettings.settings(from: data) == IntervalSettings.standard.with(interval: 5))
        #expect(StoredIntervalSettings.settings(from: Data("{}".utf8)) == .standard)
    }

    @Test func unknownEndsAndDelaysReadAsAPresetsDo() throws {
        let data = Data(#"{"stopAfter": "sunset", "startDelay": 7, "count": 5000, "interval": 0}"#.utf8)
        let series = try #require(StoredIntervalSettings.settings(from: data))
        #expect(series.stopAfter == .numberOfPhotos)
        #expect(series.startDelay == nil)
        #expect(series.count == IntervalSettings.countRange.upperBound, "moved into its range")
        #expect(series.interval == IntervalSettings.intervalRange.lowerBound)
    }

    @Test func unreadableDataIsNoSeries() {
        #expect(StoredIntervalSettings.settings(from: Data("not json".utf8)) == nil)
        #expect(StoredIntervalSettings.settings(from: Data(#"{"count": "ten"}"#.utf8)) == nil)
        #expect(StoredIntervalSettings.settings(from: Data("[]".utf8)) == nil)
    }

    @Test func theKeyNeverChangesAndIsSharedAndInPresets() {
        #expect(NopeSettings.Key.interval == "NopeSettings.interval")
        #expect(SharedSettingsStore.isSettingsKey(NopeSettings.Key.interval), "in the Lock Screen camera's snapshot")
        #expect(!NopeSettings.Key.presetExcludedKeys.contains(NopeSettings.Key.interval))
    }

    // MARK: - Settings

    @Test func aNewInstallHoldsNoSeriesAndWritesNone() {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        #expect(settings.interval == nil)
        #expect(settings.rememberedDrive.interval == nil)
        // The default series isn't written: nothing was chosen.
        settings.storeRememberedDrive(RememberedDrive(interval: .standard))
        #expect(scratch.defaults.object(forKey: NopeSettings.Key.interval) == nil)
        // Choices with no series leave the stored one alone.
        settings.storeRememberedDrive(RememberedDrive(timerDelay: .tenSeconds))
        #expect(settings.interval == nil)
    }

    @Test func aChangedSeriesIsStoredAndKeptAcrossARelaunch() {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        settings.storeRememberedDrive(RememberedDrive(interval: Self.chosen), changedFrom: RememberedDrive(interval: .standard))
        #expect(settings.interval == Self.chosen)
        #expect(NopeSettings(defaults: scratch.defaults).interval == Self.chosen)

        // Back to the default series: stored as such, since it was chosen.
        settings.storeRememberedDrive(RememberedDrive(interval: .standard), changedFrom: RememberedDrive(interval: Self.chosen))
        #expect(NopeSettings(defaults: scratch.defaults).interval == .standard)
    }

    @Test func aSeriesTheCameraDidntChangeKeepsWhatAPresetStored() {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        settings.storeRememberedDrive(RememberedDrive(interval: Self.chosen))
        // Another choice changed; the camera's series is the one it had before.
        settings.storeRememberedDrive(
            RememberedDrive(timerDelay: .tenSeconds, interval: .standard),
            changedFrom: RememberedDrive(interval: .standard))
        #expect(settings.interval == Self.chosen)
    }

    @Test func unreadableStoredDataIsNoSeries() {
        let scratch = ScratchDefaults()
        scratch.defaults.set(Data("not json".utf8), forKey: NopeSettings.Key.interval)
        #expect(NopeSettings(defaults: scratch.defaults).interval == nil)
    }

    @Test func reloadReadsAnotherWritersSeries() {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        NopeSettings(defaults: scratch.defaults).storeRememberedDrive(RememberedDrive(interval: Self.chosen))
        #expect(settings.reload())
        #expect(settings.interval == Self.chosen)
    }

    // MARK: - The camera

    @Test func theCamerasChoicesHoldItsSeries() async {
        let model = await Self.makeModel()
        #expect(model.rememberedDrive.interval == .standard)
        await model.send(.manual(.setInterval(Self.chosen)))
        #expect(model.rememberedDrive.interval == Self.chosen)
    }

    @Test func aRelaunchStartsFromTheSeriesUsedLastOnSingle() async {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        let first = await Self.makeModel()
        let start = first.rememberedDrive
        await first.send(.drive(.setMode(.interval)))
        await first.send(.manual(.setInterval(Self.chosen)))
        settings.storeRememberedDrive(first.rememberedDrive, changedFrom: start)

        // The next launch: a new camera and new settings on the same store.
        let next = await Self.makeModel()
        let actions = next.actionCount
        await next.restoreDrive(from: NopeSettings(defaults: scratch.defaults))
        #expect(next.manual.interval == Self.chosen)
        #expect(next.drive.mode == .single, "never reopened on Interval")
        #expect(next.actionCount == actions, "restoring isn't the person's action")
    }

    @Test func withNoStoredSeriesTheCameraKeepsItsOwn() async {
        let model = await Self.makeModel()
        await model.send(.manual(.setInterval(Self.chosen)))
        await model.restoreDrive(from: NopeSettings(defaults: ScratchDefaults().defaults))
        #expect(model.manual.interval == Self.chosen)
    }

    @Test func aPresetsSeriesWinsAndIsThenStored() async throws {
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        let presets = SettingsPresets(settings: settings)
        let model = await Self.makeModel()
        await model.send(.manual(.setInterval(Self.chosen)))
        let preset = try presets.saveCurrent(named: "Stars", camera: model)
        #expect(preset.camera.intervalSettings == Self.chosen)

        // The person changes the series and it is stored; the preset then gives its own back.
        let before = model.rememberedDrive
        await model.send(.manual(.setInterval(.standard.with(count: 50))))
        settings.storeRememberedDrive(model.rememberedDrive, changedFrom: before)
        #expect(settings.interval == IntervalSettings.standard.with(count: 50))
        #expect(await presets.apply(.saved(preset.id), camera: model, location: nil).isApplied)
        #expect(model.manual.interval == Self.chosen)
        #expect(settings.interval == Self.chosen)
    }

    @Test func factoryDefaultsForgetsTheSeries() async {
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        let presets = SettingsPresets(settings: settings)
        let model = await Self.makeModel()
        let before = model.rememberedDrive
        await model.send(.manual(.setInterval(Self.chosen)))
        settings.storeRememberedDrive(model.rememberedDrive, changedFrom: before)
        #expect(settings.interval == Self.chosen)

        #expect(await presets.apply(.factoryDefaults, camera: model, location: nil).isApplied)
        #expect(model.manual.interval == .standard, "the factory camera's series")
        #expect(settings.interval == nil, "the default series is not written")
    }
}
