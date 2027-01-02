import Foundation
import Testing

@testable import NopeCore

/// When Sharing and Neutral File Names (issues #132 and #133; docs/plans/1.1.0.md, 3.9 and 3.10):
/// the defaults, storage, the Lock Screen camera's snapshot, presets and Factory Defaults.
@MainActor
struct ShareSettingsTests {
    // MARK: - When Sharing

    @Test func aFreshInstallSharesAsSaved() {
        #expect(NopeSettings(defaults: ScratchDefaults().defaults).whenSharing == .asSaved)
    }

    @Test func theSettingsOf100LoadWithAsSaved() {
        // 1.0.0 stored its settings without these keys: people who update get the defaults.
        let scratch = ScratchDefaults()
        let old = NopeSettings(defaults: scratch.defaults)
        old.setFollowsFaces(true)
        old.setSignsPhotos(true)
        #expect(scratch.defaults.object(forKey: NopeSettings.Key.whenSharing) == nil)
        #expect(scratch.defaults.object(forKey: NopeSettings.Key.neutralFileNames) == nil)
        let updated = NopeSettings(defaults: scratch.defaults)
        #expect(updated.whenSharing == .asSaved)
        #expect(!updated.neutralFileNames)
        #expect(updated.followsFaces && updated.signsPhotos)
    }

    @Test(arguments: WhenSharing.allCases)
    func eachChoiceIsStoredAndLoaded(choice: WhenSharing) {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        settings.setWhenSharing(choice)
        #expect(settings.whenSharing == choice)
        #expect(scratch.defaults.string(forKey: "NopeSettings.whenSharing") == choice.rawValue)
        #expect(NopeSettings(defaults: scratch.defaults).whenSharing == choice)
    }

    @Test func bothAreCarriedToTheCameraInTheSaveSettingsButNeverEncoded() throws {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        #expect(settings.save.whenSharing == .asSaved && !settings.save.neutralFileNames)
        settings.setWhenSharing(.askEachTime)
        settings.setNeutralFileNames(true)
        #expect(settings.save.whenSharing == .askEachTime && settings.save.neutralFileNames)
        let reloaded = NopeSettings(defaults: scratch.defaults)
        #expect(reloaded.save.whenSharing == .askEachTime && reloaded.save.neutralFileNames)
        let decoded = try JSONDecoder().decode(SaveSettings.self, from: try JSONEncoder().encode(settings.save))
        #expect(decoded.whenSharing == .asSaved && !decoded.neutralFileNames)
    }

    @Test func theStoredValuesNeverChange() {
        // The raw values are in people's settings and in the Lock Screen camera's snapshot.
        #expect(WhenSharing.allCases.map(\.rawValue) == ["asSaved", "withoutOptionalDetails", "askEachTime"])
    }

    @Test func anUnknownStoredValueIsAsSaved() {
        let scratch = ScratchDefaults()
        scratch.defaults.set("shareClean", forKey: NopeSettings.Key.whenSharing)
        #expect(NopeSettings(defaults: scratch.defaults).whenSharing == .asSaved)
    }

    @Test func aChangeFromAnotherProcessIsReloaded() {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        let other = NopeSettings(defaults: scratch.defaults)
        other.setWhenSharing(.askEachTime)
        other.setNeutralFileNames(true)
        #expect(settings.reload())
        #expect(settings.whenSharing == .askEachTime)
        #expect(settings.neutralFileNames)
        #expect(!settings.reload(), "nothing changed the second time")
    }

    // MARK: - Neutral File Names

    @Test func neutralFileNamesIsOffByDefaultAndStored() {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        #expect(!settings.neutralFileNames)
        settings.setNeutralFileNames(true)
        #expect(scratch.defaults.bool(forKey: "NopeSettings.neutralFileNames"))
        #expect(NopeSettings(defaults: scratch.defaults).neutralFileNames)
        settings.setNeutralFileNames(false)
        #expect(!NopeSettings(defaults: scratch.defaults).neutralFileNames)
    }

