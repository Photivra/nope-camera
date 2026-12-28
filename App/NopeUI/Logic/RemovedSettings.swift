import NopeCore

/// Settings the app offered in a test build and offers no more, whose stored choices are undone.
public enum RemovedSettings {
    /// Returns every removed setting to the app's value, when the app opens and after a preset saved
    /// with an old choice is applied. The camera never gets the old choice: the app doesn't send it.
    ///
    /// Smooth Autofocus in Photos was a switch in the test builds of 1.3.0 up to build 27 (the
    /// maintainer's decision of 2026-12-28 removed it). Smooth Autofocus for videos is a setting of
    /// its own and stays as it is.
    ///
    /// - Parameter settings: The app's settings.
    @MainActor public static func reset(in settings: NopeSettings) {
        if settings.smoothsPhotoFocus { settings.setSmoothsPhotoFocus(false) }
    }
}
