import CoreGraphics
import CoreImage
import Foundation
@_spi(NopeInternals) import NopeCore
import os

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
/// A frame that couldn't be drawn doesn't spoil the ones after it: Core Image's context is replaced by a
/// new one. A context keeps its own Metal command queue (`CIContext`'s documentation), and Metal can
/// refuse everything a queue is given after an error ("Ignored (for causing prior/excessive GPU
/// errors)"). **Assumption** until a device shows it: that a new queue draws again.
///
/// `@unchecked Sendable`: `CIContext` is safe to use from several threads (Core Image Programming
/// Guide), the one in use is behind a lock, and nothing else changes after it is made.
public final class MovieLookRenderer: @unchecked Sendable {
    /// Draws an image with a context, and returns once it is drawn.
    typealias Drawing = @Sendable (CIContext, CIImage, CIRenderDestination) throws -> Void


    /// Why a frame couldn't be drawn.
    enum Failure: Error {
        /// Core Image or the GPU refused it, for example because the app is in the background.
        case notDrawn
    }

    /// The look, as the data every frame is drawn with: made once, because making it for each frame
    /// takes time the next frame needs.
    private let look: CopyLookFilter.Prepared
    /// Draws the frames, all with the same context until one fails: making one is slow.
    private let context: OSAllocatedUnfairLock<Renewable<CIContext>>
    /// Draws a frame: ``draw(with:_:to:)``, or a test's.
    private let drawing: Drawing
    /// The time, in seconds, on a clock that only goes forward.
    private let now: @Sendable () -> Double

    /// Creates a renderer for one look, and makes the look's data. Another look needs another
    /// renderer.
    ///
    /// - Parameter look: The look.
    public convenience init(look: CopyLook) {
        self.init(look: look, drawing: Self.draw, now: { ProcessInfo.processInfo.systemUptime })
    }

    /// Creates a renderer that draws in a given way, for the tests: a GPU can't be made to fail.
    ///
    /// - Parameters:
    ///   - look: The look.
    ///   - drawing: Draws a frame.
    ///   - now: Reads the time, in seconds, on a clock that only goes forward.
    init(look: CopyLook, drawing: @escaping Drawing, now: @escaping @Sendable () -> Double) {
        self.look = CopyLookFilter.Prepared(look)
        self.drawing = drawing
        self.now = now
        context = OSAllocatedUnfairLock(initialState: Renewable(Self.makeContext(), at: now()))
    }

    /// Makes a context, with a Metal command queue of its own.
    ///
    /// - Returns: The context.
    private static func makeContext() -> CIContext {
        CIContext(options: [.cacheIntermediates: false])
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
        let (context, number) = self.context.withLock { ($0.value, $0.number) }
        do {
            try drawing(context, CopyLookFilter.applying(prepared: look, to: image), destination)
        } catch {
            let time = now()
            self.context.withLock { $0.renew(afterFailureOf: number, at: time, Self.makeContext) }
            throw error
        }
    }

    /// Draws an image, and returns once it is drawn.
    ///
    /// - Parameters:
    ///   - context: Draws it.
    ///   - image: The image.
    ///   - destination: Where to draw.
    /// - Throws: Core Image's error, or ``Failure/notDrawn``.
    private static func draw(with context: CIContext, _ image: CIImage, to destination: CIRenderDestination) throws {
        let task = try context.startTask(toRender: image, to: destination)
        // Waiting is what tells of a refusal: the frame must not be encoded undrawn.
        try checkDrawn(pixels: task.waitUntilCompleted().pixelsProcessed)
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
