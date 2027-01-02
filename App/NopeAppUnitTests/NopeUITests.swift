import Foundation
import SwiftUI
import NopeCore
import Testing

@testable import NopeUI

struct LocalizationTests {
    /// The languages the app ships in: English only.
    static let launchLocales = ["en"]

    @Test func bundleShipsEveryLaunchLocale() {
        let available = Set(Bundle.module.localizations.map { $0.lowercased() })
        for locale in Self.launchLocales {
            #expect(available.contains(locale.lowercased()), "missing \(locale)")
        }
    }

    @Test(arguments: launchLocales.filter { $0 != "en" })
    func stringsAreTranslated(locale: String) throws {
        let path = try #require(Bundle.module.path(forResource: locale, ofType: "lproj"))
        let bundle = try #require(Bundle(path: path))
        // Keys the 1.0.0 interface uses: the shutter's name and the format status's name.
        let value = bundle.localizedString(forKey: "Take Photo", value: "MISSING", table: nil)
        #expect(value != "MISSING")
        #expect(value != "Take Photo")
        let honesty = bundle.localizedString(forKey: "Photo Format", value: "MISSING", table: "Honesty")
        #expect(honesty != "MISSING")
        #expect(honesty != "Photo Format")
    }
}

@MainActor
struct CameraScreenTests {
    @Test func screenCanBeCreatedForAModel() {
        let model = CameraModel(driveOptions: DriveConfig.options, timingOptions: TimingConfig.options, backend: SimulatedCaptureBackend(permission: .notDetermined, capturePreference: .bayerRAWWhereAvailable))
        let store = MemoryDefaults(name: "CameraScreenTests")
        _ = CameraScreen(model: model, settings: NopeSettings(defaults: store))
        #expect(model.state == .starting)
    }
}

@MainActor
struct AboutScreenTests {
    /// The repository root, found from this file's path.
    static let repositoryRoot = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent()

    @Test(arguments: [("GPL-3.0", "LICENSE"), ("NOTICE", "NOTICE")])
    func bundledLegalTextsMatchTheRepository(resource: String, repositoryFile: String) throws {
        let original = try String(contentsOf: Self.repositoryRoot.appending(path: repositoryFile), encoding: .utf8)
        #expect(LegalTextView.text(named: resource) == original)
    }

