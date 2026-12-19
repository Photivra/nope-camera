import Foundation

/// Whether a saved DNG gets a small JPEG preview for file browsers, and how large it may be
/// (issue #131; decision 211, item A15).
///
/// There is no default (decision 209): an app passes its options to ``NopeConfiguration`` and to
/// ``PhotoSaver``, which gives them to every ``MetadataPlan`` it makes. The writer
/// (``DNGPreviewing``) makes the preview at the size the options give, and the read-back
/// (``MetadataVerifier``, through ``MetadataAllowlist/dngPreview``) checks it against the same
/// options, so a preview is still checked: with ``none`` any embedded picture fails the check,
/// and with ``jpeg(longestSide:maximumByteCount:)`` one larger than the options allow does.
///
/// What stays fixed whatever an app passes: the preview's structure (one picture, its tags, its
/// place under IFD0's `SubIFDs`) is ``DNGPreviewRules``'s, and the RAW image data stays the
/// camera's byte for byte, preview or not.
///
/// Each size is kept within its bounds when the value is made: a value below them is read as the
/// lowest, above them as the highest. The bounds are the package's choice, not measured limits:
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

        /// Creates the size. Internal: an app makes one through
        /// ``DNGPreviewOptions/jpeg(longestSide:maximumByteCount:)``, which keeps both values in
        /// their ranges.
        ///
        /// - Parameters:
        ///   - longestSide: The longest side, in pixels, already in its range.
        ///   - maximumByteCount: The byte budget, already in its range.
        init(longestSide: Int, maximumByteCount: Int) {
            self.longestSide = longestSide
            self.maximumByteCount = maximumByteCount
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

    /// A JPEG preview of at most a size.
    ///
    /// - Parameters:
    ///   - longestSide: The preview's longest side, in pixels; kept within ``longestSideRange``.
    ///     The writer tries this side first, then three quarters of it, when no JPEG quality
    ///     fits the budget.
    ///   - maximumByteCount: The most the JPEG may take, in bytes; kept within
    ///     ``maximumByteCountRange``.
    /// - Returns: The options.
    public static func jpeg(longestSide: Int, maximumByteCount: Int) -> DNGPreviewOptions {
        DNGPreviewOptions(
            jpeg: JPEG(
                longestSide: clamped(longestSide, to: longestSideRange),
                maximumByteCount: clamped(maximumByteCount, to: maximumByteCountRange)))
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
