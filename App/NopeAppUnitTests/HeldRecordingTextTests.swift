import Foundation
import NopeCore
import Testing

@testable import NopeUI

/// The words of the Keep This Video? alert (the maintainer's decisions of 2026-12-30).
@MainActor
struct HeldRecordingTextTests {
    @Test func theAlertAsksAndOffersBothAnswers() {
        #expect(HeldRecordingText.title == "Keep This Video?")
        #expect(HeldRecordingText.keep == "Keep Video" && HeldRecordingText.delete == "Delete Video")
    }

    @Test func aDetailIsNamedByItsSwitchOrItsOwnName() {
        #expect(HeldRecordingText.name(of: .setting(.location)) == "Location")
        #expect(HeldRecordingText.name(of: .setting(.dateAndTime)) == "Date and Time Taken")
        #expect(HeldRecordingText.name(of: .entry("com.apple.quicktime.content.identifier")) == "com.apple.quicktime.content.identifier")
    }

    @Test func theMessageNamesWhatTheVideoHolds() {
        #expect(
            HeldRecordingText.message(for: [.setting(.location)])
                == "It holds Location, which Photivra Nope Camera normally leaves out, and it couldn't be removed.")
        #expect(
            HeldRecordingText.message(for: [.setting(.location), .setting(.dateAndTime)])
                == "It holds Location and Date and Time Taken, which Photivra Nope Camera normally leaves out, and it couldn't be removed.")
    }
}