    @Test func removeAllOptionalDetailsLeavesNeutralFileNames() {
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        settings.setNeutralFileNames(true)
        settings.setRemovesAllOptionalDetails(false)
        settings.setRemovesAllOptionalDetails(true)
        #expect(settings.neutralFileNames)
    }

    // MARK: - The keys and the snapshot

    @Test func bothKeysAreSharedSettingsKeysThatNoPresetHolds() {
        for key in [NopeSettings.Key.whenSharing, NopeSettings.Key.neutralFileNames] {
            #expect(SharedSettingsStore.isSettingsKey(key))
            #expect(NopeSettings.Key.presetExcludedKeys.contains(key))
        }
    }

    @Test func theSnapshotCarriesBoth() throws {
        for choice in WhenSharing.allCases {
            let app = NopeSettings(defaults: ScratchDefaults().defaults)
            app.setWhenSharing(choice)
            app.setNeutralFileNames(choice != .asSaved)
            let lockScreen = NopeSettings(defaults: ScratchDefaults().defaults)
            #expect(lockScreen.apply(try app.makeSnapshot()))
            #expect(lockScreen.whenSharing == choice)
            #expect(lockScreen.neutralFileNames == (choice != .asSaved))
        }
    }

    @Test func withoutASnapshotTheLockScreenCameraUsesTheDefaults() {
        let lockScreen = NopeSettings(defaults: ScratchDefaults().defaults)
        lockScreen.setWhenSharing(.withoutOptionalDetails)
        lockScreen.setNeutralFileNames(true)
        #expect(lockScreen.apply(SettingsPreset.factorySettings))
        #expect(lockScreen.whenSharing == .asSaved)
        #expect(!lockScreen.neutralFileNames)
    }

    @Test func theSnapshotStaysWithinTheAppContextLimit() throws {
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        for change in SettingsPresetsTests.settingChanges.values { change(settings) }
        settings.setWhenSharing(.withoutOptionalDetails)
        settings.setNeutralFileNames(true)
        // What the app sends, in the form it checks before sending (`LockScreenCopyStatus`).
        #expect(try LockScreenSettingsCopy(settings.makeLockScreenSnapshot()).encodedSize() <= NopeSettingsSnapshot.appContextLimit)
    }

    // MARK: - Presets and Factory Defaults

