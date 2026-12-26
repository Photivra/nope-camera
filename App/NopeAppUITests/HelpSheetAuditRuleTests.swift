import XCTest

/// Tests of ``NopeAppUITests/isSetAsideOnAHelpSheet(_:namesElement:isPad:)``, the one finding set
/// aside on Help pages in the iPad sheet (the maintainer's decision of 2026-12-18) and in What's in
/// This Video on iPad (2026-12-25), and of ``NopeAppUITests/isPastTheSheetsLowerEdge(_:sheet:window:)``,
/// which leaves out a row that the sheet's lower edge cuts or hides.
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

    /// The iPad's window and the Help sheet's list in it.
    private static let window = CGRect(x: 0, y: 0, width: 820, height: 1180)
    private static let sheet = CGRect(x: 100, y: 260, width: 620, height: 659)

    /// A row below the sheet's lower edge, and one the edge cuts, are left out.
    func testARowPastTheSheetsLowerEdgeIsLeftOut() {
        let below = CGRect(x: 156, y: 922.5, width: 237.5, height: 16)
        let cut = CGRect(x: 136, y: 912.5, width: 548, height: 52)
        for row in [below, cut] {
            XCTAssertTrue(NopeAppUITests.isPastTheSheetsLowerEdge(row, sheet: Self.sheet, window: Self.window), "\(row)")
        }
    }

    /// A row wholly in the sheet still fails, down to its lower edge.
    func testARowInTheSheetStillFails() {
        let last = CGRect(x: 156, y: 903, width: 237.5, height: 16)
        XCTAssertFalse(NopeAppUITests.isPastTheSheetsLowerEdge(last, sheet: Self.sheet, window: Self.window))
    }

    /// An element beside the sheet, and any row where the list is as wide as the window (iPhone),
    /// still fail.
    func testElementsOutsideASheetStillFail() {
        let beside = CGRect(x: 20, y: 922.5, width: 60, height: 16)
        XCTAssertFalse(NopeAppUITests.isPastTheSheetsLowerEdge(beside, sheet: Self.sheet, window: Self.window))
        let phone = CGRect(x: 0, y: 0, width: 402, height: 874), list = CGRect(x: 0, y: 0, width: 402, height: 800)
        let row = CGRect(x: 36, y: 810, width: 237.5, height: 16)
        XCTAssertFalse(NopeAppUITests.isPastTheSheetsLowerEdge(row, sheet: list, window: phone))
    }
}
