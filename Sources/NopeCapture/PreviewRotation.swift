import AVFoundation
import os

// Hardware adapter: a rotation coordinator needs a camera device, which the Simulator doesn't
// have, so this file is listed in scripts/coverage-exclusions.txt and verified on a device
// (docs/TESTING.md, "On-device checks").

/// Keeps the live viewfinder and captured photos upright in every orientation, with
/// `AVCaptureDevice.RotationCoordinator` (iOS 17 and later).
///
/// The coordinator reports two angles for the camera in use, relative to gravity
/// (`AVCaptureDevice.h`): one for the preview layer, applied to the layer's connection as it
/// changes, and one for capture, which ``SystemCaptureHardware`` applies to the photo output's
/// connection before each photo. The two can differ for some combinations of device and
/// interface orientation, so they are kept apart. Each camera may need a different angle, for
/// example a front camera on the landscape edge of an iPad, so a new coordinator is made for each
/// camera.
///
/// Privacy: setting the photo connection's angle changes no pixels. "In the
/// AVCapturePhotoOutput, orientation is handled using Exif tags" (`AVCaptureSession.h`,
/// `videoRotationAngle`), so the angle becomes the photo's Orientation, a locked metadata item
/// (docs/PRIVACY.md, "Locked").
///
/// The coordinator delivers its updates on the main queue, so the class is main-actor isolated;
/// only ``captureAngle`` is read from the capture queue, through a lock.
@MainActor
final class PreviewRotation {
    /// The app's preview layer. The coordinator holds it weakly too.
    private weak var previewLayer: AVCaptureVideoPreviewLayer?

    /// The unique ID of the camera in use, or `nil` before one is configured.
    private var deviceID: String?

    /// The coordinator for the camera in use and the preview layer.
    private var coordinator: AVCaptureDevice.RotationCoordinator?

    /// The coordinator's angle observations; replacing them stops the old ones.
    private var observations: [NSKeyValueObservation] = []

    /// The latest capture angle, in degrees, for the capture queue.
    private nonisolated let captureAngleStore = OSAllocatedUnfairLock<CGFloat?>(initialState: nil)

    /// The latest preview angle and its camera, for the live analysis queue and the capture queue.
    private nonisolated let previewAngleStore = OSAllocatedUnfairLock<PreviewRotationRule.KnownAngle?>(initialState: nil)

    /// The camera and the layer ``coordinator`` was made for.
    private var rule = PreviewRotationRule()

    /// The angle, in degrees, the viewfinder turns the video by, or `nil` before one is known.
    /// The live frame analysis turns its frames the same way (``SystemLiveView``). Safe to read
    /// from any thread.
    nonisolated var previewAngle: CGFloat? {
        previewAngleStore.withLock { $0?.angle }
    }

    /// The coordinator of a rear camera while a front camera is in use. Whichever camera records, its
    /// angle says how the device is held; a front camera's own depends on how its sensor is built in.
    private var rearCoordinator: AVCaptureDevice.RotationCoordinator?

    /// The latest angle that makes a rear camera's video upright, in degrees, for the capture queue.
    private nonisolated let rearAngleStore = OSAllocatedUnfairLock<CGFloat?>(initialState: nil)

    /// The angle, in degrees, that makes a rear camera's video upright, whichever camera is in use, or
    /// `nil` before one is known or without a rear camera: how the device is held, for the sound's left
    /// and right (``SoundSessionRules/stereoOrientation(rearAngle:)``). Safe to read from any thread.
    nonisolated var rearAngle: Double? {
        rearAngleStore.withLock { $0 }.map(Double.init)
    }

    /// Creates a rotation helper with no camera and no layer.
    nonisolated init() {}

    /// The angle, in degrees, to apply to the photo output's connection for an upright photo,
    /// or `nil` when no camera is configured yet. Safe to read from any thread.
    nonisolated var captureAngle: CGFloat? {
        captureAngleStore.withLock { $0 }
    }

    /// Uses a new preview layer.
    ///
    /// - Parameter previewLayer: The app's preview layer.
    func connect(_ previewLayer: AVCaptureVideoPreviewLayer) {
        self.previewLayer = previewLayer
        follow()
    }

    /// Follows a newly configured camera. Call it after the camera's input is in the session,
    /// so the preview layer's connection exists.
    ///
    /// - Parameter deviceID: The camera's `AVCaptureDevice.uniqueID`.
    func use(deviceID: String) {
        self.deviceID = deviceID
        follow()
    }

