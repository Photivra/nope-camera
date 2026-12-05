#if DEBUG
// Debug-only: the Light Meter's simulated readings for the UI tests (issue #184). Compiled only
// in the Debug configuration.

import Foundation
import NopeCore

/// The readings of the Light Meter scenarios of ``SimulatedCameraLaunch``. They simulate the
/// camera's exposure reading only; the Light Meter is reached through its real Pro Tools row.
enum SimulatedMeterReading {
    /// ISO 400 at 1/250 s and f/1.48, 1.3 stops over the meter: EV 8.4 at ISO 100.
    static let over = ExposureReading(
        iso: 400, exposureDuration: 1.0 / 250.0, exposureOffset: 1.3, lensPosition: 0.5, aperture: 1.48,
        whiteBalance: WhiteBalance(temperature: 5200))

    /// The same exposure, 0.7 stops under the meter: EV 6.4 at ISO 100.
    static let under = ExposureReading(
        iso: 400, exposureDuration: 1.0 / 250.0, exposureOffset: -0.7, lensPosition: 0.5, aperture: 1.48,
        whiteBalance: WhiteBalance(temperature: 5200))

    /// The simulated wide lens at its highest ISO and longest shutter, 3 stops under the meter.
    static let tooDark = ExposureReading(
        iso: 12_096, exposureDuration: 1, exposureOffset: -3, lensPosition: 0.5, aperture: 1.48,
        whiteBalance: WhiteBalance(temperature: 3200))

    /// How many readings each of ``over`` and ``under`` lasts in turn: eight, two seconds at the
    /// simulated interval of a quarter second.
    static let readingsPerTurn = 8

    /// How many turns of ``over`` then ``under``: 75, five minutes, longer than any test waits.
    static let turns = 75

    /// Over, then under, in turn: the reading changes every two seconds, so a test sees the page
    /// follow it, and sees Hold keep one.
    static let alternating: [ExposureReading] = Array(
        repeating: Array(repeating: over, count: readingsPerTurn) + Array(repeating: under, count: readingsPerTurn),
        count: turns
    ).flatMap { $0 }

    /// The backend for a Light Meter scenario.
    ///
    /// - Parameters:
    ///   - scenario: `lightMeter`, `lightMeterDark` or `lightMeterInterrupted`.
    ///   - lenses: The lenses with manual controls.
    /// - Returns: The backend.
    static func backend(for scenario: SimulatedCameraLaunch.Scenario, lenses: [Lens]) -> SimulatedCaptureBackend {
        let capabilities = DeviceCapabilities(lenses: lenses)
        switch scenario {
        case .lightMeterDark:
            return SimulatedCaptureBackend(
                permission: .authorized, capabilities: capabilities, reading: tooDark, readingCount: 1200,
                readingInterval: SimulatedCameraLaunch.readingInterval)
        case .lightMeterInterrupted:
            return SimulatedCaptureBackend(
                permission: .authorized, capabilities: capabilities, eventsAfterStart: [.interrupted(.inUseElsewhere)],
                readingSequence: alternating, readingInterval: SimulatedCameraLaunch.readingInterval)
        default:
            return SimulatedCaptureBackend(
                permission: .authorized, capabilities: capabilities, readingSequence: alternating,
                readingInterval: SimulatedCameraLaunch.readingInterval)
        }
    }
}
#endif
