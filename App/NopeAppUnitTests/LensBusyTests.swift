import Foundation
import NopeCore
import Testing

@testable import NopeUI

/// How the lens controls show that the lens can't be changed (issue #96;
/// docs/design/lens-while-busy.md, sections 2 and 4), and that they keep their look while they
/// can't be used (issue #303).
struct LensBusyTests {
    /// Every reason the lens can't be changed.
    static let blockers: [LensChangeBlocker] = [.takingPhoto, .runningSeries, .comparing, .recording]

    @Test func noBlockerDrawsTheControlsDimmed() {
        #expect(!LensBusyState.free.isDrawnDimmed)
        for blocker in Self.blockers {
            #expect(!LensBusyState(blocker: blocker).isDrawnDimmed)
        }
    }

    @Test func theControlsAreDisabledWhateverTheReason() {
        #expect(!LensBusyState.free.isDisabled)
        for blocker in Self.blockers {
            #expect(LensBusyState(blocker: blocker).isDisabled)
        }
    }

    @Test func aDisabledControlIsDrawnWithTheEnabledLook() {
        // What the lens controls pass to their buttons' styles (`drawsDisabledDimmed`).
        for blocker in Self.blockers {
            let busy = LensBusyState(blocker: blocker)
            #expect(NopeDrawnEnabled.isDrawnEnabled(isEnabled: !busy.isDisabled, drawsDisabledDimmed: busy.isDrawnDimmed))
        }
    }

    @Test func onlyASeriesGivesTheBusyHint() {
        #expect(LensBusyState(blocker: .runningSeries).hint != nil)
        #expect(LensBusyState(blocker: .takingPhoto).hint == nil)
        #expect(LensBusyState(blocker: .comparing).hint == nil)
        #expect(LensBusyState.free.hint == nil)
    }
}
