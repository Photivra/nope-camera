import Foundation

/// Whether a saved DNG gets a small JPEG preview for file browsers, and how large it may be
/// (issue #131; decision 211, item A15).
///
/// Stability: stable since 1.2.
///
/// There is no default (decision 209): an app passes its options to ``NopeConfiguration`` and to
/// ``PhotoSaver``, which gives them to every ``MetadataPlan`` it makes. The writer
/// (``DNGPreviewing``) makes the preview at the size the options give, and the read-back
/// (``MetadataVerifier``, through ``MetadataAllowlist/dngPreview``) checks it against the same
/// options, so a preview is still checked: with ``none`` any embedded picture fails the check,
/// and with ``jpeg(longestSide:maximumByteCount:qualities:)`` one larger than the options allow does.
///
/// What stays fixed whatever an app passes: the preview's structure (one picture, its tags, its
/// place under IFD0's `SubIFDs`) is ``DNGPreviewRules``'s, and the RAW image data stays the
/// camera's byte for byte, preview or not.
///
/// Each size and quality is kept within its bounds when the value is made: a value below them is
/// read as the lowest, above them as the highest, and a quality that is not a number as the
/// lowest. The bounds are the package's choice, not measured limits:
/// they keep a preview a thumbnail-sized picture, as DNG 1.7 (chapter 3) describes previews, and
/// keep the memory a save holds for it small.
public struct DNGPreviewOptions: Equatable, Sendable {
    /// The size of a JPEG preview.
    public struct JPEG: Equatable, Sendable {
        /// The preview's longest side, in pixels, within ``DNGPreviewOptions/longestSideRange``.
        public let longestSide: Int
        /// The most the preview's JPEG may take, in bytes, within
        /// ``DNGPreviewOptions/maximumByteCountRange``.
        public let maximumByteCount: Int
        /// The JPEG qualities the writer tries in turn at each size
        /// (`kCGImageDestinationLossyCompressionQuality`, each within
        /// ``DNGPreviewOptions/qualityRange``), until one fits ``maximumByteCount``. Never empty.
        public let qualities: [Double]

        /// Creates the size. Internal: an app makes one through
        /// ``DNGPreviewOptions/jpeg(longestSide:maximumByteCount:qualities:)``, which keeps every
        /// value in its range.
        ///
        /// - Parameters:
        ///   - longestSide: The longest side, in pixels, already in its range.
        ///   - maximumByteCount: The byte budget, already in its range.
        ///   - qualities: The qualities, at least one, each already in its range.
        init(longestSide: Int, maximumByteCount: Int, qualities: [Double]) {
            self.longestSide = longestSide
            self.maximumByteCount = maximumByteCount
            self.qualities = qualities
        }
    }

    /// The longest sides a preview may have, in pixels: 64 to 4096. 64 is about the smallest
    /// icon a file browser shows; 4096 is above the 4032-pixel width of the photos the package's
    /// capture takes, so a larger preview would be larger than the photo.
    public static let longestSideRange = 64...4096

    /// The byte budgets a preview may have: 16 KiB (16,384 bytes) to 4 MiB (4,194,304 bytes).
    /// The lower bound leaves room for a small JPEG's headers and tables; the upper one keeps the
    /// preview a small part of a DNG.
    public static let maximumByteCountRange = 16_384...4_194_304

    /// The JPEG qualities a preview may be encoded at: 0 to 1, the range Apple documents for
    /// `kCGImageDestinationLossyCompressionQuality`, where 1.0 is maximum image quality
    /// ([documentation](https://developer.apple.com/documentation/imageio/kcgimagedestinationlossycompressionquality)).
    public static let qualityRange = 0.0...1.0

    /// The JPEG preview's size, or `nil` for no preview.
    public let jpeg: JPEG?

    /// Creates options.
    ///
    /// - Parameter jpeg: The preview's size, or `nil` for none.
    private init(jpeg: JPEG?) {
        self.jpeg = jpeg
    }

    /// No preview: a saved DNG holds the camera's RAW only, and the read-back refuses any
    /// embedded picture.
    public static let none = DNGPreviewOptions(jpeg: nil)

    /// A JPEG preview of at most a size, encoded at the first of the app's qualities that fits
    /// the budget.
    ///
    /// The byte budget wins over the quality: when the first quality makes a JPEG larger than the
    /// budget, the writer tries the next, then the same qualities at three quarters of the side;
    /// when none fits, the DNG is saved without a preview.
    ///
    /// - Parameters:
    ///   - longestSide: The preview's longest side, in pixels; kept within ``longestSideRange``.
    ///     The writer tries this side first, then three quarters of it, when no JPEG quality
    ///     fits the budget.
    ///   - maximumByteCount: The most the JPEG may take, in bytes; kept within
    ///     ``maximumByteCountRange``.
    ///   - qualities: The JPEG qualities to try at each side, in order, each kept within
    ///     ``qualityRange``, such as `[1.0, 0.8]` for maximum quality where it fits the budget.
    /// - Returns: The options, or ``none`` when `qualities` is empty: with no quality to encode
    ///   at, no preview can be made.
    public static func jpeg(longestSide: Int, maximumByteCount: Int, qualities: [Double]) -> DNGPreviewOptions {
        guard !qualities.isEmpty else { return .none }
        return DNGPreviewOptions(
            jpeg: JPEG(
                longestSide: clamped(longestSide, to: longestSideRange),
                maximumByteCount: clamped(maximumByteCount, to: maximumByteCountRange),
                qualities: qualities.map { DevelopmentOptions.clamped($0, to: qualityRange) }))
    }

    /// A value kept in a range.
    ///
    /// - Parameters:
    ///   - value: The value.
    ///   - range: The range.
    /// - Returns: The value, or the nearer end of the range.
    static func clamped(_ value: Int, to range: ClosedRange<Int>) -> Int {
        min(max(value, range.lowerBound), range.upperBound)
    }
}
