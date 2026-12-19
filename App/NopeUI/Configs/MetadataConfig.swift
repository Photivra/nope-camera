import NopeCore

// What a saved photo may carry, and which details come on when the person turns off Remove All
// Optional Details (decisions 201, 209 and 212). Privacy rule (AGENTS.md, "Metadata is
// allowlisted and verified"): the package builds each file's metadata from this policy and reads
// the file back against it. docs/PRIVACY.md documents MetadataPolicy.documented; an app that
// passes another policy documents its own.

/// Photivra Nope Camera's metadata choices.
enum MetadataConfig {
    /// The fields a file may carry: the documented allowlist (`MetadataField.catalog`,
    /// docs/PRIVACY.md), as in 1.1.0. For another app: another `MetadataPolicy`, which is then
    /// that app's allowlist to document.
    static let policy = MetadataPolicy.documented

    /// The details that come on when the person turns off Remove All Optional Details: the
    /// "Default" column of docs/PRIVACY.md, 1.1.0's seven. Location, sub-second time, the time
    /// zone, the system version, the maker notes and the name and copyright stay off. For another
    /// app: any set of `MetadataItem`s.
    static let itemsOnWhenCustomizing: Set<MetadataItem> = [
        .dateAndTime, .cameraMakeAndModel, .lensMakeAndModel, .exactCameraModel, .lensCorrections,
        .exposureSettings, .appNameAndVersion,
    ]
}