    /// Notices and Trademarks shows the notice, then the third-party license texts: every Swift
    /// package pinned in Package.resolved has its entry, and the C2PA library's texts (c2pa-swift-offline's,
    /// checked against its build there and by scripts/third_party_notices.py here) list its crates
    /// and the Rust standard library.
    @Test func noticesCarryTheThirdPartyLicenseTexts() throws {
        #expect(LegalTextView.noticeResources == ["NOTICE", "THIRD-PARTY-NOTICES", "ACES-TABLES-NOTICES", "C2PA-LIBRARY-LICENSES"])
        let tableNotices = LegalTextView.text(named: "ACES-TABLES-NOTICES")
        #expect(tableNotices.contains("Copyright Contributors to the OpenColorIO Project."))
        #expect(tableNotices.contains("Copyright (c) 2026 Shackelford Creative, LLC"))
        #expect(tableNotices.contains("TERMS AND CONDITIONS FOR USE, REPRODUCTION, AND DISTRIBUTION"))
        let swiftNotices = LegalTextView.text(named: "THIRD-PARTY-NOTICES")
        let c2paLicenses = LegalTextView.text(named: "C2PA-LIBRARY-LICENSES")
        #expect(swiftNotices.contains("BoringSSL"))
        let resolved = try Data(contentsOf: Self.repositoryRoot.appending(path: "Package.resolved"))
        let pins = try #require(
            (try JSONSerialization.jsonObject(with: resolved) as? [String: Any])?["pins"] as? [[String: Any]])
        #expect(!pins.isEmpty)
        for pin in pins {
            let identity = try #require(pin["identity"] as? String)
            let version = try #require((pin["state"] as? [String: Any])?["version"] as? String)
            #expect(swiftNotices.contains("\n\(identity) \(version) "), "\(identity) \(version)")
        }
        #expect(c2paLicenses.hasPrefix("Licenses of the C2PA library\n"))
        #expect(c2paLicenses.contains("\nPhotivra Nope Camera signs photos with the C2PA library: c2pa-rs "))
        #expect(c2paLicenses.contains("\nc2pa-c-ffi "))
        #expect(c2paLicenses.contains("\nRust 1."))
        let shown = LegalTextView(resources: LegalTextView.noticeResources, title: Text(verbatim: "Notices")).paragraphs
        #expect(shown.first == LegalTextView.paragraphs(of: LegalTextView.text(named: "NOTICE")).first)
        #expect(shown.count > LegalTextView.paragraphs(of: c2paLicenses).count)
        // The Rust standard library's crates stay a list of lines on screen, one crate each.
        let stdList = try #require(LegalTextView.paragraphs(of: c2paLicenses).first { $0.hasPrefix("addr2line: ") })
        let stdRows = stdList.components(separatedBy: "\n")
        #expect(stdRows.count > 1)
        #expect(stdRows.contains("cfg-if: MIT OR Apache-2.0 (toolchain's notice)"))
        for row in stdRows {
            #expect(row.count < LegalTextView.wrappedLineLength && row.contains(": "), "\(row)")
        }
    }

    @Test func sourceLinkIsHTTPS() {
        #expect(AboutScreen.sourceURL.scheme == "https")
        #expect(AboutScreen.sourceURL.absoluteString == "https://github.com/Photivra/nope-camera")
    }

    @Test func privacyPolicyLinkIsHTTPS() {
        #expect(AboutScreen.privacyPolicyURL.scheme == "https")
        #expect(AboutScreen.privacyPolicyURL.absoluteString == "https://nope.photivra.com/privacy/")
    }

    /// The Rate or Review address (`docs/store/STORE-PAGE-PLAN.md`, 12.3): `https`, host
    /// `apps.apple.com`, path `/app/id` and the digits, query `action=write-review`.
    @Test func rateAddressIsTheWriteReviewPage() throws {
        let url = try #require(AboutScreen.rateURL(appStoreID: "1234567890"))
        #expect(url.scheme == "https")
        #expect(url.host() == "apps.apple.com")
        #expect(url.path() == "/app/id1234567890")
        #expect(url.query() == "action=write-review")
        #expect(AboutScreen.rateAddress(appStoreID: "1234567890") == "https://apps.apple.com/app/id1234567890?action=write-review")
    }

    /// No id, an empty one or one that isn't all ASCII digits gives no address, so the row and
    /// its search entry are hidden.
    @Test(arguments: [nil, "", "12a4", "id123", "１２３", " 123", "123/../x"])
    func noRateAddressWithoutAValidID(_ appStoreID: String?) {
        #expect(AboutScreen.rateAddress(appStoreID: appStoreID) == nil)
        #expect(AboutScreen.rateURL(appStoreID: appStoreID) == nil)
    }

    /// Until the App Store record exists the repository has no id, and the row is hidden; the
    /// release check (`scripts/check-app-store-id.sh`) fails until it is set. When the id is set,
    /// this test checks it gives the address.
    @Test func theAppsOwnIDGivesAnAddressOrNone() {
        if let appStoreID = AboutScreen.appStoreID {
            #expect(AboutScreen.rateAddress == "https://apps.apple.com/app/id\(appStoreID)?action=write-review")
            #expect(AboutScreen.rateURL != nil)
        } else {
            #expect(AboutScreen.rateAddress == nil)
            #expect(AboutScreen.rateURL == nil)
        }
    }

    @Test func noticeCarriesTheDNGNotice() {
        #expect(LegalTextView.text(named: "NOTICE").contains(AboutScreen.dngNotice))
    }

    @Test func missingTextIsEmpty() {
        #expect(LegalTextView.text(named: "missing").isEmpty)
    }

    @Test func paragraphsSplitAtBlankLines() {
        #expect(LegalTextView.paragraphs(of: "  One\n line \n\n\n        Two\n\n") == ["One\nline", "Two"])
        let wrapped = String(repeating: "word ", count: 13)
        #expect(LegalTextView.paragraphs(of: "  \(wrapped)\n  end") == ["\(wrapped.trimmingCharacters(in: .whitespaces)) end"])
    }

    @Test func versionTextNamesTheBuildNumber() {
        #expect(AboutScreen.versionText(BuildInfo(info: ["CFBundleShortVersionString": "1.1.0", "CFBundleVersion": "7"])) == "1.1.0 (build 7)")
        #expect(AboutScreen.versionText(BuildInfo(info: ["CFBundleShortVersionString": "1.1.0"])) == "1.1.0")
        #expect(AboutScreen.versionText(BuildInfo(info: ["CFBundleVersion": "7"])) == "7")
        #expect(AboutScreen.versionText(BuildInfo(info: [:])).isEmpty)
    }

    @Test func commitWithChangesNamesTheShortHash() {
        #expect(String(localized: AboutScreen.commitWithChanges("1a2b3c4")) == "1a2b3c4, with uncommitted changes")
        #expect(String(localized: AboutScreen.commitTitle) == "Built from Commit")
        #expect(String(localized: AboutScreen.commitNotRecorded) == "Not recorded")
    }

    /// The copyright line is built from the bundled notice's own line (issue #209; design,
    /// section 43), with the years up to the year passed in, the clock's on screen. A bundled line
    /// the app can't read fails here, so it can't ship.
    @Test func copyrightLineComesFromTheBundledNotice() throws {
        let notice = try #require(AboutScreen.copyrightNotice)
        #expect(notice.firstYear == CopyrightNotice.projectFirstYear)
        #expect(AboutScreen.copyrightLine(inYear: 2026) == "© 2026 \(notice.holder)")
        #expect(AboutScreen.copyrightLine(inYear: 2029) == "© 2026\u{2013}2029 \(notice.holder)")
        #expect(AboutScreen.copyrightLine(inYear: 2024) == "© 2026 \(notice.holder)")
        #expect(AboutScreen.copyrightSpokenLabel(notice) != nil)
        #expect(AboutScreen.copyrightSpokenLabel(nil) == nil)
    }

    /// String 177 (issue #183): the same line the site and the store description show;
    /// `scripts/site_checks.py` compares the three sources.
    @Test func thePronunciationIsString177() {
        #expect(AboutScreen.pronunciation == "Photivra (foh-TIV-ruh, /foʊˈtɪvɹə/)")
    }

    @Test func copyrightIsSpokenAsWords() throws {
        let one = try #require(CopyrightNotice(firstYear: 2026, lastYear: 2026, holder: "Holder"))
        let range = try #require(CopyrightNotice(firstYear: 2026, lastYear: 2027, holder: "Holder"))
        #expect(String(localized: AboutScreen.copyrightSpokenText(one)) == "Copyright 2026 Holder")
        #expect(String(localized: AboutScreen.copyrightSpokenText(range)) == "Copyright 2026 to 2027 Holder")
    }
}

