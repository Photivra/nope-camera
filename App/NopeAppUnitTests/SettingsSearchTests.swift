import Foundation
import NopeCore
import Testing

@testable import NopeUI

/// The Settings identifiers, the search index and its matching (`docs/design/BUILD-SPEC.md`,
/// 3.10).
@MainActor
struct SettingsSearchTests {
    @Test func identifiersAreUniqueAndStable() {
        let raw = SettingsID.allCases.map(\.rawValue)
        #expect(Set(raw).count == raw.count)
        #expect(raw.allSatisfy { $0.hasPrefix("settings.") })
        // Identifiers other code and the design name.
        #expect(SettingsID.photos.rawValue == "settings.photos")
        #expect(SettingsID.copies.rawValue == "settings.copies")
        #expect(SettingsID.details.rawValue == "settings.details")
        #expect(SettingsID.detailsLocation.rawValue == "settings.details.location")
    }

    @Test func everyPageIsOpenedByARow() {
        for page in SettingsPage.allCases {
            #expect(page.id.rawValue == page.rawValue)
            #expect(page.id.opensPage == page)
            // Only these pages are opened by a page: Video's (issue #22), such as Settings › All
            // Video Settings › Microphone, and HEIF and JPEG Copies, Photo Size, Shooting Modes and Fast Shutter, on
            // All Photo Settings.
            let isPhotoPage = page == .copies || page == .photoSize || page == .shootingModes || page == .fastShutter
            let parent: SettingsPage? = Self.videoPages.contains(page.id) ? .video : isPhotoPage ? .allPhotoSettings : nil
            #expect(page.id.page == parent, "\(page)")
        }
    }

    /// The rows of the Video page that open a page of their own. Format and Save To are rows of
    /// the Settings list.
    private static let videoPages: Set<SettingsID> = [
        .videoMicrophone, .videoMonitoring, .videoTimeLapse, .videoWatchHaptics,
    ]

    @Test func nothingIsDeeperThanTwoLevels() {
        for id in SettingsID.allCases {
            // Two pages at most: a page of the list, or a page and a page its row opens.
            #expect(id.navigationPath.count <= 2, "\(id)")
            #expect(id.navigationPath.count == Set(id.navigationPath).count, "\(id)")
            if let parent = id.page?.id.page {
                #expect(parent.id.page == nil, "\(id)")
            }
        }
    }

