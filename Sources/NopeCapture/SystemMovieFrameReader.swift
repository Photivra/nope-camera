import AVFoundation
import NopeCore

/// Reads a recording's first frame with AVFoundation, for Last Photo (issue #22).
///
/// Stability: stable since 1.3.
///
/// The frame is what a player shows: upright (`appliesPreferredTrackTransform`) and, for Log video,
/// as flat as it was recorded.
///
/// Privacy: the file is only read, from the app's own folder or the drive it was recorded to, and the
/// picture stays in memory (AGENTS.md, "Photos never linger").
public struct SystemMovieFrameReader: MovieFrameReading {
    /// Creates a reader.
    public init() {}

    /// The first frame of a movie.
    ///
    /// - Parameters:
    ///   - url: The movie's file.
    ///   - maximumPixelSize: The longest side of the picture, in pixels.
    /// - Returns: The frame in sRGB, or `nil` when AVFoundation can't decode it, for example while
    ///   the app is in the background.
    public func firstFrame(of url: URL, maximumPixelSize: Int) async -> PhotoThumbnail? {
        let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: maximumPixelSize, height: maximumPixelSize)
        guard let image = try? await generator.image(at: .zero).image else { return nil }
        return Self.pixels(of: image)
    }

    /// Draws a picture into the layout `PhotoThumbnail` describes: 8 bits, sRGB. The bitmap context
    /// owns its memory, and the pixels are copied out through the image it makes, so no pointer is
    /// handled here.
    ///
    /// - Parameter image: The picture.
    /// - Returns: The pixels, or `nil` when they can't be drawn.
    static func pixels(of image: CGImage) -> PhotoThumbnail? {
        CGColorSpace(name: CGColorSpace.sRGB).flatMap { space in
            CGContext(
                data: nil, width: image.width, height: image.height, bitsPerComponent: 8,
                bytesPerRow: image.width * PhotoThumbnail.bytesPerPixel, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        }.flatMap { context in
            context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
            return context.makeImage()?.dataProvider?.data.flatMap {
                PhotoThumbnail(width: image.width, height: image.height, rgba: $0 as Data)
            }
        }
    }
}
