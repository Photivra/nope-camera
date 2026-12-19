import NopeCore

// The app's product choices beside its brand: the metadata a photo may carry and the factory
// settings (issue #206, part 4; docs/plans/1.2.0-developer-base.md, decisions 201 and 202). Kept
// apart from Brand.swift so each file has one purpose. An app built on this package replaces it
// with its own.

extension NopeConfiguration {
    /// Photivra Nope Camera's configuration, every value written out (the package has no default;
    /// decision 209): the documented metadata policy (`MetadataField.catalog`, docs/PRIVACY.md),
    /// no factory settings of the app's own (every setting starts at the package's built-in value),
    /// the factory camera (full auto on the default lens), and the seven details that come on when
    /// Remove All Optional Details is turned off. So this app behaves, and writes its files,
    /// exactly as 1.1.0 did.
    static let app = NopeConfiguration(
        metadataPolicy: .documented,
        factorySettings: .empty,
        factoryCamera: .factory,
        itemsOnWhenCustomizing: [
            .dateAndTime, .cameraMakeAndModel, .lensMakeAndModel, .exactCameraModel, .lensCorrections,
            .exposureSettings, .appNameAndVersion,
        ])
}