    @Test func eachDetailHasItsRow() {
        for item in MetadataItem.allCases {
            let id = SettingsID.details(item)
            #expect((id != nil) == item.isOfferedInSettings, "\(item)")
            if let id { #expect(id.page == .details) }
        }
    }

    @Test func groupsScrollToTheirFirstRow() {
        #expect(SettingsID.photos.navigationPath.isEmpty)
        #expect(SettingsID.photos.scrollTarget == .formats)
        #expect(SettingsID.privacy.scrollTarget == .details)
        #expect(SettingsID.camera.scrollTarget == .focusOnFaces)
        #expect(SettingsID.screen.scrollTarget == .startInCleanView)
        #expect(SettingsID.more.scrollTarget == .howToUse)
        #expect(SettingsID.copies.navigationPath == [.allPhotoSettings, .copies])
        #expect(SettingsID.copies.scrollTarget == nil)
        #expect(SettingsID.detailsLocation.navigationPath == [.details])
        #expect(SettingsID.detailsLocation.scrollTarget == .detailsLocation)
        #expect(SettingsID.nightMode.navigationPath.isEmpty)
        #expect(SettingsID.nightMode.scrollTarget == .nightMode)
    }

    @Test func everyItemButPresetsAndLUTsHasAGroup() {
        // Only Presets and LUTs, with the rows of their pages, are on the list under no header.
        let ungrouped: Set<SettingsID> = [
            .presets, .factoryDefaults, .saveCurrentSettings, .pictureStyles, .pictureStyleInUse, .importPictureStyles, .exportPictureStyles,
            .toneCurveWithStyles, .alsoSaveUnmodified, .pictureStyleInRAW, .showStyleName, .showSwipeHint,
        ]
        for id in SettingsID.allCases {
            #expect((id.group == nil) == ungrouped.contains(id), "\(id)")
        }
        #expect(SettingsID.videoFormat.group == .video)
        #expect(SettingsID.videoMicrophone.group == .video)
    }

    @Test func navigationOpensAndResets() {
        let navigation = SettingsNavigation()
        navigation.searchText = "gps"
        navigation.open(.detailsLocation)
        #expect(navigation.path == [.details])
        #expect(navigation.scrollTarget == .detailsLocation)
        #expect(navigation.searchText.isEmpty)
        // A search result keeps the search, for going back to it.
        navigation.path = []
        navigation.searchText = "gps"
        navigation.openSearchResult(.detailsLocation)
        #expect(navigation.path == [.details])
        #expect(navigation.scrollTarget == .detailsLocation)
        #expect(navigation.searchText == "gps")
        // A row on the Settings list itself ends the search, so the list shows it.
        navigation.openSearchResult(.keepScreenOn)
        #expect(navigation.path.isEmpty)
        #expect(navigation.scrollTarget == .keepScreenOn)
        #expect(navigation.searchText.isEmpty)
        navigation.reset()
        #expect(navigation.searchText.isEmpty)
        #expect(navigation.path.isEmpty)
        #expect(navigation.scrollTarget == nil)
    }

    @Test func keywordListsSplitAtCommas() {
        #expect(SettingsSearch.keywords(from: "metadata, EXIF,GPS ;  place") == ["metadata", "EXIF", "GPS", "place"])
        #expect(SettingsSearch.keywords(from: "メタデータ、GPS，位置") == ["メタデータ", "GPS", "位置"])
        #expect(SettingsSearch.keywords(from: " , ").isEmpty)
    }

    @Test func matchingIgnoresCaseAndDiacriticsAndUsesAnyWord() {
        #expect(SettingsSearch.matches(["gps"], title: "Location", keywords: ["GPS"]))
        #expect(SettingsSearch.matches(["ubicacion"], title: "Ubicación", keywords: []))
        #expect(SettingsSearch.matches(["zzz", "loc"], title: "Location", keywords: []))
        #expect(!SettingsSearch.matches(["zzz"], title: "Location", keywords: ["GPS"]))
        #expect(!SettingsSearch.matches([], title: "Location", keywords: []))
        #expect(!SettingsSearch.matches(["zzz", "loc"], title: "Location", keywords: [], requiresAll: true))
        #expect(SettingsSearch.matches(["gps", "loc"], title: "Location", keywords: ["GPS"], requiresAll: true))
        #expect(!SettingsSearch.matches([], title: "Location", keywords: [], requiresAll: true))
        #expect(SettingsSearch.words(of: "  shutter   flash ") == ["shutter", "flash"])
        #expect(SettingsSearch.words(of: "   ").isEmpty)
    }

    @Test func gpsFindsLocationAndTheDetailsPage() {
        let found = SettingsSearch.settings(matching: "gps", availability: .init())
        #expect(found.contains(.detailsLocation))
        #expect(found.contains(.details))
    }

    /// The keywords in the string catalog are the ones the code documents: "heic", "jpg" and "mp"
    /// were missing from the catalog, which is what the app reads.
    @Test func fileFormatAbbreviationsFindTheirSettings() {
        #expect(SettingsSearch.settings(matching: "heic", availability: .init()).contains(.formats))
        #expect(SettingsSearch.settings(matching: "jpg", availability: .init()).contains(.copies))
        #expect(SettingsSearch.settings(matching: "mp", availability: .init(offersPhotoSize: true)).contains(.photoSize))
        #expect(SettingsSearch.settings(matching: "metadata", availability: .init()).contains(.detailsLocation))
    }

    /// The plural finds both rows named "Format".
    @Test func formatsFindsBothFormatRows() {
        let found = SettingsSearch.settings(matching: "formats", availability: .init(offersVideo: true, hasVideoFormat: true))
        #expect(found.contains(.formats) && found.contains(.videoFormat))
    }

    /// Fast Shutter's keywords (`docs/design/SETTING-SCOPE.md`, decision 7).
    @Test func motionWordsFindFastShutter() {
        for word in ["blur", "motion", "freeze", "action", "sports"] {
            #expect(SettingsSearch.settings(matching: word, availability: .init()).contains(.fastShutter), "\(word)")
        }
    }

    @Test func resetFindsPresetsAndRestoreDefaults() {
        let found = SettingsSearch.settings(matching: "reset", availability: .init())
        #expect(found.contains(.presets))
        #expect(found.contains(.factoryDefaults))
        #expect(found.contains(.copiesRestoreDefaults))
    }

    @Test func manualPointsToTheCamera() {
        let pointers = SettingsSearch.pointers(matching: "manual")
        #expect(pointers.map(\.id) == ["manualControls"])
        #expect(pointers.first?.place == .besideLenses)
        // "flashlight" is a keyword of Light.
        #expect(SettingsSearch.pointers(matching: "flash").map(\.id) == ["flash", "light"])
        #expect(SettingsSearch.pointers(matching: "").isEmpty)
        #expect(SettingsSearch.settings(matching: "", availability: .init()).isEmpty)
    }

    /// Astro is a switch in Interval Shooting since it left the drive strip (issue #214), and the
    /// result says so.
    @Test func astroPointsToIntervalShooting() {
        let astro = SettingsSearch.pointers(matching: "astro")
        #expect(astro.map(\.id) == ["astro"])
        #expect(astro.first?.place == .inIntervalShooting)
        #expect(String(localized: CameraPointer.Place.inIntervalShooting.text) == "On the camera, in Interval Shooting above the shutter")
        #expect(SettingsSearch.pointers(matching: "burst").first?.place == .aboveShutter)
        #expect(ManualIndexView.cameraPlace(of: "camera.astro") == .inIntervalShooting)
    }

    /// About is found by the words on its page: the version, the build and the source commit.
    @Test func aboutIsFoundByItsKeywords() {
        #expect(SettingsText.keywords(of: .about) != nil)
        for word in ["version", "build", "commit", "copyright"] {
            #expect(SettingsSearch.settings(matching: word, availability: .init()).contains(.about), "\(word)")
        }
    }

    @Test func everyWordNarrowsAndAnyWordWidens() {
        // Every word: one result.
        #expect(SettingsSearch.settings(matching: "focus on faces", availability: .init()) == [.focusOnFaces])
        #expect(SettingsSearch.pointers(matching: "focus on faces").isEmpty)
        // No item has every word: each thing searched for is listed, as drawn.
        let mixed = SettingsSearch.results(for: "shutter flash manual", availability: .init())
        #expect(mixed.pointers.map(\.id).contains("manualControls"))
        #expect(mixed.pointers.map(\.id).contains("flash"))
        #expect(mixed.pointers.map(\.id).contains("selfTimer"))
        #expect(mixed.settings.contains(.fastShutter))
        #expect(SettingsSearch.results(for: "zqxj", availability: .init()).settings.isEmpty)
    }

    /// The results list is built anew when its results change, and kept while they don't
    /// (``SettingsSearchResults/listIdentity(pointers:settings:topics:)``).
    @Test func resultsListIdentityFollowsTheResults() {
        func identity(_ query: String, topics: [ManualSearch.Result] = []) -> [[String]] {
            let found = SettingsSearch.results(for: query, availability: .init())
            return SettingsSearchResults.listIdentity(pointers: found.pointers, settings: found.settings, topics: topics)
        }
        // "ma" finds many settings and "mail" one: two lists.
        #expect(identity("mail") == [[], [SettingsID.sendFeedback.rawValue], []])
        #expect(identity("ma") != identity("mail"))
        #expect(identity("mail") == identity("mail"))
        // The camera's controls, the settings and the Help topics each count, by section.
        let mixed = identity("shutter flash manual")
        #expect(mixed[0].contains("manualControls"))
        #expect(mixed[1].contains(SettingsID.fastShutter.rawValue))
        let topic = ManualSearch.Result(topic: "report-a-problem", match: .title, line: "", anchor: nil, lacksFeature: false)
        #expect(identity("mail", topics: [topic]) == [[], [SettingsID.sendFeedback.rawValue], ["report-a-problem"]])
        #expect(identity("mail", topics: [topic]) != identity("mail"))
    }

    @Test func everyPointerHasAPlace() {
        let ids = CameraPointer.all.map(\.id)
        #expect(Set(ids).count == ids.count)
        #expect(
            Set(ids)
                == [
                    "manualControls", "selfTimer", "burst", "interval", "astro", "flash", "light", "exposure", "closeUp",
                    "farFocus", "magnify", "grid", "level", "compare", "bodyLook",
                ])
        #expect(CameraPointer.all.last?.place == .inAppearance)
        #expect(String(localized: CameraPointer.Place.inAppearance.text) == "In Q, under Appearance")
        #expect(SettingsSearch.pointers(matching: "steel").map(\.id) == ["bodyLook"])
    }

