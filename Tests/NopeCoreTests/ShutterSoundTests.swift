import Foundation
import Testing

@testable import NopeCore

/// Shutter Sound (issue #128; docs/plans/1.1.0.md, 3.3; docs/design/release-1.1.md, section 2):
/// the setting's default, storage, the Lock Screen camera's snapshot, presets and Factory
/// Defaults, the device's capability and the state an interface shows, and the capture request.
@MainActor
struct ShutterSoundTests {
    // MARK: - The setting

    @Test func aFreshInstallHasItOff() {
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        #expect(!settings.shutterSound)
    }

    @Test func theSettingsOf100LoadWithItOff() {
        // 1.0.0 stored its settings without this key: people who update get the default, off
        // (decision 3).
        let scratch = ScratchDefaults()
        let old = NopeSettings(defaults: scratch.defaults)
        old.setFollowsFaces(true)
        old.setBurstLimit(.ten)
        old.setNightMode(true)
        #expect(scratch.defaults.object(forKey: NopeSettings.Key.shutterSound) == nil)
        let updated = NopeSettings(defaults: scratch.defaults)
        #expect(!updated.shutterSound)
        #expect(updated.followsFaces && updated.isNightModeOn)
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
        // `-NopeSettings.shutterSound YES` arrives as a string.
        let scratch = ScratchDefaults()
        scratch.defaults.set("YES", forKey: NopeSettings.Key.shutterSound)
        #expect(NopeSettings(defaults: scratch.defaults).shutterSound)
    }

    @Test func aChangeFromAnotherProcessIsReloaded() {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        NopeSettings(defaults: scratch.defaults).setShutterSound(true)
        #expect(settings.reload())
        #expect(settings.shutterSound)
        #expect(!settings.reload(), "nothing changed the second time")
    }

    @Test func theKeyIsASharedSettingsKey() {
        #expect(SharedSettingsStore.isSettingsKey(NopeSettings.Key.shutterSound))
        #expect(NopeSettings.Key.presetExcludedKeys.contains(NopeSettings.Key.shutterSound))
        #expect(NopeSettings.Key.presetExcludedKeys.isSuperset(of: NopeSettings.Key.assistantKeys))
        #expect(NopeSettings.Key.presetExcludedKeys.count == NopeSettings.Key.assistantKeys.count + 1)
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

    @Test func withoutASnapshotTheLockScreenCameraUsesOff() throws {
        // The Lock Screen camera starts from its own empty store, and a snapshot without the key
        // (from 1.0.0) gives the default too.
        #expect(!NopeSettings(defaults: ScratchDefaults().defaults).shutterSound)
        let lockScreen = NopeSettings(defaults: ScratchDefaults().defaults)
        lockScreen.setShutterSound(true)
        #expect(lockScreen.apply(SettingsPreset.factorySettings))
        #expect(!lockScreen.shutterSound)
    }

    @Test func theSnapshotStaysWithinTheAppContextLimit() throws {
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        for change in SettingsPresetsTests.settingChanges.values { change(settings) }
        settings.setShutterSound(true)
        #expect(try settings.makeSnapshot().encodedSize() <= NopeSettingsSnapshot.appContextLimit)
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

    @Test func aPresetFrom100KeepsIt() async throws {
        // A preset saved by 1.0.0 lists no Shutter Sound: applying it keeps the current choice.
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        let presets = SettingsPresets(settings: settings)
        let preset = try presets.saveCurrent(named: "Old", camera: nil)
        settings.setShutterSound(true)
        #expect(await presets.apply(.saved(preset.id), camera: nil, location: nil).isApplied)
        #expect(settings.shutterSound)
    }

    @Test(arguments: [false, true])
    func factoryDefaultsTurnsItOff(keepsPrivacySettings: Bool) async {
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        settings.setShutterSound(true)
        let presets = SettingsPresets(settings: settings)
        #expect(
            await presets.apply(.factoryDefaults, camera: nil, location: nil, keepsPrivacySettings: keepsPrivacySettings)
                .isApplied)
        #expect(!settings.shutterSound)
    }

    @Test func undoingFactoryDefaultsBringsItBack() async {
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        settings.setShutterSound(true)
        let presets = SettingsPresets(settings: settings)
        await presets.apply(.factoryDefaults, camera: nil, location: nil)
        #expect(!settings.shutterSound)
        #expect(await presets.undo(camera: nil, location: nil))
        #expect(settings.shutterSound)
    }

    @Test func undoingASavedPresetKeepsItAsItIsNow() async throws {
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        let presets = SettingsPresets(settings: settings)
        let preset = try presets.saveCurrent(named: "Quiet", camera: nil)
        settings.setFollowsFaces(true)
        await presets.apply(.saved(preset.id), camera: nil, location: nil)
        #expect(!settings.followsFaces)
        // Changed between the apply and the undo: the undo puts back only what the apply changed.
        settings.setShutterSound(true)
        #expect(await presets.undo(camera: nil, location: nil))
        #expect(settings.followsFaces)
        #expect(settings.shutterSound)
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
        #expect(CaptureRequest(lens: lens).silent)
        #expect(CaptureRequest(lens: lens, format: .processedFallback(.heif)).silent)
        #expect(!CaptureRequest(lens: lens, silent: false).silent)
        #expect(CaptureRequest(lens: lens, silent: false) != CaptureRequest(lens: lens))
    }

    @Test func theRequestFollowsTheState() {
        let lens = Lens(id: "wide", kind: .wide, bayerRAWFormat: "bgg4")
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        for isOn in [false, true] {
            settings.setShutterSound(isOn)
            let state = DeviceCapabilities(lenses: [lens]).shutterSound(isOn: settings.shutterSound)
            #expect(CaptureRequest(lens: lens, silent: state.asksForSilence).silent == !isOn)
        }
    }
}
