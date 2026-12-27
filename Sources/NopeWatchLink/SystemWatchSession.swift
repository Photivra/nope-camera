import Foundation
import WatchConnectivity
import os

/// `WCSession.default` and its delegate, for ``PhoneWatchSession`` and ``WatchSessionLink``.
///
/// Stability: stable since 1.2.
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

    /// Whether the link confirms the package's messages at once
    /// (``WatchSessionEvents/confirmsPackageMessagesAtOnce``), read on the session's queue. Set
    /// once, before the session is activated.
    private let confirmsAtOnce = OSAllocatedUnfairLock(initialState: false)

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
        let confirms = events.confirmsPackageMessagesAtOnce
        confirmsAtOnce.withLock { $0 = confirms }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    /// Sends a message with `sendMessageData(_:replyHandler:errorHandler:)`.
    ///
    /// - Parameters:
    ///   - message: The bytes.
    ///   - reply: Gets the reply.
    ///   - failure: Gets WatchConnectivity's error when the message or its reply was not delivered;
    ///     `WCError.sessionNotSupported` where WatchConnectivity isn't supported.
    public func send(
        _ message: Data, reply: @escaping @Sendable (Data) -> Void, failure: @escaping @Sendable (any Error) -> Void
    ) {
        guard isSupported else { return failure(WCError(.sessionNotSupported)) }
        // WatchConnectivity calls these handlers on its own background queue. They are
        // `@Sendable` so they don't inherit this class's main-actor isolation: an isolated
        // closure run off the main thread fails Swift's executor check and the app traps.
        WCSession.default.sendMessageData(
            message, replyHandler: { @Sendable data in reply(data) }, errorHandler: { @Sendable error in failure(error) })
    }

    /// Passes a message to the link.
    ///
    /// - Parameter message: The bytes received.
    /// - Returns: The link's reply; an empty reply if the link is gone.
    private func received(_ message: Data) async -> Data {
        await events?.received(message) ?? Data()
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

    /// Replies to a message and passes it to the link, in 1.1.0's order (`IncomingMessage`): on
    /// the watch, a package message is confirmed here, on WatchConnectivity's queue, before it
    /// reaches the main actor.
    nonisolated public func session(
        _ session: WCSession, didReceiveMessageData messageData: Data, replyHandler: @escaping (Data) -> Void
    ) {
        let handler = ReplyHandler(reply: replyHandler)
        IncomingMessage.deliver(
            messageData, confirmsAtOnce: confirmsAtOnce.withLock { $0 }, reply: { handler.reply($0) },
            receive: { [weak self] message in await self?.received(message) ?? Data() })
    }
}