    @Test func aPresetStoresNeither() throws {
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        settings.setWhenSharing(.askEachTime)
        settings.setNeutralFileNames(true)
        let values = try #require(
            PropertyListSerialization.propertyList(from: settings.makePresetSnapshot().values, format: nil) as? [String: Any])
        #expect(values[NopeSettings.Key.whenSharing] == nil)
        #expect(values[NopeSettings.Key.neutralFileNames] == nil)
    }

    @Test(arguments: [false, true])
    func applyingASavedPresetChangesNeither(keepsPrivacySettings: Bool) async throws {
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        let presets = SettingsPresets(settings: settings)
        let preset = try presets.saveCurrent(named: "Plain", camera: nil)
        settings.setWhenSharing(.withoutOptionalDetails)
        settings.setNeutralFileNames(true)
        settings.setFollowsFaces(true)

        let result = await presets.apply(.saved(preset.id), camera: nil, location: nil, keepsPrivacySettings: keepsPrivacySettings)

        #expect(result.isApplied)
        #expect(!settings.followsFaces, "the rest of the preset applies")
        #expect(settings.whenSharing == .withoutOptionalDetails)
        #expect(settings.neutralFileNames)
    }

    @Test func aPresetThatHoldsTheKeysStillChangesNeither() async throws {
        // A snapshot from another build that holds the keys: applying it puts them back.
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        let values: [String: Any] = [NopeSettings.Key.whenSharing: "askEachTime", NopeSettings.Key.neutralFileNames: true]
        let preset = SettingsPreset(
            name: "Odd",
            settings: NopeSettingsSnapshot(values: try PropertyListSerialization.data(fromPropertyList: values, format: .binary, options: 0)),
            camera: .factory)
        let presets = try ShutterSoundTests.storing([preset], for: settings)

        #expect(await presets.apply(.saved(preset.id), camera: nil, location: nil).isApplied)

        #expect(settings.whenSharing == .asSaved)
        #expect(!settings.neutralFileNames)
    }

    @Test func factoryDefaultsSetsAsSavedAndLeavesNeutralFileNames() async {
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        let presets = SettingsPresets(settings: settings)
        settings.setWhenSharing(.askEachTime)
        settings.setNeutralFileNames(true)

        #expect(await presets.apply(.factoryDefaults, camera: nil, location: nil).isApplied)

        #expect(settings.whenSharing == .asSaved)
        #expect(settings.neutralFileNames, "decision 40: Factory Defaults leaves it as it is")
    }

    @Test func factoryDefaultsThroughAnAssistantLeavesWhenSharing() async {
        // When Sharing is a Privacy setting, and no Siri or Shortcuts action changes it.
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        let presets = SettingsPresets(settings: settings)
        settings.setWhenSharing(.withoutOptionalDetails)

        #expect(await presets.apply(.factoryDefaults, camera: nil, location: nil, keepsPrivacySettings: true).isApplied)

        #expect(settings.whenSharing == .withoutOptionalDetails)
    }

    @Test func undoingFactoryDefaultsBringsWhenSharingBack() async {
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        let presets = SettingsPresets(settings: settings)
        settings.setWhenSharing(.askEachTime)
        #expect(await presets.apply(.factoryDefaults, camera: nil, location: nil).isApplied)
        #expect(settings.whenSharing == .asSaved)

        #expect(await presets.undo(camera: nil, location: nil))

        #expect(settings.whenSharing == .askEachTime)
    }

    @Test func undoingASavedPresetKeepsWhenSharingAsItIsNow() async throws {
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        let presets = SettingsPresets(settings: settings)
        let preset = try presets.saveCurrent(named: "Plain", camera: nil)
        settings.setWhenSharing(.askEachTime)
        #expect(await presets.apply(.saved(preset.id), camera: nil, location: nil).isApplied)
        settings.setWhenSharing(.withoutOptionalDetails)

        #expect(await presets.undo(camera: nil, location: nil))

        #expect(settings.whenSharing == .withoutOptionalDetails)
    }

    @Test func theCarriedCopiesFollowEveryPresetChange() async throws {
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        let presets = SettingsPresets(settings: settings)
        let preset = try presets.saveCurrent(named: "Plain", camera: nil)
        func expectCarried(_ comment: Comment) {
            #expect(settings.save.whenSharing == settings.whenSharing, comment)
            #expect(settings.save.neutralFileNames == settings.neutralFileNames, comment)
        }
        settings.setWhenSharing(.withoutOptionalDetails)
        settings.setNeutralFileNames(true)
        #expect(await presets.apply(.saved(preset.id), camera: nil, location: nil).isApplied)
        expectCarried("a saved preset")
        #expect(await presets.apply(.factoryDefaults, camera: nil, location: nil, keepsPrivacySettings: true).isApplied)
        expectCarried("Factory Defaults through an assistant")
        #expect(await presets.apply(.factoryDefaults, camera: nil, location: nil).isApplied)
        expectCarried("Factory Defaults")
        #expect(await presets.undo(camera: nil, location: nil))
        expectCarried("undo")
        #expect(settings.save.whenSharing == .withoutOptionalDetails)
    }

    @Test func restoringWithoutValuesKeepsThePresets() {
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        settings.setWhenSharing(.askEachTime)
        settings.setNeutralFileNames(true)
        settings.restore(metadata: nil, assistant: nil, shutterSound: nil)
        #expect(settings.whenSharing == .askEachTime)
        #expect(settings.neutralFileNames)
    }
}
