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

    /// The screens act on the system's scene phase in the app, and count the Lock Screen camera
    /// as active whatever it reports: there it stays background on screen (issue #136).
    @Test func theSceneActivityFollowsItsSource() {
        var values = EnvironmentValues()
        for (phase, expected) in [(ScenePhase.active, PrivacyCoverRule.ScenePhase.active), (.inactive, .inactive), (.background, .background)] {
            values.scenePhase = phase
            values.sceneActivitySource = .system
            #expect(values.sceneActivity == expected)
            values.sceneActivitySource = .shownWhileRunning
            #expect(values.sceneActivity == .active)
        }
    }

    /// The Lock Screen camera's running camera is never covered, though its reported scene phase
    /// is background (issue #136).
    @Test func theLockScreenCamerasRunningCameraIsNotCovered() {
        var values = EnvironmentValues()
        values.scenePhase = .background
        values.sceneActivitySource = .shownWhileRunning
        let ready = CameraState.ready(DeviceCapabilities(lenses: []))
        #expect(!PrivacyCoverRule.showsCover(on: PrivacyCoverRule.screen(for: ready), phase: values.sceneActivity))
        values.sceneActivitySource = .system
        #expect(PrivacyCoverRule.showsCover(on: PrivacyCoverRule.screen(for: ready), phase: values.sceneActivity))
    }
}
