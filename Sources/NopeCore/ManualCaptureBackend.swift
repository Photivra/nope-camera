import Foundation

/// A ``CaptureBackend`` that can also set the camera's exposure, focus and white balance, report
/// what the camera is using, and take exposure brackets.
///
/// Stability: stable since 1.2.
///
/// `NopeCapture`'s AVFoundation backend and ``SimulatedCaptureBackend`` implement it. A backend
/// that doesn't simply has no manual controls: ``ManualControlsModel`` then offers none.
public protocol ManualCaptureBackend: CaptureBackend {
    /// What the camera is using now, sent while readings are on
    /// (``setExposureReadingsEnabled(_:)``), at a reduced rate. ``ManualControlsModel/observeReadings()``
    /// is its only consumer. The stream ends when the backend is released.
    var exposureReadings: AsyncStream<ExposureReading> { get }

    /// Sets exposure, focus, white balance and metering on the running camera.
    ///
    /// Starting the camera or switching lenses returns every control to automatic, so
    /// ``ManualControlsModel`` applies its controls again after each start.
    ///
    /// - Parameter controls: The controls, already checked against the lens.
    /// - Throws: ``CaptureError/notRunning`` if the camera isn't running, or
    ///   ``CaptureError/configurationFailed`` if the camera refused the change.
    func applyControls(_ controls: DeviceControls) async throws(CaptureError)

    /// Waits until the camera has finished adjusting exposure and white balance, for a short time at
    /// most: the step before both are held for a recording, so that values in between aren't kept, as
    /// when a recording starts just after the camera opened.
    ///
    /// Nothing is set on the camera. The default returns at once.
    ///
    /// - Parameter longest: The longest time to wait (``TimingOptions/recordingLockSettleTime``).
    func waitUntilSteady(atMost longest: Duration) async

    /// Turns the readings on or off. They are off by default. ``ManualControlsModel`` turns them
    /// on once the camera runs, because full auto's fast shutter rule and the close-up hint read
    /// them (issue #56); they arrive at a reduced rate and stop with the camera, so nothing is
    /// measured while the camera screen isn't in use (AGENTS.md, "Battery").
    ///
    /// - Parameter enabled: Whether to send readings.
    func setExposureReadingsEnabled(_ enabled: Bool) async

    /// Takes an exposure bracket: one separate single-frame photo per frame, nothing merged.
    ///
    /// - Parameters:
    ///   - request: The lens and format; the same as the last ``CaptureBackend/startSession(_:)``.
    ///   - frames: Each frame's exact ISO and exposure duration, no more than the lens's
    ///     ``Lens/maxBracketedPhotoCount``.
    /// - Returns: The photos, in the order of `frames`.
    /// - Throws: ``CaptureError/notRunning`` if the camera isn't running,
    ///   ``CaptureError/blankPicture`` if any frame is blank (every frame is dropped), or
    ///   ``CaptureError/captureFailed`` if the system reports an error or too few photos.
    func captureBracket(_ request: CaptureRequest, frames: [BracketFrame]) async throws(CaptureError)
        -> [CapturedPhoto]

    /// Locks focus at a lens position and waits until the camera reports it applied: the step
    /// before each frame of a focus bracket (docs/design/BRACKETING.md, section 8).
    ///
    /// The AVFoundation backend calls `setFocusModeLocked(lensPosition:completionHandler:)` and
    /// returns when its handler runs, with the `lensPosition` the device reports then. Exposure,
    /// white balance and the other controls are left as they are.
    ///
    /// - Parameter lensPosition: The position, from 0 (the closest the lens focuses) to 1 (the
    ///   farthest). It is not a distance.
    /// - Returns: The position the lens reports once the move is applied.
    /// - Throws: ``CaptureError/notRunning`` if the camera isn't running, or
    ///   ``CaptureError/configurationFailed`` if the lens's focus can't be locked at a position.
    func setFocus(lensPosition: Double) async throws(CaptureError) -> Double

    /// Reads, once, the white balance that makes a neutral surface in the middle of the picture
    /// neutral: the step behind ``ManualControlIntent/takeWhiteBalanceMeasurement``.
    ///
    /// The AVFoundation backend reads `AVCaptureDevice.grayWorldDeviceWhiteBalanceGains`, which
    /// Apple documents as assuming a neutral subject, for example a gray card, that fills the
    /// center 50% of the frame. It keeps the gains inside the camera's range and converts them to
    /// a temperature and a tint. Nothing is set on the camera, and no picture is analysed by the
    /// package. The camera doesn't say whether the surface was neutral.
    ///
    /// - Returns: The measured white balance, and whether the camera's limit was reached.
    /// - Throws: ``CaptureError/notRunning`` if the camera isn't running, or
    ///   ``CaptureError/configurationFailed`` if the lens can't hold a set white balance or gave
    ///   no usable value.
    func measureWhiteBalance() async throws(CaptureError) -> MeasuredWhiteBalance
}

extension ManualCaptureBackend {
    /// A backend that doesn't say when it adjusts: nothing is waited for.
    ///
    /// - Parameter longest: Not used.
    public func waitUntilSteady(atMost longest: Duration) async {}

