import CoreGraphics
import SwiftUI
import Testing

@testable import NopeUI

/// The shape that ends scrolled content below Night Mode's time and battery (``BelowTopEdge``).
struct BelowTopEdgeTests {
    /// A view's bounds, not at the origin.
    static let bounds = CGRect(x: 10, y: 60, width: 300, height: 400)

    @Test func cutLeavesOutOnlyWhatIsAboveTheTopEdge() {
        let path = BelowTopEdge(isCut: true).path(in: Self.bounds)
        #expect(!path.contains(CGPoint(x: 150, y: 59)))
        #expect(!path.contains(CGPoint(x: -100, y: 0)))
        for inside in [CGPoint(x: 150, y: 61), CGPoint(x: -100, y: 100), CGPoint(x: 900, y: 100), CGPoint(x: 150, y: 900)] {
            #expect(path.contains(inside), "\(inside)")
        }
    }

    @Test func uncutHidesNothingAroundTheView() {
        let path = BelowTopEdge(isCut: false).path(in: Self.bounds)
        for inside in [CGPoint(x: 150, y: 0), CGPoint(x: -100, y: 100), CGPoint(x: 900, y: 100), CGPoint(x: 150, y: 900)] {
            #expect(path.contains(inside), "\(inside)")
        }
    }
}
