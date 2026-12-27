import Foundation

/// Where the person's settings are kept: property-list values by key, on this device (issue #206,
/// part 4).
///
/// Stability: stable since 1.2.
///
/// ``NopeSettings`` reads and writes every setting through a store. ``UserDefaultsSettingsStore``
/// keeps them in a `UserDefaults`, the store every app built on the package used before; tests and
/// a factory snapshot (``NopeConfiguration/factorySettings``) use ``InMemorySettingsStore``.
///
/// Privacy rule (AGENTS.md, "No network, no analytics"): a store keeps its values on the device.
/// A store that syncs or sends them breaks the promise that settings stay on the device.
///
/// Isolation: a store is a reference that any isolation may call; its methods are synchronous and
/// thread-safe. ``NopeSettings`` calls it from the main actor.
///
/// ```swift
/// let settings = NopeSettings(store: InMemorySettingsStore(), configuration: .app)
/// settings.setNightMode(true)
/// ```
public protocol SettingsStoring: AnyObject, Sendable {
    /// The stored value.
    ///
    /// - Parameter key: The key.
    /// - Returns: The value, or `nil` when the key holds none.
    func object(forKey key: String) -> Any?

    /// Stores a property-list value (a Boolean, number, string, date, data, or an array or
    /// dictionary of them), and tells every observer (``observeChanges(_:)``) once it is stored.
    ///
    /// - Parameters:
    ///   - value: The value, or `nil` to remove the key's value.
    ///   - key: The key.
    func set(_ value: Any?, forKey key: String)

    /// Removes a key's value, and tells every observer.
    ///
    /// - Parameter key: The key.
    func removeValue(forKey key: String)

    /// Every key that holds a value and starts with a prefix.
    ///
    /// - Parameter prefix: The prefix, such as ``SharedSettingsStore/keyPrefix``.
    /// - Returns: The keys, in no particular order.
    func keys(withPrefix prefix: String) -> [String]

    /// Calls a handler after each change made through this store in this process, on the thread
    /// that made the change and before the changing call returns.
    ///
    /// - Parameter handler: The handler.
    /// - Returns: The observation; the handler is called until it is released.
    func observeChanges(_ handler: @escaping @Sendable () -> Void) -> SettingsStoreObservation

    /// The value as a Boolean: a Boolean or number's value, or a string's as `NSString.boolValue`
    /// reads it ("YES", "true", "1"); `false` for anything else or no value.
    ///
    /// - Parameter key: The key.
    /// - Returns: The Boolean.
    func bool(forKey key: String) -> Bool

    /// The value as an integer: a number's value, or a string's as `NSString.integerValue` reads
    /// it; 0 for anything else or no value.
    ///
    /// - Parameter key: The key.
    /// - Returns: The integer.
    func integer(forKey key: String) -> Int

    /// The value as a number: a number's value, or a string's as `NSString.doubleValue` reads it;
    /// 0 for anything else or no value.
    ///
    /// - Parameter key: The key.
    /// - Returns: The number.
    func double(forKey key: String) -> Double

    /// The value as a string: a string, or a number's `stringValue`.
    ///
    /// - Parameter key: The key.
    /// - Returns: The string, or `nil` for anything else or no value.
    func string(forKey key: String) -> String?

    /// The value as an array of strings.
    ///
    /// - Parameter key: The key.
    /// - Returns: The array, or `nil` when the value isn't an array whose elements are all strings.
    func stringArray(forKey key: String) -> [String]?

    /// The value as data.
    ///
    /// - Parameter key: The key.
    /// - Returns: The data, or `nil` for anything else or no value.
    func data(forKey key: String) -> Data?
}

extension SettingsStoring {
    /// Reads ``object(forKey:)`` as a Boolean, with the conversions `UserDefaults` documents for
    /// `bool(forKey:)`. A launch argument such as `-NopeSettings.showsManualControls YES` arrives
    /// as a string, so strings are read too.
    ///
    /// - Parameter key: The key.
    /// - Returns: The Boolean, `false` when the value is missing or of another type.
    public func bool(forKey key: String) -> Bool {
        let value = object(forKey: key)
        if let number = value as? NSNumber { return number.boolValue }
        if let text = value as? String { return (text as NSString).boolValue }
        return false
    }

    /// Reads ``object(forKey:)`` as an integer, as `UserDefaults` does for `integer(forKey:)`.
    ///
    /// - Parameter key: The key.
    /// - Returns: The integer, 0 when the value is missing or of another type.
    public func integer(forKey key: String) -> Int {
        let value = object(forKey: key)
        if let number = value as? NSNumber { return number.intValue }
        if let text = value as? String { return (text as NSString).integerValue }
        return 0
    }

