import Foundation

/// A setting of an app built on the package, kept beside the package's own settings
/// (docs/STORED-DATA.md).
///
/// Stability: stable since 1.3.
///
/// The package's settings are the ones ``NopeSettings`` has a property for. An app that needs one
/// more declares it once, and reads and changes it through the same ``NopeSettings``:
///
/// ```swift
/// extension AppSetting where Value == Bool {
///     static var showsTips: Self { Self(name: "showsTips", defaultValue: true, scope: .withSettings) }
/// }
///
/// settings.setValue(false, of: .showsTips)
/// if settings.value(of: .showsTips) { … }
/// ```
///
/// An interface that reads the value follows its changes through Observation, and
/// ``SharedSettingsSync`` tells the app's other processes about them, as for any setting.
///
/// The name is part of what is stored: once an app has shipped it, a new name is a new setting that
/// starts at its default, also in presets saved before. Keep the name, or read the old one in a
/// ``StoredDataUpdate``.
///
/// Privacy: the value stays where the app's store keeps it. An app that stores something about the
/// person here describes it in its own privacy document.
public struct AppSetting<Value: Codable & Sendable>: Sendable {
    /// Where the setting is kept and what changes it (``AppSettingScope``).
    public let scope: AppSettingScope

    /// The value while none is stored: on a new install, after ``NopeSettings/resetValue(of:)``,
    /// and when the stored value can't be read as a `Value`.
    public let defaultValue: Value

    /// The key the value is stored under: the scope's prefix and the setting's name. The package
    /// stores nothing of its own under either prefix.
    public let key: String

    /// Declares a setting.
    ///
    /// - Parameters:
    ///   - name: The setting's name, unlike that of the app's other settings of the same scope.
    ///     Never change it once the app has shipped.
    ///   - defaultValue: The value while none is stored.
    ///   - scope: Whether presets, Factory Defaults and the Lock Screen camera's copy include it.
    public init(name: String, defaultValue: Value, scope: AppSettingScope) {
        self.scope = scope
        self.defaultValue = defaultValue
        key = scope.keyPrefix + name
    }

    /// Reads the value from a store, for a ``StoredDataUpdate`` or a process with no
    /// ``NopeSettings``.
    ///
    /// - Parameter store: The store.
    /// - Returns: The stored value, or `nil` when there is none or it isn't a `Value`.
    public func storedValue(in store: any SettingsStoring) -> Value? {
        store.data(forKey: key).flatMap(decoded(from:))
    }

    /// Writes a value to a store, for a ``StoredDataUpdate`` or a process with no
    /// ``NopeSettings``. A ``NopeSettings`` already open on the store shows it after
    /// ``NopeSettings/reload()``.
    ///
    /// - Parameters:
    ///   - value: The value.
    ///   - store: The store.
    /// - Returns: `false`, with nothing changed, when the value can't be written as JSON, such as
    ///   a number that isn't finite.
    @discardableResult
    public func store(_ value: Value, in store: any SettingsStoring) -> Bool {
        guard let data = encoded(value) else { return false }
        store.set(data, forKey: key)
        return true
    }

    /// Reads a value from its stored form.
    ///
    /// - Parameter data: The stored JSON.
    /// - Returns: The value, or `nil` when the data isn't a `Value`.
    func decoded(from data: Data) -> Value? {
        try? JSONDecoder().decode(Value.self, from: data)
    }

    /// A value's stored form: JSON with sorted keys, so that equal values are stored alike.
    ///
    /// - Parameter value: The value.
    /// - Returns: The JSON, or `nil` when the value can't be written as JSON.
    func encoded(_ value: Value) -> Data? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return try? encoder.encode(value)
    }
}

/// What an ``AppSetting`` is kept with.
///
/// Stability: stable since 1.3.
public enum AppSettingScope: CaseIterable, Sendable {
    /// Kept as the package's settings are: saved in presets and applied with them, returned to its
    /// default by Factory Defaults, and part of the copy the Lock Screen camera gets. A preset
    /// saved before the setting existed returns it to its default when applied, or leaves it as it is
    /// with ``SettingsPresets/olderPresetsKeep(_:)``.
    ///
    /// Keep these values small: Apple allows the Lock Screen camera's whole copy 4 KB
    /// (``NopeSettingsSnapshot/appContextLimit``), and a copy that is larger isn't sent.
    case withSettings

    /// Kept on its own: no preset, Factory Defaults or Lock Screen copy holds or changes it. For
    /// something the person answered once, or a value about the device.
    case onItsOwn

    /// The start of the key of every setting with this scope.
    var keyPrefix: String {
        switch self {
        // Under SharedSettingsStore.keyPrefix, which is what puts it in every snapshot.
        case .withSettings: SharedSettingsStore.keyPrefix + "app."
        case .onItsOwn: "NopeApp."
        }
    }

    /// The stored values of every app setting in a store, by key.
    ///
    /// - Parameter store: The store.
    /// - Returns: The values that are data, the form ``AppSetting`` stores.
    static func storedValues(in store: any SettingsStoring) -> [String: Data] {
        var values: [String: Data] = [:]
        for key in allCases.flatMap({ store.keys(withPrefix: $0.keyPrefix) }) {
            values[key] = store.data(forKey: key)
        }
        return values
    }
}

extension NopeSettings {
    /// The value of one of the app's own settings. An interface that reads it follows its changes.
    ///
    /// - Parameter setting: The setting.
    /// - Returns: The stored value, or ``AppSetting/defaultValue`` when none is stored or it can't
    ///   be read.
    public func value<Value>(of setting: AppSetting<Value>) -> Value {
        appValues[setting.key].flatMap(setting.decoded(from:)) ?? setting.defaultValue
    }

    /// Changes one of the app's own settings, and saves the change.
    ///
    /// - Parameters:
    ///   - value: The new value.
    ///   - setting: The setting.
    /// - Returns: `false`, with nothing changed, when the value can't be written as JSON, such as
    ///   a number that isn't finite.
    @discardableResult
    public func setValue<Value>(_ value: Value, of setting: AppSetting<Value>) -> Bool {
        guard let data = setting.encoded(value) else { return false }
        appValues[setting.key] = data
        store.set(data, forKey: setting.key)
        return true
    }

    /// Returns one of the app's own settings to its default, by removing its stored value.
    ///
    /// - Parameter setting: The setting.
    public func resetValue<Value>(of setting: AppSetting<Value>) {
        appValues[setting.key] = nil
        store.removeValue(forKey: setting.key)
    }

    /// Writes values of the app's own settings that have none stored.
    ///
    /// - Parameter values: The values in their stored form, by key.
    func storeMissingAppValues(_ values: [String: Data]) {
        for (key, data) in values where appValues[key] == nil {
            appValues[key] = data
            store.set(data, forKey: key)
        }
    }

    /// The stored values of some of the app's own settings that a snapshot doesn't hold.
    ///
    /// - Parameters:
    ///   - keys: The settings' keys.
    ///   - snapshot: The snapshot. One that can't be read holds none.
    /// - Returns: The values, by key, without the settings that have none stored.
    func appValues(withKeys keys: some Sequence<String>, missingFrom snapshot: NopeSettingsSnapshot) -> [String: Data] {
        let held = (try? PropertyListSerialization.propertyList(from: snapshot.values, format: nil) as? [String: Any]) ?? [:]
        return appValues.filter { keys.contains($0.key) && held[$0.key] == nil }
    }
}
