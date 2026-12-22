import Testing

@testable import NopeUI

/// Requests to open Help or Quick Start (issue #195): each adds one to its own count, so the
/// camera screen opens the screen each time, and the two don't mix.
@MainActor
struct ScreenRequestTests {
    @Test func aNewRequestHasAskedForNothing() {
        let request = ScreenRequest()
        #expect(request.helpCount == 0)
        #expect(request.quickStartCount == 0)
    }

    @Test func eachRequestCountsOnItsOwn() {
        let request = ScreenRequest()
        request.requestHelp()
        request.requestHelp()
        request.requestQuickStart()
        #expect(request.helpCount == 2)
        #expect(request.quickStartCount == 1)
    }

    /// Opening Quick Start shows the Settings list at its row, ends a search, and asks Settings
    /// once to open the guide.
    @Test func openQuickStartShowsTheRowAndAsksForTheGuideOnce() {
        let navigation = SettingsNavigation()
        navigation.searchText = "lens"
        navigation.openQuickStart()
        #expect(navigation.opensGuide)
        #expect(navigation.searchText.isEmpty)
        #expect(navigation.path.isEmpty)
        #expect(navigation.scrollTarget == SettingsID.howToUse.scrollTarget)
        navigation.guideOpened()
        #expect(!navigation.opensGuide)
    }
}