    @Test func keepNightModeAfterAstroIsFoundByAKeywordWhereAstroIsOffered() {
        let astro = SettingsSearch.Availability(offersAstro: true)
        #expect(SettingsSearch.settings(matching: "stars", availability: astro).contains(.keepNightModeAfterAstro))
        #expect(SettingsSearch.settings(matching: "Astro", availability: astro).contains(.keepNightModeAfterAstro))
        #expect(!SettingsSearch.settings(matching: "stars", availability: .init()).contains(.keepNightModeAfterAstro))
        #expect(SettingsID.keepNightModeAfterAstro.group == .screen)
        #expect(SettingsID.keepNightModeAfterAstro.navigationPath.isEmpty)
        #expect(SettingsID.keepNightModeAfterAstro.scrollTarget == .keepNightModeAfterAstro)
    }

    @Test func keepScreenOnIsFoundByItsKeywords() {
        for word in ["awake", "auto-lock", "sleep", "lock", "dim", "tripod", "battery"] {
            #expect(SettingsSearch.settings(matching: word, availability: .init()).contains(.keepScreenOn), "\(word)")
        }
        #expect(SettingsID.keepScreenOn.group == .screen)
        #expect(SettingsID.keepScreenOn.navigationPath.isEmpty)
        #expect(SettingsID.keepScreenOn.scrollTarget == .keepScreenOn)
        #expect(SettingsSearch.place(of: .keepScreenOn) == "Screen")
        // Not in the Lock Screen camera.
        #expect(!SettingsSearch.Availability(offersKeepScreenOn: false).offers(.keepScreenOn))
    }

