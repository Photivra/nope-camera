import Foundation

/// Whether the camera's geometric distortion correction is applied to a lens's processed photos,
/// as far as the camera reports it (issue #80; decision 211, item A7).
///
/// Stability: stable since 1.2.
///
/// Geometric distortion correction reshapes the picture to lessen a wide lens's fisheye effect,
/// so it changes pixels. Where the camera lets apps turn it off, the app decides: the person's
/// choice in ``NopeSettings/correctsDistortion``, whose first value each app writes in its
/// ``FactorySettings/correctsDistortion``, and which reaches the camera through
/// ``CameraIntent/setDistortionCorrection(_:)`` and ``CaptureRequest/correctsDistortion``.
/// Apple's documentation says "RAW photo captures never have GDC applied, regardless of the value
/// of AVCaptureDevice.geometricDistortionCorrectionEnabled" (`AVCaptureDevice.h`,
/// `geometricDistortionCorrectionSupported`), so this matters only for a processed photo; a DNG
/// is the same either way. An interface discloses it in the lens's processing note and in the
/// photo's details.
///
/// The value is what the camera reports and what the app asked for, not a measurement: whether a
/// lens that offers no switch corrects its photos anyway is checked on real devices
/// (`docs/TESTING.md`).
public enum DistortionCorrection: Equatable, Sendable, CaseIterable {
    /// The camera lets apps turn the correction off
    /// (`AVCaptureDevice.isGeometricDistortionCorrectionSupported` is `true`), and the app turns
    /// it off.
    case turnedOff

    /// The camera lets apps turn the correction off
    /// (`AVCaptureDevice.isGeometricDistortionCorrectionSupported` is `true`), and the app leaves
    /// it on (`AVCaptureDevice.isGeometricDistortionCorrectionEnabled` is set to `true`), because
    /// the person or the app chose it (``NopeSettings/correctsDistortion``).
    case leftOn

    /// The camera offers apps no switch for the correction
    /// (`AVCaptureDevice.isGeometricDistortionCorrectionSupported` is `false`) and doesn't report
    /// whether its processed photos are corrected, so they may be.
    case notSwitchable

    /// Whether the camera lets apps turn the correction on or off on this lens: `true` for
    /// ``turnedOff`` and ``leftOn``.
    public var isSwitchable: Bool {
        self != .notSwitchable
    }

    /// The correction of a processed photo taken with a lens whose correction is `self`, when the
    /// app asks for the correction or not.
    ///
    /// A lens that offers no switch stays ``notSwitchable`` whatever is asked for; on any other
    /// lens the request decides.
    ///
    /// - Parameter correctsDistortion: Whether the app asks for the correction
    ///   (``CaptureRequest/correctsDistortion``).
    /// - Returns: ``leftOn`` or ``turnedOff`` for a lens with the switch, ``notSwitchable``
    ///   otherwise.
    public func applying(correctsDistortion: Bool) -> DistortionCorrection {
        guard isSwitchable else { return .notSwitchable }
        return correctsDistortion ? .leftOn : .turnedOff
    }
}
