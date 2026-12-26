import XCTest

/// Tests of ``NopeAppUITests/firstSizeNotLarger(_:)``, the rule the tests that measure a text at
/// every text size apply instead of the audit's Dynamic Type check (issue #340).
/// Launches no app: the rule belongs to this UI test target's helpers, which a unit test target
/// can't import, so its tests stay beside it (issue #336).
final class TextSizeGrowthTests: XCTestCase {
    /// A text larger at every size passes.
    func testATextThatGrowsAtEverySizePasses() {
        XCTAssertNil(NopeAppUITests.firstSizeNotLarger([10, 12, 14, 17, 20, 30, 40, 52, 63]))
    }

    /// A text that keeps its size from one step to the next fails at that step.
    func testATextThatStopsGrowingFails() {
        XCTAssertEqual(NopeAppUITests.firstSizeNotLarger([10, 12, 14, 14, 20, 30, 40, 52, 63]), 3)
    }

    /// A text that gets smaller fails at that step.
    func testATextThatShrinksFails() {
        XCTAssertEqual(NopeAppUITests.firstSizeNotLarger([10, 12, 14, 17, 20, 30, 40, 52, 50]), 8)
    }

    /// A text that never changes fails at the second size.
    func testATextThatDoesntScaleFails() {
        XCTAssertEqual(NopeAppUITests.firstSizeNotLarger(Array(repeating: 40, count: 9)), 1)
    }
}
