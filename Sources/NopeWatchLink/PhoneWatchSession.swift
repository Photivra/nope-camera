import Foundation
@_spi(NopeInternals) import NopeCore

/// The iPhone app's link to the Apple Watch app (issue #63). It implements `NopeCore`'s
/// `WatchLink`.
///
/// Stability: stable since 1.2.
///
/// It only carries bytes: the watch's commands arrive over the session, and the replies and
/// status updates go back the same way, on the system's connection between the paired devices.
/// Only commands and short status cross it, never image data or metadata. What the commands do
/// is decided in `NopeCore` by `WatchCommandServer`, which takes photos through the same
/// `ShortcutInbox` as Siri. An app's own messages go to ``appMessages`` first (decision 200).
///
/// On a device without WatchConnectivity (iPad) it does nothing.
@MainActor
public final class PhoneWatchSession: WatchLink, WatchSessionEvents {
    /// The WatchConnectivity session.
    private let session: any WatchConnectivitySession

    /// The server of the camera screen being shown, or `nil` while none is shown.
    private var server: WatchCommandServer?

    /// Ends a burst the watch started when the watch stays out of reach (issue #181). Kept for the
    /// app's life, so the camera's burst card can say that it ended a burst
    /// (`WatchBurstGuard.endedByLostLink(_:)`, string 168).
    public let burstGuard = WatchBurstGuard()

    /// The app's own messages to and from its watch app, beside the package's (decision 200).
    /// They are sent only while the watch app is reachable.
    public let appMessages: WatchAppMessages

    /// Plays a Watch Haptics pattern on the watch for the settings screen (issue #22). Kept current
    /// with the watch's reachability.
    public let hapticTrial = WatchHapticTrial()

    /// Whether the phone is in Night Mode, which the watch's recording screen follows. Set it, before
    /// ``serve(model:inbox:)``, to read the person's setting (`NopeSettings.isNightModeOn`).
    public var isNightModeOn: @MainActor () -> Bool = { false }

    /// Creates the link.
    ///
    /// - Parameter session: The WatchConnectivity session: the system's by default.
    public init(session: any WatchConnectivitySession = SystemWatchSession()) {
        self.session = session
        appMessages = WatchAppMessages { [session] message in await session.deliverAppMessage(message) }
    }

    /// Activates the session, as Apple asks of an app on launch (`WCSession.activate()`), so a
    /// watch command that launches the app is delivered.
    public func activate() {
        guard session.isSupported else { return }
        session.activate(events: self)
    }

    /// Serves the watch for as long as the camera screen is shown: answers its commands and sends
    /// it each status change. Run it in the camera screen's `.task`.
    ///
    /// - Parameters:
    ///   - model: The camera.
    ///   - inbox: The app's Siri and Shortcuts inbox, which the camera screen serves.
    public func serve(model: CameraModel, inbox: ShortcutInbox) async {
        guard session.isSupported else { return }
        let server = WatchCommandServer(model: model, inbox: inbox, link: self, burstGuard: burstGuard)
        server.isNightModeOn = isNightModeOn
        self.server = server
        updateHapticTrial()
        await server.sendStatusChanges()
        if self.server === server { self.server = nil }
        updateHapticTrial()
    }

    /// Lets the settings screen play a haptic while the watch app is reachable and served.
    private func updateHapticTrial() {
        guard isWatchReachable, let server else { return hapticTrial.update(play: nil) }
        hapticTrial.update { [weak server] in server?.tryHaptic($0) }
    }

    /// Whether a camera screen serves the watch now; for tests.
    var isServing: Bool {
        server != nil
    }

    /// Whether an Apple Watch can be paired with this device: not on iPad.
    public var isSupported: Bool {
        session.isSupported
    }

    /// Whether the watch app can get a message now: the session is active and the watch app is
    /// open on a paired watch.
    public var isWatchReachable: Bool {
        session.isActivated && session.isReachable
    }

    /// Sends an update to the watch app. The watch confirms each one with an empty reply.
    ///
    /// - Parameter message: The encoded update.
    /// - Returns: Whether the watch confirmed it.
    public func send(_ message: Data) async -> Bool {
        guard session.isSupported else { return false }
        if case .success = await session.deliver(message) { return true }
        return false
    }

    /// The phone's end replies to each message with the answer, as in 1.1.0.
    public let confirmsPackageMessagesAtOnce = false

    /// Tells the camera screen's server, if one serves the watch, that the watch's reachability
    /// changed or the session finished activating: it sends the current status at once while the
    /// watch app is reachable (issue #170).
    public func sessionChanged() async {
        server?.watchReachabilityChanged()
        updateHapticTrial()
    }

    /// The reply to a message from the watch: an app's own message is answered by
    /// ``appMessages``; a command by the camera screen's server, or, while no camera screen is
    /// shown, with the reply that the camera isn't running.
    ///
    /// - Parameter message: The bytes received.
    /// - Returns: The encoded reply.
    public func received(_ message: Data) async -> Data {
        if let reply = await appMessages.reply(to: message) { return reply }
        guard let server else { return WatchCommandServer.notServingReply }
        return await server.reply(to: message)
    }
}
