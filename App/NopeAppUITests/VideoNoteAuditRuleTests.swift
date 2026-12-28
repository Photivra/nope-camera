import XCTest

/// Tests of ``NopeAppUITests/isMeasuredVideoNote(_:label:note:)``, the one finding set aside on two
/// measured notes about video (the maintainer's decision of 2026-12-28; docs/TESTING.md, "Two notes
/// about video").
///
/// Launches no app: the rule belongs to the audit helper of this UI test target and takes
/// XCUIAccessibilityAuditType, so a unit test target can't reach it (issue #336).
final class VideoNoteAuditRuleTests: XCTestCase {
    /// The start of a measured note, and a whole one.
    private static let note = NopeAppUITests.measuredRecordRunText
    private static let label = note + ", but it shows how much you recorded."

    /// The Dynamic Type finding on the note is set aside.
    func testATextSizeFindingOnTheNoteIsSetAside() {
        XCTAssertTrue(NopeAppUITests.isMeasuredVideoNote(.dynamicType, label: Self.label, note: Self.note))
    }

    /// The same finding on another text, or with no element, still fails.
    func testATextSizeFindingElsewhereStillFails() {
        for label in ["Record Run", NopeAppUITests.measuredVideoMicrophoneText, "", nil] {
            XCTAssertFalse(NopeAppUITests.isMeasuredVideoNote(.dynamicType, label: label, note: Self.note), label ?? "no element")
        }
    }

    /// Any other finding on the note still fails.
    func testOtherChecksOnTheNoteStillFail() {
        for type: XCUIAccessibilityAuditType in [.contrast, .textClipped, .hitRegion, .elementDetection, .trait] {
            XCTAssertFalse(NopeAppUITests.isMeasuredVideoNote(type, label: Self.label, note: Self.note), "\(type.rawValue)")
        }
    }
}
