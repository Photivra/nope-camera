import Foundation
import NopeCore
import SwiftUI
import Testing
import UIKit

@testable import NopeUI

/// Quick Start's pages, words and rows (issue #117; `docs/design/finish-1.0.md`, section 2;
/// issue #237, `docs/design/release-1.1-final.md`, section 15).
@MainActor
struct GuideTests {
    static let wide = Lens(id: "wide", kind: .wide, bayerRAWFormat: "bgg4", magnification: 1)
    static let ultraWide = Lens(id: "ultra", kind: .ultraWide, bayerRAWFormat: "bgg4", magnification: 0.5)
    static let front = Lens(id: "front", kind: .front, bayerRAWFormat: nil)
    static let wideNoRAW = Lens(id: "wide-no-raw", kind: .wide, bayerRAWFormat: nil)

    /// The pages where picture styles are offered, and where they aren't (the Lock Screen camera).
    static let allPages = GuidePage.pages(offersPictureStyles: true)
    static let pagesWithoutStyles = GuidePage.pages(offersPictureStyles: false)

    /// The picture of "Record a video": the video button's symbol stays clear of the shutter, also
    /// at the largest text size.
    @Test(arguments: [DynamicTypeSize.large, .xxxLarge, .accessibility5])
    func theVideoButtonIsClearOfTheShutter(textSize: DynamicTypeSize) throws {
        let figure = GuideFigure(page: .recordVideo, lenses: GuideLenses([Self.wide]))
            .dynamicTypeSize(textSize)
            .frame(width: 360)
        let image = try #require(ImageRenderer(content: figure).cgImage)
        let width = image.width, height = image.height
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        try bytes.withUnsafeMutableBytes { buffer in
            let context = try #require(CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        }
        /// Whether a column of the picture has anything on its black panel.
        let isDrawn = (0..<width).map { x in
            (0..<height).contains { y in
                let offset = (y * width + x) * 4
                return max(bytes[offset], bytes[offset + 1], bytes[offset + 2]) > 24
            }
        }
        let first = try #require(isDrawn.firstIndex(of: true)), last = try #require(isDrawn.lastIndex(of: true))
        var gap = 0, widest = 0
        for x in first...last {
            gap = isDrawn[x] ? 0 : gap + 1
            widest = max(widest, gap)
        }
        #expect(CGFloat(widest) >= NopeSpace.l - 2, "\(textSize): only \(widest) points between them")
    }

    @Test func ninePagesOneIdeaEachInTheOwnersOrder() {
        // Hide the Controls follows Lenses, so the two pages about the picture's gestures are
        // together (issue #174; release-1.1.md, 30.3); Q and Settings, with the link to Help, is
        // last.
        #expect(
            Self.allPages == [
                .takePhoto, .unprocessed, .privacy, .lenses, .hideControls, .autoAndManual, .driveModes, .pictureStyles, .quickMenu,
            ])
        #expect(Self.allPages == GuidePage.allCases.filter { $0 != .recordVideo && $0 != .recordVideoOnly })
        #expect(Self.allPages.map(\.id) == Self.allPages)
        #expect(Self.allPages.map { $0.number(in: Self.allPages) } == Array(1...9))
        let titles = Self.allPages.map { String(localized: $0.title) }
        #expect(titles == [
            "Take a photo", "Photos as the camera took them", "Private by design", "Lenses", "Hide the Controls",
            "Auto and manual", "One photo or a series", "LUTs", "Q and Settings",
        ])
    }

    /// Where picture styles aren't offered their page is left out, and the guide has eight pages,
    /// numbered without a gap.
    @Test func pictureStylesIsShownOnlyWhereStylesAreOffered() {
        let pages = Self.pagesWithoutStyles
        #expect(pages == Self.allPages.filter { $0 != .pictureStyles })
        #expect(pages.map { $0.number(in: pages) } == Array(1...8))
        #expect(GuidePage.pictureStyles.number(in: pages) == 1)
        #expect(GuidePage.driveModes.next(in: pages) == .quickMenu)
        #expect(GuidePage.quickMenu.previous(in: pages) == .driveModes)
        #expect(GuideText.announcement(for: .quickMenu, in: pages) == "Page 8 of 8: Q and Settings")
    }

    /// Where the camera offers Video, its page follows the drive modes and links to Settings ›
    /// Video (issue #22; docs/design/release-1.3-ux.md, section 11).
    @Test func recordAVideoIsShownOnlyWhereVideoIsOffered() {
        let pages = GuidePage.pages(offersPictureStyles: true, video: .besidePhoto)
        #expect(pages == GuidePage.allCases.filter { $0 != .recordVideoOnly })
        #expect(GuidePage.recordVideo.previous(in: pages) == .driveModes)
        #expect(GuidePage.recordVideo.next(in: pages) == .pictureStyles)
        #expect(GuidePage.pages(offersPictureStyles: false, video: .besidePhoto).count == 9)
        #expect(GuideText.announcement(for: .recordVideo, in: pages) == "Page 8 of 10: Record a video")
        #expect(
            String(localized: GuidePage.recordVideo.text(lenses: GuideLenses([])))
                == "Tap Switch to Video, then press the shutter to record, and again to stop. The format at the top says what is recorded; tap it to change it. ProRes files are large; choose HEVC · Processed for small ones.")
        let link = GuidePage.recordVideo.link(offersHelp: false)
        #expect(link?.destination == .video)
        #expect(link.map { String(localized: $0.title) } == "Video")
    }

    /// With Camera Modes set to Video Only the camera takes no photo by itself: Record a Video is
    /// the first page, without the button that camera doesn't have, and Take a Photo is left out
    /// (the maintainer's decision of 2026-12-28).
    @Test func recordAVideoComesFirstWhereTheCameraIsInVideoOnly() {
        let pages = GuidePage.pages(offersPictureStyles: true, video: .only)
        #expect(
            pages == [
                .recordVideoOnly, .unprocessed, .privacy, .lenses, .hideControls, .autoAndManual, .driveModes, .pictureStyles, .quickMenu,
            ])
        #expect(GuidePage.recordVideoOnly.previous(in: pages) == nil)
        #expect(GuidePage.recordVideoOnly.next(in: pages) == .unprocessed)
        #expect(GuideText.announcement(for: .recordVideoOnly, in: pages) == "Page 1 of 9: Record a video")
        #expect(
            String(localized: GuidePage.recordVideoOnly.text(lenses: GuideLenses([])))
                == "Press the shutter to record, and again to stop. The format at the top says what is recorded; tap it to change it. ProRes files are large; choose HEVC · Processed for small ones.")
        let link = GuidePage.recordVideoOnly.link(offersHelp: false)
        #expect(link?.destination == .video)
        #expect(link.map { String(localized: $0.title) } == "Video")
        // Its picture is the record button alone.
        let figure = GuideFigure(page: .recordVideoOnly, lenses: GuideLenses([Self.wide])).frame(width: 360)
        #expect(ImageRenderer(content: figure).cgImage != nil)
    }

    /// Which page about video the guide has follows the device and Camera Modes.
    @Test func thePageAboutVideoFollowsWhatTheCameraOffers() {
        #expect(GuideVideo(isAvailable: true, offer: .photoAndVideo) == .besidePhoto)
        #expect(GuideVideo(isAvailable: true, offer: .videoOnly) == .only)
        #expect(GuideVideo(isAvailable: true, offer: .photoOnly) == GuideVideo.none)
        for offer in CameraModeOffer.allCases {
            #expect(GuideVideo(isAvailable: false, offer: offer) == GuideVideo.none)
        }
        #expect(GuidePage.pages(offersPictureStyles: true, video: .none) == Self.allPages)
    }

    /// The LUTs page: its text, a processing claim in the Honesty table, and its link to
    /// the page of the same name.
    @Test func thePictureStylesPageSaysWhatIsStyledAndLinksToItsSettings() {
        let page = GuidePage.pictureStyles
        #expect(
            String(localized: page.text(lenses: GuideLenses([])))
                == "Add your own LUTs (color looks in .cube files) in Settings, then swipe left or right on the camera to change the LUT. A LUT changes the HEIF and JPEG copies, and video in the formats marked Processed. The RAW data is never changed. With LUT in RAW Files on, the RAW file holds the LUT as settings a RAW editor can apply or turn off.")
        #expect(GuideText.pictureStylesText.table == "Honesty")
        let link = page.link(offersHelp: false)
        #expect(link?.destination == .pictureStyles)
        #expect(link.map { String(localized: $0.title) } == "LUTs")
        #expect(link.map { String(localized: $0.hint) } == "Closes the guide and opens Settings.")
    }

    /// The LUTs picture's arrows point away from the picture right to left too: left on
    /// the left and right on the right. (Mirrored, they pointed at it.) Only the arrows' sides are
    /// compared: the mark between them can be drawn a pixel aside.
    @Test func thePictureStylesArrowsAreNotMirrored() throws {
        func sides(_ direction: LayoutDirection) throws -> [DrawnPixels] {
            let figure = GuideFigure(page: .pictureStyles, lenses: GuideLenses([]))
                .frame(width: 360)
                .environment(\.layoutDirection, direction)
            let image = try #require(ImageRenderer(content: figure).uiImage?.cgImage)
            let side = CGSize(width: image.width / 3, height: image.height)
            return try [0, image.width - image.width / 3].map { x in
                let crop = try #require(image.cropping(to: CGRect(origin: CGPoint(x: x, y: 0), size: side)))
                return try DrawnPixels(of: crop)
            }
        }
        let leftToRight = try sides(.leftToRight)
        #expect(leftToRight[0] != leftToRight[1])
        #expect(try sides(.rightToLeft) == leftToRight)
    }

    /// The last page ends with a link to Help's home, only where Help is offered and can be read.
    @Test func theLastPageEndsWithALinkToHelp() {
        #expect(Self.allPages.last == .quickMenu)
        #expect(Self.pagesWithoutStyles.last == .quickMenu)
        let link = GuidePage.quickMenu.link(offersHelp: true)
        #expect(link?.destination == .help)
        #expect(link.map { String(localized: $0.title) } == "Open Help")
        #expect(link.map { String(localized: $0.hint) } == "Closes the guide and opens Help.")
        #expect(GuidePage.quickMenu.link(offersHelp: false) == nil)
        #expect(GuideText.openHelp.table == nil)
        #expect(GuideText.announcement(for: .quickMenu, in: Self.allPages) == "Page 9 of 9: Q and Settings")
        #expect(GuideText.announcement(for: .hideControls, in: Self.allPages) == "Page 5 of 9: Hide the Controls")
    }

    /// The page says how to hide and show the controls, and no more; Help has the rest.
    @Test func theHideControlsPageSaysHowToHideAndShowThem() {
        let text = String(localized: GuidePage.hideControls.text(lenses: GuideLenses([])))
        #expect(
            text
                == "Swipe down to hide the controls. Swipe up or tap the Controls button to show them again.")
        #expect(GuidePage.hideControls.link(offersHelp: true)?.destination == .startInCleanView)
        #expect(GuidePage.hideControls.link(offersHelp: true).map { String(localized: $0.title) } == "Start in Clean View")
        #expect(GuideText.hideControlsTitle.table == nil)
        #expect(GuideText.hideControlsText.table == nil)
    }

    @Test func theTwoKeyIdeasAreOneSentenceAndOneLinkEach() {
        let lenses = GuideLenses([Self.wide])
        #expect(
            String(localized: GuidePage.unprocessed.text(lenses: lenses))
                == "Photivra Nope Camera saves each photo with as little processing as the camera allows, so it can look flatter or noisier at first.")
        #expect(
            String(localized: GuidePage.privacy.text(lenses: lenses))
                == "Photivra Nope Camera never connects to the internet, and you choose which details each photo and video keeps.")
        #expect(GuidePage.unprocessed.link(offersHelp: true)?.destination == .honesty)
        #expect(GuidePage.unprocessed.link(offersHelp: true).map { String(localized: $0.title) } == "About processing")
        #expect(GuidePage.privacy.link(offersHelp: true)?.destination == .details)
        #expect(GuidePage.privacy.link(offersHelp: true).map { String(localized: $0.title) } == "Details in Each File")
        // The drive modes page links to Settings › Shooting Modes, with that page's title (issue #172).
        #expect(GuidePage.driveModes.link(offersHelp: true)?.destination == .shootingModes)
        #expect(GuidePage.driveModes.link(offersHelp: true).map { String(localized: $0.title) } == "Shooting Modes")
        #expect(
            GuidePage.allCases.filter { $0.link(offersHelp: true) == nil } == [.takePhoto, .lenses, .autoAndManual])
    }

    @Test func theKeyIdeasAreHonestyStrings() {
        #expect(GuideText.unprocessedTitle.table == "Honesty")
        #expect(GuideText.unprocessedText.table == "Honesty")
        #expect(GuideText.privacyTitle.table == "Honesty")
        #expect(GuideText.privacyText.table == "Honesty")
        #expect(GuideText.processed.table == "Honesty")
    }

    @Test func theOtherPagesReadAsBuilt() {
        let lenses = GuideLenses([])
        #expect(String(localized: GuidePage.takePhoto.text(lenses: lenses)) == "Press the shutter or a volume button. Photos are saved to the Photos app.")
        #expect(
            String(localized: GuidePage.autoAndManual.text(lenses: lenses))
                == "Tap Auto (A) to set the exposure and focus yourself. Tap Manual (M) to go back to full auto.")
        #expect(
            String(localized: GuidePage.driveModes.text(lenses: lenses))
                == "Single, Timer, Burst and the other modes choose what a press does: one photo, a timer or a series.")
        // String 211: the Q and Settings page names the Appearance tile of release 1.1.0.
        #expect(
            String(localized: GuidePage.quickMenu.text(lenses: lenses))
                == "Tap Q to open the Quick Menu. Its last tile, Appearance, changes the app's colors and turns the camera's metal body on or off. Everything else is in Settings.")
    }

    @Test func theLensPageNamesOnlyWhatTheDeviceHas() {
        let twoAndFront = GuideLenses([Self.ultraWide, Self.wide, Self.front])
        #expect(twoAndFront.offersLensChoice && twoAndFront.hasFrontCamera)
        #expect(
            String(localized: GuidePage.lenses.text(lenses: twoAndFront))
                == "Tap a lens to switch to it. Switch Camera turns to the front camera and back.")
        #expect(String(localized: GuidePage.lenses.text(lenses: GuideLenses([Self.ultraWide, Self.wide]))) == "Tap a lens to switch to it.")
        #expect(
            String(localized: GuidePage.lenses.text(lenses: GuideLenses([Self.wide, Self.front])))
                == "Switch Camera turns to the front camera and back.")
        #expect(String(localized: GuidePage.lenses.text(lenses: GuideLenses([Self.wide]))) == "Photivra Nope Camera uses this device's one camera.")
    }

    /// With two front cameras the page says how to choose between them, with and without a choice
    /// of rear lens.
    @Test func theLensPageSaysHowToChooseBetweenTwoFrontCameras() {
        let fronts = [
            Lens(id: "front-ultra-wide", kind: .front, bayerRAWFormat: nil, magnification: 0.5),
            Lens(id: "front-wide", kind: .front, bayerRAWFormat: nil, magnification: 1),
        ]
        let twoRear = GuideLenses([Self.ultraWide, Self.wide] + fronts)
        #expect(twoRear.offersFrontChoice)
        #expect(
            String(localized: GuidePage.lenses.text(lenses: twoRear))
                == "Tap a lens to switch to it. Switch Camera turns to the front cameras and back; on the front, the lens buttons choose between them.")
        #expect(
            String(localized: GuidePage.lenses.text(lenses: GuideLenses([Self.wide] + fronts)))
                == "Switch Camera turns to the front cameras and back. On the front, tap a lens to choose between them.")
    }

    @Test func unknownLensesDescribeTheCommonDevice() {
        let unknown = GuideLenses([])
        #expect(unknown.rear.isEmpty)
        #expect(unknown.offersLensChoice)
        #expect(unknown.hasFrontCamera)
        #expect(unknown.supportsBayerRAW)
    }

    @Test func thePictureOfTheFormatFollowsRAW() {
        #expect(GuideLenses([Self.wide]).supportsBayerRAW)
        #expect(!GuideLenses([Self.wideNoRAW, Self.front]).supportsBayerRAW)
        #expect(String(localized: GuideText.processed) == "Processed")
    }

    @Test func pagesStepForwardAndBack() {
        let pages = Self.allPages
        #expect(GuidePage.takePhoto.previous(in: pages) == nil)
        #expect(GuidePage.quickMenu.next(in: pages) == nil)
        for (page, next) in zip(pages, pages.dropFirst()) {
            #expect(page.next(in: pages) == next)
            #expect(next.previous(in: pages) == page)
        }
    }

    @Test func thePageNumberIsShownAndSpoken() {
        #expect(String(localized: GuideText.pageNumber(2, of: 9)) == "2 of 9")
        #expect(String(localized: GuideText.page) == "Page")
        #expect(GuideText.announcement(for: .unprocessed, in: Self.allPages) == "Page 2 of 9: Photos as the camera took them")
    }

    /// The guide is "Quick Start" everywhere (string 500, issue #237): its title, the card and the
    /// rows; the name no longer holds "nope.".
    @Test func theCardAndButtonsReadAsDesigned() {
        #expect(String(localized: GuideText.cardTitle) == "Quick Start")
        #expect(String(localized: GuideText.title) == "Quick Start")
        #expect(GuideText.cardTitle.key == GuideText.title.key)
        #expect(String(localized: GuideText.open) == "Open")
        #expect(String(localized: GuideText.dismiss) == "Dismiss")
        #expect(String(localized: GuideText.next) == "Next")
        #expect(String(localized: GuideText.back) == "Back")
        #expect(String(localized: GuideText.done) == "Done")
        #expect(String(localized: GuideText.close) == "Close")
    }

    @Test func theRowIsFirstInMoreWithAStableIdentifier() {
        #expect(SettingsID.howToUse.rawValue == "settings.howToUse")
        #expect(SettingsID.howToUse.group == .more)
        #expect(SettingsID.howToUse.page == nil)
        #expect(SettingsID.howToUse.opensPage == nil)
        #expect(SettingsID.howToUse.navigationPath.isEmpty)
        #expect(SettingsID.howToUse.scrollTarget == .howToUse)
        #expect(SettingsID.more.scrollTarget == .howToUse)
        #expect(String(localized: SettingsText.title(of: .howToUse)) == "Quick Start")
        #expect(SettingsSearch.place(of: .howToUse) == String(localized: SettingsText.more))
    }

    /// About has no Quick Start row (issue #228): no identifier names one, and search for
    /// "Quick Start" lands on the row in Settings › More alone.
    @Test func aboutHasNoRowAndSearchLandsOnMore() {
        #expect(!SettingsID.allCases.contains { $0.rawValue == "settings.about.howToUse" })
        #expect(SettingsSearch.settings(matching: "Quick Start", availability: .init()) == [.howToUse])
        #expect(SettingsID.howToUse.navigationPath.isEmpty)
        #expect(SettingsID.howToUse.group == .more)
    }

    /// The name and the keywords find the row, the guide's 1.0 name "how to use" among them
    /// (issue #237).
    @Test(arguments: ["Quick Start", "quick", "how to use", "How to Use", "tour", "how", "help", "guide", "instructions", "tutorial", "start"])
    func searchFindsTheRow(_ word: String) {
        #expect(SettingsSearch.settings(matching: word, availability: .init()).contains(.howToUse), "\(word)")
    }

    @Test func theRowIsOfferedEverywhere() {
        #expect(SettingsSearch.Availability().offers(.howToUse))
        let lockScreen = SettingsSearch.Availability(hasPresets: false, offersKeepScreenOn: false, offersAssistantAccessPage: false)
        #expect(SettingsSearch.settings(matching: "guide", availability: lockScreen).contains(.howToUse))
    }
}
