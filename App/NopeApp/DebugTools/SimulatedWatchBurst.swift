#if DEBUG
// Debug-only: Start Burst with a delay from the Apple Watch, which an iPhone UI test can't press
// on a watch. Compiled only in the Debug configuration.

import Foundation
@_spi(NopeInternals) import NopeCore
import notify

/// Sends the watch's Start Burst, with the delay given at launch, to the camera each time the UI
/// test posts ``notificationName``, while the app was launched with
/// `-NopeSimulatedWatchBurst <seconds>` (0, 3 or 10). The command goes through a
/// ``WatchCommandServer`` as the watch's message does, with the app's burst guard, so the camera's
/// card reads the countdown as the watch's (issue #181). The test posts the name with
/// `notify_post` once the camera is in Burst.
@MainActor
enum SimulatedWatchBurst {
    /// The launch argument: `-NopeSimulatedWatchBurst`.
    static let argument = "-NopeSimulatedWatchBurst"

    /// The notification a UI test posts for one Start Burst. The UI tests use the same string
    /// (`DriveCardsUITests.swift`).
    static let notificationName = "com.photivra.nope.debug.simulatedWatchBurst"

    /// The delay from the launch arguments, or `nil` when the argument isn't there or isn't one
    /// of the watch's delays.
    static var delay: WatchDelay? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: argument), index + 1 < arguments.count else { return nil }
        return Int(arguments[index + 1]).flatMap(WatchDelay.init(rawValue:))
    }

    /// Sends a Start Burst for each notification, for as long as the task runs.
    ///
    /// - Parameters:
    ///   - model: The camera model.
    ///   - inbox: The app's Siri and Shortcuts inbox.
    ///   - burstGuard: The app's guard of watch bursts, which the camera's card reads.
    static func run(model: CameraModel, inbox: ShortcutInbox, burstGuard: WatchBurstGuard) async {
        guard let delay else { return }
        let server = WatchCommandServer(model: model, inbox: inbox, link: ReachableWatch(), burstGuard: burstGuard)
        let requests = AsyncStream<Void> { continuation in
            var token: Int32 = 0
            let status = notify_register_dispatch(notificationName, &token, .main) { _ in continuation.yield() }
            guard status == UInt32(NOTIFY_STATUS_OK) else {
                continuation.finish()
                return
            }
            let registered = token
            continuation.onTermination = { _ in notify_cancel(registered) }
        }
        for await _ in requests {
            _ = await server.reply(to: WatchMessageCoding.encode(WatchCommand.startBurst(delay: delay)))
        }
    }

    /// A watch that stays reachable and takes every update, so the guard never ends the burst.
    private final class ReachableWatch: WatchLink {
        /// Always reachable.
        var isWatchReachable: Bool { true }

        /// Takes the update.
        ///
        /// - Parameter message: The encoded update.
        /// - Returns: `true`.
        func send(_ message: Data) async -> Bool { true }
    }
}
#endif