    /// Reads ``object(forKey:)`` as a number, as `UserDefaults` does for `double(forKey:)`.
    ///
    /// - Parameter key: The key.
    /// - Returns: The number, 0 when the value is missing or of another type.
    public func double(forKey key: String) -> Double {
        let value = object(forKey: key)
        if let number = value as? NSNumber { return number.doubleValue }
        if let text = value as? String { return (text as NSString).doubleValue }
        return 0
    }

    /// Reads ``object(forKey:)`` as a string, as `UserDefaults` does for `string(forKey:)`.
    ///
    /// - Parameter key: The key.
    /// - Returns: The string, a number's `stringValue`, or `nil`.
    public func string(forKey key: String) -> String? {
        let value = object(forKey: key)
        if let text = value as? String { return text }
        return (value as? NSNumber)?.stringValue
    }

    /// Reads ``object(forKey:)`` as an array of strings.
    ///
    /// - Parameter key: The key.
    /// - Returns: The array, or `nil` when the value isn't an array of strings only.
    public func stringArray(forKey key: String) -> [String]? {
        object(forKey: key) as? [String]
    }

    /// Reads ``object(forKey:)`` as data.
    ///
    /// - Parameter key: The key.
    /// - Returns: The data, or `nil`.
    public func data(forKey key: String) -> Data? {
        object(forKey: key) as? Data
    }
}

/// Keeps a store's observation (``SettingsStoring/observeChanges(_:)``) alive: releasing it ends
/// the observation.
///
/// Stability: stable since 1.2.
public final class SettingsStoreObservation: Sendable {
    /// Ends the observation; called once, when this object is released.
    private let cancel: @Sendable () -> Void

    /// Creates an observation.
    ///
    /// - Parameter cancel: Ends the observation. Called when this object is released.
    public init(cancel: @escaping @Sendable () -> Void) {
        self.cancel = cancel
    }

    /// Ends the observation.
    deinit {
        cancel()
    }
}

/// The settings store in a `UserDefaults`: `UserDefaults.standard`, an App Group's suite, or a
/// test's own.
///
/// Stability: stable since 1.2.
///
/// Every method calls the `UserDefaults` method the settings used before this type existed, so
/// every key, stored type and conversion is unchanged, and an update keeps every setting.
///
/// `@unchecked Sendable`: the SDK doesn't mark `UserDefaults` `Sendable`, and Apple documents it as
/// thread-safe ("The UserDefaults class is thread-safe", UserDefaults documentation). This class
/// adds no state of its own.
public final class UserDefaultsSettingsStore: SettingsStoring, @unchecked Sendable {
    /// The `UserDefaults` that holds the values.
    public let defaults: UserDefaults

    /// Creates the store.
    ///
    /// - Parameter defaults: The `UserDefaults` to read and write.
    public init(_ defaults: UserDefaults) {
        self.defaults = defaults
    }

    /// The value, from every domain `UserDefaults` searches (launch arguments included).
    ///
    /// - Parameter key: The key.
    /// - Returns: The value, or `nil`.
    public func object(forKey key: String) -> Any? {
        defaults.object(forKey: key)
    }

    /// Stores a value with `set(_:forKey:)`.
    ///
    /// - Parameters:
    ///   - value: The property-list value, or `nil` to remove it.
    ///   - key: The key.
    public func set(_ value: Any?, forKey key: String) {
        defaults.set(value, forKey: key)
    }

    /// Removes a value with `removeObject(forKey:)`.
    ///
    /// - Parameter key: The key.
    public func removeValue(forKey key: String) {
        defaults.removeObject(forKey: key)
    }

    /// The keys of `dictionaryRepresentation()` that start with a prefix, so values given as
    /// launch arguments are included.
    ///
    /// - Parameter prefix: The prefix.
    /// - Returns: The keys.
    public func keys(withPrefix prefix: String) -> [String] {
        defaults.dictionaryRepresentation().keys.filter { $0.hasPrefix(prefix) }
    }

    /// Observes `UserDefaults.didChangeNotification` for this store's `UserDefaults`, which is
    /// posted only for changes made in this process, on the thread that made them.
    ///
    /// - Parameter handler: The handler.
    /// - Returns: The observation; releasing it removes the notification observer.
    public func observeChanges(_ handler: @escaping @Sendable () -> Void) -> SettingsStoreObservation {
        let observer = NotificationObserver(
            NotificationCenter.default.addObserver(
                forName: UserDefaults.didChangeNotification, object: defaults, queue: nil
            ) { _ in handler() })
        return SettingsStoreObservation { NotificationCenter.default.removeObserver(observer.token) }
    }

    /// `bool(forKey:)` of `UserDefaults`.
    ///
    /// - Parameter key: The key.
    /// - Returns: The Boolean.
    public func bool(forKey key: String) -> Bool {
        defaults.bool(forKey: key)
    }

