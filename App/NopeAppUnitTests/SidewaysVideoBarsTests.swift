import Foundation
import NopeCore
import Testing

@testable import NopeUI

/// Where "REC", the format line and the sound meter go on an iPhone held sideways (decisions V32 and
/// V41).
struct SidewaysVideoBarsTests {
    /// The picture area of a 393-point iPhone.
    private let area = CGSize(width: 393, height: 524)
    private let wide = PhotoDimensions(width: 3840, height: 2160)
    private let openGate = PhotoDimensions(width: 4032, height: 3024)

    @Test func aWideVideoLeavesABarOnEachLongSide() {
        #expect(abs(SidewaysVideoBars.depth(of: wide, in: area) - 49.125) < 0.01)
        #expect(SidewaysVideoBars.holdStatus(for: wide, in: area))
        // The smallest iPhone's.
        #expect(SidewaysVideoBars.holdStatus(for: wide, in: CGSize(width: 375, height: 500)))
    }

    @Test func openGateLeavesNone() {
        #expect(SidewaysVideoBars.depth(of: openGate, in: area) < 0.01)
        #expect(!SidewaysVideoBars.holdStatus(for: openGate, in: area))
    }

    @Test func nothingFitsOutsideVideoOrInAnAreaWithoutASize() {
        #expect(!SidewaysVideoBars.holdStatus(for: nil, in: area))
        #expect(SidewaysVideoBars.depth(of: wide, in: .zero) == 0)
        #expect(SidewaysVideoBars.depth(of: wide, in: CGSize(width: 10, height: 0)) == 0)
        #expect(!SidewaysVideoBars.holdStatus(for: wide, in: CGSize(width: 200, height: 267)), "too thin a bar")
    }
}
