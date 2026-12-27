#if DEBUG
// Debug-only: the Light Meter's simulated readings for the UI tests (issue #184). Compiled only
// in the Debug configuration.

import Foundation
import NopeCore
import Synchronization

/// The readings of the Light Meter scenarios of ``SimulatedCameraLaunch``. They simulate the
/// camera's exposure reading only; the Light Meter is reached through its real Manual Tools row. In
/// the `lightMeter` scenario the reading also moves with the metering spot (issue #243).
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

    /// The time between two readings of ``everyFrame``: one frame at 30 frames a second, the rate
    /// a camera reports its exposure at while the preview runs.
    static let frameInterval = 1.0 / 30.0

    /// ``over`` with its offset moved by 0 to 0.04 stops, a different value in each of five
    /// frames in turn, for five minutes: the reading changes every frame, as on a device, while
    /// the page's value, to a tenth of a stop, stays EV 8.4.
    static let everyFrame: [ExposureReading] = (0..<9000).map { frame in
        ExposureReading(
            iso: over.iso, exposureDuration: over.exposureDuration, exposureOffset: over.exposureOffset + Double(frame % 5) * 0.01,
            lensPosition: over.lensPosition, aperture: over.aperture, whiteBalance: over.whiteBalance)
    }

    /// How far the reading moves, in EV, when Spot meters at each of the nine places
    /// (``MeteringSpotPlace``), so a UI test can tell the places apart (issue #243): a stop per
    /// column and three tenths of a stop per row away from the middle, so every place differs and
    /// the middle reads as before. A tapped point auto exposure meters at moves the reading the
    /// same way, so a tap that wrongly moved the metering outside Spot shows.
    ///
    /// - Parameter spot: Where the meter reads, in the camera's coordinates (the simulated preview
    ///   doesn't convert them), or `nil` for the middle.
    /// - Returns: The change of the offset, in EV.
    static func shift(at spot: FramePoint?) -> Double {
        guard let spot else { return 0 }
        let place = MeteringSpotPlace.nearest(to: spot).rawValue
        return Double(place % 3 - 1) + Double(place / 3 - 1) * 0.3
    }

    /// The lenses with an exposure point where they offer Spot, as a camera that meters a chosen
    /// region has (`AVCaptureDevice.isExposurePointOfInterestSupported`), so the Light Meter's
    /// picture takes taps in Spot.
    ///
    /// - Parameter lenses: The lenses with manual controls.
    /// - Returns: The same lenses, with the exposure point added.
    static func withExposurePoint(_ lenses: [Lens]) -> [Lens] {
        lenses.map { lens in
            let controls = lens.manualControls
            guard controls.meteringModes.contains(.spot) else { return lens }
            let pointed = ManualCapabilities(
                supportsManualExposure: controls.supportsManualExposure, supportsShutterPriority: controls.supportsShutterPriority,
                supportsISOPriority: controls.supportsISOPriority, supportsAperturePriority: controls.supportsAperturePriority,
                exposureCompensationRange: controls.exposureCompensationRange, supportsExposureLock: controls.supportsExposureLock,
                supportsAutoFocus: controls.supportsAutoFocus, supportsFocusLock: controls.supportsFocusLock,
                supportsManualFocus: controls.supportsManualFocus, supportsManualWhiteBalance: controls.supportsManualWhiteBalance,
                meteringModes: controls.meteringModes, supportsFocusPoint: controls.supportsFocusPoint, supportsExposurePoint: true,
                supportsNearFocusLimit: controls.supportsNearFocusLimit, supportsSmoothFocus: controls.supportsSmoothFocus)
            return Lens(
                id: lens.id, kind: lens.kind, bayerRAWFormat: lens.bayerRAWFormat, processedFallback: lens.processedFallback,
                magnification: lens.magnification, isoRange: lens.isoRange, exposureDurationRange: lens.exposureDurationRange,
                aperture: lens.aperture, maxBracketedPhotoCount: lens.maxBracketedPhotoCount,
                photoDimensions: lens.photoDimensions, manualControls: pointed, equivalentFocalLength: lens.equivalentFocalLength,
                flashModes: lens.flashModes, hasTorch: lens.hasTorch, distortionCorrection: lens.distortionCorrection,
                minimumFocusDistance: lens.minimumFocusDistance, reportsStabilization: lens.reportsStabilization,
                reportsFlicker: lens.reportsFlicker)
        }
    }

    /// The backend for a Light Meter scenario.
    ///
    /// - Parameters:
    ///   - scenario: `lightMeter`, `lightMeterDark`, `lightMeterInterrupted` or
    ///     `lightMeterEveryFrame`.
    ///   - lenses: The lenses with manual controls.
    /// - Returns: The backend: for `lightMeter`, one whose reading follows the metering spot
    ///   (``SpotMeteringBackend``).
    static func backend(for scenario: SimulatedCameraLaunch.Scenario, lenses: [Lens]) -> any CaptureBackend {
        let capabilities = DeviceCapabilities(lenses: withExposurePoint(lenses))
        switch scenario {
        case .lightMeterDark:
            return SimulatedCaptureBackend(
                permission: .authorized, capabilities: capabilities, reading: tooDark, readingCount: 1200,
                readingInterval: SimulatedCameraLaunch.readingInterval, capturePreference: NopeConfiguration.app.capture.preference)
        case .lightMeterInterrupted:
            return SimulatedCaptureBackend(
                permission: .authorized, capabilities: capabilities, eventsAfterStart: [.interrupted(.inUseElsewhere)],
                readingSequence: alternating, readingInterval: SimulatedCameraLaunch.readingInterval, capturePreference: NopeConfiguration.app.capture.preference)
        case .lightMeterEveryFrame:
            return SpotMeteringBackend(
                simulated: SimulatedCaptureBackend(permission: .authorized, capabilities: capabilities, capturePreference: NopeConfiguration.app.capture.preference),
                readings: everyFrame, interval: frameInterval)
        default:
            return SpotMeteringBackend(
                simulated: SimulatedCaptureBackend(permission: .authorized, capabilities: capabilities, capturePreference: NopeConfiguration.app.capture.preference),
                readings: alternating, interval: SimulatedCameraLaunch.readingInterval)
        }
    }
}

