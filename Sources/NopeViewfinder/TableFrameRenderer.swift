import CoreImage
import Metal
import NopeCapture
@_spi(NopeInternals) import NopeCore
import UIKit
import os

/// Draws the table mode's frames into a Metal layer on the GPU (issue #350).
///
/// Frames arrive on the capture session's video queue and are drawn there, at most one per
/// ``TableFrameRate`` interval; the rest return at once. What is drawn is decided in
/// ``TableFrameGeometry`` and ``TableCubeData``.
///
/// Its drawing needs a GPU and a running camera, so it is checked on a device (device check 8);
/// the table mode's switching is unit-tested with a fake receiver.
///
/// **Assumption** until device check 8: drawing into a `CAMetalLayer` from the video queue, as
/// here, is allowed off the main thread; Apple's documentation of `CAMetalLayer.nextDrawable()`
/// doesn't name a thread.
///
/// `@unchecked Sendable`: its state is behind a lock, and Core Image's context and the Metal
/// command queue are thread-safe ("CIContext and CIImage objects are immutable, which means each
/// can be shared safely among threads", Core Image Programming Guide; `MTLCommandQueue`).
final class TableFrameRenderer: TableFrameReceiving, @unchecked Sendable {
    /// The table's cube, the drawing area and the limiter.
    private struct State {
        /// The table's Core Image data, or `nil` with no table.
        var cube: (size: Int, data: Data)?
        /// What the table reads.
        var input = ViewfinderTableInput.displayedColor
        /// The drawing area, in pixels.
        var drawableSize: CGSize = .zero
        /// Limits the frames drawn.
        var limiter = RateLimiter()
    }

    /// The state, set from the main thread and read on the video queue.
    private let state = OSAllocatedUnfairLock(initialState: State())

    /// The layer the frames are drawn into.
    let layer: CAMetalLayer

    /// The Core Image context, on the layer's device.
    private let context: CIContext

    /// The command queue each frame is drawn with.
    private let commandQueue: any MTLCommandQueue

    /// The color space of the drawn picture: sRGB, as the preview layer shows it.
    private let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)

    /// Creates a renderer for a layer, or `nil` on a device without Metal.
    ///
    /// - Parameter layer: The layer to draw into.
    init?(layer: CAMetalLayer) {
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue() else { return nil }
        layer.device = device
        layer.pixelFormat = .bgra8Unorm
        // Core Image writes into the drawable's texture, so it can't be framebuffer-only.
        layer.framebufferOnly = false
        self.layer = layer
        commandQueue = queue
        context = CIContext(mtlCommandQueue: queue, options: [.cacheIntermediates: false])
    }

    /// Uses a new table, or none. Called on the main thread.
    ///
    /// - Parameters:
    ///   - table: The table.
    ///   - input: What the table reads.
    func setTable(_ table: ColorLookupTable?, input: ViewfinderTableInput) {
        let cube = table.map(TableCubeData.make(from:))
        state.withLock {
            $0.cube = cube
            $0.input = input
        }
    }

    /// Follows the drawing area's size. Called on the main thread.
    ///
    /// - Parameter size: The size, in pixels.
    func setDrawableSize(_ size: CGSize) {
        layer.drawableSize = size
        state.withLock { $0.drawableSize = size }
    }

    /// Draws a frame if one is due. Called on the video queue.
    ///
    /// Privacy rule: the frame is drawn on the screen and nothing else; no copy is kept.
    ///
    /// - Parameter frame: The frame.
    func receive(_ frame: PreviewFrame) {
        let now = ProcessInfo.processInfo.systemUptime
        let interval = TableFrameRate.interval(
            isLowPowerMode: ProcessInfo.processInfo.isLowPowerModeEnabled,
            heat: HeatLevel(ProcessInfo.processInfo.thermalState))
        let due = state.withLock { state -> (cube: (size: Int, data: Data), input: ViewfinderTableInput, area: CGSize)? in
            guard let cube = state.cube, state.drawableSize.width > 0, state.drawableSize.height > 0,
                state.limiter.shouldPass(at: now, interval: interval)
            else { return nil }
            return (cube, state.input, state.drawableSize)
        }
        guard let due, let colorSpace, let drawable = layer.nextDrawable(),
            let commandBuffer = commandQueue.makeCommandBuffer()
        else { return }
        let image = TableFrameGeometry.image(for: frame, cube: due.cube, input: due.input, area: due.area)
        context.render(
            image, to: drawable.texture, commandBuffer: commandBuffer, bounds: CGRect(origin: .zero, size: due.area),
            colorSpace: colorSpace)
        commandBuffer.present(drawable)
        commandBuffer.commit()
    }
}

/// The view the table mode draws into: a Metal layer filling the viewfinder's host.
final class TableFrameView: UIView {
    /// Makes the backing layer a Metal layer.
    override class var layerClass: AnyClass {
        CAMetalLayer.self
    }

    /// The backing layer.
    var metalLayer: CAMetalLayer {
        // The cast always succeeds: layerClass is CAMetalLayer.
        layer as! CAMetalLayer
    }

    /// Called with the drawing area's size in pixels when the view's size changes.
    var onResize: ((CGSize) -> Void)?

    /// Reports the new drawing area.
    override func layoutSubviews() {
        super.layoutSubviews()
        let scale = traitCollection.displayScale
        onResize?(CGSize(width: bounds.width * scale, height: bounds.height * scale))
    }
}
