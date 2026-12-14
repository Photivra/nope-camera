import Testing

@testable import NopeCore

/// When the privacy cover is drawn (issue #136; `docs/design/release-1.1.md`, section 10): over
/// every screen that can show a photo while the scene is not active, never over Settings.
struct PrivacyCoverTests {
    /// The screens that can show a photo, the live picture or a photo's details.
    static let photoScreens: [PrivacyCoverRule.Screen] = [.camera, .viewer, .photoDetails, .comparison, .share, .lightMeter]

    @Test("Every screen but Settings and the camera access pages can show photo content")
    func screensWithPhotoContent() {
        #expect(PrivacyCoverRule.Screen.allCases.filter(PrivacyCoverRule.showsPhotoContent) == Self.photoScreens)
        #expect(!PrivacyCoverRule.showsPhotoContent(.settings))
        #expect(!PrivacyCoverRule.showsPhotoContent(.cameraAccess))
    }

    @Test("The camera screen is the camera while it starts or is ready")
    func cameraStatesThatAreTheCamera() {
        #expect(PrivacyCoverRule.screen(for: .starting) == .camera)
        #expect(PrivacyCoverRule.screen(for: .ready(DeviceCapabilities(lenses: []))) == .camera)
        #expect(PrivacyCoverRule.showsCover(on: PrivacyCoverRule.screen(for: .starting), phase: .inactive))
    }

    @Test(
        "First run, camera access declined and no camera are never covered",
        arguments: [CameraState.needsPermission, .permissionDenied, .unavailable])
    func cameraAccessPagesNotCovered(state: CameraState) {
        #expect(PrivacyCoverRule.screen(for: state) == .cameraAccess)
        for phase in [PrivacyCoverRule.ScenePhase.active, .inactive, .background] {
            #expect(!PrivacyCoverRule.showsCover(on: PrivacyCoverRule.screen(for: state), phase: phase))
        }
    }

    @Test("A photo screen is covered while the scene is inactive or in the background", arguments: photoScreens)
    func coveredWhileNotActive(screen: PrivacyCoverRule.Screen) {
        #expect(PrivacyCoverRule.showsCover(on: screen, phase: .inactive))
        #expect(PrivacyCoverRule.showsCover(on: screen, phase: .background))
    }

    @Test("No screen is covered while the scene is active", arguments: PrivacyCoverRule.Screen.allCases)
    func notCoveredWhileActive(screen: PrivacyCoverRule.Screen) {
        #expect(!PrivacyCoverRule.showsCover(on: screen, phase: .active))
    }

    @Test("Settings and the camera access pages are never covered")
    func settingsNeverCovered() {
        for phase in [PrivacyCoverRule.ScenePhase.active, .inactive, .background] {
            #expect(!PrivacyCoverRule.showsCover(on: .settings, phase: phase))
            #expect(!PrivacyCoverRule.showsCover(on: .cameraAccess, phase: phase))
        }
    }
}
