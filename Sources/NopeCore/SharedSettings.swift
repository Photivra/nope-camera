import Foundation

/// Where the person's settings are kept so that the app and its extensions read the same values:
/// the `UserDefaults` of the app's App Group (issue #42).
///
/// Stability: stable since 1.2.
///
/// The app, the Control Center controls and any later extension of the app (a Live Activity, a
/// Watch app's own extensions on the watch) open the same store with ``defaults(groupIdentifier:)``
/// and wrap it in ``UserDefaultsSettingsStore`` and ``NopeSettings``. These helpers take
/// `UserDefaults` itself: they read a persistent domain, which only `UserDefaults` has, before
/// ``NopeSettings`` exists. Each target reads the group's identifier from its own
/// Info.plist (``groupIdentifierInfoKey``), which the build fills in from the bundle identifier,
/// so no identifier or team is written in code.
///
/// The Lock Screen camera can't use it: Apple's LockedCameraCapture documentation says a capture
/// extension "can't read from or write to the App Group's shared container". It gets the settings
/// as a ``NopeSettingsSnapshot`` instead.
///
/// Privacy rule (AGENTS.md, "No network, no analytics"): the App Group container is on the device
/// only. It is never synced through iCloud or sent anywhere.
///
/// ```swift
/// let identifier = SharedSettingsStore.groupIdentifier(infoDictionary: Bundle.main.infoDictionary)
/// if let identifier, let store = SharedSettingsStore.defaults(groupIdentifier: identifier) {
///     SharedSettingsStore.prepareAppStore(from: .standard, domainName: Bundle.main.bundleIdentifier ?? "", to: store)
///     let settings = NopeSettings(store: UserDefaultsSettingsStore(store), configuration: .app)
/// }
/// ```
public enum SharedSettingsStore {
    /// The Info.plist key that holds the App Group's identifier, such as
    /// `group.com.example.camera.dev`. The build sets it from `NOPE_APP_GROUP_IDENTIFIER`.
    public static let groupIdentifierInfoKey = "NopeAppGroupIdentifier"

    /// The Info.plist key that holds the prefix of the kinds of the app's Control Center and Lock
    /// Screen controls, such as `com.example.camera.controls`. The build sets it from
    /// `NOPE_CONTROL_KIND_PREFIX`. A control's kind must not change between releases, or a placed
    /// control stops working, so the prefix is a fixed value, not derived from the bundle
    /// identifier.
    public static let controlKindPrefixInfoKey = "NopeControlKindPrefix"

    /// The prefix of every key ``NopeSettings`` stores.
    public static let keyPrefix = "NopeSettings."

    /// The key that records, in the shared store, that the app's own settings were copied into it.
    ///
    /// Version 1.0.0 writes it the first time it opens the store (`SharedSettings.appStore()`,
    /// read at the `v1.0.0` tag), so a store that holds it before 1.1.0 first runs is one 1.0.0
    /// used: ``decideLastPhotoOpens(in:)`` reads it for that.
    public static let migrationKey = "NopeSharedSettings.migratedFromAppDefaults"

    /// The key that records, in the shared store, that ``keepEarlierFormats(_:of:in:isUpdate:)``
    /// ran. Not a settings key, so Factory Defaults and presets leave it.
    public static let earlierFormatsKey = "NopeSharedSettings.keptEarlierFormats"

    /// The App Group's identifier from a target's Info.plist.
    ///
    /// - Parameter infoDictionary: The target's Info.plist, normally `Bundle.main.infoDictionary`.
    /// - Returns: The identifier, or `nil` when the target has none (the Lock Screen camera) or
    ///   the build didn't fill it in.
    public static func groupIdentifier(infoDictionary: [String: Any]?) -> String? {
        guard let identifier = infoDictionary?[groupIdentifierInfoKey] as? String,
            identifier.hasPrefix("group."), !identifier.contains("$(")
        else { return nil }
        return identifier
    }

    /// The prefix of the app's control kinds from a target's Info.plist.
    ///
    /// - Parameter infoDictionary: The target's Info.plist, normally `Bundle.main.infoDictionary`.
    /// - Returns: The prefix, or `nil` when the target has none, it is empty, or the build didn't
    ///   fill it in.
    public static func controlKindPrefix(infoDictionary: [String: Any]?) -> String? {
        guard let prefix = infoDictionary?[controlKindPrefixInfoKey] as? String, !prefix.isEmpty, !prefix.contains("$(")
        else { return nil }
        return prefix
    }

