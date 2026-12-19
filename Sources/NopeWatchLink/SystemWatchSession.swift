import Foundation
import WatchConnectivity

/// `WCSession.default` and its delegate, for ``PhoneWatchSession`` and ``WatchSessionLink``.
///
/// On iPhone it activates the session again after a switch to another paired watch. Where
/// WatchConnectivity isn't supported (iPad), it does nothing: it isn't activated or reachable, and
/// every message fails.
///
/// Excluded from the coverage gate (scripts/coverage-exclusions.txt): WatchConnectivity needs a
/// paired iPhone and Apple Watch. The decisions are in the two links, which are tested with a fake
/// session; this file only calls the system. Verified on a device (docs/TESTING.md, "Apple Watch on a device").
@MainActor
public final class SystemWatchSession: NSObject, WatchConnectivitySession {
    /// The receiver of the session's callbacks; the link that owns this session.
    private weak var events: (any WatchSessionEvents)?

    /// Creates the system session. It is activated by ``activate(events:)``.
    public override init() {
        super.init()
    }

    /// Whether this device supports WatchConnectivity.
    public var isSupported: Bool {
        WCSession.isSupported()
    }

    /// Whether the default session has finished activating.
    public var isActivated: Bool {
        isSupported && WCSession.default.activationState == .activated
    }

    /// Whether the other end's app can get a message now.
    public var isReachable: Bool {
        isSupported && WCSession.default.isReachable
    }

    /// Sets the delegate and activates the default session.
    ///
    /// - Parameter events: The receiver of the session's callbacks.
    public func activate(events: any WatchSessionEvents) {
        guard isSupported else { return }
        self.events = events
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    /// Sends a message with `sendMessageData(_:replyHandler:errorHandler:)`.
    ///
    /// - Parameters:
    ///   - message: The bytes.
    ///   - reply: Gets the reply.
    ///   - failure: Called when the message or its reply was not delivered.
    public func send(_ message: Data, reply: @escaping @Sendable (Data) -> Void, failure: @escaping @Sendable () -> Void) {
        guard isSupported else { return failure() }
        // WatchConnectivity calls these handlers on its own background queue. They are
        // `@Sendable` so they don't inherit this class's main-actor isolation: an isolated
        // closure run off the main thread fails Swift's executor check and the app traps.
        WCSession.default.sendMessageData(
            message, replyHandler: { @Sendable data in reply(data) }, errorHandler: { @Sendable _ in failure() })
    }
}

/// WatchConnectivity's reply handler, passed to the main actor. WatchConnectivity doesn't
/// require it to be called on a particular queue, and it is called exactly once.
private struct ReplyHandler: @unchecked Sendable {
    /// The handler.
    let reply: (Data) -> Void
}

/// WatchConnectivity calls its delegate on a background queue; each callback moves to the main
/// actor, where the links live.
extension SystemWatchSession: WCSessionDelegate {
    /// Tells the link that the session finished activating, so it can send or ask for the
    /// camera's status at once (issue #170).
    nonisolated public func session(
        _ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: (any Error)?
    ) {
        Task { @MainActor in await events?.sessionChanged() }
    }

    /// Tells the link that the other end's reachability changed (issue #170).
    nonisolated public func sessionReachabilityDidChange(_ session: WCSession) {
        Task { @MainActor in await events?.sessionChanged() }
    }

    #if os(iOS)
    /// Nothing to do: the next watch's session is activated in ``sessionDidDeactivate(_:)``.
    nonisolated public func sessionDidBecomeInactive(_ session: WCSession) {}

    /// The person switched to another paired watch: activates the session again for it, as
    /// Apple's documentation for this callback asks.
    nonisolated public func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }
    #endif

    /// Passes a message to the link and sends back its reply; an empty reply if the link is gone.
    nonisolated public func session(
        _ session: WCSession, didReceiveMessageData messageData: Data, replyHandler: @escaping (Data) -> Void
    ) {
        let handler = ReplyHandler(reply: replyHandler)
        Task { @MainActor in handler.reply(await events?.received(messageData) ?? Data()) }
    }
}
