import Foundation

/// One change to what an app built on the package has stored, made once when the person updates
/// the app (docs/STORED-DATA.md).
///
/// Stability: stable since 1.3.
///
/// An app lists its updates, each with the number it brings the stored data to, and runs them
/// before it creates its ``NopeSettings``. The number reached is kept in the store, so each update
/// runs once on a device:
///
/// ```swift
/// StoredDataUpdate.run([
///     StoredDataUpdate(to: 1) { store in
///         // Version 2.0 of the app replaced a switch by a choice of three.
///         if AppSetting.showsTips.storedValue(in: store) == false {
///             AppSetting.tips.store(.never, in: store)
///         }
///     }
/// ], in: store)
/// let settings = NopeSettings(store: store, configuration: configuration)
/// ```
///
/// The package's own settings need none: ``NopeSettings`` reads what every earlier version stored.
/// Presets hold a copy of the settings from when they were saved, and an update doesn't change
/// them.
public struct StoredDataUpdate: Sendable {
    /// The number the stored data has after this update, 1 or more. It counts the app's changes
    /// to its stored data and has nothing to do with the app's version.
    public let number: Int

    /// Makes the change.
    private let change: @Sendable (any SettingsStoring) -> Void

    /// The key of the number the stored data has. It is not a settings key, so presets and
    /// Factory Defaults leave it.
    static let numberKey = "NopeSharedSettings.appDataNumber"

    /// Creates an update.
    ///
    /// - Parameters:
    ///   - number: The number the stored data has after it, 1 or more, above that of every update
    ///     the app has shipped.
    ///   - change: Makes the change in the store. It must do no harm when it runs on a new
    ///     install, which stores nothing yet, or a second time, which happens when the app ends
    ///     before the number is stored.
    public init(to number: Int, change: @escaping @Sendable (any SettingsStoring) -> Void) {
        self.number = number
        self.change = change
    }

    /// Runs the updates a store hasn't had, lowest number first, and stores the number after each.
    ///
    /// Only the app calls it, before it creates its ``NopeSettings`` and after
    /// ``SharedSettingsStore/prepareAppStore(from:domainName:to:)`` when it uses that. An extension
    /// doesn't: it may run before the app does.
    ///
    /// A store with a higher number than every update, as after an older version of the app is
    /// installed over a newer one, is left as it is.
    ///
    /// - Parameters:
    ///   - updates: Every update the app has shipped, in any order.
    ///   - store: The app's settings store.
    /// - Returns: The number the stored data has now, 0 when no update has run.
    @discardableResult
    public static func run(_ updates: [StoredDataUpdate], in store: any SettingsStoring) -> Int {
        var reached = store.integer(forKey: numberKey)
        for update in updates.sorted(by: { $0.number < $1.number }) where update.number > reached {
            update.change(store)
            reached = update.number
            store.set(reached, forKey: numberKey)
        }
        return reached
    }
}
