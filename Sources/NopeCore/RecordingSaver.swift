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

/// Makes each recording hold only what the person's details allow, and adds it to Photos.
///
/// Stability: stable since 1.3.
///
/// Privacy rules it enforces (AGENTS.md):
/// - **Fail closed.** The finished file is read back with the project's own reader
///   (``MovieReader``). One with anything its ``MovieMetadataPlan`` doesn't allow is copied without
///   it, and the copy is read back the same way. If that doesn't pass either, nothing is saved.
/// - **Photos never linger.** The recording's file, and any copy, is gone when
///   ``save(_:plan:end:settings:details:)`` returns or throws: moved into Photos, or deleted.
///
/// ```swift
/// model.video.saver = RecordingSaver(
///     library: PhotoKitMovieLibrary(brand: .app), rewriter: SystemMovieRewriter(brand: .app))
/// ```
public struct RecordingSaver: RecordingSaving {
    /// Where recordings go.
    private let library: any MovieLibrary
    /// Checks each recording, and copies it when it has to.
    private let preparer: MoviePreparer

    /// Creates a saver.
    ///
    /// - Parameters:
    ///   - library: Where recordings go.
    ///   - rewriter: Copies a recording without what isn't allowed and with its timecode, or `nil`
    ///     to save only recordings that already pass, without a timecode.
    public init(library: any MovieLibrary, rewriter: (any MovieRewriting)?) {
        self.library = library
        preparer = MoviePreparer(rewriter: rewriter)
    }

    /// Prepares a recording, adds it to Photos and deletes what is left of its file.
    ///
    /// - Parameters:
    ///   - movie: The recording.
    ///   - plan: What was recorded.
    ///   - end: Why it ended.
    ///   - settings: The person's signing and naming choices when the recording started. A
    ///     recording isn't signed yet (docs/plans/1.3.0.md, group VK), so with signing on it is
    ///     saved unsigned and says so.
    ///   - details: What the file may hold: its codec is the only one it may use.
    /// - Returns: What was saved.
    /// - Throws: ``RecordingError/metadataNotAllowed`` when the file didn't pass, or the library's
    ///   error.
    public func save(
        _ movie: RecordedMovie, plan: VideoPlan, end: RecordingEnd, settings: SaveSettings, details: MovieMetadataPlan
    ) async throws(RecordingError) -> SavedRecording {
        defer { try? FileManager.default.removeItem(at: movie.url) }
        let prepared = try await preparer.prepare(movie.url, plan: details)
        defer { try? FileManager.default.removeItem(at: prepared.url) }
        let name = ClipName.base(for: prepared.inventory, neutral: settings.neutralFileNames)
        try await library.add(prepared.url, named: "\(name).mov")
        return SavedRecording(
            duration: movie.duration, byteCount: Int64(prepared.byteCount), plan: plan, end: end,
            signature: settings.metadata.signsPhotos ? .failed : .off, isMissingTimecode: !prepared.hasPlannedTimecode)
    }
}
