import NopeCore

// When the HEIF and JPEG Copies page offers Restore Defaults (the maintainer's decision of
// 2026-12-19, "Remove the compression choices. Always max quality"). App logic under the coverage
// gate (App/NopeUI/Logic/).

/// Whether Restore Defaults is offered on the HEIF and JPEG Copies page: only while an option the
/// page shows (Lens Correction, color space or copy size) is not at its default.
///
/// The page has no compression or bit depth choice, and the app saves every copy at its own
/// quality and every HEIF at its own bit depth (`FilesConfig.copyQuality` and
/// `FilesConfig.heifBitDepth`), so a compression or bit depth saved before the choice was removed,
/// in the settings or a preset, is not shown and doesn't make the button appear. It still
/// decodes, and Restore Defaults, when it is offered for another option, clears it with the rest.
enum CopiesRestore {
    /// Whether Restore Defaults is offered.
    ///
    /// - Parameter options: The file options the settings hold.
    /// - Returns: `true` when Lens Correction is on (``CopiesLensCorrection``), or the color space
    ///   or copy size differs from `DevelopedFileOptions()`'s; the compression and the HEIF bit
    ///   depth are not compared.
    static func isOffered(for options: DevelopedFileOptions) -> Bool {
        let defaults = DevelopedFileOptions()
        return CopiesLensCorrection.isOn(in: options) || options.colorSpace != defaults.colorSpace || options.size != defaults.size
    }
}
