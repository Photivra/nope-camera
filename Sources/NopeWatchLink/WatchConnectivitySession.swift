import Foundation
import NopeCore

/// What the Watch link needs from WatchConnectivity. ``SystemWatchSession`` is the system's
/// `WCSession.default`; tests pass a fake.
///
/// Stability: stable since 1.2.
@MainActor
public protocol WatchConnectivitySession: AnyObject {
    /// Whether this device supports WatchConnectivity (`WCSession.isSupported()`): `false` on iPad.
    var isSupported: Bool { get }

    /// Whether the session has finished activating (`WCSessionActivationState.activated`).
    var isActivated: Bool { get }

    /// Whether the other end's app can get a message now (`WCSession.isReachable`).
    var isReachable: Bool { get }

    /// Sets the events' receiver and activates the session, as Apple asks of an app on launch
    /// (`WCSession.activate()`). Does nothing where WatchConnectivity isn't supported.
    ///
    /// - Parameter events: The receiver of the session's callbacks; the session doesn't keep it
    ///   alive.
    func activate(events: any WatchSessionEvents)

    /// Sends a message to the other end's app (`WCSession.sendMessageData`). Exactly one of the
    /// two handlers is called, on any thread.
    ///
    /// - Parameters:
    ///   - message: The bytes.
    ///   - reply: Gets the other end's reply.
    ///   - failure: Gets the system's error (a `WCError`) when the message or its reply was not
    ///     delivered.
    func send(
        _ message: Data, reply: @escaping @Sendable (Data) -> Void, failure: @escaping @Sendable (any Error) -> Void)
}

/// The session's callbacks, delivered on the main actor.
///
/// Stability: stable since 1.2.
@MainActor
public protocol WatchSessionEvents: AnyObject, Sendable {
    /// Whether the package's messages that arrive are confirmed with an empty reply at once, on
    /// the session's own queue, before ``received(_:)`` runs: the watch's end confirms the phone's
    /// updates this way, as since 1.0. An app's own message always waits for its handler's reply.
    var confirmsPackageMessagesAtOnce: Bool { get }

    /// The session finished activating, or the other end's reachability changed.
    func sessionChanged() async

    /// A message from the other end arrived.
    ///
    /// - Parameter message: The bytes received.
    /// - Returns: The reply to send back; ignored for a message already confirmed
    ///   (``confirmsPackageMessagesAtOnce``).
    func received(_ message: Data) async -> Data
}

/// How a session hands an arriving message to its link and replies, in the order 1.1.0 used.
enum IncomingMessage {
    /// Replies to a message and passes it on. With `confirmsAtOnce`, a package message is confirmed
    /// with an empty reply before it is passed on, on the calling queue; otherwise the reply is
    /// what `receive` returns.
    ///
    /// - Parameters:
    ///   - message: The bytes received.
    ///   - confirmsAtOnce: Whether the link confirms the package's messages at once
    ///     (``WatchSessionEvents/confirmsPackageMessagesAtOnce``).
    ///   - reply: Sends the reply; called exactly once.
    ///   - receive: Passes the message to the link on the main actor and returns its reply.
    static func deliver(
        _ message: Data, confirmsAtOnce: Bool, reply: @escaping @Sendable (Data) -> Void,
        receive: @escaping @Sendable (Data) async -> Data
    ) {
        if confirmsAtOnce, !WatchAppMessages.isAppMessage(message) {
            reply(Data())
            Task { _ = await receive(message) }
        } else {
            Task { reply(await receive(message)) }
        }
    }
}

extension WatchConnectivitySession {
    /// Sends a message and waits for the other end's reply.
    ///
    /// - Parameter message: The bytes.
    /// - Returns: The reply, or the system's error when the message or its reply was not
    ///   delivered.
    func deliver(_ message: Data) async -> Result<Data, any Error> {
        await withCheckedContinuation { continuation in
            send(
                message, reply: { reply in continuation.resume(returning: .success(reply)) },
                failure: { error in continuation.resume(returning: .failure(error)) })
        }
    }

    /// Sends an app's own message (`WatchAppMessages`): only while the other end is reachable.
    ///
    /// - Parameter message: The bytes.
    /// - Returns: The reply, or `nil` when the other end is not reachable or the message or its
    ///   reply was not delivered.
    func deliverAppMessage(_ message: Data) async -> Data? {
        guard isActivated, isReachable else { return nil }
        return try? await deliver(message).get()
    }
}
