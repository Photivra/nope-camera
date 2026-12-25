import XCTest

/// Tests of ``NopeAppUITests/isSetAsideOnAHelpSheet(_:namesElement:isPad:)``, the one finding set
/// aside on Help pages in the iPad sheet (the maintainer's decision of 2026-12-18), and in What's in
/// This Video on iPad (2026-12-25).
///
/// Launches no app: the rule belongs to the audit helper of this UI test target and takes
/// XCUIAccessibilityAuditType, so a unit test target can't reach it (issue #336).
final class HelpSheetAuditRuleTests: XCTestCase {
    /// A Dynamic Type finding with no element on iPad is set aside.
    func testATextSizeFindingWithNoElementOnIPadIsSetAside() {
        XCTAssertTrue(NopeAppUITests.isSetAsideOnAHelpSheet(.dynamicType, namesElement: false, isPad: true))
    }

    /// A Dynamic Type finding on an element still fails.
    func testATextSizeFindingOnAnElementStillFails() {
        XCTAssertFalse(NopeAppUITests.isSetAsideOnAHelpSheet(.dynamicType, namesElement: true, isPad: true))
    }

    /// On iPhone, where Help isn't a sheet, nothing is set aside.
    func testNothingIsSetAsideOnIPhone() {
        XCTAssertFalse(NopeAppUITests.isSetAsideOnAHelpSheet(.dynamicType, namesElement: false, isPad: false))
    }

    /// Other checks with no element still fail.
    func testOtherChecksWithNoElementStillFail() {
        for type: XCUIAccessibilityAuditType in [.contrast, .textClipped, .hitRegion, .elementDetection, .trait] {
            XCTAssertFalse(NopeAppUITests.isSetAsideOnAHelpSheet(type, namesElement: false, isPad: true), "\(type.rawValue)")
        }
    }
}
