import CoreGraphics

/// When the preview's rotation is set, apart from AVFoundation so it can be tested
/// (``PreviewRotation``).
///
/// Setting a connection's angle while the session runs can make iOS set the camera up again. On an
/// iPhone 16 Pro Max in ProRes (iOS 27, 2026-12-30) the main thread was held for up to 2 seconds after
/// each change of the video format, while the app set the angle again. That the angle is the cause is
/// an **assumption** until the device check in docs/TESTING.md, "The preview's rotation after a change".
/// So the angle is set only where it differs, and inside the session's own change where it is known.
struct PreviewRotationRule: Equatable {
    /// A preview angle and the camera it is for: each camera may need another (a front camera on the
    /// landscape edge of an iPad).
    struct KnownAngle: Equatable {
        /// The camera's `AVCaptureDevice.uniqueID`.
        let deviceID: String

        /// The angle, in degrees.
        let angle: CGFloat

        /// Creates a known angle.
        ///
        /// - Parameters:
        ///   - deviceID: The camera's `AVCaptureDevice.uniqueID`.
        ///   - angle: The angle, in degrees.
        init(deviceID: String, angle: CGFloat) {
            self.deviceID = deviceID
            self.angle = angle
        }
    }

    /// The camera the coordinator was made for, or `nil` without a coordinator.
    var deviceID: String?

    /// The layer the coordinator was made for, or `nil` for none.
    var layer: ObjectIdentifier?

    /// Creates the rule for a new coordinator.
    ///
    /// - Parameters:
    ///   - deviceID: The camera it was made for. Defaults to none.
    ///   - layer: The layer it was made for. Defaults to none.
    init(deviceID: String? = nil, layer: ObjectIdentifier? = nil) {
        self.deviceID = deviceID
        self.layer = layer
    }

    /// Whether the coordinator goes on: it follows this camera and this layer already. It holds the
    /// camera weakly, so one whose camera is gone is made anew.
    ///
    /// - Parameters:
    ///   - deviceID: The camera in use.
    ///   - layer: The app's preview layer.
    ///   - hasDevice: Whether the coordinator still has its camera.
    /// - Returns: Whether to keep it.
    func keepsCoordinator(for deviceID: String, layer: ObjectIdentifier?, hasDevice: Bool) -> Bool {
        hasDevice && self == PreviewRotationRule(deviceID: deviceID, layer: layer)
    }

    /// Whether a connection's angle has to be set. A connection made by a session change starts at iOS's
    /// own angle, so it is the connection's angle that is compared, never the one set last.
    ///
    /// - Parameters:
    ///   - wanted: The angle for a level picture, in degrees.
    ///   - current: The connection's angle.
    ///   - isSupported: Whether the connection supports the angle. Setting another raises an exception.
    /// - Returns: Whether to set it.
    static func sets(_ wanted: CGFloat, over current: CGFloat, isSupported: Bool) -> Bool {
        isSupported && wanted != current
    }

    /// The angle to give a new connection inside the change that makes it.
    ///
    /// - Parameters:
    ///   - deviceID: The camera being attached.
    ///   - known: The latest preview angle, and its camera.
    /// - Returns: The angle, or `nil` when none is known for this camera: it is then set after the change.
    static func angle(for deviceID: String, known: KnownAngle?) -> CGFloat? {
        known?.deviceID == deviceID ? known?.angle : nil
    }
}
