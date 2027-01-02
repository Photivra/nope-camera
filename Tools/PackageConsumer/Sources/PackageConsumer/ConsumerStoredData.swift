import Foundation
import NopeCore

/// How often the app shows its tips: a type of the app's own, kept in one of its settings.
enum TipChoice: String, Codable {
    /// Every tip.
    case all
    /// No tip.
    case never
}

extension AppSetting where Value == TipChoice {
    /// Which tips the app shows. Presets include it and Factory Defaults resets it.
    static var tips: Self { Self(name: "tips", defaultValue: .all, scope: .withSettings) }
}

extension AppSetting where Value == Bool {
    /// The switch that `tips` replaced, read only by the update below.
    static var showsTips: Self { Self(name: "showsTips", defaultValue: true, scope: .withSettings) }

    /// Whether the person has seen the introduction. No preset or reset changes it.
    static var hasSeenIntroduction: Self { Self(name: "hasSeenIntroduction", defaultValue: false, scope: .onItsOwn) }
}

/// What an app built on the package keeps on the device, with plain imports only
/// (docs/STORED-DATA.md).
@MainActor
enum ConsumerStoredData {
    /// Every change the app has made to its stored data, one for each version that needed one.
    static let updates = [
        StoredDataUpdate(to: 1) { store in
            // A switch became a choice: whoever had turned tips off keeps them off.
            if AppSetting.showsTips.storedValue(in: store) == false {
                AppSetting.tips.store(.never, in: store)
            }
            store.removeValue(forKey: AppSetting.showsTips.key)
        }
    ]

    /// Opens the settings: the updates first, then the settings that read their result.
    static func openSettings(in store: any SettingsStoring) -> NopeSettings {
        StoredDataUpdate.run(updates, in: store)
        return NopeSettings(store: store, configuration: ConsumerConfiguration.configuration)
    }

    /// Changes one of the package's settings and two of the app's own.
    static func finishIntroduction(in settings: NopeSettings, showsTips: Bool) {
        settings.setNightMode(false)
        settings.setValue(showsTips ? .all : .never, of: .tips)
        settings.setValue(true, of: .hasSeenIntroduction)
    }

    /// Shows what another process, or the app's own store, changed.
    static func storeChangedElsewhere(settings: NopeSettings, presets: SettingsPresets) {
        settings.reload()
        presets.reload()
    }

    /// Opens the imported color tables, each kind in a folder of its own.
    static func openTables() -> (styles: PictureStyles, viewfinderTables: ViewfinderTables) {
        let folder = URL.applicationSupportDirectory
        return (
            PictureStyles(store: PictureStyleFileStore(folder: folder.appending(path: "Picture Styles")), capacity: 25),
            ViewfinderTables(store: PictureStyleFileStore(folder: folder.appending(path: "Viewfinder Tables")), capacity: 25)
        )
    }

    /// Deletes everything the app keeps: the tables, then every stored value.
    static func deleteEverything(
        in store: any SettingsStoring, settings: NopeSettings, presets: SettingsPresets, styles: PictureStyles,
        viewfinderTables: ViewfinderTables
    ) {
        for style in styles.library.styles { styles.delete(style.id) }
        for table in viewfinderTables.tables { viewfinderTables.delete(table.id) }
        for key in store.keys(withPrefix: "Nope") { store.removeValue(forKey: key) }
        settings.reload()
        presets.reload()
    }
}
