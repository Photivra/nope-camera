import Foundation

// The same in-memory store as `Tests/NopeCoreTests/MemoryDefaults.swift` (a separate test bundle
// can't share it): these tests made real `UserDefaults` suites too, and the Simulator's
// preferences daemon dropped some of their writes when it ran out of file descriptors. Keep the
// two in step.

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
