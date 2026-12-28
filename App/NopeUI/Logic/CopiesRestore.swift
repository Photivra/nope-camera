import NopeCore

// When the HEIF and JPEG Copies page offers Restore Defaults (the maintainer's decision of
// 2026-12-19, "Remove the compression choices. Always max quality"). App logic under the coverage
// gate (App/NopeUI/Logic/).

/// Whether Restore Defaults is offered on the HEIF and JPEG Copies page: only while an option the
/// page shows (Lens Correction or color space) is not at its default.
///
/// The page has no compression, bit depth or size choice, and the app saves every copy at its own
/// quality and size and every HEIF at its own bit depth (`FilesConfig.copyQuality`,
/// `FilesConfig.copySize` and `FilesConfig.heifBitDepth`), so one saved before the choice was removed,
/// in the settings or a preset, is not shown and doesn't make the button appear. It still
/// decodes, and Restore Defaults, when it is offered for another option, clears it with the rest.
enum CopiesRestore {
    /// Whether Restore Defaults is offered.
    ///
    /// - Parameter options: The file options the settings hold.
    /// - Returns: `true` when Lens Correction is on (``CopiesLensCorrection``), or the color space
    ///   differs from `DevelopedFileOptions()`'s; the compression, the HEIF bit depth and the size
    ///   are not compared.
    static func isOffered(for options: DevelopedFileOptions) -> Bool {
        CopiesLensCorrection.isOn(in: options) || options.colorSpace != DevelopedFileOptions().colorSpace
    }
}
