import NopeCore

// What a saved photo may carry, which details come on when the person turns off Remove All
// Optional Details, and the text written in place of a hidden camera model (decisions 201, 209,
// 211 and 212). Privacy rule (AGENTS.md, "Metadata is allowlisted and verified"): the package
// builds each file's metadata from this policy and reads the file back against it. docs/PRIVACY.md documents MetadataPolicy.documented; an app that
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

    /// The texts written in the app's words (decision 211, item A14): "Generic camera", the
    /// DNG's `UniqueCameraModel` when the person hides the exact camera model, as in 1.1.0
    /// (docs/PRIVACY.md). For another app: any non-empty printable ASCII text that names no
    /// device; the package refuses any other, and this app's unit tests would stop at it.
    static let text = MetadataTextOptions(genericCameraModel: "Generic camera")!
}
