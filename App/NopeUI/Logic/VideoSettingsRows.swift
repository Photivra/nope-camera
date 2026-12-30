import Foundation
import NopeCore

// The groups and rows of Settings › Video, in the order the page draws them (issue #22;
// docs/design/release-1.3-ux.md, section 6). The page (`VideoSettingsView`) draws its rows from
// here, so the order, and which rows this device shows, are values a unit test reads. App logic
// under the coverage gate (App/NopeUI/Logic/).

/// The groups and rows of Settings › Video, in order.
///
/// A row is shown when ``SettingsSearch/Availability/offers(_:)`` says it is offered, the same
/// answer search uses. A group with no row to show is left out, with its heading.
///
/// To add a row:
/// 1. add its identifier to ``SettingsID``, with ``SettingsPage/video`` as its page, and its title
///    and keywords to ``SettingsText``;
/// 2. add it here, at its place in its group (the design's table has the order);
/// 3. draw it in `VideoSettingsView`'s `row(_:)`;
/// 4. where a device may not have it, add what decides that to ``SettingsSearch/Availability``;
/// 5. name it in the Help topic `manual/en-US/video-settings.md` and in `manual/settings.json`.
///
/// A row that needs more than one control opens a page of its own, a ``SettingsPage`` like
/// ``SettingsPage/videoMicrophone``; nothing is deeper than Settings › Video › a page.
///
/// Format and Save To aren't here: they are rows of the Settings list, above All Video Settings,
/// the row that opens this page (``SettingsRootRows``; the maintainer's decision of 2026-12-28).
/// Frame Rate isn't either: it is on the Format page, over the formats (``formatPageRows``).
enum VideoSettingsRows {
    /// A group of the page, named for what its rows decide (string VT85).
    enum Group: CaseIterable {
        /// What is recorded: Resolution, Stabilization, Also Save Unmodified, Timecode.
        case whatIsRecorded
        /// Focus and exposure (decision V44): Smooth Autofocus, Keep Shutter Angle, Lock Exposure and
        /// White Balance.
        case focusAndExposure
        /// Sound: Sound, Microphone, Uncompressed Sound, Headphone Monitoring.
        case sound
        /// Where it is saved: Save To, Clip Names, Finish Saving While Locked.
        case whereItIsSaved
        /// Other ways to record: Time-lapse, Photo While Recording, Slow Motion Playback.
        case otherWays
        /// On the screen only: Normal Contrast LUT, Frame Guides, Safe Area, False Color, Show Timecode, Show
        /// Shutter Angle: what the camera draws to help see the picture. Nothing here is recorded, as the
        /// group's note says.
        case onTheScreenOnly
        /// Signs and hints: Red Frame While Recording, Theme Color for Recording, Flicker Hint, Too Bright
        /// Hint: what says that the camera records, or that something may be wrong. Nothing here is recorded
        /// either, and the group has the same note (the maintainer's decision of 2026-12-28, which split it
        /// from On the screen only, a group of eleven rows).
        case signsAndHints
        /// Other devices: Clean Picture on Monitor, Watch Haptics. What a connected monitor shows and what
        /// an Apple Watch plays (the maintainer's decision of 2026-12-28; it was a group named Apple Watch).
        case otherDevices

        /// Whether the group ends with the note that nothing in it is recorded (string VT70): the two
        /// groups of what the screen shows.
        var hasScreenOnlyNote: Bool {
            switch self {
            case .onTheScreenOnly, .signsAndHints: true
            case .whatIsRecorded, .focusAndExposure, .sound, .whereItIsSaved, .otherWays, .otherDevices: false
            }
        }
    }

    /// Every row a group can hold, in order.
    ///
    /// - Parameter group: The group.
    /// - Returns: Its rows; none for a group whose settings aren't built yet.
    static func all(in group: Group) -> [SettingsID] {
        switch group {
        case .whatIsRecorded: [.videoStabilization, .videoLowLightNoiseReduction, .videoAlsoSaveUnmodified, .videoTimecode]
        case .focusAndExposure: [.videoSmoothFocus, .videoKeepShutterAngle, .videoLockExposureAndWhiteBalance]
        case .sound: [.videoSound, .videoMicrophone, .videoUncompressedSound, .videoSoundProcessing, .videoMonitoring]
        case .whereItIsSaved: [.videoClipNames, .videoReservedStorage, .videoFinishSavingWhileLocked]
        case .otherWays: [.videoTimeLapse, .videoPhotoWhileRecording, .videoSlowMotionPlayback]
        case .onTheScreenOnly:
            [.videoNormalContrast, .videoFrameGuides, .videoSafeArea, .videoFalseColor, .videoShowTimecode, .videoShowShutterAngle]
        case .signsAndHints: [.videoRedFrame, .videoThemeColor, .videoFlickerHint, .videoTooBrightHint]
        case .otherDevices: [.videoCleanMonitor, .videoWatchHaptics]
        }
    }

