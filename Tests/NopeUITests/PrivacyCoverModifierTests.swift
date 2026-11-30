import NopeCore
import SwiftUI
import Testing

@testable import NopeUI

/// The privacy cover's reading of SwiftUI's scene phase, and its camera rule against the camera's
/// appearance (issue #136).
struct PrivacyCoverModifierTests {
    @Test func eachScenePhaseMapsToTheRulesPhase() {
        #expect(PrivacyCoverModifier.phase(of: .active) == .active)
        #expect(PrivacyCoverModifier.phase(of: .inactive) == .inactive)
        #expect(PrivacyCoverModifier.phase(of: .background) == .background)
    }

    /// The camera screen is covered in exactly the states drawn in the camera's appearance.
    @Test(arguments: [
        CameraState.starting, .needsPermission, .permissionDenied, .unavailable, .ready(DeviceCapabilities(lenses: [])),
    ])
    func theCameraIsCoveredExactlyInTheCamerasAppearance(state: CameraState) {
        let covered = PrivacyCoverRule.showsCover(on: PrivacyCoverRule.screen(for: state), phase: .inactive)
        #expect(covered == (ScreenAppearance.of(state) == .camera))
    }
}
