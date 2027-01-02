import Foundation

/// The app's timings and warning thresholds (decision 211, item A18): when the idle camera pauses,
/// when the viewfinder's rate is lowered, when the storage and battery warnings show, the charge
/// at which a series stops, how dim the screen goes during a series, the Live Activity's times, and
/// how long a closed hint stays away.
///
/// Stability: stable since 1.2.
///
/// There is no default (decision 209): an app passes its options to ``NopeConfiguration``, to
/// ``CameraModel``, to ``SeriesScreenKeeper`` and to ``LiveActivityCoordinator``. Only
/// ``steadyHintQuietTime``, ``flickerHintQuietTime``, ``tooBrightHintQuietTime``,
/// ``closeUpHintQuietTime``, ``recordingLockSettleTime`` and
/// ``recordingPauseLimit``, added in 1.3, have a default, so that calls written for 1.2 compile.
///
/// What stays fixed whatever an app passes (AGENTS.md, "Battery"): the camera session stops in
/// the background, on interruptions and after the idle pause; a series runs the viewfinder at its
/// full rate; and the limits that follow a measured failure or protect memory (requests in
/// flight, the save queue) are the package's.
///
/// Each value is kept within its bounds when the options are made: a value below them is read as
/// the lowest, above them as the highest; a level that is not a number is read as the lowest. The
/// bounds are the package's choice, not measured limits: each keeps the rule working (the camera
/// still pauses, a warning still shows before the device is empty, the screen stays readable).
///
/// ```swift
/// let timing = TimingOptions(
///     idlePause: .seconds(120), previewIdleDelay: .seconds(10), constrainedPreviewIdleDelay: .seconds(3),
///     lowStoragePhotoCount: 25, lowBatteryLevel: 0.05, seriesStopBatteryLevel: 0.1,
///     dimmedBrightness: 0.1, liveActivityStaleMarginSeconds: 30, liveActivitySavingStaleSeconds: 60,
///     liveActivityUnattendedStaleSeconds: 600, liveActivityMinimumUpdateInterval: 30,
///     liveActivityEndedDuration: 120)
/// ```
public struct TimingOptions: Equatable, Sendable {
    /// The idle pause's bounds: 10 seconds to 1 hour. The upper bound keeps the camera from
    /// running unused for long (AGENTS.md, "Battery").
    public static let idlePauseRange: ClosedRange<Duration> = .seconds(10) ... .seconds(3600)

    /// The bounds of both viewfinder idle delays: 1 second to 10 minutes.
    public static let previewIdleDelayRange: ClosedRange<Duration> = .seconds(1) ... .seconds(600)

    /// The storage warning's bounds, in photos: 1 to 1000.
    public static let lowStoragePhotoCountRange = 1...1000

    /// The bounds of the battery warning's and the series' stop levels: 1% to 50% of a charge.
    /// Above 0, so a level is always reached before the battery is empty.
    public static let batteryLevelRange = 0.01...0.5

    /// The dimmed brightness's bounds: 0.01 to 1. Above 0, so the screen still shows the
    /// series' progress.
    public static let dimmedBrightnessRange = 0.01...1.0

    /// The Live Activity's stale margin's bounds, in seconds: 0 to 1 hour.
    public static let liveActivityStaleMarginRange = 0.0...3600.0

    /// The bounds of the time saving content stays current and of the shortest time between two
    /// updates, in seconds: 1 second to 1 hour.
    public static let liveActivityShortTimeRange = 1.0...3600.0

    /// The bounds of the time content that expects nothing stays current, in seconds: 1 second to
    /// 1 day.
    public static let liveActivityUnattendedStaleRange = 1.0...86_400.0

    /// The bounds of the time an ended activity stays on the Lock Screen, in seconds: 0 to 4
    /// hours.
    public static let liveActivityEndedDurationRange = 0.0...14_400.0

    /// The bounds of the time a closed steady hint stays away: 0 to 1 day.
    public static let steadyHintQuietTimeRange: ClosedRange<Duration> = .zero ... .seconds(86_400)