@MainActor
struct SettingsTextTests {
    @Test func formatSummaryListsAvailableFormats() {
        let store = MemoryDefaults(name: "SettingsTextTests")
        store.removePersistentDomain(forName: "SettingsTextTests")
        let settings = NopeSettings(defaults: store)
        #expect(FormatsSettingsView.summary(of: settings, deviceSupportsBayerRAW: false) == "HEIF")
        #expect(FormatsSettingsView.summary(of: settings, deviceSupportsBayerRAW: true).contains("RAW (DNG)"))
        #expect(FormatsSettingsView.name(of: .jpeg) == "JPEG")
    }

    @Test func formatsNotesSayWhyARAWLooksBrighterOrThatThereIsNone() throws {
        #expect(
            try FormatsSettingsView.rawNotes(deviceSupportsBayerRAW: true).map(FactWords.english(_:)) == [
                "A RAW can look brighter than its HEIF and JPEG copies, as Photos and other apps add contrast to it. The exposure is the same.",
                "The app leaves RAW data unmodified. Copies are saved at maximum quality, with no contrast, noise reduction or sharpening added unless you choose a LUT.",
            ])
        #expect(
            try FormatsSettingsView.rawNotes(deviceSupportsBayerRAW: false).map(FactWords.english(_:)) == [
                "This device's cameras don't provide unprocessed RAW."
            ])
    }

    /// Details in Each File shows the switches about time together, and every offered detail in
    /// exactly one place.
    @Test func timeDetailsAreTogether() {
        #expect(PrivacySettingsView.dateAndTimeItems(outside: []) == [.dateAndTime, .subSecondTime, .timeZone])
        for outside: Set<MetadataItem> in [[], NopeConfiguration.app.itemsOutsideRemoveAll, [.timeZone]] {
            let time = PrivacySettingsView.dateAndTimeItems(outside: outside)
            let other = PrivacySettingsView.otherItems(outside: outside)
            #expect(Set(time).isDisjoint(with: other))
            #expect(outside.isDisjoint(with: time + other))
            #expect(Set(time + other).union(outside).union([.location]) == Set(MetadataItem.offeredInSettings))
        }
    }

    @Test(arguments: LocalizationTests.launchLocales)
    func privacyTextsAreTranslated(locale: String) {
        var resources = MetadataItem.allCases.flatMap { [PrivacySettingsView.title(of: $0), PrivacySettingsView.explanation(of: $0)] }
        resources += LockedMetadataItem.allCases.flatMap { [PrivacySettingsView.title(of: $0), PrivacySettingsView.explanation(of: $0)] }
        for var resource in resources {
            let english = String(localized: resource)
            resource.locale = Locale(identifier: locale)
            let translated = String(localized: resource)
            #expect(!translated.isEmpty)
            if locale != "en" {
                #expect(translated != english || english == "Orientation", "\(english) in \(locale)")
            }
        }
    }
}

struct CameraLayoutTests {
    @Test func tallPhoneSpaceStacksOrScrolls() {
        let phone = CGSize(width: 402, height: 778)
        #expect(CameraLayout.arrangement(for: phone, isAccessibilitySize: false, isRegularSize: false) == .stacked)
        #expect(CameraLayout.arrangement(for: phone, isAccessibilitySize: true, isRegularSize: false) == .scrolling)
    }

