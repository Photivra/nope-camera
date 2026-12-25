import Foundation
import Testing

@testable import NopeCore

/// The changes an app makes to its stored data when the person updates it (docs/STORED-DATA.md).
struct StoredDataUpdateTests {
    /// An update that adds its number to the list a store holds under "order".
    static func recording(_ number: Int) -> StoredDataUpdate {
        StoredDataUpdate(to: number) { store in
            store.set((store.stringArray(forKey: "order") ?? []) + ["\(number)"], forKey: "order")
        }
    }

    @Test func eachUpdateRunsOnceInOrder() {
        let store = InMemorySettingsStore()
        #expect(StoredDataUpdate.run([], in: store) == 0)
        #expect(StoredDataUpdate.run([Self.recording(2), Self.recording(1)], in: store) == 2)
        #expect(store.stringArray(forKey: "order") == ["1", "2"])
        #expect(StoredDataUpdate.run([Self.recording(1), Self.recording(2)], in: store) == 2)
        #expect(store.stringArray(forKey: "order") == ["1", "2"])
        #expect(StoredDataUpdate.run([Self.recording(1), Self.recording(2), Self.recording(4)], in: store) == 4)
        #expect(store.stringArray(forKey: "order") == ["1", "2", "4"])
    }

    @Test func anOlderAppLeavesNewerDataAsItIs() {
        let store = InMemorySettingsStore(values: [StoredDataUpdate.numberKey: 5])
        #expect(StoredDataUpdate.run([Self.recording(1)], in: store) == 5)
        #expect(store.stringArray(forKey: "order") == nil)
    }

    /// The number is stored after each update, so one that ran isn't repeated when a later one
    /// ends the app.
    @Test func theNumberIsStoredAfterEachUpdate() {
        let store = InMemorySettingsStore()
        StoredDataUpdate.run(
            [
                Self.recording(1),
                StoredDataUpdate(to: 2) { $0.set($0.integer(forKey: StoredDataUpdate.numberKey), forKey: "before") },
            ], in: store)
        #expect(store.integer(forKey: "before") == 1)
    }

    @MainActor
    @Test func factoryDefaultsLeavesTheNumber() async {
        let store = InMemorySettingsStore()
        StoredDataUpdate.run([Self.recording(1)], in: store)
        let presets = SettingsPresets(settings: NopeSettings(store: store, configuration: .test))
        await presets.apply(.factoryDefaults, camera: nil, location: nil)
        #expect(StoredDataUpdate.run([Self.recording(1)], in: store) == 1)
        #expect(store.stringArray(forKey: "order") == ["1"])
    }
}
