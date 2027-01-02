// Which notices VoiceOver has already heard on the camera (issue #275). App logic under the
// coverage gate (App/NopeUI/Logic/).

/// The notices on the camera that were announced and still show.
///
/// A notice remembers its own arrival (``NoticeArrival``), but the picture's rows are rebuilt when
/// they start or stop scrolling (``ScrollingWhenTaller``), and a rebuilt notice would be announced
/// again. This memory belongs to the camera screen, which isn't rebuilt. A notice is forgotten a
/// moment after its last view left, so the same words are announced when the problem returns.
@MainActor
final class NoticeArrivals {
    /// How long a notice whose view left is remembered: 0.5 seconds. A rebuild removes one view
    /// and adds the other in the same update, in an order SwiftUI doesn't promise, so this only has
    /// to outlast an update. The value is chosen, not measured.
    static let rebuildTime = Duration.milliseconds(500)

    /// How long this memory remembers a notice whose view left.
    private let rebuildTime: Duration

    /// How many views show each notice, by its identity.
    private var views: [String: Int] = [:]

    /// The notices announced and not forgotten.
    private var announced: Set<String> = []

    /// Creates an empty memory.
    ///
    /// - Parameter rebuildTime: How long a notice whose view left is remembered.
    init(rebuildTime: Duration = NoticeArrivals.rebuildTime) {
        self.rebuildTime = rebuildTime
    }

    /// Records that a view shows a notice.
    ///
    /// - Parameter identity: The notice's identity, its text.
    /// - Returns: Whether the notice is new, and so announced.
    func appear(_ identity: String) -> Bool {
        views[identity, default: 0] += 1
        return announced.insert(identity).inserted
    }

    /// Records that a view of a notice left, and forgets the notice if no view shows it after
    /// ``rebuildTime``.
    ///
    /// - Parameter identity: The notice's identity, its text.
    /// - Returns: The wait, for tests.
    @discardableResult
    func leave(_ identity: String) -> Task<Void, Never> {
        views[identity, default: 1] -= 1
        return Task {
            try? await Task.sleep(for: rebuildTime)
            guard views[identity, default: 0] <= 0 else { return }
            views[identity] = nil
            announced.remove(identity)
        }
    }
}
