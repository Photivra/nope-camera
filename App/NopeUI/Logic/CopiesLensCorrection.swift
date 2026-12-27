import NopeCore

// The Lens Correction switch of the HEIF and JPEG Copies page (the maintainer's decision of
// 2026-12-27: offered, off by default, labeled as processing). App logic under the coverage gate
// (App/NopeUI/Logic/).

/// What the Lens Correction switch on the HEIF and JPEG Copies page reads and writes.
///
/// The switch is the person's choice in `DevelopedFileOptions.lensCorrection`. On, it holds
/// `true`, and the package develops each copy with the camera's lens correction data, where the
/// camera gives any. Off, it holds `nil`, the package's own default, so the copies follow the
/// app's develop options (`DevelopmentConfig.options.lensCorrection`, off) and the file options
/// equal `DevelopedFileOptions()`'s again. The RAW is never changed either way.
enum CopiesLensCorrection {
    /// Whether the switch is on.
    ///
    /// - Parameter options: The file options the settings hold.
    /// - Returns: `true` only when the person turned lens correction on; `false` for no choice
    ///   and for a stored "off".
    static func isOn(in options: DevelopedFileOptions) -> Bool {
        options.lensCorrection == true
    }

    /// The file options after the switch is moved.
    ///
    /// - Parameters:
    ///   - isOn: Where the switch is now.
    ///   - options: The file options the settings hold.
    /// - Returns: `options` with lens correction chosen, or with no choice when the switch is
    ///   off; every other option is kept.
    static func setting(_ isOn: Bool, in options: DevelopedFileOptions) -> DevelopedFileOptions {
        var changed = options
        changed.lensCorrection = isOn ? true : nil
        return changed
    }
}
