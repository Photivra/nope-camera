import AVFoundation
import NopeCore
import os

/// One live video frame for a viewfinder that draws the picture itself, such as the viewfinder's
/// color table mode (issue #350, decision 203).
///
/// Stability: stable since 1.2.
///
/// The frame is in the sensor's orientation and not mirrored: the viewfinder turns it clockwise
/// by ``rotationAngle`` and then mirrors it left to right when ``isMirrored`` is `true`, as the
/// live frame analysis does with its sampled grid (`LumaFrame.oriented(quarterTurns:mirrored:)`).
///
/// Privacy rule: a frame is for drawing on the screen only. It is never stored, copied whole,
/// logged or saved; the video output's buffer goes back to the system when the receiver returns.
///
/// `@unchecked Sendable`: the pixel buffer is only read, on the video queue that delivered it.
public struct PreviewFrame: @unchecked Sendable {
    /// The frame's pixels, in the video output's format (bi-planar 4:2:0, full range where the
    /// device offers it).
    @_spi(NopeInternals) public let pixelBuffer: CVPixelBuffer

    /// The clockwise angle, in degrees, to turn the frame by to show it upright: the
    /// viewfinder's rotation, 0 before one is known.
    @_spi(NopeInternals) public let rotationAngle: Double

    /// Whether to mirror the turned frame left to right, as the viewfinder does for the front
    /// camera.
    @_spi(NopeInternals) public let isMirrored: Bool

    /// Creates a frame.
    ///
    /// - Parameters:
    ///   - pixelBuffer: The frame's pixels.
    ///   - rotationAngle: The clockwise angle to turn it by, in degrees.
    ///   - isMirrored: Whether to mirror it after turning.
    public init(pixelBuffer: CVPixelBuffer, rotationAngle: Double, isMirrored: Bool) {
        self.pixelBuffer = pixelBuffer
        self.rotationAngle = rotationAngle
        self.isMirrored = isMirrored
    }
}

/// Receives the live video frames for a viewfinder, called on the video queue for every frame
/// the camera delivers while it is set. It must return quickly: a frame that arrives while it
/// is still busy is dropped (`AVCaptureVideoDataOutput.alwaysDiscardsLateVideoFrames`), and the
/// live analysis waits for it.
///
/// Stability: stable since 1.2.
public typealias PreviewFrameHandler = @Sendable (PreviewFrame) -> Void

/// Passes live video frames from the capture session to a viewfinder's handler, and tells the
/// session when frames are wanted.
///
/// Each ``CaptureSessionPreviewSource`` has one. The session's live view
/// (``SystemCaptureHardware``) listens to it: while a handler is set, its one video data output
/// stays in the session, also when no analysis is on, so the histogram and a table mode share it
/// (plan 1.2.0, 5.11).
///
/// `@unchecked Sendable`: its state is behind a lock.
final class PreviewFrameFeed: @unchecked Sendable {
    /// Called when frames become wanted or no longer wanted.
    typealias Listener = @Sendable (Bool) async -> Void

    /// The handler, and the listener of the session's live view.
    private struct State {
        /// The viewfinder's handler, or `nil`.
        var handler: PreviewFrameHandler?
        /// The live view's listener, or `nil` before one is attached.
        var listener: Listener?
    }

    /// The state.
    private let state = OSAllocatedUnfairLock(initialState: State())

    /// Creates a feed with no handler and no listener.
    init() {}

    /// Whether a handler is set. Safe to read from any thread.
    var wantsFrames: Bool {
        state.withLock { $0.handler != nil }
    }

    /// Sets or removes the handler, and waits until the listener has followed.
    ///
    /// - Parameter handler: The handler, or `nil` to stop the frames.
    func setHandler(_ handler: PreviewFrameHandler?) async {
        let listener = state.withLock { state -> Listener? in
            state.handler = handler
            return state.listener
        }
        await listener?(handler != nil)
    }

    /// Attaches the session's live view, which adds or removes its video output as frames are
    /// wanted.
    ///
    /// - Parameter listener: Called with `true` when a handler is set and `false` when it is
    ///   removed.
    func listen(_ listener: @escaping Listener) {
        state.withLock { $0.listener = listener }
    }

    /// Gives a frame to the handler, if one is set. Called on the video queue.
    ///
    /// - Parameter frame: The frame.
    /// - Returns: Whether a handler took it.
    @discardableResult
    func deliver(_ frame: PreviewFrame) -> Bool {
        guard let handler = state.withLock({ $0.handler }) else { return false }
        handler(frame)
        return true
    }
}

/// When the live view's one video data output belongs in the session.
enum LiveVideoOutputRule {
    /// Whether the video output is needed: a camera is attached, and an analysis or a
    /// viewfinder's frame handler wants frames.
    ///
    /// - Parameters:
    ///   - needs: What the live analysis measures.
    ///   - wantsFrames: Whether a viewfinder's frame handler is set.
    ///   - hasCamera: Whether a camera is attached.
    /// - Returns: Whether the output belongs in the session.
    static func isNeeded(needs: LiveAnalysisNeeds, wantsFrames: Bool, hasCamera: Bool) -> Bool {
        hasCamera && (!needs.isEmpty || wantsFrames)
    }
}
