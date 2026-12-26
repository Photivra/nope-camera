import Foundation

/// Where an interface learns whether its scene is active (issue #136): from the system's scene
/// phase, or, in a host that shows the interface for as long as it runs, from that fact alone.
///
/// Stability: stable since 1.2.
///
/// The Lock Screen camera is such a host. Measured on an iPhone 16 Pro Max with iOS 27.2.1, the
/// scene phase SwiftUI reports inside the LockedCameraCapture extension is `background` from the
/// first frame and never changes, while the camera runs on screen; the privacy cover, drawn
/// whenever the scene isn't active, then hid the running camera. Apple's LockedCameraCapture
/// documentation ("Creating a camera experience for the Lock Screen") says the extension is
/// suspended when it is dismissed, so while its code runs its interface is the one on screen, and
/// it has no picture in the app switcher for the cover to protect.
///
/// ```swift
/// SceneActivitySource.system.phase(reported: .background)  // .background
/// SceneActivitySource.shownWhileRunning.phase(reported: .background)  // .active
/// ```
public enum SceneActivitySource: Sendable {
    /// The system's scene phase, as reported: the app.
    case system

    /// The host shows the interface for as long as it runs and reports no usable scene phase:
    /// the Lock Screen camera. Its scene counts as active, so nothing the screens do on leaving
    /// the foreground (the light off, a held shutter ended) is started by the scene there; the
    /// camera session's interruptions still are.
    case shownWhileRunning

    /// The scene state an interface acts on: the reported one for ``system``, and
    /// ``PrivacyCoverRule/ScenePhase/active`` for ``shownWhileRunning``.
    ///
    /// - Parameter reported: The scene phase the system reports.
    /// - Returns: The scene state to act on.
    public func phase(reported: PrivacyCoverRule.ScenePhase) -> PrivacyCoverRule.ScenePhase {
        switch self {
        case .system: reported
        case .shownWhileRunning: .active
        }
    }
}
