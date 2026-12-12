import Foundation
import Testing

/// A settings store held in this process's memory, for tests: nothing reaches the system's
/// preferences daemon (`cfprefsd`).
///
/// Why (item 48 of the 1.1.0 release bugs): the unit tests ran in parallel against hundreds of
/// real `UserDefaults` suites on one Simulator. Its `cfprefsd` keeps a file descriptor per
/// loaded suite and ran out of them ("Too many open files"); it then rejected some writes
/// ("Couldn't write values for keys … Path not accessible"), and a later read brought an older
/// value back. `SettingsPresetsTests.undoRestoresTheSettingsAndCamera` failed that way once
/// (`!settings.isNightModeOn` after Factory Defaults). A store in memory can't drop a write.
///
/// Every typed getter of `UserDefaults` (`bool`, `integer`, `double`, `string`, `data`,
/// `stringArray`, …) reads through ``object(forKey:)``, and every typed setter writes through
/// ``set(_:forKey:)``, so only these and the domain methods the app uses are overridden. A
/// change posts `UserDefaults.didChangeNotification` with this store as its object, as a real
/// store does for a change made in its own process (`SharedSettingsSync` observes it).
///
/// Where it differs from a real store, none of which the app's code relies on:
/// `register(defaults:)` isn't overridden (the app never calls it), `removePersistentDomain`
/// posts no change notification, and `dictionaryRepresentation()` holds only this store's keys
/// (a real one adds the global domain's).
final class MemoryDefaults: UserDefaults, @unchecked Sendable {
    /// The values, shared by every handle on one store (``ScratchDefaults/makeSecondHandle()``).
    /// `@unchecked Sendable`: every access holds `lock`.
    final class Storage: @unchecked Sendable {
        /// Guards `values`.
        let lock = NSLock()

        /// The stored values by key.
        var values: [String: Any] = [:]
    }

    /// The values.
    let storage: Storage

    /// The store's name, its persistent domain's name (``persistentDomain(forName:)``).
    let name: String

    /// Creates a handle on a store.
    ///
    /// - Parameters:
    ///   - name: The store's name.
    ///   - storage: The values; a new, empty store by default.
    init(name: String, storage: Storage = Storage()) {
        self.name = name
        self.storage = storage
        // `nil` gives the app's own search list; every read and write is overridden below, so
        // nothing is read from or written to it.
        super.init(suiteName: nil)!
    }

    override func object(forKey defaultName: String) -> Any? {
        storage.lock.withLock { storage.values[defaultName] }
    }

    override func set(_ value: Any?, forKey defaultName: String) {
        // A real store refuses a value that isn't a property list; so does this one.
        precondition(
            value.map { PropertyListSerialization.propertyList($0, isValidFor: .binary) } ?? true,
            "not a property list value")
        storage.lock.withLock { storage.values[defaultName] = value }
        NotificationCenter.default.post(name: UserDefaults.didChangeNotification, object: self)
    }

    override func removeObject(forKey defaultName: String) {
        storage.lock.withLock { _ = storage.values.removeValue(forKey: defaultName) }
        NotificationCenter.default.post(name: UserDefaults.didChangeNotification, object: self)
    }

    override func dictionaryRepresentation() -> [String: Any] {
        storage.lock.withLock { storage.values }
    }

    override func persistentDomain(forName domainName: String) -> [String: Any]? {
        guard domainName == name else { return nil }
        let values = dictionaryRepresentation()
        return values.isEmpty ? nil : values
    }

    override func removePersistentDomain(forName domainName: String) {
        guard domainName == name else { return }
        storage.lock.withLock { storage.values.removeAll() }
    }
}

// Keep in step with the copy in Tests/NopeUITests/MemoryDefaults.swift.

/// A fresh, empty settings store for one test, held in memory (``MemoryDefaults``).
final class ScratchDefaults {
    /// The store's name.
    let name = "NopeSettingsTests.\(UUID().uuidString)"

    /// The values every handle shares.
    private let storage = MemoryDefaults.Storage()

    /// The store.
    let defaults: UserDefaults

    init() {
        defaults = MemoryDefaults(name: name, storage: storage)
    }

