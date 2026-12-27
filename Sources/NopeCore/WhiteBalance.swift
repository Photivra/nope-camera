import Foundation

/// A white balance as a color temperature and a tint, the device-independent values
/// AVFoundation converts to and from the camera's gains
/// (`AVCaptureDevice.WhiteBalanceTemperatureAndTintValues`).
///
/// Stability: stable since 1.2.
public struct WhiteBalance: Equatable, Sendable {
    /// The temperatures the app offers, in kelvin: 2500 K to 10,000 K, the range in the manual
    /// controls design. AVFoundation converts any temperature; values the camera's gains can't
    /// reach are limited to the nearest gains it accepts.
    public static let temperatureRange: ClosedRange<Double> = 2500...10_000

    /// The tints the app offers, from green (negative) to magenta (positive). A tool setting:
    /// AVFoundation converts any tint, and the camera's gain limit applies as for temperature.
    public static let tintRange: ClosedRange<Double> = -150...150

    /// The color temperature, in kelvin.
    public let temperature: Double

    /// The tint: negative toward green, positive toward magenta.
    public let tint: Double

    /// Whether the camera measured this white balance from a neutral surface
    /// (``ManualControlIntent/takeWhiteBalanceMeasurement``), rather than the person dialing it
    /// in. A measured value is used as measured (``forCamera``): ``temperatureRange`` and
    /// ``tintRange`` are the dial's ranges, and a gray card in candlelight measures below the
    /// dial's lowest temperature. Changing the temperature or the tint, or choosing a preset,
    /// makes it an ordinary one again.
    ///
    /// Stability: stable since 1.3.
    public let isMeasured: Bool

    /// Creates a white balance.
    ///
    /// - Parameters:
    ///   - temperature: The color temperature, in kelvin.
    ///   - tint: The tint. Defaults to 0, no tint.
    ///   - isMeasured: Whether the camera measured it from a neutral surface. Defaults to `false`.
    public init(temperature: Double, tint: Double = 0, isMeasured: Bool = false) {
        self.temperature = temperature
        self.tint = tint
        self.isMeasured = isMeasured
    }

    /// The same white balance with both values inside ``temperatureRange`` and ``tintRange``, as
    /// one the person dialed in: it is no longer a measured one.
    public var limited: WhiteBalance {
        WhiteBalance(
            temperature: temperature.limited(to: Self.temperatureRange), tint: tint.limited(to: Self.tintRange))
    }

    /// The white balance the camera is asked for: a measured one as it was measured, any other
    /// inside the dial's ranges (``limited``). The camera's own gain limit applies to both, where
    /// the gains are set.
    public var forCamera: WhiteBalance {
        isMeasured ? self : limited
    }
}

/// What the camera measured for a neutral surface in the middle of the picture
/// (``ManualCaptureBackend/measureWhiteBalance()``).
///
/// Stability: stable since 1.3.
public struct MeasuredWhiteBalance: Equatable, Sendable {
    /// The white balance that makes the surface neutral, marked as measured
    /// (``WhiteBalance/isMeasured``).
    public let whiteBalance: WhiteBalance

    /// Whether the camera's own limit was reached: the measurement asked for more correction than
    /// the camera can make, and ``whiteBalance`` is the nearest it accepts. An interface says so.
    public let isAtCameraLimit: Bool

    /// Creates a measurement.
    ///
    /// - Parameters:
    ///   - temperature: The color temperature, in kelvin.
    ///   - tint: The tint: negative toward green, positive toward magenta.
    ///   - isAtCameraLimit: Whether the camera's limit was reached. Defaults to `false`.
    public init(temperature: Double, tint: Double, isAtCameraLimit: Bool = false) {
        whiteBalance = WhiteBalance(temperature: temperature, tint: tint, isMeasured: true)
        self.isAtCameraLimit = isAtCameraLimit
    }

    /// Whether the values can be used: both are finite numbers and the temperature is above zero.
    /// A camera that can't measure may report anything else.
    var isUsable: Bool {
        whiteBalance.temperature.isFinite && whiteBalance.tint.isFinite && whiteBalance.temperature > 0
    }
}

/// Where a white balance measurement stands (``ManualControlsModel/whiteBalanceMeasurement``).
///
/// Stability: stable since 1.3.
///
/// The camera reports gains for a neutral surface in the middle of the picture, for example a
/// gray card (`AVCaptureDevice.grayWorldDeviceWhiteBalanceGains`). It gives no sign of whether
/// the surface was neutral, so no state here says that it was: an interface must not claim it.
public enum WhiteBalanceMeasurement: Equatable, Sendable {
    /// Nothing is being measured, and there is no result to show.
    case none

    /// The person is placing the surface: an interface outlines the middle of the picture and
    /// offers Set and Cancel. The camera's white balance is unchanged.
    case aiming

    /// The last measurement was taken and the camera holds it. The value is
    /// ``ManualSettings/whiteBalance``.
    case held

    /// As ``held``, but the camera's limit was reached, so the nearest white balance it accepts
    /// is held (``MeasuredWhiteBalance/isAtCameraLimit``).
    case heldAtCameraLimit

    /// The last measurement gave no usable value, or the camera refused it. The white balance is
    /// what it was before.
    case failed
}

/// Common white balance starting points.
///
/// Stability: stable since 1.2.
///
/// The temperatures are the conventional photographic values for each light, not measurements
/// of a scene; the person can adjust them.
public enum WhiteBalancePreset: String, Equatable, Hashable, Sendable, CaseIterable {
    /// Tungsten (incandescent) light, 3200 K.
    case tungsten
    /// Fluorescent light, 4000 K.
    case fluorescent
    /// Direct daylight, 5500 K.
    case daylight
    /// An overcast sky, 6500 K.
    case cloudy
    /// Open shade, 7500 K.
    case shade

    /// The preset's white balance, with no tint.
    public var whiteBalance: WhiteBalance {
        switch self {
        case .tungsten: WhiteBalance(temperature: 3200)
        case .fluorescent: WhiteBalance(temperature: 4000)
        case .daylight: WhiteBalance(temperature: 5500)
        case .cloudy: WhiteBalance(temperature: 6500)
        case .shade: WhiteBalance(temperature: 7500)
        }
    }
}

extension Double {
    /// The value, moved to the nearest end of a range when it lies outside.
    ///
    /// - Parameter range: The allowed values.
    /// - Returns: The value inside the range.
    func limited(to range: ClosedRange<Double>) -> Double {
        Swift.min(Swift.max(self, range.lowerBound), range.upperBound)
    }
}