    /// A backend whose focus can't be locked at a position: every request fails with
    /// ``CaptureError/configurationFailed``, so no focus bracket frame is taken.
    ///
    /// - Parameter lensPosition: The position asked for.
    /// - Returns: Never returns.
    /// - Throws: ``CaptureError/configurationFailed``, always.
    public func setFocus(lensPosition: Double) async throws(CaptureError) -> Double {
        throw .configurationFailed
    }

    /// A backend that can't measure a white balance: every request fails with
    /// ``CaptureError/configurationFailed``, so the white balance stays as it is.
    ///
    /// - Returns: Never returns.
    /// - Throws: ``CaptureError/configurationFailed``, always.
    public func measureWhiteBalance() async throws(CaptureError) -> MeasuredWhiteBalance {
        throw .configurationFailed
    }
}

/// A request an interface sends to change manual controls, wrapped in
/// ``CameraIntent/manual(_:)``.
///
/// Stability: stable since 1.2.
///
/// None of these has an effect while manual controls are off (``ManualControlsModel/isEnabled``),
/// except ``setEnabled(_:)``.
public enum ManualControlIntent: Equatable, Sendable {
    /// Turn manual controls on or off: the "Manual controls" option in Settings. Turning them
    /// off returns everything to automatic; a running interval series continues in full auto.
    case setEnabled(Bool)

    /// Set a control to a value, switching it to Manual. Units: EV for exposure compensation,
    /// ISO, seconds for the shutter, an f-number for the aperture, 0 (closest) to 1 (far) for
    /// focus, and kelvin for white balance (the tint is kept). The value is moved inside the
    /// lens's range.
    case setValue(ManualControl, Double)

    /// Set the white balance tint, switching white balance to Manual.
    case setTint(Double)

    /// Set the white balance from a preset.
    case setWhiteBalancePreset(WhiteBalancePreset)

    /// Start measuring the white balance from a neutral surface, for example a gray card: the
    /// interface outlines the middle of the picture (``WhiteBalanceMeasurement/aiming``). Nothing
    /// changes on the camera. Ignored where ``ManualControlsModel/canMeasureWhiteBalance`` is
    /// `false`.
    case beginWhiteBalanceMeasurement

    /// Measure now and hold the result: the camera's value for a neutral surface in the middle
    /// of the picture becomes the white balance, switching it to Manual
    /// (``WhiteBalance/isMeasured``). Works with or without
    /// ``beginWhiteBalanceMeasurement`` before it, so a Shortcuts action can send it alone.
    case takeWhiteBalanceMeasurement

    /// Stop measuring without a change, or dismiss the last measurement's result
    /// (``WhiteBalanceMeasurement/none``).
    case cancelWhiteBalanceMeasurement

    /// Move a control a number of steps along its ``ControlScale``, switching it to Manual.
    /// VoiceOver's adjustable action sends ±1. From a value between two marks the first step goes to
    /// the next mark.
    ///
    /// `0` steps switches the control to Manual and holds it where it is: exactly at the camera's own
    /// value, so a recording doesn't jump (the aperture at the nearest f-number its picker shows). A
    /// control set by hand already is left as it is.
    case step(ManualControl, by: Int)

    /// Set the shutter to the 180° speed for the video's frame rate
    /// (``ManualControlsModel/matchingShutter``), such as 1/48 s at 24 frames a second, switching it to
    /// Manual as ``setValue(_:_:)`` does. Ignored in Photo and in a time-lapse, which have none.
    case matchShutterToFrameRate

    /// Return one control to Auto. Exposure compensation returns to 0.
    case setAuto(ManualControl)

    /// Switch to an exposure mode: Program sets ISO and shutter to Auto; S, I and M keep or take
    /// the values in use.
    case setExposureMode(ExposureMode)

    /// Choose how auto exposure measures the scene. With manual controls off it is the Light
    /// Meter's choice: it applies only while the Light Meter page is open, and is ignored while
    /// the page is closed (``ManualControlsModel/lightMeterMetering``; issue #245). A preset
    /// never sets it in full auto, also while the page is open.
    case setMetering(MeteringMode)

    /// Lock or unlock auto exposure (AE-L).
    case setExposureLock(Bool)

    /// Lock or unlock autofocus (AF-L).
    case setFocusLock(Bool)

    /// Return every control to automatic in one step ("Set All Controls to Auto", the first row of Manual Tools).
    case allAuto

    /// Turn exposure bracketing on with settings, or off with `nil`.
    case setBracket(BracketSettings?)

    /// Choose the interval and photo count of the next interval series.
    case setInterval(IntervalSettings)

    /// Start an interval series with the chosen settings. Works in full auto too: each photo is
    /// then a full-auto photo; with manual controls on, each uses the manual settings.
    case startInterval

    /// Stop a running interval series.
    case stopInterval
}

extension ManualControlIntent {
    /// Whether the intent starts or takes a white balance measurement. ``CameraModel`` refuses
    /// both during a recording that needs one white balance from start to end.
    var measuresWhiteBalance: Bool {
        self == .beginWhiteBalanceMeasurement || self == .takeWhiteBalanceMeasurement
    }
}