    /// Opens the App Group's settings store.
    ///
    /// - Parameter groupIdentifier: The App Group's identifier, from
    ///   ``groupIdentifier(infoDictionary:)``.
    /// - Returns: The store, or `nil` when `UserDefaults` refuses the name.
    public static func defaults(groupIdentifier: String) -> UserDefaults? {
        UserDefaults(suiteName: groupIdentifier)
    }

    /// Whether a `UserDefaults` key belongs to ``NopeSettings``: shared, migrated and part of a
    /// ``NopeSettingsSnapshot``.
    ///
    /// - Parameter key: A key.
    /// - Returns: `true` for keys starting with ``keyPrefix`` and for the "Manual controls" key
    ///   used before `NopeSettings` existed, which `NopeSettings` migrates itself.
    public static func isSettingsKey(_ key: String) -> Bool {
        key.hasPrefix(keyPrefix) || key == NopeSettings.Key.legacyManualControls
    }

    /// Copies the settings stored by earlier versions in the app's own `UserDefaults` into the
    /// shared store, once.
    ///
    /// Only the app calls it, before it creates its ``NopeSettings``: an extension's own store is
    /// empty, so its call would mark the move done without moving anything. A value already in the
    /// shared store (set by a control before the app first ran) is kept. The old values stay where
    /// they were, so an earlier version still finds them; they are no longer read.
    ///
    /// Values given as launch arguments aren't copied: only the old store's persistent domain is.
    /// Nothing is written for a setting neither store holds: it reads as its default, so Shutter
    /// Sound is on after the move unless a choice was stored (issue #233, decision 143).
    ///
    /// - Parameters:
    ///   - old: The app's own store, normally `UserDefaults.standard`.
    ///   - domainName: The old store's persistent domain: the app's bundle identifier for
    ///     `UserDefaults.standard`, or the suite name.
    ///   - shared: The shared store.
    /// - Returns: `true` when this call copied the settings, `false` when it was done before.
    @discardableResult
    public static func migrate(from old: UserDefaults, domainName: String, to shared: UserDefaults) -> Bool {
        guard !shared.bool(forKey: migrationKey) else { return false }
        let stored = old.persistentDomain(forName: domainName) ?? [:]
        for (key, value) in stored where isSettingsKey(key) && shared.object(forKey: key) == nil {
            shared.set(value, forKey: key)
        }
        shared.set(true, forKey: migrationKey)
        return true
    }

    /// Prepares the shared store for the app, before it creates its ``NopeSettings``: decides
    /// Last Photo Opens once (``decideLastPhotoOpens(in:)``), then copies the settings of earlier
    /// versions (``migrate(from:domainName:to:)``). The order matters: the decision reads the
    /// marker that the copy writes.
    ///
    /// Only the app calls it, for the reason ``migrate(from:domainName:to:)`` gives.
    ///
    /// - Parameters:
    ///   - old: The app's own store, normally `UserDefaults.standard`.
    ///   - domainName: The old store's persistent domain, as for
    ///     ``migrate(from:domainName:to:)``.
    ///   - shared: The shared store.
    public static func prepareAppStore(from old: UserDefaults, domainName: String, to shared: UserDefaults) {
        decideLastPhotoOpens(in: shared)
        migrate(from: old, domainName: domainName, to: shared)
    }

    /// Stores what a tap on Last Photo opens, once, when the store holds no choice
    /// (``NopeSettings/lastPhotoOpens``, issue #263): Viewer when the store holds
    /// ``migrationKey``, which 1.0.0 wrote, so a person who updates keeps the viewer they had;
    /// Photos otherwise, a new install. After that the stored choice is the person's, and this
    /// changes nothing.
    ///
    /// Call it before ``migrate(from:domainName:to:)``, which writes the marker on every store.
    /// Test builds of 1.1.0 wrote the marker too, so their devices get Viewer. That the marker is
    /// in the store after a real update from the store's 1.0.0, and gone after the app is
    /// deleted, is an assumption until device check "Last Photo after a real update" (plan
    /// 1.1.0-final, section 8).
    ///
    /// - Parameter shared: The shared store.
    /// - Returns: The choice stored now, or `nil` when the store already held one.
    @discardableResult
    public static func decideLastPhotoOpens(in shared: UserDefaults) -> LastPhotoOpens? {
        guard shared.object(forKey: NopeSettings.Key.lastPhotoOpens) == nil else { return nil }
        let choice: LastPhotoOpens = shared.object(forKey: migrationKey) != nil ? .viewer : .photos
        shared.set(choice.rawValue, forKey: NopeSettings.Key.lastPhotoOpens)
        return choice
    }

