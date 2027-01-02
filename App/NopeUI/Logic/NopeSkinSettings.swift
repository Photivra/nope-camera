import Foundation
import NopeCore

// Camera Body Look's two switches (issue #449), stored as settings of the app's own beside the
// package's (docs/STORED-DATA.md). What is stored is the skin's name, not a switch's state, so
// another skin needs no change of what is stored.

extension AppSetting where Value == NopeSkinIdentifier {
    /// The chosen skin. The camera's body until the person chooses another, on a new install and after
    /// Factory Defaults; a person who updates starts with the flat screen they had
    /// (``NopeStoredDataUpdates``).
    static var skin: Self { Self(name: "skin", defaultValue: .cameraBody, scope: .withSettings) }
}

extension AppSetting where Value == Bool {
    /// Whether a skin that has the app's name in its plate shows it, where there is room.
    static var showsSkinMark: Self { Self(name: "skinMark", defaultValue: true, scope: .withSettings) }
}

extension NopeSettings {
    /// Whether Camera Body Look is on: a skin other than the flat screen is chosen, and this version
    /// knows it. Night Mode and Increase Contrast draw the flat screen while it stays on.
    public var usesCameraBodyLook: Bool {
        NopeSkin.named(value(of: .skin)).materials != nil
    }

    /// Turns Camera Body Look on or off, and saves the change.
    ///
    /// - Parameter isOn: Whether the camera screen is drawn as a camera's body.
    public func setUsesCameraBodyLook(_ isOn: Bool) {
        setValue(isOn ? .cameraBody : .flat, of: .skin)
    }

    /// Draws the flat screen in the Lock Screen camera when its copy of the settings is one an earlier
    /// version made, after an update and before the app is first opened: that copy says nothing of
    /// Camera Body Look, and the person had the flat screen. The Lock Screen camera calls it right after
    /// it applies the copy.
    ///
    /// Versions before 1.3.0 wrote each setting's whole key; later ones write it short
    /// (`NopeSettingsSnapshot.storedValues()`).
    ///
    /// - Parameter copy: The copy the Lock Screen camera was handed, or `nil` when it has none, as on a
    ///   new install: nothing changes then.
    public func keepsTheFlatScreen(ofAnEarlierCopy copy: NopeSettingsSnapshot?) {
        guard let copy,
            let values = try? PropertyListSerialization.propertyList(from: copy.values, format: nil) as? [String: Any],
            values.keys.contains(where: { $0.hasPrefix(SharedSettingsStore.keyPrefix) })
        else { return }
        setUsesCameraBodyLook(false)
    }
}

extension SettingsPresets {
    /// Says that a preset saved before the skins leaves Camera Body Look and Show Logo as they are, as
    /// one saved before the themes leaves the theme. The app calls it once, right after it creates
    /// its presets.
    public func olderPresetsKeepTheSkin() {
        olderPresetsKeep(.skin)
        olderPresetsKeep(.showsSkinMark)
    }
}

/// What changes once in the app's own stored settings when a person updates
/// (docs/STORED-DATA.md, "Update stored data between versions").
public enum NopeStoredDataUpdates {
    /// Makes the changes the store hasn't had. The app calls it before
    /// `SharedSettingsStore.prepareAppStore(from:domainName:to:)`, which writes the mark that tells an
    /// update from a new install.
    ///
    /// 1. Camera Body Look, new in 1.3.0, starts on for new installs. A person who updates keeps the flat
    ///    screen until they turn it on (the maintainer's decision of 2027-01-01, issue #449).
    ///
    /// - Parameter store: The app's shared settings store.
    public static func run(in store: any SettingsStoring) {
        let isUpdate = store.bool(forKey: SharedSettingsStore.migrationKey)
        let updates = [
            StoredDataUpdate(to: 1) { store in
                guard isUpdate, AppSetting.skin.storedValue(in: store) == nil else { return }
                AppSetting.skin.store(.flat, in: store)
            }
        ]
        StoredDataUpdate.run(updates, in: store)
    }
}
