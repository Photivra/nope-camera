import NopeCore

// When the HEIF and JPEG Copies page offers Restore Defaults (the maintainer's decision of
// 2026-12-19, "Remove the compression choices. Always max quality"). App logic under the coverage
// gate (App/NopeUI/Logic/).

/// Whether Restore Defaults is offered on the HEIF and JPEG Copies page: only while an option the
/// page shows (HEIF bit depth, color space or copy size) is not at its default.
///
/// The page has no compression choice, and the app saves every copy at its own quality
/// (`FilesConfig.copyQuality`), so a compression saved before the choice was removed, in the
/// settings or a preset, is not shown and doesn't make the button appear. It still decodes, and
/// Restore Defaults, when it is offered for another option, clears it with the rest.
enum CopiesRestore {
    /// Whether Restore Defaults is offered.
    ///
    /// - Parameter options: The file options the settings hold.
    /// - Returns: `true` when the HEIF bit depth, color space or copy size differs from
    ///   `DevelopedFileOptions()`'s; the compression is not compared.
    static func isOffered(for options: DevelopedFileOptions) -> Bool {
        let defaults = DevelopedFileOptions()
        return options.heifBitDepth != defaults.heifBitDepth || options.colorSpace != defaults.colorSpace
            || options.size != defaults.size
    }
}
