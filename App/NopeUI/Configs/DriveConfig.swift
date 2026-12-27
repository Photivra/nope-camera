import NopeCore

// Photivra Nope Camera's lists and limits for the controls (decision 211, item A17; decision
// 212). The package has no default: the app passes these to `CameraModel` and, through
// `NopeConfiguration`, to `SettingsPresets`. Each value is 1.1.0's, so the controls offer what
// they did; AppConfigurationTests pins them. The manual states several (the most frames of a
// burst, the torch's levels, the longest preset name), and the Siri and Shortcuts actions repeat
// some as compile-time constants (Take Photo's 1 to 50 photos, Take Bracket's 3, 5 or 7 frames,
// its steps and its 3 to 50 focus frames), so a change here changes those too.
//
// What stays fixed in the package whatever these are: what the lens reports at run time (its
// most bracketed photos, its ISO and shutter ranges, the torch's 0 to 1 range), Interval
// Shooting's ranges (1 second to 1 hour, 2 to 999 photos, 1 minute to 24 hours), and the
// self-timer's longest countdown.

/// Photivra Nope Camera's lists and limits for the controls.
enum DriveConfig {
    /// The values, as in 1.1.0:
    ///
    /// - An exposure bracket of 3, 5 or 7 frames (each up to the lens's most bracketed photos),
    ///   1/3, 2/3, 1 or 2 EV apart.
    /// - A focus bracket of 3, 5, 7, 10, 12, 15, 20, 30, 40 or 50 frames; 50 is the most one
    ///   burst takes (decision 12).
    /// - An astro run of 5, 10, 20, 30, 50, 100, 200 or 300 frames.
    /// - Interval Shooting lists intervals from 1 second to 1 hour and counts from 2 to 999.
    /// - A burst of at most 50 frames (issue #46, "Limits"). An assumption to be confirmed on a
    ///   device: with RAW and HEIF at 12 MP this is under 2 GB, and memory stays bounded at any
    ///   count, because each frame is saved while the next is taken.
    /// - The torch at 10%, 25%, 50%, 75% or full: a dim level suits close subjects, which a full
    ///   torch would wash out.
    /// - A preset name of at most 40 characters: enough for a few words, and short enough to read
    ///   in one line in the lists at large text sizes.
    static let options = DriveOptions(
        exposureBracketFrameCounts: [3, 5, 7], exposureBracketSteps: [1.0 / 3.0, 2.0 / 3.0, 1, 2],
        focusBracketFrameCounts: [3, 5, 7, 10, 12, 15, 20, 30, 40, 50],
        astroFrameCounts: [5, 10, 20, 30, 50, 100, 200, 300],
        listedIntervals: [1, 2, 3, 5, 10, 15, 20, 30, 60, 120, 300, 600, 900, 1800, 3600],
        listedPhotoCounts: [2, 3, 5, 10, 20, 30, 50, 100, 200, 500, 999], maximumBurstFrames: 50,
        torchLevels: [0.1, 0.25, 0.5, 0.75, 1], maximumPresetNameLength: 40)!
}
