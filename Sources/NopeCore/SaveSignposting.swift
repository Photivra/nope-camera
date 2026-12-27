/// A stage of the save path that is marked as an interval in Instruments' Points of Interest
/// (issue #254), beside the capture's own signposts (`docs/TESTING.md`, "Capture timing").
///
/// Stability: stable since 1.2.
///
/// The names are stable: the timing method in `docs/TESTING.md` reads them, so a renamed stage
/// breaks the method. Privacy: a signpost records only the stage's name and its start and end
/// times; no photo data, metadata or setting value.
public enum SaveSignpostStage: String, Sendable, CaseIterable {
    /// Adding the finished files to Photos (``PhotoLibrary/add(_:)``).
    case save = "Save"
    /// Signing one file with Content Credentials (``PhotoSigning/sign(_:)``).
    case sign = "Sign"
    /// Reading one finished file back and checking it against its allowlist.
    case readBack = "Read back"
}

/// Marks the stages of ``PhotoSaver``'s save path as intervals (issue #254).
///
/// Stability: stable since 1.2.
///
/// `NopeCore` imports only Foundation, so the signposts themselves are made by an adapter:
/// `NopeCapture`'s `SystemSaveSignposter` marks them with `OSSignposter` in the app's subsystem.
/// Give one to a pipeline with ``PhotoSaver/signposted(by:)``. Tests pass a recorder.
public protocol SaveSignposting: Sendable {
    /// Begins an interval for a stage.
    ///
    /// - Parameter stage: The stage that is starting.
    /// - Returns: The interval, which the saver ends once the stage is over, whether it
    ///   succeeded or not.
    func begin(_ stage: SaveSignpostStage) -> SaveSignpostInterval
}

/// One interval begun by a ``SaveSignposting``, ended once.
///
/// Stability: stable since 1.2.
public struct SaveSignpostInterval: Sendable {
    /// Ends the interval.
    private let ending: @Sendable () -> Void

    /// Creates an interval.
    ///
    /// - Parameter ending: Ends the interval. ``end()`` calls it.
    public init(ending: @escaping @Sendable () -> Void) {
        self.ending = ending
    }

    /// Ends the interval.
    public func end() {
        ending()
    }
}