    /// The rows of Settings › Video › Format over the list of formats, in order: Frame Rate (the
    /// maintainer's decision of 2026-12-28). The camera's format status and format line open that
    /// page, so the frame rate is one tap from the camera.
    static let formatPageRows: [SettingsID] = [.videoFrameRate]

    /// The rows over the formats this device shows, in order.
    ///
    /// Pro Video Storage follows them while a format is dimmed for want of it, so that the way to set it
    /// up is beside the reason (`VideoChoices.FormatChoice.needsReservedStorage`); its own place stays the
    /// Video page.
    ///
    /// - Parameters:
    ///   - availability: What this device and screen offer.
    ///   - waitsForStorage: Whether a format on the page is dimmed for want of Pro Video Storage.
    ///     Defaults to `false`.
    /// - Returns: The rows; none where the camera can't record video.
    static func formatPageRows(availability: SettingsSearch.Availability, waitsForStorage: Bool = false) -> [SettingsID] {
        (formatPageRows + (waitsForStorage ? [.videoReservedStorage] : [])).filter(availability.offers)
    }

    /// The setting a row turns on and off, for a row that is a plain switch.
    ///
    /// - Parameter id: The row.
    /// - Returns: The setting; `nil` for a row that isn't a switch of a video setting alone, such as a
    ///   menu, a page, or False Color, which photos use too.
    static func switchedSetting(of id: SettingsID) -> WritableKeyPath<VideoSettings, Bool>? {
        switch id {
        case .videoKeepShutterAngle: \.keepsShutterAngle
        case .videoSmoothFocus: \.smoothsFocus
        case .videoLockExposureAndWhiteBalance: \.locksExposureAndWhiteBalance
        case .videoUncompressedSound: \.recordsUncompressedSound
        case .videoSoundProcessing: \.usesSystemSoundProcessing
        case .videoLowLightNoiseReduction: \.reducesLowLightNoise
        case .videoAlsoSaveUnmodified: \.alsoSavesUnmodified
        case .videoFinishSavingWhileLocked: \.finishesSavingWhileLocked
        case .videoNormalContrast: \.showsNormalContrast
        case .videoSafeArea: \.showsSafeArea
        case .videoShowTimecode: \.showsTimecode
        case .videoShowShutterAngle: \.showsShutterAngle
        case .videoCleanMonitor: \.showsCleanMonitorPicture
        case .videoRedFrame: \.showsRedFrame
        case .videoFlickerHint: \.showsFlickerHint
        case .videoTooBrightHint: \.showsTooBrightHint
        case .videoThemeColor: \.recordsInThemeColor
        default: nil
        }
    }

    /// The first timecode of the next video while videos count on with Record Run: the page then shows it
    /// under Timecode, with the button that resets it.
    ///
    /// - Parameters:
    ///   - settings: The person's settings.
    ///   - options: What the app's recordings may say about themselves.
    ///   - plan: What the camera would record, or `nil` while it can record nothing.
    /// - Returns: The timecode; `nil` with another timecode, while a detail that is off sets Record Run
    ///   aside, and without a plan, whose frame rate it is counted at.
    @MainActor
    static func recordRunStart(_ settings: NopeSettings, options: MovieMetadataOptions, plan: VideoPlan?) -> MovieTimecode? {
        guard let plan, options.countsRecordRun(settings.video.timecode, settings: settings.metadata) else { return nil }
        return settings.recordRun.start(at: plan.fileFrameRate)
    }

    /// The rows of a group this device shows, in order.
    ///
    /// - Parameters:
    ///   - group: The group.
    ///   - availability: What this device and screen offer.
    /// - Returns: The rows.
    static func rows(in group: Group, availability: SettingsSearch.Availability) -> [SettingsID] {
        all(in: group).filter(availability.offers)
    }

    /// The groups with a row to show, in order.
    ///
    /// - Parameter availability: What this device and screen offer.
    /// - Returns: The groups.
    static func groups(availability: SettingsSearch.Availability) -> [Group] {
        Group.allCases.filter { !rows(in: $0, availability: availability).isEmpty }
    }
}

