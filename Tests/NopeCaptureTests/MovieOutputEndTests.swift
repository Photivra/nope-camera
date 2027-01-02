import AVFoundation
import NopeCore
import Testing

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
        // The camera was set up again during the recording: the person reads that it stopped by itself.
        #expect(MovieOutputEnd.outcome(of: Self.error(.sessionConfigurationChanged, finished: true)) == .finished(.cameraStopped))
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
