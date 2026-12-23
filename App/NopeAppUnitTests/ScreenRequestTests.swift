import Foundation
import NopeCore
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

    /// The Video control's request waits for the ready camera and is followed once (issue #22).
    @Test func aVideoRequestWaitsAndIsTakenOnce() {
        let request = ScreenRequest()
        #expect(request.takeVideoRequest(isAvailable: true, offer: .photoAndVideo) == .none)
        for (isAvailable, offer, expected) in [
            (true, CameraModeOffer.photoAndVideo, ScreenRequest.VideoRequest.open), (true, .videoOnly, .open),
            (true, .photoOnly, .isPhotoOnly), (false, .photoAndVideo, .none),
        ] {
            request.requestVideo()
            #expect(request.wantsVideo && !request.wantsLightMeter)
            #expect(request.takeVideoRequest(isAvailable: isAvailable, offer: offer) == expected)
            #expect(!request.wantsVideo)
            #expect(request.takeVideoRequest(isAvailable: isAvailable, offer: offer) == .none)
        }
    }

    /// A .cube file another app opened waits for Picture Styles, which takes it once (issue #362).
    @Test func anOpenedCubeFileWaitsAndIsTakenOnce() {
        let request = ScreenRequest(inbox: URL(filePath: "/Inbox"))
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
        let request = ScreenRequest(inbox: URL(filePath: "/Inbox"))
        // Only a file in the inbox: not elsewhere, not reached through "..", not the folder itself.
        #expect(!request.requestPictureStyleImport(URL(filePath: "/Other/Warm.cube")))
        #expect(!request.requestPictureStyleImport(URL(filePath: "/Inbox/../Other/Warm.cube")))
        #expect(!request.requestPictureStyleImport(URL(filePath: "/InboxOther/Warm.cube")))
        #expect(ScreenRequest().inbox == PictureStyleFileReader.inbox)
        // The same folder named through /private is the same folder.
        #expect(ScreenRequest(inbox: URL(filePath: "/var/Inbox")).requestPictureStyleImport(URL(filePath: "/private/var/Inbox/A.cube")))
        #expect(ScreenRequest(inbox: URL(filePath: "/private/var/Inbox")).requestPictureStyleImport(URL(filePath: "/var/Inbox/A.cube")))
        #expect(!request.requestPictureStyleImport(try #require(URL(string: "https://example.com/Warm.cube"))))
        #expect(!request.requestPictureStyleImport(try #require(URL(string: "nope://open"))))
        #expect(!request.requestPictureStyleImport(URL(filePath: "/Inbox/Styles.zip")))
        #expect(!request.requestPictureStyleImport(URL(filePath: "/Inbox/Warm.cube.txt")))
        #expect(request.pictureStylesCount == 0)
        #expect(request.takePictureStyleFiles().isEmpty)
    }

    /// Opened files' copies are deleted when the app leaves the foreground, but not while a file
    /// waits to be imported or an import is reading them.
    @Test func openedFilesAreDiscardedOnlyWhenNothingWaitsOrIsRead() throws {
        let request = ScreenRequest(inbox: URL(filePath: "/Inbox"))
        let inbox = FileManager.default.temporaryDirectory.appending(path: "ScreenRequestInbox-" + UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: inbox) }
        func makeInbox() throws {
            try FileManager.default.createDirectory(at: inbox, withIntermediateDirectories: true)
            try Data("x".utf8).write(to: inbox.appending(path: "Refused.zip"))
        }
        try makeInbox()
        #expect(ScreenRequest(inbox: inbox).requestPictureStyleImport(inbox.appending(path: "Warm.cube")))
        request.requestPictureStyleImport(URL(filePath: "/Inbox/Warm.cube"))
        request.discardOpenedFiles(whileImporting: false, inbox: inbox)
        #expect(FileManager.default.fileExists(atPath: inbox.path))
        _ = request.takePictureStyleFiles()
        request.discardOpenedFiles(whileImporting: true, inbox: inbox)
        #expect(FileManager.default.fileExists(atPath: inbox.path))
        request.discardOpenedFiles(whileImporting: false, inbox: inbox)
        #expect(!FileManager.default.fileExists(atPath: inbox.path))
        // The app's own inbox: nothing there to delete in the tests.
        request.discardOpenedFiles(whileImporting: true)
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
