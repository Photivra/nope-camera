import CoreGraphics
import CoreImage
import NopeCore

/// Applies an app's `CopyLook` to a developed copy, and renders the copy (decision 208,
/// issue #358).
///
/// The look comes after the RAW decoder's own processing (``NeutralDevelopment``), on the decoded
/// image at full resolution, before encoding: first the tone curve, then the color table
/// (plan 1.2.0, 5.11). Only the HEIF and JPEG copies go through it; the RAW file is never
/// changed.
///
/// - **The tone curve** goes through Core Image's Color Curves filter (`CIColorCurves`), which
///   "uses a three-channel one-dimensional color table to transform the source image pixels"
///   (`CIFilterBuiltins.h`). The table is the curve sampled at 4,096 inputs (``ToneCurveTable``),
///   the same in red, green and blue, over the domain 0 to 1, in linear Display P3: the DNG gives
///   `ProfileToneCurve` in linear gamma, and Display P3 is the copy's own space. A curve that is
///   the identity (`ToneCurve/isIdentity`) is not run: measured, the filter moves an
///   identity table's output by up to about 1/4,096 of full scale, which would change the copy's
///   16-bit values for a curve that changes nothing.
/// - **The color table** goes through `CIColorCubeWithColorSpace` with Display P3, so the
///   table's input and output are the copy's Display P3 colors with the sRGB transfer function,
///   each from 0 to 1 (`ColorLookupTable.cubeData`). Measured on the iOS 27.3 Simulator and
///   macOS 27.3, the filter keeps a table's outputs to about 8 bits (whole multiples of 1/255 for
///   tables of size 4 or more), so a copy made with a table has about 8-bit precision from that
///   step on, also in a 10-bit HEIF. Apple's documentation doesn't state the precision, and it
///   is not yet measured on a device.
///
/// Each filter is applied by name with `CIImage.applyingFilter(_:parameters:)`, with the input
/// keys of `CIColorCurves` and `CIColorCubeWithColorSpace` in `CIFilterBuiltins.h`
/// (`curvesData` is `inputCurvesData`, and so on).
///
/// With no curve that bends and no table (`CopyLook/changesCopies` is false), the
/// image is rendered exactly as before the look existed, so the copy is the same byte for byte.
enum CopyLookFilter {
    /// The look applied to an image: the curve, then the table.
    ///
    /// - Parameters:
    ///   - look: The app's look.
    ///   - image: The decoded image.
    /// - Returns: The image with the look, or `image` itself when the look changes nothing.
    static func applying(_ look: CopyLook, to image: CIImage) -> CIImage {
        var result = image
        if let curve = look.toneCurve, !curve.isIdentity {
            result = curved(result, by: curve)
        }
        if let table = look.colorTable {
            result = mapped(result, through: table, in: look.colorTableSpace)
        }
        return result
    }

    /// Renders a decoded image with the look, as the developer encodes it: 16 bits per channel in
    /// the given color space.
    ///
    /// - Parameters:
    ///   - image: The decoded image.
    ///   - look: The app's look.
    ///   - colorSpace: The output's color space: Display P3 for the developer.
    /// - Returns: The rendered image, or `nil` if Core Image can't render it.
    static func render(_ image: CIImage, look: CopyLook, colorSpace: CGColorSpace) -> CGImage? {
        CIContext().createCGImage(applying(look, to: image), from: image.extent, format: .RGBA16, colorSpace: colorSpace)
    }

    /// The image through the tone curve, in linear Display P3.
    ///
    /// - Parameters:
    ///   - image: The image.
    ///   - curve: The curve.
    /// - Returns: The curved image.
    static func curved(_ image: CIImage, by curve: ToneCurve) -> CIImage {
        image.applyingFilter(
            "CIColorCurves",
            parameters: [
                "inputCurvesData": ToneCurveTable.curvesData(for: curve),
                "inputCurvesDomain": CIVector(x: 0, y: 1),
                "inputColorSpace": CGColorSpace(name: CGColorSpace.linearDisplayP3) as Any,
            ])
    }

    /// The image through the color table, applied in the table's color space.
    ///
    /// Core Image converts the image into `space` before the lookup and back after it
    /// (`CIColorCubeWithColorSpace`, its `inputColorSpace`), so a color outside `space` is
    /// clipped to it (``NopeCore/ColorTableSpace``).
    ///
    /// - Parameters:
    ///   - image: The image.
    ///   - table: The table.
    ///   - space: The color space the table is applied in.
    /// - Returns: The mapped image.
    static func mapped(_ image: CIImage, through table: ColorLookupTable, in space: ColorTableSpace) -> CIImage {
        image.applyingFilter(
            "CIColorCubeWithColorSpace",
            parameters: [
                "inputCubeDimension": table.size,
                "inputCubeData": table.cubeData,
                "inputColorSpace": colorSpace(for: space) as Any,
            ])
    }

    /// The Core Graphics color space of a table space.
    ///
    /// - Parameter space: The table space.
    /// - Returns: sRGB (`CGColorSpace.sRGB`) or Display P3 (`CGColorSpace.displayP3`, which uses
    ///   the sRGB transfer function).
    static func colorSpace(for space: ColorTableSpace) -> CGColorSpace? {
        switch space {
        case .sRGB: CGColorSpace(name: CGColorSpace.sRGB)
        case .displayP3: CGColorSpace(name: CGColorSpace.displayP3)
        }
    }
}
