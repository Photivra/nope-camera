import Foundation

/// What the Last Photo viewer keeps of the session's photos, and at what size (decision 211, item
/// A16): the records, the compressed previews, the saved files held for sharing, the thumbnail
/// and the previews' JPEG quality.
///
/// Stability: stable since 1.2.
///
/// There is no default (decision 209): an app passes its limits to ``NopeConfiguration`` and to
/// ``PhotoSaver``; ``CameraModel`` gives its ``SessionPhotos`` the limits of the saver it is
/// given. The app also makes its thumbnailer and previewer with ``thumbnailPixelSize``,
/// ``previewMaximumPixelSize`` and ``previewQuality`` (`ImageIOThumbnailer` and
/// `ImageIOPreviewer` in NopeDevelop).
///
/// What stays fixed whatever an app passes (AGENTS.md, "Photos never linger"): previews and held
/// files are in memory only, never on disk, and are released on a memory warning and when the app
/// leaves the foreground (``SessionPhotos/releasePreviews()``).
///
/// Each value is kept within its bounds when the limits are made: a value below them is read as
/// the lowest, above them as the highest; a quality that is not a number is read as the lowest.
/// The bounds are the package's choice, not measured limits: each keeps the viewer working (at
/// least one record, one preview, a picture a screen can show) and the memory it holds bounded.
public struct ViewerLimits: Equatable, Sendable {
    /// The records kept: 1 to 1000. Each holds a thumbnail and the photo's details; the oldest go
    /// first.
    public static let maximumRecordsRange = 1...1000

    /// The newest photos that keep a preview: 1 to 100.
    public static let maximumPreviewsRange = 1...100

    /// A preview's longest side, in pixels: 256 to 8192. 8192 is twice the 4032-pixel width of
    /// the photos the package's capture takes.
    public static let previewMaximumPixelSizeRange = 256...8192

    /// The bytes of saved files held for sharing: 0 (no files held) to 1 GiB
    /// (1,073,741,824 bytes).
    public static let maximumHeldFileBytesRange = 0...1_073_741_824

    /// The thumbnail's longest side, in pixels: 32 to 1024.
    public static let thumbnailPixelSizeRange = 32...1024

    /// The previews' JPEG quality (`kCGImageDestinationLossyCompressionQuality`): 0.1 to 1.
    public static let previewQualityRange = 0.1...1.0

    /// How many records are kept.
    public let maximumRecords: Int
    /// How many of the newest photos keep a preview.
    public let maximumPreviews: Int
    /// The longest side of a preview, in pixels.
    public let previewMaximumPixelSize: Int
    /// The most bytes of saved files held for sharing at once; files larger than this on their
    /// own are not held.
    public let maximumHeldFileBytes: Int
    /// The longest side of the last-photo thumbnail, in pixels.
    public let thumbnailPixelSize: Int
    /// The previews' JPEG quality, from 0.1 to 1.
    public let previewQuality: Double

    /// Creates limits. Every argument is required: the package chooses none.
    ///
    /// - Parameters:
    ///   - maximumRecords: Records kept, within ``maximumRecordsRange``.
    ///   - maximumPreviews: Newest photos with a preview, within ``maximumPreviewsRange``.
    ///   - previewMaximumPixelSize: A preview's longest side, in pixels, within
    ///     ``previewMaximumPixelSizeRange``.
    ///   - maximumHeldFileBytes: Bytes of files held for sharing, within
    ///     ``maximumHeldFileBytesRange``.
    ///   - thumbnailPixelSize: The thumbnail's longest side, in pixels, within
    ///     ``thumbnailPixelSizeRange``.
    ///   - previewQuality: The previews' JPEG quality, within ``previewQualityRange``.
    public init(
        maximumRecords: Int, maximumPreviews: Int, previewMaximumPixelSize: Int, maximumHeldFileBytes: Int,
        thumbnailPixelSize: Int, previewQuality: Double
    ) {
        self.maximumRecords = Self.clamped(maximumRecords, to: Self.maximumRecordsRange)
        self.maximumPreviews = Self.clamped(maximumPreviews, to: Self.maximumPreviewsRange)
        self.previewMaximumPixelSize = Self.clamped(previewMaximumPixelSize, to: Self.previewMaximumPixelSizeRange)
        self.maximumHeldFileBytes = Self.clamped(maximumHeldFileBytes, to: Self.maximumHeldFileBytesRange)
        self.thumbnailPixelSize = Self.clamped(thumbnailPixelSize, to: Self.thumbnailPixelSizeRange)
        self.previewQuality = DevelopmentOptions.clamped(previewQuality, to: Self.previewQualityRange)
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
