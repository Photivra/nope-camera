import Foundation
import Testing

@_spi(NopeInternals) @testable import NopeCore

/// The up level: the two-axis level when the device points straight up, at a ceiling or the sky
/// (issue #152; docs/design/release-1.1.md, section 15). The 1.0.0 level tests (`LevelTests`,
/// `LevelTapRuleTests`) are unchanged and still hold.
struct LevelUpTests {
    /// An edge of the screen.
    enum Edge {
        case top, bottom, right, left
    }

    /// Gravity for a device pointing up, `degrees` away from straight up, with the given edge
    /// tipped toward the person below.
    ///
    /// Pointing straight up, the screen faces down and gravity reads (0, 0, 1). Tipping an edge
    /// toward the person lowers it, which tips gravity toward that edge.
    static func pointingUp(_ degrees: Double, tipping edge: Edge = .top) -> GravityVector {
        let radians = degrees * .pi / 180
        let along = sin(radians), out = cos(radians)
        switch edge {
        case .top: return GravityVector(x: 0, y: along, z: out)
        case .bottom: return GravityVector(x: 0, y: -along, z: out)
        case .right: return GravityVector(x: along, y: 0, z: out)
        case .left: return GravityVector(x: -along, y: 0, z: out)
        }
    }

    /// The pitch and roll of a state, if it is the up level.
    static func upAngles(_ state: LevelState) -> (pitch: Double, roll: Double, isLevel: Bool)? {
        guard case .pointingUp(let pitch, let roll, let isLevel) = state else { return nil }
        return (pitch, roll, isLevel)
    }

    @Test func pointingStraightUpShowsTheUpLevel() {
        var tracker = LevelTracker()
        #expect(tracker.update(GravityVector(x: 0, y: 0, z: 1)) == .pointingUp(pitchDegrees: 0, rollDegrees: 0, isLevel: true))
        #expect(tracker.state?.isLevel == true)
    }

    @Test func theUpLevelStartsWithin25DegreesAndEndsBeyond35() {
        // Not shown yet: it starts within 25 degrees of straight up, not at 26.
        var fresh = LevelTracker()
        guard case .horizon = fresh.update(Self.pointingUp(26)) else {
            Issue.record("expected the horizon level at 26 degrees from straight up")
            return
        }
        guard case .horizon = fresh.update(Self.pointingUp(30)) else {
            Issue.record("expected the horizon level at 30 degrees, coming from the horizon level")
            return
        }
        #expect(Self.upAngles(fresh.update(Self.pointingUp(24))) != nil, "starts at 24 degrees")

        // Once shown, it stays until beyond 35 degrees (hysteresis).
        #expect(Self.upAngles(fresh.update(Self.pointingUp(30))) != nil, "stays at 30 degrees")
        #expect(Self.upAngles(fresh.update(Self.pointingUp(34))) != nil, "stays at 34 degrees")
        guard case .horizon = fresh.update(Self.pointingUp(36)) else {
            Issue.record("expected the horizon level beyond 35 degrees")
            return
        }
        // Gone again, it needs 25 degrees to start once more.
        guard case .horizon = fresh.update(Self.pointingUp(30)) else {
            Issue.record("expected the horizon level at 30 degrees after leaving")
            return
        }
        #expect(Self.upAngles(fresh.update(Self.pointingUp(20, tipping: .left))) != nil)
    }

    @Test func eachEdgeTippedTowardThePersonIsPositive() throws {
        // The circle moves toward the edge tipped toward the person below, as the tilt looks on
        // the screen: the top edge tipped toward them is a positive pitch (the circle moves up),
        // the right edge a positive roll (the circle moves right).
        var tracker = LevelTracker()
        let top = try #require(Self.upAngles(tracker.update(Self.pointingUp(10, tipping: .top))))
        #expect(abs(top.pitch - 10) < 0.001 && abs(top.roll) < 0.001 && !top.isLevel)
        let bottom = try #require(Self.upAngles(tracker.update(Self.pointingUp(10, tipping: .bottom))))
        #expect(abs(bottom.pitch + 10) < 0.001 && abs(bottom.roll) < 0.001)
        let right = try #require(Self.upAngles(tracker.update(Self.pointingUp(10, tipping: .right))))
        #expect(abs(right.roll - 10) < 0.001 && abs(right.pitch) < 0.001)
        let left = try #require(Self.upAngles(tracker.update(Self.pointingUp(10, tipping: .left))))
        #expect(abs(left.roll + 10) < 0.001 && abs(left.pitch) < 0.001)
    }

