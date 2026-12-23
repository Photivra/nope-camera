import AVFoundation
import NopeCore
import Testing

@testable import NopeCapture

/// The access to external drives, from the system's status (issue #251).
struct DriveAccessTests {
    @Test(arguments: [
        (AVAuthorizationStatus.authorized, DriveAccess.allowed), (.notDetermined, .notDetermined),
        (.denied, .denied), (.restricted, .denied),
    ])
    func accessFollowsTheSystem(_ status: AVAuthorizationStatus, _ access: DriveAccess) {
        #expect(DriveAccess(status) == access)
    }

    @Test func anUnknownStatusIsDenied() throws {
        #expect(DriveAccess(try #require(AVAuthorizationStatus(rawValue: 99))) == .denied)
    }
}
