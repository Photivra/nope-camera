import Foundation
import NopeCore
import SwiftUI
import Testing
import UIKit

@testable import NopeUI

/// Settings › Video: its groups, its rows and what search says about them (issue #22;
/// docs/design/release-1.3-ux.md, section 6).
@MainActor
struct VideoSettingsRowsTests {
    /// The choices of a lens with one format.
    static func choices(
        _ format: VideoFormat = .standard, storage: VideoFormatOption.StorageNeed = .any, levels: [VideoStabilization] = [.standard], rates: [VideoFrameRate] = [30]
    ) -> VideoChoices {
        let option = VideoFormatOption(
            format: format, resolution: .uhd4K, dimensions: PhotoDimensions(width: 3840, height: 2160), frameRates: rates,
            stabilization: Dictionary(uniqueKeysWithValues: levels.map { ($0, rates) }), storageNeed: storage)
        return VideoChoices(
            settings: .neutral, options: [option], app: VideoConfig.options, hasDrive: false, microphoneIsAllowed: true)
    }

    /// The rows shown, by group.
    static func shown(_ choices: VideoChoices?) -> [[SettingsID]] {
        let availability = SettingsSearch.Availability().withVideo(choices, canPairAppleWatch: true)
        return VideoSettingsRows.groups(availability: availability)
            .map { VideoSettingsRows.rows(in: $0, availability: availability) }
    }

