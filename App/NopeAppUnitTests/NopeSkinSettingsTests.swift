import Foundation
import NopeCore
import Testing

@testable import NopeUI

/// Camera Body Look's two switches (issue #449, `App/NopeUI/Logic/NopeSkinSettings.swift`): what they
/// store, and what presets, Factory Defaults and the Lock Screen camera's copy do with them.
@MainActor
struct NopeSkinSettingsTests {
    /// Settings in a store of their own.
    static func makeSettings(_ store: InMemorySettingsStore = InMemorySettingsStore()) -> NopeSettings {
        NopeSettings(store: store, configuration: .app)
    }

    @Test func aNewInstallStartsWithTheLookAndTheLogo() {
        let store = InMemorySettingsStore()
        NopeStoredDataUpdates.run(in: store)
        // What preparing the store leaves. The second launch finds it, and isn't an update.
        store.set(true, forKey: SharedSettingsStore.migrationKey)
        NopeStoredDataUpdates.run(in: store)
        let settings = Self.makeSettings(store)
        #expect(settings.usesCameraBodyLook)
        #expect(settings.value(of: .showsSkinMark))
    }

    @Test func aPersonWhoUpdatesKeepsTheFlatScreen() {
        let store = InMemorySettingsStore()
        store.set(true, forKey: SharedSettingsStore.migrationKey)
        NopeStoredDataUpdates.run(in: store)
        let settings = Self.makeSettings(store)
        #expect(!settings.usesCameraBodyLook)
        #expect(settings.value(of: .showsSkinMark))
        // What they choose later stays.
        settings.setUsesCameraBodyLook(true)
        NopeStoredDataUpdates.run(in: store)
        #expect(Self.makeSettings(store).usesCameraBodyLook)
    }

    @Test func anUpdateKeepsASkinAlreadyChosen() {
        let store = InMemorySettingsStore()
        store.set(true, forKey: SharedSettingsStore.migrationKey)
        AppSetting.skin.store(.cameraBody, in: store)
        NopeStoredDataUpdates.run(in: store)
        #expect(AppSetting.skin.storedValue(in: store) == .cameraBody)
    }

    @Test func theLockScreenCameraIsFlatWithAnEarlierVersionsCopyOnly() throws {
        let settings = Self.makeSettings()
        settings.keepsTheFlatScreen(ofAnEarlierCopy: nil)
        settings.keepsTheFlatScreen(ofAnEarlierCopy: NopeSettingsSnapshot(values: Data("damaged".utf8)))
        let app = Self.makeSettings()
        app.setNightMode(true)
        settings.keepsTheFlatScreen(ofAnEarlierCopy: try app.makeLockScreenSnapshot())
        #expect(settings.usesCameraBodyLook)
        // Versions before 1.3.0 wrote the whole keys, as `makeSnapshot()` does.
        settings.keepsTheFlatScreen(ofAnEarlierCopy: try app.makeSnapshot())
        #expect(!settings.usesCameraBodyLook)
    }

    /// The Lock Screen camera's copy has 4,096 bytes, and the package's own longest one is kept to 3,584
    /// (`SharedSettingsTests`), which leaves 512 for the app's own settings.
    @Test func bothSwitchesTakeLittleOfTheLockScreenCopy() throws {
        let settings = Self.makeSettings()
        settings.setNightMode(true)
        let before = try LockScreenSettingsCopy(settings.makeLockScreenSnapshot()).encodedSize()
        settings.setUsesCameraBodyLook(false)
        settings.setUsesCameraBodyLook(true)
        settings.setValue(false, of: .showsSkinMark)
        let after = try LockScreenSettingsCopy(settings.makeLockScreenSnapshot()).encodedSize()
        #expect(after - before <= 256)
    }

    @Test func theLookAndTheLogoStartOn() {
        let settings = Self.makeSettings()
        #expect(settings.usesCameraBodyLook)
        #expect(settings.value(of: .skin) == .cameraBody)
        #expect(settings.value(of: .showsSkinMark))
    }

    @Test func theSwitchStoresTheSkinsName() {
        let settings = Self.makeSettings()
        settings.setUsesCameraBodyLook(true)
        #expect(settings.usesCameraBodyLook)
        #expect(settings.value(of: .skin) == .cameraBody)
        #expect(AppSetting.skin.key == "NopeSettings.app.skin")
        #expect(AppSetting.showsSkinMark.key == "NopeSettings.app.skinMark")
        settings.setUsesCameraBodyLook(false)
        #expect(settings.value(of: .skin) == .flat)
    }

    @Test func aSkinOfANewerVersionReadsAsOff() {
        let settings = Self.makeSettings()
        settings.setValue(NopeSkinIdentifier(rawValue: "wood"), of: .skin)
        #expect(!settings.usesCameraBodyLook)
    }

    @Test func presetsHoldBothSwitchesAndFactoryDefaultsResetsThem() async throws {
        let settings = Self.makeSettings()
        let older = try SettingsPresets(settings: settings).saveCurrent(named: "Before the look", camera: nil)
        let presets = SettingsPresets(settings: settings)
        presets.olderPresetsKeepTheSkin()
        let look = try presets.saveCurrent(named: "Look", camera: nil)

        settings.setUsesCameraBodyLook(false)
        settings.setValue(false, of: .showsSkinMark)
        await presets.apply(.saved(older.id), camera: nil, location: nil)
        #expect(!settings.usesCameraBodyLook)
        #expect(!settings.value(of: .showsSkinMark))

        await presets.apply(.saved(look.id), camera: nil, location: nil)
        #expect(settings.usesCameraBodyLook)
        #expect(settings.value(of: .showsSkinMark))

        #expect(await presets.undo(camera: nil, location: nil))
        #expect(!settings.usesCameraBodyLook)
        await presets.apply(.factoryDefaults, camera: nil, location: nil)
        #expect(settings.usesCameraBodyLook)
        #expect(settings.value(of: .showsSkinMark))
    }
}
