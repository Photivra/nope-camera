import Foundation

/// The metadata a saved file may carry: the fields, and for each one whether it is always written
/// (locked) or which of the person's switches allow it (issue #206, part 4; decision 201).
///
/// Privacy rule (AGENTS.md, "Metadata is allowlisted and verified"): the policy is the allowlist.
/// ``MetadataPlan`` builds a file's metadata from it and reads the file back against it; a tag
/// outside it is removed, or the photo is not saved. That method is fixed whatever the policy
/// holds.
///
/// What a policy changes: which fields a file may carry, and the switch each one belongs to. A
/// policy can add a field (``MetadataField/init(_:_:_:_:_:_:)``), leave one out, or move one to
/// another switch. What stays fixed in ``MetadataPlan``: the container blocks of JPEG and HEIF, the
/// keys ImageIO derives from the image, the tags the DNG standard requires and the four TIFF
/// fields a DNG always has (``MetadataPlan/requiredRAWTIFFFields``), the preview rules, the XMP
/// mirrors, the text rules for `Software`, the generic camera model, the name and the copyright,
/// and the Content Credentials tag and blocks. A policy that leaves out a field the DNG standard
/// requires (`UniqueCameraModel`, the color filter pattern, the DNG version, the color matrix)
/// makes every DNG fail the read-back, so no DNG is saved.
///
/// ``standard`` is ``MetadataField/catalog``, the allowlist documented in `docs/PRIVACY.md`. An
/// app that passes another policy states its own allowlist.
public struct MetadataPolicy: Equatable, Sendable {
    /// The fields, in the order they are written. A lookup by tag number finds the first field
    /// with that number.
    public var fields: [MetadataField]

    /// Creates a policy.
    ///
    /// - Parameter fields: The fields a file may carry, in the order they are written.
    public init(fields: [MetadataField]) {
        self.fields = fields
    }

    /// This package's allowlist: ``MetadataField/catalog``, documented in `docs/PRIVACY.md`.
    public static let standard = MetadataPolicy(fields: MetadataField.catalog)
}
