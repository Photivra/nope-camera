import CoreGraphics
import CoreImage
import Foundation
import ImageIO
import NopeCore

/// Renders a Bayer DNG with Core Image's RAW filter, neutrally.
///
/// Needs a real Bayer DNG, which a unit test can't create (ImageIO and Core Image don't decode
/// a hand-built DNG in the Simulator), so this thin adapter is excluded from the coverage gate
/// and verified on a device, and with a real DNG in the Simulator by an opt-in test
/// (docs/TESTING.md, "Developed looks"). Its choices, from the `CIRAWFilter.h` documentation of
/// each property:
///
/// - Noise reduction (luminance and color), sharpening, detail, moiré reduction, local contrast
///   (`contrastAmount`, "local contrast to apply to the edges"), local tone mapping and lens
///   correction take the app's `DevelopmentOptions` where the filter supports them (decision
///   210); with `DevelopmentOptions/neutral` they are 0 and off (issue #1, "Formats"), and the
///   pixels are never corrected (`docs/PRIVACY.md`).
/// - The tone follows the copy's `CopyRendering`: `boostAmount` is its tone curve amount, from 0
///   ("no global tone curve, i.e. linear response"; Neutral) to 1 ("full global tone curve", the
///   filter's default).
///   `boostShadowAmount` "has no effect if the boostAmount is 0".
/// - Everything else (white balance, color matrices, highlight recovery, baseline exposure)
///   keeps the filter's defaults for the file.
/// - The copy's look (`CopyRendering/look`: a tone curve, then a color table) is applied to the
///   decoded image before it is rendered (``CopyLookFilter``, decision 208); with none, the image
///   is rendered as before.
/// - The output is upright (the filter applies the DNG's orientation by default), rendered at
///   16 bits per channel in Display P3, the color space the camera reports; encoding applies
///   Display P3's standard transfer function.
struct CoreImageRAWRenderer: RAWRendering {
    /// The app's development options.
    let options: DevelopmentOptions

    /// Creates the renderer.
    ///
    /// - Parameter options: The app's development options.
    init(options: DevelopmentOptions) {
        self.options = options
    }

    /// Sets the filter's options and the copy's tone curve amount (``NeutralDevelopment``).
    ///
    /// - Parameters:
    ///   - filter: The RAW filter for the DNG.
    ///   - toneCurveAmount: The global tone curve, 0 to 1.
    ///   - options: The app's development options.
    ///   - lensCorrection: The person's choice for lens correction, or `nil`, the default, for
    ///     the app's.
    static func configure(
        _ filter: CIRAWFilter, toneCurveAmount: Double, options: DevelopmentOptions, lensCorrection: Bool? = nil
    ) {
        NeutralDevelopment.apply(to: filter, toneCurveAmount: toneCurveAmount, options: options, lensCorrection: lensCorrection)
    }

    /// Renders a DNG for one copy.
    ///
    /// - Parameters:
    ///   - dng: The DNG's bytes.
    ///   - rendering: This copy's tone curve amount and look.
    /// - Returns: The upright image and the DNG's ImageIO properties.
    /// - Throws: `CaptureError.developmentFailed` if the DNG can't be decoded or rendered.
    func render(_ dng: Data, rendering: CopyRendering) throws(CaptureError) -> RenderedRAW {
        try render(dng, rendering: rendering, lensCorrection: nil)
    }

    /// Renders a DNG for one copy, with the person's choice for lens correction.
    ///
    /// - Parameters:
    ///   - dng: The DNG's bytes.
    ///   - rendering: This copy's tone curve amount and look.
    ///   - lensCorrection: Whether the decoder corrects the pixels, or `nil` for the app's value.
    /// - Returns: The upright image and the DNG's ImageIO properties.
    /// - Throws: `CaptureError.developmentFailed` if the DNG can't be decoded or rendered.
    func render(_ dng: Data, rendering: CopyRendering, lensCorrection: Bool?) throws(CaptureError) -> RenderedRAW {
        guard let filter = CIRAWFilter(imageData: dng, identifierHint: "com.adobe.raw-image"),
            let source = CGImageSourceCreateWithData(dng as CFData, nil),
            let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [String: Any],
            let colorSpace = CGColorSpace(name: CGColorSpace.displayP3)
        else { throw .developmentFailed }
        Self.configure(filter, toneCurveAmount: rendering.toneCurveAmount, options: options, lensCorrection: lensCorrection)
        guard let image = filter.outputImage,
            let cgImage = CopyLookFilter.render(image, look: rendering.look, colorSpace: colorSpace)
        else { throw .developmentFailed }
        return RenderedRAW(image: cgImage, properties: properties)
    }
}
