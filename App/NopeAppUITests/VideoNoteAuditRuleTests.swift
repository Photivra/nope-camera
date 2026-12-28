import XCTest

/// Tests of ``NopeAppUITests/isMeasuredVideoNote(_:label:note:)``, the one finding set aside on a measured
/// note about video, and of ``NopeAppUITests/isMeasuredTimecodeClipping(_:label:)``, the one set aside on the
/// timecode under Record Run (the maintainer's decisions of 2026-12-28; docs/TESTING.md, "The note under Sound
/// in What's in This Video" and "The texts of the Format page and under Record Run").
///
/// Launches no app: the rule belongs to the audit helper of this UI test target and takes
/// XCUIAccessibilityAuditType, so a unit test target can't reach it (issue #336).
final class VideoNoteAuditRuleTests: XCTestCase {
    /// The start of a measured note, and a whole one.
    private static let note = NopeAppUITests.measuredVideoMicrophoneText
    private static let label = note + " Nothing names it."

    /// The Dynamic Type finding on the note is set aside.
    func testATextSizeFindingOnTheNoteIsSetAside() {
        XCTAssertTrue(NopeAppUITests.isMeasuredVideoNote(.dynamicType, label: Self.label, note: Self.note))
    }

    /// The same finding on another text, or with no element, still fails.
    func testATextSizeFindingElsewhereStillFails() {
        for label in ["Sound", "It holds no time of day", "", nil] {
            XCTAssertFalse(NopeAppUITests.isMeasuredVideoNote(.dynamicType, label: label, note: Self.note), label ?? "no element")
        }
    }

    /// Any other finding on the note still fails.
    func testOtherChecksOnTheNoteStillFail() {
        for type: XCUIAccessibilityAuditType in [.contrast, .textClipped, .hitRegion, .elementDetection, .trait] {
            XCTAssertFalse(NopeAppUITests.isMeasuredVideoNote(type, label: Self.label, note: Self.note), "\(type.rawValue)")
        }
    }

    /// "Text clipped" on the timecode under Record Run is set aside.
    func testTextClippedOnTheTimecodeIsSetAside() {
        for label in ["0 seconds, frame 0", "3 seconds, frame 0", "1 minute, 5 seconds, frame 7"] {
            XCTAssertTrue(NopeAppUITests.isMeasuredTimecodeClipping(.textClipped, label: label), label)
        }
    }

    /// "Text clipped" on another text or with no element, and any other finding on the timecode, still fail.
    func testOtherFindingsBesideTheTimecodeStillFail() {
        for label in ["Timecode", "Next video starts at", "Reset Record Run", "Next video starts at, 3 seconds, frame 0", "", nil] {
            XCTAssertFalse(NopeAppUITests.isMeasuredTimecodeClipping(.textClipped, label: label), label ?? "no element")
        }
        for type: XCUIAccessibilityAuditType in [.dynamicType, .contrast, .hitRegion, .elementDetection, .trait] {
            XCTAssertFalse(NopeAppUITests.isMeasuredTimecodeClipping(type, label: "3 seconds, frame 0"), "\(type.rawValue)")
        }
    }
}
