import Foundation
import NopeCore
import Testing

@testable import NopeUI

/// The how-to-use guide's pages, words and rows (issue #117; `docs/design/finish-1.0.md`,
/// section 2).
@MainActor
struct GuideTests {
    static let wide = Lens(id: "wide", kind: .wide, bayerRAWFormat: "bgg4", magnification: 1)
    static let ultraWide = Lens(id: "ultra", kind: .ultraWide, bayerRAWFormat: "bgg4", magnification: 0.5)
    static let front = Lens(id: "front", kind: .front, bayerRAWFormat: nil)
    static let wideNoRAW = Lens(id: "wide-no-raw", kind: .wide, bayerRAWFormat: nil)

    @Test func eightPagesOneIdeaEachInTheOwnersOrder() {
        // Hide the Controls follows Lenses, so the two pages about the picture's gestures are
        // together (issue #174; release-1.1.md, 30.3).
        #expect(
            GuidePage.allCases == [.takePhoto, .unprocessed, .privacy, .lenses, .hideControls, .autoAndManual, .driveModes, .quickMenu])
        #expect(GuidePage.allCases.map(\.number) == Array(1...8))
        #expect(GuidePage.hideControls.number == 5)
        let titles = GuidePage.allCases.map { String(localized: $0.title) }
        #expect(titles == [
            "Take a photo", "Photos as the camera took them", "Private by design", "Lenses", "Hide the Controls",
            "Auto and manual", "One photo or a series", "Q and Settings",
        ])
    }

    /// Release 1.1.0 has both the swipe in the empty area (#166) and the hidden status bar
    /// (#175), so the page's text is string 174 whole, not string 213 or 214
    /// (release-1.1.md, 30.3 and 39.2).
    @Test func theHideControlsPageIsTheWholeStringForWhatWasBuilt() {
        let text = String(localized: GuidePage.hideControls.text(lenses: GuideLenses([])))
        #expect(
            text
                == "Swipe down on the picture, or on the empty space below it, to hide everything except the shutter. Swipe up to bring the controls back. While the controls are hidden, the status bar is hidden too. Hide Controls in the Quick Menu and the Show Controls button do the same. Warnings about the photo always show. With VoiceOver or Switch Control, use the Hide Controls and Show Controls buttons.")
        #expect(GuidePage.hideControls.link?.destination == .startInCleanView)
        #expect(GuidePage.hideControls.link.map { String(localized: $0.title) } == "Start in Clean View")
        #expect(GuideText.hideControlsTitle.table == nil)
        #expect(GuideText.hideControlsText.table == nil)
    }

    @Test func theLastPageReadsPageEightOfEight() {
        let last = GuidePage.allCases.last
        #expect(last == .quickMenu)
        #expect(last.map { GuideText.announcement(for: $0) } == "Page 8 of 8: Q and Settings")
        #expect(GuideText.announcement(for: .hideControls) == "Page 5 of 8: Hide the Controls")
    }

    @Test func theTwoKeyIdeasAreOneSentenceAndOneLinkEach() {
        let lenses = GuideLenses([Self.wide])
        #expect(
            String(localized: GuidePage.unprocessed.text(lenses: lenses))
                == "Photivra Nope Camera saves each photo with as little processing as the camera allows, so it can look flatter or noisier at first.")
        #expect(
            String(localized: GuidePage.privacy.text(lenses: lenses))
                == "Photivra Nope Camera never connects to the internet, and you choose which details each photo keeps.")
        #expect(GuidePage.unprocessed.link?.destination == .honesty)
        #expect(GuidePage.unprocessed.link.map { String(localized: $0.title) } == "About processing")
        #expect(GuidePage.privacy.link?.destination == .details)
        #expect(GuidePage.privacy.link.map { String(localized: $0.title) } == "Details in Each Photo")
        let withoutLinks = GuidePage.allCases.filter { $0.link == nil }
        // The drive modes page links to Settings › Shooting Modes, with that page's title (issue #172).
        #expect(GuidePage.driveModes.link?.destination == .shootingModes)
        #expect(GuidePage.driveModes.link.map { String(localized: $0.title) } == "Shooting Modes")
        #expect(GuidePage.allCases.filter { $0.link != nil } == [.unprocessed, .privacy, .hideControls, .driveModes, .quickMenu])
        #expect(withoutLinks == [.takePhoto, .lenses, .autoAndManual])
        // The last page's link, More in Help, opens Settings › Help, only where Help is offered
        // (docs/design/manual-1.1.md, 20.2, R27).
        #expect(GuidePage.quickMenu.link?.destination == .help)
        #expect(GuidePage.quickMenu.link.map { String(localized: $0.title) } == "More in Help")
        #expect(GuidePage.quickMenu.link(offersHelp: true)?.destination == .help)
        #expect(GuidePage.quickMenu.link(offersHelp: false) == nil)
        #expect(GuidePage.privacy.link(offersHelp: false)?.destination == .details)
        #expect(GuidePage.takePhoto.link(offersHelp: true) == nil)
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
                == "Tap Auto to set the exposure and focus yourself. Tap Manual to go back to full auto.")
        #expect(
            String(localized: GuidePage.driveModes.text(lenses: lenses))
                == "Single, Timer, Burst and the other modes choose what a press does: one photo, a timer or a series.")
        // String 211: the Q and Settings page names the Appearance tile of release 1.1.0.
        #expect(
            String(localized: GuidePage.quickMenu.text(lenses: lenses))
                == "Tap Q to open the Quick Menu. Its last tile, Appearance, changes the app's colors. Everything else is in Settings.")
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
        #expect(GuidePage.takePhoto.previous == nil)
        #expect(GuidePage.takePhoto.next == .unprocessed)
        #expect(GuidePage.quickMenu.next == nil)
        #expect(GuidePage.quickMenu.previous == .driveModes)
        #expect(GuidePage.lenses.next == .hideControls)
        #expect(GuidePage.hideControls.previous == .lenses)
        #expect(GuidePage.hideControls.next == .autoAndManual)
    }

    @Test func thePageNumberIsShownAndSpoken() {
        #expect(String(localized: GuideText.pageNumber(2, of: 8)) == "2 of 8")
        #expect(String(localized: GuideText.page) == "Page")
        #expect(GuideText.announcement(for: .unprocessed) == "Page 2 of 8: Photos as the camera took them")
    }

    @Test func theCardAndButtonsReadAsDesigned() {
        #expect(String(localized: GuideText.cardTitle) == "How to use nope.")
        #expect(String(localized: GuideText.title) == "How to Use nope.")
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
        #expect(String(localized: SettingsText.title(of: .howToUse)) == "How to Use nope.")
        #expect(SettingsSearch.place(of: .howToUse) == String(localized: SettingsText.more))
    }

    @Test func theAboutRowHasTheSameTitleAndIsntASecondResult() {
        #expect(SettingsID.aboutHowToUse.rawValue == "settings.about.howToUse")
        #expect(SettingsID.aboutHowToUse.page == .about)
        #expect(SettingsID.aboutHowToUse.group == .more)
        #expect(String(localized: SettingsText.title(of: .aboutHowToUse)) == "How to Use nope.")
        #expect(!SettingsSearch.searchable.contains(.aboutHowToUse))
        #expect(SettingsSearch.settings(matching: "How to Use", availability: .init()) == [.howToUse])
    }

    @Test(arguments: ["How to Use nope.", "how", "help", "guide", "instructions", "tutorial", "start"])
    func searchFindsTheRow(_ word: String) {
        #expect(SettingsSearch.settings(matching: word, availability: .init()).contains(.howToUse), "\(word)")
    }

    @Test func theRowIsOfferedEverywhere() {
        #expect(SettingsSearch.Availability().offers(.howToUse))
        let lockScreen = SettingsSearch.Availability(hasPresets: false, offersKeepScreenOn: false, offersAssistantAccessPage: false)
        #expect(SettingsSearch.settings(matching: "guide", availability: lockScreen).contains(.howToUse))
    }
}
