// Requests from outside the camera screen to open Help, Quick Start or the Light Meter: the Help
// menu's command, the Open Help and Open Quick Start actions for Siri and Shortcuts (issue #195),
// and the Open Light Meter action and the Light Meter control (issue #390). App logic under the
// coverage gate (App/NopeUI/Logic/).

import Observation

/// Asks the camera screen to open Help's home page or Quick Start, which it follows by opening
/// Settings there, as its own rows do (``CameraCommands``' Help command; `OpenHelpIntent` and
/// `OpenQuickStartIntent`).
///
/// Each request adds one to its count, and the camera screen opens the screen each time a count
/// grows, so a second request for the same screen opens it again. A request for the Light Meter
/// waits instead (``wantsLightMeter``) until the ready camera has opened it, because it can
/// arrive while the app is still starting. The requests carry nothing else: no photo, no setting.
@MainActor @Observable
public final class ScreenRequest {
    /// The one request of the app's one scene.
    public static let shared = ScreenRequest()

    /// How many times Help was asked for.
    public private(set) var helpCount = 0

    /// How many times Quick Start was asked for.
    public private(set) var quickStartCount = 0

    /// Whether the Light Meter was asked for and hasn't been opened yet (issue #390). It stays
    /// `true` while the camera starts, or while camera access is asked for, and the ready camera
    /// then opens the page.
    public private(set) var wantsLightMeter = false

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

    /// Asks the ready camera to open the Light Meter, now or as soon as it is shown.
    public func requestLightMeter() {
        wantsLightMeter = true
    }

    /// Takes the request for the Light Meter, so it opens the page once.
    ///
    /// - Parameter hasReadings: Whether the camera reports exposure readings
    ///   (`ManualControlsModel.isSupported`), as Q's Light Meter tile needs.
    /// - Returns: Whether to open the page now: it was asked for, and the camera has readings.
    ///   Without readings the request ends and the camera stays as it is.
    func takeLightMeterRequest(hasReadings: Bool) -> Bool {
        guard wantsLightMeter else { return false }
        wantsLightMeter = false
        return hasReadings
    }
}