    @Test func aTallerStripColumnSpacesItsControlsFurtherApart() {
        // The open iPhone Duo, turned, as measured: 407 points for 7 spaces in Photo, 367 for 8 in
        // Video with Pause, beside the lenses' own fixed space.
        let photo = CameraLayout.sideStripGap(
            hasPause: false, stripHeight: 839, upperHeight: 224, upperCount: 4, lensesGap: 8, most: CameraLayout.tallStripMostGap)
        #expect(abs(photo - 407.0 / 7) < 0.001)
        let video = CameraLayout.sideStripGap(
            hasPause: true, stripHeight: 835, upperHeight: 220, upperCount: 4, lensesGap: 4, most: CameraLayout.tallStripMostGap)
        #expect(abs(video - 367.0 / 8) < 0.001)
        // Capped at 60, and at 16 without the larger cap.
        #expect(
            CameraLayout.sideStripGap(
                hasPause: false, stripHeight: 2000, upperHeight: 220, upperCount: 4, most: CameraLayout.tallStripMostGap) == 60)
        #expect(CameraLayout.sideStripGap(hasPause: true, stripHeight: 802, upperHeight: 220, upperCount: 4) == 16)
        // A cap under the least space counts as the least.
        #expect(CameraLayout.sideStripGap(hasPause: true, stripHeight: 802, upperHeight: 220, upperCount: 4, most: 0) == 4)
        #expect(CameraLayout.tallStripMostGap == 60)
    }

    @Test func aSideStripsShutterGivesWayWhereItsControlsLackHeight() {
        // Before the strip is measured.
        #expect(CameraLayout.sideStripShutter(hasPause: true, stripHeight: 0, upperHeight: 220, upperCount: 4) == 60)
        #expect(CameraLayout.sideStripShutter(hasPause: true, stripHeight: 496, upperHeight: 0, upperCount: 4) == 60)
        #expect(CameraLayout.sideStripShutter(hasPause: true, stripHeight: 496, upperHeight: 220, upperCount: 0) == 60)
        // The closed iPhone Duo in Video: 220 + 6 x 4 + 60 + 196 = 500 in 496.
        #expect(CameraLayout.sideStripShutter(hasPause: true, stripHeight: 496, upperHeight: 220, upperCount: 4) == 56)
        // With room: Photo, without Pause (220 + 24 + 60 + 148 = 452).
        #expect(CameraLayout.sideStripShutter(hasPause: false, stripHeight: 496, upperHeight: 220, upperCount: 4) == 60)
        // Never under 45.
        #expect(CameraLayout.sideStripShutter(hasPause: true, stripHeight: 400, upperHeight: 220, upperCount: 4) == 45)
        #expect(CameraLayout.sideStripSmallestShutter == 45)
    }

    /// The closed iPhone Duo's strip, 496 points, in Photo with three lenses: 264 points of controls above
    /// the shutter, 8 fixed between the lenses and Manual Controls. Each control's height and every space
    /// together fill the strip and don't pass it; they passed it by 4 points, which Manual Controls lost.
    @Test func aSideStripsControlsFitBesideTheLensesFixedSpace() {
        let strip: CGFloat = 496
        for upper in stride(from: CGFloat(200), through: 272, by: 4) {
            let gap = CameraLayout.sideStripGap(hasPause: false, stripHeight: strip, upperHeight: upper, upperCount: 4, leastLensesGap: 8)
            let shutter = CameraLayout.sideStripShutter(hasPause: false, stripHeight: strip, upperHeight: upper, upperCount: 4, lensesGap: 8)
            // Settings, lenses, 8 points, Manual Controls and Q; the shutter; the part under it; the space under that.
            let needed = upper + 8 + 3 * gap + shutter + CameraLayout.sideStripLowerHeight(hasPause: false, gap: gap) + gap
            #expect(needed <= strip + 0.001, "\(upper): \(needed)")
        }
        #expect(CameraLayout.sideStripShutter(hasPause: false, stripHeight: strip, upperHeight: 264, upperCount: 4, lensesGap: 8) == 56)
        // 236 above it: an even share is 7.5, so the lenses' 8 come off first and the other seven share 52.
        #expect(
            CameraLayout.sideStripGap(hasPause: false, stripHeight: strip, upperHeight: 236, upperCount: 4, leastLensesGap: 8) == 52.0 / 7)
        // Two lenses: the share is over 8, as before.
        #expect(CameraLayout.sideStripGap(hasPause: false, stripHeight: strip, upperHeight: 220, upperCount: 4, leastLensesGap: 8) == 9.5)
        #expect(CameraLayout.sideStripGap(hasPause: false, stripHeight: strip, upperHeight: 232, upperCount: 4, leastLensesGap: 8) == 8)
        // With Pause the fixed space is the least one.
        #expect(CameraLayout.sideStripShutter(hasPause: true, stripHeight: strip, upperHeight: 220, upperCount: 4, lensesGap: 4) == 56)
    }

    @Test func wideSpaceOrFullIPadUsesTheColumn() {
        let landscape = CGSize(width: 874, height: 402)
        #expect(CameraLayout.arrangement(for: landscape, isAccessibilitySize: false, isRegularSize: false) == .column)
        // At accessibility sizes every window scrolls: the column has no room for the enlarged
        // manual controls list, so it offered only the Manual Tools button.
        #expect(CameraLayout.arrangement(for: landscape, isAccessibilitySize: true, isRegularSize: false) == .scrolling)
        let iPadLandscape = CGSize(width: 1180, height: 820)
        #expect(CameraLayout.arrangement(for: iPadLandscape, isAccessibilitySize: false, isRegularSize: true) == .column)
        #expect(CameraLayout.arrangement(for: iPadLandscape, isAccessibilitySize: true, isRegularSize: true) == .scrolling)
        let iPadPortrait = CGSize(width: 820, height: 1160)
        #expect(CameraLayout.arrangement(for: iPadPortrait, isAccessibilitySize: false, isRegularSize: true) == .column)
        #expect(CameraLayout.arrangement(for: iPadPortrait, isAccessibilitySize: true, isRegularSize: true) == .scrolling)
        // A side strip wide enough for the shutter holds the controls: the column, beside the
        // picture, except at accessibility text sizes. 84 points is the iPhone Duo's outer display.
        let phone = CGSize(width: 402, height: 778)
        #expect(CameraLayout.sideStripWidth == 84)
        #expect(CameraLayout.hasSideStrip(trailingInset: CameraLayout.sideStripWidth))
        #expect(CameraLayout.hasSideStrip(trailingInset: 84))
        #expect(CameraLayout.hasSideStrip(trailingInset: 83.9) == false)
        #expect(CameraLayout.hasSideStrip(trailingInset: 0) == false)
        #expect(CameraLayout.arrangement(for: phone, isAccessibilitySize: false, isRegularSize: false, hasSideStrip: true) == .column)
        #expect(CameraLayout.arrangement(for: phone, isAccessibilitySize: true, isRegularSize: false, hasSideStrip: true) == .scrolling)
        // The controls start 8 points under the system's area in the strip: the closed iPhone Duo's
        // camera and clock, as iOS lists them; an area over the picture doesn't count.
        let camera = CGRect(x: 400, y: 29, width: 37, height: 37), clock = CGRect(x: 382, y: 0, width: 84, height: 170)
        #expect(CameraLayout.sideStripClockBottom(regions: [camera, clock], width: 466) == 170)
        #expect(CameraLayout.sideStripClockBottom(regions: [CGRect(x: 100, y: 0, width: 120, height: 200)], width: 466) == nil)
        #expect(CameraLayout.sideStripClockBottom(regions: [], width: 466) == nil)
        #expect(CameraLayout.sideStripShutter == 60)
        #expect(CameraLayout.sideStripLowerHeight(hasPause: false, gap: 8) == 156)
        // With Pause in the strip the part is one button taller.
        #expect(CameraLayout.sideStripLowerHeight(hasPause: true, gap: 4) == 196)
        // Before the strip or its controls are measured: 8 points, 4 with Pause.
        #expect(CameraLayout.sideStripGap(hasPause: false, stripHeight: 0, upperHeight: 220, upperCount: 4) == 8)
        #expect(CameraLayout.sideStripGap(hasPause: true, stripHeight: 496, upperHeight: 0, upperCount: 4) == 4)
        #expect(CameraLayout.sideStripGap(hasPause: true, stripHeight: 496, upperHeight: 220, upperCount: 0) == 4)
        // The closed iPhone Duo's strip is 496 points tall under the clock. Photo: 220 points of
        // controls above the shutter, 60 of shutter, 140 under it; 76 free for 8 spaces.
        #expect(CameraLayout.sideStripGap(hasPause: false, stripHeight: 496, upperHeight: 220, upperCount: 4) == 9.5)
        // Video with Pause: 32 free for 9 spaces is under the least, 4.
        #expect(CameraLayout.sideStripGap(hasPause: true, stripHeight: 496, upperHeight: 220, upperCount: 4) == 4)
        // Open like a book (536 points): 72 free for 9 spaces, 8 each.
        #expect(CameraLayout.sideStripGap(hasPause: true, stripHeight: 536, upperHeight: 220, upperCount: 4) == 8)
        // Never more than 16.
        #expect(CameraLayout.sideStripGap(hasPause: false, stripHeight: 900, upperHeight: 132, upperCount: 3) == 16)
    }

    /// The clock's height in the side strip: kept while the clock is hidden, and right at a start in clean
    /// view, whether iOS hides the status bar before its first report or after it.
    @Test func sideStripKeepsTheClocksHeight() {
        typealias Report = SideStripStatus.Report
        let closed = CGSize(width: 466, height: 678), book = CGSize(width: 951, height: 669)
        let clockOnClosed = Report(regions: [CGRect(x: 382, y: 0, width: 84, height: 170)], size: closed)
        let clockOnBook = Report(
            regions: [CGRect(x: 677, y: 21, width: 58, height: 37), CGRect(x: 867, y: 0, width: 84, height: 124)], size: book)
        let noneOnClosed = Report(regions: [], size: closed)
        let noneOnBook = Report(regions: [CGRect(x: 677, y: 21, width: 58, height: 37)], size: book)
        // An iPhone held sideways is no open iPhone Duo.
        #expect(Report(regions: [], size: CGSize(width: 678, height: 466)).isOpenBook == false)
        #expect(SideStripStatus().height == 182)

        // Started in clean view, open: the same height with the clock reported first and without it.
        for reports in [[clockOnBook, noneOnBook], [noneOnBook], [noneOnBook, clockOnBook]] {
            var status = SideStripStatus()
            for report in reports { status.update(report, showsClock: false) }
            #expect(status.height == 132)
            status.update(clockOnBook, showsClock: true)
            #expect(status.height == 132)
        }

        var status = SideStripStatus()
        status.update(noneOnClosed, showsClock: false)
        #expect(status.height == 182)
        status.update(clockOnClosed, showsClock: true)
        #expect(status.height == 178)
        // A shorter area while the clock is hidden, and none.
        let shorter = Report(regions: [CGRect(x: 382, y: 0, width: 84, height: 82)], size: closed)
        status.update(shorter, showsClock: false)
        #expect(status.height == 178)
        status.update(noneOnClosed, showsClock: false)
        #expect(status.height == 178)
        // Opened while the clock is hidden, and closed again.
        status.update(noneOnBook, showsClock: false)
        #expect(status.height == 132)
        status.update(clockOnBook, showsClock: true)
        status.update(noneOnClosed, showsClock: false)
        #expect(status.height == 182)
        // Started in Night Mode, closed: not the shorter area either.
        status = SideStripStatus()
        status.update(shorter, showsClock: false)
        #expect(status.height == 182)
    }

    @Test func bandsFitBelowThePictureOnALargePhoneButOverlayOnA47InchPhone() {
        // iPhone 16 Pro: 874 pt tall, minus the safe area (62 + 34), the top bar and the shutter row.
        let large = CGSize(width: 402, height: 874 - 96 - CameraLayout.topBarHeight - CameraLayout.shutterRowHeight)
        #expect(!CameraLayout.bandsOverlayPicture(in: large, bandsHeight: 88))
        // 4.7-inch iPhone: 667 pt tall, a 20-point status bar, no home indicator.
        let small = CGSize(width: 375, height: 667 - 20 - CameraLayout.topBarHeight - CameraLayout.shutterRowHeight)
        #expect(CameraLayout.bandsOverlayPicture(in: small, bandsHeight: 44))
    }

    @Test func rowsOverThePictureOnlyWhereTheyOverlayIt() {
        // iPhone 16 Pro Max: 440 × 860 pt inside the safe area; the rows fit below the picture.
        let large = CGSize(width: 440, height: 860 - CameraLayout.topBarHeight - CameraLayout.shutterRowHeight)
        #expect(CameraLayout.rowsOverPicture(in: large, bandsHeight: 100) == 0)
        // 4.7-inch iPhone: 375 × 647 pt; the 500-point picture and 100 points of rows share 515.
        let small = CGSize(width: 375, height: 647 - CameraLayout.topBarHeight - CameraLayout.shutterRowHeight)
        #expect(CameraLayout.rowsOverPicture(in: small, bandsHeight: 100) == 85)
        // A space shorter than the picture: the picture fills it, and the rows cover their height.
        #expect(CameraLayout.rowsOverPicture(in: CGSize(width: 375, height: 300), bandsHeight: 100) == 100)
    }

    @Test func lensRowKeepsTheDesignGapAroundItsControls() {
        // docs/design/screens/camera-auto: a 56-point row around 44-point controls.
        #expect(CameraLayout.lensRowInset == 6)
        #expect(CameraLayout.lensRowInset * 2 + NopeSize.minTarget == NopeSize.lensRow)
    }

    @Test func pictureFollowsTheWindowShape() {
        #expect(CameraLayout.pictureHeight(forWidth: 300) == 400)
        #expect(CameraLayout.pictureAspectRatio(in: CGSize(width: 300, height: 600)) == 0.75)
        #expect(CameraLayout.pictureAspectRatio(in: CGSize(width: 600, height: 300)) == CameraLayout.photoAspectRatio)
    }

    @Test func uprightRotationTurnsAQuarterTurn() {
        #expect(UprightRotation.portrait.angle == .zero)
        #expect(UprightRotation.landscapeLeft.angle == .degrees(90))
        #expect(UprightRotation.landscapeRight.angle == .degrees(-90))
        #expect(!UprightRotation.portrait.isSideways)
        #expect(UprightRotation.landscapeLeft.isSideways)
    }

    // iPhone Duo, measured on its Simulator (iOS 27.2): the space inside the safe area and the
    // size classes on each display.

    @Test func duoOuterDisplayStacksInBothOrientations() {
        // 466 × 678 pt, with the status bar in a trailing strip: 382 × 644 inside the safe area,
        // compact width and regular height. The interface stays portrait when the phone turns,
        // so the space is the same sideways.
        let outer = CGSize(width: 382, height: 644)
        let isRegular = CameraLayout.isRegularSize(horizontal: .compact, vertical: .regular)
        #expect(!isRegular)
        #expect(CameraLayout.arrangement(for: outer, isAccessibilitySize: false, isRegularSize: isRegular) == .stacked)
        #expect(CameraLayout.arrangement(for: outer, isAccessibilitySize: true, isRegularSize: isRegular) == .scrolling)
        // The whole 4:3 picture and the bands don't fit one above the other, so the bands
        // overlay the picture's bottom, as on a 4.7-inch iPhone.
        let space = CGSize(width: 382, height: 644 - CameraLayout.topBarHeight - CameraLayout.shutterRowHeight)
        #expect(CameraLayout.bandsOverlayPicture(in: space, bandsHeight: 88))
        // Icons and text turn upright on the outer display.
        #expect(UprightRotation.landscapeLeft.inWindow(isRegularSize: isRegular) == .landscapeLeft)
        #expect(UprightRotation.landscapeRight.inWindow(isRegularSize: isRegular) == .landscapeRight)
    }

    @Test func duoInnerDisplayUsesTheColumnAndRotatesForReal() {
        // 951 × 669 pt held like a book (867 × 635 inside the safe area), 669 × 951 turned
        // (669 × 835): regular in both size classes, so the window rotates as on iPad.
        let isRegular = CameraLayout.isRegularSize(horizontal: .regular, vertical: .regular)
        #expect(isRegular)
        let wide = CGSize(width: 867, height: 635)
        let tall = CGSize(width: 669, height: 835)
        #expect(CameraLayout.arrangement(for: wide, isAccessibilitySize: false, isRegularSize: isRegular) == .column)
        #expect(CameraLayout.arrangement(for: tall, isAccessibilitySize: false, isRegularSize: isRegular) == .column)
        #expect(CameraLayout.arrangement(for: wide, isAccessibilitySize: true, isRegularSize: isRegular) == .scrolling)
        #expect(CameraLayout.arrangement(for: tall, isAccessibilitySize: true, isRegularSize: isRegular) == .scrolling)
        #expect(CameraLayout.pictureAspectRatio(in: wide) == CameraLayout.photoAspectRatio)
        #expect(CameraLayout.pictureAspectRatio(in: tall) == 1 / CameraLayout.photoAspectRatio)
        // The interface already turns with the device, so nothing turns again as an upright unit.
        #expect(UprightRotation.landscapeLeft.inWindow(isRegularSize: isRegular) == .portrait)
        #expect(UprightRotation.landscapeRight.inWindow(isRegularSize: isRegular) == .portrait)
        #expect(UprightRotation.portrait.inWindow(isRegularSize: isRegular) == .portrait)
    }

    @Test func viewfinderStaysInsideTheScrollView() {
        let picture = CGRect(x: 40, y: 300, width: 210, height: 280)
        // Not clipped outside the scrolling layout.
        #expect(ViewfinderAnchors.visibleFrame(of: picture, in: nil) == picture)
        // An iPhone SE at the largest text size: the scroll view ends at 520, above the pinned
        // shutter row, so only the picture's top 220 points show.
        let scrollView = CGRect(x: 0, y: 20, width: 375, height: 500)
        #expect(ViewfinderAnchors.visibleFrame(of: picture, in: scrollView) == CGRect(x: 40, y: 300, width: 210, height: 220))
        // Scrolled up past the top: only the part still in the scroll view.
        let scrolledUp = picture.offsetBy(dx: 0, dy: -400)
        #expect(ViewfinderAnchors.visibleFrame(of: scrolledUp, in: scrollView) == CGRect(x: 40, y: 20, width: 210, height: 160))
        // Scrolled out of view: nothing.
        #expect(ViewfinderAnchors.visibleFrame(of: picture.offsetBy(dx: 0, dy: -700), in: scrollView) == .zero)
    }

    @Test func regularSizeNeedsBothSizeClasses() {
        #expect(!CameraLayout.isRegularSize(horizontal: .regular, vertical: .compact))
        #expect(!CameraLayout.isRegularSize(horizontal: .compact, vertical: .compact))
        #expect(!CameraLayout.isRegularSize(horizontal: nil, vertical: .regular))
    }
}