    /// Turns the preview's new connection inside the session change that makes it, so that nothing has to
    /// be set, and the camera set up again, after it. Call it on the capture queue, before the change is
    /// committed and after the camera is added.
    ///
    /// The phone may be turned meanwhile: ``use(deviceID:)`` follows every change on the main queue and
    /// sets the angle where it differs by then.
    ///
    /// - Parameters:
    ///   - session: The session, inside its change.
    ///   - deviceID: The camera being attached.
    nonisolated func turnNewConnection(in session: AVCaptureSession, for deviceID: String) {
        guard let angle = PreviewRotationRule.angle(for: deviceID, known: previewAngleStore.withLock { $0 }) else { return }
        for connection in session.connections where connection.videoPreviewLayer != nil { Self.turn(connection, to: angle) }
    }

    /// Follows the current camera and layer: with the coordinator there is, or a new one. The connection
    /// may be new either way, so the angle is checked.
    private func follow() {
        if let deviceID, let coordinator,
            rule.keepsCoordinator(for: deviceID, layer: previewLayer.map(ObjectIdentifier.init), hasDevice: coordinator.device != nil)
        {
            applyPreviewAngle(coordinator.videoRotationAngleForHorizonLevelPreview)
            return
        }
        rebuild()
    }

    /// Replaces the coordinator for the current camera and layer, and applies its angles at
    /// once.
    private func rebuild() {
        observations = []
        coordinator = nil
        rearCoordinator = nil
        captureAngleStore.withLock { $0 = nil }
        rearAngleStore.withLock { $0 = nil }
        guard let deviceID, let device = AVCaptureDevice(uniqueID: deviceID) else { return }
        let coordinator = AVCaptureDevice.RotationCoordinator(device: device, previewLayer: previewLayer)
        self.coordinator = coordinator
        rule = PreviewRotationRule(deviceID: deviceID, layer: previewLayer.map(ObjectIdentifier.init))
        let captureAngleStore = captureAngleStore
        observations = [
            coordinator.observe(\.videoRotationAngleForHorizonLevelPreview, options: [.initial, .new]) {
                [weak self] coordinator, _ in
                let angle = coordinator.videoRotationAngleForHorizonLevelPreview
                // Updates arrive on the main queue (AVCaptureDevice.h); `.initial` runs here.
                MainActor.assumeIsolated { self?.applyPreviewAngle(angle) }
            },
            coordinator.observe(\.videoRotationAngleForHorizonLevelCapture, options: [.initial, .new]) {
                coordinator, _ in
                let angle = coordinator.videoRotationAngleForHorizonLevelCapture
                captureAngleStore.withLock { $0 = angle }
            },
        ]
        let rearDevice =
            device.position == .back ? device : AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back)
        guard let rearDevice else { return }
        let rear =
            device.position == .back ? coordinator : AVCaptureDevice.RotationCoordinator(device: rearDevice, previewLayer: nil)
        rearCoordinator = rear
        let rearAngleStore = rearAngleStore
        observations.append(
            rear.observe(\.videoRotationAngleForHorizonLevelCapture, options: [.initial, .new]) { rear, _ in
                let angle = rear.videoRotationAngleForHorizonLevelCapture
                rearAngleStore.withLock { $0 = angle }
            })
    }

    /// Rotates the preview layer's video, where its angle differs.
    ///
    /// - Parameter angle: The coordinator's preview angle, in degrees.
    private func applyPreviewAngle(_ angle: CGFloat) {
        previewAngleStore.withLock { [deviceID] store in
            store = deviceID.map { PreviewRotationRule.KnownAngle(deviceID: $0, angle: angle) }
        }
        guard let connection = previewLayer?.connection else { return }
        Self.turn(connection, to: angle)
    }

    /// Sets a connection's angle, if it differs and the connection supports it (only 0, 90, 180 and 270
    /// degrees are supported, `AVCaptureSession.h`).
    ///
    /// - Parameters:
    ///   - connection: The preview layer's connection.
    ///   - angle: The angle, in degrees.
    private nonisolated static func turn(_ connection: AVCaptureConnection, to angle: CGFloat) {
        guard PreviewRotationRule.sets(
            angle, over: connection.videoRotationAngle, isSupported: connection.isVideoRotationAngleSupported(angle))
        else { return }
        connection.videoRotationAngle = angle
    }
}
