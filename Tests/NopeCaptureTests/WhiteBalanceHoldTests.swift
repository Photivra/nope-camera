import NopeCore
import Testing

@testable import NopeCapture

/// White balance that is measured once and held while ProRes RAW is recorded (issue #22).
struct WhiteBalanceHoldTests {
    static let daylight = WhiteBalancePreset.daylight.whiteBalance

    @Test func otherFormatsFollowTheScene() {
        var hold = WhiteBalanceHold()
        #expect(hold.step(for: .automatic) == .follow && hold.step(for: .automatic) == .follow)
        #expect(hold.step(for: .fixed(Self.daylight)) == .set(Self.daylight))
        #expect(!hold.ends() && !hold.isNeeded)
    }

    /// Every other control sends the white balance again: that measures nothing anew.
    @Test func theSceneIsMeasuredOnce() {
        var hold = WhiteBalanceHold()
        hold.cameraChanged(isNeeded: true)
        #expect(hold.step(for: .automatic) == .measure(1) && hold.isMeasuring)
        #expect(hold.step(for: .automatic) == .keep)
        #expect(hold.ends(1) && !hold.isMeasuring)
        let ended = hold.ends(1)
        #expect(!ended, "once")
        #expect(hold.step(for: .automatic) == .keep)
    }

    @Test func choosingAutoAgainMeasuresAgain() {
        var hold = WhiteBalanceHold()
        hold.cameraChanged(isNeeded: true)
        #expect(hold.step(for: .automatic) == .measure(1))
        #expect(hold.step(for: .fixed(Self.daylight)) == .set(Self.daylight))
        var ended = hold.ends(1)
        #expect(!ended, "the person's value stays")
        #expect(hold.step(for: .automatic) == .measure(2))
        ended = hold.ends(1)
        #expect(!ended, "replaced")
        ended = hold.ends()
        #expect(ended, "a recording starts")
    }

    /// A recording that locks white balance keeps the gains in use, however often the controls are
    /// sent; a value the person sets still counts, and so does the format's own hold.
    @Test func aRecordingsLockKeepsTheGainsInUse() {
        var hold = WhiteBalanceHold()
        #expect(hold.step(for: .automatic, isLocked: true) == .lock && hold.step(for: .automatic, isLocked: true) == .lock)
        #expect(hold.step(for: .fixed(Self.daylight), isLocked: true) == .set(Self.daylight))
        #expect(hold.step(for: .automatic) == .follow, "the recording ended")
        hold.cameraChanged(isNeeded: true)
        #expect(hold.step(for: .automatic, isLocked: true) == .measure(1) && hold.step(for: .automatic, isLocked: true) == .keep)
    }

    @Test func anotherCameraStartsOver() {
        var hold = WhiteBalanceHold()
        hold.cameraChanged(isNeeded: true)
        _ = hold.step(for: .automatic)
        hold.cameraChanged(isNeeded: true)
        #expect(!hold.ends(1) && hold.step(for: .automatic) == .measure(2))
        hold.cameraChanged(isNeeded: false)
        #expect(!hold.ends(2) && hold.step(for: .automatic) == .follow)
    }
}
