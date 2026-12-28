import NopeCore

// The files Photivra Nope Camera makes beside the photo itself, and what it keeps of them in
// memory (decisions 211, items A15 and A16, and 212): the copies' compression, bit depth and
// size, the
// DNG's preview for file browsers, and the Last Photo viewer's records, previews, thumbnails and
// the files held for sharing. Privacy rule (AGENTS.md, "Photos never linger"): whatever the
// limits, previews and held files stay in memory only and are released on a memory warning and
// when the app leaves the foreground; the package keeps that fixed. docs/PRIVACY.md states these
// values as this app's.

/// Photivra Nope Camera's file and viewer configuration.
enum FilesConfig {
    /// One JPEG preview per DNG, at most 1024 pixels on its longest side (768 when no quality fits
    /// at 1024), the design's size for file browsers (docs/design/release-1.1.md, sections 19 and
    /// 40), and 1,048,576 bytes (1 MiB). The budget was 300,000 bytes in 1.1.0; the maintainer
    /// raised it to about 1 MB on 2026-12-19 so the preview is saved at quality 1.0 (provisional
    /// until device check 19 measures previews from real RAWs). For another app: `.none` for no preview, or another size within
    /// `DNGPreviewOptions`'s bounds.
    ///
    /// Its JPEG is encoded at quality 1.0 (the maintainer's decision of 2026-12-19, "Yes max
    /// everywhere in app"). A 1024-pixel JPEG of a detailed picture at 1.0 measured from about
    /// 320,000 to 930,000 bytes on a Mac (docs/plans/notes-1.2/DB-UD.md, "Maximum quality"), within
    /// the budget. 0.8, 0.6 and 0.4, 1.1.0's qualities, follow only for a picture that still
    /// doesn't fit, so the budget always holds.
    static let dngPreview = DNGPreviewOptions.jpeg(
        longestSide: 1024, maximumByteCount: 1_048_576, qualities: [1.0, 0.8, 0.6, 0.4])

    /// The compression of every HEIF and JPEG copy developed from the RAW: maximum quality, 1.0
    /// (the maintainer's decision of 2026-12-19, "Remove the compression choices. Always max
    /// quality"). The app offers no compression choice, and a lower one saved in the settings or a
    /// preset before that decision is ignored (``withCopyQuality(_:)``). 1.1.0's defaults were the
    /// system encoder's own quality for HEIF and 1.0 for JPEG, so HEIF copies are now larger.
    /// For another app: any `CompressionQuality`, or let the person choose by passing the save
    /// settings unchanged.
    static let copyQuality = CompressionQuality.maximum

    /// The bits per color channel of every HEIF copy: 10 (the maintainer's decision of 2026-12-22,
    /// "10bit only. No option"), 1.1.0's default. The app offers no choice, and an 8-bit one saved
    /// in the settings or a preset before that decision is ignored (``withCopyQuality(_:)``). A
    /// JPEG copy is always 8-bit, the only depth ImageIO writes for it. For another app: any
    /// `HEIFBitDepth`, or the person's choice, as for ``copyQuality``.
    static let heifBitDepth = HEIFBitDepth.ten

    /// The size of both copies: the RAW's own width and height (the maintainer's decision of
    /// 2026-12-28, "Only save full size. Remove option"), 1.2.0's default. The app offers no
    /// choice, and a smaller one saved in the settings or a preset before that decision is ignored
    /// (``withCopyQuality(_:)``). For another app: any `OutputSize`, or the person's choice, as for
    /// ``copyQuality``.
    static let copySize = OutputSize.full

    /// The save settings the camera uses: the person's, with both copies' compression set to
    /// ``copyQuality``, their size to ``copySize`` and the HEIF's bit depth to ``heifBitDepth``. Nothing
    /// else changes; whatever the store holds still decodes and is kept, so an older setting or
    /// preset opens as before.
    ///
    /// - Parameter save: The save settings the person's settings hold.
    /// - Returns: The same settings with the HEIF and JPEG compression at ``copyQuality``, both
    ///   copies at ``copySize`` and the HEIF at ``heifBitDepth``.
    static func withCopyQuality(_ save: SaveSettings) -> SaveSettings {
        var adjusted = save
        var options = adjusted.fileOptions
        options.heifQuality = copyQuality
        options.jpegQuality = copyQuality
        options.heifBitDepth = heifBitDepth
        options.size = copySize
        adjusted.fileOptions = options
        return adjusted
    }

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
    ///   viewer's zoom, to be checked on a device (docs/TESTING.md). It stays 0.9 under the
    ///   maintainer's decision of 2026-12-19 on maximum quality, which covers the files the app
    ///   saves: a preview is never saved, and at 1.0 a 3072-pixel preview measured 4 to 9 times the
    ///   bytes of 0.9 on a Mac, held for up to 20 photos (docs/plans/notes-1.2/DB-UD.md, "Maximum
    ///   quality").
    static let viewer = ViewerLimits(
        maximumRecords: 100, maximumPreviews: 20, previewMaximumPixelSize: 3072, maximumHeldFileBytes: 134_217_728,
        thumbnailPixelSize: 156, previewQuality: 0.9)
}