@MainActor
struct CaptureFeedbackTests {
    static let signed = SavedPhoto(formats: [.raw, .heif], isProcessedFallback: false, signature: .signed, metadata: [:])
    static let unsigned = SavedPhoto(
        formats: [.raw, .heif], isProcessedFallback: false, signature: .unsigned(.failed), metadata: [:])

    @Test func everyFailureHasOneActionOrNone() {
        #expect(FailureAction(for: .photosAccessDenied) == .openSettings)
        for error in [CaptureError.configurationFailed, .captureFailed, .bracketNotReady, .developmentFailed, .metadataNotAllowed, .saveFailed] {
            #expect(FailureAction(for: error) == .tryAgain)
        }
        for error in [CaptureError.notRunning, .blankPicture, .savingUnavailable] {
            #expect(FailureAction(for: error) == nil)
        }
    }

    @Test func savedMessagesNeverHideAMissingSignature() {
        #expect(CaptureMessages.message(forSaved: [Self.signed]) == "Saved and signed.")
        #expect(CaptureMessages.message(forSaved: [Self.signed, Self.signed, Self.signed]) == "3 photos saved and signed.")
        #expect(CaptureMessages.message(forSaved: [Self.signed, Self.unsigned]).hasPrefix("Saved. Not signed"))
    }

