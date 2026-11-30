import Testing

@testable import NopeCore

/// When the privacy cover is drawn (issue #136; `docs/design/release-1.1.md`, section 10): over
/// every screen that can show a photo while the scene is not active, never over Settings.
struct PrivacyCoverTests {
    /// The screens that can show a photo, the live picture or a photo's details.
    static let photoScreens: [PrivacyCoverRule.Screen] = [.camera, .viewer, .photoDetails, .comparison, .share, .lightMeter]

    @Test("Every screen but Settings can show photo content")
    func screensWithPhotoContent() {
        #expect(PrivacyCoverRule.Screen.allCases.filter(PrivacyCoverRule.showsPhotoContent) == Self.photoScreens)
        #expect(!PrivacyCoverRule.showsPhotoContent(.settings))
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

    @Test("Settings is never covered")
    func settingsNeverCovered() {
        for phase in [PrivacyCoverRule.ScenePhase.active, .inactive, .background] {
            #expect(!PrivacyCoverRule.showsCover(on: .settings, phase: phase))
        }
    }
}
