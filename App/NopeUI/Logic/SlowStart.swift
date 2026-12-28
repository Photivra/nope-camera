// Whether the camera has been starting long enough to say so. App logic under the coverage gate
// (App/NopeUI/Logic/).

import Observation

/// Whether a start of the camera has lasted long enough for "Starting the camera…" to show.
///
/// The camera starts again for ordinary changes: a LUT turned on or off in Video, another lens,
/// another photo size, a move between Photo and Video. A message at each of them made a normal
/// change look like a problem, so the camera screen waits ``wait`` before it shows one, and a
/// start that ends sooner shows none. The camera's first start has its own indicator
/// (``StartIndicator``) and doesn't use this.
@MainActor
@Observable
final class SlowStart {
    /// How long a start may last before the message shows: 1 second. This project's choice, not
    /// measured: how long the camera takes to start again on an iPhone is untested.
    static let wait = Duration.seconds(1)

    /// Whether the camera is starting and has been for longer than the wait.
    private(set) var isSlow = false

    /// How long a start may last before the message shows.
    private let wait: Duration

    /// The wait of the start in progress, or `nil` while the camera isn't starting.
    @ObservationIgnored private var timer: Task<Void, Never>?

    /// Creates the state of a camera that isn't starting.
    ///
    /// - Parameter wait: How long a start may last before the message shows.
    init(wait: Duration = SlowStart.wait) {
        self.wait = wait
    }

    /// Follows the camera's status: begins the wait when a start begins, and ends it, with the
    /// message, when the start ends. A start already waited for goes on as it was.
    ///
    /// - Parameter isStarting: Whether the camera is starting.
    /// - Returns: The wait, for tests, or `nil` when the camera isn't starting.
    @discardableResult
    func follow(isStarting: Bool) -> Task<Void, Never>? {
        guard isStarting else {
            timer?.cancel()
            timer = nil
            isSlow = false
            return nil
        }
        if let timer { return timer }
        let duration = wait
        let timer = Task { [weak self] in
            // A start that ended cancelled the wait, also just as the wait ended: no message.
            guard (try? await Task.sleep(for: duration)) != nil, !Task.isCancelled else { return }
            self?.isSlow = true
        }
        self.timer = timer
        return timer
    }
}