    @Test func statusesReadAsSavesOrErrors() {
        #expect(CaptureMessages.savedPhotos(in: .saved(Self.signed)) == [Self.signed])
        #expect(CaptureMessages.savedPhotos(in: .savedBracket([Self.signed])) == [Self.signed])
        #expect(CaptureMessages.savedPhotos(in: .savedBurst([Self.signed, Self.signed])) == [Self.signed, Self.signed])
        #expect(CaptureMessages.savedPhotos(in: .saving) == nil)
        #expect(CaptureMessages.error(in: .failed(.saveFailed)) == .saveFailed)
        #expect(CaptureMessages.error(in: .idle) == nil)
    }

    @Test func formatNamesJoinWithPlus() {
        #expect(FormatChip.names(of: [.raw, .heif]) == "RAW + HEIF")
        #expect(FormatChip.names(of: [.jpeg]) == "JPEG")
    }
}

@MainActor
struct RegistryTests {
    /// A context with a manual-capable simulated camera and fresh settings.
    static func context(suite: String) -> CameraControlContext {
        let store = MemoryDefaults(name: suite)
        store.removePersistentDomain(forName: suite)
        let model = CameraModel(driveOptions: DriveConfig.options, timingOptions: TimingConfig.options, backend: SimulatedCaptureBackend(permission: .authorized, capturePreference: .bayerRAWWhereAvailable))
        return CameraControlContext(model: model, settings: NopeSettings(defaults: store))
    }

