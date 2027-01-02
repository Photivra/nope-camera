import Foundation
import NopeCore
import os

/// A recording with a look, made of one file or two: joins what happens to each into one start and one
/// end (decision V11). Apart from the camera, so every order of events is tested.
///
/// With Also Save Unmodified the movie output and the look's writer record at the same time. The
/// recording has started when both have, and when one ends, for whatever reason, the other is asked to
/// stop: the person never goes on filming with half of what they asked for. What is complete is kept.
final class LookRecording: Sendable {
    /// One of the files.
    enum File: Hashable, Sendable {
        /// The one with the look.
        case look
        /// The unmodified one.
        case unmodified
    }

    /// The recording so far.
    private struct State {
        /// The files that haven't started.
        var waiting: Set<File>
        /// The files that have ended.
        var results: [File: Result<RecordedMovie, RecordingError>] = [:]
        /// Reports the start; `nil` once it is reported.
        var started: (@Sendable (RecordingError?) -> Void)?
    }

    /// The files.
    private let files: Set<File>
    /// The recording so far.
    private let state: OSAllocatedUnfairLock<State>
    /// Reports the end.
    private let ended: @Sendable (Result<RecordedMovie, RecordingError>) -> Void
    /// Asks every file still recording to stop.
    private let stop: @Sendable () -> Void
    /// Deletes a complete file that isn't kept.
    private let release: @Sendable (URL) -> Void

    /// Creates a recording that is about to start.
    ///
    /// - Parameters:
    ///   - files: The files it makes.
    ///   - started: Called once: with `nil` when every file has started, or with an error when one
    ///     couldn't. No file is left then, and nothing else is called.
    ///   - ended: Called once, after the start was reported.
    ///   - stop: Asks every file still recording to stop; each one's end is still to be reported here.
    ///   - release: Deletes a file.
    init(
        files: Set<File>, started: @escaping @Sendable (RecordingError?) -> Void,
        ended: @escaping @Sendable (Result<RecordedMovie, RecordingError>) -> Void, stop: @escaping @Sendable () -> Void,
        release: @escaping @Sendable (URL) -> Void
    ) {
        self.files = files
        state = OSAllocatedUnfairLock(initialState: State(waiting: files, started: started))
        self.ended = ended
        self.stop = stop
        self.release = release
    }

    /// Records that a file has started, or couldn't.
    ///
    /// - Parameters:
    ///   - file: The file.
    ///   - error: Why it couldn't, which is also its end, or `nil`.
    func started(_ file: File, _ error: RecordingError?) {
        if let error { return ended(file, .failure(error)) }
        let (hasEnd, report) = state.withLock { state -> (Bool, (@Sendable (RecordingError?) -> Void)?) in
            state.waiting.remove(file)
            guard state.results.isEmpty else { return (true, nil) }
            guard state.waiting.isEmpty else { return (false, nil) }
            defer { state.started = nil }
            return (false, state.started)
        }
        report?(nil)
        // The other has ended before this one could be stopped. The end reports the start too.
        if hasEnd { stop() }
    }

    /// Records that a file has ended.
    ///
    /// - Parameters:
    ///   - file: The file.
    ///   - result: The file's recording, or why there is none. Its file is then deleted already.
    func ended(_ file: File, _ result: Result<RecordedMovie, RecordingError>) {
        let (results, started) = state.withLock { state in
            state.results[file] = result
            return (state.results, state.started)
        }
        guard results.count == files.count else { return stop() }
        guard let started else { return ended(Self.joined(results)) }
        // Not every file had started when the first ended.
        let errors = results.values.compactMap(\.failure)
        guard errors.isEmpty else {
            for movie in results.values.compactMap({ try? $0.get() }) { release(movie.url) }
            started(errors.contains(.storageFull) ? .storageFull : .startFailed)
            return
        }
        started(nil)
        ended(Self.joined(results))
    }

    /// The recording two ended files make.
    ///
    /// - Parameter results: Each file's end.
    /// - Returns: The file with the look, with the unmodified one beside it; or the unmodified one alone
    ///   when that is all there is; or why there is neither.
    static func joined(_ results: [File: Result<RecordedMovie, RecordingError>]) -> Result<RecordedMovie, RecordingError> {
        let look = try? results[.look]?.get(), unmodified = try? results[.unmodified]?.get()
        guard let movie = look ?? unmodified else {
            return .failure(results.values.contains(.failure(.storageFull)) ? .storageFull : .recordingFailed)
        }
        let beside: UnmodifiedMovie =
            if look == nil || results[.unmodified] == nil {
                .none
            } else if let unmodified {
                .recorded(unmodified.url, selection: unmodified.selection)
            } else {
                .failed
            }
        return .success(
            RecordedMovie(
                url: movie.url, duration: movie.duration, byteCount: movie.byteCount,
                systemEnd: movie.systemEnd ?? unmodified?.systemEnd, selection: movie.selection, hasLook: look != nil,
                unmodified: beside, missedFrames: [look, unmodified].compactMap { $0?.missedFrames }.max(),
                pauses: [look, unmodified].compactMap { $0?.pauses }.flatMap(\.self)))
    }
}

extension Result {
    /// The error, or `nil` for a success.
    fileprivate var failure: Failure? {
        guard case .failure(let error) = self else { return nil }
        return error
    }
}