    @Test func everyRowInItsGroupInOrder() {
        #expect(
            Self.shown(Self.choices()) == [
                [.videoStabilization, .videoAlsoSaveUnmodified, .videoTimecode],
                [.videoKeepShutterAngle, .videoLockExposureAndWhiteBalance],
                [.videoSound, .videoMicrophone, .videoUncompressedSound, .videoSoundProcessing, .videoMonitoring],
                [.videoFinishSavingWhileLocked],
                [.videoTimeLapse, .videoPhotoWhileRecording],
                [.videoFrameGuides, .videoSafeArea, .videoFalseColor, .videoShowTimecode, .videoShowShutterAngle],
                [.videoCleanViewScopes, .videoCleanViewGuides],
                [.videoRedFrame, .videoThemeColor, .videoTooBrightHint], [.videoWatchHaptics],
            ])
    }

    @Test func aRowTheFormatDoesNotHaveIsHidden() {
        #expect(
            Self.shown(Self.choices(levels: [])).first
                == [.videoAlsoSaveUnmodified, .videoTimecode])
        // Nothing to record without a drive: the formats still say so.
        #expect(Self.shown(Self.choices(.proResRAW, storage: .externalDrive)).first == [.videoTimecode])
    }

    /// Frame Rate is on the Format page, under the formats (the maintainer's decision of 2026-12-28),
    /// where the lens records something; no row of the Video page repeats it, and no row chooses a size.
    @Test func frameRateIsOnTheFormatPage() {
        let recording = SettingsSearch.Availability().withVideo(Self.choices(), canPairAppleWatch: true)
        #expect(VideoSettingsRows.formatPageRows == [.videoFrameRate])
        #expect(VideoSettingsRows.formatPageRows(availability: recording) == [.videoFrameRate])
        let nothing = SettingsSearch.Availability()
            .withVideo(Self.choices(.proResRAW, storage: .externalDrive), canPairAppleWatch: true)
        #expect(VideoSettingsRows.formatPageRows(availability: nothing).isEmpty)
        #expect(!Self.shown(Self.choices()).joined().contains(.videoFrameRate))
        #expect(!SettingsID.allCases.contains { $0.rawValue == "settings.video.resolution" })
    }

    /// The line under Stabilization speaks of the Cinematic levels only where one can be chosen.
    @Test func theStabilizationLineFollowsTheLevels() {
        let only = VideoSettingsText.stabilizationExplanation(for: Self.choices().stabilizationLevels)
        let more = VideoSettingsText.stabilizationExplanation(for: Self.choices(levels: [.standard, .cinematicExtended]).stabilizationLevels)
        #expect(String(localized: only) == "Crops and steadies each frame. This is processing.")
        #expect(
            String(localized: more)
                == "Crops and steadies each frame. This is processing. The Cinematic levels crop more than Standard.")
    }

    /// Keep Shutter Angle is on the Video page, and search opens it there.
    @Test func keepShutterAngleIsOnTheVideoPage() {
        #expect(SettingsID.videoKeepShutterAngle.navigationPath == [.video])
        #expect(SettingsID.videoKeepShutterAngle.scrollTarget == .videoKeepShutterAngle)
        #expect(SettingsSearch.place(of: .videoKeepShutterAngle) == "Video › All Video Settings")
    }

    /// Also Save Unmodified is for a format that takes a LUT, in an app that offers them (issue #362).
    @Test func alsoSaveUnmodifiedIsOfferedWithLUTs() {
        for (format, offersLUTs, isShown) in [
            (VideoFormat.standard, true, true), (.standard, false, false), (.standardProResLT, true, true), (.appleLogProRes422, true, false),
            (.proResRAW, true, false),
        ] {
            var base = SettingsSearch.Availability()
            base.offersPictureStyles = offersLUTs
            let video = base.withVideo(Self.choices(format), canPairAppleWatch: true)
            #expect(VideoSettingsRows.rows(in: .whatIsRecorded, availability: video).contains(.videoAlsoSaveUnmodified) == isShown)
            #expect(SettingsSearch.settings(matching: "original", availability: video).contains(.videoAlsoSaveUnmodified) == isShown)
        }
        #expect(SettingsID.videoAlsoSaveUnmodified.scrollTarget == .videoAlsoSaveUnmodified)
    }

    /// Each picture says what its formats are for; both Log curves say the same.
    @Test func everyPictureSaysWhatItIsFor() {
        let lines = VideoFormat.Picture.allCases.map { String(localized: VideoSettingsText.explanation(of: $0)) }
        #expect(
            lines == [
                "The sensor's data, for an editor to develop. Very large files.",
                "For color grading. ProRes 422 HQ keeps the most detail. Each one after it makes smaller files and keeps less.",
                "For color grading. ProRes 422 HQ keeps the most detail. Each one after it makes smaller files and keeps less.",
                "The least processed standard video this device records.",
            ])
    }

    /// A format's row says about how large its files are, in the units of the person's region.
    @Test func aFormatSaysAboutHowLargeItsFilesAre() {
        let english = Locale(identifier: "en_US")
        #expect(VideoSettingsText.size(bytesPerMinute: 6_630_000_000, locale: english) == "About 6.63 GB a minute")
        #expect(VideoSettingsText.size(bytesPerMinute: 750_000_000, locale: english) == "About 750 MB a minute")
    }

    // MARK: - The Format page's groups

    /// The formats of a lens, as Settings lists them.
    private static func formatChoices(_ formats: [VideoFormat], hasDrive: Bool = true) -> [VideoChoices.FormatChoice] {
        var settings = VideoSettings.neutral
        settings.frameRate = 30
        let options = formats.map {
            VideoFormatOption(
                format: $0, resolution: .uhd4K, dimensions: PhotoDimensions(width: 3840, height: 2160), frameRates: [30],
                storageNeed: $0.isRAW ? .externalDrive : .any)
        }
        return VideoChoices(
            settings: settings, options: options, app: VideoConfig.options, hasDrive: hasDrive, microphoneIsAllowed: true
        ).formats
    }

    /// One group for each picture the lens records, the least processed first, with the codecs the app offers in order.
    @Test func theFormatsAreGroupedByPicture() {
        let sections = VideoFormatSections.sections(of: Self.formatChoices(VideoFormat.allCases))
        #expect(sections.map(\.picture) == [.raw, .appleLog2, .appleLog, .standard])
        #expect(sections.map(\.id) == sections.map(\.picture))
        #expect(sections.map { $0.choices.map(\.format) } == VideoFormat.Picture.allCases.map { VideoFormat.formats(with: $0).filter(VideoControlsTests.offeredFormats.contains) })
        let some = VideoFormatSections.sections(of: Self.formatChoices([.standard, .appleLogProResLT, .appleLogProRes]))
        #expect(some.map(\.picture) == [.appleLog, .standard])
        #expect(some.first?.choices.map(\.format) == [.appleLogProRes, .appleLogProResLT])
        #expect(VideoFormatSections.sections(of: []).isEmpty)
    }

    /// A minute of each ProRes codec in 4K at 30 fps, from Apple's table; a format that can't be
    /// recorded now has no size.
    @Test func eachFormatHasItsBytesAMinute() throws {
        let choices = Self.formatChoices([.appleLogProRes, .appleLogProRes422, .appleLogProResLT, .standard])
        let megabytes = choices.map { VideoFormatSections.bytesPerMinute(of: $0).map { ($0 + 500_000) / 1_000_000 } }
        // 884, 589 and 410 Mbit/s at 29.97 fps, at 30 fps, for 60 seconds; HEVC at the app's 100 Mbit/s.
        #expect(megabytes == [6_637, 4_422, 3_078, 750])
        let raw = try #require(Self.formatChoices([.proResRAW, .standard], hasDrive: false).first)
        #expect(raw.needsDrive && VideoFormatSections.bytesPerMinute(of: raw) == nil)
        #expect(VideoFormatSections.secondsPerMinute == 60)
    }

    /// Slow Motion Playback is offered with a rate above 60 fps, whichever rate is chosen.
    @Test func slowMotionPlaybackNeedsAHighFrameRate() {
        for (rates, isShown) in [([30, .fps59_94, 60], false), ([30, 120], true)] as [([VideoFrameRate], Bool)] {
            let video = SettingsSearch.Availability().withVideo(Self.choices(rates: rates), canPairAppleWatch: true)
            #expect(VideoSettingsRows.rows(in: .otherWays, availability: video).contains(.videoSlowMotionPlayback) == isShown)
            #expect(SettingsSearch.settings(matching: "slo-mo", availability: video).contains(.videoSlowMotionPlayback) == isShown)
        }
        #expect(!SettingsSearch.Availability().withVideo(nil, canPairAppleWatch: true).offers(.videoSlowMotionPlayback))
        #expect(SettingsID.videoSlowMotionPlayback.scrollTarget == .videoSlowMotionPlayback)
        let names = VideoSettings.SlowMotionPlayback.allCases.map(VideoSettingsText.name(of:))
        #expect(names == ["At the Rate Recorded", "Marked as Slow Motion"])
    }

    /// Photo While Recording is one of the other ways to shoot, and says why none can be taken.
    @Test func photoWhileRecordingSaysWhyThereIsNone() throws {
        let video = SettingsSearch.Availability().withVideo(Self.choices(), canPairAppleWatch: true)
        for word in ["still", "HEIF"] {
            #expect(SettingsSearch.settings(matching: word, availability: video).contains(.videoPhotoWhileRecording), "\(word)")
        }
        #expect(!SettingsSearch.Availability().withVideo(nil, canPairAppleWatch: true).offers(.videoPhotoWhileRecording))
        #expect(SettingsID.videoPhotoWhileRecording.navigationPath == [.video])
        #expect(SettingsID.videoPhotoWhileRecording.scrollTarget == .videoPhotoWhileRecording)
        let names = VideoSettings.PhotoWhileRecording.allCases.map(VideoSettingsText.name(of:))
        #expect(names == ["RAW When Available", "HEIF", "Off"])
        let reason = { (offer: CameraModeOffer, plan: VideoPlan?) in
            VideoSettingsText.noPhotoReason(offer: offer, plan: plan).map { String(localized: $0) }
        }
        let log2 = try #require(VideoControlsTests.plan(.appleLog2ProRes))
        #expect(reason(.videoOnly, log2) == "The camera is set to Video Only.")
        #expect(reason(.photoAndVideo, log2) == "The camera takes no photos while it records Apple Log 2.")
        #expect(reason(.photoAndVideo, VideoControlsTests.plan(.standard)) == nil)
        #expect(reason(.photoAndVideo, nil) == nil)
    }

    /// Normal Contrast LUT is for Log video only (issue #393, decision V33), first in its group.
    @Test func normalContrastIsOfferedForLog() {
        for format in VideoControlsTests.offeredFormats where [.appleLog, .appleLog2].contains(format.picture) {
            let group = Self.shown(Self.choices(format)).first { $0.contains(.videoFrameGuides) }
            #expect(group?.first == .videoNormalContrast, "\(format)")
        }
        #expect(Self.shown(Self.choices(.proResRAW)).first { $0.contains(.videoFrameGuides) }?.first == .videoFrameGuides)
        #expect(SettingsID.videoNormalContrast.navigationPath == [.video])
        #expect(SettingsID.videoNormalContrast.scrollTarget == .videoNormalContrast)
        let log = SettingsSearch.Availability().withVideo(Self.choices(.appleLogProRes), canPairAppleWatch: true)
        #expect(SettingsSearch.settings(matching: "LUT", availability: log).contains(.videoNormalContrast))
        let standard = SettingsSearch.Availability().withVideo(Self.choices(), canPairAppleWatch: true)
        #expect(!SettingsSearch.settings(matching: "LUT", availability: standard).contains(.videoNormalContrast))
    }

    /// Show Shutter Angle is on the Video page after Show Timecode, found by the words people use, and
    /// off until the person turns it on.
    @Test func showShutterAngleIsOnTheVideoPage() {
        let video = SettingsSearch.Availability().withVideo(Self.choices(), canPairAppleWatch: true)
        let rows = VideoSettingsRows.rows(in: .onTheScreenOnly, availability: video)
        #expect(rows.firstIndex(of: .videoShowShutterAngle) == rows.firstIndex(of: .videoShowTimecode).map { $0 + 1 })
        for word in ["degrees", "shutter angle"] {
            #expect(SettingsSearch.settings(matching: word, availability: video).contains(.videoShowShutterAngle), "\(word)")
        }
        let photoOnly = SettingsSearch.Availability().withVideo(nil, canPairAppleWatch: true)
        #expect(!SettingsSearch.settings(matching: "degrees", availability: photoOnly).contains(.videoShowShutterAngle))
        #expect(SettingsID.videoShowShutterAngle.navigationPath == [.video])
        #expect(SettingsID.videoShowShutterAngle.scrollTarget == .videoShowShutterAngle)
        #expect(String(localized: SettingsText.title(of: .videoShowShutterAngle)) == "Show Shutter Angle")
        #expect(!NopeSettings(store: InMemorySettingsStore(), configuration: .app).video.showsShutterAngle, "off by default")
    }

    /// Uncompressed Sound isn't offered, nor found, with a format this device compresses the sound of.
    @Test func uncompressedSoundNeedsAFormatThatRecordsIt() {
        for (format, isShown) in [(VideoFormat.standard, false), (.appleLogProRes, true)] {
            let video = SettingsSearch.Availability().withVideo(
                Self.choices(format), canPairAppleWatch: true, withoutUncompressedSound: [.standard])
            #expect(VideoSettingsRows.rows(in: .sound, availability: video).contains(.videoUncompressedSound) == isShown)
            #expect(SettingsSearch.settings(matching: "PCM", availability: video).contains(.videoUncompressedSound) == isShown)
        }
    }

    /// Uncompressed Sound is after Microphone, only while a video would have sound, and on until the
    /// person turns it off.
    @Test func uncompressedSoundIsShownWithSound() {
        let video = SettingsSearch.Availability().withVideo(Self.choices(), canPairAppleWatch: true)
        #expect(SettingsSearch.settings(matching: "PCM", availability: video).contains(.videoUncompressedSound))
        for microphoneIsAllowed in [false, true] {
            var settings = VideoSettings.neutral
            settings.recordsSound = !microphoneIsAllowed
            let option = VideoFormatOption(
                format: .standard, resolution: .uhd4K, dimensions: PhotoDimensions(width: 3840, height: 2160), frameRates: [30])
            let choices = VideoChoices(
                settings: settings, options: [option], app: VideoConfig.options, hasDrive: false, microphoneIsAllowed: microphoneIsAllowed)
            let silent = SettingsSearch.Availability().withVideo(choices, canPairAppleWatch: true)
            #expect(VideoSettingsRows.rows(in: .sound, availability: silent) == [.videoSound, .videoMicrophone, .videoSoundProcessing, .videoMonitoring])
            #expect(!SettingsSearch.settings(matching: "PCM", availability: silent).contains(.videoUncompressedSound))
        }
        #expect(SettingsID.videoUncompressedSound.navigationPath == [.video])
        #expect(SettingsID.videoUncompressedSound.scrollTarget == .videoUncompressedSound)
        #expect(NopeSettings(store: InMemorySettingsStore(), configuration: .app).video.recordsUncompressedSound, "on by default")
    }

    /// Flicker Hint is for a device whose camera says when it finds flicker, with the signs and hints.
    @Test func flickerHintNeedsACameraThatReportsFlicker() {
        for (choices, reports, isShown) in [(Self.choices(), true, true), (Self.choices(), false, false), (nil, true, false)] {
            let video = SettingsSearch.Availability().withVideo(choices, canPairAppleWatch: true, reportsFlicker: reports)
            let rows = VideoSettingsRows.rows(in: .signsAndHints, availability: video)
            #expect(rows.contains(.videoFlickerHint) == isShown)
            if isShown { #expect(rows == [.videoRedFrame, .videoThemeColor, .videoFlickerHint, .videoTooBrightHint]) }
            for word in ["banding", "LED", "flicker"] {
                #expect(SettingsSearch.settings(matching: word, availability: video).contains(.videoFlickerHint) == isShown)
            }
        }
        #expect(SettingsID.videoFlickerHint.navigationPath == [.video])
        #expect(SettingsID.videoFlickerHint.scrollTarget == .videoFlickerHint)
        #expect(String(localized: SettingsText.title(of: .videoFlickerHint)) == "Flicker Hint")
    }

    /// Too Bright Hint is in Video on every device that records one: each camera reports its ISO range.
    @Test func tooBrightHintComesWithVideo() {
        for choices in [Self.choices(), nil] {
            let video = SettingsSearch.Availability().withVideo(choices, canPairAppleWatch: true, reportsFlicker: false)
            let isShown = choices != nil
            #expect(VideoSettingsRows.rows(in: .signsAndHints, availability: video).contains(.videoTooBrightHint) == isShown)
            for word in ["ND filter", "overexposed", "too bright"] {
                #expect(SettingsSearch.settings(matching: word, availability: video).contains(.videoTooBrightHint) == isShown, "\(word)")
            }
        }
        #expect(SettingsID.videoTooBrightHint.navigationPath == [.video])
        #expect(SettingsID.videoTooBrightHint.scrollTarget == .videoTooBrightHint)
        #expect(String(localized: SettingsText.title(of: .videoTooBrightHint)) == "Too Bright Hint")
    }

    /// The line under Frame Rate says what the fast rates are for, or what to change to get them.
    @Test func frameRateSaysWhereSlowMotionIs() {
        let lines = { VideoSettingsText.frameRateHints($0, isLimited: false).map { String(localized: $0) } }
        let purpose = "Rates above 60 fps are for slow motion. Slow the video down in an editor."
        #expect(lines(.offered(inSmallerSize: false)) == [purpose])
        #expect(lines(.offered(inSmallerSize: true)) == [purpose, "They may record in a smaller size."])
        #expect(lines(.inFormat(.standard)) == ["For slow motion, choose HEVC\u{A0}· Processed, which has rates above 60 fps."])
        #expect(lines(.notOnThisLens) == ["This lens has no rates above 60 fps for slow motion."])
        #expect(lines(.inResolution(.uhd4K)).isEmpty && lines(nil).isEmpty)
        // Rates dimmed for the unmodified video beside one with a LUT: the reason comes first.
        let limited = VideoSettingsText.frameRateHints(.offered(inSmallerSize: false), isLimited: true).map { String(localized: $0) }
        #expect(limited == ["With a LUT and Also Save Unmodified on, 4K records at up to 30 fps.", purpose])
        #expect(VideoText.frameRate(VideoPlan.fastestRateOfTwoFiles) == "30 fps", "the texts name this rate")
    }

    /// A dimmed choice stays in the menu and can't be chosen; the others can.
    @Test @MainActor func aMenuShowsADimmedChoice() throws {
        let button = SettingsMenuButton(
            selection: .constant(30), choices: [[30, 60]], dimmed: [60], name: { "\($0) fps" }, accessibility: nil)
        let group = try #require(button.menu().children.first as? UIMenu)
        let actions = group.children.compactMap { $0 as? UIAction }
        #expect(actions.map(\.title) == ["30 fps", "60 fps"])
        #expect(actions.map { $0.attributes.contains(.disabled) } == [false, true])
        #expect(actions.map(\.state) == [.on, .off])
    }

    /// Record Run's next start is on the page only while videos count from it, at the rate they record.
    @Test func recordRunShowsWhereTheNextVideoStarts() throws {
        let settings = NopeSettings(store: InMemorySettingsStore(), configuration: .app)
        let options = VideoConfig.metadata(appVersion: "1.3.0"), plan = Self.choices().plan
        #expect(VideoSettingsRows.recordRunStart(settings, options: options, plan: plan) == nil, "Time of Day")
        settings.changeVideo { $0.timecode = .recordRun }
        let start = try #require(VideoSettingsRows.recordRunStart(settings, options: options, plan: plan))
        #expect(start.text == "00:00:00:00" && start.frameRate == 30)
        #expect(VideoSettingsRows.recordRunStart(settings, options: options, plan: nil) == nil)
        // Another app's choice: set aside while the date detail is off, as it is at first.
        let strict = MovieMetadataOptions(policy: .documented, softwareName: "", appVersion: "", timecodeWithoutDate: .fromZero)
        #expect(!settings.metadata.isOn(.dateAndTime))
        #expect(VideoSettingsRows.recordRunStart(settings, options: strict, plan: plan) == nil, "every video starts at zero")
    }

    @Test func withoutAnAppleWatchThereAreNoWatchHaptics() {
        let iPad = SettingsSearch.Availability().withVideo(Self.choices(), canPairAppleWatch: false)
        #expect(!VideoSettingsRows.groups(availability: iPad).contains(.otherDevices))
        #expect(iPad.offers(.videoRedFrame))
        // A monitor's picture keeps the group, without the watch's row.
        let withMonitor = SettingsSearch.Availability().withVideo(Self.choices(), canPairAppleWatch: false, showsMonitorPicture: true)
        #expect(VideoSettingsRows.rows(in: .otherDevices, availability: withMonitor) == [.videoCleanMonitor])
        let both = SettingsSearch.Availability().withVideo(Self.choices(), canPairAppleWatch: true, showsMonitorPicture: true)
        #expect(VideoSettingsRows.rows(in: .otherDevices, availability: both) == [.videoCleanMonitor, .videoWatchHaptics])
    }

    /// Smooth Autofocus is for a device with a lens that can, in its own group after what is recorded
    /// (decision V44). Photos have no such switch.
    @Test func smoothAutofocusNeedsALensThatCan() {
        let lens = { (id: String, smooths: Bool) in
            Lens(
                id: id, kind: .wide, bayerRAWFormat: "bgg4",
                manualControls: ManualCapabilities(
                    supportsManualExposure: false, supportsShutterPriority: false, supportsISOPriority: false,
                    supportsAperturePriority: false, exposureCompensationRange: nil, supportsExposureLock: false,
                    supportsAutoFocus: true, supportsFocusLock: false, supportsManualFocus: false,
                    supportsManualWhiteBalance: false, meteringModes: [.center], supportsSmoothFocus: smooths))
        }
        #expect(SettingsSearch.Availability.offersSmoothFocus(on: [lens("a", false), lens("b", true)]))
        #expect(!SettingsSearch.Availability.offersSmoothFocus(on: [lens("a", false)]))
        for (choices, smooths, isShown) in [(Self.choices(), true, true), (Self.choices(), false, false), (nil, true, false)] {
            let video = SettingsSearch.Availability().withVideo(choices, canPairAppleWatch: false, smoothsFocus: smooths)
            let others: [SettingsID] = choices == nil ? [] : [.videoKeepShutterAngle, .videoLockExposureAndWhiteBalance]
            #expect(
                VideoSettingsRows.rows(in: .focusAndExposure, availability: video) == (isShown ? [.videoSmoothFocus] : []) + others)
            #expect(SettingsSearch.settings(matching: "autofocus", availability: video).contains(.videoSmoothFocus) == isShown)
        }
        // Manual Controls has both words, for the focus and the shutter speed (issue #441).
        #expect(SettingsSearch.settings(matching: "focus speed", availability: SettingsSearch.Availability()) == [.manualControls])
        let groups = VideoSettingsRows.Group.allCases
        #expect(groups.firstIndex(of: .focusAndExposure) == groups.firstIndex(of: .whatIsRecorded).map { $0 + 1 })
    }

    /// The Lock Screen camera always finishes a save. Normal Contrast LUT works there too.
    @Test func theLockScreenCameraHidesWhatChangesNothingThere() {
        for isLocked in [false, true] {
            let video = SettingsSearch.Availability()
                .withVideo(Self.choices(.appleLogProRes), canPairAppleWatch: false, runsOverLockScreen: isLocked)
            #expect(video.offers(.videoFinishSavingWhileLocked) == !isLocked)
            #expect(video.offers(.videoNormalContrast))
            #expect(video.offers(.videoFormat))
        }
    }

    /// Pro Video Storage is for a device that has it, and not in the Lock Screen camera, which opens no
    /// Settings.
    @Test func proVideoStorageNeedsADeviceThatHasIt() {
        for (choices, hasStorage, isLocked, isShown) in [
            (Self.choices(), true, false, true), (Self.choices(), false, false, false), (Self.choices(), true, true, false),
            (nil, true, false, false),
        ] {
            let video = SettingsSearch.Availability()
                .withVideo(choices, canPairAppleWatch: false, hasReservedStorage: hasStorage, runsOverLockScreen: isLocked)
            #expect(VideoSettingsRows.rows(in: .whereItIsSaved, availability: video).contains(.videoReservedStorage) == isShown)
            #expect(SettingsSearch.settings(matching: "ProRes", availability: video).contains(.videoReservedStorage) == isShown)
        }
        #expect(SettingsID.videoReservedStorage.navigationPath == [.video])
        #expect(SettingsID.videoReservedStorage.scrollTarget == .videoReservedStorage)
        let value = { VideoSettingsText.value(of: ReservedVideoStorage(capacityBytes: $0, remainingBytes: $1)) }
        #expect(value(0, 0) == "Not Set Up")
        #expect(value(100_000_000_000, 64_000_000_000) == "64 GB of 100 GB left")
    }

    /// While iOS fills the space or changes its size, the row says so instead of a size that is about
    /// to change. Another recording to it leaves the size.
    @Test func proVideoStorageSaysWhatIOSIsDoing() {
        let value = { (activities: Set<ReservedVideoStorage.Activity>, capacity: Int64) in
            VideoSettingsText.value(
                of: ReservedVideoStorage(capacityBytes: capacity, remainingBytes: capacity / 2, activities: activities))
        }
        #expect(value([.filling], 100_000_000_000) == "Filling Up…")
        #expect(value([.resizing], 0) == "Changing Size…")
        #expect(value([.resizing, .filling], 100_000_000_000) == "Changing Size…")
        #expect(value([.recording], 100_000_000_000) == "50 GB of 100 GB left")
        #expect(value([.recording], 0) == "Not Set Up")
    }

    /// The row says that the space couldn't be filled up again only while that is so.
    @Test func proVideoStorageSaysWhenItCouldNotBeFilled() {
        #expect(VideoSettingsText.reservedStorageDetails(wasNotFilled: false).count == 1)
        #expect(VideoSettingsText.reservedStorageDetails(wasNotFilled: true).count == 2)
    }

    /// While a format is dimmed for want of Pro Video Storage, its row is on the Format page too, beside
    /// the reason; never on a device without it.
    @Test func theFormatPageOffersProVideoStorageWhileAFormatWaitsForIt() {
        let choices = Self.choices()
        let with = SettingsSearch.Availability().withVideo(choices, canPairAppleWatch: false, hasReservedStorage: true)
        let without = SettingsSearch.Availability().withVideo(choices, canPairAppleWatch: false)
        #expect(VideoSettingsRows.formatPageRows(availability: with, waitsForStorage: true) == [.videoFrameRate, .videoReservedStorage])
        #expect(VideoSettingsRows.formatPageRows(availability: with, waitsForStorage: false) == [.videoFrameRate])
        #expect(VideoSettingsRows.formatPageRows(availability: with) == [.videoFrameRate])
        #expect(VideoSettingsRows.formatPageRows(availability: without, waitsForStorage: true) == [.videoFrameRate])
    }

    /// Save To, on the Settings list, and Clip Names are only for a device that can record to a
    /// drive (issue #251).
    @Test func whereItIsSavedNeedsADevicesDrives() {
        let video = SettingsSearch.Availability().withVideo(Self.choices(), canPairAppleWatch: true, offersDrives: true)
        #expect(VideoSettingsRows.rows(in: .whereItIsSaved, availability: video) == [.videoClipNames, .videoFinishSavingWhileLocked])
        #expect(SettingsRootRows.rows(in: .video, availability: video) == [.videoFormat, .videoRecordTo, .video])
        for (word, id) in [("SSD", SettingsID.videoRecordTo), ("take", .videoClipNames), ("reel", .videoClipNames)] {
            #expect(SettingsSearch.settings(matching: word, availability: video).contains(id))
        }
        #expect(SettingsID.videoRecordTo.navigationPath == [.videoRecordTo])
        #expect(SettingsID.videoClipNames.scrollTarget == .videoClipNames)
        let photosOnly = SettingsSearch.Availability().withVideo(nil, canPairAppleWatch: true, offersDrives: true)
        #expect(!photosOnly.offers(.videoRecordTo))
    }

    @Test func withoutVideoThereIsNoPage() {
        #expect(Self.shown(nil).isEmpty)
        #expect(!SettingsSearch.Availability().withVideo(nil, canPairAppleWatch: true).offers(.video))
        #expect(SettingsSearch.settings(matching: "ProRes", availability: .init()).isEmpty)
    }

    @Test func everyVideoSettingIsARowOfThePage() {
        let rows = VideoSettingsRows.Group.allCases.flatMap(VideoSettingsRows.all(in:))
        #expect(Set(rows).count == rows.count)
        #expect(Set(rows) == Set(SettingsID.allCases.filter { $0.page == .video }))
    }

    @Test func everyGroupHasItsOwnHeading() {
        let headings = VideoSettingsRows.Group.allCases.map { String(localized: VideoSettingsText.heading(of: $0)) }
        #expect(
            headings == [
                "What is recorded", "Focus and exposure", "Sound", "Where it is saved", "Other ways to record", "On the screen only",
                "When controls are hidden", "Signs and hints", "Other devices",
            ])
    }

    /// The two groups of what the screen shows end with the note that nothing in them is recorded; no
    /// group is longer than six rows (the maintainer's decision of 2026-12-28).
    @Test func theScreenGroupsSayThatNothingIsRecorded() {
        #expect(VideoSettingsRows.Group.allCases.filter(\.hasScreenOnlyNote) == [.onTheScreenOnly, .signsAndHints])
        #expect(VideoSettingsRows.Group.allCases.allSatisfy { VideoSettingsRows.all(in: $0).count <= 6 })
    }

    @Test func aSearchResultOpensThePageAtItsRow() {
        #expect(SettingsID.videoFormat.navigationPath == [.videoFormat])
        #expect(SettingsID.videoFormat.scrollTarget == nil)
        #expect(SettingsID.videoWatchHaptics.navigationPath == [.video, .videoWatchHaptics])
        #expect(SettingsID.videoTimeLapse.navigationPath == [.video, .videoTimeLapse])
        #expect(SettingsID.videoFrameRate.navigationPath == [.videoFormat])
        #expect(SettingsID.videoFrameRate.scrollTarget == .videoFrameRate)
        #expect(SettingsSearch.place(of: .videoFrameRate) == "Video › Format")
        #expect(SettingsID.videoStabilization.navigationPath == [.video])
        #expect(SettingsSearch.place(of: .videoStabilization) == "Video › All Video Settings")
        let video = SettingsSearch.Availability().withVideo(Self.choices(), canPairAppleWatch: true)
        for (word, id) in [
            ("ProRes", SettingsID.videoFormat), ("4K", .videoFrameRate), ("open gate", .videoFrameRate), ("fps", .videoFrameRate), ("shake", .videoStabilization),
            ("180", .videoKeepShutterAngle), ("motion blur", .videoKeepShutterAngle),
            ("audio", .videoSound), ("Bluetooth", .videoMicrophone), ("headphone", .videoMonitoring), ("tally", .videoRedFrame), ("record button", .videoThemeColor),
            ("vibration", .videoWatchHaptics), ("lock", .videoFinishSavingWhileLocked), ("timelapse", .videoTimeLapse), ("slow motion", .videoFrameRate),
            ("letterbox", .videoFrameGuides), ("title safe", .videoSafeArea), ("false colour", .videoFalseColor),
            ("AWB", .videoLockExposureAndWhiteBalance), ("exposure", .videoLockExposureAndWhiteBalance), ("time code", .videoTimecode), ("sync", .videoShowTimecode), ("movie", .video),
        ] {
            #expect(SettingsSearch.settings(matching: word, availability: video).contains(id), "\(word)")
        }
    }

    @Test func aFormatThatNeedsADriveSaysSo() {
        #expect(VideoSettingsText.needsDrive(.proResRAW) == "Connect an external drive to record ProRes RAW.")
        #expect(
            VideoSettingsText.needsReservedStorage(.appleLogProRes)
                == "Apple Log\u{A0}· ProRes 422 HQ needs at least 10\u{A0}GB of Pro Video Storage, set up in iOS Settings, or an external drive.")
    }

    @Test func searchNamesTheModeThatHidesASetting() {
        let offer = { SettingsSearch.offerToName(for: $0, offer: $1) }
        for video in [SettingsID.video, .videoFormat, .videoRecordTo, .videoSound, .videoMicrophone] {
            #expect(offer([.presets, video], .photoOnly) == .photoOnly)
            #expect(offer([video], .videoOnly) == nil)
            #expect(offer([video], .photoAndVideo) == nil)
        }
        for photo in [SettingsID.formats, .allPhotoSettings, .photoSize, .colorSpace, .fastShutter, .opticalStabilization, .shutterSound,
            .showProcessedMarker, .showNoRAWOnLensButtons, .showSteadyHint, .liveActivity,
        ] {
            #expect(offer([photo], .videoOnly) == .videoOnly)
            #expect(offer([photo], .photoOnly) == nil)
        }
        #expect(offer([], .photoOnly) == nil)
        #expect(offer([.nightMode], .videoOnly) == nil)
        #expect(VideoSettingsText.searchNote(for: .photoAndVideo) == nil)
        #expect(VideoSettingsText.searchNote(for: .photoOnly) != nil)
        #expect(VideoSettingsText.searchNote(for: .videoOnly) != nil)
    }

    @Test func aChangeLeavesTheOtherVideoSettings() {
        let settings = NopeSettings(store: InMemorySettingsStore(), configuration: .app)
        settings.changeVideo { $0.frameRate = 24 }
        settings.changeVideo { $0.stabilization = .cinematic }
        #expect(settings.video.frameRate == 24)
        #expect(settings.video.stabilization == .cinematic)
        #expect(settings.video.recordsSound)
    }

    /// Each switch row changes its own setting and no other (issue #22). With `LightFlickerTests`,
    /// which checks that the setting hides the hint and brings it back, this replaced the UI test
    /// `testFlickerHintSwitch`.
    @Test func eachSwitchChangesItsOwnSettingOnly() throws {
        let switches: [(SettingsID, WritableKeyPath<VideoSettings, Bool>)] = [
            (.videoKeepShutterAngle, \.keepsShutterAngle),
            (.videoSmoothFocus, \.smoothsFocus),
            (.videoLockExposureAndWhiteBalance, \.locksExposureAndWhiteBalance),
            (.videoAlsoSaveUnmodified, \.alsoSavesUnmodified),
            (.videoFinishSavingWhileLocked, \.finishesSavingWhileLocked),
            (.videoNormalContrast, \.showsNormalContrast),
            (.videoSafeArea, \.showsSafeArea), (.videoUncompressedSound, \.recordsUncompressedSound),
            (.videoSoundProcessing, \.usesSystemSoundProcessing),
            (.videoShowTimecode, \.showsTimecode),
            (.videoShowShutterAngle, \.showsShutterAngle),
            (.videoRedFrame, \.showsRedFrame),
            (.videoFlickerHint, \.showsFlickerHint),
            (.videoTooBrightHint, \.showsTooBrightHint),
            (.videoThemeColor, \.recordsInThemeColor),
            (.videoCleanMonitor, \.showsCleanMonitorPicture),
        ]
        for (id, setting) in switches {
            let value = try #require(VideoSettingsRows.switchedSetting(of: id), "\(id)")
            let settings = NopeSettings(store: InMemorySettingsStore(), configuration: .app)
            var expected = settings.video
            expected[keyPath: setting].toggle()
            settings.changeVideo { $0[keyPath: value].toggle() }
            #expect(settings.video == expected, "\(id)")
        }
        let rows = VideoSettingsRows.Group.allCases.flatMap(VideoSettingsRows.all(in:))
        #expect(rows.filter { VideoSettingsRows.switchedSetting(of: $0) != nil }.count == switches.count)
        #expect(VideoSettingsRows.switchedSetting(of: .videoFalseColor) == nil, "photos use it too")
        #expect(NopeSettings(store: InMemorySettingsStore(), configuration: .app).video.showsFlickerHint, "on by default")
        #expect(NopeSettings(store: InMemorySettingsStore(), configuration: .app).video.showsTooBrightHint, "on by default")
    }
}
