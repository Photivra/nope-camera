import CoreGraphics
import Foundation
import ImageIO
import NopeCore

/// Makes and decodes the Last Photo viewer's compressed previews with ImageIO, in memory
/// (`PhotoPreview`; docs/design/BUILD-SPEC.md, 3.14).
///
/// Stability: stable since 1.2.
///
/// A preview is the saved file decoded at a reduced size, upright, and drawn into a new 8-bit
/// sRGB image (`ImageIOThumbnailer.drawnImage(of:maximumPixelSize:)`), then encoded as a JPEG
/// with the system encoder. The JPEG carries nothing from the photo (no GPS, TIFF, dates,
/// device or Content Credentials) and no embedded thumbnail; the encoder writes only what
/// describes the image itself: its size, the sRGB profile, and EXIF `ColorSpace` and pixel
/// dimensions (checked in `ThumbnailTests`). Decoding draws it into an sRGB RGBA bitmap, at a smaller size when asked.
///
/// Privacy: nothing is cached or written to disk (`kCGImageSourceShouldCache` is off, and the
/// destination writes to memory); the bytes stay in memory (AGENTS.md, "Photos never linger").
public struct ImageIOPreviewer: PhotoPreviewing {
    /// The JPEG type identifier, `public.jpeg` (Uniform Type Identifiers, `UTType.jpeg`).
    static let jpegType = "public.jpeg"

    /// The longest side of a preview, in pixels: the app's
    /// `ViewerLimits.previewMaximumPixelSize`.
    @_spi(NopeInternals) public let maximumPixelSize: Int

    /// The JPEG quality, from 0 to 1 (`kCGImageDestinationLossyCompressionQuality`): the app's
    /// `ViewerLimits.previewQuality`.
    @_spi(NopeInternals) public let quality: Double

    /// Creates a previewer. Every argument is required: the package has no default.
    ///
    /// - Parameters:
    ///   - maximumPixelSize: The longest side of a preview, in pixels.
    ///   - quality: The JPEG quality, from 0 to 1.
    public init(maximumPixelSize: Int, quality: Double) {
        self.maximumPixelSize = maximumPixelSize
        self.quality = quality
    }

    /// Makes a compressed preview of a saved file.
    ///
    /// - Parameters:
    ///   - file: A saved DNG, HEIF or JPEG.
    ///   - maximumPixelSize: The longest side asked for, in pixels; never more than
    ///     ``maximumPixelSize``.
    /// - Returns: The preview, or `nil` if ImageIO can't decode the file or encode the JPEG.
    public func preview(of file: PhotoFile, maximumPixelSize: Int) -> PhotoPreview? {
        let side = min(maximumPixelSize, self.maximumPixelSize)
        return ImageIOThumbnailer.drawnImage(of: file.data, maximumPixelSize: side).flatMap(encoded)
    }

    /// Compresses a video's first frame, at its own size.
    ///
    /// - Parameter picture: The pixels, in sRGB.
    /// - Returns: The preview, or `nil` if ImageIO can't encode the JPEG.
    public func preview(of picture: PhotoThumbnail) -> PhotoPreview? {
        // `PhotoThumbnail` has checked that the pixels fit the size, so the system makes the image;
        // if it ever doesn't, there is no preview.
        let image = CGDataProvider(data: picture.rgba as CFData).flatMap { provider in
            CGColorSpace(name: CGColorSpace.sRGB).flatMap { space in
                CGImage(
                    width: picture.width, height: picture.height, bitsPerComponent: 8,
                    bitsPerPixel: 8 * PhotoThumbnail.bytesPerPixel, bytesPerRow: picture.bytesPerRow, space: space,
                    bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue), provider: provider,
                    decode: nil, shouldInterpolate: true, intent: .defaultIntent)
            }
        }
        return image.flatMap(encoded)
    }

    /// Encodes a picture as a JPEG without a thumbnail.
    ///
    /// - Parameter image: The picture.
    /// - Returns: The preview, or `nil` if ImageIO can't encode it.
    private func encoded(_ image: CGImage) -> PhotoPreview? {
        let options: [String: Any] = [
            kCGImageDestinationLossyCompressionQuality as String: quality,
            kCGImageDestinationEmbedThumbnail as String: false,
        ]
        guard let data = try? PhotoEncoder.encode(image, typeIdentifier: Self.jpegType, options: options) else { return nil }
        return PhotoPreview(width: image.width, height: image.height, data: data)
    }

    /// Decodes a preview into sRGB RGBA pixels.
    ///
    /// - Parameters:
    ///   - preview: The preview.
    ///   - maximumPixelSize: The longest side to decode to, in pixels, or `nil` for the
    ///     preview's own size.
    /// - Returns: The pixels, or `nil` if the data can't be decoded.
    public func decode(_ preview: PhotoPreview, maximumPixelSize: Int?) -> PhotoThumbnail? {
        let side = min(maximumPixelSize ?? preview.longestSide, preview.longestSide)
        return ImageIOThumbnailer.pixels(of: preview.data, maximumPixelSize: side)
    }
}
