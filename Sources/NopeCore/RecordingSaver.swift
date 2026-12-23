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
    /// - Parameters:
    ///   - url: The movie's file, which the library moves when it succeeds.
    ///   - fileName: The name Photos keeps for it, with its extension.
    /// - Throws: ``RecordingError/photosAccessDenied`` or ``RecordingError/saveFailed``.
    func add(_ url: URL, named fileName: String) async throws(RecordingError)
}

/// Makes each recording hold only what the person's details allow, signs it when signing is on, and
/// adds it to Photos.
///
/// Stability: stable since 1.3.
///
/// Privacy rules it enforces (AGENTS.md):
/// - **Fail closed.** The finished file is read back with the project's own reader
///   (``MovieReader``). One with anything its ``MovieMetadataPlan`` doesn't allow is copied without
///   it, and the copy is read back the same way. If that doesn't pass either, nothing is saved.
/// - **A signature adds the signature and nothing else.** The signed copy is made last, and read
///   back too: it must hold what the checked file held plus one Content Credentials box. One that
///   doesn't is deleted; the video is saved unsigned, and says so (AGENTS.md, "Honesty").
/// - **Photos never linger.** The recording's file, and any copy, is gone when
///   ``save(_:plan:end:settings:details:progress:)`` returns or throws: moved into Photos, or
///   deleted.
///
/// The signed copy is written in the checked file's own folder, so it has the same file protection
/// and the same clean-up at the next launch if the app is closed meanwhile. For that time both files
/// take space, which ``RecordingTimeLeft`` keeps free.
///
/// ```swift
/// model.video.saver = RecordingSaver(
///     library: PhotoKitMovieLibrary(brand: .app), rewriter: SystemMovieRewriter(brand: .app), signer: signer)
/// ```
public struct RecordingSaver: RecordingSaving {
    /// Where recordings go.
    private let library: any MovieLibrary
    /// Checks each recording, and copies it when it has to.
    private let preparer: MoviePreparer

    /// Signs recordings, or `nil` in an app that has no signer.
    private let signer: (any RecordingSigning)?

    /// Creates a saver.
    ///
    /// - Parameters:
    ///   - library: Where recordings go.
    ///   - rewriter: Copies a recording without what isn't allowed and with its timecode, or `nil`
    ///     to save only recordings that already pass, without a timecode.
    ///   - signer: Signs recordings. With `nil`, a recording made with signing on is saved unsigned
    ///     and says so.
    public init(library: any MovieLibrary, rewriter: (any MovieRewriting)?, signer: (any RecordingSigning)?) {
        self.library = library
        self.signer = signer
        preparer = MoviePreparer(rewriter: rewriter)
    }

    /// Prepares a recording, signs it if signing was on, adds it to Photos and deletes what is left of
    /// its files.
    ///
    /// - Parameters:
    ///   - movie: The recording.
    ///   - plan: What was recorded.
    ///   - end: Why it ended.
    ///   - settings: The person's signing and naming choices when the recording started.
    ///   - details: What the file may hold: its codec is the only one it may use.
    ///   - progress: Called when the step changes.
    /// - Returns: What was saved.
    /// - Throws: ``RecordingError/metadataNotAllowed`` when the file didn't pass, or the library's
    ///   error.
    public func save(
        _ movie: RecordedMovie, plan: VideoPlan, end: RecordingEnd, settings: SaveSettings, details: MovieMetadataPlan,
        progress: @escaping @Sendable (RecordingSaveStep) -> Void
    ) async throws(RecordingError) -> SavedRecording {
        defer { try? FileManager.default.removeItem(at: movie.url) }
        let prepared = try await preparer.prepare(movie.url, plan: details, selection: movie.selection)
        defer { try? FileManager.default.removeItem(at: prepared.url) }
        var file = prepared.url, byteCount = prepared.byteCount, signature = RecordingSignature.off
        let copy = prepared.url.deletingLastPathComponent()
            .appendingPathComponent(UUID().uuidString).appendingPathExtension(prepared.url.pathExtension)
        defer { try? FileManager.default.removeItem(at: copy) }
        if settings.metadata.signsPhotos {
            do throws(RecordingSigningError) {
                byteCount = try await sign(prepared, to: copy, plan: plan, progress: progress)
                (file, signature) = (copy, .signed)
            } catch {
                signature = error == .storageFull ? .noRoom : .failed
            }
            // Only one of the two is saved. The other goes now: Photos may need the room.
            try? FileManager.default.removeItem(at: file == copy ? prepared.url : copy)
            progress(.saving)
        }
        let name = ClipName.base(for: prepared.inventory, neutral: settings.neutralFileNames)
        try await library.add(file, named: "\(name).mov")
        let selection = prepared.isUnevenlySpaced ? nil : movie.selection
        return SavedRecording(
            duration: selection?.duration ?? movie.duration, byteCount: Int64(byteCount), plan: plan, end: end, signature: signature,
            isMissingTimecode: !prepared.hasPlannedTimecode, isUnevenlySpaced: prepared.isUnevenlySpaced)
    }

    /// Writes the signed copy and checks it.
    ///
    /// - Parameters:
    ///   - movie: The checked file.
    ///   - copy: Where the copy goes.
    ///   - plan: What was recorded.
    ///   - progress: Called as signing goes on.
    /// - Returns: The copy's size, in bytes.
    /// - Throws: Why there is no copy that may be saved.
    private func sign(
        _ movie: MoviePreparer.Prepared, to copy: URL, plan: VideoPlan,
        progress: @escaping @Sendable (RecordingSaveStep) -> Void
    ) async throws(RecordingSigningError) -> Int {
        guard let signer else { throw .signingFailed }
        progress(.signing(0))
        try await signer.sign(movie.url, to: copy, plan: plan) { progress(.signing($0)) }
        guard let signed = try? MovieFile(url: copy),
            Self.isSignedCopy(MovieInventory(reading: signed), of: movie.inventory)
        else { throw .signingFailed }
        return signed.count
    }

    /// Whether a signed copy holds what the checked file held, with the Content Credentials box right
    /// after `ftyp` and nothing else added, lost or changed.
    ///
    /// - Parameters:
    ///   - signed: The copy's read-back.
    ///   - source: The checked file's, which has passed its allowlist.
    /// - Returns: `false` for any other difference.
    static func isSignedCopy(_ signed: MovieInventory, of source: MovieInventory) -> Bool {
        var expected = source
        expected.boxes.insert(MovieInventory.contentCredentialsBox, at: min(1, expected.boxes.count))
        return signed == expected
    }
}
