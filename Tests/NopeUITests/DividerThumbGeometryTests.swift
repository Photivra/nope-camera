import SwiftUI
import Testing

@testable import NopeUI

/// The comparison divider slider's thumb place and the drag of the bands around it (issue #234;
/// docs/design/release-1.1-final.md, 27).
struct DividerThumbGeometryTests {
    /// The slider's width on the iPhone 18 Pro Simulator, in points (measured 2026-12-09).
    static let sliderWidth: CGFloat = 370

    @Test func theTravelIsTheWidthLessTheThumb() {
        #expect(DividerThumbGeometry.thumbTravel(sliderWidth: Self.sliderWidth) == 333)
    }

    @Test func theTravelIsNeverUnderOnePoint() {
        #expect(DividerThumbGeometry.thumbTravel(sliderWidth: 0) == 1)
        #expect(DividerThumbGeometry.thumbTravel(sliderWidth: DividerThumbGeometry.thumbWidth) == 1)
    }

    @Test func theThumbCenterFollowsTheSplit() {
        // Measured: 16 to 53 points at Phone, 183 to 220 at Split, in a slider from 16 to 386.
        #expect(DividerThumbGeometry.thumbCenter(split: 0, sliderWidth: Self.sliderWidth) == 18.5)
        #expect(DividerThumbGeometry.thumbCenter(split: 0.5, sliderWidth: Self.sliderWidth) == 185)
        #expect(DividerThumbGeometry.thumbCenter(split: 1, sliderWidth: Self.sliderWidth) == 351.5)
    }

    @Test func aDragMovesTheSplitByItsShareOfTheTravel() {
        let split = DividerThumbGeometry.split(from: 0.5, movement: 33.3, sliderWidth: Self.sliderWidth, isMirrored: false)
        #expect(abs(split - 0.6) < 1e-9)
        let back = DividerThumbGeometry.split(from: 0.5, movement: -33.3, sliderWidth: Self.sliderWidth, isMirrored: false)
        #expect(abs(back - 0.4) < 1e-9)
    }

    @Test func noMovementChangesNothing() {
        #expect(DividerThumbGeometry.split(from: 0.3, movement: 0, sliderWidth: Self.sliderWidth, isMirrored: false) == 0.3)
        #expect(DividerThumbGeometry.split(from: 0.3, movement: 0, sliderWidth: Self.sliderWidth, isMirrored: true) == 0.3)
    }

    @Test func aMirroredSliderGrowsToTheLeft() {
        let split = DividerThumbGeometry.split(from: 0, movement: -33.3, sliderWidth: Self.sliderWidth, isMirrored: true)
        #expect(abs(split - 0.1) < 1e-9)
    }
}
