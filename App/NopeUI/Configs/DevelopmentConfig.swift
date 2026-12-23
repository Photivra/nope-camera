import NopeCore

// How the package's developer processes the HEIF and JPEG copies it makes from the single-frame
// Bayer RAW (decisions 210, 211 item A12, and 212). The RAW file itself is never changed by these.

/// Photivra Nope Camera's development options.
enum DevelopmentConfig {
    /// Every step off, written out: no noise reduction, sharpening, lens correction, detail, moiré
    /// reduction, local contrast or local tone mapping on the copies, as in 1.1.0; no global tone
    /// curve (`toneCurveAmount` 0, issue #353 and decision 211, question 2 (a): the tone curve
    /// "goes against nope"); and no look of the app's own (no tone curve or color table, decision
    /// 208), so the copies are Neutral. A styled copy gets the curve only with Tone Curve with
    /// Styles (`SaveSettings.toneCurveWithStyles`, decision PS24).
    /// The app's statement that its copies turn these off rests on this value
    /// (AppConfigurationTests). For another app: any amount from 0 to 1, lens correction on, and
    /// a curve or a table; such copies are then that app's own processing to describe.
    static let options = DevelopmentOptions(
        luminanceNoiseReduction: 0,
        colorNoiseReduction: 0,
        sharpness: 0,
        lensCorrection: false,
        detail: 0,
        moireReduction: 0,
        localContrast: 0,
        localToneMapping: 0,
        toneCurveAmount: 0,
        look: .none)
}
