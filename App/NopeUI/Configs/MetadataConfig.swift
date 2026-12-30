import NopeCore

// What a saved photo may carry, which details come on when the person turns off Remove All
// Optional Details, and the text written in place of a hidden camera model (decisions 201, 209,
// 211 and 212). Privacy rule (AGENTS.md, "Metadata is allowlisted and verified"): the package
// builds each file's metadata from this policy and reads the file back against it. docs/PRIVACY.md documents MetadataPolicy.documented; an app that
// passes another policy documents its own.

    /// What happens to a photo or a video whose file holds an entry the policy doesn't name: it is
    /// kept, as iOS wrote it, and marked "Not recognized" in What's in This Photo and What's in This
    /// Video, with a note after saving (the maintainer's decision of 2026-12-30). An entry the
    /// policy blocks still fails the file.
    static let unrecognizedEntries = UnrecognizedEntries.kept

    /// What happens to a video that still holds an entry the policy blocks, after the copy that
    /// was to remove it couldn't be made: the person is told what it holds and chooses to keep or
    /// delete it (the maintainer's decision of 2026-12-30). A photo with such an entry is not saved.
    static let blockedEntriesInVideo = BlockedEntries.asked

/// Photivra Nope Camera's metadata choices.
enum MetadataConfig {
    /// The fields a file may carry: the documented allowlist (`MetadataField.catalog`,
    /// docs/PRIVACY.md), as in 1.1.0. For another app: another `MetadataPolicy`, which is then
    /// that app's allowlist to document.
    static let policy: MetadataPolicy = {
        var policy = MetadataPolicy.documented
        policy.unrecognizedEntries = MetadataConfig.unrecognizedEntries
        return policy
    }()

    /// The details that come on when the person turns off Remove All Optional Details: none
    /// (the maintainer's decision of 2026-12-21: the least metadata by default, and the person
    /// turns on each detail they want). Until 1.2 it was 1.1.0's seven. For another app: any set
    /// of `MetadataItem`s.
    static let itemsOnWhenCustomizing: Set<MetadataItem> = []

    /// The details with a switch of their own, outside Remove All Optional Details: Lens
    /// Correction Instructions (the maintainer's decision of 2026-12-21) and Noise Data (the
    /// maintainer's decision of 2026-12-24), which every DNG held before it had a switch. Privacy rule:
    /// Lens Correction Instructions starts off in `FactorySettingsConfig` (the decision of 2026-12-25),
    /// because the camera's values may be the same in every RAW from one device; Noise Data starts off
    /// there too (the decision of 2026-12-29: a detail a file opens without starts off). For another app: any set of `MetadataItem`s, or none.
    static let itemsOutsideRemoveAll: Set<MetadataItem> = [.lensCorrections, .noiseData]

    /// The texts written in the app's words (decision 211, item A14): "Generic camera", the
    /// DNG's `UniqueCameraModel` when the person hides the exact camera model, as in 1.1.0
    /// (docs/PRIVACY.md). For another app: any non-empty printable ASCII text that names no
    /// device; the package refuses any other, and this app's unit tests would stop at it.
    static let text = MetadataTextOptions(genericCameraModel: "Generic camera")!
}
