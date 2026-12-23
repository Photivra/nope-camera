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

/// Checks each recording against its allowlist and adds it to Photos.
///
/// Stability: stable since 1.3.
///
/// Privacy rules it enforces (AGENTS.md):
/// - **Fail closed.** The finished file is read back with the project's own reader
///   (``MovieReader``). One with anything beyond what it needs to play is not saved.
/// - **Photos never linger.** The recording's file is gone when ``save(_:plan:end:settings:)``
///   returns or throws: moved into Photos, or deleted.
///
/// ```swift
/// model.video.saver = RecordingSaver(library: PhotoKitMovieLibrary(brand: .app))
/// ```
public struct RecordingSaver: RecordingSaving {
    /// Where recordings go.
    private let library: any MovieLibrary

    /// Creates a saver.
    ///
    /// - Parameter library: Where recordings go.
    public init(library: any MovieLibrary) {
        self.library = library
    }

    /// Checks a recording, adds it to Photos and deletes what is left of its file.
    ///
    /// - Parameters:
    ///   - movie: The recording.
    ///   - plan: What was recorded: its codec is the only one the file may hold.
    ///   - end: Why it ended.
    ///   - settings: The person's details and signing choices when the recording started. A
    ///     recording isn't signed yet (docs/plans/1.3.0.md, group VK), so with signing on it is
    ///     saved unsigned and says so.
    /// - Returns: What was saved.
    /// - Throws: ``RecordingError/metadataNotAllowed`` when the file didn't pass, or the library's
    ///   error.
    public func save(_ movie: RecordedMovie, plan: VideoPlan, end: RecordingEnd, settings: SaveSettings)
        async throws(RecordingError) -> SavedRecording
    {
        defer { try? FileManager.default.removeItem(at: movie.url) }
        guard Self.passes(movie.url, codec: plan.format.codec) else { throw .metadataNotAllowed }
        try await library.add(movie.url)
        return SavedRecording(
            duration: movie.duration, byteCount: movie.byteCount, plan: plan, end: end,
            signature: settings.metadata.signsPhotos ? .failed : .off)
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
