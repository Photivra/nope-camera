import Foundation

/// Adds finished recordings to where the person keeps them.
///
/// Stability: stable since 1.3.
public protocol MovieLibrary: Sendable {
    /// Adds a movie to the photo library by moving its file, so nothing is copied.
    ///
    /// May ask for add-only Photos access the first time. Sets no location or date on the asset:
    /// what the file says is what the person chose.
    ///
    /// - Parameter url: The movie's file, which the library moves when it succeeds.
    /// - Throws: ``RecordingError/photosAccessDenied`` or ``RecordingError/saveFailed``.
    func add(_ url: URL) async throws(RecordingError)
}

/// Checks each recording against its allowlist, signs it when signing is on, and adds it to Photos.
///
/// Stability: stable since 1.3.
///
/// Privacy rules it enforces (AGENTS.md):
/// - **Fail closed.** The finished file is read back with the project's own reader
///   (``MovieReader``). One with anything beyond what it needs to play is not saved.
/// - **A signature adds the signature and nothing else.** The signed copy is read back too, and
///   must hold what the recording held plus one Content Credentials box. One that doesn't is
///   deleted; the recording is saved unsigned, and says so (AGENTS.md, "Honesty").
/// - **Photos never linger.** The recording's file and its signed copy are gone when
///   ``save(_:plan:end:settings:progress:)`` returns or throws: moved into Photos, or deleted.
///
/// The signed copy is written in the recording's own folder, so it has the same file protection and
/// the same clean-up at the next launch if the app is closed meanwhile. For that time both files
/// take space, which ``RecordingTimeLeft`` keeps free.
///
/// ```swift
/// model.video.saver = RecordingSaver(library: PhotoKitMovieLibrary(brand: .app), signer: signer)
/// ```
public struct RecordingSaver: RecordingSaving {
    /// Where recordings go.
    private let library: any MovieLibrary

    /// Signs recordings, or `nil` in an app that has no signer.
    private let signer: (any RecordingSigning)?

    /// Creates a saver.
    ///
    /// - Parameters:
    ///   - library: Where recordings go.
    ///   - signer: Signs recordings. With `nil`, a recording made with signing on is saved unsigned
    ///     and says so.
    public init(library: any MovieLibrary, signer: (any RecordingSigning)?) {
        self.library = library
        self.signer = signer
    }

    /// Checks a recording, signs it if signing was on, adds it to Photos and deletes what is left of
    /// its files.
    ///
    /// - Parameters:
    ///   - movie: The recording.
    ///   - plan: What was recorded: its codec is the only one the file may hold.
    ///   - end: Why it ended.
    ///   - settings: The person's details and signing choices when the recording started.
    ///   - progress: Called when the step changes.
    /// - Returns: What was saved.
    /// - Throws: ``RecordingError/metadataNotAllowed`` when the file didn't pass, or the library's
    ///   error.
    public func save(
        _ movie: RecordedMovie, plan: VideoPlan, end: RecordingEnd, settings: SaveSettings,
        progress: @escaping @Sendable (RecordingSaveStep) -> Void
    ) async throws(RecordingError) -> SavedRecording {
        defer { try? FileManager.default.removeItem(at: movie.url) }
        guard Self.passes(movie.url, codec: plan.format.codec) else { throw .metadataNotAllowed }
        var file = movie.url, byteCount = movie.byteCount, signature = RecordingSignature.off
        let copy = movie.url.deletingLastPathComponent()
            .appendingPathComponent(UUID().uuidString).appendingPathExtension(movie.url.pathExtension)
        defer { try? FileManager.default.removeItem(at: copy) }
        if settings.metadata.signsPhotos {
            do throws(RecordingSigningError) {
                byteCount = try await sign(movie.url, to: copy, plan: plan, progress: progress)
                (file, signature) = (copy, .signed)
            } catch {
                signature = error == .storageFull ? .noRoom : .failed
            }
            // Only one of the two is saved. The other goes now: Photos may need the room.
            try? FileManager.default.removeItem(at: file == copy ? movie.url : copy)
            progress(.saving)
        }
        try await library.add(file)
        return SavedRecording(
            duration: movie.duration, byteCount: byteCount, plan: plan, end: end, signature: signature)
    }

    /// Writes the signed copy and checks it.
    ///
    /// - Parameters:
    ///   - movie: The recording.
    ///   - copy: Where the copy goes.
    ///   - plan: What was recorded.
    ///   - progress: Called as signing goes on.
    /// - Returns: The copy's size, in bytes.
    /// - Throws: Why there is no copy that may be saved.
    private func sign(
        _ movie: URL, to copy: URL, plan: VideoPlan, progress: @escaping @Sendable (RecordingSaveStep) -> Void
    ) async throws(RecordingSigningError) -> Int64 {
        guard let signer else { throw .signingFailed }
        progress(.signing(0))
        try await signer.sign(movie, to: copy, plan: plan) { progress(.signing($0)) }
        guard let source = try? MovieFile(url: movie), let signed = try? MovieFile(url: copy),
            Self.isSignedCopy(MovieInventory(reading: signed), of: MovieInventory(reading: source))
        else { throw .signingFailed }
        return Int64(signed.count)
    }

    /// Whether a signed copy holds what the recording held, with the Content Credentials box right
    /// after `ftyp` and nothing else added, lost or changed.
    ///
    /// - Parameters:
    ///   - signed: The copy's read-back.
    ///   - source: The recording's, which has passed its allowlist.
    /// - Returns: `false` for any other difference.
    static func isSignedCopy(_ signed: MovieInventory, of source: MovieInventory) -> Bool {
        var expected = source
        expected.boxes.insert(MovieInventory.contentCredentialsBox, at: min(1, expected.boxes.count))
        return signed == expected
    }

    /// Whether a movie carries only what it needs to play.
    ///
    /// - Parameters:
    ///   - url: The movie's file.
    ///   - codec: The codec recorded.
    /// - Returns: `false` for anything else, and for a file that can't be read.
    static func passes(_ url: URL, codec: VideoFormat.Codec) -> Bool {
        guard let file = try? MovieFile(url: url) else { return false }
        return MovieAllowlist.playable(codec).violations(in: MovieInventory(reading: file)).isEmpty
    }
}
