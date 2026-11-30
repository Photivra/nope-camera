#if DEBUG
// Debug-only: what the system answers when About's Send Feedback hands it the mail link, for the
// UI tests of the Feedback section (issue #144; docs/design/release-1.1.md, section 14). The
// Simulator has no mail app, so without this the tests could not show the row opening the link.
// Release builds always hand the link to the system.

import Foundation
import NopeCore
import SwiftUI
import Synchronization

/// Reads `-NopeSimulatedMailOpen <answers>` from the launch arguments: a comma-separated list of
/// `fail` and `open`, one per tap on Send Feedback, the last repeated. `fail` reports that the link
/// did not open; `open` reports that it opened, and opens nothing. Every other link is handed to
/// the system as usual.
///
/// For example, `-NopeSimulatedMailOpen fail,open` makes the first tap fail and every later tap
/// succeed.
enum SimulatedMailOpen {
    /// The launch argument: `-NopeSimulatedMailOpen`.
    static let argument = "-NopeSimulatedMailOpen"

    /// The answers in the launch arguments, in order, or `nil` without the argument.
    static var answers: [Bool]? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: argument), index + 1 < arguments.count else { return nil }
        let answers = arguments[index + 1].split(separator: ",").map { $0 == "open" }
        return answers.isEmpty ? nil : answers
    }

    /// The answers still to give, one per tap; the last is kept. The open action may be called
    /// from any context, so the list is behind a lock.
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
        /// - Returns: Whether the mail app is reported to have opened.
        func next() -> Bool {
            remaining.withLock { $0.count > 1 ? $0.removeFirst() : $0[0] }
        }
    }

    /// Answers mail links from the launch argument's list, and leaves the environment alone
    /// without one.
    struct Override: ViewModifier {
        /// The answers, kept for the life of the app's screen.
        @State private var answers = SimulatedMailOpen.answers.map(Answers.init)

        /// The content, with an open action that answers mail links from the list.
        ///
        /// - Parameter content: The content.
        func body(content: Content) -> some View {
            if let answers {
                content.environment(
                    \.openURL,
                    OpenURLAction { url in
                        guard url.scheme == FeedbackMessage.urlScheme else { return .systemAction }
                        return answers.next() ? .handled : .discarded
                    })
            } else {
                content
            }
        }
    }
}
#endif
