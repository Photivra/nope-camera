import CoreImage
import NopeCore

/// The RAW decoder settings that the development of HEIF and JPEG copies depends on.
///
/// `CIRAWFilter` has them all. The protocol exists so a unit test can check, without a camera
/// DNG, every value ``NeutralDevelopment`` sets: an app's statement that its copies turn off noise
/// reduction, sharpening and local tone mapping (issue #1, "Formats") rests on these values with
/// `DevelopmentOptions/neutral`. Each name and
/// its meaning are from `CIRAWFilter.h`.
protocol RAWDecoderOptions: AnyObject {
    /// Whether the decoder can change luminance noise reduction for this file.
    var isLuminanceNoiseReductionSupported: Bool { get }
    /// The luminance noise reduction to apply, from 0 (none) to 1.
    var luminanceNoiseReductionAmount: Float { get set }
    /// Whether the decoder can change color noise reduction for this file.
    var isColorNoiseReductionSupported: Bool { get }
    /// The color noise reduction to apply, from 0 (none) to 1.
    var colorNoiseReductionAmount: Float { get set }
    /// Whether the decoder can change sharpening for this file.
    var isSharpnessSupported: Bool { get }
    /// The sharpening to apply, from 0 (none) to 1.
    var sharpnessAmount: Float { get set }
    /// Whether the decoder can change local contrast for this file.
    var isContrastSupported: Bool { get }
    /// The local contrast to apply to the edges, from 0 (none) to 1.
    var contrastAmount: Float { get set }
    /// Whether the decoder can change detail enhancement for this file.
    var isDetailSupported: Bool { get }
    /// The detail enhancement to apply, from 0 (none).
    var detailAmount: Float { get set }
    /// Whether the decoder can change moiré reduction for this file.
    var isMoireReductionSupported: Bool { get }
    /// The moiré reduction to apply, from 0 (none) to 1.
    var moireReductionAmount: Float { get set }
    /// Whether the decoder can change local tone mapping for this file.
    var isLocalToneMapSupported: Bool { get }
    /// The local tone mapping to apply, from 0 (none) to 1.
    var localToneMapAmount: Float { get set }
    /// Whether the decoder can apply the file's lens correction.
    var isLensCorrectionSupported: Bool { get }
    /// Whether the decoder applies the file's lens correction to the pixels.
    var isLensCorrectionEnabled: Bool { get set }
    /// The global tone curve: 1 is the full curve, 0 is none (a linear response).
    var boostAmount: Float { get set }
}

/// Core Image's RAW filter has every setting the development depends on, with the same names.
extension CIRAWFilter: RAWDecoderOptions {}

/// The development settings for the HEIF and JPEG copies: the app's `DevelopmentOptions` and
/// the look's tone.
enum NeutralDevelopment {
    /// Sets the decoder's options from the app's and the look's tone.
    ///
    /// Noise reduction (luminance and color), sharpening, detail, moiré reduction, local contrast
    /// and local tone mapping get the app's amounts, and lens correction the app's choice, wherever
    /// the decoder supports changing them. With `DevelopmentOptions/neutral` every one is 0 or
    /// off, so the pixels are never corrected (`docs/PRIVACY.md`). The tone follows the look:
    /// `boostAmount` is 1 for `DevelopedLook.standard` and 0 for `DevelopedLook.flat`. A setting
    /// the decoder doesn't offer for a file can't be changed, so it is left as the decoder has it;
    /// the opt-in test with a camera DNG reads every value back (`docs/TESTING.md`, "Developed
    /// looks").
    ///
    /// - Parameters:
    ///   - decoder: The decoder's settings for one DNG.
    ///   - look: The tone: one global tone curve, or none.
    ///   - options: The app's development options (decision 210).
    static func apply(to decoder: some RAWDecoderOptions, look: DevelopedLook, options: DevelopmentOptions) {
        apply(to: decoder, toneCurveAmount: CopyRendering(developedLook: look, look: .none).toneCurveAmount, options: options)
    }

    /// Sets the decoder's options from the app's, and the global tone curve from one copy's
    /// ``NopeCore/CopyRendering`` (decisions PS23 and PS24): the same decoder processing for every
    /// copy, and each copy's own tone curve amount.
    ///
    /// - Parameters:
    ///   - decoder: The decoder's settings for one DNG.
    ///   - toneCurveAmount: The global tone curve, 0 (none) to 1 (full); `boostAmount`.
    ///   - options: The app's development options (decision 210).
    static func apply(to decoder: some RAWDecoderOptions, toneCurveAmount: Double, options: DevelopmentOptions) {
        if decoder.isLuminanceNoiseReductionSupported {
            decoder.luminanceNoiseReductionAmount = Float(options.luminanceNoiseReduction)
        }
        if decoder.isColorNoiseReductionSupported { decoder.colorNoiseReductionAmount = Float(options.colorNoiseReduction) }
        if decoder.isSharpnessSupported { decoder.sharpnessAmount = Float(options.sharpness) }
        if decoder.isContrastSupported { decoder.contrastAmount = Float(options.localContrast) }
        if decoder.isDetailSupported { decoder.detailAmount = Float(options.detail) }
        if decoder.isMoireReductionSupported { decoder.moireReductionAmount = Float(options.moireReduction) }
        if decoder.isLocalToneMapSupported { decoder.localToneMapAmount = Float(options.localToneMapping) }
        if decoder.isLensCorrectionSupported { decoder.isLensCorrectionEnabled = options.lensCorrection }
        decoder.boostAmount = Float(toneCurveAmount)
    }
}
