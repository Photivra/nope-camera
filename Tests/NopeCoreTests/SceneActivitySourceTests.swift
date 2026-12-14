import NopeCore
import Testing

/// Where the screens learn whether their scene is active (issue #136): the app follows the
/// system's scene phase; the Lock Screen camera counts as active while it runs.
struct SceneActivitySourceTests {
    @Test(arguments: [PrivacyCoverRule.ScenePhase.active, .inactive, .background])
    func theSystemSourceFollowsTheReportedPhase(phase: PrivacyCoverRule.ScenePhase) {
        #expect(SceneActivitySource.system.phase(reported: phase) == phase)
    }

    @Test(arguments: [PrivacyCoverRule.ScenePhase.active, .inactive, .background])
    func aHostShownWhileRunningIsActive(phase: PrivacyCoverRule.ScenePhase) {
        #expect(SceneActivitySource.shownWhileRunning.phase(reported: phase) == .active)
    }
}
