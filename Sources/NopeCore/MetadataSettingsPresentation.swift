import Foundation

extension MetadataItem {
    /// Whether settings offer a switch for the item: every item, since 1.3.
    ///
    /// Two need more than a switch. Turning Location on goes through
    /// ``LocationTagging/turnOn(in:)``, which asks for location access first. The name and
    /// copyright are written only when there is text: an interface shows a field for it, and stores
    /// it with ``NopeSettings/setCopyrightNotice(_:)``. An item added later may start as `false`,
    /// so interfaces show a switch only where this is `true`.
    public var isOfferedInSettings: Bool { true }

    /// The items whose switches settings show, in display order.
    public static var offeredInSettings: [MetadataItem] {
        allCases.filter(\.isOfferedInSettings)
    }
}

/// A metadata item every file keeps, because the photo can't be opened or shown correctly
/// without it.
///
/// Stability: stable since 1.2.
///
/// Each case is a row of the "Locked" table in `docs/PRIVACY.md`. None of them identify the
/// person or link their photos. Interfaces show them as locked, each with its explanation.
public enum LockedMetadataItem: String, CaseIterable, Sendable, Hashable {
    /// Image size, bit depth, compression and data layout.
    case imageLayout
    /// The color filter pattern: which pixels are red, green and blue.
    case colorFilterPattern
    /// Black and white levels.
    case blackAndWhiteLevels
    /// Color matrices and the as-shot white balance.
    case colorCalibration
    /// The DNG version.
    case dngVersion
    /// Orientation.
    case orientation
    /// The color profile of HEIF and JPEG files.
    case colorProfile
    /// The version numbers of HEIF and JPEG files, `ExifVersion` and `FlashpixVersion`: fixed
    /// values the photo file standard asks for. The one item a photo opens without.
    case versionNumbers
}