    /// Keeps the formats an earlier version saved by default for a person who updates, once,
    /// when an app's factory formats change: Photivra Nope Camera 1.2 starts new installs on RAW
    /// and HEIF, and someone updating who never chose formats keeps RAW only.
    ///
    /// The first call records that it ran (``earlierFormatsKey``). On an update, and only when
    /// the store holds no save settings (the person never changed any), it stores `factory` with
    /// `formats`, so that the person's photos are saved as before; on a new install, or when save
    /// settings are stored, it stores nothing more. Later calls change nothing.
    ///
    /// - Parameters:
    ///   - formats: The formats the earlier version saved by default, such as RAW only.
    ///   - factory: The app's factory save settings, which every other value is taken from.
    ///   - shared: The app's store.
    ///   - isUpdate: Whether an earlier version used the store: read ``migrationKey`` before
    ///     ``prepareAppStore(from:domainName:to:)`` writes it.
    /// - Returns: `true` when this call stored the earlier formats.
    @discardableResult
    public static func keepEarlierFormats(
        _ formats: Set<PhotoFormat>, of factory: SaveSettings, in shared: UserDefaults, isUpdate: Bool
    ) -> Bool {
        guard !shared.bool(forKey: earlierFormatsKey) else { return false }
        shared.set(true, forKey: earlierFormatsKey)
        guard isUpdate, shared.object(forKey: NopeSettings.Key.save) == nil else { return false }
        var save = factory
        for format in formats { save.setFormat(format, isSelected: true) }
        for format in PhotoFormat.allCases where !formats.contains(format) { save.setFormat(format, isSelected: false) }
        // Encoding a struct of Booleans, strings and sets of string-backed cases can't fail.
        shared.set(try? JSONEncoder().encode(save), forKey: NopeSettings.Key.save)
        return true
    }

    /// The name of the system-wide notification that tells the app and its extensions the shared
    /// settings changed.
    ///
    /// - Parameter groupIdentifier: The App Group's identifier, so that two installed builds
    ///   (development and release) don't signal each other.
    /// - Returns: The notification name.
    public static func changeSignalName(groupIdentifier: String) -> String {
        "\(groupIdentifier).settings-changed"
    }
}

/// Tells other processes of the app (the app, its controls) that the shared settings changed,
/// and hears when they did.
///
/// Stability: stable since 1.2.
///
/// The signal carries nothing: whoever hears it reads the store again (``NopeSettings/reload()``).
/// ``DarwinSettingsChangeSignal`` is the system's; tests use a fake.
public protocol SettingsChangeSignaling: Sendable {
    /// Tells every listening process, this one included, that the settings changed.
    func post()

    /// The signals from now on, from any process, until the stream's task is cancelled.
    ///
    /// - Returns: One element per signal heard. Close signals may arrive as one.
    func changes() -> AsyncStream<Void>
}

/// The settings change signal as a Darwin notification (Core Foundation,
/// `CFNotificationCenterGetDarwinNotifyCenter`), which the system delivers to every process that
/// listens for the name, without polling (AGENTS.md, "Battery").
///
/// Stability: stable since 1.2.
///
/// The notification carries no data and never leaves the device.
public struct DarwinSettingsChangeSignal: SettingsChangeSignaling {
    /// The notification's name, from ``SharedSettingsStore/changeSignalName(groupIdentifier:)``.
    public let name: String

    /// Creates the signal.
    ///
    /// - Parameter name: The notification's name.
    public init(name: String) {
        self.name = name
    }

    /// Posts the notification to every listening process.
    public func post() {
        CFNotificationCenterPostNotification(
            CFNotificationCenterGetDarwinNotifyCenter(), CFNotificationName(name as CFString), nil, nil, true)
    }

    /// The notifications heard from now on.
    ///
    /// - Returns: A stream with one element per notification heard.
    public func changes() -> AsyncStream<Void> {
        DarwinNotificationListeners.shared.stream(for: name)
    }
}

/// The listeners for Darwin notifications in this process, by name.
///
/// A Core Foundation callback is a C function that can't capture a listener, so one callback per
/// name forwards to the streams registered here. The callback stays registered for the life of the
/// process; a stream that ends is removed.
final class DarwinNotificationListeners: @unchecked Sendable {
    /// The listeners of this process.
    static let shared = DarwinNotificationListeners()

    /// Guards ``continuations`` and ``observedNames``, which the callback reads from the
    /// notification center's thread.
    private let lock = NSLock()

