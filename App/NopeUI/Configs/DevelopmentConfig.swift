import NopeCore

// How the package's developer processes the HEIF and JPEG copies it makes from the single-frame
// Bayer RAW (decisions 210, 211 item A12, and 212). The RAW file itself is never changed by these.

/// Photivra Nope Camera's development options.
enum DevelopmentConfig {
    /// Every step off, written out: no noise reduction, sharpening, lens correction, detail, moiré
    /// reduction, local contrast or local tone mapping on the copies, as in 1.1.0. The app's
    /// statement that its copies turn these off rests on this value (AppConfigurationTests). For
    /// another app: any amount from 0 to 1, and lens correction on; such copies are then that
    /// app's own processing to describe.
    static let options = DevelopmentOptions(
        luminanceNoiseReduction: 0,
        colorNoiseReduction: 0,
        sharpness: 0,
        lensCorrection: false,
        detail: 0,
        moireReduction: 0,
        localContrast: 0,
        localToneMapping: 0)
}
