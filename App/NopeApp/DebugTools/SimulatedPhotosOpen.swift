#if DEBUG
// Debug-only: what the system answers when Open in Photos or Open Photos asks it to open Photos,
// for the UI tests of issue #148 (docs/design/release-1.1.md, section 21). Photos opens on the
// Simulator, so without this the tests could not show a failed open. Release builds always hand
// the address to the system.

import Foundation
import Synchronization

/// Reads `-NopeSimulatedPhotosOpen <answers>` from the launch arguments: a comma-separated list of
/// `fail` and `open`, one per request to open Photos, the last repeated. `fail` reports that Photos
/// did not open; `open` reports that it opened, and opens nothing.
///
/// For example, `-NopeSimulatedPhotosOpen fail,open` makes the first request fail and every later
/// one succeed.
enum SimulatedPhotosOpen {
    /// The launch argument: `-NopeSimulatedPhotosOpen`.
    static let argument = "-NopeSimulatedPhotosOpen"

    /// The answers still to give, or `nil` without the argument: Photos then opens as usual.
    static let answers: Answers? = {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: argument), index + 1 < arguments.count else { return nil }
        let answers = arguments[index + 1].split(separator: ",").map { $0 == "open" }
        return answers.isEmpty ? nil : Answers(answers)
    }()

    /// The answers still to give, one per request; the last is kept. Behind a lock, so the list
    /// can be read from any context.
    final class Answers: Sendable {
        /// The answers not given yet; never empty.
        private let remaining: Mutex<[Bool]>

        /// Creates the answers.
        ///
        /// - Parameter answers: The answers, in order; not empty.
        init(_ answers: [Bool]) {
            remaining = Mutex(answers)
        }

        /// The next answer: the first of the remaining ones, removed unless it is the last.
        ///
        /// - Returns: Whether Photos is reported to have opened.
        func next() -> Bool {
            remaining.withLock { $0.count > 1 ? $0.removeFirst() : $0[0] }
        }
    }
}
#endif
