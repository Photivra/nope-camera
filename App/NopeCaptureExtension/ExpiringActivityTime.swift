import Foundation
import NopeCore

/// Asks iOS for time to finish a recording after the Lock Screen camera was closed, with
/// `ProcessInfo.performExpiringActivity(withReason:using:)`, Apple's way for an extension, which can't
/// call `UIApplication.beginBackgroundTask`. It is a limited extension of the process's run time, not a
/// background mode (AGENTS.md, "Battery").
///
/// Apple runs the given block on a queue of its own and keeps the process running until the block
/// returns, so the block waits here until the time is given back. When the time runs out, Apple calls
/// the block again, with `true`.
@MainActor
final class ExpiringActivityTime: BackgroundTimeRequesting {
    /// Lets the waiting block return, or `nil` while no time is held.
    private var isDone: DispatchSemaphore?

    /// Asks for time to finish.
    ///
    /// - Parameter onExpiration: Runs when the time is about to run out, or right away when iOS gives
    ///   none.
    /// - Returns: `true`: whether iOS gives the time is only known later.
    func beginBackgroundTime(onExpiration: @escaping @MainActor () -> Void) -> Bool {
        endBackgroundTime()
        let isDone = DispatchSemaphore(value: 0)
        self.isDone = isDone
        ProcessInfo.processInfo.performExpiringActivity(withReason: "Finish saving a video") { isExpired in
            if isExpired {
                isDone.signal()
                Task { @MainActor in onExpiration() }
            } else {
                isDone.wait()
            }
        }
        return true
    }

    /// Gives the time back.
    func endBackgroundTime() {
        isDone?.signal()
        isDone = nil
    }
}
