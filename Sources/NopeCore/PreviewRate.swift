import Foundation

/// How often the viewfinder's picture is refreshed (plan 3.56, part 6; issue #179).
///
/// Stability: stable since 1.2.
///
/// The rate changes only what the screen shows between photos, never a photo: the camera goes
/// back to ``full`` before every photo it takes (`SystemCaptureHardware`), and a series always
/// runs at ``full``.
public enum PreviewRate: Equatable, Sendable {
    /// The camera format's own rate.
    case full
    /// A lower rate, while nothing on the camera screen is being used.
    case reduced
}

/// When the viewfinder may run at the lower rate (plan 3.56, part 6: "a lower preview rate when
/// nothing moves and no control is in use; under serious thermal state or Low Power Mode, lower
/// preview cost first and never a silent change to a photo").
///
/// The camera model decides from what it knows (touches, controls, series, heat and Low Power
/// Mode); the hardware adds the last condition, that nothing in the picture moves, from the
/// camera's own report that it is not adjusting exposure or focus
/// (`PreviewFrameRate.applied(_:isAdjusting:zeroShutterLagOn:)` in `NopeCapture`), which also keeps
/// the full rate while zero shutter lag is on, until device check 28 shows that the lower rate
/// doesn't change a photo's exposure.
@_spi(NopeInternals) public enum PreviewRateRule {
    /// The rate the viewfinder should run at.
    ///
    /// Always ``PreviewRate/full`` while a series (a burst, a bracket, an interval, a timer, an
    /// astro or focus bracket run) is running or a control is in use; otherwise
    /// ``PreviewRate/reduced`` once the screen has gone untouched for the app's
    /// ``TimingOptions/previewIdleDelay``, or its ``TimingOptions/constrainedPreviewIdleDelay`` at
    /// a serious or critical heat level or in Low Power Mode (decision 211, item A18).
    ///
    /// - Parameters:
    ///   - idleFor: The time since the last touch, press, photo or control change, on the
    ///     monotonic clock.
    ///   - isSeriesRunning: Whether a series or a countdown is running.
    ///   - isControlInUse: Whether a control (a dial, a slider, a menu, a sheet) is open or held.
    ///   - heat: The device's heat level.
    ///   - isLowPowerMode: Whether Low Power Mode is on.
    ///   - timing: The app's timings, for the two delays.
    /// - Returns: The rate.
    public static func rate(
        idleFor: Duration, isSeriesRunning: Bool, isControlInUse: Bool, heat: HeatLevel, isLowPowerMode: Bool,
        timing: TimingOptions
    ) -> PreviewRate {
        guard !isSeriesRunning, !isControlInUse else { return .full }
        return idleFor >= delay(heat: heat, isLowPowerMode: isLowPowerMode, timing: timing) ? .reduced : .full
    }

    /// The idle delay that applies now: the constrained one at a serious or critical heat level
    /// or in Low Power Mode, otherwise the normal one.
    ///
    /// - Parameters:
    ///   - heat: The device's heat level.
    ///   - isLowPowerMode: Whether Low Power Mode is on.
    ///   - timing: The app's timings.
    /// - Returns: The delay.
    static func delay(heat: HeatLevel, isLowPowerMode: Bool, timing: TimingOptions) -> Duration {
        heat >= .serious || isLowPowerMode ? timing.constrainedPreviewIdleDelay : timing.previewIdleDelay
    }

    /// How long until the rate may next change on its own: the time left until the idle delay
    /// ends, so the model waits once instead of polling (AGENTS.md, "no timers that keep
    /// running"). `nil` when the rate is already reduced or can't be reduced now.
    ///
    /// - Parameters:
    ///   - idleFor: The time since the last activity.
    ///   - isSeriesRunning: Whether a series or a countdown is running.
    ///   - isControlInUse: Whether a control is in use.
    ///   - heat: The device's heat level.
    ///   - isLowPowerMode: Whether Low Power Mode is on.
    ///   - timing: The app's timings, for the two delays.
    /// - Returns: The wait, or `nil`.
    public static func timeUntilReduced(
        idleFor: Duration, isSeriesRunning: Bool, isControlInUse: Bool, heat: HeatLevel, isLowPowerMode: Bool,
        timing: TimingOptions
    ) -> Duration? {
        guard !isSeriesRunning, !isControlInUse else { return nil }
        let delay = delay(heat: heat, isLowPowerMode: isLowPowerMode, timing: timing)
        return idleFor < delay ? delay - idleFor : nil
    }
}

/// A backend whose viewfinder rate can be lowered (plan 3.56, part 6).
///
/// Stability: stable since 1.2.
public protocol PreviewRateBackend: CaptureBackend {
    /// Asks for a viewfinder rate. The backend goes back to the full rate by itself before every
    /// photo and when the camera starts.
    ///
    /// - Parameter rate: The rate ``PreviewRateRule`` gave.
    func setPreviewRate(_ rate: PreviewRate) async
}
