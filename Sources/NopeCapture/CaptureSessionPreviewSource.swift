import AVFoundation
import NopeCore

/// The AVFoundation backend's preview handle: the capture session, for an
/// `AVCaptureVideoPreviewLayer` in the app target, and the rotation that keeps the viewfinder
/// and photos upright.
///
/// Stability: stable since 1.2.
///
/// `NopeCapture` can't import UIKit, so the app creates the preview view and passes its layer to
/// ``connect(_:)`` on the main thread, as Apple's AVCam sample does.
///
/// `@unchecked Sendable`: the session is only handed to a preview layer; all configuration
/// happens on ``SystemCaptureHardware``'s serial queue. ``rotation`` is main-actor isolated.
public final class CaptureSessionPreviewSource: CameraPreviewSource, @unchecked Sendable {
    /// The session to show in an `AVCaptureVideoPreviewLayer`.
    @_spi(NopeInternals) public let session: AVCaptureSession

    /// Turns the preview and the photos upright for the camera in use; ``SystemCaptureHardware``
    /// tells it which camera that is.
    let rotation = PreviewRotation()

    /// Passes live video frames to a viewfinder that draws the picture itself; the session's
    /// live view listens to it (``setPreviewFrameHandler(_:for:)``).
    let frameFeed = PreviewFrameFeed()

    /// The preview layer connected last, for converting viewfinder points. Main-actor
    /// isolated, like every layer call.
    @MainActor private weak var previewLayer: AVCaptureVideoPreviewLayer?

    /// Creates a preview handle.
    ///
    /// - Parameter session: The capture session.
    public init(session: AVCaptureSession) {
        self.session = session
    }

    /// Shows the session in a preview layer and keeps the layer upright in every orientation.
    ///
    /// Call it once for each new layer, on the main actor; a later layer replaces the earlier
    /// one for rotation. The rotation comes from `AVCaptureDevice.RotationCoordinator` (iOS 17),
    /// which also gives the angle written to each photo's orientation.
    ///
    /// - Parameter previewLayer: The app's preview layer.
    @_spi(NopeInternals) @MainActor public func connect(_ previewLayer: AVCaptureVideoPreviewLayer) {
        if previewLayer.session !== session { previewLayer.session = session }
        self.previewLayer = previewLayer
        rotation.connect(previewLayer)
    }

    /// Starts or stops sending the live video frames to a handler, for a viewfinder that draws
    /// the picture itself instead of showing the preview layer, such as the viewfinder's color
    /// table mode (issue #350).
    ///
    /// While a handler is set, the session's one video data output stays in the session, the same
    /// output the live frame analysis reads, so the two never add a second output (plan 1.2.0,
    /// 5.11). The output is in the session only while a camera is attached. Photos and their
    /// settings are not touched: the frames are the preview-sized video frames of the `.photo`
    /// preset.
    ///
    /// The source without a capture session (the simulated backend's) has no frames; only this
    /// handle has the method.
    ///
    /// It returns after the session has followed: the output is added or removed.
    ///
    /// - Parameters:
    ///   - handler: Called on the video queue for each frame, or `nil` to stop. Each viewfinder has
    ///     its own: the newest gets the frames, and when it stops, the one before gets them again.
    ///   - viewer: The identity of the viewfinder the handler belongs to.
    @_spi(NopeInternals) public func setPreviewFrameHandler(
        _ handler: PreviewFrameHandler?, for viewer: ObjectIdentifier
    ) async {
        await frameFeed.setHandler(handler, for: viewer)
    }

    /// Converts a viewfinder point into the camera's coordinates with the connected layer's
    /// `captureDevicePointConverted(fromLayerPoint:)`, which accounts for the layer's video
    /// gravity, rotation and front-camera mirroring (`AVCaptureVideoPreviewLayer.h`).
    ///
    /// - Parameter point: The point in the viewfinder, 0 to 1 across and down as drawn.
    /// - Returns: The camera point, or `nil` before a layer is connected or while it has no
    ///   size.
    @MainActor public func devicePoint(forViewfinderPoint point: FramePoint) -> FramePoint? {
        guard let previewLayer, previewLayer.bounds.width > 0, previewLayer.bounds.height > 0 else { return nil }
        let layerPoint = CGPoint(
            x: previewLayer.bounds.minX + point.x * previewLayer.bounds.width,
            y: previewLayer.bounds.minY + point.y * previewLayer.bounds.height)
        let converted = previewLayer.captureDevicePointConverted(fromLayerPoint: layerPoint)
        return FramePoint(x: Double(converted.x), y: Double(converted.y))
    }
}
