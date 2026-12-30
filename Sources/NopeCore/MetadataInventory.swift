import Foundation

/// A directory (IFD) of a TIFF structure: a DNG file, or the EXIF block inside a HEIF or JPEG.
///
/// Stability: stable since 1.2.
///
/// Tag numbers are only meaningful within their directory (GPS tags reuse low numbers), so the
/// allowlist and the read-back both name a tag by its directory and number. Directories follow
/// TIFF 6.0 (section 2), EXIF 3.0 (section 4.6) and DNG 1.7 (chapter 3).
public enum TIFFDirectory: String, CaseIterable, Codable, Hashable, Sendable {
    /// The first image directory (IFD0). In the app's DNG it holds the RAW image itself.
    case primary
    /// The EXIF directory, reached through tag `0x8769`.
    case exif
    /// The GPS directory, reached through tag `0x8825`.
    case gps
    /// The interoperability directory, reached through tag `0xA005`.
    case interoperability
    /// A directory reached through `SubIFDs` (`0x014A`), such as a second image in a DNG.
    case subImage
    /// A directory chained after IFD0 (IFD1 and later), such as an embedded thumbnail.
    case followingImage
}

/// Everything metadata-like that the read-back found in one file: every TIFF tag in every
/// directory, every container block (JPEG segment, HEIF box, item and property), and every
/// XMP property.
///
/// Stability: stable since 1.2.
///
/// ``MetadataFileReader`` builds it from the file's bytes; ``MetadataVerifier`` compares it with
/// the allowlist. Privacy: it holds the file's tag values only in memory, and a ``SavedPhoto``
/// keeps it for the "What's in your last photo" screen (issue #1); it is never logged.
public struct MetadataInventory: Equatable, Sendable {
    /// One TIFF tag found in a directory.
    public struct Tag: Hashable, Sendable {
        /// The directory the tag is in.
        public let directory: TIFFDirectory
        /// The tag number.
        public let tag: UInt16
        /// The value of an ASCII tag, without the trailing NUL, or `nil` for other types.
        public let text: String?
        /// The values of a numeric tag (BYTE, SHORT, LONG, RATIONAL and their signed forms), in
        /// file order, with each rational divided out; empty for other types, for a rational
        /// with a zero denominator, and for a tag with more than
        /// ``TIFFReader/maximumRecordedValues`` values. The "What's in this photo" details
        /// (``PhotoDetails``) read the exposure, size and levels from them.
        public let values: [Double]
        /// Whether the tag is exactly one RATIONAL of 0/0, the DNG specification's form for "this
        /// parameter is unknown" (DNG 1.7, `NoiseReductionApplied`). Such a tag holds no figure.
        public let isUnknownRational: Bool

        /// Creates a tag record.
        ///
        /// - Parameters:
        ///   - directory: The directory the tag is in.
        ///   - tag: The tag number.
        ///   - text: The ASCII value, or `nil`.
        ///   - values: The numeric values, or none.
        ///   - isUnknownRational: See ``isUnknownRational``.
        public init(
            directory: TIFFDirectory, tag: UInt16, text: String? = nil, values: [Double] = [], isUnknownRational: Bool = false
        ) {
            self.directory = directory
            self.tag = tag
            self.text = text
            self.values = values
            self.isUnknownRational = isUnknownRational
        }
    }

    /// One top-level XMP property (a child of `rdf:Description`, or one of its attributes).
    public struct XMPProperty: Hashable, Sendable {
        /// The namespace URI, such as `http://ns.adobe.com/photoshop/1.0/`.
        public let namespace: String
        /// The local name, such as `DateCreated`.
        public let name: String
        /// The property's text, trimmed; empty for a structure.
        public let value: String

        /// Creates an XMP property record.
        ///
        /// - Parameters:
        ///   - namespace: The namespace URI.
        ///   - name: The local name.
        ///   - value: The text value.
        public init(namespace: String, name: String, value: String) {
            self.namespace = namespace
            self.name = name
            self.value = value
        }
    }

