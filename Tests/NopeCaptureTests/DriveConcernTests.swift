import AVFoundation
import NopeCore
import Testing

@testable import NopeCapture

/// Why a drive isn't recommended, from the system's reasons (issue #251). iOS names them from iOS 27
/// on, so on iOS 26 these tests have nothing to check.
struct DriveConcernTests {
    @Test func eachReasonOfTheSystemHasItsConcern() {
        guard #available(iOS 27.0, *) else { return }
        #expect(DriveConcern(.encrypted) == .encrypted)
        #expect(DriveConcern(.unsupportedFileSystem) == .unsupportedFormat)
        #expect(DriveConcern(.slowWritingSpeed) == .slow)
        #expect(DriveConcern(.unknownWritingSpeed) == .speedUnknown)
    }

    @Test func aReasonTheAppDoesNotKnowHasNone() {
        guard #available(iOS 27.0, *) else { return }
        #expect(DriveConcern(AVExternalStorageDevice.ReasonNotRecommendedForCaptureUse(rawValue: "a later reason")) == nil)
    }
}
