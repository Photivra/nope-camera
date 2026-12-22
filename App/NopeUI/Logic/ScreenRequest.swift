// Requests from outside the camera screen to open Help or Quick Start: the Help menu's command
// and the Open Help and Open Quick Start actions for Siri and Shortcuts (issue #195). App logic
// under the coverage gate (App/NopeUI/Logic/).

import Observation

/// Asks the camera screen to open Help's home page or Quick Start, which it follows by opening
/// Settings there, as its own rows do (``CameraCommands``' Help command; `OpenHelpIntent` and
/// `OpenQuickStartIntent`).
///
/// Each request adds one to its count, and the camera screen opens the screen each time a count
/// grows, so a second request for the same screen opens it again. The requests carry nothing
/// else: no photo, no setting.
@MainActor @Observable
public final class ScreenRequest {
    /// The one request of the app's one scene.
    public static let shared = ScreenRequest()

    /// How many times Help was asked for.
    public private(set) var helpCount = 0

    /// How many times Quick Start was asked for.
    public private(set) var quickStartCount = 0

    /// Creates a request; the app uses ``shared``.
    public init() {}

    /// Asks the camera screen to open Help's home page.
    public func requestHelp() {
        helpCount += 1
    }

    /// Asks the camera screen to open Quick Start, the short guide.
    public func requestQuickStart() {
        quickStartCount += 1
    }
}
