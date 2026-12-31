import Foundation
import Testing

@testable import NopeCore

/// Shutter Sound (issue #128; docs/plans/1.1.0.md, 3.3; docs/design/release-1.1.md, section 2;
/// issue #233, docs/design/release-1.1-final.md, 5B, as changed by decision 143): the setting's
/// default, on, storage, the Lock Screen camera's snapshot, presets and Factory
/// Defaults, the device's capability and the state an interface shows, and the capture request.
@MainActor
struct ShutterSoundTests {
    // MARK: - The setting

    @Test func aFreshInstallHasItOn() {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        #expect(settings.shutterSound)
        #expect(scratch.defaults.object(forKey: NopeSettings.Key.shutterSound) == nil, "reading writes nothing")
    }

    @Test func theSettingsOf100LoadWithItOn() {
        // 1.0.0 stored its settings without this key: people who update get the default, on, as
        // iOS played the sound in 1.0.0 (decision 143).
        let scratch = ScratchDefaults()
        let old = NopeSettings(defaults: scratch.defaults)
        old.setFollowsFaces(true)
        old.setPinch(.off)
        old.setNightMode(true)
        #expect(scratch.defaults.object(forKey: NopeSettings.Key.shutterSound) == nil)
        let updated = NopeSettings(defaults: scratch.defaults)
        #expect(updated.shutterSound)
        #expect(updated.followsFaces && updated.isNightModeOn)
        #expect(scratch.defaults.object(forKey: NopeSettings.Key.shutterSound) == nil, "reading writes nothing")
    }

    @Test(arguments: [false, true])
    func aStoredChoiceIsKept(stored: Bool) {
        // Off stored (turned off in a 1.1.0 test build) stays off; on stored stays on.
        let scratch = ScratchDefaults()
        scratch.defaults.set(stored, forKey: NopeSettings.Key.shutterSound)
        #expect(NopeSettings(defaults: scratch.defaults).shutterSound == stored)
        #expect(scratch.defaults.object(forKey: NopeSettings.Key.shutterSound) as? Bool == stored)
    }

    @Test func itIsStoredAndLoaded() {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        settings.setShutterSound(true)
        #expect(settings.shutterSound)
        #expect(scratch.defaults.bool(forKey: "NopeSettings.shutterSound"))
        #expect(NopeSettings(defaults: scratch.defaults).shutterSound)
        settings.setShutterSound(false)
        #expect(!NopeSettings(defaults: scratch.defaults).shutterSound)
    }

    @Test func aLaunchArgumentStringIsRead() {
        // `-NopeSettings.shutterSound YES` and `NO` arrive as strings.
        let scratch = ScratchDefaults()
        scratch.defaults.set("YES", forKey: NopeSettings.Key.shutterSound)
        #expect(NopeSettings(defaults: scratch.defaults).shutterSound)
        scratch.defaults.set("NO", forKey: NopeSettings.Key.shutterSound)
        #expect(!NopeSettings(defaults: scratch.defaults).shutterSound)
    }

    @Test func aChangeFromAnotherProcessIsReloaded() {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        NopeSettings(defaults: scratch.defaults).setShutterSound(false)
        #expect(settings.reload())
        #expect(!settings.shutterSound)
        #expect(!settings.reload(), "nothing changed the second time")
    }

    @Test func theKeyIsASharedSettingsKey() {
        #expect(SharedSettingsStore.isSettingsKey(NopeSettings.Key.shutterSound))
        #expect(NopeSettings.Key.presetExcludedKeys.contains(NopeSettings.Key.shutterSound))
        #expect(NopeSettings.Key.presetExcludedKeys.isSuperset(of: NopeSettings.Key.assistantKeys))
        // Shutter Sound, When Sharing, Neutral File Names, Shooting Modes, Last Photo Opens,
        // Calibration, Overlay Opacity, the hidden manual controls and the tools kept in clean view
        // (issues #128, #132, #133, #172, #263, #391, #446, #441 and #447).
        #expect(NopeSettings.Key.presetExcludedKeys.count == NopeSettings.Key.assistantKeys.count + 9)
    }

    // MARK: - The Lock Screen camera's snapshot

    @Test func theSnapshotCarriesIt() throws {
        for isOn in [true, false] {
            let app = NopeSettings(defaults: ScratchDefaults().defaults)
            app.setShutterSound(isOn)
            let lockScreen = NopeSettings(defaults: ScratchDefaults().defaults)
            lockScreen.setShutterSound(!isOn)
            #expect(lockScreen.apply(try app.makeSnapshot()))
            #expect(lockScreen.shutterSound == isOn)
        }
    }

    @Test func withoutASnapshotTheLockScreenCameraUsesOn() throws {
        // The Lock Screen camera starts from its own empty store, and a snapshot without the key
        // (from 1.0.0) gives the default too.
        #expect(NopeSettings(defaults: ScratchDefaults().defaults).shutterSound)
        let lockScreen = NopeSettings(defaults: ScratchDefaults().defaults)
        lockScreen.setShutterSound(false)
        #expect(lockScreen.apply(SettingsPreset.factorySettings))
        #expect(lockScreen.shutterSound)
    }

