import Foundation
import Observation
import Testing

@_spi(NopeInternals) @testable import NopeCore

/// The Timer and Burst choices remembered across launches and saved in presets (issue #265;
/// docs/design/release-1.1-final.md, section 37; decision 149 (a)): the self-timer's delay, the
/// burst speed and whether Timer is the chosen mode. A new install and an update from 1.0.0 start
/// at 3 seconds, Fast and Single.
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct RememberedDriveTests {
    typealias Fixtures = ManualFixtures

    /// A started camera on the wide lens, which can take a bracket, with an exposure reported.
    static func makeModel(lenses: [Lens] = [Fixtures.wide]) async -> CameraModel {
        let model = CameraModel(driveOptions: .test, timingOptions: .test, backend: ScriptedManualBackend(lenses: lenses), saver: CameraModelTests.saver(), sleep: { _ in })
        await model.send(.start)
        await model.manual.record(Fixtures.reading)
        return model
    }

    /// The keys of the three choices.
    static let keys = [NopeSettings.Key.timerDelay, NopeSettings.Key.burstSpeed, NopeSettings.Key.startsOnTimer]

    /// Whether a store holds none of the three choices.
    static func holdsNone(_ defaults: UserDefaults) -> Bool {
        keys.allSatisfy { defaults.object(forKey: $0) == nil }
    }

    /// A snapshot of these values.
    static func snapshot(_ values: [String: Any]) throws -> NopeSettingsSnapshot {
        NopeSettingsSnapshot(values: try PropertyListSerialization.data(fromPropertyList: values, format: .binary, options: 0))
    }

    /// Presets on a store that holds one preset, already written, as an earlier version left it.
    static func presets(holding preset: SettingsPreset, in scratch: ScratchDefaults) throws -> (SettingsPresets, NopeSettings) {
        scratch.defaults.set(
            try JSONEncoder().encode(SettingsPresets.Library(presets: [preset])), forKey: SettingsPresets.storageKey)
        let settings = NopeSettings(defaults: scratch.defaults)
        return (SettingsPresets(settings: settings), settings)
    }

    // MARK: - Settings

    @Test func aNewInstallStartsFromTheDefaultsAndWritesNothing() {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        #expect(settings.timerDelay == .threeSeconds)
        #expect(settings.burstSpeed == .fast)
        #expect(!settings.startsOnTimer)
        #expect(settings.rememberedDrive == RememberedDrive())
        #expect(Self.holdsNone(scratch.defaults), "reading writes nothing")
    }

    @Test func anUpdateFrom100StartsFromTheDefaults() {
        // A store 1.0.0 wrote: its marker, settings of its own, and the burst count it stored.
        let old = ScratchDefaults()
        old.defaults.set(true, forKey: NopeSettings.Key.isNightModeOn)
        old.defaults.set("ten", forKey: NopeSettings.Key.removedBurstLimit)
        let shared = ScratchDefaults()
        shared.defaults.set(true, forKey: SharedSettingsStore.migrationKey)
        SharedSettingsStore.prepareAppStore(from: old.defaults, domainName: old.name, to: shared.defaults)

        let settings = NopeSettings(defaults: shared.defaults)
        #expect(settings.rememberedDrive == RememberedDrive(timerDelay: .threeSeconds, burstSpeed: .fast, startsOnTimer: false))
        #expect(Self.holdsNone(shared.defaults), "nothing is written for them at launch")
    }

    @Test func eachChoiceIsStoredAndKeptAcrossARelaunch() {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        let chosen = RememberedDrive(timerDelay: .tenSeconds, burstSpeed: .slow, startsOnTimer: true)
        settings.storeRememberedDrive(chosen, changedFrom: RememberedDrive())
        #expect(settings.rememberedDrive == chosen)
        #expect(scratch.defaults.integer(forKey: NopeSettings.Key.timerDelay) == 10)
        #expect(scratch.defaults.string(forKey: NopeSettings.Key.burstSpeed) == "slow")
        #expect(scratch.defaults.bool(forKey: NopeSettings.Key.startsOnTimer))
        // A relaunch: new settings on the same store.
        #expect(NopeSettings(defaults: scratch.defaults).rememberedDrive == chosen)

        // Back to the defaults: stored as such, since a choice was made.
        settings.storeRememberedDrive(RememberedDrive(), changedFrom: chosen)
        #expect(NopeSettings(defaults: scratch.defaults).rememberedDrive == RememberedDrive())
        #expect(scratch.defaults.integer(forKey: NopeSettings.Key.timerDelay) == 3)
    }

    @Test func onlyWhatChangedOnTheCameraIsStored() {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        // A preset applied without the camera stored 10 seconds; the camera still has 3.
        settings.storeRememberedDrive(RememberedDrive(timerDelay: .tenSeconds))
        // The camera's speed changes; its delay didn't, so the stored delay stays.
        settings.storeRememberedDrive(
            RememberedDrive(timerDelay: .threeSeconds, burstSpeed: .slow),
            changedFrom: RememberedDrive(timerDelay: .threeSeconds, burstSpeed: .fast))
        #expect(settings.timerDelay == .tenSeconds)
        #expect(settings.burstSpeed == .slow)
        // The same for the speed and Timer: an unchanged value on the camera keeps the stored one.
        settings.storeRememberedDrive(
            RememberedDrive(timerDelay: .tenSeconds, burstSpeed: .fast, startsOnTimer: false),
            changedFrom: RememberedDrive(timerDelay: .threeSeconds, burstSpeed: .fast, startsOnTimer: false))
        #expect(settings.rememberedDrive == RememberedDrive(timerDelay: .tenSeconds, burstSpeed: .slow))
        settings.storeRememberedDrive(RememberedDrive(startsOnTimer: true))
        settings.storeRememberedDrive(
            RememberedDrive(timerDelay: .tenSeconds, burstSpeed: .slow, startsOnTimer: false),
            changedFrom: RememberedDrive(timerDelay: .tenSeconds, burstSpeed: .slow, startsOnTimer: false))
        #expect(settings.startsOnTimer, "Timer wasn't changed on the camera")
    }

    @Test func aValueAtItsDefaultIsNeverWritten() {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        settings.storeRememberedDrive(RememberedDrive(), changedFrom: RememberedDrive(timerDelay: .tenSeconds, burstSpeed: .slow, startsOnTimer: true))
        #expect(Self.holdsNone(scratch.defaults))
    }

    @Test func unknownStoredValuesReadAsTheDefaults() {
        // A later version's delay or speed.
        let scratch = ScratchDefaults()
        scratch.defaults.set(5, forKey: NopeSettings.Key.timerDelay)
        scratch.defaults.set("medium", forKey: NopeSettings.Key.burstSpeed)
        let settings = NopeSettings(defaults: scratch.defaults)
        #expect(settings.timerDelay == .threeSeconds)
        #expect(settings.burstSpeed == .fast)
    }

    @Test func storedNamesNeverChange() {
        #expect(BurstSpeed.fast.rawValue == "fast")
        #expect(BurstSpeed.slow.rawValue == "slow")
        #expect(SelfTimerDelay(rawValue: 10) == .tenSeconds)
        #expect(NopeSettings.Key.timerDelay == "NopeSettings.timerDelay")
        #expect(NopeSettings.Key.burstSpeed == "NopeSettings.burstSpeed")
        #expect(NopeSettings.Key.startsOnTimer == "NopeSettings.startsOnTimer")
        #expect(Self.keys.allSatisfy(SharedSettingsStore.isSettingsKey), "shared and in the snapshot")
        #expect(Self.keys.allSatisfy { !NopeSettings.Key.presetExcludedKeys.contains($0) }, "in presets")
    }

    @Test func reloadReadsAnotherWritersChoices() {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        NopeSettings(defaults: scratch.defaults).storeRememberedDrive(
            RememberedDrive(timerDelay: .tenSeconds, burstSpeed: .slow, startsOnTimer: true))
        #expect(settings.reload())
        #expect(settings.rememberedDrive == RememberedDrive(timerDelay: .tenSeconds, burstSpeed: .slow, startsOnTimer: true))
    }

    @Test func whetherASnapshotHoldsADelay() throws {
        #expect(NopeSettings.holdsTimerDelay(try Self.snapshot([NopeSettings.Key.timerDelay: 10])))
        #expect(!NopeSettings.holdsTimerDelay(try Self.snapshot([NopeSettings.Key.isNightModeOn: true])))
        #expect(!NopeSettings.holdsTimerDelay(NopeSettingsSnapshot(values: Data("not a property list".utf8))))
    }

    // MARK: - The camera

    @Test func theDelayIsSetByItsIntentAndMovesTimerWithIt() async {
        let model = await Self.makeModel()
        #expect(model.drive.timerDelay == .threeSeconds)
        // In Single the mode stays.
        await model.send(.drive(.setTimerDelay(.tenSeconds)))
        #expect(model.drive.timerDelay == .tenSeconds)
        #expect(model.drive.mode == .single)
        #expect(!model.isOnTimer)
        // A mode word chooses Timer with it; in Timer, a new delay moves the mode.
        await model.send(.drive(.setMode(.timer(model.drive.timerDelay))))
        #expect(model.isOnTimer)
        await model.send(.drive(.setTimerDelay(.threeSeconds)))
        #expect(model.drive.mode == .timer(.threeSeconds))
        #expect(model.rememberedDrive == RememberedDrive(timerDelay: .threeSeconds, burstSpeed: .fast, startsOnTimer: true, interval: .standard))
    }

    @Test func aTimerModeChosenElsewhereGivesItsDelay() async {
        // A preset or another interface sends the mode with its delay.
        let model = await Self.makeModel()
        await model.send(.drive(.setMode(.timer(.tenSeconds))))
        #expect(model.drive.timerDelay == .tenSeconds)
        await model.send(.drive(.setMode(.burst)))
        #expect(model.drive.timerDelay == .tenSeconds, "kept for the next Timer")
        #expect(!model.rememberedDrive.startsOnTimer)
    }

    @Test func theDelayIsKeptWhileACountdownRuns() async {
        let ticker = Ticker()
        let model = CameraModel(
            driveOptions: .test, timingOptions: .test, backend: ScriptedBackend(capabilities: CameraModelTests.oneLens), saver: CameraModelTests.saver(),
            sleep: { _ in await ticker.sleep() })
        await model.send(.start)
        await model.send(.drive(.setMode(.timer(.threeSeconds))))
        await model.send(.capture)
        #expect(model.drive.countdown.isRunning)
        await model.send(.drive(.setTimerDelay(.tenSeconds)))
        #expect(model.drive.timerDelay == .threeSeconds)
        #expect(model.drive.mode == .timer(.threeSeconds))
        model.drive.setTimerDelay(.tenSeconds)
        #expect(model.drive.timerDelay == .threeSeconds, "the drive model refuses it too")
        await model.send(.drive(.cancelTimer))
    }

    @Test func aBracketsStartDelayIsTheBracketsOwn() async {
        let model = await Self.makeModel()
        await model.send(.manual(.setBracket(.standard)))
        await model.send(.drive(.setMode(.timer(.tenSeconds))))
        #expect(model.bracketStartDelay == .tenSeconds)
        #expect(model.drive.timerDelay == .threeSeconds, "the self-timer's delay stays")
        #expect(!model.isOnTimer, "Bracket is the chosen mode")
        // A new self-timer delay leaves the bracket's start delay.
        await model.send(.drive(.setTimerDelay(.tenSeconds)))
        await model.send(.drive(.setTimerDelay(.threeSeconds)))
        #expect(model.drive.mode == .timer(.tenSeconds))
        #expect(model.drive.timerDelay == .threeSeconds)
    }

    @Test func theSpeedSentByTheSheetIsStoredAndKeptOnALensWithoutSlow() async throws {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        let model = await Self.makeModel()
        let before = model.rememberedDrive
        await model.send(.drive(.setBurstSpeed(.slow)))
        // The app stores each change.
        settings.storeRememberedDrive(model.rememberedDrive, changedFrom: before)
        #expect(settings.burstSpeed == .slow)

        // A lens where Fast measured under the threshold offers Fast only: its bursts use Fast,
        // and Slow stays chosen and stored.
        model.drive.recordFastRate(1, on: try #require(model.selectedLensID))
        #expect(model.burstSpeeds == [.fast])
        #expect(model.burstSpeed == .fast)
        #expect(model.rememberedDrive.burstSpeed == .slow)
        settings.storeRememberedDrive(model.rememberedDrive, changedFrom: model.rememberedDrive)
        #expect(NopeSettings(defaults: scratch.defaults).burstSpeed == .slow)
    }

    @Test func siriAndShortcutsChangeNothingThatIsKept() async {
        let model = await Self.makeModel()
        await model.send(.drive(.setBurstSpeed(.slow)))
        await model.send(.drive(.setTimerDelay(.tenSeconds)))
        let kept = model.rememberedDrive
        // A timed request with its own seconds, then a counted burst (always Fast).
        await model.send(.drive(.startTimer(seconds: 5)))
        #expect(model.rememberedDrive == kept)
        await model.send(.drive(.cancelTimer))
        await model.takeBurst(frames: 2)
        #expect(model.drive.lastBurst?.start == .counted)
        #expect(model.rememberedDrive == kept)
    }

    // MARK: - Restoring at launch

    @Test func aNewInstallOpensOnSingleAtThreeSecondsAndFast() async {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        let model = await Self.makeModel()
        let actions = model.actionCount
        await model.restoreDrive(from: settings)
        #expect(model.drive.mode == .single)
        #expect(model.rememberedDrive == RememberedDrive(interval: .standard))
        #expect(model.actionCount == actions, "restoring isn't the person's action")
        #expect(Self.holdsNone(scratch.defaults))
    }

    @Test func aRelaunchAfterTenSecondsSlowAndTimerOpensOnTimer() async {
        let scratch = ScratchDefaults()
        let first = await Self.makeModel()
        let settings = NopeSettings(defaults: scratch.defaults)
        let start = first.rememberedDrive
        await first.send(.drive(.setBurstSpeed(.slow)))
        await first.send(.drive(.setTimerDelay(.tenSeconds)))
        await first.send(.drive(.setMode(.timer(first.drive.timerDelay))))
        settings.storeRememberedDrive(first.rememberedDrive, changedFrom: start)

        // The next launch: a new camera and new settings on the same store.
        let next = await Self.makeModel()
        await next.restoreDrive(from: NopeSettings(defaults: scratch.defaults))
        #expect(next.drive.mode == .timer(.tenSeconds))
        #expect(next.currentShootingMode == .timer)
        #expect(next.burstSpeed == .slow)
        #expect(next.rememberedDrive == RememberedDrive(timerDelay: .tenSeconds, burstSpeed: .slow, startsOnTimer: true, interval: .standard))
    }

    @Test func aRelaunchAfterBurstOpensOnSingleWithTheSpeedKept() async {
        let scratch = ScratchDefaults()
        let first = await Self.makeModel()
        let settings = NopeSettings(defaults: scratch.defaults)
        await first.send(.drive(.setMode(.timer(.tenSeconds))))
        settings.storeRememberedDrive(first.rememberedDrive)
        #expect(settings.startsOnTimer)
        let onTimer = first.rememberedDrive
        await first.send(.drive(.setBurstSpeed(.slow)))
        await first.send(.drive(.setMode(.burst)))
        settings.storeRememberedDrive(first.rememberedDrive, changedFrom: onTimer)
        #expect(!settings.startsOnTimer)

        let next = await Self.makeModel()
        await next.restoreDrive(from: NopeSettings(defaults: scratch.defaults))
        #expect(next.drive.mode == .single, "Burst as a mode is not remembered")
        #expect(next.drive.burstSpeed == .slow)
        #expect(next.drive.timerDelay == .tenSeconds)
    }

    @Test func timerIsNotOpenedWhereThePersonHidIt() async {
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        settings.storeRememberedDrive(RememberedDrive(timerDelay: .tenSeconds, startsOnTimer: true))
        settings.setShootingMode(.timer, isShown: false)
        let model = await Self.makeModel()
        await model.restoreDrive(from: settings)
        #expect(model.drive.mode == .single)
        #expect(model.drive.timerDelay == .tenSeconds)
    }

    @Test func aTimerHiddenSinceIsForgottenAtLaunch() {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        // Not left on Timer: nothing to forget, and nothing is written.
        settings.setShootingMode(.timer, isShown: false)
        settings.forgetTimerStartIfHidden()
        #expect(scratch.defaults.object(forKey: NopeSettings.Key.startsOnTimer) == nil)
        // Left on Timer with Timer shown: kept.
        settings.setShootingMode(.timer, isShown: true)
        settings.storeRememberedDrive(RememberedDrive(startsOnTimer: true))
        settings.forgetTimerStartIfHidden()
        #expect(settings.startsOnTimer)
        // Left on Timer, then hidden: forgotten, so showing Timer again doesn't reopen it.
        settings.setShootingMode(.timer, isShown: false)
        settings.forgetTimerStartIfHidden()
        #expect(!settings.startsOnTimer)
        #expect(scratch.defaults.object(forKey: NopeSettings.Key.startsOnTimer) == nil)
        settings.setShootingMode(.timer, isShown: true)
        #expect(!NopeSettings(defaults: scratch.defaults).startsOnTimer)
    }

    @Test func timerIsOpenedOnlyFromSingle() async {
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        settings.storeRememberedDrive(RememberedDrive(timerDelay: .tenSeconds, startsOnTimer: true))
        // Restored again while another mode was chosen since (the camera screen shown again).
        let model = await Self.makeModel()
        await model.send(.drive(.setMode(.burst)))
        await model.restoreDrive(from: settings)
        #expect(model.drive.mode == .burst)
        // Or while a bracket is on in Single.
        let bracketed = await Self.makeModel()
        await bracketed.send(.manual(.setBracket(.standard)))
        await bracketed.restoreDrive(from: settings)
        #expect(bracketed.isBracketOn)
        #expect(bracketed.drive.mode == .single)
    }

    @Test func theLockScreenCameraReadsTheSameChoices() async throws {
        let app = ScratchDefaults()
        let settings = NopeSettings(defaults: app.defaults)
        settings.storeRememberedDrive(RememberedDrive(timerDelay: .tenSeconds, burstSpeed: .slow, startsOnTimer: true))
        // The copy as the app hands it over and the Lock Screen camera reads it.
        let encoded = try JSONEncoder().encode(LockScreenSettingsCopy(settings.makeSnapshot()))
        let copy = try JSONDecoder().decode(LockScreenSettingsCopy.self, from: encoded)

        let lockScreen = ScratchDefaults()
        let locked = NopeSettings(defaults: lockScreen.defaults)
        #expect(locked.applyLockScreenCopy(copy.snapshot))
        #expect(locked.rememberedDrive == settings.rememberedDrive)
        let model = await Self.makeModel()
        await model.restoreDrive(from: locked)
        #expect(model.drive.mode == .timer(.tenSeconds))
        #expect(model.burstSpeed == .slow)
    }

    // MARK: - Presets

    @Test func aPresetStoresAndAppliesTheDelayTheSpeedAndTimer() async throws {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        let presets = SettingsPresets(settings: settings)
        let model = await Self.makeModel()
        await model.send(.drive(.setBurstSpeed(.slow)))
        await model.send(.drive(.setTimerDelay(.tenSeconds)))
        await model.send(.drive(.setMode(.timer(.tenSeconds))))
        // Saved before the app stored the camera's choices: saving stores them.
        let preset = try presets.saveCurrent(named: "Tripod", camera: model)
        let values = try #require(PropertyListSerialization.propertyList(from: preset.settings.values, format: nil) as? [String: Any])
        #expect(values[NopeSettings.Key.timerDelay] as? Int == 10)
        #expect(values[NopeSettings.Key.burstSpeed] as? String == "slow")
        #expect(values[NopeSettings.Key.startsOnTimer] as? Bool == true)

        await model.send(.drive(.setMode(.single)))
        await model.send(.drive(.setTimerDelay(.threeSeconds)))
        await model.send(.drive(.setBurstSpeed(.fast)))
        settings.storeRememberedDrive(model.rememberedDrive)

        #expect(await presets.apply(.saved(preset.id), camera: model, location: nil).isApplied)
        #expect(model.drive.mode == .timer(.tenSeconds))
        #expect(model.burstSpeed == .slow)
        #expect(settings.rememberedDrive == RememberedDrive(timerDelay: .tenSeconds, burstSpeed: .slow, startsOnTimer: true))
        // Undo puts the camera's choices back, and stores them.
        #expect(await presets.undo(camera: model, location: nil))
        #expect(model.rememberedDrive == RememberedDrive(interval: .standard))
        #expect(settings.rememberedDrive == RememberedDrive())
    }

    @Test func aPresetSavedOnBurstAppliesItsSpeed() async throws {
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        let presets = SettingsPresets(settings: settings)
        let model = await Self.makeModel()
        await model.send(.drive(.setBurstSpeed(.slow)))
        await model.send(.drive(.setMode(.burst)))
        let preset = try presets.saveCurrent(named: "Sports", camera: model)
        await model.send(.drive(.setBurstSpeed(.fast)))
        await model.send(.drive(.setMode(.single)))

        #expect(await presets.apply(.saved(preset.id), camera: model, location: nil, keepsPrivacySettings: true).isApplied)
        #expect(model.drive.mode == .burst)
        #expect(model.drive.burstSpeed == .slow)
        #expect(settings.burstSpeed == .slow)
        #expect(!settings.startsOnTimer)
    }

    @Test func anOlderPresetOnTimerGivesItsDelay() async throws {
        // A preset saved before 1.1.0: its drive mode holds the delay, its settings hold none.
        var setup = CameraSetup.factory
        setup.drive = CameraSetup.driveName(.timer(.tenSeconds))
        let old = SettingsPreset(name: "Group", settings: try Self.snapshot([NopeSettings.Key.isNightModeOn: true]), camera: setup)
        let (presets, settings) = try Self.presets(holding: old, in: ScratchDefaults())
        let model = await Self.makeModel()

        #expect(await presets.apply(.saved(old.id), camera: model, location: nil).isApplied)
        #expect(model.drive.mode == .timer(.tenSeconds))
        #expect(model.drive.timerDelay == .tenSeconds)
        #expect(settings.rememberedDrive == RememberedDrive(timerDelay: .tenSeconds, burstSpeed: .fast, startsOnTimer: true))
    }

    @Test func anOlderPresetOnSingleLeavesTheDefaults() async throws {
        let old = SettingsPreset(name: "Plain", settings: try Self.snapshot([NopeSettings.Key.isNightModeOn: true]), camera: .factory)
        let (presets, settings) = try Self.presets(holding: old, in: ScratchDefaults())
        let model = await Self.makeModel()
        await model.send(.drive(.setTimerDelay(.tenSeconds)))
        await model.send(.drive(.setBurstSpeed(.slow)))
        settings.storeRememberedDrive(model.rememberedDrive)

        #expect(await presets.apply(.saved(old.id), camera: model, location: nil).isApplied)
        #expect(model.rememberedDrive == RememberedDrive(interval: .standard))
        #expect(settings.rememberedDrive == RememberedDrive())
    }

    @Test func anOlderPresetWithABracketsStartDelayLeavesTheDefaultDelay() async throws {
        var setup = CameraSetup.factory
        setup.drive = CameraSetup.driveName(.timer(.tenSeconds))
        setup.bracket = CameraSetup.BracketValue(BracketSettings.standard)
        let old = SettingsPreset(name: "Steps", settings: try Self.snapshot([NopeSettings.Key.isNightModeOn: true]), camera: setup)
        let (presets, settings) = try Self.presets(holding: old, in: ScratchDefaults())
        let model = await Self.makeModel()

        #expect(await presets.apply(.saved(old.id), camera: model, location: nil).isApplied)
        #expect(model.isBracketOn)
        #expect(model.bracketStartDelay == .tenSeconds)
        #expect(model.drive.timerDelay == .threeSeconds, "the bracket's start delay is its own")
        #expect(settings.rememberedDrive == RememberedDrive())
    }

    @Test func choicesStoredWhileAPresetIsAppliedDontChangeIt() async throws {
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        let presets = SettingsPresets(settings: settings)
        let model = await Self.makeModel()
        await model.send(.manual(.setBracket(.standard)))
        await model.send(.drive(.setMode(.timer(.tenSeconds))))
        let preset = try presets.saveCurrent(named: "Bracket", camera: model)
        await model.send(.manual(.setBracket(nil)))
        await model.send(.drive(.setMode(.single)))
        // As the app does, the camera's choices are stored as they change, including the
        // bracket's start delay while the mode is set before the bracket.
        let glue = StoreAsTheAppDoes(model: model, settings: settings)
        glue.watch()

        #expect(await presets.apply(.saved(preset.id), camera: model, location: nil).isApplied)
        #expect(glue.stores == 1)
        #expect(model.drive.timerDelay == .threeSeconds)
        #expect(settings.timerDelay == .threeSeconds)
    }

    @Test func aPresetWithABracketsStartDelayKeepsItsOwnSelfTimerDelay() async throws {
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        let presets = SettingsPresets(settings: settings)
        let model = await Self.makeModel()
        await model.send(.manual(.setBracket(.standard)))
        await model.send(.drive(.setMode(.timer(.tenSeconds))))
        let preset = try presets.saveCurrent(named: "Bracket", camera: model)
        #expect(preset.camera.drive == "timer10")
        await model.send(.manual(.setBracket(nil)))
        await model.send(.drive(.setMode(.single)))

        #expect(await presets.apply(.saved(preset.id), camera: model, location: nil).isApplied)
        #expect(model.isBracketOn)
        #expect(model.bracketStartDelay == .tenSeconds)
        #expect(model.drive.timerDelay == .threeSeconds, "the preset's own self-timer delay, not the bracket's")
        #expect(!settings.startsOnTimer)
    }

    @Test func factoryDefaultsGivesThreeSecondsFastAndSingle() async throws {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        let presets = SettingsPresets(settings: settings)
        let model = await Self.makeModel()
        await model.send(.drive(.setBurstSpeed(.slow)))
        await model.send(.drive(.setMode(.timer(.tenSeconds))))
        settings.storeRememberedDrive(model.rememberedDrive)

        #expect(await presets.apply(.factoryDefaults, camera: model, location: nil).isApplied)
        #expect(model.drive.mode == .single)
        #expect(model.rememberedDrive == RememberedDrive(interval: .standard))
        #expect(settings.rememberedDrive == RememberedDrive())
        #expect(Self.holdsNone(scratch.defaults), "as on a fresh install")
    }

    @Test func aPresetAppliedBeforeTheCameraIsReadySetsTheChoicesItCan() async throws {
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        let presets = SettingsPresets(settings: settings)
        settings.storeRememberedDrive(RememberedDrive(timerDelay: .tenSeconds, burstSpeed: .slow))
        let preset = try presets.saveCurrent(named: "Later", camera: nil)
        settings.storeRememberedDrive(RememberedDrive())
        // Not started: no capabilities, so the lens and mode don't change.
        let model = CameraModel(driveOptions: .test, timingOptions: .test, backend: ScriptedManualBackend(lenses: [Fixtures.wide]), saver: nil, sleep: { _ in })

        let result = await presets.apply(.saved(preset.id), camera: model, location: nil)
        #expect(result.notices == [.cameraNotReady])
        #expect(model.drive.timerDelay == .tenSeconds)
        #expect(model.drive.burstSpeed == .slow)
        #expect(settings.rememberedDrive == RememberedDrive(timerDelay: .tenSeconds, burstSpeed: .slow))
    }
}

/// Stores what the app's `onChange` would store at the camera's first change of its Timer and
/// Burst choices during a preset's camera setup: the delay of the Timer mode set before the
/// bracket (a bracket's start delay). Stored at once, so the test doesn't depend on when the
/// app's view update runs.
@MainActor
private final class StoreAsTheAppDoes {
    let model: CameraModel
    let settings: NopeSettings
    private(set) var stores = 0

    init(model: CameraModel, settings: NopeSettings) {
        self.model = model
        self.settings = settings
    }

    func watch() {
        let old = model.rememberedDrive
        withObservationTracking { _ = model.rememberedDrive } onChange: { [self] in
            MainActor.assumeIsolated {
                stores += 1
                var passing = old
                passing.timerDelay = .tenSeconds
                settings.storeRememberedDrive(passing, changedFrom: old)
            }
        }
    }
}
