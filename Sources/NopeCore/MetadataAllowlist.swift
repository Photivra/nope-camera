import Foundation

/// Everything one file may carry: the exact tags, container blocks, XMP properties and ImageIO
/// keys, for one format and one set of switches.
///
/// Stability: stable since 1.2.
///
/// ``MetadataPlan/allowlist(for:signed:developSettings:)`` builds it; ``MetadataVerifier`` checks a read-back
/// file against it. Anything not listed fails the check (AGENTS.md, "Metadata is allowlisted
/// and verified, never blocklisted").
public struct MetadataAllowlist: Equatable, Sendable {
    /// A tag by directory and number.
    public struct TagID: Hashable, Sendable, CustomStringConvertible {
        /// The directory.
        public let directory: TIFFDirectory
        /// The tag number.
        public let tag: UInt16

        /// Creates a tag ID.
        ///
        /// - Parameters:
        ///   - directory: The directory.
        ///   - tag: The tag number.
        public init(_ directory: TIFFDirectory, _ tag: UInt16) {
            self.directory = directory
            self.tag = tag
        }

        /// The tag as `exif 0x829A`.
        public var description: String {
            "\(directory.rawValue) " + String(format: "0x%04X", tag)
        }
    }

    /// An XMP property by namespace URI and local name.
    public struct XMPName: Hashable, Sendable {
        /// The namespace URI.
        public let namespace: String
        /// The local name.
        public let name: String

        /// Creates an XMP name.
        ///
        /// - Parameters:
        ///   - namespace: The namespace URI.
        ///   - name: The local name.
        public init(_ namespace: String, _ name: String) {
            self.namespace = namespace
            self.name = name
        }
    }

    /// What an ASCII tag's value must be.
    public enum TextRule: Equatable, Sendable {
        /// Exactly this text.
        case exactly(String)
        /// Text that starts with this prefix.
        case prefix(String)
        /// Exactly one of these texts.
        case oneOf([String])
        /// Any text: the value is the system's own (for example the system version).
        case any
        /// A date with no date in it: empty, or at most ``blankDateMaximumLength`` characters
        /// that are each a blank or a colon. This is the Exif standard's form for an unknown date
        /// ("all the character spaces except colons filled with blank characters", Exif 2.32 and
        /// 3.0, `DateTime`) however the system pads or shortens it; the reader stops at the first
        /// NUL, so NUL padding passes too. Any digit or other character fails.
        case blankDate

        /// The length of an Exif date and time, `YYYY:MM:DD HH:MM:SS`, without its closing NUL
        /// (Exif 2.32, `DateTime`: 20 bytes with it).
        public static let blankDateMaximumLength = 19

        /// Whether a value follows the rule.
        ///
        /// - Parameter value: The tag's text, or `nil` if it isn't ASCII.
        /// - Returns: `true` if it follows the rule.
        public func accepts(_ value: String?) -> Bool {
            switch self {
            case .exactly(let expected): value == expected
            case .prefix(let prefix): value?.hasPrefix(prefix) == true
            case .oneOf(let values): value.map(values.contains) == true
            case .any: true
            case .blankDate:
                value.map { $0.count <= Self.blankDateMaximumLength && $0.allSatisfy { $0 == " " || $0 == ":" } } == true
            }
        }
    }

