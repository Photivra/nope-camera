import NopeCore

// The files Photivra Nope Camera makes beside the photo itself, and what it keeps of them in
// memory (decisions 211, items A15 and A16, and 212): the DNG's preview for file browsers, and the
// Last Photo viewer's records, previews, thumbnails and the files held for sharing. Privacy rule
// (AGENTS.md, "Photos never linger"): whatever the limits, previews and held files stay in memory
// only and are released on a memory warning and when the app leaves the foreground; the package
// keeps that fixed. docs/PRIVACY.md states these values as this app's.

/// Photivra Nope Camera's file and viewer configuration.
enum FilesConfig {
    /// One JPEG preview per DNG, at most 1024 pixels on its longest side (768 when no quality fits
    /// at 1024) and 300,000 bytes, as in 1.1.0: the design's size for file browsers and its budget
    /// of about 300 KB (docs/design/release-1.1.md, sections 19 and 40; provisional until device
    /// check 19). For another app: `.none` for no preview, or another size within
    /// `DNGPreviewOptions`'s bounds.
    static let dngPreview = DNGPreviewOptions.jpeg(longestSide: 1024, maximumByteCount: 300_000)

    /// The Last Photo viewer's limits, as in 1.1.0. For another app: any values within
    /// `ViewerLimits`'s bounds.
    ///
    /// - 100 records: a long interval or astro series can save hundreds of photos, and each record
    ///   holds a thumbnail (about 73 KB at 156 pixels) and the photo's details, so they are bounded
    ///   too.
    /// - 20 previews (decision V6).
    /// - Previews of at most 3072 pixels: the viewer zooms from fit to the preview's own pixels,
    ///   and at least 2 × fit (decision V5). A 4:3 photo fitted on an iPhone is about 1600 to 1760
    ///   pixels on its long side, so 3072 reaches 1.75 to 1.9 × fit; the full 4032 pixels would cost
    ///   about 49 MB per decoded page, against 28 MB (Apple, "Human Interface Guidelines, Layout,
    ///   Specifications").
    /// - 128 MiB (134,217,728 bytes) of files held for sharing (decision 36 (a) of
    ///   docs/plans/1.1.0.md): the newest few 12 MP photos fit, a RAW pair included, and a 48 MP
    ///   DNG (about 100 MB) fits alone. Provisional until device check 15 measures memory with the
    ///   files held.
    /// - A 156-pixel thumbnail: the 52-point slot at 3× scale.
    /// - A preview quality of 0.9: an assumption that it shows no visible artifacts at the
    ///   viewer's zoom, to be checked on a device (docs/TESTING.md).
    static let viewer = ViewerLimits(
        maximumRecords: 100, maximumPreviews: 20, previewMaximumPixelSize: 3072, maximumHeldFileBytes: 134_217_728,
        thumbnailPixelSize: 156, previewQuality: 0.9)
}
