import Foundation
import Testing

@testable import NopeCore

/// Presets and picture styles (issue #362, plan section 4.6): a preset saves which styles are
/// turned on, applies them, and says when its chosen style was deleted.
@MainActor
struct PresetPictureStylesTests {
    /// Two styles, both turned on, in a library kept in memory.
    static func styles() throws -> (PictureStyles, PictureStyleStoreTests.FakeStore) {
        let table = try PictureStyleStoreTests.table()
        let store = PictureStyleStoreTests.FakeStore([
            PictureStyleStoreTests.style(table, name: "A", number: 1),
            PictureStyleStoreTests.style(table, name: "B", number: 2),
        ])
        return (PictureStyles(store: store, capacity: 3), store)
    }

    @Test func theLibrarySetsExactlyTheGivenStylesOn() throws {
        let (styles, store) = try Self.styles()
        let a = PictureStyleLibraryTests.id(1)
        let b = PictureStyleLibraryTests.id(2)
        styles.setEnabledStyles([a, b])
        #expect(store.saves == 0)
        styles.setEnabledStyles([b, PictureStyleLibraryTests.id(9)])
        #expect(styles.library.enabledStyles.map(\.id) == [b])
        #expect(store.saves == 1)
        var library = styles.library
        let changed = library.setEnabledStyles([a])
        #expect(changed)
        let changedAgain = library.setEnabledStyles([a])
        #expect(!changedAgain)
    }

    @Test func aPresetSavesAndAppliesWhichStylesAreOnAndUndoPutsThemBack() async throws {
        let (styles, _) = try Self.styles()
        let a = PictureStyleLibraryTests.id(1)
        let b = PictureStyleLibraryTests.id(2)
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        let presets = SettingsPresets(settings: settings, pictureStyles: styles)
        styles.setEnabled(b, false)
        settings.setChosenPictureStyle(a)
        let preset = try presets.saveCurrent(named: "A Only", camera: nil)
        #expect(preset.enabledPictureStyles == [a])
        let decoded = try JSONDecoder().decode(SettingsPreset.self, from: JSONEncoder().encode(preset))
        #expect(decoded == preset)

        styles.setEnabled(a, false)
        styles.setEnabled(b, true)
        settings.setChosenPictureStyle(b)
        let result = await presets.apply(.saved(preset.id), camera: nil, location: nil)
        #expect(result.notices == [.cameraNotReady])
        #expect(styles.library.enabledStyles.map(\.id) == [a])
        #expect(settings.save.chosenPictureStyle == a)

        #expect(await presets.undo(camera: nil, location: nil))
        #expect(styles.library.enabledStyles.map(\.id) == [b])
        #expect(settings.save.chosenPictureStyle == b)
    }

    @Test func aPresetWhoseStyleWasDeletedChoosesNoneAndSaysSo() async throws {
        let (styles, _) = try Self.styles()
        let a = PictureStyleLibraryTests.id(1)
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        let presets = SettingsPresets(settings: settings, pictureStyles: styles)
        settings.setChosenPictureStyle(a)
        let preset = try presets.saveCurrent(named: "Gone", camera: nil)
        styles.delete(a)
        let result = await presets.apply(.saved(preset.id), camera: nil, location: nil)
        #expect(result.isApplied)
        #expect(result.notices == [.pictureStyleUnavailable, .cameraNotReady])
        #expect(settings.save.chosenPictureStyle == nil)
    }

    @Test func aPresetWithoutSwitchesLeavesThemAndAChosenStyleTurnedOffIsDropped() async throws {
        let (styles, _) = try Self.styles()
        let a = PictureStyleLibraryTests.id(1)
        let b = PictureStyleLibraryTests.id(2)
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        settings.setChosenPictureStyle(a)
        // Saved without a style library, as before picture styles.
        let old = try SettingsPresets(settings: settings).saveCurrent(named: "Old", camera: nil)
        #expect(old.enabledPictureStyles == nil)
        let presets = SettingsPresets(settings: settings, pictureStyles: styles)
        styles.setEnabled(a, false)
        let result = await presets.apply(.saved(old.id), camera: nil, location: nil)
        #expect(result.notices == [.pictureStyleUnavailable, .cameraNotReady])
        #expect(styles.library.enabledStyles.map(\.id) == [b])
        #expect(settings.save.chosenPictureStyle == nil)
    }

    @Test func aPresetLeavesStylesItCantReadYetAndAStyleWithoutATableStaysChosen() async throws {
        let table = try PictureStyleStoreTests.table()
        let a = PictureStyleLibraryTests.id(1)
        let store = PictureStyleHardeningTests.LockedStore([PictureStyleStoreTests.style(table, name: "A", number: 1)])
        let styles = PictureStyles(store: store, capacity: 3)
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        settings.setChosenPictureStyle(a)
        let presets = SettingsPresets(settings: settings, pictureStyles: styles)
        let preset = try presets.saveCurrent(named: "Locked", camera: nil)
        // Which styles are on isn't known yet, so the preset doesn't say.
        #expect(preset.enabledPictureStyles == nil)
        let locked = await presets.apply(.saved(preset.id), camera: nil, location: nil)
        #expect(locked.notices == [.cameraNotReady])
        #expect(settings.save.chosenPictureStyle == a)
        // A style whose table can't be read now is still the chosen one.
        let unreadable = PictureStyle(id: a, name: "A", isEnabled: true, source: PictureStyleTableSource(reading: { .unavailable }))
        let other = PictureStyles(store: PictureStyleStoreTests.FakeStore([unreadable]), capacity: 3)
        let otherPresets = SettingsPresets(settings: settings, pictureStyles: other)
        let applied = await otherPresets.apply(.saved(preset.id), camera: nil, location: nil)
        #expect(applied.notices == [.cameraNotReady])
        #expect(settings.save.chosenPictureStyle == a)
    }

    @Test func factoryDefaultsLeaveTheSwitchesAndNoStyleIsChosen() async throws {
        let (styles, _) = try Self.styles()
        let b = PictureStyleLibraryTests.id(2)
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        let presets = SettingsPresets(settings: settings, pictureStyles: styles)
        styles.setEnabled(b, false)
        settings.setChosenPictureStyle(PictureStyleLibraryTests.id(1))
        let result = await presets.apply(.factoryDefaults, camera: nil, location: nil)
        #expect(result.notices == [.cameraNotReady])
        #expect(styles.library.enabledStyles.map(\.id) == [PictureStyleLibraryTests.id(1)])
        #expect(settings.save.chosenPictureStyle == nil)
    }

    @Test func anOlderPresetDecodesWithoutSwitches() throws {
        let preset = SettingsPreset(name: "Plain", settings: SettingsPreset.factorySettings, camera: .factory)
        let decoded = try JSONDecoder().decode(SettingsPreset.self, from: JSONEncoder().encode(preset))
        #expect(decoded.enabledPictureStyles == nil)
        let damaged = """
            {"id":"\(UUID().uuidString)","name":"Bad","settings":\(String(decoding: try JSONEncoder().encode(SettingsPreset.factorySettings), as: UTF8.self)),"enabledPictureStyles":"no"}
            """
        #expect(try JSONDecoder().decode(SettingsPreset.self, from: Data(damaged.utf8)).enabledPictureStyles == nil)
    }
}
