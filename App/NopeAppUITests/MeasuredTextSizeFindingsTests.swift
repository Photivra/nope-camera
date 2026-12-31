import XCTest

/// Tests of ``NopeAppUITests/isUnnamedVideoPageTextSizeFinding(_:namesElement:onPad:)`` and of the texts set
/// aside with it (docs/TESTING.md, "The hidden controls switches, the Manual Controls notes and the Video
/// page on iPad").
///
/// Launches no app: the rules belong to the audit helper of this UI test target and take
/// XCUIAccessibilityAuditType, so a unit test target can't reach them (issue #336).
final class MeasuredTextSizeFindingsTests: XCTestCase {
    /// The Dynamic Type finding on each measured text is set aside; any other finding on it still fails.
    func testOnlyTheTextSizeFindingOnAMeasuredTextIsSetAside() {
        for text in NopeAppUITests.measuredHiddenControlsTexts(onPad: true) + NopeAppUITests.manualControlsNotes {
            XCTAssertTrue(NopeAppUITests.isMeasuredVideoNote(.dynamicType, label: text, note: text), text)
            XCTAssertFalse(NopeAppUITests.isMeasuredVideoNote(.dynamicType, label: "Keep Screen On", note: text), text)
            for type: XCUIAccessibilityAuditType in [.contrast, .textClipped, .hitRegion, .elementDetection, .trait] {
                XCTAssertFalse(NopeAppUITests.isMeasuredVideoNote(type, label: text, note: text), "\(text) \(type.rawValue)")
            }
        }
    }

    /// "Keep Scopes and Readout" is set aside on an iPad only.
    func testTheScopesSwitchIsSetAsideOnIPadOnly() {
        XCTAssertTrue(NopeAppUITests.measuredHiddenControlsTexts(onPad: true).contains("Keep Scopes and Readout"))
        XCTAssertFalse(NopeAppUITests.measuredHiddenControlsTexts(onPad: false).contains("Keep Scopes and Readout"))
    }

    /// On the Video page only the Dynamic Type finding with no element, on iPad, is set aside.
    func testOnlyTheUnnamedTextSizeFindingOnIPadIsSetAside() {
        XCTAssertTrue(NopeAppUITests.isUnnamedVideoPageTextSizeFinding(.dynamicType, namesElement: false, onPad: true))
        XCTAssertFalse(NopeAppUITests.isUnnamedVideoPageTextSizeFinding(.dynamicType, namesElement: true, onPad: true))
        XCTAssertFalse(NopeAppUITests.isUnnamedVideoPageTextSizeFinding(.dynamicType, namesElement: false, onPad: false))
        for type: XCUIAccessibilityAuditType in [.contrast, .textClipped, .hitRegion, .elementDetection, .trait] {
            XCTAssertFalse(
                NopeAppUITests.isUnnamedVideoPageTextSizeFinding(type, namesElement: false, onPad: true), "\(type.rawValue)")
        }
    }
}
