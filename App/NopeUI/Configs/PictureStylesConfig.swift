import NopeCore

// How Photivra Nope Camera offers picture styles, which its interface calls LUTs since 1.3.0: the person's own .cube tables, applied to the
// HEIF and JPEG copies, and kept in the RAW file as settings, only when the person chooses one (issue #362, plan
// docs/plans/1.2.0-picture-styles.md). The app bundles no table of its own (decision PS11).

/// Photivra Nope Camera's picture style options.
enum PictureStylesConfig {
    /// The most styles the library holds (decision PS5).
    static let capacity = 25

    /// Tables are applied in sRGB, the color space nearly every .cube file is made for, and
    /// colors outside sRGB are clipped in the styled copy or video only (decision PS25). The RAW and
    /// an unmodified copy or video keep every color.
    static let rendering = PictureStyleRenderingOptions(tableSpace: .sRGB)

    /// How a style is written into the DNG as develop settings a RAW editor applies when it opens
    /// the file (docs/research/dng-look-settings.md). The RAW image data is never changed. The two
    /// names are the file's content, as the generic camera model is (`MetadataConfig`), so they
    /// aren't translated.
    static let dngLook = DNGLookOptions(baseCurve: dngBaseCurve, groupName: "LUTs", genericName: "LUT")

    /// The correction in front of the style's table in the DNG: it takes the RAW editor's default
    /// rendering to this app's development, which has no tone curve, so the RAW opens close to the
    /// styled copy. One curve for the three channels: the outputs, in sRGB-encoded values, at 33
    /// equally spaced inputs from 0 to 1, fitted on five photos
    /// (docs/research/dng-look-settings.md, "The base curve"). It isn't used while Tone
    /// Curve with LUTs is on.
    static let dngBaseCurve = DNGLookBaseCurve(
        red: dngBaseCurveSamples, green: dngBaseCurveSamples, blue: dngBaseCurveSamples)

    /// The samples of ``dngBaseCurve``.
    static let dngBaseCurveSamples = [
        0.0000, 0.0235, 0.0469, 0.0701, 0.0932, 0.1160, 0.1387, 0.1616, 0.1846, 0.2073, 0.2294, 0.2511, 0.2723,
        0.2930, 0.3131, 0.3327, 0.3520, 0.3714, 0.3915, 0.4125, 0.4346, 0.4577, 0.4822, 0.5084, 0.5373, 0.5703,
        0.6091, 0.6558, 0.7116, 0.7765, 0.8482, 0.9234, 1.0000,
    ]

    /// Whether the camera shows a short hint when the person swipes and has no style turned on
    /// (decision PS19). Another app can turn it off here.
    static let showsNoStyleHint = true

    /// The folder's name, inside the app's Application Support folder, where the styles are
    /// kept. Never shared with the Lock Screen camera (decision PS22). It keeps the name 1.2.0 gave
    /// it, when the interface called LUTs picture styles: another name would lose the person's LUTs.
    static let folderName = "Picture Styles"
}
