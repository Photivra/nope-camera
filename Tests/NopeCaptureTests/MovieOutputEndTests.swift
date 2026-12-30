import AVFoundation
import NopeCore
import Testing
import os

@testable import NopeCapture

/// How a recording's end is read from the movie output (issue #22).
struct MovieOutputEndTests {
    /// An AVFoundation error.
    private static func error(_ code: AVError.Code, finished: Bool?) -> NSError {
        NSError(
            domain: AVFoundationErrorDomain, code: code.rawValue,
            userInfo: finished.map { [AVErrorRecordingSuccessfullyFinishedKey: $0] } ?? [:])
    }

    @Test func anEndTheAppAskedForIsComplete() {
        #expect(MovieOutputEnd.outcome(of: nil) == .finished(nil))
    }

    @Test func aCompleteFileIsKeptWithItsReason() {
        #expect(MovieOutputEnd.outcome(of: Self.error(.diskFull, finished: true)) == .finished(.storageFull))
        #expect(MovieOutputEnd.outcome(of: Self.error(.sessionWasInterrupted, finished: true)) == .finished(.cameraStopped))
    }

    @Test func anIncompleteFileIsAFailure() {
        #expect(MovieOutputEnd.outcome(of: Self.error(.diskFull, finished: false)) == .failed(.storageFull))
        #expect(MovieOutputEnd.outcome(of: Self.error(.unknown, finished: nil)) == .failed(.recordingFailed))
        // The same number in another domain is not a full disk.
        let other = NSError(domain: "other", code: AVError.Code.diskFull.rawValue)
        #expect(MovieOutputEnd.outcome(of: other) == .failed(.recordingFailed))
    }

    /// Each number the log names is read as its own reason, and a complete list is: none is missed when
    /// a reason is added.
    @Test func whyNothingStartedIsReadFromTheNumber() {
        let reasons: [(AVError.Code, MovieOutputEnd.StartRefusal)] = [
            (.sessionNotRunning, .notRunning), (.sessionConfigurationChanged, .reconfigured), (.sessionWasInterrupted, .interrupted),
            (.deviceNotConnected, .noCamera), (.deviceWasDisconnected, .noCamera), (.deviceInUseByAnotherApplication, .noCamera),
            (.mediaServicesWereReset, .servicesReset), (.encoderNotFound, .noEncoder), (.encoderTemporarilyUnavailable, .noEncoder),
            (.sessionHardwareCostOverage, .tooMuch), (.mediaDiscontinuity, .gap), (.noDataCaptured, .noData), (.outOfMemory, .memory),
            (.diskFull, .storageFull), (.unknown, .unknown), (.exportFailed, .other),
        ]
        for (code, reason) in reasons {
            #expect(MovieOutputEnd.startRefusal(of: Self.error(code, finished: false)) == reason, "\(code.rawValue)")
        }
        #expect(Set(reasons.map(\.1)) == Set(MovieOutputEnd.StartRefusal.allCases))
    }

    /// A refused start is tried once more, only while the camera is as it was and only for a reason that
    /// can pass.
    @Test(arguments: MovieOutputEnd.StartRefusal.allCases)
    func aRefusedStartIsTriedOnceMore(_ refusal: MovieOutputEnd.StartRefusal) {
        let stays: Set<MovieOutputEnd.StartRefusal> = [.interrupted, .noCamera, .servicesReset, .tooMuch, .memory, .storageFull]
        #expect(MovieOutputEnd.triesAgain(after: refusal, triesBefore: 0, isReady: true) == !stays.contains(refusal))
        #expect(!MovieOutputEnd.triesAgain(after: refusal, triesBefore: 1, isReady: true))
        #expect(!MovieOutputEnd.triesAgain(after: refusal, triesBefore: 0, isReady: false))
    }

    /// What a file reports to the recording.
    private final class Reports: Sendable {
        /// The calls, in order.
        let calls = OSAllocatedUnfairLock<[String]>(initialState: [])

        /// The delegate of a file that notes its calls here.
        func file(_ url: URL) -> FileRecording {
            FileRecording(
                url, logger: Logger(subsystem: "tests", category: "video"),
                started: { error in self.calls.withLock { $0.append("started \(String(describing: error))") } },
                refused: { refusal, error in self.calls.withLock { $0.append("refused \(refusal) \(error)") } },
                ended: { result in self.calls.withLock { $0.append("ended \((try? result.get()) != nil)") } })
        }
    }

    /// An end before the start is a refused start, never a start or an end; after it, it is the end.
    @Test func anEndBeforeTheStartIsARefusedStart() {
        let output = AVCaptureMovieFileOutput(), url = URL.temporaryDirectory.appending(path: "refused-\(UUID().uuidString).mov")
        let refused = Reports(), full = Reports(), late = Reports()
        refused.file(url).fileOutput(output, didFinishRecordingTo: url, from: [], error: Self.error(.unknown, finished: nil))
        #expect(refused.calls.withLock { $0 } == ["refused unknown startFailed"])
        full.file(url).fileOutput(output, didFinishRecordingTo: url, from: [], error: Self.error(.diskFull, finished: false))
        #expect(full.calls.withLock { $0 } == ["refused storageFull storageFull"])
        let file = late.file(url)
        file.fileOutput(output, didStartRecordingTo: url, from: [])
        file.fileOutput(output, didFinishRecordingTo: url, from: [], error: Self.error(.unknown, finished: nil))
        #expect(late.calls.withLock { $0 } == ["started nil", "ended false"])
    }

    @Test func anErrorOfAnotherFrameworkHasNoNamedReason() {
        #expect(MovieOutputEnd.startRefusal(of: nil) == .other)
        #expect(MovieOutputEnd.startRefusal(of: NSError(domain: "other", code: AVError.Code.diskFull.rawValue)) == .other)
        #expect(MovieOutputEnd.startRefusal(of: NSError(domain: AVFoundationErrorDomain, code: 1)) == .other)
    }

    @Test(arguments: [
        (AVAuthorizationStatus.authorized, MicrophoneAccess.allowed), (.notDetermined, .notDetermined),
        (.denied, .denied), (.restricted, .denied),
    ])
    func microphoneAccessFollowsTheSystem(_ status: AVAuthorizationStatus, _ access: MicrophoneAccess) {
        #expect(MicrophoneAccess(status) == access)
    }

    @Test func anUnknownStatusIsDenied() throws {
        #expect(MicrophoneAccess(try #require(AVAuthorizationStatus(rawValue: 99))) == .denied)
    }
}
