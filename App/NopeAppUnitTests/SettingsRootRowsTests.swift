import Foundation
import Testing

@testable import NopeUI

/// The groups and rows of the Settings list, in order (`App/NopeUI/Logic/SettingsRootRows.swift`;
/// issue #273, which moved the UI test `testSettingsRootRowsDoNotChange` here).
struct SettingsRootRowsTests {
    /// The availability with every row offered.
    static var everything: SettingsSearch.Availability {
        SettingsSearch.Availability(
            hasPresets: true, offersPhotoSize: true, hasFrontCamera: true, offersLocation: true, offersProcessedMarker: true,
            offersDistortionCorrection: true, offersLiveActivity: true, offersAstro: true, offersKeepScreenOn: true,
            offersPinch: true, offersAssistantAccessPage: true, offersRateOrReview: true, offersHelp: true,
            offersShutterSoundRow: true, offersLastPhotoOpens: true, offersLightMeter: true, offersPictureStyles: true,
            offersVideo: true, hasVideoFormat: true, offersVideoStabilization: true, offersSlowMotion: true, offersVideoPictureStyles: true,
            offersNormalContrast: true, offersFlickerHint: true, offersCleanMonitor: true, offersDrives: true, offersPhotoDrives: true, offersReservedStorage: true,
            offersFinishSaving: true, offersWatchHaptics: true, offersVideoSmoothFocus: true,
            offersOpticalStabilization: true, offersCameraControl: true, offersTooCloseHint: true,
            offersLensFocalLengths: true)
    }

    /// The availability with no row offered that can be left out.
    static var nothing: SettingsSearch.Availability {
        SettingsSearch.Availability(
            hasPresets: false, offersPhotoSize: false, hasFrontCamera: false, offersLocation: false,
            offersProcessedMarker: false, offersDistortionCorrection: false, offersLiveActivity: false, offersAstro: false,
            offersKeepScreenOn: false, offersPinch: false, offersAssistantAccessPage: false, offersRateOrReview: false,
            offersHelp: false, offersShutterSoundRow: false, offersLastPhotoOpens: false, offersLightMeter: false,
            offersPictureStyles: false)
    }

    /// The rows of every group, in the list's order.
    ///
    /// - Parameter availability: What the device and screen offer.
    /// - Returns: The rows, from the top of the list.
    static func rows(_ availability: SettingsSearch.Availability) -> [SettingsID] {
        SettingsRootRows.groups(availability: availability).flatMap(\.rows)
    }

    /// The rows the UI test checked on the Simulator's camera (`denied`), in order: each one
    /// shown, each below the one before.
    static let checkedOnTheSimulator: [SettingsID] = [
        .presets, .formats, .allPhotoSettings,
        .details, .signEachPhoto, .whenSharing, .assistantAccess, .focusOnFaces, .lockControls,
        .startInCleanView, .overlays, .nightMode, .redViewfinder,
        .keepScreenOn, .dimAfter, .howToUse, .accessibility, .honesty, .about,
    ]

