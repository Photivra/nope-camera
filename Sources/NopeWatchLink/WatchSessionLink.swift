import Foundation
import NopeCore

/// The watch app's link to the iPhone app (issue #63). It implements `NopeCore`'s `PhoneLink`.
///
/// Stability: stable since 1.2.
///
/// It only carries bytes: commands go out over the session, and the phone's replies and updates
/// come back the same way, on the system's connection between the paired devices. The app makes
/// no network requests of its own and sends no image data or metadata. Everything the messages
/// mean is in `NopeCore` (`WatchRemote`, `WatchMessageCoding`). An app's own messages go to
/// ``appMessages`` first (decision 200).
@MainActor
public final class WatchSessionLink: PhoneLink, WatchSessionEvents {
    /// The WatchConnectivity session.
    private let session: any WatchConnectivitySession

    /// The model that gets the phone's updates and reachability changes.
    private weak var remote: WatchRemote?

    /// The app's own messages to and from its iPhone app, beside the package's (decision 200).
    /// They are sent only while the iPhone app is reachable.
    public let appMessages: WatchAppMessages

    /// Creates the link.
    ///
    /// - Parameter session: The WatchConnectivity session: the system's by default.
    public init(session: any WatchConnectivitySession = SystemWatchSession()) {
        self.session = session
        appMessages = WatchAppMessages { [session] message in await session.deliverAppMessage(message) }
    }

    /// Activates the session, as Apple asks of an app on launch (`WCSession.activate()`). The
    /// model refreshes once activation completes.
    ///
    /// - Parameter remote: The watch app's model.
    public func connect(to remote: WatchRemote) {
        self.remote = remote
        session.activate(events: self)
    }

    /// Whether the iPhone app can get a message now.
    public var isPhoneReachable: Bool {
        session.isActivated && session.isReachable
    }

    /// Sends a command to the iPhone app and waits for its reply.
    ///
    /// - Parameter message: The encoded command.
    /// - Returns: The phone's encoded reply.
    /// - Throws: The system's error (a `WCError`) when the message or its reply wasn't delivered,
    ///   as WatchConnectivity reported it.
    public func send(_ message: Data) async throws -> Data {
        try await session.deliver(message).get()
    }

    /// The watch confirms each of the phone's updates with an empty reply as soon as it arrives,
    /// before the update reaches the model, as in 1.1.0.
    public let confirmsPackageMessagesAtOnce = true

    /// Tells the model whether the phone is reachable now; it asks for the phone's status when it
    /// is.
    public func sessionChanged() async {
        await remote?.reachabilityChanged(isReachable: isPhoneReachable)
    }

    /// Answers a message from the phone: an app's own message with ``appMessages``' reply; an
    /// update of the package's is handed to the model. The session has already confirmed the
    /// update with an empty reply (``confirmsPackageMessagesAtOnce``), so the phone knows it was
    /// delivered; the empty reply returned here is not sent again.
    ///
    /// - Parameter message: The bytes received.
    /// - Returns: The reply.
    public func received(_ message: Data) async -> Data {
        if let reply = await appMessages.reply(to: message) { return reply }
        remote?.receive(message)
        return Data()
    }
}
