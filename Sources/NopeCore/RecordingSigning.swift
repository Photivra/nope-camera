import Foundation

/// Signs a finished recording with Content Credentials (docs/plans/1.3.0.md, 3.4).
///
/// Stability: stable since 1.3.
///
/// `NopeSigning`'s `ContentCredentialsSigner` implements it with a new key for every recording, as
/// `PhotoSigning` does for photos. A recording is too large for memory, so it goes from file to
/// file; ``RecordingSaver`` calls it when ``MetadataSettings/signsPhotos`` is on, then checks the
/// signed file before it is saved.
public protocol RecordingSigning: Sendable {
    /// Writes a signed copy of a recording.
    ///
    /// Long-running: it writes and then reads a file as large as the recording. Call it off the main
    /// actor.
    ///
    /// - Parameters:
    ///   - movie: The recording, which has passed its check. It isn't changed.
    ///   - destination: Where the signed copy goes. No file is there yet; the caller deletes
    ///     whatever is there afterwards, also when this throws.
    ///   - plan: What was recorded, which the manifest states.
    ///   - pictureStyle: The picture style applied to the recording, which the manifest states too, or
    ///     `nil` for none. Its name is there only while the person's switch allows it.
    ///   - progress: Called with the part done, from 0 to 1, rising, at most once per percent.
    /// - Throws: Why there is no signed copy.
    func sign(
        _ movie: URL, to destination: URL, plan: VideoPlan, pictureStyle: AppliedPictureStyle?,
        progress: @escaping @Sendable (Double) -> Void
    ) async throws(RecordingSigningError)
}

/// Why a recording couldn't be signed. It is then saved unsigned, and the interface says so.
///
/// Stability: stable since 1.3.
public enum RecordingSigningError: Error, Equatable, Sendable, CaseIterable {
    /// There is no room for the signed copy, which is written beside the recording.
    case storageFull
    /// The key, the certificate or the signature couldn't be made, or the file can't take one.
    case signingFailed
}

/// What the app is doing with a recording while ``RecordingState/saving``.
///
/// Stability: stable since 1.3.
public enum RecordingSaveStep: Equatable, Sendable {
    /// Checking the file, or adding it to Photos. How long that takes isn't known.
    case saving
    /// Applying the picture style, which makes every frame again: the part done, from 0 to 1.
    case styling(Double)
    /// Signing it: the part done, from 0 to 1.
    case signing(Double)
}