    @Test func defaultsShowNoPillsAndNoWarnings() {
        let context = Self.context(suite: "RegistryTests.defaults")
        #expect(StatePills.current(context).isEmpty)
        #expect(CameraWarnings.current(context, lastSignature: nil).isEmpty)
        #expect(CameraWarnings.current(context, lastSignature: .signed).isEmpty)
        #expect(CameraWarnings.current(context, lastSignature: .unsigned(.turnedOff)).isEmpty)
    }

    @Test func onlyAFailedSignatureIsAWarning() {
        // Signing is off by default (issue #80): off is not a warning, even after a photo.
        let context = Self.context(suite: "RegistryTests.signing")
        #expect(!context.settings.signsPhotos)
        #expect(CameraWarnings.current(context, lastSignature: nil).isEmpty)
        #expect(CameraWarnings.current(context, lastSignature: .unsigned(.turnedOff)).isEmpty)
        // With signing on, a photo that couldn't be signed is a warning until the next one is.
        context.settings.setSignsPhotos(true)
        #expect(CameraWarnings.current(context, lastSignature: .unsigned(.failed)).map(\.id) == ["signing"])
        #expect(CameraWarnings.current(context, lastSignature: .unsigned(.signedFileFailedCheck)).map(\.id) == ["signing"])
        #expect(CameraWarnings.current(context, lastSignature: .unsigned(.turnedOff)).isEmpty)
        #expect(CameraWarnings.current(context, lastSignature: .signed).isEmpty)
        #expect(CameraWarnings.current(context, lastSignature: nil).isEmpty)
    }

    @Test func quickMenuHasNoHideControlsTileAndStartsOff() {
        // Hide Controls is in Q's foot, and Drive and Astro on the drive strip (BUILD-SPEC 3.6).
        let context = Self.context(suite: "RegistryTests.tray")
        let ids = QuickControls.current(context).map(\.id)
        #expect(!ids.contains("hideControls") && !ids.contains("drive") && !ids.contains("astro"))
        #expect(ids.contains("focusPeaking"))
        #expect(QuickControls.current(context).allSatisfy { !$0.isOn })
    }

    @Test func trayItemsReportWhetherTheyAreOn() {
        let on = QuickControlItem(id: "a", title: Text(verbatim: "A"), systemImage: "a.circle", kind: .toggle(isOn: true, set: { _ in }))
        #expect(on.isOn)
        let options = [
            QuickControlItem.Option(id: "off", title: Text(verbatim: "Off"), isSelected: false, select: {}),
            QuickControlItem.Option(id: "3", title: Text(verbatim: "3 s"), isSelected: true, select: {}),
        ]
        #expect(QuickControlItem(id: "b", title: Text(verbatim: "B"), systemImage: "b.circle", kind: .menu(options)).isOn)
        #expect(!QuickControlItem(id: "c", title: Text(verbatim: "C"), systemImage: "c.circle", kind: .menu([])).isOn)
    }
}

