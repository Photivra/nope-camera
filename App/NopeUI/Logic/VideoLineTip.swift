import NopeCore
import Observation

/// The one-time tip about the line on the camera that says what a video is recorded in (issue #22;
/// docs/design/release-1.3-ux.md, section 11): shown the first time the camera is in Video, closed
/// with its own button, never on a timer, and never shown again.
///
/// Privacy: it stores one Boolean in the settings' store on the device, outside the settings
/// themselves, so Factory Defaults doesn't bring the tip back.
@MainActor
@Observable
public final class VideoLineTip {
    /// The store key: whether the tip was closed, a Boolean.
    nonisolated static let closedKey = "NopeVideo.lineTipClosed"

    /// Whether the person closed the tip.
    public private(set) var isClosed: Bool

    /// Where the answer is stored.
    private let store: any SettingsStoring

    /// Loads whether the tip was closed.
    ///
    /// - Parameter store: The store, normally the settings' store. Tests pass one of their own.
    public init(store: any SettingsStoring) {
        self.store = store
        isClosed = store.bool(forKey: Self.closedKey)
    }

    /// Closes the tip for good. Side effect: stores one Boolean on the device.
    public func close() {
        isClosed = true
        store.set(true, forKey: Self.closedKey)
    }

    /// Whether the tip shows on the camera now.
    ///
    /// - Parameters:
    ///   - context: What the camera shows.
    ///   - isVideoReady: Whether the camera is in Video, says what it records, and isn't recording.
    /// - Returns: `true` until the tip is closed, while the picture is live, the controls are shown
    ///   and no other card of the picture's lower edge is.
    func showsCard(_ context: GuideCardContext, isVideoReady: Bool) -> Bool {
        !isClosed && isVideoReady && context.isCameraLive && !context.isCleanView && !context.isRunning && !context.showsOtherCard
    }
}