    /// The bounds of the time a closed flicker hint stays away: 0 to 1 day.
    public static let flickerHintQuietTimeRange: ClosedRange<Duration> = .zero ... .seconds(86_400)

    /// The bounds of the time a closed too bright hint stays away: 0 to 1 day.
    public static let tooBrightHintQuietTimeRange: ClosedRange<Duration> = .zero ... .seconds(86_400)

    /// The bounds of the time a closed close-up hint stays away: 0 to 1 day.
    public static let closeUpHintQuietTimeRange: ClosedRange<Duration> = .zero ... .seconds(86_400)

    /// The bounds of the time the camera gets to finish adjusting before a recording locks its values:
    /// 0 to 5 seconds.
    public static let recordingLockSettleTimeRange: ClosedRange<Duration> = .zero ... .seconds(5)

    /// The bounds of the time a recording may stay paused: 0 to 1 hour. The upper bound keeps the camera
    /// from running for a recording that was forgotten (AGENTS.md, "Battery").
    public static let recordingPauseLimitRange: ClosedRange<Duration> = .zero ... .seconds(3600)

    /// The time without activity before the camera pauses (``IdlePause``).
    public let idlePause: Duration

    /// How long the camera screen goes untouched before the viewfinder's rate is lowered
    /// (``PreviewRateRule``).
    public let previewIdleDelay: Duration

    /// The same wait at a serious heat level or in Low Power Mode, where the preview's cost should
    /// be the first thing lowered (Apple asks apps to reduce work at the serious thermal state:
    /// [ProcessInfo.ThermalState.serious](https://developer.apple.com/documentation/foundation/processinfo/thermalstate/serious)).
    public let constrainedPreviewIdleDelay: Duration

    /// Below this many photos, the storage warning shows (``DeviceStatus/storageWarning(bytesPerPhoto:)``).
    public let lowStoragePhotoCount: Int

    /// At or below this charge, from 0 to 1, unplugged, the battery warning shows
    /// (``DeviceStatus/batteryWarning``).
    public let lowBatteryLevel: Double

    /// At or below this charge, from 0 to 1, unplugged, an astro run, a focus bracket, and an
    /// interval series with its low-battery stop on, stop before the next frame.
    public let seriesStopBatteryLevel: Double

    /// The brightness while the screen is dimmed during a series or by Keep Screen On, from 0 to
    /// 1 (``SeriesScreenKeeper``). A screen already this dark or darker isn't changed.
    public let dimmedBrightness: Double

    /// The time added after a Live Activity's next expected change before its content counts as
    /// out of date, in seconds (``LiveActivityContent/staleDate(sentAt:nextChange:changeSeconds:leftScreenAt:timing:)``).
    public let liveActivityStaleMarginSeconds: Double

    /// How long Live Activity content that says photos are being saved stays current after it was
    /// sent, in seconds.
    public let liveActivitySavingStaleSeconds: Double

    /// How long Live Activity content that expects nothing until the app is opened stays current
    /// after the app left the screen, in seconds.
    public let liveActivityUnattendedStaleSeconds: Double

    /// The shortest time between two Live Activity updates that change only the counts, in
    /// seconds, while the app is in the foreground and the activity isn't on screen
    /// (``LiveActivityCoordinator``).
    public let liveActivityMinimumUpdateInterval: Double

    /// How long an activity that ended while the app was out of the foreground stays on the Lock
    /// Screen, in seconds.
    public let liveActivityEndedDuration: Double

    /// The shortest time "Hold it steady or use a tripod." stays away once the person closed it
    /// (``AutoControlIntent/dismissSteadyHint``), whatever the shutter, the lens or the mode does
    /// meanwhile. After it, the hint returns the next time the shutter becomes too slow to hold.
    /// Zero: it returns as soon as that happens. It is measured on the monotonic clock and never
    /// stored, so it ends with the app's process.
    public let steadyHintQuietTime: Duration

    /// The shortest time the hint that the lights may flicker in the video stays away once the person
    /// closed it (``AutoControlIntent/dismissFlickerHint``), whatever the light, the shutter, the lens
    /// or the mode does meanwhile. After it, the hint returns the next time the camera finds flicker.
    /// Measured and kept as ``steadyHintQuietTime`` is, and apart from it.
    public let flickerHintQuietTime: Duration

