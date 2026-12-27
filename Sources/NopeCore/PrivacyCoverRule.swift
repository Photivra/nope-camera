import Foundation

/// When the privacy cover hides a screen (issue #136; `docs/design/release-1.1.md`, section 10).
///
/// Stability: stable since 1.2.
///
/// When the app stops being the active app, iOS keeps a picture of its last screen for the app
/// switcher. Every screen that can show a photo, the live picture or a photo's details is covered
/// for as long as its scene is not active, so that picture shows the cover instead: in the app
/// switcher, with Control Center or the notification list pulled over the app, and under a
/// system alert. "Not active" is the widest of the signals the design names (the plan, 4.5,
/// R10), so the cover is drawn before the system takes its snapshot; device check 17 reads the
/// snapshot itself.
///
/// The Lock Screen camera has no picture in the app switcher and is never covered: its scene
/// counts as active while it runs (``SceneActivitySource/shownWhileRunning``).
///
/// The rule only decides whether the cover is drawn. Capture is not affected by it: the camera
/// keeps running under the cover, and a running series continues.
///
/// ```swift
/// PrivacyCoverRule.showsCover(on: .camera, phase: .inactive)  // true
/// PrivacyCoverRule.showsCover(on: .settings, phase: .inactive)  // false
/// PrivacyCoverRule.showsCover(on: PrivacyCoverRule.screen(for: .needsPermission), phase: .inactive)  // false
/// ```
public enum PrivacyCoverRule {
    /// A screen of the app, as far as the cover is concerned.
    public enum Screen: CaseIterable, Sendable {
        /// The camera screen: the live picture, the Last Photo spot and anything drawn over the
        /// picture. Its cover also hides the camera behind the app's own sheets.
        case camera

        /// The Last Photo viewer.
        case viewer

        /// Photo Details ("What's in This Photo").
        case photoDetails

        /// The compare view of the comparison shot (issue #55).
        case comparison

        /// The share step and its summary (issue #132).
        case share

        /// The Light Meter sheet, which shows the live picture (issue #184).
        case lightMeter

        /// Settings and the camera's other sheets that show no photo (Q, Manual Tools, Appearance,
        /// Help). Never covered: their notices and values are not photo content, and the camera
        /// behind them is covered by the camera screen's cover.
        case settings

        /// The camera screen's pages that show no picture: first run, camera access declined and
        /// no camera. Never covered (owner decision on the review of #136): they hold no photo,
        /// and they follow the system's appearance, not the camera's black.
        case cameraAccess
    }

    /// Which screen the camera screen is in a camera state: ``Screen/camera`` while the camera
    /// starts or is ready, the states drawn in the camera's appearance; ``Screen/cameraAccess`` on
    /// first run, with camera access declined and with no camera.
    ///
    /// - Parameter state: The camera's state.
    /// - Returns: The screen, for ``showsCover(on:phase:)``.
    public static func screen(for state: CameraState) -> Screen {
        switch state {
        case .starting, .ready: .camera
        case .needsPermission, .permissionDenied, .unavailable: .cameraAccess
        }
    }

    /// The scene's state, as the interface reads it from the system.
    public enum ScenePhase: Sendable {
        /// The app is in front and takes touches.
        case active

        /// The app is in the foreground but not taking events: in the app switcher, under
        /// Control Center, the notification list or a system alert.
        case inactive

        /// The app is in the background.
        case background
    }

    /// Whether the cover is drawn over a screen.
    ///
    /// - Parameters:
    ///   - screen: The screen.
    ///   - phase: The scene's state.
    /// - Returns: `true` while the scene is not active on a screen that can show a photo, the
    ///   live picture or a photo's details; `false` while it is active, and always for
    ///   ``Screen/settings`` and ``Screen/cameraAccess``.
    public static func showsCover(on screen: Screen, phase: ScenePhase) -> Bool {
        guard showsPhotoContent(screen) else { return false }
        return phase != .active
    }

    /// Whether a screen can show a photo, the live picture or a photo's details.
    ///
    /// - Parameter screen: The screen.
    /// - Returns: `false` for ``Screen/settings`` and ``Screen/cameraAccess``.
    public static func showsPhotoContent(_ screen: Screen) -> Bool {
        switch screen {
        case .camera, .viewer, .photoDetails, .comparison, .share, .lightMeter: true
        case .settings, .cameraAccess: false
        }
    }
}