    @Test func theSignsAreTheTopDownLevelsMirrored() throws {
        // The same physical move, the top edge raised by 10 degrees, reads +10 pointing down
        // (raised is toward the person above the screen) and −10 pointing up (raised is away
        // from the person below the screen).
        let raised = 10 * Double.pi / 180
        var down = LevelTracker()
        guard case .flat(let downPitch, _, _) = down.update(GravityVector(x: 0, y: -sin(raised), z: -cos(raised))) else {
            Issue.record("expected the top-down level")
            return
        }
        var up = LevelTracker()
        let upPitch = try #require(Self.upAngles(up.update(GravityVector(x: 0, y: -sin(raised), z: cos(raised))))).pitch
        #expect(abs(downPitch - 10) < 0.001)
        #expect(abs(upPitch + 10) < 0.001)
    }

    @Test func levelWithinOneDegreeReleasedBeyondOneAndAHalf() throws {
        var tracker = LevelTracker()
        #expect(try #require(Self.upAngles(tracker.update(Self.pointingUp(1.2)))).isLevel == false, "1.2: not yet level")
        #expect(try #require(Self.upAngles(tracker.update(Self.pointingUp(0.999)))).isLevel, "within 1.0: level")
        #expect(try #require(Self.upAngles(tracker.update(Self.pointingUp(1.4, tipping: .right)))).isLevel, "1.4: still level")
        #expect(try #require(Self.upAngles(tracker.update(Self.pointingUp(1.499, tipping: .left)))).isLevel, "within 1.5: still level")
        #expect(try #require(Self.upAngles(tracker.update(Self.pointingUp(1.51)))).isLevel == false, "beyond 1.5: released")
        #expect(try #require(Self.upAngles(tracker.update(Self.pointingUp(1.2)))).isLevel == false, "1.2 after release: not level")
        // Both axes count: the larger decides.
        let both = tracker.update(GravityVector(x: sin(0.5 * .pi / 180), y: sin(2 * .pi / 180), z: 0.999))
        #expect(try #require(Self.upAngles(both)).isLevel == false)
    }

    @Test func theEdgesAreExactToATenthOfADegree() {
        var tracker = LevelTracker()
        let outside = tracker.update(Self.pointingUp(25.1))
        #expect(Self.upAngles(outside) == nil, "25.1 degrees from straight up: not started")
        let inside = tracker.update(Self.pointingUp(24.9))
        #expect(Self.upAngles(inside) != nil, "24.9 degrees: started")
        let held = tracker.update(Self.pointingUp(34.9, tipping: .right))
        #expect(Self.upAngles(held) != nil, "34.9 degrees: still shown")
        let gone = tracker.update(Self.pointingUp(35.1, tipping: .right))
        #expect(Self.upAngles(gone) == nil, "35.1 degrees: ended")
    }

    @Test func theTopDownHysteresisDoesNotHoldTheUpLevel() {
        // Showing the top-down level, a reading 30 degrees from straight up is the horizon
        // level: each two-axis level holds only itself.
        var tracker = LevelTracker()
        _ = tracker.update(GravityVector(x: 0, y: 0, z: -1))
        let next = tracker.update(Self.pointingUp(30))
        guard case .horizon = next else {
            Issue.record("expected the horizon level, got \(next)")
            return
        }
    }

    @Test func theTopDownLevelIsUnchangedBesideIt() {
        // Straight down is still the top-down level, and the two two-axis levels never meet:
        // leaving one passes through the horizon level.
        var tracker = LevelTracker()
        #expect(tracker.update(GravityVector(x: 0, y: 0, z: -1)) == .flat(pitchDegrees: 0, rollDegrees: 0, isLevel: true))
        guard case .horizon = tracker.update(GravityVector(x: 0, y: -1, z: 0)) else {
            Issue.record("expected the horizon level held upright")
            return
        }
        #expect(Self.upAngles(tracker.update(GravityVector(x: 0, y: 0, z: 1)))?.pitch == 0)
    }
}

/// When the up level taps: by the same rules and hold-backs as the top-down level, and moving
/// from one level to another never taps by itself (docs/design/release-1.1.md, section 15;
/// docs/design/level-haptic.md).
struct LevelUpTapTests {
    /// Applies one state at `seconds` after `LevelTapRuleTests.start`, held back or not;
    /// whether it tapped.
    static func tap(_ rule: inout LevelTapRule, _ state: LevelState, at seconds: Double, isHeldBack: Bool) -> Bool {
        rule.update(state, at: LevelTapRuleTests.at(seconds), isHeldBack: isHeldBack)
    }