    /// `integer(forKey:)` of `UserDefaults`.
    ///
    /// - Parameter key: The key.
    /// - Returns: The integer.
    public func integer(forKey key: String) -> Int {
        defaults.integer(forKey: key)
    }

    /// `double(forKey:)` of `UserDefaults`.
    ///
    /// - Parameter key: The key.
    /// - Returns: The number.
    public func double(forKey key: String) -> Double {
        defaults.double(forKey: key)
    }

    /// `string(forKey:)` of `UserDefaults`.
    ///
    /// - Parameter key: The key.
    /// - Returns: The string, or `nil`.
    public func string(forKey key: String) -> String? {
        defaults.string(forKey: key)
    }

    /// `stringArray(forKey:)` of `UserDefaults`.
    ///
    /// - Parameter key: The key.
    /// - Returns: The array, or `nil`.
    public func stringArray(forKey key: String) -> [String]? {
        defaults.stringArray(forKey: key)
    }

    /// `data(forKey:)` of `UserDefaults`.
    ///
    /// - Parameter key: The key.
    /// - Returns: The data, or `nil`.
    public func data(forKey key: String) -> Data? {
        defaults.data(forKey: key)
    }

    /// A notification observer's token, to remove it from any thread when the observation ends.
    /// `@unchecked Sendable`: the token is only passed to `removeObserver(_:)`, which
    /// `NotificationCenter` documents as thread-safe.
    private final class NotificationObserver: @unchecked Sendable {
        /// The token `addObserver(forName:object:queue:using:)` returned.
        let token: any NSObjectProtocol

        /// Keeps a token.
        ///
        /// - Parameter token: The token.
        init(_ token: any NSObjectProtocol) {
            self.token = token
        }
    }
}

/// A settings store in this process's memory: nothing is written to disk. For tests, and for
/// building a factory snapshot (``NopeConfiguration/factorySettings``):
///
/// Stability: stable since 1.2.
///
/// ```swift
/// let settings = NopeSettings(store: InMemorySettingsStore(), configuration: .app)
/// settings.setFormat(.heif, isSelected: true)
/// let factory = try settings.makeSnapshot()
/// ```
///
/// The typed reads are the protocol's defaults, which convert as `UserDefaults` does.
public final class InMemorySettingsStore: SettingsStoring, @unchecked Sendable {
    /// Guards ``values`` and ``observers``. `@unchecked Sendable`: every access holds it.
    private let lock = NSLock()

    /// The stored values by key.
    private var values: [String: Any]

    /// The observers' handlers, by observation.
    private var observers: [UUID: @Sendable () -> Void] = [:]

    /// Creates a store.
    ///
    /// - Parameter values: The values it starts with; none by default.
    public init(values: [String: Any] = [:]) {
        self.values = values
    }

    /// The stored value.
    ///
    /// - Parameter key: The key.
    /// - Returns: The value, or `nil`.
    public func object(forKey key: String) -> Any? {
        lock.withLock { values[key] }
    }

    /// Every stored value, for a snapshot of the whole store (``NopeSettingsSnapshot/init(factory:)``).
    var allValues: [String: Any] {
        lock.withLock { values }
    }

    /// Stores a value, then calls every observer on this thread.
    ///
    /// - Parameters:
    ///   - value: The value, or `nil` to remove it.
    ///   - key: The key.
    public func set(_ value: Any?, forKey key: String) {
        lock.withLock { values[key] = value }
        notifyObservers()
    }

    /// Removes a value, then calls every observer on this thread.
    ///
    /// - Parameter key: The key.
    public func removeValue(forKey key: String) {
        lock.withLock { _ = values.removeValue(forKey: key) }
        notifyObservers()
    }

    /// The stored keys that start with a prefix.
    ///
    /// - Parameter prefix: The prefix.
    /// - Returns: The keys.
    public func keys(withPrefix prefix: String) -> [String] {
        lock.withLock { values.keys.filter { $0.hasPrefix(prefix) } }
    }

    /// Calls a handler after each ``set(_:forKey:)`` and ``removeValue(forKey:)``.
    ///
    /// - Parameter handler: The handler.
    /// - Returns: The observation; releasing it removes the handler.
    public func observeChanges(_ handler: @escaping @Sendable () -> Void) -> SettingsStoreObservation {
        let id = UUID()
        lock.withLock { observers[id] = handler }
        // The observation keeps the store alive until it ends; the store doesn't keep the
        // observation, so neither outlives the other's need.
        return SettingsStoreObservation { self.lock.withLock { _ = self.observers.removeValue(forKey: id) } }
    }

    /// Calls every observer, outside the lock, so a handler may read the store.
    private func notifyObservers() {
        let handlers = lock.withLock { Array(observers.values) }
        for handler in handlers {
            handler()
        }
    }
}
