import CoreGraphics
import Testing

@testable import NopeCapture

/// When the preview's rotation is set (``PreviewRotationRule``).
@Suite struct PreviewRotationRuleTests {
    private final class Layer {}

    @Test func theCoordinatorGoesOnForTheSameCameraAndLayer() {
        let (one, two) = (Layer(), Layer())
        let rule = PreviewRotationRule(deviceID: "wide", layer: ObjectIdentifier(one))
        #expect(rule.keepsCoordinator(for: "wide", layer: ObjectIdentifier(one), hasDevice: true))
        #expect(!rule.keepsCoordinator(for: "wide", layer: ObjectIdentifier(one), hasDevice: false))
        #expect(!rule.keepsCoordinator(for: "front", layer: ObjectIdentifier(one), hasDevice: true))
        #expect(!rule.keepsCoordinator(for: "wide", layer: ObjectIdentifier(two), hasDevice: true))
        #expect(!rule.keepsCoordinator(for: "wide", layer: nil, hasDevice: true))
    }

    @Test func aCoordinatorIsMadeForTheFirstCamera() {
        #expect(!PreviewRotationRule().keepsCoordinator(for: "wide", layer: nil, hasDevice: true))
    }

    @Test func theAngleIsSetOnlyWhereItDiffersAndIsSupported() {
        #expect(!PreviewRotationRule.sets(90, over: 90, isSupported: true))
        // A new connection, and the phone turned during a change.
        #expect(PreviewRotationRule.sets(90, over: 0, isSupported: true))
        #expect(PreviewRotationRule.sets(180, over: 90, isSupported: true))
        #expect(!PreviewRotationRule.sets(45, over: 0, isSupported: false))
    }

    @Test func aNewConnectionGetsTheAngleKnownForItsCamera() {
        let known = PreviewRotationRule.KnownAngle(deviceID: "wide", angle: 90)
        #expect(PreviewRotationRule.angle(for: "wide", known: known) == 90)
        // The front camera of an iPad is on another edge.
        #expect(PreviewRotationRule.angle(for: "front", known: known) == nil)
        #expect(PreviewRotationRule.angle(for: "wide", known: nil) == nil)
    }
}