    /// Another handle on the same store, as another process or a relaunch has: its changes
    /// are not this handle's (its notification names the other object).
    ///
    /// - Returns: The handle.
    func makeSecondHandle() -> UserDefaults {
        MemoryDefaults(name: name, storage: storage)
    }
}

/// The test store behaves as the app's code needs a `UserDefaults` to, and never reaches the
/// system's preferences.
struct MemoryDefaultsTests {
    @Test func typedReadsAndWritesGoThroughTheStore() {
        let scratch = ScratchDefaults()
        let defaults = scratch.defaults
        defaults.set(true, forKey: "bool")
        defaults.set(7, forKey: "int")
        defaults.set(0.5, forKey: "double")
        defaults.set("text", forKey: "string")
        defaults.set(Data([1, 2]), forKey: "data")
        defaults.set(["a", "b"], forKey: "array")
        defaults.set("YES", forKey: "yes")
        #expect(defaults.bool(forKey: "bool"))
        #expect(defaults.integer(forKey: "int") == 7)
        #expect(defaults.double(forKey: "double") == 0.5)
        #expect(defaults.string(forKey: "string") == "text")
        #expect(defaults.data(forKey: "data") == Data([1, 2]))
        #expect(defaults.stringArray(forKey: "array") == ["a", "b"])
        #expect(defaults.bool(forKey: "yes"))
        defaults.removeObject(forKey: "bool")
        #expect(defaults.object(forKey: "bool") == nil)
        #expect(Set(defaults.dictionaryRepresentation().keys) == ["int", "double", "string", "data", "array", "yes"])
        // Nothing went to the system's stores: the class is made on the app's own search list,
        // where a write that missed the overrides would land.
        let unique = "MemoryDefaultsTests.\(UUID().uuidString)"
        defaults.set(7, forKey: unique + ".int")
        defaults.set(true, forKey: unique + ".bool")
        defaults.set(0.5, forKey: unique + ".double")
        for key in [".int", ".bool", ".double"] {
            #expect(UserDefaults.standard.object(forKey: unique + key) == nil)
        }
        #expect(UserDefaults(suiteName: scratch.name)?.object(forKey: "int") == nil)
    }

    @Test func aSecondHandleSharesTheValuesAndEachPostsItsOwnChanges() {
        let scratch = ScratchDefaults()
        let second = scratch.makeSecondHandle()
        // The notifications are posted synchronously, on this thread.
        let fromFirst = MemoryDefaults.Storage()
        let fromSecond = MemoryDefaults.Storage()
        let first = NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification, object: scratch.defaults, queue: nil
        ) { _ in fromFirst.lock.withLock { fromFirst.values["count"] = (fromFirst.values["count"] as? Int ?? 0) + 1 } }
        let other = NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification, object: second, queue: nil
        ) { _ in fromSecond.lock.withLock { fromSecond.values["count"] = (fromSecond.values["count"] as? Int ?? 0) + 1 } }
        second.set(true, forKey: "key")
        #expect(scratch.defaults.bool(forKey: "key"))
        scratch.defaults.removeObject(forKey: "key")
        #expect(second.object(forKey: "key") == nil)
        #expect(fromFirst.values["count"] as? Int == 1)
        #expect(fromSecond.values["count"] as? Int == 1)
        NotificationCenter.default.removeObserver(first)
        NotificationCenter.default.removeObserver(other)
    }

    @Test func thePersistentDomainIsOnlyItsOwn() {
        let scratch = ScratchDefaults()
        #expect(scratch.defaults.persistentDomain(forName: scratch.name) == nil)
        scratch.defaults.set(1, forKey: "key")
        #expect(scratch.defaults.persistentDomain(forName: scratch.name)?["key"] as? Int == 1)
        #expect(scratch.defaults.persistentDomain(forName: "another") == nil)
        scratch.defaults.removePersistentDomain(forName: "another")
        #expect(scratch.defaults.object(forKey: "key") != nil)
        scratch.defaults.removePersistentDomain(forName: scratch.name)
        #expect(scratch.defaults.object(forKey: "key") == nil)
    }
}
