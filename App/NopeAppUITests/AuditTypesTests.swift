import XCTest

/// Tests of ``XCUIApplication/singleAuditTypes``, the audits that run one type at a time when a
/// whole audit doesn't finish in XCTest's time. They launch no app.
final class AuditTypesTests: XCTestCase {
    /// One audit for each type XCTest defines on iOS, and none for a bit that names no type: in CI the
    /// audit of bit 4 ran past XCTest's time limit (run 49976211729).
    func testTheSingleAuditsAreTheDefinedTypes() {
        let bits = XCUIApplication.singleAuditTypes.map(\.rawValue)
        XCTAssertEqual(bits, [1 << 0, 1 << 1, 1 << 2, 1 << 3, 1 << 16, 1 << 17, 1 << 18])
        XCTAssertEqual(Set(bits).count, bits.count, "each type once")
        XCTAssertFalse(bits.contains(1 << 4), "bit 4 names no type")
    }
}
