import SwiftUI
import Testing

@testable import NopeUI

/// Which new measurements of a length count.
struct MeasuredLengthTests {
    /// Keeps each measurement that counts, and counts them.
    private func stored(_ measurements: [CGFloat]) -> (length: CGFloat, count: Int) {
        measurements.reduce(into: (0, 0)) { kept, new in
            if new.isRealChange(from: kept.0) { kept = (new, kept.1 + 1) }
        }
    }

    @Test func theLastDigitsOfAMeasurementAreNoChange() {
        #expect(stored([539, 539.0000000000002, 539]) == (539, 1))
        // In the middle between two hundredths, where rounding would go back and forth.
        #expect(stored([539.005, 539.0049999, 539.0050001]) == (539.005, 1))
        #expect(
            !CGSize(width: 759.1111111111111, height: 427)
                .isRealChange(from: CGSize(width: 759.1111111111113, height: 427.0000000000001)))
    }

    @Test func aChangeThatShowsCounts() {
        #expect(stored([539]) == (539, 1))
        #expect(stored([539, 539.5, 539]) == (539, 3))
        #expect(CGSize(width: 10, height: 20).isRealChange(from: .zero))
        #expect(CGSize(width: 10.5, height: 20).isRealChange(from: CGSize(width: 10, height: 20)))
        #expect(CGSize(width: 10, height: 20.5).isRealChange(from: CGSize(width: 10, height: 20)))
    }

    @Test func aRowsHeightKeepsItsLastDigitsAtOneTextSize() {
        var height = HeightAtTextSize()
        height.set(44, at: .large)
        let first = height
        height.set(44.0000000000002, at: .large)
        #expect(height == first)
        height.set(44.0000000000002, at: .xLarge)
        #expect(height.height(at: .xLarge) == 44.0000000000002)
        height.set(62, at: .xLarge)
        #expect(height.height(at: .xLarge) == 62)
    }
}
