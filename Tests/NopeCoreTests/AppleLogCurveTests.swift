import Foundation
import Testing

@testable import NopeCore

/// Apple's log curve (issue #22; docs/design/release-1.3.md, section 4a).
struct AppleLogCurveTests {
    /// An 18% gray card and the light of the signal 1, as OpenColorIO 2.6.0 converts them.
    @Test func theCurveIsOpenColorIOs() {
        #expect(abs(AppleLogCurve.light(forSignal: 0.4882724) - 0.18) < 1e-6)
        #expect(abs(AppleLogCurve.signal(forLight: 0.18) - 0.4882724) < 1e-6)
        #expect(abs(AppleLogCurve.light(forSignal: 1) - 12) < 1e-4)
    }

    @Test func eachWayUndoesTheOther() {
        // Both parts of the curve, and the join between them.
        for step in 0...100 {
            let signal = Double(step) / 100
            #expect(abs(AppleLogCurve.signal(forLight: AppleLogCurve.light(forSignal: signal)) - signal) < 1e-6)
        }
        #expect(abs(AppleLogCurve.signal(forLight: 0.01) - AppleLogCurve.signal(forLight: 0.01.nextDown)) < 1e-6)
    }

    @Test func lightBelowTheCurveIsItsLowestSignal() {
        #expect(AppleLogCurve.signal(forLight: AppleLogCurve.lowestLight) == 0)
        #expect(AppleLogCurve.signal(forLight: -1) == 0)
        #expect(AppleLogCurve.light(forSignal: 0) == AppleLogCurve.lowestLight)
    }
}
