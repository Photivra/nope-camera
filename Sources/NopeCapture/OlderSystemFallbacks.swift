import Foundation
import NopeCore

/// What the capture adapter does on iOS 26, where the iOS 27 exposure and aperture APIs
/// (`AVCaptureDevice.autoISO`, `autoExposureDuration`, `autoLensAperture`,
/// `AVCaptureDevice.Format.minLensAperture`, `maxLensAperture` and
/// `recommendedLensApertureStops`) don't exist (issue #287).
///
/// The adapter reads the device and calls these only in the `else` branch of its
/// `if #available(iOS 27.0, *)` checks, so the decisions are plain values that the unit tests check
/// on any iOS version. The list of every iOS 27 check and its fallback is in docs/TESTING.md,
/// "The iOS 27 APIs and their iOS 26 fallbacks".
enum OlderSystemFallbacks {
    /// The parameter to use before iOS 27: `auto` becomes `current`, since there is no auto
    /// value to pass to `setExposureModeCustom`; the others stay as they are.
    ///
    /// - Parameter parameter: The parameter `NopeCore` asked for.
    /// - Returns: The parameter the adapter can apply on iOS 26.
    static func parameter(_ parameter: DeviceControls.Parameter) -> DeviceControls.Parameter {
        parameter == .auto ? .current : parameter
    }

    /// The fixed ISO and duration for a custom exposure before iOS 27, where
    /// `setExposureModeCustom(duration:iso:)` is the only custom exposure. `NopeCore` asks for
    /// nothing else there, because the priority modes are unavailable (see
    /// ``ManualControlSupport``), so any other request is ignored.
    ///
    /// - Parameters:
    ///   - iso: The ISO parameter.
    ///   - duration: The duration parameter, in seconds.
    /// - Returns: The ISO and the duration in seconds when both are fixed values, otherwise `nil`.
    static func customExposure(
        iso: DeviceControls.Parameter, duration: DeviceControls.Parameter
    ) -> (iso: Double, seconds: Double)? {
        guard case .value(let isoValue) = iso, case .value(let seconds) = duration else { return nil }
        return (isoValue, seconds)
    }

    /// The camera's aperture from what the system reports.
    ///
    /// - Parameters:
    ///   - minimum: The format's `minLensAperture`, or `nil` before iOS 27.
    ///   - maximum: The format's `maxLensAperture`, or `nil` before iOS 27.
    ///   - stops: The format's `recommendedLensApertureStops`, widest first (empty before iOS 27).
    ///   - lensAperture: The device's fixed `lensAperture`, available on every version.
    /// - Returns: The iOS 27 range when it is known and valid, otherwise the fixed `lensAperture`.
    static func aperture(minimum: Double?, maximum: Double?, stops: [Double], lensAperture: Double) -> ApertureRange {
        guard let minimum, let maximum, minimum > 0, maximum >= minimum else { return .fixed(lensAperture) }
        return ApertureRange(
            minimumFNumber: minimum, maximumFNumber: maximum, recommendedStops: stops.isEmpty ? [minimum] : stops)
    }
}