    /// The format the allowlist is for.
    public let format: PhotoFormat
    /// The tags that may appear.
    public let tags: Set<TagID>
    /// Directories whose every tag may appear (the GPS directory when location is on).
    public let wildcardDirectories: Set<TIFFDirectory>
    /// The container blocks that may appear (see ``JPEGReader`` and ``HEIFReader`` for names).
    public let blocks: Set<String>
    /// The XMP properties that may appear.
    public let xmpProperties: Set<XMPName>
    /// The ImageIO keys the read-back may report.
    public let imageIOKeys: Set<ImageIOKey>
    /// ImageIO sub-dictionaries whose every key may appear, such as `{GPS}` when location is on.
    public let wildcardImageIODictionaries: Set<String>
    /// Tags that must be present: for a DNG, the tags the DNG standard requires to open a Bayer
    /// RAW at all (DNG 1.7, chapter 4: `DNGVersion`, `UniqueCameraModel`, `ColorMatrix1`, and the
    /// CFA pattern tags), so a file AVFoundation wrote without them is rejected too.
    public let requiredTags: Set<TagID>
    /// Required values for ASCII tags, such as the generic `UniqueCameraModel`.
    public let textRules: [TagID: TextRule]
    /// The preview a DNG may hold (``DNGPreviewOptions``): with ``DNGPreviewOptions/none`` none,
    /// otherwise one that follows ``DNGPreviewRules`` within the options' size. Ignored for a HEIF
    /// or JPEG, which may hold none.
    public let dngPreview: DNGPreviewOptions
    /// The exact XMP packet a DNG must hold in IFD0's tag 700 (``DNGLookSettings/packet``), or
    /// `nil` for a file that may hold none: then the tag is refused like any other.
    public let developSettings: Data?
    /// Required values for XMP properties that mirror a tag: `CreatorTool` mirrors `Software`,
    /// and `dc:creator` and `dc:rights` mirror the artist and copyright. Other allowed XMP
    /// properties are dates.
    public let xmpTextRules: [XMPName: TextRule]
    /// Whether XMP dates may carry a fraction of a second.
    public let allowsSubSecondDates: Bool
    /// Whether XMP dates may carry a time zone.
    public let allowsTimeZoneDates: Bool

    /// Tags the file may hold only as one RATIONAL of 0/0, the DNG specification's "unknown"
    /// (``MetadataInventory/Tag/isUnknownRational``): iOS writes `NoiseReductionApplied` that way
    /// into every DNG, also while Noise Data is off, and such a tag holds no figure.
    public var unknownRationalTags: Set<TagID> = []
    /// The tags the app's policy knows (``MetadataPolicy/knownTags``): one of them in a file without
    /// being allowed is blocked, not unrecognized.
    public var knownTags: Set<TagID> = []
    /// The ImageIO properties of the policy's fields, which are known in the same way.
    public var knownImageIOKeys: Set<ImageIOKey> = []
    /// What happens to a file with an entry that is neither allowed nor known and blocked
    /// (``MetadataPolicy/unrecognizedEntries``).
    public var unrecognizedEntries: UnrecognizedEntries = .refused

    /// Creates an allowlist. ``MetadataPlan`` is the only producer in the app.
    ///
    /// - Parameters:
    ///   - format: The format.
    ///   - tags: The allowed tags.
    ///   - wildcardDirectories: Directories allowed as a whole.
    ///   - blocks: The allowed container blocks.
    ///   - xmpProperties: The allowed XMP properties.
    ///   - imageIOKeys: The allowed ImageIO keys.
    ///   - wildcardImageIODictionaries: ImageIO dictionaries allowed as a whole.
    ///   - requiredTags: Tags that must be present.
    ///   - textRules: Required ASCII values.
    ///   - dngPreview: The preview a DNG may hold.
    ///   - developSettings: The exact XMP packet a DNG must hold, or `nil` (the default) for none.
    ///   - xmpTextRules: Required values for XMP properties that mirror a tag.
    ///   - allowsSubSecondDates: Whether XMP dates may have a fraction.
    ///   - allowsTimeZoneDates: Whether XMP dates may have a time zone.
    public init(
        format: PhotoFormat, tags: Set<TagID>, wildcardDirectories: Set<TIFFDirectory>, blocks: Set<String>,
        xmpProperties: Set<XMPName>, imageIOKeys: Set<ImageIOKey>, wildcardImageIODictionaries: Set<String>,
        requiredTags: Set<TagID>, textRules: [TagID: TextRule], dngPreview: DNGPreviewOptions,
        developSettings: Data? = nil, xmpTextRules: [XMPName: TextRule], allowsSubSecondDates: Bool, allowsTimeZoneDates: Bool
    ) {
        self.format = format
        self.tags = tags
        self.wildcardDirectories = wildcardDirectories
        self.blocks = blocks
        self.xmpProperties = xmpProperties
        self.imageIOKeys = imageIOKeys
        self.wildcardImageIODictionaries = wildcardImageIODictionaries
        self.requiredTags = requiredTags
        self.textRules = textRules
        self.dngPreview = dngPreview
        self.developSettings = developSettings
        self.xmpTextRules = xmpTextRules
        self.allowsSubSecondDates = allowsSubSecondDates
        self.allowsTimeZoneDates = allowsTimeZoneDates
    }

