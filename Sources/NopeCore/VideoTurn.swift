import Foundation

/// The shape of a recording: which way the file lies.
///
/// Stability: stable since 1.3.
///
/// The whole frame is recorded in every case. A shape other than ``asHeld`` never cuts the picture:
/// it only fixes the angle the file is marked with, so a device held the other way records a video
/// that plays on its side, and the interface asks the person to turn it
/// (``VideoTurn/asksToTurn(shape:areaIsLandscape:isHeldAcross:)``). The raw values are stored in
/// settings and presets, so they never change.
public enum VideoShape: String, Codable, CaseIterable, Sendable {
    /// As the device is held when the recording starts: upright gives a vertical video, on its side
    /// a wide one.
    case asHeld
    /// Always wider than high, as for a television.
    case wide
    /// Always higher than wide, as for a phone held upright.
    case vertical
}

/// Which angle a recording is marked with for its shape (``VideoShape``).
///
/// Stability: stable since 1.3.
///
/// A movie file says which way it lies with one angle, set as it starts: the movie output writes it
/// as the track's matrix and never turns a pixel
/// (<https://developer.apple.com/documentation/avfoundation/avcaptureconnection/videorotationangle>).
/// The camera's picture is wider than high in every video format the package records, so an angle
/// of 0 or 180 degrees gives a wide recording and 90 or 270 a vertical one.
public enum VideoTurn {
    /// The last angles a device was held at for a wide and for a vertical recording.
    ///
    /// A device turned away from the chosen shape keeps the side it was last held on, so that turning
    /// it back gives an upright picture.
    public struct LastAngles: Equatable, Sendable {
        /// The last wide angle, in degrees clockwise, or `nil` for none yet.
        public private(set) var wide: Double?
        /// The last vertical angle, in degrees clockwise, or `nil` for none yet.
        public private(set) var vertical: Double?

        /// Creates the angles, with none held yet.
        public init() {}

        /// Takes in the angle the device is held at now.
        ///
        /// - Parameter held: The angle that makes a recording upright as the device is held, in
        ///   degrees clockwise.
        public mutating func note(_ held: Double) {
            if VideoTurn.isWide(held) { wide = held } else { vertical = held }
        }
    }

    /// The angle of a wide recording when the device was never held for one: the picture as the
    /// camera has it.
    public static let defaultWideAngle = 0.0

    /// The angle of a vertical recording when the device was never held for one: a rear camera's
    /// angle on a device held upright (`AVCaptureDevice.RotationCoordinator`).
    public static let defaultVerticalAngle = 90.0

    /// Whether an angle makes a wide recording.
    ///
    /// - Parameter angle: The angle the picture is turned by, in degrees clockwise.
    /// - Returns: `true` for a half turn or none.
    public static func isWide(_ angle: Double) -> Bool {
        angle.truncatingRemainder(dividingBy: 180) == 0
    }

    /// The angle to record with.
    ///
    /// - Parameters:
    ///   - held: The angle that makes a recording upright as the device is held now, in degrees
    ///     clockwise, or `nil` when it isn't known.
    ///   - lastWide: The last such angle that was wide, or `nil` for none.
    ///   - lastVertical: The last such angle that was vertical, or `nil` for none.
    ///   - shape: The shape recordings have.
    /// - Returns: `held` for ``VideoShape/asHeld``, and where it already gives the shape; otherwise
    ///   the last angle of that shape, or the shape's default. `nil` only for ``VideoShape/asHeld``
    ///   with an angle that isn't known.
    public static func angle(held: Double?, lastWide: Double?, lastVertical: Double?, shape: VideoShape) -> Double? {
        switch shape {
        case .asHeld:
            return held
        case .wide:
            if let held, isWide(held) { return held }
            return lastWide ?? defaultWideAngle
        case .vertical:
            if let held, !isWide(held) { return held }
            return lastVertical ?? defaultVerticalAngle
        }
    }

    /// Whether the interface asks the person to turn the device: the shape is chosen, and the device
    /// is held the other way, so a recording started now would play on its side.
    ///
    /// - Parameters:
    ///   - shape: The shape recordings have.
    ///   - areaIsLandscape: Whether the camera's picture area is wider than high.
    ///   - isHeldAcross: Whether the device is held a quarter turn from the way the area stands, as
    ///     an iPhone held sideways whose camera screen stays upright.
    /// - Returns: `true` for a wide shape on a device held upright and a vertical one on a device
    ///   held on its side; never for ``VideoShape/asHeld``.
    public static func asksToTurn(shape: VideoShape, areaIsLandscape: Bool, isHeldAcross: Bool) -> Bool {
        let isHeldUpright = areaIsLandscape == isHeldAcross
        switch shape {
        case .asHeld: return false
        case .wide: return isHeldUpright
        case .vertical: return !isHeldUpright
        }
    }
}