    /// The open streams, by notification name and stream.
    private var continuations: [String: [UUID: AsyncStream<Void>.Continuation]] = [:]

    /// The names with a registered callback.
    private var observedNames: Set<String> = []

    /// Creates the registry. Use ``shared``: one per process.
    private init() {}

    /// A new stream of the notifications with a name.
    ///
    /// - Parameter name: The notification's name.
    /// - Returns: The stream; it ends when its task is cancelled.
    func stream(for name: String) -> AsyncStream<Void> {
        AsyncStream { continuation in
            let id = UUID()
            let isFirst = lock.withLock {
                continuations[name, default: [:]][id] = continuation
                return observedNames.insert(name).inserted
            }
            if isFirst {
                CFNotificationCenterAddObserver(
                    CFNotificationCenterGetDarwinNotifyCenter(), nil,
                    { _, _, name, _, _ in DarwinNotificationListeners.shared.deliver(name?.rawValue as String?) },
                    name as CFString, nil, .deliverImmediately)
            }
            continuation.onTermination = { [weak self] _ in
                self?.lock.withLock { self?.continuations[name]?[id] = nil }
            }
        }
    }

    /// Passes a notification to every open stream for its name.
    ///
    /// - Parameter name: The notification's name, `nil` if the system gave none.
    func deliver(_ name: String?) {
        let listeners = lock.withLock { continuations[name ?? ""].map { Array($0.values) } ?? [] }
        for listener in listeners {
            listener.yield()
        }
    }
}

/// Keeps one process's ``NopeSettings`` in step with the other processes of the app.
///
/// Stability: stable since 1.2.
///
/// When this process changes the settings, it posts the signal, so the app's controls and the
/// app's open screens update. When another process signals, it reloads the settings from the
/// store, and the interface follows through Observation. No timer or polling is involved
/// (AGENTS.md, "Battery").
///
/// Keep the object for as long as the settings should follow; releasing it stops both.
///
/// ```swift
/// let sync = SharedSettingsSync(settings: settings, signal: signal) {
///     // For example, refresh the Control Center controls.
/// }
/// ```
@MainActor
public final class SharedSettingsSync {
    /// The observers, removed when this object is released.
    private var observers: Observers?

    /// Called after the settings change, once for a group of changes made together.
    private let onChange: @MainActor () -> Void

    /// Whether a call to ``onChange`` is already scheduled for this process's own changes.
    private var isChangeScheduled = false

    /// Starts following.
    ///
    /// - Parameters:
    ///   - settings: The settings to keep in step. Its store's changes are posted; the signal
    ///     reloads it.
    ///   - signal: The signal shared by the app's processes.
    ///   - onChange: Called on the main actor after this process changed the settings, or after
    ///     another process's change reloaded them. Not called for a signal that changed nothing,
    ///     such as this process's own.
    public init(
        settings: NopeSettings, signal: any SettingsChangeSignaling, onChange: @escaping @MainActor () -> Void = {}
    ) {
        self.onChange = onChange
        // A store calls its observers for changes made in this process, on the thread that made
        // them (``SettingsStoring/observeChanges(_:)``), so the signal is posted before the
        // setter returns.
        let changes = settings.store.observeChanges { [weak self] in
            signal.post()
            Task { @MainActor in self?.scheduleChange() }
        }
        let stream = signal.changes()
        let reloads = Task { @MainActor [weak self, weak settings] in
            for await _ in stream {
                guard let self, let settings else { return }
                if settings.reload() { self.onChange() }
            }
        }
        observers = Observers(changes: changes, reloads: reloads)
    }

    /// Calls ``onChange`` once for this process's changes made together.
    private func scheduleChange() {
        guard !isChangeScheduled else { return }
        isChangeScheduled = true
        Task { @MainActor in
            isChangeScheduled = false
            onChange()
        }
    }

    /// The store's observation and the reload task, ended together.
    private final class Observers: Sendable {
        /// The observation of the settings' store; releasing it ends it.
        let changes: SettingsStoreObservation

        /// The task that reloads the settings on each signal.
        let reloads: Task<Void, Never>

        /// Holds both.
        ///
        /// - Parameters:
        ///   - changes: The store's observation.
        ///   - reloads: The reload task.
        init(changes: SettingsStoreObservation, reloads: Task<Void, Never>) {
            self.changes = changes
            self.reloads = reloads
        }

        /// Cancels the task; the observation ends as it is released with this object.
        deinit {
            reloads.cancel()
        }
    }
}