/// The `lightMeter` scenario's backend: a ``SimulatedCaptureBackend`` whose readings move with
/// the metering spot (``SimulatedMeterReading/shift(at:)``), as a camera's meter does when it
/// reads another part of the scene (issue #243). Everything else is the simulated backend's.
final class SpotMeteringBackend: ManualCaptureBackend, LightCaptureBackend, LiveViewBackend, ComparisonCaptureBackend {
    /// The simulated backend's capture preference.
    var capturePreference: CapturePreference { simulated.capturePreference }

    /// The simulated backend that answers everything else.
    let simulated: SimulatedCaptureBackend

    /// The readings, in order, before the spot's shift.
    let readings: [ExposureReading]

    /// The time between two readings, in seconds.
    let interval: Double

    /// Where the meter reads now, from the last controls applied, in the camera's coordinates:
    /// the Spot point, or a tapped point auto exposure meters at.
    private let spot = Mutex<FramePoint?>(nil)

    /// The readings stream.
    let exposureReadings: AsyncStream<ExposureReading>

    /// Feeds ``exposureReadings``.
    private let readingsContinuation: AsyncStream<ExposureReading>.Continuation

    /// Creates the backend.
    ///
    /// - Parameters:
    ///   - simulated: The simulated backend that answers everything else.
    ///   - readings: The readings, in order, before the spot's shift.
    ///   - interval: The time between two readings, in seconds.
    init(simulated: SimulatedCaptureBackend, readings: [ExposureReading], interval: Double) {
        self.simulated = simulated
        self.readings = readings
        self.interval = interval
        (exposureReadings, readingsContinuation) = AsyncStream.makeStream(of: ExposureReading.self)
    }

    /// The simulated backend's events.
    var events: AsyncStream<CaptureEvent> { simulated.events }

    /// The simulated backend's preview source.
    var previewSource: (any CameraPreviewSource)? { simulated.previewSource }

    /// The simulated backend's permission.
    func currentPermission() async -> CameraPermission { await simulated.currentPermission() }

    /// The simulated backend's answer, without a prompt.
    func requestPermission() async -> CameraPermission { await simulated.requestPermission() }

