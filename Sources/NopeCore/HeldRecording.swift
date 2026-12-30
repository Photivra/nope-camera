import Foundation

/// What happens to a recording that still holds an entry the policy blocks after the copy that was
/// to remove it couldn't be made or didn't pass.
///
/// Stability: stable since 1.3.
///
/// Privacy rule (AGENTS.md, "Fail closed"): the built-in value refuses the recording. An app that
/// asks shows the person what the recording holds and saves it only when they say so.
public enum BlockedEntries: Equatable, Sendable, CaseIterable {
    /// The recording is not saved.
    case refused
    /// The person is asked whether to keep the recording (``VideoModel/heldDetails``). Until they
    /// answer, the file stays where it was recorded; it is deleted when they say so.
    case asked
}

/// A detail a recording holds although its plan leaves it out, named for the person who decides
/// whether to keep the recording.
///
/// Stability: stable since 1.3.
public enum HeldDetail: Hashable, Sendable {
    /// A detail with a switch, which is off.
    case setting(MetadataItem)
    /// An entry no switch covers, by its own name in the file, such as
    /// `com.apple.quicktime.content.identifier`. A name, never a value.
    case entry(String)
}
