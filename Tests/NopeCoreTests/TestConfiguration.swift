import Foundation

@testable import NopeCore

// The package has no default configuration (decision 209): every app passes its own. The tests
// pass this one, Photivra Nope Camera's 1.1.0 values written out, so each test that predates the
// change keeps asserting the same output. The app's own values are pinned against these in
// App/NopeAppUnitTests/AppConfigurationTests.swift.

/// The values the package's tests configure.
enum TestConfiguration {
    /// The details 1.1.0 turns on when "Remove all optional details" is turned off: the "Default"
    /// column of `docs/PRIVACY.md`.
    static let itemsOnWhenCustomizing: Set<MetadataItem> = [
        .dateAndTime, .cameraMakeAndModel, .lensMakeAndModel, .exactCameraModel, .lensCorrections,
        .exposureSettings, .appNameAndVersion,
    ]
}

extension NopeConfiguration {
    /// The tests' configuration: the documented policy, no factory values (every setting has the
    /// package's built-in value), full auto on the default lens, and 1.1.0's details on when
    /// customizing.
    static let test = NopeConfiguration(
        metadataPolicy: .documented, factorySettings: .empty, factoryCamera: .factory,
        itemsOnWhenCustomizing: TestConfiguration.itemsOnWhenCustomizing)
}

extension NopeSettings {
    /// Loads the settings from a `UserDefaults` with the tests' configuration, as the removed
    /// `init(defaults:)` did with the package's.
    ///
    /// - Parameter defaults: The store to read and write.
    convenience init(defaults: UserDefaults) {
        self.init(store: UserDefaultsSettingsStore(defaults), configuration: .test)
    }
}

extension MetadataSettings {
    /// Turns "Remove all optional details" on or off with the tests' details on when customizing.
    ///
    /// - Parameter isOn: `true` turns every item off; `false` turns on 1.1.0's details.
    mutating func setRemovesAllOptionalDetails(_ isOn: Bool) {
        setRemovesAllOptionalDetails(isOn, customizing: TestConfiguration.itemsOnWhenCustomizing)
    }
}
