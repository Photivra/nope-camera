import SwiftUI
import Testing

@testable import NopeUI

/// A measured height that counts only at the text size it was measured at.
@Suite struct HeightAtTextSizeTests {
    @Test func beforeAMeasurementTheLeastHeightCounts() {
        #expect(HeightAtTextSize().height(at: .large) == 0)
        #expect(HeightAtTextSize(least: 44).height(at: .large) == 44)
    }

    @Test func aSetHeightReplacesTheOneBefore() {
        var row = HeightAtTextSize()
        row.set(60, at: .large)
        row.set(48, at: .large)
        #expect(row.height(at: .large) == 48)
    }

    @Test func aRaisedHeightIsTheTallestSoFar() {
        var row = HeightAtTextSize(least: 44)
        row.raise(to: 30, at: .large)
        #expect(row.height(at: .large) == 44, "never under the least")
        row.raise(to: 62, at: .large)
        row.raise(to: 48, at: .large)
        #expect(row.height(at: .large) == 62)
    }

    @Test func aHeightOfAnotherTextSizeNeverCounts() {
        var row = HeightAtTextSize(least: 44)
        row.raise(to: 180, at: .accessibility5)
        #expect(row.height(at: .large) == 44, "not measured at this size yet")
        row.raise(to: 48, at: .large)
        #expect(row.height(at: .large) == 48, "it starts anew, not at the tallest of the other size")
        #expect(row.height(at: .accessibility5) == 44, "and the other size's is gone")
    }
}