    @Test("With everything offered, every row in its group, in order")
    func everyRowInOrder() {
        let groups = SettingsRootRows.groups(availability: Self.everything)
        #expect(groups.map(\.header) == [nil, .photos, .video, .privacy, .camera, .screen, .lightMeter, .more])
        #expect(Self.rows(Self.everything) == [
            .presets, .pictureStyles,
            .formats, .savePhotosTo, .allPhotoSettings,
            .videoFormat, .videoRecordTo, .video,
            .details, .signEachPhoto, .whenSharing, .assistantAccess,
            .focusOnFaces, .cameraModes, .pinch, .cameraControl, .manualControls, .lockControls, .distortionCorrection,
            .startInCleanView, .lastPhotoOpens, .overlays, .overlayOpacity, .tooCloseHint, .lensButtonsInMillimeters, .nightMode,
            .keepNightModeAfterAstro, .redViewfinder, .keepScreenOn, .dimAfter,
            .matchYourMeter,
            .howToUse, .help, .accessibility, .honesty, .about,
        ])
        #expect(groups == SettingsRootRows.all)
    }

    @Test("The default availability shows the rows the UI test checked, in its order")
    func theSimulatorsRowsInOrder() {
        let shown = Self.rows(SettingsSearch.Availability())
        let checked = shown.filter { Self.checkedOnTheSimulator.contains($0) }
        #expect(checked == Self.checkedOnTheSimulator)
    }

    @Test("With nothing offered, only the rows every device has, and the Presets group is left out")
    func theRowsEveryDeviceHas() {
        let groups = SettingsRootRows.groups(availability: Self.nothing)
        #expect(groups.map(\.header) == [.photos, .privacy, .camera, .screen, .more])
        #expect(Self.rows(Self.nothing) == [
            .formats, .allPhotoSettings,
            .details, .signEachPhoto, .whenSharing, .assistantAccess,
            .focusOnFaces, .lockControls,
            .startInCleanView, .overlays, .overlayOpacity, .nightMode, .redViewfinder,
            .howToUse, .accessibility, .honesty, .about,
        ])
        #expect(SettingsRootRows.rows(in: nil, availability: Self.nothing) == [])
    }

    @Test("Assistant Access is shown read only where its page can't be opened")
    func assistantAccessWithoutItsPage() {
        var lockScreen = Self.everything
        lockScreen.offersAssistantAccessPage = false
        #expect(SettingsRootRows.rows(in: .privacy, availability: lockScreen).last == .assistantAccess)
    }

    @Test("Video has a group of its own directly below Photos: Format, Save To, then All Video Settings")
    func videoHasItsOwnGroup() throws {
        let groups = SettingsRootRows.groups(availability: Self.everything)
        let video = try #require(groups.firstIndex { $0.header == .video })
        #expect(groups[video].rows == [.videoFormat, .videoRecordTo, .video])
        #expect(groups[video - 1].header == .photos)
        #expect(groups[video + 1].header == .privacy)
        #expect(SettingsRootRows.rows(in: .video, availability: Self.everything) == [.videoFormat, .videoRecordTo, .video])
        // Save To is only for a device that can record to a drive (issue #251).
        var withoutDrives = Self.everything
        withoutDrives.offersDrives = false
        #expect(SettingsRootRows.rows(in: .video, availability: withoutDrives) == [.videoFormat, .video])
        // Presets and LUTs, which are for photos and videos alike, are under no header.
        #expect(SettingsRootRows.rows(in: nil, availability: Self.everything) == [.presets, .pictureStyles])
        var withoutPresets = Self.everything
        withoutPresets.hasPresets = false
        #expect(SettingsRootRows.rows(in: nil, availability: withoutPresets) == [.pictureStyles])
        #expect(SettingsRootRows.groups(availability: withoutPresets).first?.header == nil)
        // LUTs is on the list itself, and its rows on its page; no row is a photo setting in Video Only.
        #expect(SettingsSearch.place(of: .pictureStyles) == SettingsText.settingsList)
        #expect(SettingsSearch.place(of: .toneCurveWithStyles) == "LUTs")
        #expect(SettingsSearch.spokenPlace(of: .importPictureStyles) == "LUTs")
        #expect(SettingsSearch.offerToName(for: [.pictureStyles, .pictureStyleInUse], offer: .videoOnly) == nil)
        var withoutVideo = Self.everything
        withoutVideo.offersVideo = false
        #expect(SettingsRootRows.rows(in: .video, availability: withoutVideo) == [])
        #expect(!SettingsRootRows.groups(availability: withoutVideo).contains { $0.header == .video })
    }

    @Test("Voice Control tells the two Format rows and the two Save To rows apart")
    func rowsWithTheSameTitleHaveASpokenNameOfTheirOwn() {
        /// The names Voice Control knows a page's row by.
        func names(_ page: SettingsPage) -> [String] {
            SettingsText.voiceControlNames(of: page).map { String(localized: $0) }
        }
        #expect(names(.formats) == ["Photo Format", "Format"])
        #expect(names(.videoFormat) == ["Video Format", "Format"])
        #expect(names(.savePhotosTo) == ["Save Photos To", "Save To"])
        #expect(names(.videoRecordTo) == ["Save Videos To", "Save To"])
        // Every other row is known by its title alone, and no two rows of the list that open a page share their first name.
        let others = SettingsPage.allCases.filter { ![.formats, .videoFormat, .savePhotosTo, .videoRecordTo].contains($0) }
        for page in others {
            #expect(names(page) == [String(localized: SettingsText.rowTitle(of: page))], "\(page)")
        }
        let listed = SettingsRootRows.all.flatMap(\.rows).compactMap { SettingsPage(rawValue: $0.rawValue) }.compactMap { names($0).first }
        #expect(Set(listed).count == listed.count, "\(listed)")
    }

    @Test("The heading and the page say Video, and the last row under the heading says All Video Settings")
    func theVideoRowSaysWhatItOpens() {
        #expect(String(localized: SettingsText.title(of: .video)) == "Video")
        #expect(String(localized: SettingsText.rowTitle(of: .video)) == "All Video Settings")
        // Every other row that opens a page has the page's name.
        for page in SettingsPage.allCases where page != .video {
            #expect(String(localized: SettingsText.rowTitle(of: page)) == String(localized: SettingsText.title(of: page.id)), "\(page)")
        }
        // Search says where a row is: in the Video group, or on the page its last row opens.
        #expect(SettingsSearch.place(of: .video) == "Video")
        #expect(SettingsSearch.place(of: .videoFormat) == "Video")
        #expect(SettingsSearch.place(of: .videoRecordTo) == "Video")
        #expect(SettingsSearch.place(of: .videoStabilization) == "Video › All Video Settings")
        #expect(SettingsSearch.spokenPlace(of: .videoStabilization) == SettingsText.spokenPath("Video", "All Video Settings"))
        #expect(SettingsSearch.place(of: .videoFrameRate) == "Video › Format")
        #expect(SettingsSearch.spokenPlace(of: .videoFrameRate) == SettingsText.spokenPath("Video", "Format"))
    }

    @Test("Photos has the same shape: its rows used most, then All Photo Settings with the rest")
    func photosEndsWithAllPhotoSettings() {
        #expect(SettingsRootRows.rows(in: .photos, availability: Self.everything) == [.formats, .savePhotosTo, .allPhotoSettings])
        #expect(
            SettingsRootRows.allPhotoSettings(availability: Self.everything) == [
                [.copies, .photoSize, .mirrorFrontCamera],
                [.shootingModes, .shutterSound, .opticalStabilization, .fastShutter],
                [.showProcessedMarker, .showNoRAWOnLensButtons, .showSteadyHint, .liveActivity],
                [.cleanViewScopes, .cleanViewGuides],
            ])
        // HEIF and JPEG Copies, Shooting Modes, Fast Shutter, Show Steady Hint and what stays in clean
        // view are on every device.
        #expect(
            SettingsRootRows.allPhotoSettings(availability: Self.nothing)
                == [[.copies], [.shootingModes, .fastShutter], [.showSteadyHint], SettingsRootRows.cleanView])
        var withoutLiveActivity = Self.everything
        withoutLiveActivity.offersLiveActivity = false
        #expect(SettingsRootRows.allPhotoSettings(availability: withoutLiveActivity)[2] == [.showProcessedMarker, .showNoRAWOnLensButtons, .showSteadyHint])
        // The rows that were in the Screen group are found on the page.
        for row in [SettingsID.showProcessedMarker, .showNoRAWOnLensButtons, .showSteadyHint, .liveActivity, .cleanViewScopes, .cleanViewGuides] {
            #expect(row.navigationPath == [.allPhotoSettings], "\(row)")
            #expect(row.scrollTarget == row, "\(row)")
            #expect(SettingsSearch.place(of: row) == "Photos › All Photo Settings", "\(row)")
        }
        #expect(SettingsRootRows.allPhotoSettings == SettingsRootRows.allPhotoSettingsSections.flatMap { $0 })
        // A page opened from the page: Back goes to All Photo Settings.
        #expect(SettingsID.fastShutter.navigationPath == [.allPhotoSettings, .fastShutter])
        #expect(SettingsSearch.place(of: .fastShutter) == "Photos › All Photo Settings")
        #expect(SettingsID.opticalStabilization.navigationPath == [.allPhotoSettings])
        // The page holds exactly the rows search places on it.
        #expect(Set(SettingsRootRows.allPhotoSettings) == Set(SettingsID.allCases.filter { $0.page == .allPhotoSettings }))
        #expect(String(localized: SettingsText.title(of: .allPhotoSettings)) == "All Photo Settings")
        #expect(SettingsID.allPhotoSettings.navigationPath == [.allPhotoSettings])
        #expect(SettingsID.allPhotoSettings.scrollTarget == nil)
        #expect(SettingsSearch.place(of: .allPhotoSettings) == "Photos")
        #expect(SettingsSearch.place(of: .photoSize) == "Photos › All Photo Settings")
        // Pages opened from the page: Back goes to All Photo Settings, then to the list.
        #expect(SettingsID.photoSize.navigationPath == [.allPhotoSettings, .photoSize])
        #expect(SettingsID.photoSize.scrollTarget == nil)
        #expect(SettingsID.copies.navigationPath == [.allPhotoSettings, .copies])
        #expect(SettingsID.colorSpace.navigationPath == [.allPhotoSettings, .copies])
        #expect(SettingsSearch.place(of: .colorSpace) == "Photos › HEIF and JPEG Copies")
    }

    @Test("The Camera group has only the rows photos and videos both use; the rows only photos use are on All Photo Settings")
    func theCameraGroupsRows() {
        let rows = SettingsRootRows.rows(in: .camera, availability: Self.everything)
        #expect(rows == [.focusOnFaces, .cameraModes, .pinch, .cameraControl, .manualControls, .lockControls, .distortionCorrection])
        // Search treats no row of the group as a photo setting in Video Only, and every row of
        // All Photo Settings as one.
        for row in rows {
            #expect(SettingsSearch.offerToName(for: [row], offer: .videoOnly) == nil, "\(row)")
            #expect(row.group == .camera, "\(row)")
        }
        for row in SettingsRootRows.allPhotoSettings {
            #expect(SettingsSearch.offerToName(for: [row], offer: .videoOnly) == .videoOnly, "\(row)")
            #expect(row.group == .photos, "\(row)")
        }
    }

    @Test("Each row that comes and goes follows only what the device or screen offers")
    func eachOptionalRowFollowsItsAvailability() {
        let cases: [(WritableKeyPath<SettingsSearch.Availability, Bool>, [SettingsID])] = [
            (\.hasPresets, [.presets]),
            // Rows of the All Photo Settings page since 2026-12-28.
            (\.offersPhotoSize, []),
            (\.hasFrontCamera, []),
            (\.offersDistortionCorrection, [.distortionCorrection]),
            (\.offersPinch, [.pinch]),
            (\.offersShutterSoundRow, []),
            (\.offersLastPhotoOpens, [.lastPhotoOpens]),
            (\.offersPictureStyles, [.pictureStyles]),
            (\.offersLightMeter, [.matchYourMeter]),
            (\.offersPhotoDrives, [.savePhotosTo]),
            (\.offersVideo, [.cameraModes, .videoFormat, .videoRecordTo, .video]),
            (\.offersProcessedMarker, []),
            (\.offersAstro, [.keepNightModeAfterAstro]),
            (\.offersKeepScreenOn, [.keepScreenOn, .dimAfter]),
            (\.offersLiveActivity, []),
            (\.offersHelp, [.help]),
            // Not rows of the list: they decide rows on pages, and the Assistant Access row stays.
            (\.offersLocation, []),
            (\.offersRateOrReview, []),
            (\.offersAssistantAccessPage, []),
            (\.hasPictureStyles, []),
            (\.hasVideoFormat, []),
            (\.offersVideoStabilization, []),
            (\.offersSlowMotion, []),
            (\.offersVideoPictureStyles, []),
            (\.offersNormalContrast, []),
            (\.offersFlickerHint, []),
            (\.offersCleanMonitor, []),
            (\.offersDrives, [.videoRecordTo]),
            (\.offersReservedStorage, []),
            (\.offersFinishSaving, []),
            (\.offersWatchHaptics, []),
            (\.offersVideoSmoothFocus, []),
            (\.offersOpticalStabilization, []),
            (\.offersCameraControl, [.cameraControl]),
            (\.offersTooCloseHint, [.tooCloseHint]),
            (\.offersLensFocalLengths, [.lensButtonsInMillimeters]),
        ]
        let all = Self.rows(Self.everything)
        for (flag, leaving) in cases {
            var availability = Self.everything
            availability[keyPath: flag] = false
            #expect(Self.rows(availability) == all.filter { !leaving.contains($0) }, "\(flag)")
        }
    }

    @Test("The rows depend on what the device and screen offer, never on a setting")
    func noSettingChangesTheRows() {
        // The rows are a function of the availability alone (``SettingsRootRows/groups(availability:)``),
        // so a switch such as Night Mode or Sign Each File can't make a row appear or disappear.
        // The availability holds only what the device and screen offer.
        let names = Mirror(reflecting: SettingsSearch.Availability()).children.compactMap(\.label)
        #expect(!names.isEmpty)
        for name in names {
            #expect(name.hasPrefix("has") || name.hasPrefix("offers"), "\(name)")
        }
    }

    @Test("Only rows of the list itself: nothing from a page, and no Manual Controls switch")
    func onlyTheListsOwnRows() {
        let rows = Self.rows(Self.everything)
        #expect(Set(rows).count == rows.count)
        for row in rows {
            #expect(row.page == nil, "\(row) belongs to a page")
        }
        // The master switch is only on Details in Each File; Manual Controls left Settings
        // (issue #77) and has no identifier there.
        #expect(!rows.contains(.detailsRemoveAll))
        #expect(!SettingsID.allCases.contains { $0.rawValue.localizedCaseInsensitiveContains("manualControls") })
    }

    @Test("Every row search places on the Settings list is a row of the list")
    func everyListRowIsDrawn() {
        let headers: Set<SettingsID> = [.photos, .privacy, .camera, .screen, .lightMeter, .more]
        let onTheList = SettingsID.allCases.filter { $0.page == nil && !headers.contains($0) }
        #expect(Set(onTheList) == Set(Self.rows(Self.everything)))
        #expect(SettingsRootRows.all.compactMap(\.header) == [.photos, .video, .privacy, .camera, .screen, .lightMeter, .more])
    }
}
