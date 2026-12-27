import Foundation
import NopeCore

// The package has no default configuration (decision 209). The app's unit tests load settings
// with Photivra Nope Camera's own configuration, `NopeConfiguration.app`, so each test that
// predates the change keeps testing what the app shows.

extension NopeSettings {
    /// Loads the settings from a `UserDefaults` with the app's configuration, as the package's
    /// removed `init(defaults:)` did with its default one, which was the same.
    ///
    /// - Parameter defaults: The store to read and write.
    convenience init(defaults: UserDefaults) {
        self.init(store: UserDefaultsSettingsStore(defaults), configuration: .app)
    }
}