    /// One picture a DNG holds in a directory reached through `SubIFDs` (`0x014A`): in the app's
    /// DNG, the small JPEG preview that file browsers show (issue #131). ``TIFFReader`` records one
    /// for every such directory of a DNG, whatever it holds, so ``MetadataVerifier`` can reject
    /// anything that isn't exactly the one preview the app writes.
    ///
    /// Privacy: it holds the preview's structure and the inventory of the JPEG's own segments
    /// and tags, never its pixels.
    public struct EmbeddedPreview: Equatable, Sendable {
        /// `NewSubFileType`: 1 for a reduced-resolution preview (DNG 1.7, chapter 4), 0 for a
        /// full-resolution image; `nil` when the directory has none.
        public let newSubFileType: Int?
        /// `ImageWidth`, in pixels, or `nil`.
        public let width: Int?
        /// `ImageLength`, in pixels, or `nil`.
        public let height: Int?
        /// `BitsPerSample`, one value per sample; empty when missing.
        public let bitsPerSample: [Int]
        /// `Compression`: 7 for JPEG (TIFF Technical Note 2; DNG 1.7, `Compression`), or `nil`.
        public let compression: Int?
        /// `PhotometricInterpretation`: 6 for YCbCr, or `nil`.
        public let photometricInterpretation: Int?
        /// `SamplesPerPixel`, or `nil`.
        public let samplesPerPixel: Int?
        /// The size of the directory's image data, in bytes: its strips added up; 0 when they
        /// can't be read.
        public let byteCount: Int
        /// The segments and tags of the JPEG the directory's single strip holds, read by
        /// ``JPEGReader``, or `nil` when the directory isn't JPEG-compressed, has more than one
        /// strip, or its strip lies outside the file.
        public let jpeg: MetadataInventory?
        /// The pixels of a thumbnail inside the JPEG's JFIF segment (its `Xthumbnail` ×
        /// `Ythumbnail`, JFIF 1.02): 0 when it holds none, as the system encoder writes it.
        public let jfifThumbnailPixels: Int

        /// Creates a preview record.
        ///
        /// - Parameters:
        ///   - newSubFileType: `NewSubFileType`, or `nil`.
        ///   - width: The width in pixels, or `nil`.
        ///   - height: The height in pixels, or `nil`.
        ///   - bitsPerSample: `BitsPerSample`, or none.
        ///   - compression: `Compression`, or `nil`.
        ///   - photometricInterpretation: `PhotometricInterpretation`, or `nil`.
        ///   - samplesPerPixel: `SamplesPerPixel`, or `nil`.
        ///   - byteCount: The image data's size in bytes.
        ///   - jpeg: The JPEG's inventory, or `nil`.
        ///   - jfifThumbnailPixels: The pixels of a JFIF thumbnail in the JPEG. Defaults to 0.
        public init(
            newSubFileType: Int?, width: Int?, height: Int?, bitsPerSample: [Int], compression: Int?,
            photometricInterpretation: Int?, samplesPerPixel: Int?, byteCount: Int, jpeg: MetadataInventory?,
            jfifThumbnailPixels: Int = 0
        ) {
            self.newSubFileType = newSubFileType
            self.width = width
            self.height = height
            self.bitsPerSample = bitsPerSample
            self.compression = compression
            self.photometricInterpretation = photometricInterpretation
            self.samplesPerPixel = samplesPerPixel
            self.byteCount = byteCount
            self.jpeg = jpeg
            self.jfifThumbnailPixels = jfifThumbnailPixels
        }

        /// The longest side, in pixels, or `nil` without both sides.
        public var longestSide: Int? {
            guard let width, let height else { return nil }
            return max(width, height)
        }
    }

    /// Every TIFF tag, in file order.
    public var tags: [Tag]

    /// Every container block, named like `jpeg:APP1:Exif` or `heif:item:hvc1`, in file order.
    public var blocks: [String]

    /// Every top-level XMP property, in file order.
    public var xmpProperties: [XMPProperty]

    /// Anything the reader couldn't read: a truncated directory, a loop, an unknown structure.
    /// The verifier rejects a file with any problem (fail closed).
    public var problems: [String]

    /// For a DNG, every picture in a directory reached through `SubIFDs`, in file order: the
    /// app's preview for file browsers, when the file has one (issue #131). Empty for HEIF and
    /// JPEG.
    public var previews: [EmbeddedPreview]

    /// Creates an inventory.
    ///
    /// - Parameters:
    ///   - tags: The TIFF tags.
    ///   - blocks: The container blocks.
    ///   - xmpProperties: The XMP properties.
    ///   - problems: What couldn't be read.
    ///   - previews: A DNG's embedded pictures. Defaults to none.
    public init(
        tags: [Tag] = [], blocks: [String] = [], xmpProperties: [XMPProperty] = [], problems: [String] = [],
        previews: [EmbeddedPreview] = []
    ) {
        self.tags = tags
        self.blocks = blocks
        self.xmpProperties = xmpProperties
        self.problems = problems
        self.previews = previews
    }

    /// Adds everything from another inventory, such as the EXIF block inside a HEIF.
    ///
    /// - Parameter other: The inventory to add.
    mutating func append(_ other: MetadataInventory) {
        tags += other.tags
        blocks += other.blocks
        xmpProperties += other.xmpProperties
        problems += other.problems
        previews += other.previews
    }
}
