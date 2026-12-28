import CoreImage
import Metal
@_spi(NopeInternals) import NopeCapture
@_spi(NopeInternals) import NopeCore
import UIKit
import os

/// Draws the table mode's frames into a Metal layer on the GPU (issue #350).
///
/// Frames arrive on the capture session's video queue and are drawn there, one per
/// ``TableFrameRate`` interval (``FramePacer``); the rest return at once. What is drawn is decided in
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
    /// The table's cube, the drawing area and the pacer.
    private struct State {
        /// The table, or `nil` with none.
        var table: ColorLookupTable?
        /// The table's Core Image data, or `nil` until the first frame drawn through it.
        var cube: (size: Int, data: Data)?
        /// Counts the tables set, so data built for an earlier one is never kept for a later one.
        var tableNumber = 0
        /// What the table reads.
        var input = ViewfinderTableInput.displayedColor
        /// The drawing area, in pixels.
        var drawableSize: CGSize = .zero
        /// Chooses the frames drawn.
        var pacer = FramePacer()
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

    /// Whether frames are drawn with no table set too, as they are: for a picture that has no
    /// preview layer under it, such as a connected monitor's (``MonitorScreenView``). The
    /// viewfinder's own renderer draws nothing without a table and shows its preview layer.
    private let drawsWithoutTable: Bool

    /// Creates a renderer for a layer, or `nil` on a device without Metal.
    ///
    /// - Parameters:
    ///   - layer: The layer to draw into.
    ///   - drawsWithoutTable: Whether frames are drawn with no table set too. Defaults to `false`.
    init?(layer: CAMetalLayer, drawsWithoutTable: Bool = false) {
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue() else { return nil }
        self.drawsWithoutTable = drawsWithoutTable
        layer.device = device
        layer.pixelFormat = .bgra8Unorm
        // Core Image writes into the drawable's texture, so it can't be framebuffer-only.
        layer.framebufferOnly = false
        self.layer = layer
        commandQueue = queue
        context = CIContext(mtlCommandQueue: queue, options: [.cacheIntermediates: false])
    }

    /// Uses a new table, or none. Called on the main thread, so the table's data is not built here
    /// but for the first frame drawn through it, on the video queue: for a 65-point table that took
    /// longer than a frame of the interface may (issue #405). A table for the recorded signal also
    /// starts compiling its lookup, in the background; frames are drawn with Core Image's until then.
    ///
    /// - Parameters:
    ///   - table: The table.
    ///   - input: What the table reads.
    func setTable(_ table: ColorLookupTable?, input: ViewfinderTableInput) {
        if table != nil, input != .displayedColor { TetrahedralTableKernel.prepare() }
        state.withLock {
            $0.table = table
            $0.cube = nil
            $0.tableNumber += 1
            $0.input = input
        }
    }

    /// The Core Image data of the table in use, built the first time and then kept; what the table
    /// reads comes with it, so a frame never goes through one table with another's input. Called on
    /// the video queue.
    ///
    /// - Returns: The data and the input, or `nil` with no table.
    func currentCube() -> (cube: (size: Int, data: Data), input: ViewfinderTableInput)? {
        let (table, kept, input, number) = state.withLock { ($0.table, $0.cube, $0.input, $0.tableNumber) }
        guard let table else { return nil }
        if let kept { return (kept, input) }
        let made = TableCubeData.make(from: table)
        state.withLock { if $0.tableNumber == number { $0.cube = made } }
        return (made, input)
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
        let time = frame.time ?? ProcessInfo.processInfo.systemUptime
        let interval = TableFrameRate.interval(
            isLowPowerMode: ProcessInfo.processInfo.isLowPowerModeEnabled,
            heat: HeatLevel(ProcessInfo.processInfo.thermalState))
        let drawsWithoutTable = drawsWithoutTable
        let due = state.withLock { state -> (area: CGSize, input: ViewfinderTableInput)? in
            guard state.table != nil || drawsWithoutTable, state.drawableSize.width > 0, state.drawableSize.height > 0,
                state.pacer.shouldDraw(at: time, interval: interval)
            else { return nil }
            return (state.drawableSize, state.input)
        }
        guard let due else { return }
        let area = due.area
        // With no table, the frame is drawn as it is, read the way the input says.
        let look = currentCube()
        guard look != nil || drawsWithoutTable, let colorSpace, let drawable = layer.nextDrawable(),
            let commandBuffer = commandQueue.makeCommandBuffer()
        else { return }
        let image = TableFrameGeometry.image(for: frame, cube: look?.cube, input: look?.input ?? due.input, area: area)
        context.render(
            image, to: drawable.texture, commandBuffer: commandBuffer, bounds: CGRect(origin: .zero, size: area),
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