    /// Whether a tag may appear.
    ///
    /// - Parameter id: The tag.
    public func allows(_ id: TagID) -> Bool {
        tags.contains(id) || wildcardDirectories.contains(id.directory)
    }

    /// Whether an ImageIO key may appear.
    ///
    /// - Parameter key: The key.
    public func allows(_ key: ImageIOKey) -> Bool {
        imageIOKeys.contains(key) || key.dictionary.map(wildcardImageIODictionaries.contains) == true
    }
}

/// What the one preview a DNG may hold must be (issue #131): a small JPEG picture for file
/// browsers, in a directory reached through IFD0's `SubIFDs`, with nothing of its own beyond what
/// describes the picture. Its size is the app's (``DNGPreviewOptions``, decision 211, item A15);
/// its structure, here, is the same for every app.
///
/// `NopeDevelop`'s `DNGPreviewWriter` writes exactly this; ``MetadataVerifier`` rejects anything
/// else (AGENTS.md, "Fail closed"), and the save then keeps the file without its preview
/// (``PhotoSaver``). Only a DNG may hold one.
@_spi(NopeInternals) public enum DNGPreviewRules {
    /// `NewSubFileType` 1: a reduced-resolution image (DNG 1.7, chapter 4, `NewSubFileType`).
    public static let newSubFileType = 1
    /// `Compression` 7: JPEG, each strip a complete JPEG stream (TIFF Technical Note 2).
    public static let compression = 7
    /// `PhotometricInterpretation` 6: YCbCr, what a baseline JPEG holds (TIFF 6.0, section 21).
    public static let photometricInterpretation = 6
    /// `SamplesPerPixel` 3 and `BitsPerSample` 8, 8, 8: an 8-bit color picture.
    public static let samplesPerPixel = 3
    /// `BitsPerSample`: 8 for each of the three samples.
    public static let bitsPerSample = [8, 8, 8]
    /// `PlanarConfiguration` 1: the samples of a pixel stored together (TIFF 6.0, section 8).
    public static let planarConfiguration = 1.0

    /// The values the preview directory's numeric tags must have, where the verifier checks
    /// them beyond ``MetadataInventory/EmbeddedPreview``'s fields.
    public static let tagValues: [MetadataAllowlist.TagID: [Double]] = [
        MetadataAllowlist.TagID(.subImage, 0x011C): [planarConfiguration],
    ]

    /// The segments the preview's JPEG may have: what the system encoder writes for a picture
    /// and nothing else (`JPEGReader` names; observed with ImageIO on macOS 27 and the iOS 27
    /// Simulator, `DNGPreviewTests`). No XMP, no thumbnail and nothing after the end of the image.
    public static let jpegBlocks: Set<String> = [
        "jpeg:APP0:JFIF", "jpeg:APP1:Exif", "jpeg:APP2:ICC", "jpeg:APP13:empty-IPTC", "jpeg:SOF", "jpeg:DHT",
        "jpeg:DQT", "jpeg:DRI", "jpeg:SOS", "jpeg:EOI",
    ]

