import CoreGraphics
import CoreImage
import NopeCore

/// Draws a video's frames through an app's `CopyLook`, with the filters photos' copies go through, so
/// a picture style looks the same in both (group VP of docs/plans/1.3.0.md).
///
/// Stability: stable since 1.3.
///
/// ```swift
/// let backend = AVFoundationCaptureBackend(brand: .app, capture: configuration.capture) { look in
///     let renderer = MovieLookRenderer(look: look)
///     return { try renderer.render($0, into: $1) }
/// }
/// ```
///
/// `@unchecked Sendable`: `CIContext` is safe to use from several threads (Core Image Programming
/// Guide), and nothing else changes after it is made.
public final class MovieLookRenderer: @unchecked Sendable {
    /// Why a frame couldn't be drawn.
    enum Failure: Error {
        /// Core Image or the GPU refused it, for example because the app is in the background.
        case notDrawn
    }

    /// The look, as the data every frame is drawn with: made once, because making it for each frame
    /// takes time the next frame needs.
    private let look: CopyLookFilter.Prepared
    /// Draws the frames, all with the same context: making one is slow.
    private let context = CIContext(options: [.cacheIntermediates: false])

    /// Creates a renderer for one look, and makes the look's data. Another look needs another
    /// renderer.
    ///
    /// - Parameter look: The look.
    public init(look: CopyLook) {
        self.look = CopyLookFilter.Prepared(look)
    }

    /// Draws a frame through the look, and returns once it is drawn.
    ///
    /// - Parameters:
    ///   - frame: The frame. Its color is read from its attachments.
    ///   - target: Where to draw, of the same size and with the same color attachments. It may have more
    ///     bits a channel.
    /// - Throws: An error when the frame couldn't be drawn; `target` is then not to be used.
    public func render(_ frame: CVPixelBuffer, into target: CVPixelBuffer) throws {
        let image = CIImage(cvPixelBuffer: frame)
        let destination = CIRenderDestination(pixelBuffer: target)
        // The frame's own color, else Rec. 709, which video without one is taken for.
        destination.colorSpace = Self.colorSpace(image.colorSpace)
        let task = try context.startTask(toRender: CopyLookFilter.applying(prepared: look, to: image), to: destination)
        // Waiting is what tells of a refusal: the frame must not be encoded undrawn.
        try Self.checkDrawn(pixels: task.waitUntilCompleted().pixelsProcessed)
    }

    /// The color space a frame is drawn in.
    ///
    /// - Parameter own: The frame's own, or `nil` when it names none.
    /// - Returns: Its own, else Rec. 709.
    static func colorSpace(_ own: CGColorSpace?) -> CGColorSpace? {
        own ?? CGColorSpace(name: CGColorSpace.itur_709)
    }

    /// Refuses a frame of which nothing was drawn.
    ///
    /// - Parameter pixels: How many pixels Core Image drew.
    /// - Throws: ``Failure/notDrawn``.
    static func checkDrawn(pixels: Int) throws {
        if pixels <= 0 { throw Failure.notDrawn }
    }
}