@MainActor
struct DriveTextTests {
    @Test func burstEndsArePlainSentences() {
        #expect(DriveText.endMessage(BurstResult(end: .stopped, saved: 3)) == nil)
        #expect(DriveText.endMessage(BurstResult(end: .failed, saved: 3)) == nil)
        #expect(DriveText.endMessage(BurstResult(end: .limitReached, saved: 50)) == "Burst stopped at 50 photos, the most one burst takes.")
        #expect(DriveText.endMessage(BurstResult(end: .storageFull, saved: 2)) == "Burst stopped: storage is full.")
        #expect(DriveText.endMessage(BurstResult(end: .cameraStopped, saved: 2)) == "Burst stopped: the camera stopped.")
    }

    @Test func burstCardWords() {
        #expect(ModeCardText.burstRate(2.64) == "2.6 a second")
        #expect(ModeCardText.burstRate(2) == "2.0 a second")
        #expect(ModeCardText.burstDuration(.seconds(4.2)) == "4.2 seconds")
        #expect(ModeCardText.joined("4.2 seconds", "2.6 a second") == "4.2 seconds · 2.6 a second")
        #expect(ModeCardText.releaseToStop == "Release to stop")
        #expect(ModeCardText.photosSaved(12) == "12 photos saved")
        // Running: the rate from the third photo, and "Release to stop" while held.
        #expect(ModeCardText.burstRunningDetail(BurstProgress(taken: 2, saved: 1, start: .held)) == "Release to stop")
        #expect(
            ModeCardText.burstRunningDetail(BurstProgress(taken: 12, saved: 11, start: .held, rate: 1.4))
                == "1.4 a second · Release to stop")
        #expect(ModeCardText.burstRunningDetail(BurstProgress(taken: 12, saved: 11, start: .started, rate: 2.6)) == "2.6 a second")
        #expect(ModeCardText.burstRunningDetail(BurstProgress(taken: 2, saved: 1, start: .started)) == nil)
        // Ended: the time and the rate, or the photos saved.
        let summary = BurstResult(end: .stopped, saved: 12, start: .held, duration: .seconds(4.2), rate: 2.6)
        #expect(ModeCardText.burstEndedDetail(summary) == "4.2 seconds · 2.6 a second")
        let two = BurstResult(end: .stopped, saved: 2, start: .held, duration: .seconds(0.4))
        #expect(ModeCardText.burstEndedDetail(two) == "0.4 seconds")
        let limit = BurstResult(end: .limitReached, saved: 50, start: .started, duration: .seconds(19.6), rate: 2.5)
        #expect(ModeCardText.burstEndedDetail(limit) == "19.6 seconds · 2.5 a second")
        #expect(ModeCardText.burstEndedDetail(BurstResult(end: .stopped, saved: 1, start: .held)) == nil)
        #expect(ModeCardText.burstEndedDetail(BurstResult(end: .storageFull, saved: 7, start: .held)) == "7 photos saved")
        #expect(ModeCardText.burstEndedDetail(BurstResult(end: .cameraStopped, saved: 0, start: .held)) == nil)
        #expect(ModeCardText.burstEndedDetail(BurstResult(end: .countReached, saved: 3, start: .counted)) == nil)
    }

    /// String 168: a burst the phone ended for the watch's lost link says so under its detail.
    @Test func aBurstEndedForTheWatchsLostLinkSaysSo() {
        let lost = "The burst ended because the watch lost its connection."
        #expect(ModeCardText.endedByLostLink == lost)
        let summary = BurstResult(end: .stopped, saved: 12, start: .started, duration: .seconds(4.2), rate: 2.6)
        #expect(ModeCardText.burstEndedDetail(summary, endedByLostLink: true) == "4.2 seconds · 2.6 a second\n\(lost)")
        #expect(ModeCardText.burstEndedDetail(summary, endedByLostLink: false) == "4.2 seconds · 2.6 a second")
        let one = BurstResult(end: .stopped, saved: 1, start: .started)
        #expect(ModeCardText.burstEndedDetail(one, endedByLostLink: true) == lost)
    }

    @Test func secondsUseSystemFormatting() {
        #expect(DriveText.shortSeconds(3).contains("3"))
        #expect(DriveText.spokenSeconds(10).contains("10"))
    }
}

/// Night mode's colors after the red multiply meet WCAG 2.2 contrast (issue #61).
@MainActor
struct NightStyleContrastTests {
    /// The WCAG 2.2 relative luminance of a color after night mode's multiply by pure red: only
    /// its red channel is left.
    static func nightLuminance(_ color: Color) -> Double {
        0.2126 * Double(color.resolve(in: EnvironmentValues()).linearRed)
    }

    /// The WCAG 2.2 contrast ratio of two relative luminances.
    static func contrast(_ first: Double, _ second: Double) -> Double {
        (max(first, second) + 0.05) / (min(first, second) + 0.05)
    }

    /// Tinted text and icons (a back button, a checkmark) are the full red, at least 4.5:1 on
    /// black; a mid gray tint showed as about 1.9:1.
    @Test func tintedTextAndIconsAreTheFullRed() {
        let tint = Self.nightLuminance(NightStyle.controlTint)
        #expect(tint == Self.nightLuminance(.white))
        #expect(Self.contrast(tint, 0) >= 4.5)
        #expect(Self.contrast(Self.nightLuminance(Color(white: 0.5)), 0) < 3)
    }

    /// A switch's knob and a slider's thumb (white, shown as the full red) stand out from their
    /// filled track by at least 3:1, as WCAG 2.2 asks of a control's parts (1.4.11).
    @Test func knobsStandOutFromTheirTracks() {
        let knob = Self.nightLuminance(.white)
        let track = Self.nightLuminance(NightStyle.trackTint)
        #expect(Self.contrast(knob, track) >= 3)
        #expect(track > 0, "the track still shows as a dark red")
    }
}
