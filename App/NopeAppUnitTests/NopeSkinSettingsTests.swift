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

    @Test func theLookStartsOffAndTheLogoOn() {
        let settings = Self.makeSettings()
        #expect(!settings.usesCameraBodyLook)
        #expect(settings.value(of: .skin) == .flat)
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
        let flat = try presets.saveCurrent(named: "Flat", camera: nil)

        settings.setUsesCameraBodyLook(true)
        settings.setValue(false, of: .showsSkinMark)
        await presets.apply(.saved(older.id), camera: nil, location: nil)
        #expect(settings.usesCameraBodyLook)
        #expect(!settings.value(of: .showsSkinMark))

        await presets.apply(.saved(flat.id), camera: nil, location: nil)
        #expect(!settings.usesCameraBodyLook)
        #expect(settings.value(of: .showsSkinMark))

        #expect(await presets.undo(camera: nil, location: nil))
        #expect(settings.usesCameraBodyLook)
        await presets.apply(.factoryDefaults, camera: nil, location: nil)
        #expect(!settings.usesCameraBodyLook)
        #expect(settings.value(of: .showsSkinMark))
    }
}
