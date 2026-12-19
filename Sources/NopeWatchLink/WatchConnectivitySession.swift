import Foundation

/// What the Watch link needs from WatchConnectivity. ``SystemWatchSession`` is the system's
/// `WCSession.default`; tests pass a fake.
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
    ///   - failure: Called when the message or its reply was not delivered.
    func send(_ message: Data, reply: @escaping @Sendable (Data) -> Void, failure: @escaping @Sendable () -> Void)
}

/// The session's callbacks, delivered on the main actor.
@MainActor
public protocol WatchSessionEvents: AnyObject {
    /// The session finished activating, or the other end's reachability changed.
    func sessionChanged() async

    /// A message from the other end arrived.
    ///
    /// - Parameter message: The bytes received.
    /// - Returns: The reply to send back.
    func received(_ message: Data) async -> Data
}

extension WatchConnectivitySession {
    /// Sends a message and waits for the other end's reply.
    ///
    /// - Parameter message: The bytes.
    /// - Returns: The reply, or `nil` when the message or its reply was not delivered.
    func deliver(_ message: Data) async -> Data? {
        await withCheckedContinuation { continuation in
            send(
                message, reply: { reply in continuation.resume(returning: reply) },
                failure: { continuation.resume(returning: nil) })
        }
    }

    /// Sends an app's own message (`WatchAppMessages`): only while the other end is reachable.
    ///
    /// - Parameter message: The bytes.
    /// - Returns: The reply, or `nil` when the other end is not reachable or the message or its
    ///   reply was not delivered.
    func deliverAppMessage(_ message: Data) async -> Data? {
        guard isActivated, isReachable else { return nil }
        return await deliver(message)
    }
}
