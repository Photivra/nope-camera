import Foundation
import NopeCore
import Synchronization
import Testing

@testable import NopeCapture

/// A recording made of one file or two: every order in which they start and end (decision V11).
struct LookRecordingTests {
    typealias File = LookRecording.File
    typealias End = Result<RecordedMovie, RecordingError>

    /// What a recording reported.
    final class Log: Sendable {
        let starts = Mutex<[RecordingError?]>([])
        let ends = Mutex<[End]>([])
        let stops = Mutex(0)
        let released = Mutex<[URL]>([])
    }

    /// A file's recording.
    static func movie(
        _ file: File, end: RecordingEnd? = nil, selection: MovieFrameSelection? = nil
    ) -> RecordedMovie {
        RecordedMovie(
            url: url(file), duration: file == .look ? 2 : 3, byteCount: file == .look ? 20 : 30, systemEnd: end, selection: selection)
    }
    static func url(_ file: File) -> URL { URL(filePath: file == .look ? "/look.mov" : "/unmodified.mov") }

    static func recording(_ files: Set<File> = [.look, .unmodified]) -> (LookRecording, Log) {
        let log = Log()
        let recording = LookRecording(
            files: files, started: { error in log.starts.withLock { $0.append(error) } },
            ended: { end in log.ends.withLock { $0.append(end) } }, stop: { log.stops.withLock { $0 += 1 } },
            release: { url in log.released.withLock { $0.append(url) } })
        return (recording, log)
    }

    /// The joined recording.
    static func both(systemEnd: RecordingEnd? = nil, selection: MovieFrameSelection? = nil) -> RecordedMovie {
        RecordedMovie(
            url: url(.look), duration: 2, byteCount: 20, systemEnd: systemEnd, selection: selection, hasLook: true,
            unmodified: .recorded(url(.unmodified), selection: selection))
    }

    /// Of two time-lapses, the one that misses more frames says how many.
    @Test func theHigherCountOfMissedFramesIsKept() throws {
        func lapse(_ file: File, _ missed: Int?) -> Result<RecordedMovie, RecordingError> {
            .success(RecordedMovie(url: Self.url(file), duration: 1, byteCount: 1, missedFrames: missed))
        }
        #expect(try LookRecording.joined([.look: lapse(.look, 2), .unmodified: lapse(.unmodified, 5)]).get().missedFrames == 5)
        #expect(try LookRecording.joined([.look: lapse(.look, 0)]).get().missedFrames == 0)
        #expect(try LookRecording.joined([.look: lapse(.look, nil), .unmodified: lapse(.unmodified, nil)]).get().missedFrames == nil)
    }

    /// The movie output notes its pauses, the look's writer has none to note.
    @Test func thePausesOfEitherFileAreKept() throws {
        let look = RecordedMovie(url: Self.url(.look), duration: 1, byteCount: 1)
        let unmodified = RecordedMovie(url: Self.url(.unmodified), duration: 1, byteCount: 1, pauses: [0.5])
        #expect(try LookRecording.joined([.look: .success(look), .unmodified: .success(unmodified)]).get().pauses == [0.5])
        #expect(try LookRecording.joined([.look: .success(look)]).get().pauses.isEmpty)
    }

    @Test func oneFileIsReportedAsItIs() {
        let (recording, log) = Self.recording([.look])
        recording.started(.look, nil)
        #expect(log.starts.withLock { $0 } == [nil])
        recording.ended(.look, .success(Self.movie(.look, end: .storageFull)))
        let joined = RecordedMovie(url: Self.url(.look), duration: 2, byteCount: 20, systemEnd: .storageFull, hasLook: true)
        #expect(log.ends.withLock { $0 } == [.success(joined)])
        #expect(log.stops.withLock { $0 } == 0)
    }

