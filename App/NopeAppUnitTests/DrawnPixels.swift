import SwiftUI
import Testing

/// The pixels of a drawn picture, for a test that asks whether two pictures are the same.
///
/// They are read from a bitmap, not from a PNG: the system's PNG encoder can fail on a busy machine
/// (`imagePNG_write_error_break`, once in CI on 2027-01-01) although the picture was drawn.
struct DrawnPixels: Equatable {
    /// The picture's width, in pixels.
    let width: Int
    /// The picture's height, in pixels.
    let height: Int
    /// Red, green, blue and opacity of every pixel in sRGB, row by row.
    let bytes: Data

    /// Reads a picture's pixels.
    ///
    /// - Parameter image: The picture.
    /// - Throws: When there is no picture, or no bitmap of its size can be made.
    init(of image: CGImage?) throws {
        let image = try #require(image)
        let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try #require(
            CGContext(
                data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4,
                space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        width = image.width
        height = image.height
        bytes = try #require(context.makeImage()?.dataProvider?.data as Data?)
    }

    /// Draws a view and reads its pixels.
    ///
    /// - Parameter view: The view.
    /// - Throws: When the view can't be drawn.
    @MainActor
    init(of view: some View) throws {
        try self.init(of: ImageRenderer(content: view).cgImage)
    }
}
