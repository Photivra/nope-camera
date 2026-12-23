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
    }

    @Test func anIncompleteFileIsAFailure() {
        #expect(MovieOutputEnd.outcome(of: Self.error(.diskFull, finished: false)) == .failed(.storageFull))
        #expect(MovieOutputEnd.outcome(of: Self.error(.unknown, finished: nil)) == .failed(.recordingFailed))
        // The same number in another domain is not a full disk.
        let other = NSError(domain: "other", code: AVError.Code.diskFull.rawValue)
        #expect(MovieOutputEnd.outcome(of: other) == .failed(.recordingFailed))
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