    @Test func becomingLevelPointingUpTapsOnce() {
        var rule = LevelTapRule()
        var tracker = LevelTracker()
        #expect(!LevelTapRuleTests.tap(&rule, tracker.update(LevelUpTests.pointingUp(5)), at: 0))
        #expect(LevelTapRuleTests.tap(&rule, tracker.update(LevelUpTests.pointingUp(0)), at: 1))
        #expect(!LevelTapRuleTests.tap(&rule, tracker.update(LevelUpTests.pointingUp(0.3, tipping: .right)), at: 2), "held: no tap")
        // Released and level again, at least a second later: a tap; sooner: none.
        #expect(!LevelTapRuleTests.tap(&rule, tracker.update(LevelUpTests.pointingUp(3)), at: 3))
        #expect(LevelTapRuleTests.tap(&rule, tracker.update(LevelUpTests.pointingUp(0)), at: 4))
        #expect(!LevelTapRuleTests.tap(&rule, tracker.update(LevelUpTests.pointingUp(3)), at: 4.2))
        #expect(!LevelTapRuleTests.tap(&rule, tracker.update(LevelUpTests.pointingUp(0)), at: 4.5), "sooner than a second: dropped")
    }

    @Test func theFirstReadingPointingUpNeverTaps() {
        var rule = LevelTapRule()
        var tracker = LevelTracker()
        #expect(!LevelTapRuleTests.tap(&rule, tracker.update(LevelUpTests.pointingUp(0)), at: 0))
    }

    @Test func aHeldBackEntryPointingUpIsDropped() {
        var rule = LevelTapRule()
        var tracker = LevelTracker()
        #expect(!Self.tap(&rule, tracker.update(LevelUpTests.pointingUp(5)), at: 0, isHeldBack: true))
        #expect(!Self.tap(&rule, tracker.update(LevelUpTests.pointingUp(0)), at: 1, isHeldBack: true), "held back: no tap")
        #expect(!Self.tap(&rule, tracker.update(LevelUpTests.pointingUp(0.2)), at: 2, isHeldBack: false), "still level after: no tap")
        #expect(!Self.tap(&rule, tracker.update(LevelUpTests.pointingUp(4)), at: 3, isHeldBack: false))
        #expect(Self.tap(&rule, tracker.update(LevelUpTests.pointingUp(0)), at: 4, isHeldBack: false))
    }

    @Test func turningFromUprightToStraightUpTapsOnlyAtStraightUp() {
        // The lens turned up from upright in 1 degree steps (half a degree off the whole
        // degrees, so no reading falls on the 25 degree edge), 0.05 second apart: the horizon
        // level stays level until the up level starts within 25 degrees of straight up, not
        // level; then one tap once within 1 degree of straight up. The move from one level to
        // the other gives none.
        var rule = LevelTapRule()
        var tracker = LevelTracker()
        var tapped: [Double] = []
        var firstUp: Double?
        for step in 0...90 {
            let degrees = min(Double(step) + 0.5, 90)
            let radians = degrees * .pi / 180
            let state = tracker.update(GravityVector(x: 0, y: -cos(radians), z: sin(radians)))
            if case .pointingUp = state, firstUp == nil { firstUp = degrees }
            if case .horizon = state { #expect(state.isLevel, "upright and turned up only: the horizon is level") }
            if LevelTapRuleTests.tap(&rule, state, at: Double(step) * 0.05) { tapped.append(degrees) }
        }
        #expect(tapped == [89.5])
        #expect(firstUp == 65.5, "the up level starts within 25 degrees of straight up")
    }

    @Test func movingBetweenTheThreeLevelsTapsOnlyOnANewEntry() {
        var rule = LevelTapRule()
        let horizonLevel = LevelState.horizon(rotationDegrees: 0, tiltDegrees: 0, isLevel: true)
        let horizonTilted = LevelState.horizon(rotationDegrees: 4, tiltDegrees: 4, isLevel: false)
        let downLevel = LevelState.flat(pitchDegrees: 0, rollDegrees: 0, isLevel: true)
        let upLevel = LevelState.pointingUp(pitchDegrees: 0, rollDegrees: 0, isLevel: true)
        let upTilted = LevelState.pointingUp(pitchDegrees: 25, rollDegrees: 0, isLevel: false)
        #expect(!LevelTapRuleTests.tap(&rule, upTilted, at: 0))
        #expect(LevelTapRuleTests.tap(&rule, upLevel, at: 1))
        // Level throughout, from one level to another: no tap.
        #expect(!LevelTapRuleTests.tap(&rule, horizonLevel, at: 3), "up to horizon, level throughout")
        #expect(!LevelTapRuleTests.tap(&rule, downLevel, at: 5), "horizon to down, level throughout")
        #expect(!LevelTapRuleTests.tap(&rule, upLevel, at: 7), "down to up, level throughout")
        // Not level in one, level in the other: one tap, as for the top-down level.
        #expect(!LevelTapRuleTests.tap(&rule, horizonTilted, at: 8))
        #expect(LevelTapRuleTests.tap(&rule, upLevel, at: 9))
        #expect(!LevelTapRuleTests.tap(&rule, upTilted, at: 10))
        #expect(LevelTapRuleTests.tap(&rule, horizonLevel, at: 11))
    }
}