    /// The shortest time the hint that the video is too bright for the shutter stays away once the
    /// person closed it (``AutoControlIntent/dismissTooBrightHint``), whatever the light, the shutter,
    /// the lens or the mode does meanwhile. After it, the hint returns the next time the picture is too
    /// bright. Measured and kept as ``steadyHintQuietTime`` is, and apart from it.
    public let tooBrightHintQuietTime: Duration

    /// The shortest time the hint that the subject may be too close to focus stays away once the
    /// person closed it (``AutoControlIntent/dismissCloseUpSuggestion``), through lens changes too.
    /// A closed hint also stays away until the lens changes: it can return after the first lens
    /// change once this time has passed. Zero: after the next lens change, as in 1.2. Measured and
    /// kept as ``steadyHintQuietTime`` is, and apart from it.
    public let closeUpHintQuietTime: Duration

    /// The longest time a recording waits for the camera to finish adjusting before its exposure and
    /// white balance are locked (``VideoSettings/locksExposureAndWhiteBalance``), as when it starts just
    /// after the camera opened. A camera that isn't adjusting is locked at once. Zero: always at once.
    public let recordingLockSettleTime: Duration

    /// How long a recording may stay paused (``VideoIntent/pauseRecording``) before it is stopped and
    /// saved, because the camera goes on running meanwhile (``RecordingEnd/pausedTooLong``). Zero: the
    /// app offers no pause (``CameraModel/offersRecordingPause``).
    public let recordingPauseLimit: Duration