    /// The tags the preview's JPEG may have in its EXIF segment: the EXIF pointer and the
    /// picture's own `ColorSpace`, `PixelXDimension` and `PixelYDimension`, which the system
    /// encoder writes for every JPEG. Nothing from the photo: no date, device, exposure or
    /// location.
    public static let jpegTags: Set<MetadataAllowlist.TagID> = [
        MetadataAllowlist.TagID(.primary, 0x8769), MetadataAllowlist.TagID(.exif, 0xA001),
        MetadataAllowlist.TagID(.exif, 0xA002), MetadataAllowlist.TagID(.exif, 0xA003),
    ]

    /// Why a preview isn't the one the app writes, or nothing when it is.
    ///
    /// - Parameters:
    ///   - preview: The preview the read-back found.
    ///   - jpeg: The size the app's ``DNGPreviewOptions`` allow.
    /// - Returns: One short reason per difference, in English for the developer's eyes only
    ///   (the person is told only that the preview wasn't kept).
    public static func problems(in preview: MetadataInventory.EmbeddedPreview, jpeg: DNGPreviewOptions.JPEG) -> [String] {
        var problems: [String] = []
        if preview.newSubFileType != newSubFileType { problems.append("not a reduced-resolution preview") }
        if preview.compression != compression { problems.append("not JPEG-compressed") }
        if preview.photometricInterpretation != photometricInterpretation { problems.append("not YCbCr") }
        if preview.samplesPerPixel != samplesPerPixel || preview.bitsPerSample != bitsPerSample {
            problems.append("not an 8-bit color picture")
        }
        if !hasAllowedSize(preview, longestSide: jpeg.longestSide) { problems.append("its size is missing or too large") }
        if preview.byteCount == 0 || preview.byteCount > jpeg.maximumByteCount {
            problems.append("its data is missing or too large")
        }
        guard let jpeg = preview.jpeg else { return problems + ["its JPEG can't be read"] }
        if preview.jfifThumbnailPixels > 0 { problems.append("a thumbnail inside its JPEG") }
        problems += jpeg.problems
        problems += jpeg.blocks.filter { !jpegBlocks.contains($0) }.map { "a JPEG block \($0)" }
        problems += jpeg.tags.map { MetadataAllowlist.TagID($0.directory, $0.tag) }.filter { !jpegTags.contains($0) }
            .map { "a JPEG tag \($0)" }
        problems += jpeg.xmpProperties.map { "a JPEG XMP property \($0.name)" }
        problems += exifProblems(in: jpeg, of: preview)
        return problems
    }

    /// The values the preview's JPEG states about itself in its EXIF segment that don't match
    /// the picture: a `ColorSpace` other than sRGB (1), or pixel dimensions other than the
    /// directory's. A tag left out is not a problem.
    ///
    /// - Parameters:
    ///   - jpeg: The JPEG's inventory.
    ///   - preview: The preview.
    /// - Returns: One reason per value that differs.
    static func exifProblems(in jpeg: MetadataInventory, of preview: MetadataInventory.EmbeddedPreview) -> [String] {
        let expected: [(UInt16, Double?)] = [
            (0xA001, 1), (0xA002, preview.width.map(Double.init)), (0xA003, preview.height.map(Double.init)),
        ]
        return expected.compactMap { tag, value in
            guard let found = jpeg.tags.first(where: { $0.directory == .exif && $0.tag == tag }),
                found.values != [value].compactMap({ $0 })
            else { return nil }
            return "a JPEG value exif \(String(format: "0x%04X", tag)) that doesn't match the picture"
        }
    }

    /// Whether a preview has both sides, each at least 1 pixel, and its longest side at most the
    /// app's.
    ///
    /// - Parameters:
    ///   - preview: The preview.
    ///   - longestSide: The longest side allowed, in pixels (``DNGPreviewOptions/JPEG/longestSide``).
    /// - Returns: `true` if its size is allowed.
    static func hasAllowedSize(_ preview: MetadataInventory.EmbeddedPreview, longestSide: Int) -> Bool {
        guard let width = preview.width, let height = preview.height else { return false }
        return min(width, height) > 0 && max(width, height) <= longestSide
    }
}