extension SettingsSearch.Availability {
    /// The availability with what Settings › Video offers for the lens it shows, so the page and
    /// search agree.
    ///
    /// - Parameters:
    ///   - choices: The lens's choices (`VideoModel.choices(for:settings:)`), or `nil` where the
    ///     camera can't record video, or hasn't said yet.
    ///   - canPairAppleWatch: Whether an Apple Watch can be paired with this device.
    ///   - offersDrives: Whether this device can record to an external drive
    ///     (`ExternalDrivesModel.isSupported`).
    ///   - hasReservedStorage: Whether it has Pro Video Storage (`VideoModel.reservedStorage`). The row
    ///     opens iOS Settings, which the Lock Screen camera doesn't do.
    ///   - runsOverLockScreen: Whether this is the Lock Screen camera (`VideoModel.runsOverLockScreen`),
    ///     where every save can finish.
    ///   - reportsFlicker: Whether a camera says when it finds light that flickers (`Lens.reportsFlicker`).
    ///   - smoothsFocus: Whether a lens of this device can move more slowly while it autofocuses
    ///     (``offersSmoothFocus(on:)``).
    ///   - withoutUncompressedSound: The video formats this device records only compressed sound in
    ///     (`SoundModel.formatsWithoutUncompressedSound`).
    ///   - showsMonitorPicture: Whether this system can show a picture of the app's own on a
    ///     connected monitor (``CleanMonitorRule/isOffered(systemMajorVersion:)``).
    ///   - switchesLowLightNoiseReduction: Whether this system lets an app turn the camera's low
    ///     light noise reduction on and off (``LowLightNoiseReductionRule/isOffered(systemMajorVersion:)``).
    /// - Returns: The availability.
    func withVideo(
        _ choices: VideoChoices?, canPairAppleWatch: Bool, offersDrives: Bool = false, hasReservedStorage: Bool = false,
        runsOverLockScreen: Bool = false, reportsFlicker: Bool = false, smoothsFocus: Bool = false,
        withoutUncompressedSound: Set<VideoFormat> = [], showsMonitorPicture: Bool = false,
        switchesLowLightNoiseReduction: Bool = false
    ) -> Self {
        var result = self
        result.offersVideo = choices != nil
        result.hasVideoFormat = choices?.plan != nil
        result.offersUncompressedSound = choices?.plan.map { $0.recordsSound && !withoutUncompressedSound.contains($0.format) } ?? false
        result.offersVideoStabilization = choices.map { !$0.stabilizationLevels.isEmpty } ?? false
        result.offersSlowMotion = choices?.frameRates.contains { $0 > VideoPlan.fastestUsualFrameRate } ?? false
        result.offersVideoPictureStyles = choices?.plan?.format.takesPictureStyles ?? false
        // The app's tables are made for a Log signal, so there is nothing to show for another format.
        result.offersNormalContrast = choices?.plan?.format.logCurve != nil
        result.offersFlickerHint = choices != nil && reportsFlicker
        // The Lock Screen camera has no scene for a monitor of its own.
        result.offersCleanMonitor = choices != nil && showsMonitorPicture && !runsOverLockScreen
        result.offersFinishSaving = choices != nil && !runsOverLockScreen
        result.offersReservedStorage = choices != nil && hasReservedStorage && !runsOverLockScreen
        result.offersDrives = choices != nil && offersDrives
        result.offersWatchHaptics = choices != nil && canPairAppleWatch
        result.offersVideoSmoothFocus = choices != nil && smoothsFocus
        result.offersLowLightNoiseReduction = choices != nil && switchesLowLightNoiseReduction
        return result
    }
}

extension SettingsSearch {
    /// The choice of Settings › Camera › Camera Modes to name beside search results that are for
    /// what the camera doesn't offer now (string VT65), or `nil` when none is: a video setting
    /// found in Photo Only, or a photo setting found in Video Only. The settings stay where they
    /// are; the note says why they change nothing on the camera.
    ///
    /// - Parameters:
    ///   - items: The settings found.
    ///   - offer: What the camera offers (`NopeSettings.cameraModeOffer`).
    /// - Returns: The choice in use, or `nil`.
    static func offerToName(for items: [SettingsID], offer: CameraModeOffer) -> CameraModeOffer? {
        switch offer {
        case .photoAndVideo: nil
        case .photoOnly: items.contains { $0.group == .video } ? offer : nil
        case .videoOnly: items.contains { $0.group == .photos } ? offer : nil
        }
    }
}