    /// The simulated backend's capabilities.
    func deviceCapabilities() async -> DeviceCapabilities { await simulated.deviceCapabilities() }

    /// Starts the simulated camera.
    ///
    /// - Parameter request: The lens and format.
    /// - Throws: What the simulated backend throws.
    func startSession(_ request: CaptureRequest) async throws(CaptureError) { try await simulated.startSession(request) }

    /// Stops the simulated camera.
    func stopSession() async { await simulated.stopSession() }

    /// Takes a simulated photo.
    ///
    /// - Parameter request: The lens and format.
    /// - Returns: The simulated photo.
    /// - Throws: What the simulated backend throws.
    func capturePhoto(_ request: CaptureRequest) async throws(CaptureError) -> CapturedPhoto {
        try await simulated.capturePhoto(request)
    }

    /// Records where the meter reads: where Spot meters, or else a tapped point that auto
    /// exposure meters at, so a tap that moved the metering outside Spot would move the reading
    /// too and a UI test would see it.
    ///
    /// - Parameter controls: The controls.
    func applyControls(_ controls: DeviceControls) async throws(CaptureError) {
        spot.withLock { $0 = controls.meteringSpot ?? controls.exposurePoint }
    }

    /// Sends ``readings`` one every ``interval`` seconds, each moved by the spot's shift at the
    /// moment it is sent.
    ///
    /// - Parameter enabled: Whether readings are on.
    func setExposureReadingsEnabled(_ enabled: Bool) async {
        guard enabled else { return }
        Task { [self] in
            for reading in readings {
                try? await Task.sleep(for: .seconds(interval))
                let shift = SimulatedMeterReading.shift(at: spot.withLock { $0 })
                readingsContinuation.yield(
                    ExposureReading(
                        iso: reading.iso, exposureDuration: reading.exposureDuration,
                        exposureOffset: reading.exposureOffset + shift, lensPosition: reading.lensPosition,
                        aperture: reading.aperture, whiteBalance: reading.whiteBalance))
            }
        }
    }

    /// Takes a simulated bracket.
    ///
    /// - Parameters:
    ///   - request: The lens and format.
    ///   - frames: The frames.
    /// - Returns: The simulated photos.
    /// - Throws: What the simulated backend throws.
    func captureBracket(_ request: CaptureRequest, frames: [BracketFrame]) async throws(CaptureError) -> [CapturedPhoto] {
        try await simulated.captureBracket(request, frames: frames)
    }

    /// Moves the simulated lens.
    ///
    /// - Parameter lensPosition: The position asked for.
    /// - Returns: The position reached.
    /// - Throws: What the simulated backend throws.
    func setFocus(lensPosition: Double) async throws(CaptureError) -> Double {
        try await simulated.setFocus(lensPosition: lensPosition)
    }

    /// The simulated torch.
    ///
    /// - Parameter level: The brightness, or `nil` for off.
    /// - Returns: The light's state.
    func setTorch(level: Double?) async -> TorchStatus { await simulated.setTorch(level: level) }

    /// The simulated live analyses.
    var frameAnalyses: AsyncStream<FrameAnalysis> { simulated.frameAnalyses }

    /// The simulated live readout's values.
    var statsReadings: AsyncStream<CameraStatsReading> { simulated.statsReadings }

    /// Asks the simulated backend for live analyses.
    ///
    /// - Parameter needs: What the live aids need.
    func setFrameAnalysis(_ needs: LiveAnalysisNeeds) async { await simulated.setFrameAnalysis(needs) }

    /// Turns the simulated live readout on or off.
    ///
    /// - Parameter enabled: Whether it is on.
    func setStatsReadingsEnabled(_ enabled: Bool) async { await simulated.setStatsReadingsEnabled(enabled) }

    /// Takes the simulated comparison photo.
    ///
    /// - Parameter request: The lens and format.
    /// - Returns: The simulated phone-processed photo.
    /// - Throws: What the simulated backend throws.
    func captureComparison(_ request: CaptureRequest) async throws(CaptureError) -> PhoneProcessedPhoto {
        try await simulated.captureComparison(request)
    }
}
#endif
