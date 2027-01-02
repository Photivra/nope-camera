import AppIntents

/// The app's App Shortcuts: the Siri phrases that work without setting anything up (issue #62).
///
/// Each phrase names the app through `.applicationName`, as App Intents requires. The phrases
/// are localized in all launch languages in `AppShortcuts.xcstrings`. Siri also knows the app as
/// "nope" (without the period) and "Nope Camera", from `INAlternativeAppNames` in the app's
/// Info.plist ([Apple: Specifying synonyms for your app name](https://developer.apple.com/documentation/sirikit/specifying-synonyms-for-your-app-name)).
struct NopeShortcuts: AppShortcutsProvider {
    /// Take a photo (optionally in 3 or 10 seconds), open the camera, switch lenses, the light
    /// and night mode on or off, interval shooting, a bracket, start a recording, and open Help or the
    /// Light Meter. Apple allows at most ten App Shortcuts per app; this lists all ten (the light
    /// and night mode each take one, with On or Off in the phrase, issue #195, and interval
    /// shooting one, with Start or Stop, issue #390).
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: TakePhotoIntent(),
            phrases: [
                "Take a photo with \(.applicationName)",
                "Take a picture with \(.applicationName)",
                "Take a photo in \(\.$delay) with \(.applicationName)",
                // What people say (issue #126): "Tell nope to take a photo" matched none of the
                // phrases above. Added, never renamed: a shipped phrase is a contract.
                "Tell \(.applicationName) to take a photo",
                "Tell \(.applicationName) to take a picture",
                "Take a photo in \(.applicationName)",
                "Take a picture in \(.applicationName)",
            ],
            shortTitle: LocalizedStringResource(
                "Take Photo", comment: "The name of nope.'s action that takes a photo, in the Shortcuts app and Siri."),
            systemImageName: "camera")
        AppShortcut(
            intent: TakeBracketIntent(),
            phrases: ["Take a bracket with \(.applicationName)"],
            shortTitle: LocalizedStringResource(
                "Take Bracket", comment: "The name of nope.'s action that takes an exposure bracket: several separate photos at different exposures, in the Shortcuts app."),
            systemImageName: "square.stack.3d.up")
        AppShortcut(
            intent: OpenCameraIntent(),
            phrases: ["Open the camera in \(.applicationName)"],
            shortTitle: LocalizedStringResource(
                "Open the Camera", comment: "The name of the action that opens nope.'s camera, in the Shortcuts app."),
            systemImageName: "camera.viewfinder")
        AppShortcut(
            intent: SwitchLensIntent(),
            phrases: ["Switch to \(\.$lens) in \(.applicationName)"],
            shortTitle: LocalizedStringResource(
                "Switch Lens", comment: "The name of nope.'s action that switches the camera to another lens, in the Shortcuts app."),
            systemImageName: "camera.aperture")
        // One App Shortcut for both states (issue #195): the phrase names the state, so
        // "Turn on the light in nope." and "Turn off the light in nope." are the phrases 1.1
        // shipped, unchanged.
        AppShortcut(
            intent: SetLightIntent(),
            phrases: ["Turn \(\.$state) the light in \(.applicationName)"],
            shortTitle: LocalizedStringResource(
                "Turn the Light On or Off", comment: "The name of nope.'s action that turns the camera's steady light (the torch) on or off, in the Shortcuts app."),
            systemImageName: "flashlight.on.fill")
        // One App Shortcut for both (issue #390), as the light's: "Start interval shooting in
        // nope." and "Stop interval shooting in nope." are the phrases 1.1 shipped, unchanged.
        AppShortcut(
            intent: IntervalShootingIntent(),
            phrases: ["\(\.$action) interval shooting in \(.applicationName)"],
            shortTitle: LocalizedStringResource(
                "Start or Stop Interval Shooting", comment: "The name of nope.'s action that starts a series of photos taken at a fixed interval, or stops the running one, in the Shortcuts app."),
            systemImageName: "timer")
        // One App Shortcut for both states, as the light's (issue #195).
        AppShortcut(
            intent: NightModeSwitchIntent(),
            phrases: ["Turn \(\.$state) night mode in \(.applicationName)"],
            shortTitle: LocalizedStringResource(
                "Set Night Mode", comment: "The name of nope.'s action that turns night mode on or off, in the Shortcuts app."),
            systemImageName: "moon")
        // Issue #195: the phrase names the screen as the app does.
        AppShortcut(
            intent: OpenHelpIntent(),
            phrases: ["Open Help in \(.applicationName)", "Open \(.applicationName) Help"],
            shortTitle: LocalizedStringResource(
                "Open Help", comment: "The name of nope.'s action that opens nope.'s Help, its guide to every feature and setting, in Siri and the Shortcuts app. Help is the name of the screen."),
            systemImageName: "questionmark.circle")
        // Issue #22: in Open Quick Start's place (decision V23), which stays an action in the
        // Shortcuts app; Open Help leads to Quick Start.
        AppShortcut(
            intent: StartRecordingIntent(),
            phrases: ["Start recording with \(.applicationName)", "Start recording in \(.applicationName)"],
            shortTitle: LocalizedStringResource(
                "Start Recording", comment: "The name of nope.'s action that starts recording a video, in Siri and the Shortcuts app, and the button of the question before it (issue #22, string VT79)."),
            systemImageName: "record.circle")
        // Issue #390: in the place the merged interval phrases freed.
        AppShortcut(
            intent: OpenLightMeterIntent(),
            phrases: ["Open the Light Meter in \(.applicationName)"],
            shortTitle: LocalizedStringResource(
                "Open Light Meter", comment: "The name of nope.'s action that opens the Light Meter, the page that shows the camera's exposure reading, in Siri and the Shortcuts app. Light Meter is the name of the page."),
            systemImageName: "gauge.with.needle")
    }
}
