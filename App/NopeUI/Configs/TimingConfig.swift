import NopeCore

// Photivra Nope Camera's timings and warning thresholds (decision 211, item A18; decision 212). The
// package has no default: the app passes these to `CameraModel`, `SeriesScreenKeeper` and, through
// the model, `LiveActivityCoordinator`. Each value but the hints' and the recordings' is 1.1.0's;
// AppConfigurationTests pins them. Several are stated to the person (the Honesty screen's "After 3
// minutes without a touch", the warnings' and Interval Shooting's battery levels, the manual's
// facts), so a change here needs that wording reviewed.
//
// What stays fixed in the package whatever these are (AGENTS.md, "Battery"): the camera session
// stops in the background, on interruptions and after the idle pause, and a series runs the
// viewfinder at its full rate.

/// Photivra Nope Camera's timings and thresholds.
enum TimingConfig {
    /// The values, as in 1.1.0 but for the last five:
    ///
    /// - The idle pause: 3 minutes without activity (design 37.2; plan, decision table of 4.5).
    ///   Provisional: device check 28 measures the idle power and may give a reason for another
    ///   period.
    /// - The viewfinder's lower rate: after 10 seconds untouched, or 3 seconds at a serious heat
    ///   level or in Low Power Mode, so the preview's cost is the first thing lowered. Provisional,
    ///   as the idle pause (device check 28).
    /// - The storage warning below 25 photos.
    /// - The battery warning at 3% or less, unplugged: iOS itself already warns and offers Low
    ///   Power Mode at 20% (Apple Support, "Use Low Power Mode to save battery life on your
    ///   iPhone"), so the camera warns only when the battery is nearly empty.
    /// - A series (an astro run, a focus bracket, an interval series with Stop When Battery Is Low
    ///   on) stops at 10% or less, unplugged. An assumption to be checked on a device: low enough
    ///   not to stop a run the person can still finish, high enough to leave charge for the frames
    ///   to save and the phone to be used.
    /// - The dimmed screen at brightness 0.1. An assumption to be checked on a device: dark enough
    ///   to save power, bright enough to see the progress.
    /// - The Live Activity (issues #64, #125 and #150; docs/design/release-1.1.md, 21.2): content
    ///   goes out of date 30 seconds after its next expected change (provisional until device check
    ///   23); saving content after 60 seconds, as each saved photo sends it again and iOS gives
    ///   only a short time to finish; content that expects nothing until the app is opened after
    ///   10 minutes (the maintainer's decision 66 of 2026-11-29: iOS may end the app meanwhile);
    ///   count-only updates at most every 30 seconds while the app is in the foreground (an
    ///   assumption to be checked on a device); an ended activity stays 2 minutes, "a short time
    ///   after saving finishes".
    /// - A closed steady hint stays away for at least 1 hour: the maintainer found it came back too
    ///   often (2026-12-26). The hour is a choice, not a measured value.
    /// - A closed flicker hint stays away as long, so that it doesn't nag either (2026-12-27),
    ///   and so does a closed too bright hint (2026-12-28).
    /// - A closed hint that the subject may be too close stays away as long, through lens changes too
    ///   (the maintainer's decision of 2026-12-29).
    /// - A recording that locks exposure and white balance waits at most half a second for the camera
    ///   to finish adjusting. An assumption to be checked on a device: long enough for the exposure to
    ///   settle after the camera opened, short enough after a press of the record button.
    /// - A recording that stays paused for 5 minutes is stopped and saved, so that a forgotten pause
    ///   doesn't keep the camera running. The 5 minutes are a choice, not a measured value.
    static let options = TimingOptions(
        idlePause: .seconds(180), previewIdleDelay: .seconds(10), constrainedPreviewIdleDelay: .seconds(3),
        lowStoragePhotoCount: 25, lowBatteryLevel: 0.03, seriesStopBatteryLevel: 0.1, dimmedBrightness: 0.1,
        liveActivityStaleMarginSeconds: 30, liveActivitySavingStaleSeconds: 60,
        liveActivityUnattendedStaleSeconds: 600, liveActivityMinimumUpdateInterval: 30,
        liveActivityEndedDuration: 120, steadyHintQuietTime: .seconds(3600),
        flickerHintQuietTime: .seconds(3600),
        tooBrightHintQuietTime: .seconds(3600),
        closeUpHintQuietTime: .seconds(3600),
        recordingLockSettleTime: .milliseconds(500), recordingPauseLimit: .seconds(300))

    /// The waits before the app hands the Lock Screen camera its settings again by itself, after a
    /// hand-off iOS refused (`LockScreenCopyStatus`): 5 seconds, 20 seconds, 1 minute and 2 minutes,
    /// then no more until a change, a return to the app or Try Again. On an iPhone, iOS refused the
    /// hand-off 46 seconds after a restart and accepted the same one minutes later (2026-12-29), so
    /// the waits reach past the first three minutes. The values are a choice, not measured ones.
    static let lockScreenCopyRetryDelays: [Duration] = [.seconds(5), .seconds(20), .seconds(60), .seconds(120)]
}