    @Test func theLockScreenCameraReadsTheSharedStoreAsTheAppDoes() throws {
        // The Lock Screen camera opens before the app has: the shared store holds no choice, and
        // both read on. With off stored, both read off.
        let shared = ScratchDefaults()
        #expect(NopeSettings(defaults: shared.defaults).shutterSound)
        let app = NopeSettings(defaults: shared.defaults)
        app.setShutterSound(false)
        let lockScreen = NopeSettings(defaults: ScratchDefaults().defaults)
        #expect(lockScreen.applyLockScreenCopy(try app.makeSnapshot()))
        #expect(!lockScreen.shutterSound)
        #expect(!NopeSettings(defaults: shared.defaults).shutterSound)
    }

    @Test func theSnapshotStaysWithinTheAppContextLimit() throws {
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        for change in SettingsPresetsTests.settingChanges.values { change(settings) }
        settings.setShutterSound(true)
        // What the app sends, in the form it checks before sending (`LockScreenCopyStatus`).
        #expect(try LockScreenSettingsCopy(settings.makeLockScreenSnapshot()).encodedSize() <= NopeSettingsSnapshot.appContextLimit)
    }

    // MARK: - Presets and Factory Defaults

    @Test func aPresetDoesntStoreIt() throws {
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        settings.setShutterSound(true)
        let values = try #require(
            PropertyListSerialization.propertyList(from: settings.makePresetSnapshot().values, format: nil) as? [String: Any])
        #expect(values[NopeSettings.Key.shutterSound] == nil)
        let all = try #require(
            PropertyListSerialization.propertyList(from: settings.makeSnapshot().values, format: nil) as? [String: Any])
        #expect(all[NopeSettings.Key.shutterSound] != nil, "the Lock Screen camera's snapshot does")
    }

    @Test(arguments: [false, true])
    func applyingASavedPresetNeverChangesIt(keepsPrivacySettings: Bool) async throws {
        for (savedWith, current) in [(false, true), (true, false), (true, true), (false, false)] {
            let settings = NopeSettings(defaults: ScratchDefaults().defaults)
            let presets = SettingsPresets(settings: settings)
            settings.setShutterSound(savedWith)
            let preset = try presets.saveCurrent(named: "Quiet", camera: nil)
            settings.setShutterSound(current)
            settings.setFollowsFaces(true)

            let result = await presets.apply(.saved(preset.id), camera: nil, location: nil, keepsPrivacySettings: keepsPrivacySettings)

            #expect(result.isApplied)
            #expect(!settings.followsFaces, "the rest of the preset applies")
            #expect(settings.shutterSound == current)
        }
    }

    /// Stores presets in a store as the app writes them, and loads them as the app does.
    ///
    /// - Parameters:
    ///   - presets: The presets.
    ///   - settings: The settings whose store holds them.
    /// - Returns: The presets object, with them saved.
    static func storing(_ presets: [SettingsPreset], for settings: NopeSettings) throws -> SettingsPresets {
        settings.store.set(
            try JSONEncoder().encode(SettingsPresets.Library(presets: presets)), forKey: SettingsPresets.storageKey)
        return SettingsPresets(settings: settings)
    }

    /// A preset whose snapshot holds these values, with Focus on Faces on so applying it shows.
    ///
    /// - Parameter extra: Values added to the snapshot.
    /// - Returns: The preset.
    static func preset(with extra: [String: Any]) throws -> SettingsPreset {
        let source = NopeSettings(defaults: ScratchDefaults().defaults)
        source.setFollowsFaces(true)
        var values = try #require(
            PropertyListSerialization.propertyList(from: source.makeSnapshot().values, format: nil) as? [String: Any])
        for (key, value) in extra { values[key] = value }
        return SettingsPreset(
            name: "Preset",
            settings: NopeSettingsSnapshot(
                values: try PropertyListSerialization.data(fromPropertyList: values, format: .binary, options: 0)),
            camera: .factory)
    }

    @Test func aPresetSavedBy100KeepsIt() async throws {
        // A preset saved by 1.0.0: its snapshot has no Shutter Sound key, as that version never
        // stored one. Applying it keeps the current choice.
        for current in [true, false] {
            let preset = try Self.preset(with: [:])
            let values = try #require(
                PropertyListSerialization.propertyList(from: preset.settings.values, format: nil) as? [String: Any])
            #expect(values[NopeSettings.Key.shutterSound] == nil)
            let settings = NopeSettings(defaults: ScratchDefaults().defaults)
            settings.setShutterSound(current)
            let presets = try Self.storing([preset], for: settings)
            #expect(await presets.apply(.saved(preset.id), camera: nil, location: nil).isApplied)
            #expect(settings.followsFaces, "the preset applies")
            #expect(settings.shutterSound == current)
        }
    }

    @Test func aPresetThatHoldsTheKeyStillDoesntChangeIt() async throws {
        // This version never writes the key into a preset, but a preset that holds it (written
        // some other way) still doesn't change the sound.
        for (stored, current) in [(true, false), (false, true)] {
            let preset = try Self.preset(with: [NopeSettings.Key.shutterSound: stored])
            let settings = NopeSettings(defaults: ScratchDefaults().defaults)
            settings.setShutterSound(current)
            let presets = try Self.storing([preset], for: settings)
            #expect(await presets.apply(.saved(preset.id), camera: nil, location: nil).isApplied)
            #expect(settings.followsFaces, "the preset applies")
            #expect(settings.shutterSound == current)
        }
    }

    @Test(arguments: [false, true])
    func factoryDefaultsTurnsItOn(keepsPrivacySettings: Bool) async {
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        settings.setShutterSound(false)
        let presets = SettingsPresets(settings: settings)
        #expect(
            await presets.apply(.factoryDefaults, camera: nil, location: nil, keepsPrivacySettings: keepsPrivacySettings)
                .isApplied)
        #expect(settings.shutterSound)
        #expect(NopeSettings(store: settings.store, configuration: .test).shutterSound, "and it loads as on")
    }

    @Test func undoingFactoryDefaultsBringsItBack() async {
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        settings.setShutterSound(false)
        let presets = SettingsPresets(settings: settings)
        await presets.apply(.factoryDefaults, camera: nil, location: nil)
        #expect(settings.shutterSound)
        #expect(await presets.undo(camera: nil, location: nil))
        #expect(!settings.shutterSound)
    }

    @Test func undoingASavedPresetKeepsItAsItIsNow() async throws {
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        let presets = SettingsPresets(settings: settings)
        let preset = try presets.saveCurrent(named: "Quiet", camera: nil)
        settings.setFollowsFaces(true)
        await presets.apply(.saved(preset.id), camera: nil, location: nil)
        #expect(!settings.followsFaces)
        // Changed between the apply and the undo: the undo puts back only what the apply changed.
        settings.setShutterSound(false)
        #expect(await presets.undo(camera: nil, location: nil))
        #expect(settings.followsFaces)
        #expect(!settings.shutterSound)
    }

    @Test func restoringWithoutAValueKeepsThePresets() {
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        settings.setShutterSound(true)
        settings.restore(metadata: nil, assistant: nil, shutterSound: nil)
        #expect(settings.shutterSound)
        settings.restore(metadata: nil, assistant: nil, shutterSound: false)
        #expect(!settings.shutterSound)
    }

    // MARK: - The device and the state

    @Test func silenceIsAllowedUnlessTheDeviceSaysOtherwise() {
        #expect(DeviceCapabilities.none.allowsSilentCapture)
        #expect(DeviceCapabilities(lenses: []).allowsSilentCapture)
        #expect(!DeviceCapabilities(lenses: [], allowsSilentCapture: false).allowsSilentCapture)
        #expect(DeviceCapabilities(lenses: []) != DeviceCapabilities(lenses: [], allowsSilentCapture: false))
    }

    @Test(arguments: [(true, true, ShutterSoundState.on), (false, true, .off), (true, false, .alwaysOn), (false, false, .alwaysOn)])
    func theStateFollowsTheChoiceWhereSilenceIsAllowed(isOn: Bool, allowsSilentCapture: Bool, expected: ShutterSoundState) {
        let device = DeviceCapabilities(lenses: [], allowsSilentCapture: allowsSilentCapture)
        #expect(device.shutterSound(isOn: isOn) == expected)
        #expect(ShutterSoundState(isOn: isOn, allowsSilentCapture: allowsSilentCapture) == expected)
    }

    @Test func onlyOffAsksForSilence() {
        #expect(ShutterSoundState.allCases == [.off, .on, .alwaysOn])
        #expect(ShutterSoundState.allCases.filter(\.asksForSilence) == [.off])
    }

    // MARK: - The capture request

    @Test func aRequestAsksForSilenceUnlessToldOtherwise() {
        let lens = Lens(id: "wide", kind: .wide, bayerRAWFormat: "bgg4")
        #expect(CaptureRequest(lens: lens, preference: .bayerRAWWhereAvailable).silent)
        #expect(CaptureRequest(lens: lens, format: .processedFallback(.heif)).silent)
        #expect(!CaptureRequest(lens: lens, silent: false, preference: .bayerRAWWhereAvailable).silent)
        #expect(CaptureRequest(lens: lens, silent: false, preference: .bayerRAWWhereAvailable) != CaptureRequest(lens: lens, preference: .bayerRAWWhereAvailable))
    }

    @Test func theRequestFollowsTheState() {
        let lens = Lens(id: "wide", kind: .wide, bayerRAWFormat: "bgg4")
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        // The first-launch setting, on, asks for no silence.
        #expect(!CaptureRequest(lens: lens, silent: DeviceCapabilities(lenses: [lens]).shutterSound(isOn: settings.shutterSound).asksForSilence, preference: .bayerRAWWhereAvailable).silent)
        for isOn in [false, true] {
            settings.setShutterSound(isOn)
            let state = DeviceCapabilities(lenses: [lens]).shutterSound(isOn: settings.shutterSound)
            #expect(CaptureRequest(lens: lens, silent: state.asksForSilence, preference: .bayerRAWWhereAvailable).silent == !isOn)
        }
    }
}