    /// Last Photo Opens (issue #263, string 527): found by its title and keywords in Settings ›
    /// Screen, after Start in Clean View, and not in the Lock Screen camera, which can't open
    /// Photos.
    @Test func lastPhotoOpensIsFoundByItsTitleAndKeywords() {
        for word in ["Last Photo Opens", "viewer", "photos app", "thumbnail", "review", "camera roll", "gallery"] {
            #expect(SettingsSearch.settings(matching: word, availability: .init()).contains(.lastPhotoOpens), "\(word)")
            #expect(
                !SettingsSearch.settings(matching: word, availability: .init(offersLastPhotoOpens: false)).contains(.lastPhotoOpens),
                "\(word)")
        }
        #expect(String(localized: SettingsText.lastPhotoOpens) == "Last Photo Opens")
        #expect(SettingsID.lastPhotoOpens.rawValue == "settings.lastPhotoOpens")
        #expect(SettingsID.lastPhotoOpens.group == .screen)
        #expect(SettingsID.lastPhotoOpens.page == nil)
        #expect(SettingsID.lastPhotoOpens.navigationPath.isEmpty)
        #expect(SettingsID.lastPhotoOpens.scrollTarget == .lastPhotoOpens)
        #expect(SettingsSearch.place(of: .lastPhotoOpens) == "Screen")
        #expect(SettingsSearch.Availability().offers(.lastPhotoOpens))
        #expect(!SettingsSearch.Availability(offersLastPhotoOpens: false).offers(.lastPhotoOpens))
        // After Start in Clean View, as the row is in Settings › Screen.
        let order = SettingsID.allCases
        #expect(order.firstIndex(of: .lastPhotoOpens) == order.firstIndex(of: .startInCleanView).map { $0 + 1 })
    }

    /// Active LUT is found only once a picture style is imported.
    @Test func activeStyleIsFoundOnlyWithStyles() {
        #expect(SettingsSearch.Availability().offers(.pictureStyleInUse))
        #expect(!SettingsSearch.Availability(hasPictureStyles: false).offers(.pictureStyleInUse))
        #expect(!SettingsSearch.Availability(offersPictureStyles: false).offers(.pictureStyleInUse))
        #expect(SettingsSearch.Availability(hasPictureStyles: false).offers(.importPictureStyles))
    }

    @Test func lastPhotoOpensNamesItsChoices() {
        #expect(LastPhotoOpens.allCases.map(LastPhotoOpensText.string) == ["Photos", "Viewer"])
        #expect(
            String(localized: LastPhotoOpensText.explanation)
                == "Photos: your whole library. Viewer: photos taken since the app opened, with their details and sharing.")
    }

    /// Rate or Review is found by its keywords on About, only where the app has an App Store ID
    /// (`docs/store/STORE-PAGE-PLAN.md`, 12.1).
    @Test func rateOrReviewIsFoundByItsKeywordsOnlyWithAnID() {
        let withID = SettingsSearch.Availability(offersRateOrReview: true)
        for word in ["rate", "review", "rating", "App Store"] {
            #expect(SettingsSearch.settings(matching: word, availability: withID).contains(.rateOrReview), "\(word)")
            #expect(!SettingsSearch.settings(matching: word, availability: .init()).contains(.rateOrReview), "\(word)")
        }
        // "stars" is what people type for Astro, so it doesn't list Rate or Review.
        #expect(!SettingsSearch.settings(matching: "stars", availability: withID).contains(.rateOrReview))
        #expect(!SettingsSearch.Availability().offers(.rateOrReview))
        #expect(SettingsID.rateOrReview.rawValue == "settings.about.rateOrReview")
        #expect(SettingsID.rateOrReview.page == .about)
        #expect(SettingsID.rateOrReview.group == .more)
        #expect(SettingsID.rateOrReview.navigationPath == [.about])
        #expect(SettingsID.rateOrReview.scrollTarget == .rateOrReview)
        #expect(SettingsSearch.place(of: .rateOrReview) == "More › About and Licenses")
        #expect(String(localized: SettingsText.rateOrReview) == "Rate or Review")
    }

    /// Send Feedback and Report a Problem on GitHub are found by their keywords on About, and
    /// "feedback" no longer lists Rate or Review (issue #144, owner decision 2).
    @Test func theFeedbackRowsAreFoundByTheirKeywords() {
        let withID = SettingsSearch.Availability(offersRateOrReview: true)
        for word in ["feedback", "email", "mail", "contact"] {
            #expect(SettingsSearch.settings(matching: word, availability: withID).contains(.sendFeedback), "\(word)")
        }
        for word in ["bug", "issue", "problem", "report", "GitHub"] {
            #expect(SettingsSearch.settings(matching: word, availability: withID).contains(.reportProblem), "\(word)")
        }
        #expect(!SettingsSearch.settings(matching: "feedback", availability: withID).contains(.rateOrReview))
        for (id, raw, title) in [
            (SettingsID.sendFeedback, "settings.about.sendFeedback", "Send Feedback"),
            (.reportProblem, "settings.about.reportProblem", "Report a Problem on GitHub"),
        ] {
            #expect(id.rawValue == raw)
            #expect(id.page == .about)
            #expect(id.group == .more)
            #expect(id.navigationPath == [.about])
            #expect(SettingsSearch.Availability().offers(id))
            #expect(SettingsSearch.place(of: id) == "More › About and Licenses")
            #expect(String(localized: SettingsText.title(of: id)) == title)
        }
    }

    /// The Level is also found by the words for pointing up (issue #152).
    @Test func theLevelIsFoundByTheWordsForPointingUp() {
        for word in ["up", "ceiling", "sky", "horizon"] {
            #expect(SettingsSearch.pointers(matching: word).map(\.id).contains("level"), "\(word)")
        }
    }

    /// Root rows found by their names as a person types them, each with a result whose title
    /// starts with the name (moved from the UI test `testSettingsSearchFindsEveryRootRowByName`,
    /// issue #273).
    @Test(arguments: ["Format", "Mirror Front Camera", "Sign Each File", "Fast Shutter", "Focus on Faces", "Red Viewfinder", "Honesty"])
    func aRootRowIsFoundByItsName(_ name: String) {
        let phone = SettingsSearch.Availability(hasFrontCamera: true)
        let titles = SettingsSearch.settings(matching: name, availability: phone).map { String(localized: SettingsText.title(of: $0)) }
        #expect(titles.contains { $0.hasPrefix(name) }, "\(name): \(titles)")
    }

    /// Photos and Video name the same choice the same way (the maintainer's decisions of 2026-12-28), and
    /// what search shows under a result, and VoiceOver says with it, tells the two apart.
    @Test(arguments: [(SettingsID.formats, SettingsID.videoFormat, "Format"), (.savePhotosTo, .videoRecordTo, "Save To")])
    func photosAndVideoShareARowsName(photo: SettingsID, video: SettingsID, name: String) {
        for id in [photo, video] { #expect(String(localized: SettingsText.title(of: id)) == name, "\(id)") }
        #expect(SettingsSearch.place(of: photo) == "Photos")
        #expect(SettingsSearch.place(of: video) == "Video")
        #expect(SettingsSearch.spokenPlace(of: photo) != SettingsSearch.spokenPlace(of: video))
    }

    @Test func everyRowIsFoundByItsOwnTitle() {
        let all = SettingsSearch.Availability(
            hasPresets: true, offersPhotoSize: true, hasFrontCamera: true, offersLocation: true,
            offersProcessedMarker: true, offersDistortionCorrection: true, offersLiveActivity: true, offersAstro: true,
            offersPinch: true, offersRateOrReview: true, offersHelp: true, offersVideo: true, hasVideoFormat: true, offersUncompressedSound: true,
            offersVideoStabilization: true, offersSlowMotion: true, offersVideoPictureStyles: true, offersNormalContrast: true, offersFlickerHint: true, offersCleanMonitor: true, offersDrives: true,
            offersPhotoDrives: true, offersReservedStorage: true, offersFinishSaving: true, offersWatchHaptics: true,
            offersVideoSmoothFocus: true, offersOpticalStabilization: true,
            offersCameraControl: true, offersTooCloseHint: true, offersLensFocalLengths: true)
        for id in SettingsSearch.searchable {
            let title = String(localized: SettingsText.title(of: id))
            #expect(SettingsSearch.settings(matching: title, availability: all).contains(id), "\(id): \(title)")
        }
    }

    /// Zebras, Zebra Level and False Color (issue #207) are found on Viewfinder Overlays, and
    /// a result opens that page at its row.
    @Test func theExposureAidsAreFoundOnViewfinderOverlays() {
        let zebras = SettingsSearch.settings(matching: "Zebra", availability: SettingsSearch.Availability())
        #expect(zebras.contains(.overlaysZebras))
        #expect(zebras.contains(.overlaysZebraLevel))
        #expect(SettingsSearch.settings(matching: "False Color", availability: SettingsSearch.Availability()).contains(.overlaysFalseColor))
        for id in [SettingsID.overlaysZebras, .overlaysZebraLevel, .overlaysFalseColor] {
            #expect(SettingsSearch.place(of: id) == "Screen › Viewfinder Overlays", "\(id)")
            #expect(id.navigationPath == [.overlays], "\(id)")
            #expect(id.scrollTarget == id, "\(id)")
        }
    }

    /// Peaking Color and Peaking Strength are found on Viewfinder Overlays, by their names, by "focus
    /// peaking" and by words that aren't on screen.
    @Test func theFocusPeakingChoicesAreFoundOnViewfinderOverlays() {
        func found(_ word: String) -> [SettingsID] {
            SettingsSearch.settings(matching: word, availability: SettingsSearch.Availability())
        }
        for id in [SettingsID.overlaysPeakingColor, .overlaysPeakingStrength] {
            #expect(found(String(localized: SettingsText.title(of: id))).contains(id), "\(id)")
            #expect(found("focus peaking").contains(id), "\(id)")
            #expect(SettingsSearch.place(of: id) == "Screen › Viewfinder Overlays", "\(id)")
            #expect(id.navigationPath == [.overlays], "\(id)")
            #expect(id.scrollTarget == id, "\(id)")
        }
        #expect(found("magenta").contains(.overlaysPeakingColor))
        #expect(found("sensitivity").contains(.overlaysPeakingStrength))
    }

    /// The exposure aids' search keywords (docs/design/release-1.1-final.md, 32): words
    /// people type that aren't on screen. No "IRE": the levels are shares of preview brightness.
    @Test func theExposureAidsAreFoundByTheirKeywords() {
        func found(_ word: String) -> [SettingsID] {
            SettingsSearch.settings(matching: word, availability: SettingsSearch.Availability())
        }
        #expect(found("stripes").contains(.overlaysZebras))
        #expect(found("stripes").contains(.overlaysZebraLevel))
        #expect(found("overexposed").contains(.overlaysZebras))
        #expect(found("false colour").contains(.overlaysFalseColor))
        #expect(found("middle gray").contains(.overlaysFalseColor))
        #expect(!found("IRE").contains(.overlaysZebraLevel))
    }

    @Test func itemsTheDeviceDoesNotShowAreNotFound() {
        let none = SettingsSearch.Availability(
            hasPresets: false, offersPhotoSize: false, hasFrontCamera: false, offersLocation: false,
            offersProcessedMarker: false, offersLiveActivity: false, offersAstro: false, offersKeepScreenOn: false)
        for (query, id) in [
            ("Presets", SettingsID.presets), ("Photo Size", .photoSize), ("Mirror", .mirrorFrontCamera),
            ("gps", .detailsLocation), ("Processed", .showProcessedMarker), ("Distortion", .distortionCorrection),
            ("barrel", .distortionCorrection), ("Live Activity", .liveActivity),
            ("Keep Night Mode", .keepNightModeAfterAstro), ("Keep Screen On", .keepScreenOn), ("auto-lock", .keepScreenOn),
            ("Rate or Review", .rateOrReview), ("review", .rateOrReview), ("manual", .help),
        ] {
            #expect(!SettingsSearch.settings(matching: query, availability: none).contains(id), "\(id)")
        }
    }

    /// Distortion Correction is offered only where a lens without Bayer RAW lets apps turn the
    /// camera's correction off (decision 211, item A7), is found by its name and keywords, and
    /// sits in Photos with its own Learn More.
    @Test func distortionCorrectionIsOfferedWhereALensWithoutRAWHasTheSwitch() {
        func lens(_ id: String, raw: Bool, _ correction: DistortionCorrection) -> Lens {
            Lens(
                id: id, kind: .wide, bayerRAWFormat: raw ? "bgg4" : nil, processedFallback: .heif,
                distortionCorrection: correction)
        }
        let offered: (Lens...) -> Bool = { SettingsSearch.Availability.offersDistortionCorrection(on: $0) }
        #expect(offered(lens("front", raw: false, .turnedOff)))
        #expect(offered(lens("wide", raw: true, .turnedOff), lens("front", raw: false, .turnedOff)))
        #expect(!offered(lens("front", raw: false, .notSwitchable)))
        #expect(!offered(lens("wide", raw: true, .turnedOff)))
        #expect(!offered())
        let shown = SettingsSearch.Availability(offersDistortionCorrection: true)
        #expect(shown.offers(.distortionCorrection))
        #expect(!SettingsSearch.Availability().offers(.distortionCorrection))
        for word in ["Distortion Correction", "lens correction", "barrel", "wide angle"] {
            #expect(SettingsSearch.settings(matching: word, availability: shown).contains(.distortionCorrection), "\(word)")
        }
        #expect(SettingsSearch.place(of: .distortionCorrection) == "Camera")
        #expect(SettingsID.distortionCorrection.page == nil)
        #expect(SettingsID.distortionCorrection.group == .camera)
        #expect(String(localized: SettingsText.title(of: .distortionCorrection)) == "Distortion Correction")
    }

    @Test func placesNameTheGroupAndThePage() {
        #expect(SettingsSearch.place(of: .detailsLocation) == "Privacy › Details in Each File")
        #expect(SettingsSearch.place(of: .details) == "Privacy")
        #expect(SettingsSearch.place(of: .factoryDefaults) == "Presets")
        #expect(SettingsSearch.place(of: .presets) == "Settings")
        #expect(SettingsSearch.spokenPlace(of: .detailsLocation) == "Privacy, Details in Each File")
        #expect(SettingsSearch.spokenPlace(of: .factoryDefaults) == "Presets")
        #expect(SettingsSearch.spokenPlace(of: .nightMode) == "Screen")
        #expect(SettingsSearch.place(of: .keepNightModeAfterAstro) == "Screen")
        #expect(SettingsText.spokenResult("Location", "Privacy, Details in Each File") == "Location, in Privacy, Details in Each File")
    }

    @Test func overlayValueNamesWhatIsOn() {
        var options = OverlayOptions()
        #expect(OverlaySettingsView.onNames(of: options).isEmpty)
        options.showsGrid = true
        options.showsLiveReadout = true
        #expect(OverlaySettingsView.onNames(of: options).map { String(localized: $0) } == ["Grid", "Live Camera Readout"])
        options.showsLevel = true
        options.showsFocusPeaking = true
        options.showsHistogram = true
        #expect(OverlaySettingsView.onNames(of: options).count == 5)
        options.showsWaveform = true
        options.showsVectorscope = true
        #expect(OverlaySettingsView.onNames(of: options).map { String(localized: $0) }.dropFirst(4).prefix(2) == ["Waveform", "Vectorscope"])
    }

    /// Waveform, Waveform Style and Vectorscope (issue #417) are found on Viewfinder Overlays, by
    /// their names and by words that aren't on screen.
    @Test func theScopesAreFoundOnViewfinderOverlays() {
        func found(_ word: String) -> [SettingsID] {
            SettingsSearch.settings(matching: word, availability: SettingsSearch.Availability())
        }
        #expect(found("Waveform").contains(.overlaysWaveform) && found("Waveform").contains(.overlaysWaveformStyle))
        #expect(found("Vectorscope").contains(.overlaysVectorscope))
        #expect(found("scope").contains(.overlaysWaveform) && found("scope").contains(.overlaysVectorscope))
        #expect(found("parade").contains(.overlaysWaveformStyle))
        #expect(found("saturation").contains(.overlaysVectorscope))
        for id in [SettingsID.overlaysWaveform, .overlaysWaveformStyle, .overlaysVectorscope] {
            #expect(SettingsSearch.place(of: id) == "Screen › Viewfinder Overlays", "\(id)")
            #expect(id.navigationPath == [.overlays], "\(id)")
            #expect(id.scrollTarget == id, "\(id)")
        }
    }

    /// The guide is Quick Start (issue #237): "how to use", its 1.0 name, still finds it, as do
    /// "guide" and "tour", and the result shows the new name; the old name is no keyword of any
    /// other row's title.
    @Test func howToUseFindsQuickStart() {
        for availability in [SettingsSearch.Availability(), SettingsSearch.Availability(offersHelp: true)] {
            for query in ["how to use", "guide", "tour", "quick start"] {
                #expect(SettingsSearch.settings(matching: query, availability: availability).contains(.howToUse), "\(query)")
            }
        }
        #expect(String(localized: SettingsText.title(of: .howToUse)) == "Quick Start")
        let keywords = SettingsSearch.keywords(from: String(localized: SettingsText.keywords(of: .howToUse)!))
        #expect(keywords.prefix(3) == ["how to use", "guide", "tour"])
        #expect(!SettingsSearch.searchable.contains { String(localized: SettingsText.title(of: $0)).contains("nope.") })
    }

    /// "tutorial" also finds Quick Start, and choosing the result ends the search and scrolls
    /// the Settings list to the row (moved from the UI test `testSettingsSearchFindsHowToUse`,
    /// issue #273).
    @Test func tutorialFindsQuickStartAndTheResultShowsItsRow() {
        for query in ["how to use", "tutorial"] {
            #expect(SettingsSearch.settings(matching: query, availability: .init()).contains(.howToUse), "\(query)")
        }
        let navigation = SettingsNavigation()
        navigation.searchText = "tutorial"
        navigation.openSearchResult(.howToUse)
        #expect(navigation.path.isEmpty)
        #expect(navigation.searchText.isEmpty)
        #expect(navigation.scrollTarget == .howToUse)
    }

    /// The Help row's place and keywords (`docs/design/manual-1.1.md`, 6.1 and 20.2, R29). Search
    /// doesn't list it until the row is drawn in More.
    @Test func theHelpRowHasItsKeywordsAndIsListedWhereHelpIsOffered() throws {
        #expect(SettingsID.help.rawValue == "settings.help")
        let order = SettingsID.allCases
        let help = try #require(order.firstIndex(of: .help))
        #expect(order[help - 1] == .howToUse, "directly under Quick Start")
        #expect(SettingsID.help.page == nil)
        #expect(SettingsID.help.group == .more)
        #expect(SettingsID.help.navigationPath.isEmpty)
        #expect(SettingsID.help.scrollTarget == .help)
        #expect(SettingsSearch.place(of: .help) == "More")
        #expect(String(localized: SettingsText.title(of: .help)) == "Help")
        // Only where Settings shows the row: not in the Lock Screen camera, and not in Help's own
        // search, which leaves Help out (docs/design/manual-1.1.md, 20.3).
        #expect(!SettingsSearch.Availability().offers(.help))
        #expect(SettingsSearch.Availability(offersHelp: true).offers(.help))
        let keywords = SettingsSearch.keywords(from: String(localized: try #require(SettingsText.keywords(of: .help))))
        #expect(keywords == ["manual", "user guide", "instructions", "how to", "help", "questions"])
        // Each keyword, and the title, finds the row by the search's own matching.
        for word in keywords + ["Help"] {
            #expect(
                SettingsSearch.matches(SettingsSearch.words(of: word), title: "Help", keywords: keywords, requiresAll: true),
                "\(word)")
        }
        #expect(SettingsSearch.searchable.contains(.help))
        #expect(SettingsSearch.settings(matching: "manual", availability: .init(offersHelp: true)).contains(.help))
        #expect(!SettingsSearch.settings(matching: "manual", availability: .init()).contains(.help))
    }

    @Test func helpIsPushedAboveTheSettingsPages() {
        let navigation = SettingsNavigation()
        navigation.path = [.formats]
        navigation.pushHelpTopic("shoot-raw", from: "settings.formats")
        #expect(navigation.stack.count == 2)
        #expect(navigation.path == [.formats], "the Settings pages stay under Help")
        navigation.pushHelpHome(search: "raw")
        #expect(navigation.stack.count == 3)
        // Back pops Help first, then the page.
        var popped = navigation.stack
        popped.removeLast(2)
        navigation.stackChanged(to: popped)
        #expect(navigation.path == [.formats])
        popped.removeLast()
        navigation.stackChanged(to: popped)
        #expect(navigation.path.isEmpty)
        #expect(navigation.stack.isEmpty)
        // Opening a setting closes Help: the stack is the setting's pages again.
        navigation.pushHelpHome()
        navigation.open(.detailsLocation)
        #expect(navigation.path == [.details])
        #expect(navigation.stack.count == 1)
        // The Help row opens Help's home page above the list; a search stays, for Back.
        navigation.searchText = "manual"
        navigation.openSearchResult(.help)
        #expect(navigation.path.isEmpty)
        #expect(navigation.stack.count == 1)
        #expect(navigation.searchText == "manual")
        #expect(navigation.scrollTarget == nil)
        navigation.open(.help)
        #expect(navigation.searchText.isEmpty)
        #expect(navigation.stack.count == 1)
        navigation.reset()
        #expect(navigation.stack.isEmpty)
    }

    /// Item 42 of the 1.1 bug list: the preset name page is a value of Settings' stack, above
    /// Presets, and its typed name is kept outside the page until the page closes.
    @Test func thePresetNamePageAndItsTypedNameStayInTheStack() {
        let navigation = SettingsNavigation()
        navigation.path = [.presets]
        navigation.presetNameDraft = "Old"
        navigation.pushPresetName(editing: nil)
        #expect(navigation.stack.count == 2)
        #expect(navigation.path == [.presets])
        #expect(navigation.presetNameDraft == nil, "a pushed name page starts empty")
        navigation.presetNameDraft = "Astro"
        // A new stack of the same length, as a new presentation reads it, keeps the name.
        navigation.stackChanged(to: navigation.stack)
        #expect(navigation.presetNameDraft == "Astro")
        // Back to Presets closes the page and drops its name.
        var popped = navigation.stack
        popped.removeLast()
        navigation.stackChanged(to: popped)
        #expect(navigation.path == [.presets])
        #expect(navigation.presetNameDraft == nil)
        // A name written after the page closed, then Save Preset pushed by its link: the new page
        // starts empty.
        navigation.presetNameDraft = "Late"
        var pushed = navigation.stack
        pushed.append(PresetNamePage(editing: nil))
        navigation.stackChanged(to: pushed)
        #expect(navigation.presetNameDraft == nil)
        // Rename Preset, then a setting opened elsewhere: the page and its name go.
        let id = UUID()
        navigation.pushPresetName(editing: id)
        navigation.presetNameDraft = "Night"
        navigation.open(.formats)
        #expect(navigation.stack.count == 1)
        #expect(navigation.presetNameDraft == nil)
        // Settings closed: the same.
        navigation.path = [.presets]
        navigation.pushPresetName(editing: id)
        navigation.presetNameDraft = "Night"
        navigation.reset()
        #expect(navigation.stack.isEmpty)
        #expect(navigation.presetNameDraft == nil)
        #expect(PresetNamePage(editing: id) == PresetNamePage(editing: id))
        #expect(PresetNamePage(editing: nil) != PresetNamePage(editing: id))
    }

    @Test func signatureRowIsInformationWhenSigningIsOff() {
        #expect(PhotoDetailsSections.signatureSymbol(.signed) == "checkmark.seal.fill")
        #expect(PhotoDetailsSections.signatureSymbol(.unsigned(.turnedOff)) == "info.circle")
        for reason in [SignatureStatus.UnsignedReason.unavailable, .failed, .signedFileFailedCheck] {
            #expect(PhotoDetailsSections.signatureSymbol(.unsigned(reason)) == "exclamationmark.triangle.fill")
        }
    }
}