    /// Creates options. Every argument but the last six is required: the package chooses none.
    ///
    /// - Parameters:
    ///   - idlePause: The time without activity before the camera pauses, within
    ///     ``idlePauseRange``.
    ///   - previewIdleDelay: The time untouched before the viewfinder's rate is lowered, within
    ///     ``previewIdleDelayRange``.
    ///   - constrainedPreviewIdleDelay: The same at a serious heat level or in Low Power Mode,
    ///     within ``previewIdleDelayRange``.
    ///   - lowStoragePhotoCount: The photos below which the storage warning shows, within
    ///     ``lowStoragePhotoCountRange``.
    ///   - lowBatteryLevel: The charge at which the battery warning shows, within
    ///     ``batteryLevelRange``.
    ///   - seriesStopBatteryLevel: The charge at which a series stops, within
    ///     ``batteryLevelRange``.
    ///   - dimmedBrightness: The dimmed screen's brightness, within ``dimmedBrightnessRange``.
    ///   - liveActivityStaleMarginSeconds: The Live Activity's stale margin, within
    ///     ``liveActivityStaleMarginRange``.
    ///   - liveActivitySavingStaleSeconds: How long saving content stays current, within
    ///     ``liveActivityShortTimeRange``.
    ///   - liveActivityUnattendedStaleSeconds: How long content that expects nothing stays
    ///     current, within ``liveActivityUnattendedStaleRange``.
    ///   - liveActivityMinimumUpdateInterval: The shortest time between two count updates, within
    ///     ``liveActivityShortTimeRange``.
    ///   - liveActivityEndedDuration: How long an ended activity stays, within
    ///     ``liveActivityEndedDurationRange``.
    ///   - steadyHintQuietTime: The shortest time a closed steady hint stays away, within
    ///     ``steadyHintQuietTimeRange``. Zero by default, as in 1.2.
    ///   - flickerHintQuietTime: The shortest time a closed flicker hint stays away, within
    ///     ``flickerHintQuietTimeRange``. Zero by default.
    ///   - tooBrightHintQuietTime: The shortest time a closed too bright hint stays away, within
    ///     ``tooBrightHintQuietTimeRange``. Zero by default.
    ///   - closeUpHintQuietTime: The shortest time a closed close-up hint stays away, within
    ///     ``closeUpHintQuietTimeRange``. Zero by default, as in 1.2.
    ///   - recordingLockSettleTime: The longest wait before a recording locks exposure and white
    ///     balance, within ``recordingLockSettleTimeRange``. Zero by default: no wait.
    ///   - recordingPauseLimit: The longest time a recording stays paused, within
    ///     ``recordingPauseLimitRange``. Zero by default: no pause.
    public init(
        idlePause: Duration, previewIdleDelay: Duration, constrainedPreviewIdleDelay: Duration,
        lowStoragePhotoCount: Int, lowBatteryLevel: Double, seriesStopBatteryLevel: Double, dimmedBrightness: Double,
        liveActivityStaleMarginSeconds: Double, liveActivitySavingStaleSeconds: Double,
        liveActivityUnattendedStaleSeconds: Double, liveActivityMinimumUpdateInterval: Double,
        liveActivityEndedDuration: Double, steadyHintQuietTime: Duration = .zero,
        flickerHintQuietTime: Duration = .zero, tooBrightHintQuietTime: Duration = .zero, closeUpHintQuietTime: Duration = .zero,
        recordingLockSettleTime: Duration = .zero,
        recordingPauseLimit: Duration = .zero
    ) {
        self.idlePause = Self.clamped(idlePause, to: Self.idlePauseRange)
        self.previewIdleDelay = Self.clamped(previewIdleDelay, to: Self.previewIdleDelayRange)
        self.constrainedPreviewIdleDelay = Self.clamped(constrainedPreviewIdleDelay, to: Self.previewIdleDelayRange)
        self.lowStoragePhotoCount = ViewerLimits.clamped(lowStoragePhotoCount, to: Self.lowStoragePhotoCountRange)
        self.lowBatteryLevel = DevelopmentOptions.clamped(lowBatteryLevel, to: Self.batteryLevelRange)
        self.seriesStopBatteryLevel = DevelopmentOptions.clamped(seriesStopBatteryLevel, to: Self.batteryLevelRange)
        self.dimmedBrightness = DevelopmentOptions.clamped(dimmedBrightness, to: Self.dimmedBrightnessRange)
        self.liveActivityStaleMarginSeconds = DevelopmentOptions.clamped(
            liveActivityStaleMarginSeconds, to: Self.liveActivityStaleMarginRange)
        self.liveActivitySavingStaleSeconds = DevelopmentOptions.clamped(
            liveActivitySavingStaleSeconds, to: Self.liveActivityShortTimeRange)
        self.liveActivityUnattendedStaleSeconds = DevelopmentOptions.clamped(
            liveActivityUnattendedStaleSeconds, to: Self.liveActivityUnattendedStaleRange)
        self.liveActivityMinimumUpdateInterval = DevelopmentOptions.clamped(
            liveActivityMinimumUpdateInterval, to: Self.liveActivityShortTimeRange)
        self.liveActivityEndedDuration = DevelopmentOptions.clamped(
            liveActivityEndedDuration, to: Self.liveActivityEndedDurationRange)
        self.steadyHintQuietTime = Self.clamped(steadyHintQuietTime, to: Self.steadyHintQuietTimeRange)
        self.flickerHintQuietTime = Self.clamped(flickerHintQuietTime, to: Self.flickerHintQuietTimeRange)
        self.tooBrightHintQuietTime = Self.clamped(tooBrightHintQuietTime, to: Self.tooBrightHintQuietTimeRange)
        self.closeUpHintQuietTime = Self.clamped(closeUpHintQuietTime, to: Self.closeUpHintQuietTimeRange)
        self.recordingLockSettleTime = Self.clamped(recordingLockSettleTime, to: Self.recordingLockSettleTimeRange)
        self.recordingPauseLimit = Self.clamped(recordingPauseLimit, to: Self.recordingPauseLimitRange)
    }

    /// A duration kept in a range.
    ///
    /// - Parameters:
    ///   - value: The duration.
    ///   - range: The range.
    /// - Returns: The duration, or the nearer end of the range.
    static func clamped(_ value: Duration, to range: ClosedRange<Duration>) -> Duration {
        min(max(value, range.lowerBound), range.upperBound)
    }
}
