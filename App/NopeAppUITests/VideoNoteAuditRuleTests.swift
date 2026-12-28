import XCTest

/// Tests of ``NopeAppUITests/isMeasuredVideoNote(_:label:note:)``, the one finding set aside on two
/// measured notes about video, and of ``NopeAppUITests/isMeasuredVideoRow(_:label:rows:)``, for seven
/// measured texts of the video settings (the maintainer's decisions of 2026-12-28; docs/TESTING.md, "Two
/// notes about video" and "Seven texts of the video settings").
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

    /// The rows' patterns with the iPad's heading, whatever device runs the test.
    private static let recordRun = ["Next video starts at", NopeAppUITests.measuredTimecodeRow, "Reset Record Run", "Focus and exposure"]

    /// The Dynamic Type finding on each measured row is set aside, and "Text clipped" on the timecode only.
    func testFindingsOnTheMeasuredRowsAreSetAside() {
        let slowMotion = "This lens has no rates above 60 fps for slow motion."
        for label in ["Frame Rate", "30 fps", slowMotion] {
            XCTAssertTrue(NopeAppUITests.isMeasuredVideoRow(.dynamicType, label: label, rows: NopeAppUITests.measuredFrameRateRows), label)
            XCTAssertFalse(NopeAppUITests.isMeasuredVideoRow(.textClipped, label: label, rows: NopeAppUITests.measuredFrameRateRows), label)
        }
        for label in ["Next video starts at", "Reset Record Run", "Focus and exposure", "3 seconds, frame 0"] {
            XCTAssertTrue(NopeAppUITests.isMeasuredVideoRow(.dynamicType, label: label, rows: Self.recordRun), label)
            XCTAssertEqual(
                NopeAppUITests.isMeasuredVideoRow(.textClipped, label: label, rows: Self.recordRun), label == "3 seconds, frame 0", label)
        }
    }

    /// Findings on other texts, with no element, or of another kind still fail.
    func testOtherFindingsBesideTheMeasuredRowsStillFail() {
        for label in ["Timecode", "Record Run", "60 fps", "Frame Rate, 30 fps", "Next video starts at, 3 seconds, frame 0", "", nil] {
            for rows in [NopeAppUITests.measuredFrameRateRows, Self.recordRun] {
                XCTAssertFalse(NopeAppUITests.isMeasuredVideoRow(.dynamicType, label: label, rows: rows), label ?? "no element")
            }
        }
        for type: XCUIAccessibilityAuditType in [.contrast, .hitRegion, .elementDetection, .trait] {
            XCTAssertFalse(NopeAppUITests.isMeasuredVideoRow(type, label: "3 seconds, frame 0", rows: Self.recordRun), "\(type.rawValue)")
        }
    }
}