    /// The start is reported when both have started; the first to end stops the other.
    @Test(arguments: [[File.look, .unmodified], [.unmodified, .look]])
    func twoFilesStartAndEndTogether(order: [File]) {
        let (recording, log) = Self.recording()
        recording.started(order[0], nil)
        #expect(log.starts.withLock { $0 }.isEmpty)
        recording.started(order[1], nil)
        #expect(log.starts.withLock { $0 } == [nil])
        recording.ended(order[0], .success(Self.movie(order[0], end: .tooHot)))
        #expect(log.stops.withLock { $0 } == 1 && log.ends.withLock { $0 }.isEmpty)
        recording.ended(order[1], .success(Self.movie(order[1])))
        #expect(log.ends.withLock { $0 } == [.success(Self.both(systemEnd: .tooHot))])
        #expect(log.stops.withLock { $0 } == 1 && log.released.withLock { $0 }.isEmpty)
    }

    /// What is complete is kept: the other file alone, and it is said which one is missing.
    @Test func oneOfTwoFilesMayFail() {
        for failed in [File.look, .unmodified] {
            let (recording, log) = Self.recording()
            for file in [File.look, .unmodified] { recording.started(file, nil) }
            recording.ended(failed, .failure(.recordingFailed))
            let kept: File = failed == .look ? .unmodified : .look
            recording.ended(kept, .success(Self.movie(kept)))
            let movie = try? log.ends.withLock { $0 }.first?.get()
            #expect(movie?.url == Self.url(kept) && movie?.hasLook == (kept == .look))
            #expect(movie?.unmodified == (kept == .look ? .failed : UnmodifiedMovie.none))
        }
    }

    @Test(arguments: [(RecordingError.recordingFailed, RecordingError.recordingFailed), (.storageFull, .storageFull)])
    func twoFailedFilesAreNoRecording(error: RecordingError, reported: RecordingError) {
        let (recording, log) = Self.recording()
        for file in [File.look, .unmodified] { recording.started(file, nil) }
        recording.ended(.look, .failure(.recordingFailed))
        recording.ended(.unmodified, .failure(error))
        #expect(log.ends.withLock { $0 } == [.failure(reported)])
    }

    /// One file can't start: the other is stopped and deleted, and nothing was recorded.
    @Test(arguments: [(RecordingError.startFailed, RecordingError.startFailed), (.storageFull, .storageFull)])
    func aFileThatCannotStartIsNoRecording(error: RecordingError, reported: RecordingError) {
        let (recording, log) = Self.recording()
        recording.started(.unmodified, nil)
        recording.started(.look, error)
        #expect(log.stops.withLock { $0 } == 1 && log.starts.withLock { $0 }.isEmpty)
        recording.ended(.unmodified, .success(Self.movie(.unmodified)))
        #expect(log.starts.withLock { $0 } == [reported])
        #expect(log.released.withLock { $0 } == [Self.url(.unmodified)] && log.ends.withLock { $0 }.isEmpty)
    }

    /// A file that starts after the other failed is stopped, as that stop came too early for it.
    @Test func aFileThatStartsTooLateIsStoppedAgain() {
        let (recording, log) = Self.recording()
        recording.started(.look, .startFailed)
        recording.started(.unmodified, nil)
        #expect(log.stops.withLock { $0 } == 2 && log.starts.withLock { $0 }.isEmpty)
        recording.ended(.unmodified, .success(Self.movie(.unmodified)))
        #expect(log.starts.withLock { $0 } == [.startFailed])
    }

    /// One file ends before the other has started, and both are complete: a short recording.
    @Test func aRecordingMayEndWhileItStarts() {
        let (recording, log) = Self.recording()
        recording.started(.look, nil)
        recording.ended(.look, .success(Self.movie(.look)))
        recording.started(.unmodified, nil)
        recording.ended(.unmodified, .success(Self.movie(.unmodified)))
        #expect(log.starts.withLock { $0 } == [nil])
        #expect(log.ends.withLock { $0 } == [.success(Self.both())])
    }

    /// Each file of an automatic time-lapse has its own frames to leave out.
    @Test func theSelectionsAreKept() {
        let selection = MovieFrameSelection(frames: [0, 2], playbackRate: 30)
        let joined = LookRecording.joined([
            .look: .success(Self.movie(.look, selection: selection)), .unmodified: .success(Self.movie(.unmodified, selection: selection)),
        ])
        #expect(joined == .success(Self.both(selection: selection)))
    }
}
