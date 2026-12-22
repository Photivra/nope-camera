import Foundation
import Testing

@testable import NopeUI

/// Requests to open Help or Quick Start (issue #195): each adds one to its own count, so the
/// camera screen opens the screen each time, and the two don't mix. A request for the Light Meter
/// (issue #390) waits until it is taken, once.
@MainActor
struct ScreenRequestTests {
    @Test func aNewRequestHasAskedForNothing() {
        let request = ScreenRequest()
        #expect(request.helpCount == 0)
        #expect(request.quickStartCount == 0)
        #expect(!request.wantsLightMeter)
        #expect(!request.takeLightMeterRequest(hasReadings: true))
    }

    /// The Light Meter's request waits for the ready camera and opens the page once.
    @Test func aLightMeterRequestWaitsAndIsTakenOnce() {
        let request = ScreenRequest()
        request.requestLightMeter()
        request.requestLightMeter()
        #expect(request.wantsLightMeter)
        #expect(request.helpCount == 0)
        #expect(request.quickStartCount == 0)
        #expect(request.takeLightMeterRequest(hasReadings: true))
        #expect(!request.wantsLightMeter)
        #expect(!request.takeLightMeterRequest(hasReadings: true), "one request opens the page once")
    }

    /// On a camera without exposure readings the request ends without opening the page, so it
    /// can't open later.
    @Test func aLightMeterRequestEndsOnACameraWithoutReadings() {
        let request = ScreenRequest()
        request.requestLightMeter()
        #expect(!request.takeLightMeterRequest(hasReadings: false))
        #expect(!request.wantsLightMeter)
    }

    /// A .cube file another app opened waits for Picture Styles, which takes it once (issue #362).
    @Test func anOpenedCubeFileWaitsAndIsTakenOnce() {
        let request = ScreenRequest()
        #expect(request.takePictureStyleFiles().isEmpty)
        let warm = URL(filePath: "/Inbox/Warm.cube")
        let cool = URL(filePath: "/Inbox/Cool.CUBE")
        #expect(request.requestPictureStyleImport(warm))
        #expect(request.requestPictureStyleImport(cool))
        #expect(request.pictureStylesCount == 2)
        #expect(request.helpCount == 0)
        #expect(request.takePictureStyleFiles() == [warm, cool])
        #expect(request.takePictureStyleFiles().isEmpty, "each file is imported once")
        #expect(request.pictureStylesCount == 2)
    }

    /// Only a local .cube file is taken: no web address, scheme or other document.
    @Test func anythingButALocalCubeFileIsIgnored() throws {
        let request = ScreenRequest()
        #expect(!request.requestPictureStyleImport(try #require(URL(string: "https://example.com/Warm.cube"))))
        #expect(!request.requestPictureStyleImport(try #require(URL(string: "nope://open"))))
        #expect(!request.requestPictureStyleImport(URL(filePath: "/Inbox/Styles.zip")))
        #expect(!request.requestPictureStyleImport(URL(filePath: "/Inbox/Warm.cube.txt")))
        #expect(request.pictureStylesCount == 0)
        #expect(request.takePictureStyleFiles().isEmpty)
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
