import Foundation

/// What happens to a file that holds an entry the app's metadata policy doesn't name: a tag, a box
/// or a metadata item that is neither allowed nor known and blocked, such as one a new version of
/// iOS adds.
///
/// Stability: stable since 1.3.
///
/// An app chooses it in its ``MetadataPolicy`` and its ``MovieMetadataPolicy``. The package's own
/// policies refuse. An entry the policy knows and the person turned off is never kept, whatever this
/// says.
///
/// Privacy: with ``kept``, a file can hold something the app has never seen, and the app can't tell
/// whether it points to a person or a device. An app that keeps such entries shows them
/// (``PhotoDetails/TagEntry/Control/notRecognized``) and says so in its privacy statements.
public enum UnrecognizedEntries: Equatable, Sendable, CaseIterable {
    /// The file isn't saved (AGENTS.md, "Fail closed").
    case refused
    /// The file is saved with the entry, which the file's details mark as not recognized.
    case kept
}
