import Foundation
import Testing

@testable import NopeCore

/// Counts calls from any thread.
final class CallCounter: @unchecked Sendable {
    /// Guards `count`.
    private let lock = NSLock()

    /// The calls so far.
    private var count = 0

    /// The number of calls so far.
    var calls: Int { lock.withLock { count } }

    /// Records one call.
    func record() {
        lock.withLock { count += 1 }
    }
}

/// The two settings stores (issue #206, part 4): every method of each, run with the same
/// assertions, so the two can't differ where `NopeSettings` relies on them.
struct SettingsStoreTests {
    /// Both stores, each empty: `UserDefaultsSettingsStore` over the tests' in-memory
    /// `UserDefaults`, and `InMemorySettingsStore`.
    static func stores() -> [any SettingsStoring] {
        [UserDefaultsSettingsStore(ScratchDefaults().defaults), InMemorySettingsStore()]
    }

    @Test func valuesAreStoredReadAndRemoved() {
        for store in Self.stores() {
            #expect(store.object(forKey: "NopeSettings.a") == nil)
            store.set("text", forKey: "NopeSettings.a")
            #expect(store.object(forKey: "NopeSettings.a") as? String == "text")
            store.removeValue(forKey: "NopeSettings.a")
            #expect(store.object(forKey: "NopeSettings.a") == nil)
            store.set(true, forKey: "NopeSettings.b")
            store.set(nil, forKey: "NopeSettings.b")
            #expect(store.object(forKey: "NopeSettings.b") == nil, "nil removes the value")
        }
    }

    /// The typed reads convert as `UserDefaults` documents, for each value type and for the
    /// strings launch arguments give (`-NopeSettings.showsManualControls YES`).
    @Test func typedReadsConvertAsUserDefaultsDoes() {
        for store in Self.stores() {
            store.set(true, forKey: "bool")
            store.set(0, forKey: "zero")
            store.set(7, forKey: "int")
            store.set(2.75, forKey: "double")
            store.set("YES", forKey: "yes")
            store.set("no", forKey: "no")
            store.set("12", forKey: "twelve")
            store.set("0.25", forKey: "quarter")
            store.set("text", forKey: "string")
            store.set(Data([1, 2]), forKey: "data")
            store.set(["a", "b"], forKey: "strings")
            store.set([1, 2], forKey: "numbers")

            #expect(store.bool(forKey: "bool"))
            #expect(!store.bool(forKey: "zero"))
            #expect(store.bool(forKey: "int"), "any number other than 0 is true")
            #expect(store.bool(forKey: "yes"))
            #expect(!store.bool(forKey: "no"))
            #expect(!store.bool(forKey: "data"))
            #expect(!store.bool(forKey: "missing"))

            #expect(store.integer(forKey: "int") == 7)
            #expect(store.integer(forKey: "double") == 2)
            #expect(store.integer(forKey: "twelve") == 12)
            #expect(store.integer(forKey: "data") == 0)
            #expect(store.integer(forKey: "missing") == 0)

            #expect(store.double(forKey: "double") == 2.75)
            #expect(store.double(forKey: "int") == 7)
            #expect(store.double(forKey: "quarter") == 0.25)
            #expect(store.double(forKey: "data") == 0)
            #expect(store.double(forKey: "missing") == 0)

            #expect(store.string(forKey: "string") == "text")
            #expect(store.string(forKey: "int") == "7")
            #expect(store.string(forKey: "data") == nil)
            #expect(store.string(forKey: "missing") == nil)

            #expect(store.stringArray(forKey: "strings") == ["a", "b"])
            #expect(store.stringArray(forKey: "numbers") == nil)
            #expect(store.stringArray(forKey: "string") == nil)
            #expect(store.stringArray(forKey: "missing") == nil)

            #expect(store.data(forKey: "data") == Data([1, 2]))
            #expect(store.data(forKey: "string") == nil)
            #expect(store.data(forKey: "missing") == nil)
        }
    }

    @Test func keysWithAPrefix() {
        for store in Self.stores() {
            store.set(1, forKey: "NopeSettings.one")
            store.set(2, forKey: "NopeSettings.two")
            store.set(3, forKey: "NopePresets.saved")
            #expect(store.keys(withPrefix: "NopeSettings.").sorted() == ["NopeSettings.one", "NopeSettings.two"])
            #expect(store.keys(withPrefix: "Other.").isEmpty)
        }
    }

    /// An observer hears each change made through the store, before the changing call returns,
    /// and nothing once its observation is released.
    @Test func observersAreCalledAtOnceUntilReleased() {
        for store in Self.stores() {
            let counter = CallCounter()
            var observation: SettingsStoreObservation? = store.observeChanges { counter.record() }
            store.set(true, forKey: "NopeSettings.a")
            #expect(counter.calls == 1, "called before set returned")
            store.removeValue(forKey: "NopeSettings.a")
            #expect(counter.calls == 2, "called before removeValue returned")
            withExtendedLifetime(observation) {}
            observation = nil
            store.set(false, forKey: "NopeSettings.a")
            #expect(counter.calls == 2, "no call after the observation ended")
        }
    }

    /// A handler may read the store it observes: it is called once the value is stored.
    @Test func aHandlerReadsTheNewValue() {
        let store = InMemorySettingsStore()
        let seen = InMemorySettingsStore()
        let observation = store.observeChanges { seen.set(store.object(forKey: "key"), forKey: "seen") }
        store.set("new", forKey: "key")
        #expect(seen.string(forKey: "seen") == "new")
        withExtendedLifetime(observation) {}
    }

    @Test func aStoreInMemoryStartsWithItsValues() {
        let store = InMemorySettingsStore(values: ["NopeSettings.isNightModeOn": true])
        #expect(store.bool(forKey: "NopeSettings.isNightModeOn"))
        #expect(InMemorySettingsStore().keys(withPrefix: "").isEmpty)
    }

    @Test func theUserDefaultsStoreKeepsItsUserDefaults() {
        let defaults = ScratchDefaults().defaults
        let store = UserDefaultsSettingsStore(defaults)
        #expect(store.defaults === defaults)
        store.set(5, forKey: "NopeSettings.torchLevel")
        #expect(defaults.integer(forKey: "NopeSettings.torchLevel") == 5, "written to the UserDefaults")
    }

    @Test func anObservationEndsOnceWhenReleased() {
        let counter = CallCounter()
        var observation: SettingsStoreObservation? = SettingsStoreObservation { counter.record() }
        #expect(counter.calls == 0)
        withExtendedLifetime(observation) {}
        observation = nil
        #expect(counter.calls == 1)
    }
}
