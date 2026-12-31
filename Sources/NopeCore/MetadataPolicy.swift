import Foundation

/// The metadata a saved file may carry: the fields, and for each one whether it is always written
/// (locked) or which of the person's switches allow it (issue #206, part 4; decision 201).
///
/// Stability: stable since 1.2.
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
/// There is no default policy (decision 209, question 1 (a)): an app names one in its
/// ``NopeConfiguration``. ``documented`` is ``MetadataField/catalog``, the allowlist documented in
/// `docs/PRIVACY.md` and verified by the device tag check (`docs/TESTING.md`). An app that passes
/// another policy states its own allowlist, and a privacy statement about metadata is true only
/// for the policy the app passes.
public struct MetadataPolicy: Equatable, Sendable {
    /// The fields, in the order they are written. A lookup by tag number finds the first field
    /// with that number.
    public var fields: [MetadataField]
    /// The tags the policy knows and never saves, whatever the switches say: identifiers and other
    /// tags no field covers (``MetadataField/knownIdentifiers``). A tag of ``fields`` whose switch
    /// is off is blocked too, without being listed here, and so is every tag of the GPS directory.
    public var blockedTags: Set<MetadataAllowlist.TagID>
    /// What happens to a photo that holds an entry the policy doesn't name. A copy shared without
    /// details follows it too: the copy is built from the plan, so such an entry can only be one
    /// the system added while writing it.
    public var unrecognizedEntries: UnrecognizedEntries

    /// Creates a policy.
    ///
    /// - Parameters:
    ///   - fields: The fields a file may carry, in the order they are written.
    ///   - blockedTags: See ``blockedTags``.
    ///   - unrecognizedEntries: See ``unrecognizedEntries``. The built-in value refuses such a
    ///     photo, the most private choice.
    public init(
        fields: [MetadataField], blockedTags: Set<MetadataAllowlist.TagID> = MetadataField.knownIdentifiers,
        unrecognizedEntries: UnrecognizedEntries = .refused
    ) {
        self.fields = fields
        self.blockedTags = blockedTags
        self.unrecognizedEntries = unrecognizedEntries
    }

    /// The documented allowlist: ``MetadataField/catalog``, listed in `docs/PRIVACY.md`, with the
    /// switch of each field. Named by an app; nothing in the package chooses it on an app's behalf,
    /// except a capture request whose file is not kept (``CaptureRequest``).
    public static let documented = MetadataPolicy(fields: MetadataField.catalog)

    /// Every tag the policy knows: its fields' tags and ``blockedTags``.
    var knownTags: Set<MetadataAllowlist.TagID> {
        blockedTags.union(fields.map { MetadataAllowlist.TagID($0.directory, $0.tag) })
    }
}
