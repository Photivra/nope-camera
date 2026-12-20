import NopeCore

/// Photivra Nope Camera's 1.1.0 file values, written out here so the tests prove that passing
/// them through the package's configuration changes no byte (decision 211, items A14 to A16). The
/// app's own values are pinned against the same literals in
/// App/NopeAppUnitTests/AppConfigurationTests.swift.
enum TestConfiguration {
    /// The generic camera model's text in 1.1.0, "Generic camera".
    static let metadataText = MetadataTextOptions(genericCameraModel: "Generic camera")!

    /// The DNG preview in 1.1.0: a JPEG of at most 1024 pixels and 300,000 bytes, at the first of
    /// qualities 0.8, 0.6 and 0.4 that fits.
    static let dngPreview = DNGPreviewOptions.jpeg(longestSide: 1024, maximumByteCount: 300_000, qualities: [0.8, 0.6, 0.4])

    /// 1.1.0's preview size, as the writer and the verifier take it.
    static var previewJPEG: DNGPreviewOptions.JPEG { dngPreview.jpeg! }

    /// The viewer's limits in 1.1.0: 100 records, 20 previews of at most 3072 pixels, 128 MiB of
    /// held files, a 156-pixel thumbnail and a preview quality of 0.9.
    static let viewer = ViewerLimits(
        maximumRecords: 100, maximumPreviews: 20, previewMaximumPixelSize: 3072, maximumHeldFileBytes: 134_217_728,
        thumbnailPixelSize: 156, previewQuality: 0.9)

    /// A second set of limits, inside the bounds, for the tests that show the limits are the
    /// app's.
    static let secondViewer = ViewerLimits(
        maximumRecords: 3, maximumPreviews: 2, previewMaximumPixelSize: 1024, maximumHeldFileBytes: 1000,
        thumbnailPixelSize: 64, previewQuality: 0.5)
}
