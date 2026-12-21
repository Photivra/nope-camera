import NopeCore

// How Photivra Nope Camera offers picture styles: the person's own .cube tables, applied to the
// HEIF and JPEG copies only when the person chooses one (issue #362, plan
// docs/plans/1.2.0-picture-styles.md). The app bundles no table of its own (decision PS11).

/// Photivra Nope Camera's picture style options.
enum PictureStylesConfig {
    /// The most styles the library holds (decision PS5).
    static let capacity = 25

    /// Tables are applied in sRGB, the color space nearly every .cube file is made for, and
    /// colors outside sRGB are clipped in the styled copy only (decision PS25). The RAW and an
    /// unmodified copy keep every color.
    static let rendering = PictureStyleRenderingOptions(tableSpace: .sRGB)

    /// Whether the camera shows a short hint when the person swipes and has no style turned on
    /// (decision PS19). Another app can turn it off here.
    static let showsNoStyleHint = true

    /// The folder's name, inside the app's Application Support folder, where the styles are
    /// kept. Never shared with the Lock Screen camera (decision PS22).
    static let folderName = "Picture Styles"
}
