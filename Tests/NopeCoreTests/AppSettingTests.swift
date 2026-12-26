import Foundation
import Testing

@testable import NopeCore

/// The settings an app built on the package keeps beside the package's own (docs/STORED-DATA.md):
/// reading, changing, presets, Factory Defaults, the Lock Screen camera's copy and other processes.
@MainActor
struct AppSettingTests {
    /// A setting's value of a type of the app's own.
    enum Tips: String, Codable {
        /// Every tip.
        case all
        /// No tip.
        case never
    }

    /// Settings on a store in memory.
    static func makeSettings(_ store: InMemorySettingsStore = InMemorySettingsStore()) -> NopeSettings {
        NopeSettings(store: store, configuration: .test)
    }

    @Test func aValueIsKeptInTheStoreAndResetToItsDefault() {
        let store = InMemorySettingsStore()
        let settings = Self.makeSettings(store)
        #expect(settings.value(of: .tips) == .all)
        #expect(settings.setValue(.never, of: .tips))
        #expect(settings.value(of: .tips) == .never)
        #expect(Self.makeSettings(store).value(of: .tips) == .never)

        settings.resetValue(of: .tips)
        #expect(settings.value(of: .tips) == .all)
        #expect(Self.makeSettings(store).value(of: .tips) == .all)
        #expect(store.keys(withPrefix: "").isEmpty)
    }

    /// The keys are what an app's users have stored, so they never change.
    @Test func theKeysAreTheScopesPrefixAndTheName() {
        #expect(AppSetting.tips.key == "NopeSettings.app.tips")
        #expect(AppSetting.seenIntroduction.key == "NopeApp.seenIntroduction")
        #expect(SharedSettingsStore.isSettingsKey(AppSetting.tips.key))
        #expect(!SharedSettingsStore.isSettingsKey(AppSetting.seenIntroduction.key))
    }

    @Test func aValueThatCannotBeWrittenChangesNothing() {
        let store = InMemorySettingsStore()
        let settings = Self.makeSettings(store)
        settings.setValue(0.5, of: .strength)
        #expect(!settings.setValue(.infinity, of: .strength))
        #expect(settings.value(of: .strength) == 0.5)
        #expect(!AppSetting.strength.store(.nan, in: store))
        #expect(AppSetting.strength.storedValue(in: store) == 0.5)
    }

    @Test func aValueThatCannotBeReadIsTheDefault() {
        let store = InMemorySettingsStore(values: [
            AppSetting.tips.key: Data("\"sometimes\"".utf8), AppSetting.strength.key: "not data",
        ])
        let settings = Self.makeSettings(store)
        #expect(settings.value(of: .tips) == .all)
        #expect(settings.value(of: .strength) == 1)
        #expect(AppSetting.tips.storedValue(in: store) == nil)
        #expect(AppSetting.strength.storedValue(in: store) == nil)
    }

    @Test func presetsAndFactoryDefaultsIncludeOnlyTheSettingsKeptWithTheOthers() async throws {
        let settings = Self.makeSettings()
        let presets = SettingsPresets(settings: settings)
        let older = try presets.saveCurrent(named: "Before the setting", camera: nil)
        settings.setValue(.never, of: .tips)
        let preset = try presets.saveCurrent(named: "No tips", camera: nil)
        settings.setValue(.all, of: .tips)
        settings.setValue(true, of: .seenIntroduction)

        await presets.apply(.saved(preset.id), camera: nil, location: nil)
        #expect(settings.value(of: .tips) == .never)
        #expect(settings.value(of: .seenIntroduction))

        await presets.apply(.saved(older.id), camera: nil, location: nil)
        #expect(settings.value(of: .tips) == .all)

        #expect(await presets.undo(camera: nil, location: nil))
        #expect(settings.value(of: .tips) == .never)

        await presets.apply(.factoryDefaults, camera: nil, location: nil)
        #expect(settings.value(of: .tips) == .all)
        #expect(settings.value(of: .seenIntroduction))
    }

    @Test func theLockScreenCopyCarriesOnlyTheSettingsKeptWithTheOthers() throws {
        let settings = Self.makeSettings()
        settings.setValue(.never, of: .tips)
        settings.setValue(true, of: .seenIntroduction)
        let other = Self.makeSettings()
        #expect(other.applyLockScreenCopy(try settings.makeLockScreenSnapshot()))
        #expect(other.value(of: .tips) == .never)
        #expect(!other.value(of: .seenIntroduction))
    }

    @Test func aChangeMadeElsewhereArrivesWithReload() {
        let store = InMemorySettingsStore()
        let settings = Self.makeSettings(store)
        #expect(AppSetting.seenIntroduction.store(true, in: store))
        #expect(!settings.value(of: .seenIntroduction))
        #expect(settings.reload())
        #expect(settings.value(of: .seenIntroduction))
        #expect(!settings.reload())
    }

    @Test func aChangeIsPostedToTheAppsOtherProcesses() {
        let settings = Self.makeSettings()
        let signal = FakeChangeSignal()
        let sync = SharedSettingsSync(settings: settings, signal: signal)
        settings.setValue(.never, of: .tips)
        #expect(signal.posts == 1)
        settings.resetValue(of: .tips)
        #expect(signal.posts == 2)
        withExtendedLifetime(sync) {}
    }

    @Test func anInterfaceFollowsAChange() async {
        let settings = Self.makeSettings()
        await confirmation { changed in
            withObservationTracking {
                _ = settings.value(of: .tips)
            } onChange: {
                changed()
            }
            settings.setValue(.never, of: .tips)
        }
    }
}

extension AppSetting where Value == AppSettingTests.Tips {
    /// A setting that presets include.
    static var tips: Self { Self(name: "tips", defaultValue: .all, scope: .withSettings) }
}

extension AppSetting where Value == Bool {
    /// Something the person did once.
    static var seenIntroduction: Self { Self(name: "seenIntroduction", defaultValue: false, scope: .onItsOwn) }
}

extension AppSetting where Value == Double {
    /// A number.
    static var strength: Self { Self(name: "strength", defaultValue: 1, scope: .withSettings) }
}
