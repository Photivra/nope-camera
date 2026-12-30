import Foundation
import Testing

@testable import NopeCore

/// The note about entries an app doesn't recognize: said once for each new name, kept on the
/// device, and started again by Factory Defaults.
@MainActor struct UnrecognizedEntryNotesTests {
    @Test func eachNameIsNotedOnce() {
        let store = InMemorySettingsStore()
        let settings = NopeSettings(store: store, configuration: .test)
        #expect(settings.notesUnrecognizedEntries && settings.notedUnrecognizedEntries.isEmpty)
        #expect(settings.noteUnrecognizedEntries([]).isEmpty)
        #expect(settings.noteUnrecognizedEntries(["b", "a", "b"]) == ["b", "a"])
        #expect(settings.noteUnrecognizedEntries(["a", "c"]) == ["c"])
        #expect(settings.noteUnrecognizedEntries(["a", "b", "c"]).isEmpty)
        // The next launch, and another holder of the same store, know them too.
        let next = NopeSettings(store: store, configuration: .test)
        #expect(next.notedUnrecognizedEntries == ["a", "b", "c"] && next.notesUnrecognizedEntries)
    }

    @Test func nothingIsNotedOrRememberedWhileTheNoteIsOff() {
        let store = InMemorySettingsStore()
        let settings = NopeSettings(store: store, configuration: .test), other = NopeSettings(store: store, configuration: .test)
        settings.setNotesUnrecognizedEntries(false)
        #expect(other.reload() && !other.notesUnrecognizedEntries)
        #expect(!NopeSettings(store: store, configuration: .test).notesUnrecognizedEntries)
        #expect(settings.noteUnrecognizedEntries(["a"]).isEmpty && settings.notedUnrecognizedEntries.isEmpty)
        settings.setNotesUnrecognizedEntries(true)
        #expect(settings.noteUnrecognizedEntries(["a"]) == ["a"])
        #expect(other.reload() && other.notedUnrecognizedEntries == ["a"])
    }

    @Test func aListThatCannotBeReadIsEmpty() {
        let store = InMemorySettingsStore()
        store.set("a", forKey: NopeSettings.Key.notedUnrecognizedEntries)
        #expect(NopeSettings(store: store, configuration: .test).notedUnrecognizedEntries.isEmpty)
    }

    @Test func factoryDefaultsStartTheNotesAgain() async throws {
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        let presets = SettingsPresets(settings: settings)
        #expect(settings.noteUnrecognizedEntries(["a"]) == ["a"])
        settings.setNotesUnrecognizedEntries(false)
        // No preset holds either, so applying one changes nothing.
        let preset = try presets.saveCurrent(named: "Saved", camera: nil)
        #expect(await presets.apply(.saved(preset.id), camera: nil, location: nil).isApplied)
        #expect(!settings.notesUnrecognizedEntries && settings.notedUnrecognizedEntries == ["a"])
        #expect(await presets.apply(.factoryDefaults, camera: nil, location: nil).isApplied)
        #expect(settings.notesUnrecognizedEntries && settings.notedUnrecognizedEntries.isEmpty)
        #expect(settings.noteUnrecognizedEntries(["a"]) == ["a"])
    }
}

extension UnrecognizedEntryNotesTests {
    /// Neither value is a camera setting: no snapshot, and so no preset or Lock Screen copy, holds it.
    @Test func noSnapshotHoldsThem() {
        let store = InMemorySettingsStore()
        let settings = NopeSettings(store: store, configuration: .test)
        settings.setNotesUnrecognizedEntries(false)
        settings.setNotesUnrecognizedEntries(true)
        _ = settings.noteUnrecognizedEntries(["a"])
        for key in [NopeSettings.Key.notesUnrecognizedEntries, NopeSettings.Key.notedUnrecognizedEntries] {
            #expect(!key.hasPrefix(SharedSettingsStore.keyPrefix) && store.object(forKey: key) != nil)
        }
    }
}
