import NopeCore
import SwiftUI

/// A stable identifier for each group, page and row of Settings (`docs/design/BUILD-SPEC.md`,
/// 3.10).
///
/// The raw value is the row's accessibility identifier, so UI tests and assistive tools find a
/// row whatever the language. Search uses the identifiers as destinations, the Photo Format
/// sheet's All Photo Settings opens ``photos``, and the
/// Location warning's explanation opens ``details``. They leave room for links into Settings
/// later (issue 82); in 1.0.0 nothing outside the app can open them (there is no URL scheme).
///
/// A raw value never changes once released: rename a case's Swift name if needed, not its raw
/// value.
public enum SettingsID: String, CaseIterable, Hashable, Sendable {
    // The groups of the Settings list, as section headers.

    /// The Photos group: what each photo is saved as.
    case photos = "settings.photos"
    /// The Privacy group: what each photo says.
    case privacy = "settings.privacy"
    /// The Camera group: how the camera focuses and exposes, and how it answers a pinch.
    case camera = "settings.camera"
    /// The Screen group: what the screen shows.
    case screen = "settings.screen"
    /// The More group: Quick Start, Help, Accessibility, Honesty, About.
    case more = "settings.more"

    // The Presets row and its page.

    /// The Presets row and page.
    case presets = "settings.presets"
    /// Factory Defaults, on the Presets page.
    case factoryDefaults = "settings.presets.factoryDefaults"
    /// Save Current Settings, on the Presets page.
    case saveCurrentSettings = "settings.presets.saveCurrent"

    // Photos.

    /// The Format row and page.
    case formats = "settings.formats"
    /// Paired with RAW, on the Format page.
    case pairedWithRAW = "settings.formats.pairedWithRAW"
    /// The Save To row and page (issue #251): Photos or an external drive.
    case savePhotosTo = "settings.savePhotosTo"
    /// The All Photo Settings row, last in the Photos group, and its page: the photo settings that
    /// aren't on the list (the maintainer's decision of 2026-12-28).
    case allPhotoSettings = "settings.allPhotoSettings"
    /// The HEIF and JPEG Copies row, on All Photo Settings, and its page.
    case copies = "settings.copies"
    /// The Development section of HEIF and JPEG Copies (issue #353; it replaces Look).
    case copiesDevelopment = "settings.copies.development"
    /// Lens Correction, on HEIF and JPEG Copies: the copies are developed with the camera's lens
    /// correction data. Off by default (the maintainer's decision of 2026-12-27).
    case copiesLensCorrection = "settings.copies.lensCorrection"
    /// Color Space, on HEIF and JPEG Copies.
    case colorSpace = "settings.copies.colorSpace"
    /// Restore Defaults, on HEIF and JPEG Copies.
    case copiesRestoreDefaults = "settings.copies.restoreDefaults"
    /// The Photo Size row and page.
    case photoSize = "settings.photoSize"
    /// The Mirror Front Camera switch.
    case mirrorFrontCamera = "settings.mirrorFrontCamera"
    /// The Shooting Modes row and page (issue #172), on All Photo Settings: which modes the
    /// camera's row shows in Photo.
    case shootingModes = "settings.shootingModes"
    /// The Shutter Sound switch (issue #128), on All Photo Settings, the first of the rows on how a
    /// photo is taken, which were in the Camera group; no row where the system doesn't allow
    /// silence (issue #233).
    case shutterSound = "settings.shutterSound"
    /// The Optical Stabilization switch, on All Photo Settings, where a lens reports stabilization.
    case opticalStabilization = "settings.opticalStabilization"
    /// The Fast Shutter row, on All Photo Settings, and its page.
    case fastShutter = "settings.fastShutter"
    /// The Show Processed Marker switch, on All Photo Settings, the first of the rows on what the
    /// screen shows for photos, which were in the Screen group.
    case showProcessedMarker = "settings.showProcessedMarker"
    /// The Show No RAW on Lens Buttons switch (issue #267), after Show Processed Marker, where a
    /// lens can't save Bayer RAW.
    case showNoRAWOnLensButtons = "settings.showNoRAWOnLensButtons"
    /// The Show Steady Hint switch (issue #178), on All Photo Settings.
    case showSteadyHint = "settings.showSteadyHint"
    /// Keep Scopes and Readout, for Photo (issue #447).
    case cleanViewScopes = "settings.cleanViewScopes"
    /// Keep Guides and Exposure Aids, for Photo.
    case cleanViewGuides = "settings.cleanViewGuides"
    /// The Live Activity switch, last on All Photo Settings: the progress of a photo series.
    case liveActivity = "settings.liveActivity"
    /// The LUTs row and page (issue #362), under Presets at the top of the list: a LUT is for photos
    /// and for video.
    case pictureStyles = "settings.pictureStyles"
    /// The style in use, on LUTs.
    case pictureStyleInUse = "settings.pictureStyles.inUse"
    /// Import, on LUTs.
    case importPictureStyles = "settings.pictureStyles.import"
    /// Export Backup, on LUTs.
    case exportPictureStyles = "settings.pictureStyles.export"
    /// The Tone Curve with LUTs switch, on LUTs (plan decision PS24).
    case toneCurveWithStyles = "settings.pictureStyles.toneCurve"
    /// The Also Save Unmodified switch, on LUTs (plan decision PS23).
    case alsoSaveUnmodified = "settings.pictureStyles.alsoSaveUnmodified"
    /// The LUT in RAW Files switch, on LUTs (issue #362).
    case pictureStyleInRAW = "settings.pictureStyles.storeInRAW"
    /// Show LUT Name, on LUTs.
    case showStyleName = "settings.pictureStyles.showStyleName"
    /// Show Swipe Hint, on LUTs.
    case showSwipeHint = "settings.pictureStyles.showSwipeHint"

    // Video.

    /// The Video group, row and page (issue #22), under the Photos group, where the camera records
    /// video: the group's heading, and its one row, All Video Settings, which opens the page.
    case video = "settings.video"
    /// The Format row, on Video, and its page.
    case videoFormat = "settings.video.format"
    /// Resolution, on Video.
    /// Frame Rate, on Video.
    case videoFrameRate = "settings.video.frameRate"
    /// Keep Shutter Angle, on Video.
    case videoKeepShutterAngle = "settings.video.keepShutterAngle"
    /// Stabilization, on Video, where the format supports it.
    case videoStabilization = "settings.video.stabilization"
    /// Smooth Autofocus, on Video, where a lens can.
    case videoSmoothFocus = "settings.video.smoothFocus"
    /// Lock Exposure and White Balance, on Video.
    case videoLockExposureAndWhiteBalance = "settings.video.lockExposureAndWhiteBalance"
    /// Also Save Unmodified, on Video, where the format takes a LUT.
    case videoAlsoSaveUnmodified = "settings.video.alsoSaveUnmodified"
    /// Timecode, on Video.
    case videoTimecode = "settings.video.timecode"
    /// Sound, on Video.
    case videoSound = "settings.video.sound"
    /// The Microphone row, on Video, and its page: the microphone, its channels and its gain.
    case videoMicrophone = "settings.video.microphone"
    /// Uncompressed Sound, on Video, while videos have sound.
    case videoUncompressedSound = "settings.video.uncompressedSound"
    /// iOS Sound Processing, on Video.
    case videoSoundProcessing = "settings.video.soundProcessing"
    /// The Headphone Monitoring row, on Video, and its page.
    case videoMonitoring = "settings.video.monitoring"
    /// The Save To row, on Video where the device can record to a drive, and its page (issue #251).
    case videoRecordTo = "settings.video.recordTo"
    /// Clip Names, on Video, for recordings to a drive.
    case videoClipNames = "settings.video.clipNames"
    /// Pro Video Storage, on the Video page where the device has it.
    case videoReservedStorage = "settings.video.proVideoStorage"
    /// Finish Saving While Locked, on the Video page.
    case videoFinishSavingWhileLocked = "settings.video.finishSavingWhileLocked"
    /// The Time-lapse row, on Video, and its page.
    case videoTimeLapse = "settings.video.timeLapse"
    /// Photo While Recording, on Video.
    case videoPhotoWhileRecording = "settings.video.photoWhileRecording"
    /// Slow Motion Playback, on Video where the format and size have a rate above 60 fps.
    case videoSlowMotionPlayback = "settings.video.slowMotionPlayback"
    /// Normal Contrast LUT, on Video while it records Log (issue #393).
    case videoNormalContrast = "settings.video.normalContrast"
    /// The Frame Guides row, on Video.
    case videoFrameGuides = "settings.video.frameGuides"
    /// Safe Area, on Video.
    case videoSafeArea = "settings.video.safeArea"
    /// False Color, on Video: the same setting as ``overlaysFalseColor``.
    case videoFalseColor = "settings.video.falseColor"
    /// Show Timecode, on Video.
    case videoShowTimecode = "settings.video.showTimecode"
    /// Show Shutter Angle, on Video.
    case videoShowShutterAngle = "settings.video.showShutterAngle"
    /// Keep Scopes and Readout, on Video (issue #447).
    case videoCleanViewScopes = "settings.video.cleanViewScopes"
    /// Keep Guides and Exposure Aids, on Video.
    case videoCleanViewGuides = "settings.video.cleanViewGuides"
    /// Clean Picture on Monitor, on Video, where the system can show a picture on a monitor.
    case videoCleanMonitor = "settings.video.cleanMonitor"
    /// Red Frame While Recording, on Video.
    case videoRedFrame = "settings.video.redFrame"
    /// Flicker Hint, on the Video page, where a camera reports flicker.
    case videoFlickerHint = "settings.video.flickerHint"
    /// Too Bright Hint, on the Video page.
    case videoTooBrightHint = "settings.video.tooBrightHint"
    /// Theme Color for Recording, on the Video page.
    case videoThemeColor = "settings.video.themeColor"
    /// The Watch Haptics row, on Video, and its page.
    case videoWatchHaptics = "settings.video.watchHaptics"

    // Privacy.

    /// The Details in Each File row and page.
    case details = "settings.details"
    /// Remove All Optional Details, on Details in Each File.
    case detailsRemoveAll = "settings.details.removeAll"
    /// The Location switch, on Details in Each File.
    case detailsLocation = "settings.details.location"
    /// Date and Time Taken.
    case detailsDateAndTime = "settings.details.dateAndTime"
    /// Sub-Second Time.
    case detailsSubSecondTime = "settings.details.subSecondTime"
    /// Time Zone.
    case detailsTimeZone = "settings.details.timeZone"
    /// Camera Make and Model.
    case detailsCameraMakeAndModel = "settings.details.cameraMakeAndModel"
    /// Lens Make and Model.
    case detailsLensMakeAndModel = "settings.details.lensMakeAndModel"
    /// Exact Model for RAW Editors.
    case detailsExactCameraModel = "settings.details.exactCameraModel"
    /// Lens Correction Instructions.
    case detailsLensCorrections = "settings.details.lensCorrections"
    /// Noise Data.
    case detailsNoiseData = "settings.details.noiseData"
    /// Preview in RAW Files.
    case detailsRAWPreview = "settings.details.rawPreview"
    /// The Note Unrecognized Entries switch on Details in Each File.
    case detailsNoteUnrecognizedEntries = "settings.details.noteUnrecognizedEntries"
    /// Exposure Settings.
    case detailsExposureSettings = "settings.details.exposureSettings"
    /// iOS Version.
    case detailsSystemVersion = "settings.details.systemVersion"
    /// Maker Notes.
    case detailsMakerNotes = "settings.details.makerNotes"
    /// Copyright Line.
    case detailsCopyrightLine = "settings.details.copyrightLine"
    /// App Name and Version.
    case detailsAppNameAndVersion = "settings.details.appNameAndVersion"
    /// Room Light.
    case detailsViewingEnvironment = "settings.details.viewingEnvironment"
    /// Color Space Tags.
    case detailsColorSpaceTags = "settings.details.colorSpaceTags"
    /// The Neutral File Names switch (issue #133), last under Date and Time (decision 40).
    case detailsNeutralFileNames = "settings.details.neutralFileNames"
    /// The Always Saved section.
    case detailsAlwaysSaved = "settings.details.alwaysSaved"
    /// The LUT Name switch (plan decision PS8).
    case detailsPictureStyleName = "settings.details.pictureStyleName"
    /// The Sign Each File switch.
    case signEachPhoto = "settings.signEachPhoto"
    /// The When Sharing row and page (issue #132), after Sign Each File.
    case whenSharing = "settings.whenSharing"
    /// The Assistant Access row and page (issue #82).
    case assistantAccess = "settings.assistantAccess"
    /// The Assistant Access switch, on its page.
    case assistantAccessSwitch = "settings.assistantAccess.switch"
    /// Ask First, on the Assistant Access page.
    case assistantAsk = "settings.assistantAccess.ask"

    // Camera.

    /// The Focus on Faces switch.
    case focusOnFaces = "settings.focusOnFaces"
    /// The Camera Modes menu, after Focus on Faces, where the camera records video: photos and
    /// videos, or one of them only.
    case cameraModes = "settings.cameraModes"
    /// The Pinch menu (issue #95), on devices with two or more rear lenses.
    case pinch = "settings.pinch"
    /// The Camera Control row and page, after Pinch, on an iPhone whose Camera Control can show
    /// settings.
    case cameraControl = "settings.cameraControl"
    /// The Manual Controls row and page, after Camera Control: which controls the camera's row shows
    /// (issue #441).
    case manualControls = "settings.manualControls"
    /// The Lock Controls switch, after Manual Controls: whether Q has the tile that locks the controls.
    case lockControls = "settings.lockControls"
    /// The Distortion Correction switch, for photos and videos, last in the group.
    case distortionCorrection = "settings.distortionCorrection"

    // Screen.

    /// The Start in Clean View switch.
    case startInCleanView = "settings.startInCleanView"
    /// The Last Photo Opens menu (issue #263), after Start in Clean View: what a tap on Last
    /// Photo opens. Not in the Lock Screen camera, which can't open Photos.
    case lastPhotoOpens = "settings.lastPhotoOpens"
    /// The Viewfinder Overlays row and page.
    case overlays = "settings.overlays"
    /// Grid, on Viewfinder Overlays.
    case overlaysGrid = "settings.overlays.grid"
    /// Grid Style, on Viewfinder Overlays (shown while the grid is on).
    case overlaysGridStyle = "settings.overlays.gridStyle"
    /// Level, on Viewfinder Overlays.
    case overlaysLevel = "settings.overlays.level"
    /// Focus Peaking, on Viewfinder Overlays.
    case overlaysFocusPeaking = "settings.overlays.focusPeaking"
    /// Peaking Color, on Viewfinder Overlays while Focus Peaking is on.
    case overlaysPeakingColor = "settings.overlays.peakingColor"
    /// Peaking Strength, on Viewfinder Overlays while Focus Peaking is on.
    case overlaysPeakingStrength = "settings.overlays.peakingStrength"
    /// Histogram, on Viewfinder Overlays.
    case overlaysHistogram = "settings.overlays.histogram"
    /// Waveform, on Viewfinder Overlays (issue #417).
    case overlaysWaveform = "settings.overlays.waveform"
    /// Waveform Style, on Viewfinder Overlays (shown while the waveform is on).
    case overlaysWaveformStyle = "settings.overlays.waveformStyle"
    /// Vectorscope, on Viewfinder Overlays (issue #417).
    case overlaysVectorscope = "settings.overlays.vectorscope"
    /// Live Camera Readout, on Viewfinder Overlays.
    case overlaysLiveReadout = "settings.overlays.liveReadout"
    /// Zebras, on Viewfinder Overlays (issue #207; design 12.4).
    case overlaysZebras = "settings.overlays.zebras"
    /// Zebra Level, on Viewfinder Overlays (shown while zebras are on).
    case overlaysZebraLevel = "settings.overlays.zebraLevel"
    /// False Color, on Viewfinder Overlays.
    case overlaysFalseColor = "settings.overlays.falseColor"
    /// The Overlay Opacity row and page, after Viewfinder Overlays (issue #446).
    case overlayOpacity = "settings.overlayOpacity"
    /// The Too Close Hint switch, after Overlay Opacity, where the ultra wide lens can autofocus:
    /// whether the camera says, in Photo and in Video, that the subject may be too close to focus.
    case tooCloseHint = "settings.tooCloseHint"
    /// The Lens Buttons in mm switch, after Too Close Hint, where the camera shows lens buttons:
    /// whether they name each lens by its 35 mm equivalent focal length, in Photo and in Video.
    case lensButtonsInMillimeters = "settings.lensButtonsInMillimeters"
    /// The Night Mode switch.
    case nightMode = "settings.nightMode"
    /// The Keep Night Mode After Astro switch.
    case keepNightModeAfterAstro = "settings.keepNightModeAfterAstro"
    /// The Red Viewfinder switch.
    case redViewfinder = "settings.redViewfinder"
    /// The Keep Screen On switch.
    case keepScreenOn = "settings.keepScreenOn"
    /// The Dim After menu (issue #119), under Keep Screen On.
    case dimAfter = "settings.dimAfter"

    // Light Meter.

    /// The Light Meter group (issue #391), after Screen: settings of the Light Meter page.
    case lightMeter = "settings.lightMeter"
    /// The Calibration stepper (issue #391): the stops the Light Meter adds to its reading.
    case matchYourMeter = "settings.lightMeter.matchYourMeter"

    // More.

    /// The Quick Start row (issue #117; named by issue #237), first in More: opens the short
    /// guide. The identifier keeps its 1.0 name, which no one sees.
    case howToUse = "settings.howToUse"
    /// The Help row, under Quick Start: opens the user manual (`docs/design/manual-1.1.md`,
    /// 6.1), where Help is offered (``SettingsSearch/Availability/offersHelp``).
    case help = "settings.help"
    /// The Accessibility row and page.
    case accessibility = "settings.accessibility"
    /// The Shutter Sound row on the Accessibility page (issue #128), which opens the switch in
    /// Settings › Camera. Search doesn't list it: the switch has the keywords.
    case accessibilityShutterSound = "settings.accessibility.shutterSound"
    /// The Honesty row and page.
    case honesty = "settings.honesty"
    /// The entry Lenses Never Switch on Their Own, on the Honesty page, which the camera's
    /// close-up hint opens (docs/design/device-feedback-1.0.md, section 3). Search doesn't list
    /// it: the Honesty row has its keywords.
    case honestyCloseUpFocus = "settings.honesty.closeUpFocus"
    /// The entry The Shutter Sound, last in What iOS May Still Do on the Honesty page (issue
    /// #128). Search lists it, by "sound" and "silent" among others.
    case honestyShutterSound = "settings.honesty.shutterSound"
    /// The section What Video Formats Still Process on the Honesty page (issue #22), which Help's
    /// links open. Search doesn't list it: the Honesty row has its keywords.
    case honestyVideo = "settings.honesty.video"
    /// The About and Licenses row and page.
    case about = "settings.about"
    /// The License page, under About and Licenses.
    case license = "settings.about.license"
    /// The Notices and Trademarks page, under About and Licenses.
    case noticesAndTrademarks = "settings.about.notices"
    /// Send Feedback, in About's Feedback section (issue #144): opens Mail with a draft.
    case sendFeedback = "settings.about.sendFeedback"
    /// Report a Problem on GitHub, in About's Feedback section (issue #144).
    case reportProblem = "settings.about.reportProblem"
    /// The Rate or Review link, last on About and Licenses, shown only once the app has an App
    /// Store ID (`docs/store/STORE-PAGE-PLAN.md`, section 12).
    case rateOrReview = "settings.about.rateOrReview"

    /// The identifier of an optional detail's switch on Details in Each File, or `nil` for an
    /// item Settings doesn't offer (`MetadataItem/isOfferedInSettings`).
    ///
    /// - Parameter item: The detail.
    /// - Returns: Its row's identifier.
    static func details(_ item: MetadataItem) -> SettingsID? {
        switch item {
        case .location: .detailsLocation
        case .dateAndTime: .detailsDateAndTime
        case .subSecondTime: .detailsSubSecondTime
        case .timeZone: .detailsTimeZone
        case .cameraMakeAndModel: .detailsCameraMakeAndModel
        case .lensMakeAndModel: .detailsLensMakeAndModel
        case .exactCameraModel: .detailsExactCameraModel
        case .lensCorrections: .detailsLensCorrections
        case .noiseData: .detailsNoiseData
        case .exposureSettings: .detailsExposureSettings
        case .systemVersion: .detailsSystemVersion
        case .makerNotes: .detailsMakerNotes
        case .nameAndCopyright: .detailsCopyrightLine
        case .appNameAndVersion: .detailsAppNameAndVersion
        case .viewingEnvironment: .detailsViewingEnvironment
        }
    }

    /// The page this item is on, or `nil` for the Settings list itself.
    var page: SettingsPage? {
        switch self {
        case .photos, .privacy, .camera, .screen, .more, .presets, .formats, .savePhotosTo, .pictureStyles, .allPhotoSettings,
            .videoFormat, .videoRecordTo, .distortionCorrection, .details, .signEachPhoto, .whenSharing, .assistantAccess, .focusOnFaces, .cameraModes, .video, .pinch, .cameraControl, .manualControls,
            .lockControls, .startInCleanView, .lastPhotoOpens, .overlays, .overlayOpacity, .tooCloseHint, .lensButtonsInMillimeters, .nightMode, .keepNightModeAfterAstro,
            .redViewfinder, .keepScreenOn, .dimAfter, .lightMeter, .matchYourMeter, .howToUse, .help,
            .accessibility, .honesty, .about:
            nil
        case .assistantAccessSwitch, .assistantAsk: .assistantAccess
        case .honestyCloseUpFocus, .honestyShutterSound, .honestyVideo: .honesty
        case .accessibilityShutterSound: .accessibility
        case .factoryDefaults, .saveCurrentSettings: .presets
        case .copies, .photoSize, .mirrorFrontCamera, .shootingModes, .shutterSound, .opticalStabilization, .fastShutter,
            .showProcessedMarker, .showNoRAWOnLensButtons, .showSteadyHint, .liveActivity, .cleanViewScopes, .cleanViewGuides:
            .allPhotoSettings
        case .pairedWithRAW: .formats
        // Under the formats, on their page (the maintainer's decision of 2026-12-28): the page the
        // camera's format status and format line open, so the frame rate is one tap from the camera.
        case .videoFrameRate: .videoFormat
        case .copiesDevelopment, .copiesLensCorrection, .colorSpace, .copiesRestoreDefaults:
            .copies
        case .pictureStyleInUse, .importPictureStyles, .exportPictureStyles, .toneCurveWithStyles, .alsoSaveUnmodified,
            .pictureStyleInRAW, .showStyleName, .showSwipeHint:
            .pictureStyles
        case .detailsRemoveAll, .detailsLocation, .detailsDateAndTime, .detailsSubSecondTime, .detailsTimeZone,
            .detailsCameraMakeAndModel, .detailsLensMakeAndModel, .detailsExactCameraModel, .detailsLensCorrections,
            .detailsNoiseData, .detailsRAWPreview, .detailsNoteUnrecognizedEntries, .detailsExposureSettings, .detailsSystemVersion, .detailsMakerNotes,
            .detailsCopyrightLine, .detailsAppNameAndVersion, .detailsViewingEnvironment,
            .detailsColorSpaceTags, .detailsNeutralFileNames, .detailsAlwaysSaved, .detailsPictureStyleName:
            .details
        case .overlaysGrid, .overlaysGridStyle, .overlaysLevel, .overlaysFocusPeaking, .overlaysPeakingColor, .overlaysPeakingStrength, .overlaysHistogram,
            .overlaysWaveform, .overlaysWaveformStyle, .overlaysVectorscope, .overlaysLiveReadout, .overlaysZebras, .overlaysZebraLevel, .overlaysFalseColor:
            .overlays
        case .videoKeepShutterAngle, .videoStabilization, .videoSmoothFocus, .videoAlsoSaveUnmodified, .videoTimecode,
            .videoSound, .videoMicrophone, .videoUncompressedSound, .videoSoundProcessing, .videoMonitoring, .videoClipNames, .videoReservedStorage, .videoFinishSavingWhileLocked, .videoTimeLapse,
            .videoPhotoWhileRecording, .videoSlowMotionPlayback, .videoNormalContrast, .videoFrameGuides, .videoSafeArea, .videoFalseColor, .videoShowTimecode, .videoShowShutterAngle, .videoRedFrame, .videoFlickerHint, .videoTooBrightHint, .videoThemeColor,
            .videoCleanMonitor, .videoWatchHaptics, .videoLockExposureAndWhiteBalance, .videoCleanViewScopes, .videoCleanViewGuides:
            .video
        case .license, .noticesAndTrademarks, .sendFeedback, .reportProblem, .rateOrReview: .about
        }
    }

    /// The page this row opens, or `nil` for a switch, a group or a row on a page.
    var opensPage: SettingsPage? {
        SettingsPage(rawValue: rawValue)
    }

    /// The group this item belongs to, for the place search shows, or `nil` for Presets and LUTs,
    /// at the top of the list, which have none. The Video group's header is ``video``, the identifier of its last row too.
    var group: SettingsID? {
        switch self {
        case .photos, .formats, .pairedWithRAW, .savePhotosTo, .allPhotoSettings, .shootingModes, .shutterSound, .opticalStabilization, .fastShutter,
            .showProcessedMarker, .showNoRAWOnLensButtons, .showSteadyHint, .liveActivity, .cleanViewScopes, .cleanViewGuides, .copies, .copiesDevelopment, .copiesLensCorrection, .colorSpace,
            .copiesRestoreDefaults, .photoSize,
            .mirrorFrontCamera:
            .photos
        case .privacy, .details, .detailsRemoveAll, .detailsLocation, .detailsDateAndTime, .detailsSubSecondTime,
            .detailsTimeZone, .detailsCameraMakeAndModel, .detailsLensMakeAndModel, .detailsExactCameraModel,
            .detailsLensCorrections, .detailsNoiseData, .detailsRAWPreview, .detailsNoteUnrecognizedEntries, .detailsExposureSettings, .detailsSystemVersion, .detailsMakerNotes,
            .detailsCopyrightLine, .detailsAppNameAndVersion, .detailsViewingEnvironment, .detailsColorSpaceTags, .detailsNeutralFileNames,
            .detailsAlwaysSaved,
            .detailsPictureStyleName, .signEachPhoto, .whenSharing, .assistantAccess, .assistantAccessSwitch, .assistantAsk:
            .privacy
        case .camera, .focusOnFaces, .cameraModes, .pinch, .cameraControl, .manualControls, .lockControls, .distortionCorrection:
            .camera
        case .screen, .startInCleanView, .lastPhotoOpens, .overlays, .overlaysGrid, .overlaysGridStyle, .overlaysLevel,
            .overlaysFocusPeaking, .overlaysPeakingColor, .overlaysPeakingStrength, .overlaysHistogram, .overlaysWaveform, .overlaysWaveformStyle, .overlaysVectorscope,
            .overlaysLiveReadout, .overlaysZebras,
            .overlaysZebraLevel, .overlaysFalseColor,
            .overlayOpacity, .tooCloseHint, .lensButtonsInMillimeters, .nightMode, .keepNightModeAfterAstro, .redViewfinder, .keepScreenOn, .dimAfter:
            .screen
        case .lightMeter, .matchYourMeter: .lightMeter
        case .more, .howToUse, .help, .accessibility, .accessibilityShutterSound, .honesty, .honestyCloseUpFocus,
            .honestyShutterSound, .honestyVideo, .about, .license, .noticesAndTrademarks, .sendFeedback, .reportProblem, .rateOrReview:
            .more
        case .presets, .factoryDefaults, .saveCurrentSettings, .pictureStyles, .pictureStyleInUse, .importPictureStyles,
            .exportPictureStyles, .toneCurveWithStyles, .alsoSaveUnmodified, .pictureStyleInRAW, .showStyleName, .showSwipeHint:
            nil
        case .video, .videoFormat, .videoFrameRate,
            .videoKeepShutterAngle, .videoStabilization, .videoSmoothFocus, .videoAlsoSaveUnmodified, .videoTimecode, .videoSound,
            .videoMicrophone, .videoUncompressedSound, .videoSoundProcessing, .videoMonitoring, .videoRecordTo, .videoClipNames, .videoReservedStorage,
            .videoFinishSavingWhileLocked, .videoTimeLapse, .videoPhotoWhileRecording, .videoSlowMotionPlayback,
            .videoNormalContrast, .videoFrameGuides, .videoSafeArea, .videoFalseColor, .videoShowTimecode, .videoShowShutterAngle, .videoLockExposureAndWhiteBalance,
            .videoRedFrame, .videoFlickerHint, .videoTooBrightHint, .videoThemeColor, .videoCleanMonitor, .videoWatchHaptics,
            .videoCleanViewScopes, .videoCleanViewGuides:
            .video
        }
    }

    /// The pages to push to show this item: the page that holds the row of the page it is on (All
    /// Photo Settings, for a row of HEIF and JPEG Copies), the page it is on, then the page it
    /// opens; none for a switch on the Settings list. Back then goes up one page at a time.
    var navigationPath: [SettingsPage] {
        [page?.id.page, page, opensPage].compactMap { $0 }
    }

    /// The row to scroll to once the item's page is shown: a group's first row, the item's own
    /// row, or `nil` when the item is a page, which opens at its top.
    var scrollTarget: SettingsID? {
        switch self {
        case .photos: .formats
        case .privacy: .details
        case .camera: .focusOnFaces
        case .screen: .startInCleanView
        case .lightMeter: .matchYourMeter
        case .more: .howToUse
        default: opensPage == nil ? self : nil
        }
    }
}

/// A page below Settings, one level down or, for a page a page opens, two; pushed onto its navigation stack. Its raw value is the
/// identifier of the row that opens it (``SettingsID``).
enum SettingsPage: String, Hashable, CaseIterable {
    /// Presets.
    case presets = "settings.presets"
    /// Format.
    case formats = "settings.formats"
    /// Save To (issue #251).
    case savePhotosTo = "settings.savePhotosTo"
    /// HEIF and JPEG Copies.
    case copies = "settings.copies"
    /// All Photo Settings: the photo settings that aren't on the list.
    case allPhotoSettings = "settings.allPhotoSettings"
    /// LUTs (issue #362).
    case pictureStyles = "settings.pictureStyles"
    /// Photo Size.
    case photoSize = "settings.photoSize"
    /// Details in Each File.
    case details = "settings.details"
    /// When Sharing (issue #132).
    case whenSharing = "settings.whenSharing"
    /// Assistant Access.
    case assistantAccess = "settings.assistantAccess"
    /// Fast Shutter.
    case fastShutter = "settings.fastShutter"
    /// Shooting Modes (issue #172).
    case shootingModes = "settings.shootingModes"
    /// Camera Control.
    case cameraControl = "settings.cameraControl"
    /// Manual Controls (issue #441).
    case manualControls = "settings.manualControls"
    /// Video (issue #22).
    case video = "settings.video"
    /// Format, above Video.
    case videoFormat = "settings.video.format"
    /// Microphone, above Video.
    case videoMicrophone = "settings.video.microphone"
    /// Headphone Monitoring, above Video.
    case videoMonitoring = "settings.video.monitoring"
    /// Save To, above Video (issue #251).
    case videoRecordTo = "settings.video.recordTo"
    /// Time-lapse, above Video.
    case videoTimeLapse = "settings.video.timeLapse"
    /// Watch Haptics, above Video.
    case videoWatchHaptics = "settings.video.watchHaptics"
    /// Viewfinder Overlays.
    case overlays = "settings.overlays"
    /// Overlay Opacity (issue #446).
    case overlayOpacity = "settings.overlayOpacity"
    /// Accessibility.
    case accessibility = "settings.accessibility"
    /// Honesty.
    case honesty = "settings.honesty"
    /// About and Licenses.
    case about = "settings.about"

    /// The row that opens the page.
    var id: SettingsID {
        // Every page's raw value is a row identifier (tested).
        SettingsID(rawValue: rawValue) ?? .more
    }
}

/// The page that names a new preset or renames a saved one, pushed above Presets in Settings.
///
/// It is a value in Settings' navigation stack, not a link's own destination, so it stays when
/// Settings changes its presentation: on iPad, Night Mode turned on moves Settings from its
/// popover to a sheet, which is built anew (item 42 of the 1.1 bug list).
struct PresetNamePage: Hashable {
    /// The preset being renamed, or `nil` for a new one.
    let editing: UUID?

    /// Creates the page's value.
    ///
    /// - Parameter editing: The preset to rename, or `nil` to name a new one.
    init(editing: UUID?) {
        self.editing = editing
    }
}

/// Where Settings is and what it shows: the pushed pages, the search text and the row to scroll
/// to.
///
/// The camera screen keeps one for as long as Settings is open, outside the presentation, so
/// Settings stays on the same page when its presentation changes: from a popover to the night
/// mode sheet on iPad, or across a fold on the iPhone Duo. It is reset when Settings closes, so
/// Settings opens at its list again, as before.
@MainActor @Observable
final class SettingsNavigation {
    /// The Settings pages pushed above the Settings list, under any page of Help.
    private var pages: [SettingsPage] = []

    /// What the navigation stack shows above the Settings list: the Settings pages, then the
    /// preset name page (``PresetNamePage``) or the pages of Help pushed above them (``HelpTopicPage``, ``HelpHomePage`` and Help's own
    /// pages, which Help's links push themselves; `docs/design/manual-1.1.md`, 5.2).
    private(set) var stack = NavigationPath()

    /// The Settings pages pushed above the Settings list. Setting it shows those pages and closes
    /// any page of Help above them.
    var path: [SettingsPage] {
        get { pages }
        set {
            pages = newValue
            stack = NavigationPath(newValue)
            presetNameDraft = nil
        }
    }

    /// The name being typed on Save Preset or Rename Preset (``PresetNamePage``), kept here so
    /// it stays when Settings changes its presentation, or `nil` while neither page has one.
    var presetNameDraft: String?

    /// Takes the stack as the navigation stack changed it: Back, or a link that pushed a page of
    /// Help or the preset name page. Settings pages are pushed only through ``path``, so the
    /// stack grows only by those pages, and a Settings page leaves it only from the top. Any
    /// page pushed or closed ends a typed preset name: the name page starts empty, and a name
    /// written after the page closed isn't shown the next time. A new presentation of Settings
    /// gives a stack of the same length, which keeps the name.
    ///
    /// - Parameter newStack: The stack.
    func stackChanged(to newStack: NavigationPath) {
        if newStack.count != stack.count { presetNameDraft = nil }
        stack = newStack
        if newStack.count < pages.count { pages = Array(pages.prefix(newStack.count)) }
    }

    /// Pushes the preset name page above Presets: Save Preset, or Rename Preset for a saved
    /// preset. It starts with no typed name.
    ///
    /// - Parameter id: The preset to rename, or `nil` to name a new one.
    func pushPresetName(editing id: UUID?) {
        presetNameDraft = nil
        stack.append(PresetNamePage(editing: id))
    }

    /// Pushes a Help topic opened from a "?" or Learn More on a Settings page or row, above the
    /// page.
    ///
    /// - Parameters:
    ///   - topic: The topic.
    ///   - screen: The identifier of the page or row whose control opened it.
    func pushHelpTopic(_ topic: ManualTopicID, from screen: String) {
        stack.append(HelpTopicPage(topic: topic, screen: screen))
    }

    /// Pushes Help's home page above the Settings page shown.
    ///
    /// - Parameter search: The search to show on it: Settings search's text for "Search Help
    ///   for", or none.
    func pushHelpHome(search: String = "") {
        stack.append(HelpHomePage(search: search))
    }

    /// The search text.
    var searchText = ""

    /// The row to scroll to when its page shows, or `nil`.
    var scrollTarget: SettingsID?

    /// The Honesty entry that takes VoiceOver's focus when the Honesty page shows, once, or
    /// `nil`: set when the close-up hint opens Settings at its entry.
    var focusTarget: SettingsID?

    /// Creates a navigation at the Settings list.
    init() {}

    /// Shows an item: pushes its page and asks for its row to be scrolled into view. Ends a
    /// search.
    ///
    /// - Parameter id: The item.
    func open(_ id: SettingsID) {
        searchText = ""
        openSearchResult(id)
        focusTarget = id.page == .honesty ? id : nil
    }

    /// Shows a search result: pushes its page and asks for its row to be scrolled into view.
    /// The search stays, so going back shows the same text and results
    /// (`docs/design/night-search-field.md`, section 3, "Choose a result"). A row on the
    /// Settings list itself has no page to go back from: the search ends, so the list shows,
    /// scrolled to the row.
    ///
    /// - Parameter id: The result's item.
    func openSearchResult(_ id: SettingsID) {
        // The Help row opens Help, above the list; the search stays, for Back.
        if id == .help {
            path = []
            scrollTarget = nil
            pushHelpHome()
            return
        }
        if id.navigationPath.isEmpty { searchText = "" }
        path = id.navigationPath
        scrollTarget = id.scrollTarget
    }

    /// Whether Settings should open Quick Start over the list once it shows: set by
    /// ``openQuickStart()``, and cleared by the Settings screen as it opens the guide.
    private(set) var opensGuide = false

    /// Shows the Settings list at the Quick Start row, with the guide open over it, as Open
    /// Quick Start from Siri and Shortcuts asks (issue #195). Ends a search.
    func openQuickStart() {
        open(.howToUse)
        opensGuide = true
    }

    /// Records that the Settings screen opened the guide.
    func guideOpened() {
        opensGuide = false
    }

    /// Returns to the Settings list, with no search.
    func reset() {
        path = []
        searchText = ""
        scrollTarget = nil
        focusTarget = nil
    }
}

/// Opens Settings at an item. Call it like a function with a ``SettingsID``.
struct OpenSettingsAction {
    /// Opens Settings.
    private let handler: @MainActor (SettingsID) -> Void

    /// Creates the action.
    ///
    /// - Parameter handler: Opens Settings at the item, on the main actor.
    init(_ handler: @escaping @MainActor (SettingsID) -> Void) {
        self.handler = handler
    }

    /// Opens Settings at the item.
    ///
    /// - Parameter id: The page or row to show.
    @MainActor func callAsFunction(_ id: SettingsID) {
        handler(id)
    }
}

extension EnvironmentValues {
    /// Opens Settings at an item, or `nil` where Settings can't be opened. The camera screen
    /// sets it; the Photo Format sheet's All Photo Settings row and the Location
    /// warning's explanation use it, for example `openSettingsAt?(.photos)`.
    @Entry var openSettingsAt: OpenSettingsAction?
}

/// Scrolls a Settings page to the row ``SettingsNavigation/scrollTarget`` names when it shows,
/// once.
struct SettingsScrollTarget: ViewModifier {
    /// The navigation, or `nil` outside Settings.
    let navigation: SettingsNavigation?

    /// The page this is, or `nil` for the Settings list.
    let page: SettingsPage?

    /// Creates the modifier.
    ///
    /// - Parameters:
    ///   - navigation: The navigation, or `nil`.
    ///   - page: The page, or `nil` for the Settings list.
    init(navigation: SettingsNavigation?, page: SettingsPage?) {
        self.navigation = navigation
        self.page = page
    }

    /// The page, scrolled to its target row.
    ///
    /// - Parameter content: The page's form.
    func body(content: Content) -> some View {
        ScrollViewReader { proxy in
            content
                .onAppear { scroll(proxy) }
                .onChange(of: navigation?.scrollTarget) { _, _ in scroll(proxy) }
        }
    }

    /// Scrolls to the target when it is on this page, then clears it.
    ///
    /// - Parameter proxy: The scroll proxy.
    private func scroll(_ proxy: ScrollViewProxy) {
        guard let navigation, let target = navigation.scrollTarget, target.page == page else { return }
        navigation.scrollTarget = nil
        // After the push finishes, or the row isn't laid out yet.
        Task { @MainActor in
            // Centered, so the row and its section header are clear of the navigation bar.
            proxy.scrollTo(target, anchor: .center)
        }
    }
}

extension View {
    /// Gives a Settings row its stable identifier: the scroll identity search uses and the
    /// accessibility identifier.
    ///
    /// - Parameter id: The row's identifier.
    func settingsRow(_ id: SettingsID) -> some View {
        self.id(id).accessibilityIdentifier(id.rawValue)
    }

    /// Gives a Settings row that holds a control of its own, such as a menu picker, its stable
    /// identifier on a container element, so the control inside keeps its own element.
    ///
    /// - Parameter id: The row's identifier.
    func settingsContainerRow(_ id: SettingsID) -> some View {
        accessibilityElement(children: .contain).settingsRow(id)
    }
}

/// The names Settings shows and searches, as resources, so a row and its search entry always
/// use the same localized words.
enum SettingsText {
    /// The module's bundle, for the resources.
    static let bundle = LocalizedStringResource.BundleDescription.atURL(Bundle.module.bundleURL)

    // Groups.

    /// "Photos", the group header (its own key: "Photos" alone is a count).
    static let photos = LocalizedStringResource("Settings section: Photos", defaultValue: "Photos", bundle: bundle, comment: "Settings section header for the formats and look each photo is saved with (a heading, not a count).")
    /// "Privacy".
    static let privacy = LocalizedStringResource("Privacy", bundle: bundle, comment: "Settings row and screen title: which details are saved in each photo and video, and signing.")
    /// "Camera".
    static let camera = LocalizedStringResource("Camera", bundle: bundle, comment: "Settings section header for how the camera screen looks and works. Also the name of the menu with camera commands in the iPad menu bar.")
    /// "Screen".
    static let screen = LocalizedStringResource("Screen", bundle: bundle, comment: "Settings section header above the switches for what the camera screen shows: clean view, overlays, the Processed marker, night mode, Red Viewfinder and the Live Activity.")
    /// "More".
    static let more = LocalizedStringResource("More", bundle: bundle, comment: "Settings section header above Accessibility, Honesty and About.")

    // Rows and pages.

    /// "Presets".
    static let presets = LocalizedStringResource("Settings presets: title", defaultValue: "Presets", bundle: bundle, comment: "Settings row, screen title and camera tray item: named sets of every setting that can be applied at once.")
    /// "Factory Defaults".
    static let factoryDefaults = LocalizedStringResource("Factory Defaults", bundle: bundle, comment: "Built-in settings preset that returns every setting to what a fresh install has.")
    /// "Save Current Settings".
    static let saveCurrentSettings = LocalizedStringResource("Save Current Settings", bundle: bundle, comment: "Link that saves every current setting as a new named preset.")
    /// "Format", of photos.
    static let formats = LocalizedStringResource("Photos: Format", defaultValue: "Format", bundle: bundle, comment: "Settings row and screen title: the file formats each photo is saved in.")
    /// "Paired with RAW".
    static let pairedWithRAW = LocalizedStringResource("Paired with RAW", bundle: bundle, comment: "Picker: which processed copy (HEIF or JPEG), if any, is saved together with the RAW as one photo. RAW is a file format name.")
    /// "Save To", of photos.
    static let savePhotosTo = LocalizedStringResource("Photos: Save To", defaultValue: "Save To", bundle: bundle, comment: "Settings row, its page's title and its Voice Control name: where photos are saved, the Photos app or an external drive (issue #251).")
    /// "HEIF and JPEG Copies".
    static let copies = LocalizedStringResource("HEIF and JPEG Copies", bundle: bundle, comment: "Settings row and screen title: how the HEIF and JPEG copies are developed from the RAW, and their file options. HEIF, JPEG and RAW are file format names.")
    /// "Development".
    static let development = LocalizedStringResource("Settings section: Development", defaultValue: "Development", bundle: bundle, comment: "Section header on the HEIF and JPEG Copies page, and its Settings search result: how the app develops the HEIF and JPEG copies from the RAW (no tone curve). A heading, not a choice.")
    /// "Lens Correction", the switch on HEIF and JPEG Copies.
    static let copiesLensCorrection = LocalizedStringResource("Lens Correction", table: "Honesty", bundle: bundle, comment: "Switch on the HEIF and JPEG Copies page, and its Settings search result: when on, the HEIF and JPEG copies are developed with the camera's lens correction data. It is processing, and off by default. Must not claim more than the English. Approved by the maintainer, 2026-12-27.")
    /// "Color Space".
    static let colorSpace = LocalizedStringResource("Color Space", bundle: bundle, comment: "Picker: the color space of the HEIF and JPEG copies (Display P3 or sRGB).")
    /// "Restore Defaults".
    static let restoreDefaults = LocalizedStringResource("Restore Defaults", bundle: bundle, comment: "Button that sets every file option back to its default.")
    /// "LUTs" (issue #362).
    static let pictureStyles = LocalizedStringResource("LUTs", bundle: bundle, comment: "Settings row and screen title: the person's own color LUTs (.cube files) that can be applied to the HEIF and JPEG copies.")
    /// "Active LUT".
    static let pictureStyleInUse = LocalizedStringResource("Active LUT", bundle: bundle, comment: "Picker on LUTs: which of the person's LUTs the HEIF and JPEG copies use now, or None.")
    /// "None", the choice of no picture style.
    static let noPictureStyle = LocalizedStringResource("LUT: none", defaultValue: "None", bundle: bundle, comment: "The choice of no LUT: copies are saved without a LUT. Also the LUTs row's value then.")
    /// "Add", the LUTs row's value while no style is imported.
    static let addPictureStyles = LocalizedStringResource("LUTs: add", defaultValue: "Add", bundle: bundle, comment: "The LUTs row's value on the main Settings screen when no LUT has been imported yet: it leads to the page where the person adds LUTs.")
    /// "Import .cube Files".
    static let importPictureStyles = LocalizedStringResource("Import .cube Files", bundle: bundle, comment: "Button on LUTs that opens the Files picker to add LUTs. .cube is a file name extension; keep it unchanged.")
    /// "Export Backup".
    static let exportPictureStyles = LocalizedStringResource("Export Backup", bundle: bundle, comment: "Button on LUTs that saves every LUT, with their names, order and switches, as one ZIP file.")
    /// "Tone Curve with LUTs".
    static let toneCurveWithStyles = LocalizedStringResource("Tone Curve with LUTs", table: "Honesty", bundle: bundle, comment: "Switch on LUTs: a copy with a LUT is developed with Apple's standard tone curve before the LUT. Approved by the maintainer, 2026-12-24.")
    /// "Also Save Unmodified".
    static let alsoSaveUnmodified = LocalizedStringResource("Also Save Unmodified", table: "Honesty", bundle: bundle, comment: "Switch on LUTs: with a LUT in use, the copy without the LUT is saved too. Approved by the maintainer, 2026-12-21.")
    /// "LUT in RAW Files".
    static let pictureStyleInRAW = LocalizedStringResource("LUT in RAW Files", table: "Honesty", bundle: bundle, comment: "Switch on LUTs: whether a RAW file holds the LUT in use as settings for RAW editors. RAW is a file format name. Approved by the maintainer, 2026-12-24.")
    /// "Show LUT Name".
    static let showStyleName = LocalizedStringResource("Show LUT Name", bundle: bundle, comment: "Switch on LUTs: whether the camera shows the name of the LUT in use next to the photo format.")
    /// "Show Swipe Hint", the switch for the hint a swipe shows with no picture style turned on.
    static let showSwipeHint = LocalizedStringResource("Show Swipe Hint", bundle: bundle, comment: "Switch on LUTs: whether a sideways swipe on the camera with no LUT turned on shows a hint that leads to LUTs.")
    /// "LUT Name", on Details in Each File.
    static let pictureStyleName = LocalizedStringResource("LUT Name", table: "Honesty", bundle: bundle, comment: "Switch on Details in Each File: whether a photo saved with a LUT names the LUT in its Content Credentials. Approved by the maintainer, 2026-12-24.")
    /// "Photo Size".
    static let photoSize = LocalizedStringResource("Photo Size", bundle: bundle, comment: "Settings row and screen title: the size of photos from lenses that offer more than one.")
    /// "Mirror Front Camera".
    static let mirrorFrontCamera = LocalizedStringResource("Mirror Front Camera", bundle: bundle, comment: "Switch: front camera photos are saved mirrored, as the viewfinder shows them.")
    /// "Distortion Correction".
    static let distortionCorrection = LocalizedStringResource("Distortion Correction", bundle: bundle, comment: "Switch: lets the camera correct lens distortion (the bending of straight lines near the edges) in processed photos, on lenses that allow it. RAW files are never corrected.")
    /// "Details in Each File".
    static let details = LocalizedStringResource("Details in Each File", table: "Honesty", bundle: bundle, comment: "Settings row and screen title: which optional details, such as the location, date or camera model, are saved in each photo and video. Replaces Choose Details. Approved by the maintainer, 2026-12-19. Honesty wording: a fluent speaker must review every translation before release.")
    /// "Remove All Optional Details".
    static let removeAll = LocalizedStringResource("Remove All Optional Details", table: "Honesty", bundle: bundle, comment: "Master switch: when on, photos keep only the details they need to open. Honesty wording: a fluent speaker must review every translation before release.")
    /// "Color Space Tags".
    static let colorSpaceTags = LocalizedStringResource("Color Space Tags", table: "Honesty", bundle: bundle, comment: "Switch: HEIF and JPEG copies carry the tags that name their color space and the order of their color channels. Approved by the maintainer, 2026-12-28. Honesty wording: a fluent speaker must review every translation before release.")
    /// "Note Unrecognized Entries".
    static let noteUnrecognizedEntries = LocalizedStringResource("Note Unrecognized Entries", table: "Honesty", bundle: bundle, comment: "Switch on Details in Each File: whether the app says, after saving, that a file holds an entry it doesn't recognize. Must not claim more than the English. Approved by the maintainer, 2026-12-30.")
    /// "Preview in RAW Files".
    static let rawPreview = LocalizedStringResource("Preview in RAW Files", table: "Honesty", bundle: bundle, comment: "Switch on Details in Each File: whether each RAW file holds the small preview picture file browsers show. RAW is a file format name. Approved by the maintainer, 2026-12-24.")
    /// "Always Saved".
    static let alwaysSaved = LocalizedStringResource("Always Saved", table: "Honesty", bundle: bundle, comment: "Section header above the details every photo keeps. Honesty wording: a fluent speaker must review every translation before release.")
    /// "Sign Each File".
    static let signEachPhoto = LocalizedStringResource("Sign Each File", table: "Honesty", bundle: bundle, comment: "Switch that adds a Content Credentials signature to each photo and video. Honesty wording: a fluent speaker must review every translation before release. Approved by the maintainer, 2026-12-23.")
    /// "When Sharing" (string 101).
    static let whenSharing = LocalizedStringResource("When Sharing", bundle: bundle, comment: "Settings › Privacy row, its page title and its Voice Control name: what Share… in the app shares, the file as saved or a copy without optional details (issue #132). A name in the app's Settings. Draft wording for the string review.")
    /// "Neutral File Names" (string 110).
    static let neutralFileNames = LocalizedStringResource("Neutral File Names", table: "Honesty", bundle: bundle, comment: "Switch on Details in Each File, under Date and Time: when on, every name the app gives a file is random, also when the file holds its date and time (issue #133). A name in the app's Settings. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0.")
    /// "Assistant Access" (issue #82).
    static let assistantAccess = LocalizedStringResource("Assistant Access", table: "Honesty", bundle: bundle, comment: "Settings row, page title and switch: whether Siri, Shortcuts and other assistants can use the app's actions. A name in the app's Settings.")
    /// "Ask First", on the Assistant Access page.
    static let askFirst = LocalizedStringResource("Ask First", table: "Honesty", bundle: bundle, comment: "Section header and setting on the app's Assistant Access page: when the app asks before an assistant's action runs. A name in the app's Settings.")
    /// "Fast Shutter".
    static let fastShutter = LocalizedStringResource("Fast Shutter", bundle: bundle, comment: "Setting and quick control: how fast a shutter full auto prefers, to avoid blur.")
    /// "Optical Stabilization", from `Honesty.xcstrings`.
    static let opticalStabilization = LocalizedStringResource("Optical Stabilization", table: "Honesty", bundle: bundle, comment: "Switch in the Camera group in Settings, its Voice Control name and its Settings search result: when on, the camera steadies a photo optically, by moving its lens to counter hand shake. The lens moves; the picture is not processed. Off by default. Must not claim more than the English: it must not promise a sharp photo. Approved by the maintainer, 2026-12-27.")
    /// "Focus on Faces".
    static let focusOnFaces = LocalizedStringResource("Focus on Faces", bundle: bundle, comment: "Settings switch and its Voice Control name: whether faces the camera finds steer the app's autofocus and auto exposure. Replaces Face Detection. The same name as the Shortcuts action Set Focus on Faces; use the same translation.")
    /// "Camera Control".
    static let cameraControl = LocalizedStringResource("Camera Control", bundle: bundle, comment: "Row in Settings › Camera, its page's title and its Voice Control name: chooses what a light press on the iPhone's Camera Control changes. Camera Control is Apple's name for the button on the side of some iPhones; use Apple's translation.")
    /// "Manual Controls": the row and page in Settings.
    static let manualControls = LocalizedStringResource("Manual Controls", bundle: bundle, comment: "Switch that shows manual exposure controls on the camera screen.")
    /// "Lock Controls": the switch, and the tile it adds to Q.
    static let lockControls = LocalizedStringResource("Lock Controls", bundle: bundle, comment: "Switch in Settings › Camera, its Voice Control name, and the tile in the Quick Menu that it adds. The tile stops touches on the camera's controls from doing anything, so that nothing changes by accident; the shutter still works. Approved by the maintainer, 2026-12-28.")
    /// "Pinch".
    static let pinch = LocalizedStringResource("Pinch", bundle: bundle, comment: "Setting in Settings › Camera: what a pinch on the camera picture does (Switch Lenses or Off). The gesture of two fingers moving apart or together; not zoom.")
    /// "Shutter Sound" (issue #128): the switch in Settings › Camera and the row on the
    /// Accessibility page (strings 1 and 7).
    static let shutterSound = LocalizedStringResource("Shutter Sound", bundle: bundle, comment: "Switch on All Photo Settings, in Settings, its Voice Control name, and the row on the Accessibility page that opens it: whether iOS plays its shutter sound for each photo (issue #128).")
    /// "Camera Modes": photos and videos, or one of them only (issue #22, string VT94).
    static let cameraModes = LocalizedStringResource("Camera Modes", bundle: bundle, comment: "Menu in Settings › Camera and its Voice Control name: what the camera offers, Photo and Video, Photo Only or Video Only (issue #22, string VT94).")
    /// "Shooting Modes" (issue #172, string 169).
    static let shootingModes = LocalizedStringResource("Shooting Modes", bundle: bundle, comment: "Row on All Photo Settings, in Settings, its page's title and its Voice Control name: chooses which shooting modes (Single, Timer, Burst and the others) the row above the shutter shows (issue #172).")
    /// "Video".
    static let video = LocalizedStringResource("Settings: Video", defaultValue: "Video", bundle: bundle, comment: "Heading of the Video group on the Settings list, under the Photos group, and the title of the Video page: every choice for recording video (issue #22).")
    /// "All Photo Settings": the Photos group's last row and its page (the maintainer's decision of
    /// 2026-12-28), and the Photo Format sheet's button, which opens the Photos group.
    static let allPhotoSettings = LocalizedStringResource("All Photo Settings", bundle: bundle, comment: "Button on the Photo Format sheet, which closes the sheet and opens Settings at the Photos group; and the last row of the Photos group in Settings, its page's title and its Voice Control name: the page holds the photo settings that aren't on the list (HEIF and JPEG copies, photo size, mirror front camera).")
    /// "All Video Settings": the Video group's last row, under the heading "Video" (the maintainer's
    /// decision of 2026-12-28). The page it opens keeps the title "Video".
    static let allVideoSettings = LocalizedStringResource("All Video Settings", bundle: bundle, comment: "The Video group's row on the Settings list, last in the group, and its Voice Control name: opens the Video page, which holds the choices for recording video that aren't on the list (issue #22). The group's heading above it is \"Video\", so the row says what it opens; it matches \"All Photo Settings\" on the Photo Format sheet.")
    /// "Format".
    static let videoFormat = LocalizedStringResource("Video: Format", defaultValue: "Format", bundle: bundle, comment: "Row of the Video group on the Settings list, its page's title and its Voice Control name: the format videos are recorded in, such as Apple Log in ProRes (issue #22).")
    /// "Resolution".
    static let videoResolution = LocalizedStringResource("Resolution", bundle: bundle, comment: "Row in What's in This Video: the size the video was recorded in, such as 4K (issue #22). Not a setting: every video has the largest size its format and frame rate have.")
    /// "Frame Rate".
    static let videoFrameRate = LocalizedStringResource("Frame Rate", bundle: bundle, comment: "Row on the Format page of Video in Settings, under the formats, and its Voice Control name: how many frames a second videos are recorded at (issue #22).")
    /// "Keep Shutter Angle".
    static let videoKeepShutterAngle = LocalizedStringResource("Keep Shutter Angle", bundle: bundle, comment: "Switch on the Video page in Settings and its Voice Control name: a shutter speed set by hand changes with the frame rate, so that the shutter angle stays the same (issue #22, string VT105). Shutter angle is the film camera term.")
    /// "Show Shutter Angle".
    static let videoShowShutterAngle = LocalizedStringResource("Show Shutter Angle", bundle: bundle, comment: "Switch on the Video page in Settings and its Voice Control name: the camera shows the shutter's angle, such as 180°, beside the shutter speed in Video (issue #22). Shutter angle is the film camera term.")
    /// "Clean Picture on Monitor".
    static let videoCleanMonitor = LocalizedStringResource("Clean Picture on Monitor", bundle: bundle, comment: "Switch on the Video page in Settings and its Voice Control name: in Video, a monitor or television connected to the iPhone shows only the camera's picture, without the controls. \"Clean\" is the film and broadcast term for a picture with nothing drawn over it (clean feed). Approved by the maintainer, 2026-12-28.")
    /// "Smooth Autofocus".
    static let videoSmoothFocus = LocalizedStringResource("Smooth Autofocus", bundle: bundle, comment: "Switch on the Video page in Settings and its Voice Control name: autofocus moves the lens more slowly, so focus changes look smoother in a video (decision V44, string VT96). The same name as the choice of the Shortcuts action Set Video Option; use the same translation.")
    /// "iOS Sound Processing".
    static let videoSoundProcessing = LocalizedStringResource("iOS Sound Processing", bundle: bundle, comment: "Switch on the Video page in Settings and its Voice Control name: lets iOS process the sound of videos as it does for video recording; off by default, so the app asks iOS for the least sound processing it has (issue #22). iOS is the system's name. The same name as the choice of the Shortcuts action Set Video Option; use the same translation. Approved by the maintainer, 2026-12-29.")
    /// "Stabilization".
    static let videoStabilization = LocalizedStringResource("Stabilization", bundle: bundle, comment: "Setting on the Video page in Settings and its Voice Control name: how strongly the recorded picture is steadied, Off by default (issue #22).")
    /// "Lock Exposure and White Balance".
    static let videoLockExposureAndWhiteBalance = LocalizedStringResource("Lock Exposure and White Balance", bundle: bundle, comment: "Switch on the Video page in Settings and its Voice Control name, and the name of its pill on the camera: exposure and white balance stay as they are while a video is recorded (issue #22, string VT108).")
    /// "Sound".
    static let videoSound = LocalizedStringResource("Video: Sound", defaultValue: "Sound", bundle: bundle, comment: "Switch on the Video page in Settings and its Voice Control name, and the tile in the camera's quick menu: records sound with videos (issue #22).")
    /// "Microphone".
    static let videoMicrophone = LocalizedStringResource("Microphone", bundle: bundle, comment: "Row on the Video page in Settings, its page's title and its Voice Control name: which microphone records the sound of videos (issue #22).")
    /// "Uncompressed Sound".
    static let videoUncompressedSound = LocalizedStringResource("Uncompressed Sound", bundle: bundle, comment: "Switch on the Video page in Settings and its Voice Control name: the sound of videos is recorded without compression (issue #22). The same name as the choice of the Shortcuts action Set Video Option; use the same translation.")
    /// "Headphone Monitoring".
    static let videoMonitoring = LocalizedStringResource("Headphone Monitoring", bundle: bundle, comment: "Row on the Video page in Settings, its page's title, and the switch there: hear the sound being recorded in headphones (issue #22, string VT52).")
    /// "Save To", of videos.
    static let videoRecordTo = LocalizedStringResource("Video: Save To", defaultValue: "Save To", bundle: bundle, comment: "Row of the Video group on the Settings list, its page's title and its Voice Control name: where videos are recorded to, this iPhone or an external drive (issue #251).")
    /// "Pro Video Storage".
    static let videoReservedStorage = LocalizedStringResource("Pro Video Storage", bundle: bundle, comment: "Row on the Video page in Settings and its Voice Control name: the space iOS keeps free for ProRes videos (issue #22). It is Apple's name for it: use the words of iOS Settings in your language.")
    /// "Finish Saving While Locked".
    static let videoFinishSavingWhileLocked = LocalizedStringResource("Finish Saving While Locked", bundle: bundle, comment: "Switch on the Video page in Settings and its Voice Control name: when the device locks, a video that is still being saved can finish (issue #22).")
    /// "Time-lapse".
    static let videoTimeLapse = LocalizedStringResource("Time-lapse", bundle: bundle, comment: "Row on the Video page in Settings, its page's title, the page's switch and their Voice Control name: records one frame every few seconds, so the video plays faster than life (issue #22).")

    /// The Photo While Recording row's title.
    static let videoPhotoWhileRecording = LocalizedStringResource("Photo While Recording", bundle: bundle, comment: "Row on the Video page in Settings: what a photo taken during a recording is saved as, or that none can be taken (issue #22). Its choices are RAW When Available, HEIF and Off.")

    /// The Slow Motion Playback row's title.
    static let videoSlowMotionPlayback = LocalizedStringResource("Slow Motion Playback", bundle: bundle, comment: "Row on the Video page in Settings: whether a video of a high frame rate is marked to play in slow motion or at full speed (issue #22). Its choices are At the Rate Recorded and Marked as Slow Motion.")
    /// "Normal Contrast LUT".
    static let videoNormalContrast = LocalizedStringResource("Normal Contrast LUT", bundle: bundle, comment: "Switch on the Video page in Settings and in Manual Tools, and its Voice Control name: the camera shows Log video with the contrast of ordinary video, through a color table (a LUT) of the app's own (issues #22 and #393, string VT86). Name chosen by the maintainer, 2026-12-28.")
    /// "Frame Guides".
    static let videoFrameGuides = LocalizedStringResource("Frame Guides", bundle: bundle, comment: "Row on the Video page in Settings, a menu in Manual Tools, the name of its pill on the camera, and their Voice Control name: lines on the picture that show the shape of another frame, such as 2.39:1 (issue #22, string VT57).")
    /// "Safe Area".
    static let videoSafeArea = LocalizedStringResource("Safe Area", bundle: bundle, comment: "Switch on the Video page in Settings and in Manual Tools, the name of its pill on the camera, and their Voice Control name: a box on the picture, smaller than the frame, that shows how far titles and faces should stay from the edges. The usual term in film making and television.")
    /// "Red Frame While Recording".
    static let videoRedFrame = LocalizedStringResource("Red Frame While Recording", bundle: bundle, comment: "Switch on the Video page in Settings and its Voice Control name: a red frame around the picture while a video is being recorded (issue #22, string VT32).")
    /// "Too Bright Hint".
    static let videoTooBrightHint = LocalizedStringResource("Too Bright Hint", bundle: bundle, comment: "Switch on the Video page in Settings and its Voice Control name: whether the camera shows a hint when a video is too bright for the shutter speed the person set. Approved by the maintainer, 2026-12-28.")
    /// "Flicker Hint" (string VT115).
    static let videoFlickerHint = LocalizedStringResource("Flicker Hint", bundle: bundle, comment: "Switch on the Video page in Settings and its Voice Control name: whether the camera shows a hint when lights may flicker in a video (string VT115). Approved by the maintainer, 2026-12-27.")
    /// "Theme Color for Recording".
    static let videoThemeColor = LocalizedStringResource("Theme Color for Recording", bundle: bundle, comment: "Switch on the Video page in Settings and its Voice Control name: the record button, the dot beside REC and the frame around the picture have the theme's color instead of red (issue #22).")
    /// "Watch Haptics".
    static let videoWatchHaptics = LocalizedStringResource("Watch Haptics", bundle: bundle, comment: "Row on the Video page in Settings, its page's title, the page's main switch and their Voice Control name: taps on the Apple Watch when a video recording starts, is saved or fails (issue #22, string VT35).")
    /// "Start in Clean View".
    static let startInCleanView = LocalizedStringResource("Start in Clean View", bundle: bundle, comment: "Switch: the camera opens with only the viewfinder and the shutter. Also the link on page 5 of the how-to-use guide, which closes the guide and opens Settings at this switch (issue #174).")
    /// "Last Photo Opens" (issue #263, string 517).
    static let lastPhotoOpens = LocalizedStringResource("Last Photo Opens", bundle: bundle, comment: "Name of the setting in Settings › Screen that chooses what a tap on Last Photo, the small picture beside the shutter, opens: Photos or the viewer. \"Last Photo\" is that button's name; use its translation.")
    /// "Viewfinder Overlays".
    static let overlays = LocalizedStringResource("Viewfinder Overlays", bundle: bundle, comment: "Settings row and screen title: the grid, level, focus peaking, histogram and live readout drawn over the viewfinder.")
    /// "Overlay Opacity".
    static let overlayOpacity = LocalizedStringResource("Overlay Opacity", bundle: bundle, comment: "Row in Settings › Screen, its page's title and their Voice Control name: how solid the backgrounds of everything the camera draws over the picture are, from 10% to 100% (issue #446).")
    /// "Grid".
    static let grid = LocalizedStringResource("Grid", bundle: bundle, comment: "Name of the switch and quick control that draws guide lines over the viewfinder.")
    /// "Grid Style".
    static let gridStyle = LocalizedStringResource("Grid Style", bundle: bundle, comment: "Picker for which guide lines the grid draws.")
    /// "Level".
    static let level = LocalizedStringResource("Level", bundle: bundle, comment: "Name of the horizon level shown over the viewfinder, and of its switch.")
    /// "Focus Peaking".
    static let focusPeaking = LocalizedStringResource("Focus Peaking", bundle: bundle, comment: "Name of the switch that highlights in-focus edges over the viewfinder.")
    /// "Histogram".
    static let histogram = LocalizedStringResource("Histogram", bundle: bundle, comment: "Name of the live brightness histogram over the picture, and of its switch.")
    /// "Live Camera Readout".
    static let liveReadout = LocalizedStringResource("Live Camera Readout", bundle: bundle, comment: "Name of the optional overlay that lists the camera's live technical values (shutter, ISO, focus, white balance, and so on), and of its switch.")
    /// "Show Processed Marker".
    static let showProcessedMarker = LocalizedStringResource("Show Processed Marker", bundle: bundle, comment: "Switch and its Voice Control name: whether the camera shows the Processed marker before a photo on a lens that can't save RAW. \"Processed\" is the marker's word; use the same translation. RAW is a file format name.")
    /// "Show No RAW on Lens Buttons" (issue #267, string 529).
    static let showNoRAWOnLensButtons = LocalizedStringResource("Show No RAW on Lens Buttons", bundle: bundle, comment: "Switch on All Photo Settings, in Settings, and its Voice Control name: whether a lens button says \"No RAW\" under a lens that can't save RAW (issue #267). \"No RAW\" is the words under the lens button; use the same translation. RAW is a file format name.")
    /// Keep Scopes and Readout, for photos and for videos (issue #447).
    static let keepScopesAndReadout = LocalizedStringResource("Keep Scopes and Readout", bundle: bundle, comment: "Switch in Settings, under \"When controls are hidden\", on All Photo Settings for photos and on the Video page for videos: the histogram, waveform, vectorscope and Live Camera Readout stay on the camera while the controls are hidden; in Video the sound meter and the format line too (issue #447).")
    /// Keep Guides and Exposure Aids, for photos and for videos.
    static let keepGuidesAndExposureAids = LocalizedStringResource("Keep Guides and Exposure Aids", bundle: bundle, comment: "Switch in Settings, under \"When controls are hidden\", on All Photo Settings for photos and on the Video page for videos: the grid, level, frame guides, focus peaking, zebras and false color stay on the camera while the controls are hidden (issue #447).")
    /// "Show Steady Hint" (issue #178, string 172).
    static let showSteadyHint = LocalizedStringResource("Show Steady Hint", bundle: bundle, comment: "Switch on All Photo Settings, in Settings, and its Voice Control name: whether the camera shows the hint \"Hold it steady or use a tripod.\" when the shutter is slow for hand-holding (issue #178).")
    /// "Too Close Hint".
    static let tooCloseHint = LocalizedStringResource("Too Close Hint", bundle: bundle, comment: "Switch in Settings › Screen, and its Voice Control name: whether the camera shows the hint \"The subject may be too close to focus.\", in Photo and in Video.")
    /// "Lens Buttons in mm".
    static let lensButtonsInMillimeters = LocalizedStringResource("Lens Buttons in mm", bundle: bundle, comment: "Switch in Settings › Screen, and its Voice Control name: whether the camera's lens buttons show each lens's 35 mm equivalent focal length in millimeters, such as 24, in place of 1×. mm is the unit millimeters.")
    /// "Night Mode".
    static let nightMode = LocalizedStringResource("Night Mode", bundle: bundle, comment: "Switch and its Voice Control name: shows the app's screens in red on black for working in the dark.")
    /// "Keep Night Mode After Astro".
    static let keepNightModeAfterAstro = LocalizedStringResource("Keep Night Mode After Astro", bundle: bundle, comment: "Switch and its Voice Control name: night mode stays on after leaving Astro, the night sky drive mode, instead of going back off. Night Mode and Astro are names of the app's features; use their translations.")
    /// "Red Viewfinder".
    static let redViewfinder = LocalizedStringResource("Red Viewfinder", bundle: bundle, comment: "Switch: in night mode, the live camera picture on screen is shown in red too.")
    /// "Keep Screen On".
    static let keepScreenOn = LocalizedStringResource("Keep Screen On", bundle: bundle, comment: "Switch and its Voice Control name: while the camera is showing, the screen doesn't lock by itself for up to 30 minutes after the last touch or photo. Draft wording for the Honesty review (issue #97).")
    /// "Dim After" (issue #119).
    static let dimAfter = LocalizedStringResource("Dim After", bundle: bundle, comment: "Menu in Settings › Screen, under Keep Screen On, and its Voice Control name: how long the screen waits without a touch or photo before it dims (1, 2 or 5 minutes, or Never). Draft wording for the Honesty review (issue #119).")
    /// "Light Meter", the group header (issue #391): the same string as the page's title.
    static let lightMeter = LocalizedStringResource("Light Meter", bundle: bundle, comment: "Row in Manual Tools, tile in the Quick Menu, and the title of the page they open: a reflected-light meter that uses the camera's own exposure reading.")
    /// "Calibration" (issue #391).
    static let matchYourMeter = LocalizedStringResource("Calibration", bundle: bundle, comment: "Settings › Light Meter, stepper and its Voice Control name: the stops the app's Light Meter adds to its reading so it agrees with a light meter the person owns and trusts. Say match, never calibrate.")
    /// "Live Activity".
    static let liveActivity = LocalizedStringResource("Live Activity", bundle: bundle, comment: "Switch and its Voice Control name: shows interval shooting, astro frames, a burst or the self-timer on the Lock Screen and in the Dynamic Island. Live Activity is the name of the iOS feature: use its name in the language's iOS.")
    /// The Live Activity switch's explanation (issue #282, string 539): one wording that is true
    /// on every device, since iOS has no API that says whether a device has a Dynamic Island.
    static let liveActivityExplanation = LocalizedStringResource(
        "Shows a series' progress on the Lock Screen, and in the Dynamic Island on iPhones that have one, when you leave Photivra Nope Camera. Counts only; the app sends nothing.",
        table: "Honesty", bundle: bundle,
        comment: "Explains the Live Activity switch. Privacy wording: the Live Activity shows only counts and status, and nothing is sent. The Dynamic Island is named only for iPhones that have one: iPads and some iPhones don't (issue #282). Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Lock Screen and Dynamic Island are names of iOS features: use their names in the language's iOS. \"the app sends nothing\": iOS itself may show the Live Activity on other devices (see Live Activities on Other Devices). Must not claim more than the English. Honesty wording: a fluent speaker must review every translation before release. Approved by the maintainer, 2026-12-21.")
    /// "Accessibility".
    static let accessibility = LocalizedStringResource("Accessibility", bundle: bundle, comment: "Settings row and screen title: taking photos without looking at the screen (hardware buttons, haptics, spoken feedback).")
    /// "Honesty".
    static let honesty = LocalizedStringResource("Honesty", table: "Honesty", bundle: bundle, comment: "Settings row and screen title: what the app does and doesn't do, and what it can't control. Honesty wording: a fluent speaker must review every translation before release.")
    /// "Lenses Never Switch on Their Own": the Honesty entry on close-up focus, its heading and
    /// its name in Settings (docs/design/device-feedback-1.0.md, section 3).
    static let honestyCloseUpFocus = LocalizedStringResource(
        "Lenses Never Switch on Their Own", table: "Honesty", bundle: bundle,
        comment: "Honesty heading: the app never changes lenses by itself, not even for a close-up. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0.")
    /// "About and Licenses".
    static let about = LocalizedStringResource("About and Licenses", bundle: bundle, comment: "Settings row and screen title: version, license and third-party notices.")
    /// "License".
    static let license = LocalizedStringResource("License", bundle: bundle, comment: "Title of the screen showing the full license text.")
    /// "Notices and Trademarks".
    static let noticesAndTrademarks = LocalizedStringResource("Notices and Trademarks", bundle: bundle, comment: "Row and screen title for the copyright, trademark and third-party notices.")
    /// "Quick Start": the guide's title, on its row in More (issues #117 and #237).
    static let howToUse = GuideText.title
    /// "Send Feedback", on About (issue #144).
    static let sendFeedback = LocalizedStringResource("Send Feedback", bundle: bundle, comment: "Row on the About screen that opens the mail app with a message to the project's address. The app sends nothing itself.")
    /// "Report a Problem on GitHub", on About (issue #144).
    static let reportProblem = LocalizedStringResource("Report a Problem on GitHub", bundle: bundle, comment: "Row on the About screen that opens the project's issues on GitHub in the browser. GitHub is a product name; keep it unchanged.")
    /// "Rate or Review".
    static let rateOrReview = LocalizedStringResource("Rate or Review", bundle: bundle, comment: "Link on the About screen that opens the App Store's page for writing a rating or review of the app. A label, not a request: it names what the page offers.")

    /// The name of the row that opens a page: the page's name, except for Video, whose row is
    /// last under the heading "Video" and says "All Video Settings", as Photos' last row says "All
    /// Photo Settings".
    ///
    /// - Parameter page: The page the row opens.
    /// - Returns: The localized name of the row.
    static func rowTitle(of page: SettingsPage) -> LocalizedStringResource {
        page == .video ? allVideoSettings : title(of: page.id)
    }

    /// "Photo Format": what Voice Control also calls the Photos group's Format row, which shows the same
    /// word as the Video group's.
    static let photoFormatSpoken = LocalizedStringResource("Photos: Format, spoken", defaultValue: "Photo Format", bundle: bundle, comment: "Voice Control name of the Format row of the Photos group on the Settings list, never shown: the row says \"Format\", as the Video group's row does, so each also answers to a name of its own.")

    /// "Video Format": what Voice Control also calls the Video group's Format row.
    static let videoFormatSpoken = LocalizedStringResource("Video: Format, spoken", defaultValue: "Video Format", bundle: bundle, comment: "Voice Control name of the Format row of the Video group on the Settings list, never shown: the row says \"Format\", as the Photos group's row does, so each also answers to a name of its own.")

    /// "Save Photos To": what Voice Control also calls the Photos group's Save To row.
    static let savePhotosToSpoken = LocalizedStringResource("Photos: Save To, spoken", defaultValue: "Save Photos To", bundle: bundle, comment: "Voice Control name of the Save To row of the Photos group on the Settings list, never shown: the row says \"Save To\", as the Video group's row does, so each also answers to a name of its own.")

    /// "Save Videos To": what Voice Control also calls the Video group's Save To row.
    static let saveVideosToSpoken = LocalizedStringResource("Video: Save To, spoken", defaultValue: "Save Videos To", bundle: bundle, comment: "Voice Control name of the Save To row of the Video group on the Settings list, never shown: the row says \"Save To\", as the Photos group's row does, so each also answers to a name of its own.")

    /// The names Voice Control knows a page's row by: a name of its own first, for the rows whose
    /// title another row on the Settings list shows too (Format and Save To, under Photos and under
    /// Video), then the title the row shows. "Tap Format" alone has to ask which of the two is meant;
    /// "Tap Photo Format" doesn't. The row's text and what VoiceOver reads don't change.
    ///
    /// - Parameter page: The page the row opens.
    /// - Returns: The localized names, the one to prefer first; the title alone for every other row.
    static func voiceControlNames(of page: SettingsPage) -> [LocalizedStringResource] {
        let own: LocalizedStringResource? =
            switch page {
            case .formats: photoFormatSpoken
            case .videoFormat: videoFormatSpoken
            case .savePhotosTo: savePhotosToSpoken
            case .videoRecordTo: saveVideosToSpoken
            default: nil
            }
        return [own, rowTitle(of: page)].compactMap(\.self)
    }

    /// An item's name, as its row shows it; for Video, the name of its heading and its page.
    ///
    /// - Parameter id: The item.
    /// - Returns: The localized name.
    static func title(of id: SettingsID) -> LocalizedStringResource {
        switch id {
        case .photos: photos
        case .privacy: privacy
        case .camera: camera
        case .screen: screen
        case .lightMeter: lightMeter
        case .matchYourMeter: matchYourMeter
        case .more: more
        case .presets: presets
        case .factoryDefaults: factoryDefaults
        case .saveCurrentSettings: saveCurrentSettings
        case .formats: formats
        case .pairedWithRAW: pairedWithRAW
        case .savePhotosTo: savePhotosTo
        case .copies: copies
        case .allPhotoSettings: allPhotoSettings
        case .copiesDevelopment: development
        case .copiesLensCorrection: copiesLensCorrection
        case .colorSpace: colorSpace
        case .copiesRestoreDefaults: restoreDefaults
        case .pictureStyles: pictureStyles
        case .pictureStyleInUse: pictureStyleInUse
        case .importPictureStyles: importPictureStyles
        case .exportPictureStyles: exportPictureStyles
        case .toneCurveWithStyles: toneCurveWithStyles
        case .alsoSaveUnmodified, .videoAlsoSaveUnmodified: alsoSaveUnmodified
        case .pictureStyleInRAW: pictureStyleInRAW
        case .showStyleName: showStyleName
        case .showSwipeHint: showSwipeHint
        case .photoSize: photoSize
        case .mirrorFrontCamera: mirrorFrontCamera
        case .distortionCorrection: distortionCorrection
        case .details: details
        case .detailsRemoveAll: removeAll
        case .detailsLocation: PrivacySettingsView.title(of: .location)
        case .detailsDateAndTime: PrivacySettingsView.title(of: .dateAndTime)
        case .detailsSubSecondTime: PrivacySettingsView.title(of: .subSecondTime)
        case .detailsTimeZone: PrivacySettingsView.title(of: .timeZone)
        case .detailsCameraMakeAndModel: PrivacySettingsView.title(of: .cameraMakeAndModel)
        case .detailsLensMakeAndModel: PrivacySettingsView.title(of: .lensMakeAndModel)
        case .detailsExactCameraModel: PrivacySettingsView.title(of: .exactCameraModel)
        case .detailsLensCorrections: PrivacySettingsView.title(of: .lensCorrections)
        case .detailsNoiseData: PrivacySettingsView.title(of: .noiseData)
        case .detailsRAWPreview: rawPreview
        case .detailsNoteUnrecognizedEntries: noteUnrecognizedEntries
        case .detailsExposureSettings: PrivacySettingsView.title(of: .exposureSettings)
        case .detailsSystemVersion: PrivacySettingsView.title(of: .systemVersion)
        case .detailsMakerNotes: PrivacySettingsView.title(of: .makerNotes)
        case .detailsCopyrightLine: PrivacySettingsView.title(of: .nameAndCopyright)
        case .detailsAppNameAndVersion: PrivacySettingsView.title(of: .appNameAndVersion)
        case .detailsViewingEnvironment: PrivacySettingsView.title(of: .viewingEnvironment)
        case .detailsColorSpaceTags: colorSpaceTags
        case .detailsNeutralFileNames: neutralFileNames
        case .detailsAlwaysSaved: alwaysSaved
        case .detailsPictureStyleName: pictureStyleName
        case .signEachPhoto: signEachPhoto
        case .whenSharing: whenSharing
        case .assistantAccess, .assistantAccessSwitch: assistantAccess
        case .assistantAsk: askFirst
        case .fastShutter: fastShutter
        case .opticalStabilization: opticalStabilization
        case .focusOnFaces: focusOnFaces
        case .cameraModes: cameraModes
        case .shootingModes: shootingModes
        case .video: video
        case .videoFormat: videoFormat
        case .videoFrameRate: videoFrameRate
        case .videoKeepShutterAngle: videoKeepShutterAngle
        case .videoStabilization: videoStabilization
        case .videoSmoothFocus: videoSmoothFocus
        case .videoSoundProcessing: videoSoundProcessing
        case .videoLockExposureAndWhiteBalance: videoLockExposureAndWhiteBalance
        case .videoTimecode: VideoTimecodeText.timecode
        case .videoSound: videoSound
        case .videoMicrophone: videoMicrophone
        case .videoUncompressedSound: videoUncompressedSound
        case .videoMonitoring: videoMonitoring
        case .videoRecordTo: videoRecordTo
        case .videoClipNames: VideoTimecodeText.clipNames
        case .videoReservedStorage: videoReservedStorage
        case .videoFinishSavingWhileLocked: videoFinishSavingWhileLocked
        case .videoTimeLapse: videoTimeLapse
        case .videoPhotoWhileRecording: videoPhotoWhileRecording
        case .videoSlowMotionPlayback: videoSlowMotionPlayback
        case .videoNormalContrast: videoNormalContrast
        case .videoFrameGuides: videoFrameGuides
        case .videoSafeArea: videoSafeArea
        case .videoShowTimecode: VideoTimecodeText.showTimecode
        case .videoShowShutterAngle: videoShowShutterAngle
        case .videoCleanMonitor: videoCleanMonitor
        case .videoRedFrame: videoRedFrame
        case .videoFlickerHint: videoFlickerHint
        case .videoTooBrightHint: videoTooBrightHint
        case .videoThemeColor: videoThemeColor
        case .videoWatchHaptics: videoWatchHaptics
        case .pinch: pinch
        case .cameraControl: cameraControl
        case .manualControls: manualControls
        case .lockControls: lockControls
        case .showNoRAWOnLensButtons: showNoRAWOnLensButtons
        case .shutterSound, .accessibilityShutterSound: shutterSound
        case .startInCleanView: startInCleanView
        case .lastPhotoOpens: lastPhotoOpens
        case .overlays: overlays
        case .overlayOpacity: overlayOpacity
        case .overlaysGrid: grid
        case .overlaysGridStyle: gridStyle
        case .overlaysLevel: level
        case .overlaysFocusPeaking: focusPeaking
        case .overlaysPeakingColor: FocusPeakingText.colorTitle
        case .overlaysPeakingStrength: FocusPeakingText.strengthTitle
        case .overlaysHistogram: histogram
        case .overlaysWaveform: ScopeText.waveform
        case .overlaysWaveformStyle: ScopeText.waveformStyle
        case .overlaysVectorscope: ScopeText.vectorscope
        case .overlaysLiveReadout: liveReadout
        case .overlaysZebras: FalseColorText.zebrasTitle
        case .overlaysZebraLevel: FalseColorText.zebraLevelTitle
        case .overlaysFalseColor, .videoFalseColor: FalseColorText.falseColorTitle
        case .showProcessedMarker: showProcessedMarker
        case .showSteadyHint: showSteadyHint
        case .cleanViewScopes, .videoCleanViewScopes: keepScopesAndReadout
        case .cleanViewGuides, .videoCleanViewGuides: keepGuidesAndExposureAids
        case .tooCloseHint: tooCloseHint
        case .lensButtonsInMillimeters: lensButtonsInMillimeters
        case .nightMode: nightMode
        case .keepNightModeAfterAstro: keepNightModeAfterAstro
        case .redViewfinder: redViewfinder
        case .keepScreenOn: keepScreenOn
        case .dimAfter: dimAfter
        case .liveActivity: liveActivity
        case .accessibility: accessibility
        case .honesty: honesty
        case .honestyCloseUpFocus: honestyCloseUpFocus
        case .honestyShutterSound: ShutterSoundText.honestyTitle
        case .honestyVideo: HonestyVideoText.heading
        case .about: about
        case .license: license
        case .noticesAndTrademarks: noticesAndTrademarks
        case .sendFeedback: sendFeedback
        case .reportProblem: reportProblem
        case .rateOrReview: rateOrReview
        case .howToUse: howToUse
        case .help: ManualText.help
        }
    }

    /// Other words people use for an item, as one localized list separated by commas, or `nil`.
    /// Not shown on screen; translators list the words people use in their language.
    ///
    /// - Parameter id: The item.
    /// - Returns: The keywords, or `nil` when the item has none beyond its name.
    static func keywords(of id: SettingsID) -> LocalizedStringResource? {
        switch id {
        case .presets, .factoryDefaults:
            LocalizedStringResource("Search keywords: Presets", defaultValue: "reset, restore, defaults, factory", bundle: bundle, comment: "Settings search keywords for Presets and Factory Defaults: other words people may type to find it, separated by commas. Never shown on screen. List the words people use in your language; they need not translate the English one for one. They also find where every setting is reset.")
        case .copiesRestoreDefaults:
            LocalizedStringResource("Search keywords: Restore Defaults", defaultValue: "reset, restore, defaults", bundle: bundle, comment: "Settings search keywords for Restore Defaults on HEIF and JPEG Copies: other words people may type to find it, separated by commas. Never shown on screen. List the words people use in your language; they need not translate the English one for one.")
        case .formats:
            LocalizedStringResource("Search keywords: Formats", defaultValue: "formats, RAW, DNG, HEIF, HEIC, JPEG, file type", bundle: bundle, comment: "Settings search keywords for Format of photos: other words people may type to find it, separated by commas. Never shown on screen. List the words people use in your language; they need not translate the English one for one. RAW, DNG, HEIF, HEIC and JPEG are file format names.")
        case .savePhotosTo:
            LocalizedStringResource("Search keywords: Save Photos To", defaultValue: "storage, external drive, SSD, disk, USB-C, location of files", bundle: bundle, comment: "Settings search keywords for Save To of photos, separated by commas. Not shown on screen: list the words people in your language would type to save photos to an external drive (issue #251). USB-C is a name.")
        case .copies:
            LocalizedStringResource("Search keywords: HEIF and JPEG Copies", defaultValue: "look, JPG", bundle: bundle, comment: "Settings search keywords for HEIF and JPEG Copies: other words people may type to find it, separated by commas. Never shown on screen. List the words people use in your language; they need not translate the English one for one.")
        case .copiesDevelopment:
            LocalizedStringResource("Search keywords: Development", defaultValue: "look, tone curve, contrast, flat, neutral, standard", bundle: bundle, comment: "Settings search keywords for Development on HEIF and JPEG Copies, separated by commas. Not shown on screen: list the words people in your language would type to find how the copies are developed (no tone curve), including the names of the removed Look choices, Standard and Flat.")
        case .copiesLensCorrection:
            LocalizedStringResource("Search keywords: Lens Correction", defaultValue: "vignetting, vignette, dark corners, corner shading, lens profile", bundle: bundle, comment: "Settings search keywords for the Lens Correction switch on HEIF and JPEG Copies, separated by commas. Not shown on screen: list the words people in your language would type to find where the copies get the camera's lens correction, such as the darker corners of a picture.")
        case .pictureStyles:
            LocalizedStringResource("Search keywords: LUTs", defaultValue: "cube, look, filter, color grading, preset, style, picture style, color table", bundle: bundle, comment: "Settings search keywords for LUTs, separated by commas. Not shown on screen: list the words people in your language would type to find where their own color looks (LUT files) are added. LUT is a standard name.")
        case .photoSize:
            LocalizedStringResource("Search keywords: Photo Size", defaultValue: "resolution, megapixels, MP", bundle: bundle, comment: "Settings search keywords for Photo Size: other words people may type to find it, separated by commas. Never shown on screen. List the words people use in your language; they need not translate the English one for one.")
        case .mirrorFrontCamera:
            LocalizedStringResource("Search keywords: Mirror Front Camera", defaultValue: "selfie, flip", bundle: bundle, comment: "Settings search keywords for Mirror Front Camera: other words people may type to find it, separated by commas. Never shown on screen. List the words people use in your language; they need not translate the English one for one.")
        case .distortionCorrection:
            LocalizedStringResource("Search keywords: Distortion Correction", defaultValue: "lens correction, geometric, barrel, straight lines, wide angle", bundle: bundle, comment: "Settings search keywords for Distortion Correction, the lens distortion setting: other words people may type to find it, separated by commas. Never shown on screen. List the words people use in your language; they need not translate the English one for one.")
        case .details:
            LocalizedStringResource("Search keywords: Details in Each File", defaultValue: "metadata, EXIF, GPS, privacy", bundle: bundle, comment: "Settings search keywords for Details in Each File: other words people may type to find it, separated by commas. Never shown on screen. List the words people use in your language; they need not translate the English one for one. EXIF and GPS are standard names.")
        case .detailsLocation:
            LocalizedStringResource("Search keywords: Location", defaultValue: "GPS, place, geotag, metadata", bundle: bundle, comment: "Settings search keywords for the Location switch: other words people may type to find it, separated by commas. Never shown on screen. List the words people use in your language; they need not translate the English one for one. GPS is a standard name.")
        case .detailsRemoveAll:
            LocalizedStringResource("Search keywords: Remove All Optional Details", defaultValue: "metadata, EXIF, strip", bundle: bundle, comment: "Settings search keywords for Remove All Optional Details, separated by commas. Not shown on screen.")
        case .detailsCopyrightLine:
            LocalizedStringResource("Search keywords: Copyright Line", defaultValue: "name, author, artist, owner, rights, ©, metadata", bundle: bundle, comment: "Settings search keywords for the Copyright Line switch: other words people may type to find it, separated by commas. Never shown on screen. List the words people use in your language; they need not translate the English one for one.")
        case .signEachPhoto:
            LocalizedStringResource("Search keywords: Sign Each File", defaultValue: "Content Credentials, C2PA, signature", bundle: bundle, comment: "Settings search keywords for Sign Each File: other words people may type to find it, separated by commas. Never shown on screen. List the words people use in your language; they need not translate the English one for one. Content Credentials and C2PA are names; keep them unchanged.")
        case .whenSharing:
            LocalizedStringResource("Search keywords: When Sharing", defaultValue: "share, sharing, send, export, details, metadata, location, strip, remove, clean, AirDrop", bundle: bundle, comment: "Settings search keywords for When Sharing, separated by commas. Not shown on screen: list the words people in your language would type to find how to share a photo without its details (issue #132). AirDrop is Apple's name; keep it.")
        case .detailsNeutralFileNames:
            LocalizedStringResource("Search keywords: Neutral File Names", defaultValue: "name, file name, filename, random, rename", bundle: bundle, comment: "Settings search keywords for Neutral File Names, separated by commas. Not shown on screen: list the words people in your language would type to find how files are named (issue #133).")
        case .assistantAccess, .assistantAccessSwitch, .assistantAsk:
            LocalizedStringResource("Search keywords: Assistant Access", defaultValue: "siri, shortcuts, assistant, voice, automation, AI, intelligence, ask, confirm", bundle: bundle, comment: "Settings search keywords for Assistant Access, separated by commas. Not shown on screen. Siri and Shortcuts are Apple's names.")
        case .fastShutter:
            LocalizedStringResource("Search keywords: Fast Shutter", defaultValue: "blur, motion, freeze, action, sports", bundle: bundle, comment: "Settings search keywords for Fast Shutter: other words people may type to find it, separated by commas. Never shown on screen. List the words people use in your language; they need not translate the English one for one.")
        case .opticalStabilization:
            LocalizedStringResource("Search keywords: Optical Stabilization", defaultValue: "OIS, optical image stabilization, lens stabilization, sensor shift, steady, shake, blur, handheld, stabilisation", bundle: bundle, comment: "Settings search keywords for the Optical Stabilization switch for photos, separated by commas. Not shown on screen: list the words people in your language would type to find where the camera holds its lens steady for a photo, including other spellings.")
        case .focusOnFaces:
            LocalizedStringResource("Search keywords: Focus on Faces", defaultValue: "face detection, people, portrait", bundle: bundle, comment: "Settings search keywords for Focus on Faces: other words people may type to find it, separated by commas. Never shown on screen. List the words people use in your language; they need not translate the English one for one.")
        case .cameraControl:
            LocalizedStringResource("Search keywords: Camera Control", defaultValue: "button, light press, half press, slide, swipe, overlay, exposure, ISO, shutter, aperture, lens", bundle: bundle, comment: "Settings search keywords for the Camera Control page, separated by commas. Not shown on screen: list the words people in your language would type to find what the button on the side of the iPhone changes when it is pressed lightly.")
        case .manualControls:
            LocalizedStringResource("Search keywords: Manual Controls page", defaultValue: "controls shown, hide, show, fewer, choose, ISO, shutter speed, aperture, exposure compensation, focus, white balance", bundle: bundle, comment: "Settings search keywords for the Manual Controls page, separated by commas. Not shown on screen: list the words people in your language would type to find where they choose which manual controls the camera shows (issue #441).")
        case .lockControls:
            LocalizedStringResource("Search keywords: Lock Controls", defaultValue: "touch lock, screen lock, unlock, hold, accidental, touches, Q", bundle: bundle, comment: "Settings search keywords for Lock Controls, separated by commas. Not shown on screen: list the words people in your language would type to find how to stop touches by accident on the camera. Q is the name of the camera's quick menu button; keep it.")
        case .pinch:
            LocalizedStringResource("Search keywords: Pinch", defaultValue: "zoom, lens, lenses, gesture, two fingers", bundle: bundle, comment: "Settings search keywords for the Pinch setting, separated by commas. Not shown on screen. Zoom is listed so people who look for it find the setting and read that the app has no zoom; keep a word for zoom.")
        case .showNoRAWOnLensButtons:
            LocalizedStringResource("Search keywords: Show No RAW on Lens Buttons", defaultValue: "no RAW, lens labels, lens buttons, processed", bundle: bundle, comment: "Settings search keywords for Show No RAW on Lens Buttons, separated by commas. Not shown on screen: list the words people in your language would type to find the switch that hides \"No RAW\" under the lens buttons (issue #267). RAW is a file format name.")
        case .shutterSound, .accessibilityShutterSound:
            LocalizedStringResource("Search keywords: Shutter Sound", defaultValue: "sound, shutter, silent, quiet, mute, click, noise", bundle: bundle, comment: "Settings search keywords for the Shutter Sound switch, separated by commas. Not shown on screen: list the words people in your language would type to make photos silent or to hear the shutter (issue #128).")
        case .honestyShutterSound:
            LocalizedStringResource("Search keywords: The Shutter Sound", defaultValue: "sound, silent, shutter, mute, country, region", bundle: bundle, comment: "Settings search keywords for the Honesty entry The Shutter Sound, separated by commas. Not shown on screen: list the words people in your language would type to find why the camera sometimes makes a sound (issue #128).")
        case .cameraModes:
            LocalizedStringResource("Search keywords: Camera Modes", defaultValue: "photo only, video only, photo and video, mode, hide, switch", bundle: bundle, comment: "Settings search keywords for Camera Modes, separated by commas. Not shown on screen: list the words people in your language would type to make the camera offer only photos or only video, and the names of the choices (Photo and Video, Photo Only, Video Only; use the same translations) (issue #22).")
        case .shootingModes:
            LocalizedStringResource("Search keywords: Shooting Modes", defaultValue: "modes, mode, hide, drive, Single, Timer, Burst, Bracket, Interval, Astro", bundle: bundle, comment: "Settings search keywords for Shooting Modes, separated by commas. Not shown on screen: list the words people in your language would type to hide or show modes in the row above the shutter, then the modes' names as the camera shows them (Single, Timer, Burst, Bracket, Interval, Astro; use the same translations) (issue #172).")
        case .video:
            LocalizedStringResource("Search keywords: Video", defaultValue: "video, record, recording, movie, film, clip", bundle: bundle, comment: "Settings search keywords for the Video page, separated by commas. Not shown on screen: list the words people in your language would type to find how videos are recorded (issue #22).")
        case .videoFormat:
            LocalizedStringResource("Search keywords: Video Format", defaultValue: "formats, video, codec, Apple Log, ProRes, ProRes RAW, HEVC", bundle: bundle, comment: "Settings search keywords for the video Format, separated by commas. Not shown on screen (issue #22). Apple Log, ProRes, ProRes RAW and HEVC are names.")
        case .videoFrameRate:
            LocalizedStringResource("Search keywords: Video Frame Rate", defaultValue: "video, fps, frames per second, 23.976, 23.98, 24, 25, 29.97, 30, 59.94, 60, 120, 240, slow motion, slo-mo, size, resolution, 4K, 1080p, HD, open gate", bundle: bundle, comment: "Settings search keywords for the video Frame Rate, separated by commas. Not shown on screen: include the words people use for slow motion, and for a video's size, which follows the frame rate (issue #22).")
        case .videoSmoothFocus:
            LocalizedStringResource("Search keywords: Video Smooth Autofocus", defaultValue: "video, autofocus, focus speed, slow focus, AF, focus pull, rack focus", bundle: bundle, comment: "Settings search keywords for Smooth Autofocus on the Video page, separated by commas. Not shown on screen: list the words people in your language would type to find how fast autofocus moves in a video. AF is short for autofocus.")
        case .videoSoundProcessing:
            LocalizedStringResource("Search keywords: iOS Sound Processing", defaultValue: "video, audio, sound, microphone, processing, raw sound, measurement, flat, level, stereo, mono", bundle: bundle, comment: "Settings search keywords for iOS Sound Processing on the Video page, separated by commas. Not shown on screen: list the words people in your language would type to find how much iOS processes the sound of videos.")
        case .videoKeepShutterAngle:
            LocalizedStringResource("Search keywords: Keep Shutter Angle", defaultValue: "video, shutter speed, 180 degrees, 180°, frame rate, fps, motion blur", bundle: bundle, comment: "Settings search keywords for Keep Shutter Angle, separated by commas. Not shown on screen: list the words people in your language would type to keep the shutter speed in step with the frame rate (issue #22).")
        case .videoStabilization:
            LocalizedStringResource("Search keywords: Video Stabilization", defaultValue: "video, steady, shake, stabilisation, cinematic, action mode, gimbal", bundle: bundle, comment: "Settings search keywords for video Stabilization, separated by commas. Not shown on screen: include other spellings (issue #22).")
        case .videoLockExposureAndWhiteBalance:
            LocalizedStringResource("Search keywords: Lock Exposure and White Balance", defaultValue: "video, AE lock, AWB, AEL, hold, constant, flicker, color shift, colour", bundle: bundle, comment: "Settings search keywords for Lock Exposure and White Balance on the Video page, separated by commas. Not shown on screen: include other spellings and the short names photographers use for these locks (issue #22).")
        case .videoAlsoSaveUnmodified:
            LocalizedStringResource("Search keywords: Video Also Save Unmodified", defaultValue: "video, LUT, look, original, copy", bundle: bundle, comment: "Settings search keywords for Also Save Unmodified on the Video page, separated by commas. Not shown on screen (issue #362). LUT is a name.")
        case .videoShowShutterAngle:
            LocalizedStringResource("Search keywords: Show Shutter Angle", defaultValue: "video, shutter speed, degrees, 180 degrees, 180°, motion blur, readout", bundle: bundle, comment: "Settings search keywords for Show Shutter Angle, separated by commas. Not shown on screen: list the words people in your language would type to see the shutter as an angle in Video (issue #22).")
        case .videoCleanMonitor:
            LocalizedStringResource("Search keywords: Clean Picture on Monitor", defaultValue: "video, external display, screen, TV, television, HDMI, USB-C, clean feed, clean HDMI, mirror, mirroring, output, field monitor", bundle: bundle, comment: "Settings search keywords for Clean Picture on Monitor, separated by commas. Not shown on screen: list the words people in your language would type to show only the camera's picture on a connected monitor. HDMI and USB-C are names.")
        case .videoTimecode, .videoShowTimecode:
            LocalizedStringResource("Search keywords: Timecode", defaultValue: "video, time code, clock, frames, sync, record run, rec run", bundle: bundle, comment: "Settings search keywords for Timecode and Show Timecode, separated by commas. Not shown on screen: include other spellings (issue #22).")
        case .videoSound:
            LocalizedStringResource("Search keywords: Video Sound", defaultValue: "video, audio, microphone, mute, silent", bundle: bundle, comment: "Settings search keywords for the Sound switch of videos, separated by commas. Not shown on screen (issue #22).")
        case .videoUncompressedSound:
            LocalizedStringResource("Search keywords: Uncompressed Sound", defaultValue: "video, audio, PCM, Linear PCM, lossless, AAC, WAV, quality, codec", bundle: bundle, comment: "Settings search keywords for Uncompressed Sound, separated by commas. Not shown on screen: list the words people in your language would type to find how the sound of videos is stored (issue #22). PCM, AAC and WAV are names.")
        case .videoMicrophone:
            LocalizedStringResource("Search keywords: Video Microphone", defaultValue: "video, audio, sound, mic, input, gain, level, stereo, mono, channels, direction, front, back, USB, Bluetooth", bundle: bundle, comment: "Settings search keywords for the Microphone of videos, separated by commas. Not shown on screen (issue #22).")
        case .videoMonitoring:
            LocalizedStringResource("Search keywords: Headphone Monitoring", defaultValue: "video, audio, sound, listen, monitor, volume, earphones, AirPods", bundle: bundle, comment: "Settings search keywords for Headphone Monitoring, separated by commas. Not shown on screen (issue #22). AirPods is a name.")
        case .videoRecordTo:
            LocalizedStringResource("Search keywords: Record To", defaultValue: "video, save, storage, external drive, SSD, disk, USB-C", bundle: bundle, comment: "Settings search keywords for Save To of videos, separated by commas. Not shown on screen: list the words people in your language would type to record videos to an external drive (issue #251). USB-C is a name.")
        case .videoClipNames:
            LocalizedStringResource("Search keywords: Clip Names", defaultValue: "video, file name, camera, reel, scene, take, slate, external drive", bundle: bundle, comment: "Settings search keywords for Clip Names, separated by commas. Not shown on screen: list the words people in your language would type to name video files (issue #22).")
        case .videoReservedStorage:
            LocalizedStringResource("Search keywords: Pro Video Storage", defaultValue: "video, ProRes, reserved space, free space, dropped frames, record to", bundle: bundle, comment: "Settings search keywords for Pro Video Storage, separated by commas. Not shown on screen (issue #22). ProRes is a name.")
        case .videoFinishSavingWhileLocked:
            LocalizedStringResource("Search keywords: Finish Saving While Locked", defaultValue: "video, lock, screen, protection, privacy, background, save", bundle: bundle, comment: "Settings search keywords for Finish Saving While Locked, separated by commas. Not shown on screen (issue #22).")
        case .videoTimeLapse:
            LocalizedStringResource("Search keywords: Time-lapse", defaultValue: "video, timelapse, time lapse, interval, speed up, fast motion", bundle: bundle, comment: "Settings search keywords for Time-lapse, separated by commas. Not shown on screen: include other spellings (issue #22).")
        case .videoPhotoWhileRecording:
            LocalizedStringResource("Search keywords: Photo While Recording", defaultValue: "video, still, snapshot, picture, frame, RAW, HEIF", bundle: bundle, comment: "Settings search keywords for Photo While Recording, separated by commas. Not shown on screen: include other spellings (issue #22). RAW and HEIF are names.")
        case .videoSlowMotionPlayback:
            LocalizedStringResource("Search keywords: Slow Motion Playback", defaultValue: "video, slo-mo, slow down, speed, 120, 240, fps", bundle: bundle, comment: "Settings search keywords for Slow Motion Playback, separated by commas. Not shown on screen: include other spellings (issue #22).")
        case .videoNormalContrast:
            LocalizedStringResource("Search keywords: Normal Contrast LUT", defaultValue: "video, Log, Rec. 709, flat, preview, viewfinder look", bundle: bundle, comment: "Settings search keywords for Normal Contrast LUT, separated by commas. Not shown on screen (issue #393). Log and Rec. 709 are names.")
        case .videoFrameGuides:
            LocalizedStringResource("Search keywords: Frame Guides", defaultValue: "video, aspect ratio, crop, letterbox, widescreen, cinema, 2.39, 2.35, 2:1, 1.85, 16:9, 4:3, 1:1, 4:5, 9:16, square, vertical", bundle: bundle, comment: "Settings search keywords for Frame Guides, separated by commas. Not shown on screen (issue #22).")
        case .videoSafeArea:
            LocalizedStringResource("Search keywords: Safe Area", defaultValue: "video, title safe, action safe, safe zone, margin, 90%, box, frame, broadcast", bundle: bundle, comment: "Settings search keywords for Safe Area on the Video page, separated by commas. Not shown on screen: list the words people in your language would type to find the box that shows how far titles and faces should stay from the picture's edges.")
        case .videoWatchHaptics:
            LocalizedStringResource("Search keywords: Watch Haptics", defaultValue: "video, Apple Watch, vibration, tap, buzz", bundle: bundle, comment: "Settings search keywords for Watch Haptics, separated by commas. Not shown on screen (issue #22).")
        case .videoThemeColor:
            LocalizedStringResource("Search keywords: Theme Color for Recording", defaultValue: "video, record button, red, colour, appearance", bundle: bundle, comment: "Settings search keywords for Theme Color for Recording, separated by commas. Not shown on screen: include other spellings (issue #22).")
        case .videoFlickerHint:
            LocalizedStringResource("Search keywords: Flicker Hint", defaultValue: "video, banding, bands, LED, fluorescent, 50 Hz, 60 Hz, lights", bundle: bundle, comment: "Settings search keywords for Flicker Hint, separated by commas. Not shown on screen.")
        case .videoTooBrightHint:
            LocalizedStringResource("Search keywords: Too Bright Hint", defaultValue: "video, overexposed, ND filter, neutral density, shutter, highlights", bundle: bundle, comment: "Settings search keywords for Too Bright Hint, separated by commas. Not shown on screen.")
        case .videoRedFrame:
            LocalizedStringResource("Search keywords: Red Frame While Recording", defaultValue: "video, tally, border, recording light", bundle: bundle, comment: "Settings search keywords for Red Frame While Recording, separated by commas. Not shown on screen (issue #22).")
        case .nightMode, .redViewfinder:
            LocalizedStringResource("Search keywords: Night Mode", defaultValue: "red, dark", bundle: bundle, comment: "Settings search keywords for Night Mode and Red Viewfinder: other words people may type to find it, separated by commas. Never shown on screen. List the words people use in your language; they need not translate the English one for one.")
        case .keepNightModeAfterAstro:
            LocalizedStringResource("Search keywords: Keep Night Mode After Astro", defaultValue: "red, dark, night sky, stars", bundle: bundle, comment: "Settings search keywords for Keep Night Mode After Astro, separated by commas. Not shown on screen.")
        case .lastPhotoOpens:
            LocalizedStringResource("Search keywords: Last Photo Opens", defaultValue: "viewer, photos app, thumbnail, review, camera roll, gallery", bundle: bundle, comment: "Settings search keywords for Last Photo Opens, separated by commas. Not shown on screen: list the words people in your language would type to choose what the small picture beside the shutter opens (issue #263).")
        case .cleanViewScopes, .videoCleanViewScopes:
            LocalizedStringResource("Search keywords: Keep Scopes and Readout", defaultValue: "clean view, hide controls, histogram, waveform, vectorscope, sound meter, time left", bundle: bundle, comment: "Settings search keywords for Keep Scopes and Readout, separated by commas. Not shown on screen: list the words people in your language would type to keep the histogram and the other scopes on the screen while the controls are hidden (issue #447).")
        case .cleanViewGuides, .videoCleanViewGuides:
            LocalizedStringResource("Search keywords: Keep Guides and Exposure Aids", defaultValue: "clean view, hide controls, grid, level, frame guides, safe area, focus peaking, zebras, false color, false colour", bundle: bundle, comment: "Settings search keywords for Keep Guides and Exposure Aids, separated by commas. Not shown on screen: list the words people in your language would type to keep the grid, the level and the marks on the picture while the controls are hidden (issue #447).")
        case .startInCleanView:
            LocalizedStringResource("Search keywords: Start in Clean View", defaultValue: "hide controls, minimal", bundle: bundle, comment: "Settings search keywords for Start in Clean View: other words people may type to find it, separated by commas. Never shown on screen. List the words people use in your language; they need not translate the English one for one.")
        case .keepScreenOn:
            LocalizedStringResource("Search keywords: Keep Screen On", defaultValue: "awake, auto-lock, sleep, lock, dim, tripod, battery", bundle: bundle, comment: "Settings search keywords for Keep Screen On, separated by commas. Not shown on screen: list the words people in your language would type to keep the screen from locking or sleeping. Auto-Lock is the name of the iOS setting: use its name in the language's iOS.")
        case .dimAfter:
            LocalizedStringResource("Search keywords: Dim After", defaultValue: "dim, brightness, bright, never, battery, heat, warm", bundle: bundle, comment: "Settings search keywords for Dim After, separated by commas. Not shown on screen: list the words people in your language would type to stop the screen from dimming, or to find what it costs in battery and heat.")
        case .liveActivity:
            LocalizedStringResource("Search keywords: Live Activity", defaultValue: "Lock Screen, Dynamic Island", bundle: bundle, comment: "Settings search keywords for Live Activity: other words people may type to find it, separated by commas. Never shown on screen. List the words people use in your language; they need not translate the English one for one. Lock Screen and Dynamic Island are iOS names: use the names iOS shows in this language.")
        case .honesty:
            LocalizedStringResource("Search keywords: Honesty", defaultValue: "close-up, macro, close, near, blurry, soft, lens, AI, machine learning, delete, backup, update, shared, App Store, downloads", bundle: bundle, comment: "Settings search keywords for the Honesty page, separated by commas. Not shown on screen: the page explains why the app never changes lenses for a close-up, that it adds no AI image processing or machine learning (issue #216), the limits no app can get around: deleting, copies shared elsewhere, backups and updates (issue #137), and the App Store's totals (issue #168). AI and App Store: use the usual term and Apple's name in this language.")
        case .howToUse:
            // "how to use" keeps the guide's 1.0 name findable (issue #237).
            LocalizedStringResource("Search keywords: Quick Start", defaultValue: "how to use, guide, tour, help, how, instructions, tutorial, start", bundle: bundle, comment: "Settings search keywords for the Quick Start row, which opens the short guide to the camera, separated by commas. Not shown on screen: list the words people in your language would type to find help on using the app. \"how to use\" was the guide's name before; keep a translation of it.")
        case .help:
            LocalizedStringResource("Search keywords: Help", defaultValue: "manual, user guide, instructions, how to, help, questions", bundle: bundle, comment: "Settings search keywords for the Help row, which opens the app's user manual, separated by commas. Not shown on screen: list the words people in your language would type to find the manual.")
        case .about:
            LocalizedStringResource("Search keywords: About", defaultValue: "version, build, commit, source code, open source, copyright, credits", bundle: bundle, comment: "Settings search keywords for the About page, separated by commas. Not shown on screen: the page shows the app's version and build, the source commit it was built from, the license, notices and credits, and ways to send feedback.")
        case .rateOrReview:
            LocalizedStringResource("Search keywords: Rate or Review", defaultValue: "rate, review, rating, App Store", bundle: bundle, comment: "Settings search keywords for the Rate or Review link on the About screen, separated by commas. Not shown on screen. App Store is Apple's name: use its name in the language's iOS.")
        case .sendFeedback:
            LocalizedStringResource("Search keywords: Send Feedback", defaultValue: "feedback, email, mail, contact", bundle: bundle, comment: "Settings search keywords for the Send Feedback row on the About screen, separated by commas. Not shown on screen.")
        case .reportProblem:
            LocalizedStringResource("Search keywords: Report a Problem on GitHub", defaultValue: "bug, issue, problem, report, GitHub", bundle: bundle, comment: "Settings search keywords for the Report a Problem on GitHub row on the About screen, separated by commas. Not shown on screen. GitHub is a product name; keep it unchanged.")
        case .showSteadyHint:
            LocalizedStringResource("Search keywords: Show Steady Hint", defaultValue: "tripod, steady, shake, blur, hint", bundle: bundle, comment: "Settings search keywords for Show Steady Hint, separated by commas. Not shown on screen: list the words people in your language would type to find the camera's hint to hold still or use a tripod (issue #178).")
        case .tooCloseHint:
            LocalizedStringResource("Search keywords: Too Close Hint", defaultValue: "close-up, macro, near, distance, focus, blurry, ultra wide, notice, warning", bundle: bundle, comment: "Settings search keywords for Too Close Hint, separated by commas. Not shown on screen: list the words people in your language would type to find the camera's hint that the subject may be too close to focus. Ultra Wide is a lens; use the same translation as the lens's name.")
        case .lensButtonsInMillimeters:
            LocalizedStringResource("Search keywords: Lens Buttons in mm", defaultValue: "focal length, millimeters, millimetres, 35 mm equivalent, 24 mm, lens labels, lens names, zoom, 1×", bundle: bundle, comment: "Settings search keywords for Lens Buttons in mm, separated by commas. Not shown on screen: list the words people in your language would type to find the switch that shows the lens buttons as focal lengths in millimeters.")
        case .overlayOpacity:
            LocalizedStringResource("Search keywords: Overlay Opacity", defaultValue: "transparency, transparent, see-through, background, solid, dim, darker, lighter, slider, percent", bundle: bundle, comment: "Settings search keywords for Overlay Opacity, separated by commas. Not shown on screen: list the words people in your language would type to change how much of the picture shows through the backgrounds of the camera's controls and graphs.")
        case .overlaysPeakingColor:
            LocalizedStringResource("Search keywords: Peaking Color", defaultValue: "focus peaking, colour, magenta, red, green, blue, white, sharp, edges", bundle: bundle, comment: "Settings search keywords for Peaking Color on Viewfinder Overlays, separated by commas. Not shown on screen: list the words people in your language would type to find the color sharp edges are marked in. Keep both spellings of colour where your language has them.")
        case .overlaysPeakingStrength:
            LocalizedStringResource("Search keywords: Peaking Strength", defaultValue: "focus peaking, sensitivity, threshold, level, low, medium, high, sharp, edges", bundle: bundle, comment: "Settings search keywords for Peaking Strength on Viewfinder Overlays, separated by commas. Not shown on screen: list the words people in your language would type to find how readily focus peaking marks an edge.")
        case .overlaysWaveform:
            LocalizedStringResource("Search keywords: Waveform", defaultValue: "scope, video scope, exposure, brightness, luma, levels, clipping, graph", bundle: bundle, comment: "Settings search keywords for Waveform on Viewfinder Overlays, separated by commas. Not shown on screen: list the words people in your language would type to find the graph of brightness levels across the picture (issue #417).")
        case .overlaysWaveformStyle:
            LocalizedStringResource("Search keywords: Waveform Style", defaultValue: "RGB, parade, red, green, blue, colour, color, brightness, luma, scope", bundle: bundle, comment: "Settings search keywords for Waveform Style on Viewfinder Overlays, separated by commas. Not shown on screen: list the words people in your language would type to find the choice between one brightness graph and three graphs for red, green and blue (issue #417). Keep both spellings of colour where your language has them.")
        case .overlaysVectorscope:
            LocalizedStringResource("Search keywords: Vectorscope", defaultValue: "scope, video scope, colour, color, hue, saturation, chroma, white balance, cast, graph", bundle: bundle, comment: "Settings search keywords for Vectorscope on Viewfinder Overlays, separated by commas. Not shown on screen: list the words people in your language would type to find the round graph of the picture's colors (issue #417). Keep both spellings of colour where your language has them.")
        case .overlaysZebras:
            LocalizedStringResource("Search keywords: Zebras", defaultValue: "stripes, zebra stripes, clipping, highlights, overexposed, blown, exposure", bundle: bundle, comment: "Settings search keywords for Zebras on Viewfinder Overlays, separated by commas. Not shown on screen: list the words people in your language would type to find the stripes over the brightest parts of the preview (issue #207).")
        case .overlaysZebraLevel:
            LocalizedStringResource("Search keywords: Zebra Level", defaultValue: "stripes, threshold, clipping, percent, brightness", bundle: bundle, comment: "Settings search keywords for Zebra Level on Viewfinder Overlays, separated by commas. Not shown on screen: list the words people in your language would type to find how bright a part of the preview must be to get stripes (issue #207).")
        case .overlaysFalseColor, .videoFalseColor:
            LocalizedStringResource("Search keywords: False Color", defaultValue: "false colour, exposure, brightness, colors, bands, legend, middle gray, highlights, shadows", bundle: bundle, comment: "Settings search keywords for False Color on Viewfinder Overlays and on Video, separated by commas. Not shown on screen: list the words people in your language would type to find the overlay that shows the preview's brightness as colors with a legend (issue #207). Keep both spellings of colour where your language has them.")
        case .matchYourMeter:
            LocalizedStringResource("Search keywords: Calibration", defaultValue: "light meter, exposure meter, calibrate, calibration, match your meter, match, offset, adjust, compare, film", bundle: bundle, comment: "Settings search keywords for Calibration, separated by commas. Not shown on screen: list the words people in your language would type to make the Light Meter agree with a light meter of their own. Calibrate is listed because people search for it, although the app never calls the setting a calibration.")
        case .showProcessedMarker:
            LocalizedStringResource("Search keywords: Show Processed Marker", defaultValue: "no RAW, processing", bundle: bundle, comment: "Settings search keywords for Show Processed Marker: other words people may type to find it, separated by commas. Never shown on screen. List the words people use in your language; they need not translate the English one for one. RAW is a file format name.")
        default:
            nil
        }
    }

    /// "Settings", where the Presets row is, which has no group.
    static var settingsList: String {
        String(localized: "Settings", bundle: .module, comment: "Title of the settings screen, and the camera button that opens it.")
    }

    /// A page path in search results: a group, then a page, as one whole localized format.
    ///
    /// - Parameters:
    ///   - group: The group's name.
    ///   - page: The page's name.
    /// - Returns: For example "Privacy › Details in Each File".
    static func path(_ group: String, _ page: String) -> String {
        String(localized: "\(group) › \(page)", bundle: .module, comment: "Settings search result: where a setting is, a group name, then a page name. Keep the order and separator that read naturally in the language.")
    }

    /// What VoiceOver reads for a search result: the setting, then where it is.
    ///
    /// - Parameters:
    ///   - title: The setting's name.
    ///   - place: Where it is, from ``spokenPath(_:_:)`` or a group name.
    /// - Returns: For example "Location, in Privacy, Details in Each File".
    static func spokenResult(_ title: String, _ place: String) -> String {
        String(localized: "\(title), in \(place)", bundle: .module, comment: "VoiceOver: a Settings search result, the setting's name, then where it is.")
    }

    /// A page path as VoiceOver reads it, without the separator symbol.
    ///
    /// - Parameters:
    ///   - group: The group's name.
    ///   - page: The page's name.
    /// - Returns: For example "Privacy, Details in Each File".
    static func spokenPath(_ group: String, _ page: String) -> String {
        // The same two-item format as the Viewfinder Overlays row's value ("Grid, Level").
        String(localized: "\(group), \(page)", bundle: .module, comment: "Two names joined, as a list of two: the two overlays that are on (the Viewfinder Overlays row's value, such as Grid, Level), and where a Settings search result is (a group, then a page) as VoiceOver reads it.")
    }
}

/// A control on the camera that isn't in Settings, which search answers with where it is
/// (`docs/design/SETTINGS-PLAN.md`, 3.6).
struct CameraPointer: Identifiable, Equatable {
    /// Where a control is on the camera, in words.
    enum Place: Equatable {
        /// The Manual Controls button, beside the lenses.
        case besideLenses
        /// The drive strip, above the shutter.
        case aboveShutter
        /// Interval Shooting's sheet, opened from the drive strip above the shutter: Astro's
        /// switch, since Astro left the drive strip (issue #214).
        case inIntervalShooting
        /// A tile of Q.
        case inQ

        /// The place, as one whole sentence.
        var text: LocalizedStringResource {
            switch self {
            case .besideLenses:
                LocalizedStringResource("On the camera, beside the lenses", bundle: SettingsText.bundle, comment: "Settings search: where a camera control is, for the Manual Controls button in the lens row. A whole phrase, shown under the control's name.")
            case .aboveShutter:
                LocalizedStringResource("On the camera, above the shutter", bundle: SettingsText.bundle, comment: "Settings search: where a camera control is. The drive modes (Timer, Burst, Interval) are in a row above the shutter.")
            case .inIntervalShooting:
                LocalizedStringResource("On the camera, in Interval Shooting above the shutter", bundle: SettingsText.bundle, comment: "Settings search: where a camera control is. Astro is a switch at the head of Interval Shooting, the sheet the Interval word in the row above the shutter opens.")
            case .inQ:
                LocalizedStringResource("In Q", bundle: SettingsText.bundle, comment: "Settings search: where a camera control is, for a control that is a tile in the Quick Menu, for example Flash. Q is the letter on the Quick Menu button beside the shutter: keep \"Q\" unchanged.")
            }
        }
    }

    /// A stable identifier.
    let id: String

    /// The control's name, the one the camera shows.
    let title: LocalizedStringResource

    /// Other words for it, separated by commas, or `nil`.
    let keywords: LocalizedStringResource?

    /// Where it is.
    let place: Place

    /// Creates a pointer.
    ///
    /// - Parameters:
    ///   - id: A stable identifier.
    ///   - title: The control's name, the one the camera shows.
    ///   - keywords: Other words for it, separated by commas, or `nil`.
    ///   - place: Where it is.
    init(id: String, title: LocalizedStringResource, keywords: LocalizedStringResource?, place: Place) {
        self.id = id
        self.title = title
        self.keywords = keywords
        self.place = place
    }

    /// Equal when the identifiers are.
    ///
    /// - Parameters:
    ///   - lhs: A pointer.
    ///   - rhs: Another pointer.
    static func == (lhs: CameraPointer, rhs: CameraPointer) -> Bool {
        lhs.id == rhs.id
    }

    /// Every pointer, in the order results list them.
    static let all: [CameraPointer] = {
        let bundle = SettingsText.bundle
        return [
            CameraPointer(
                id: "manualControls",
                title: LocalizedStringResource("Manual Controls", bundle: bundle, comment: "Switch that shows manual exposure controls on the camera screen."),
                keywords: LocalizedStringResource("Search keywords: Manual Controls", defaultValue: "manual, ISO, shutter speed, white balance, focus, exposure", bundle: bundle, comment: "Settings search keywords for the camera's Manual Controls button, separated by commas. Not shown on screen."),
                place: .besideLenses),
            CameraPointer(
                id: "selfTimer",
                title: LocalizedStringResource("Self-Timer", bundle: bundle, comment: "VoiceOver and Voice Control name of the pill on the camera that shows the self-timer is on."),
                keywords: LocalizedStringResource("Search keywords: Self-Timer", defaultValue: "timer, delay, countdown, shutter", bundle: bundle, comment: "Settings search keywords for the camera's self-timer, separated by commas. Not shown on screen."),
                place: .aboveShutter),
            CameraPointer(
                id: "burst",
                title: LocalizedStringResource("Burst", bundle: bundle, comment: "Drive menu option on the camera: holding the shutter takes a rapid run of separate photos."),
                keywords: LocalizedStringResource("Search keywords: Burst", defaultValue: "continuous, speed", bundle: bundle, comment: "Settings search keywords for the camera's burst, separated by commas. Not shown on screen: holding the shutter takes photos continuously, at a speed chosen from the Burst word."),
                place: .aboveShutter),
            CameraPointer(
                id: "interval",
                title: LocalizedStringResource("Interval Shooting", bundle: bundle, comment: "Section title: a series of photos taken at a fixed interval."),
                keywords: LocalizedStringResource("Search keywords: Interval Shooting", defaultValue: "time-lapse, intervalometer, series", bundle: bundle, comment: "Settings search keywords for the camera's interval shooting, separated by commas. Not shown on screen."),
                place: .aboveShutter),
            CameraPointer(
                id: "astro",
                title: LocalizedStringResource("Astro", bundle: bundle, comment: "Quick control, pill and its Voice Control name on the camera: the helper for night sky photos, which takes a series of single frames for stacking in other software."),
                keywords: LocalizedStringResource("Search keywords: Astro", defaultValue: "stars, night sky, stacking", bundle: bundle, comment: "Settings search keywords for the camera's Astro mode, separated by commas. Not shown on screen."),
                place: .inIntervalShooting),
            CameraPointer(
                id: "flash",
                title: LocalizedStringResource("Flash", bundle: bundle, comment: "Camera menu and its Voice Control name: when the flash fires (Off, Auto, On)."),
                keywords: nil, place: .inQ),
            CameraPointer(
                id: "light",
                title: LocalizedStringResource("Light", bundle: bundle, comment: "Camera switch and its Voice Control name: turns on the phone's light (torch) and keeps it on while taking photos."),
                keywords: LocalizedStringResource("Search keywords: Light", defaultValue: "torch, flashlight", bundle: bundle, comment: "Settings search keywords for the camera's Light, separated by commas. Not shown on screen."),
                place: .inQ),
            CameraPointer(
                id: "exposure",
                title: LocalizedStringResource("Exposure", bundle: bundle, comment: "Name of the exposure compensation control in full auto, in the quick-controls tray and on its dial."),
                keywords: LocalizedStringResource("Search keywords: Exposure", defaultValue: "brightness, compensation, EV", bundle: bundle, comment: "Settings search keywords for the camera's exposure compensation, separated by commas. Not shown on screen."),
                place: .inQ),
            CameraPointer(
                id: "closeUp",
                title: LocalizedStringResource("Close-Up", bundle: bundle, comment: "Quick control and pill on the camera: limits autofocus to near subjects, for small things close to the lens."),
                keywords: LocalizedStringResource("Search keywords: Close-Up", defaultValue: "macro, near", bundle: bundle, comment: "Settings search keywords for the camera's Close-Up control, separated by commas. Not shown on screen."),
                place: .inQ),
            CameraPointer(
                id: "farFocus",
                title: LocalizedStringResource("Far Focus", bundle: bundle, comment: "Quick control and pill on the camera: limits autofocus to far subjects, such as a landscape seen past near branches."),
                keywords: LocalizedStringResource("Search keywords: Far Focus", defaultValue: "landscape, infinity", bundle: bundle, comment: "Settings search keywords for the camera's Far Focus control, separated by commas. Not shown on screen."),
                place: .inQ),
            CameraPointer(
                id: "magnify",
                title: LocalizedStringResource("Magnify", bundle: bundle, comment: "Quick control and pill on the camera: shows the viewfinder enlarged around the focus point, to check focus. The photo is not zoomed."),
                keywords: LocalizedStringResource("Search keywords: Magnify", defaultValue: "zoom, loupe, focus check", bundle: bundle, comment: "Settings search keywords for the camera's Magnify control, separated by commas. Not shown on screen."),
                place: .inQ),
            CameraPointer(id: "grid", title: SettingsText.grid, keywords: nil, place: .inQ),
            CameraPointer(id: "level", title: SettingsText.level, keywords: LocalizedStringResource("Search keywords: Level", defaultValue: "horizon, straight, tap, haptic, vibration, up, ceiling, sky", bundle: bundle, comment: "Settings search keywords for the Level, separated by commas. Not shown on screen."), place: .inQ),
            CameraPointer(
                id: "compare",
                title: LocalizedStringResource("Compare", bundle: bundle, comment: "Title of the compare view, and the camera switch and its Voice Control name that turns the comparison shot on: the app's photo next to the phone-processed version, which isn't saved."),
                keywords: LocalizedStringResource("Search keywords: Compare", defaultValue: "comparison, side by side, phone processing", bundle: bundle, comment: "Settings search keywords for the camera's Compare switch, separated by commas. Not shown on screen."),
                place: .inQ),
        ]
    }()
}

/// The Settings search index and its matching (`docs/design/BUILD-SPEC.md`, 3.10, "Search").
///
/// The index has one entry for each setting on any page, with its title, its keywords and its
/// page path, and the pointers to camera controls that aren't in Settings
/// (``CameraPointer``). Entries that this device or this camera screen doesn't show are left
/// out, so no result opens a page that isn't there. Matching is plain text, ignoring case and
/// diacritics: a result has every word of the search in its title or keywords, or, when none
/// has, any word.
enum SettingsSearch {
    /// What this device and this camera screen offer, which decides which entries exist.
    struct Availability: Equatable {
        /// Whether presets exist (not in the Lock Screen camera).
        var hasPresets = true
        /// Whether a lens offers a choice of photo size.
        var offersPhotoSize = false
        /// Whether the device has a front camera.
        var hasFrontCamera = true
        /// Whether the app can tag a location.
        var offersLocation = true
        /// Whether a lens has no Bayer RAW, so the Processed marker and Show No RAW on Lens Buttons
        /// (issue #267) apply.
        var offersProcessedMarker = false
        /// Whether a lens without Bayer RAW lets apps turn its distortion correction off, so the
        /// Distortion Correction switch changes something (``offersDistortionCorrection(on:)``).
        var offersDistortionCorrection = false
        /// Whether the Live Activity switch is offered.
        var offersLiveActivity = false
        /// Whether the device offers Astro (`CameraModel/deviceOffersAstro`), so the Keep Night
        /// Mode After Astro switch applies.
        var offersAstro = false
        /// Whether Keep Screen On is offered: not in the Lock Screen camera, which leaves the
        /// screen to iOS (``SwiftUICore/EnvironmentValues/offersKeepScreenOn``).
        var offersKeepScreenOn = true
        /// Whether the device has two or more rear lenses (`LensPinch/isOffered(on:)`), so the
        /// Pinch setting applies.
        var offersPinch = false
        /// Whether the device's Camera Control can show settings, so the Camera Control row
        /// applies.
        var offersCameraControl = false
        /// Whether the Assistant Access page can be opened: everywhere but the Lock Screen
        /// camera, where the row is read only.
        var offersAssistantAccessPage = true
        /// Whether About shows the Rate or Review link: only once the app has an App Store ID
        /// (``AboutScreen/rateURL(appStoreID:)``).
        var offersRateOrReview = false
        /// Whether Settings shows the Help row: where Help is offered
        /// (``SwiftUICore/EnvironmentValues/offersHelp``) and its file can be read. Help's own
        /// search leaves it out, as it lists settings, not Help itself
        /// (`docs/design/manual-1.1.md`, 20.3).
        var offersHelp = false
        /// Whether Settings › Camera has the Shutter Sound switch: where the system allows silence
        /// (`DeviceCapabilities.allowsSilentCapture`). Where iOS always plays the sound there is
        /// no row (issue #233), so search doesn't list one.
        var offersShutterSoundRow = true
        /// Whether Settings › Screen has the Last Photo Opens menu: where the app can open Photos
        /// (``SwiftUICore/EnvironmentValues/openPhotosApp``), not in the Lock Screen camera
        /// (issue #263).
        var offersLastPhotoOpens = true
        /// Whether Settings has the Light Meter group: where the camera reports exposure readings
        /// (`ManualControlsModel.isSupported`), as the Light Meter itself is offered (issue #391).
        var offersLightMeter = true

        /// Whether Settings has LUTs: not in the Lock Screen camera, which applies no
        /// style (plan decision PS22).
        var offersPictureStyles = true
        /// Whether the person has imported a picture style: Active LUT is shown only then (the
        /// maintainer's request of 2026-12-22).
        var hasPictureStyles = true
        /// Whether the camera records video, so Settings has the Video page (issue #22).
        var offersVideo = false
        /// Whether the lens Settings shows has a video format it can record now: without one there
        /// is no size or frame rate to choose.
        var hasVideoFormat = false
        /// Whether a video recorded now would have sound: Sound is on, the microphone is allowed and it
        /// isn't a time-lapse.
        var offersUncompressedSound = false
        /// Whether the video format in use can be stabilized.
        var offersVideoStabilization = false
        /// Whether the video format and size in use have a frame rate that players may slow down.
        var offersSlowMotion = false
        /// Whether the video format in use takes a LUT (issue #362); Log and RAW video never do.
        var offersVideoPictureStyles = false
        /// Whether the camera records Log video, which Normal Contrast LUT is for (issue #393).
        var offersNormalContrast = false
        /// Whether a camera says when it finds light that flickers (`Lens.reportsFlicker`, iOS 27).
        var offersFlickerHint = false
        /// Whether the system can show a picture of the app's own on a connected monitor (iOS 27).
        var offersCleanMonitor = false
        /// Whether this device can record to an external drive (issue #251).
        var offersDrives = false
        /// Whether photos can be saved to an external drive (issue #251): on the same devices, also
        /// before the camera says what it records.
        var offersPhotoDrives = false
        /// Whether this device has Pro Video Storage, the space iOS keeps free for ProRes videos.
        var offersReservedStorage = false
        /// Whether Finish Saving While Locked changes anything: not in the Lock Screen camera, which
        /// can always finish.
        var offersFinishSaving = false
        /// Whether Settings › Video has Watch Haptics: where the camera records video and the
        /// device can be paired with an Apple Watch, which an iPad can't.
        var offersWatchHaptics = false
        /// Whether the camera records video and a lens can move more slowly while it autofocuses.
        var offersVideoSmoothFocus = false
        /// Whether a lens reports stabilization (``offersOpticalStabilization(on:)``), so Lens
        /// Stabilization applies.
        var offersOpticalStabilization = false
        /// Whether the ultra wide lens can autofocus (``offersTooCloseHint(on:)``), so the camera can
        /// suggest it and Too Close Hint applies.
        var offersTooCloseHint = false
        /// Whether the camera shows lens buttons for lenses with a known focal length
        /// (``LensFocalLength/isOffered(on:)``), so Lens Buttons in mm applies.
        var offersLensFocalLengths = false

        /// Creates the availability.
        ///
        /// - Parameters:
        ///   - hasPresets: Whether presets exist.
        ///   - offersPhotoSize: Whether a lens offers a choice of photo size.
        ///   - hasFrontCamera: Whether the device has a front camera.
        ///   - offersLocation: Whether the app can tag a location.
        ///   - offersProcessedMarker: Whether a lens has no Bayer RAW.
        ///   - offersDistortionCorrection: Whether a lens without Bayer RAW lets apps turn its
        ///     distortion correction off.
        ///   - offersLiveActivity: Whether the Live Activity switch is offered.
        ///   - offersAstro: Whether the device offers Astro, so Keep Night Mode After Astro applies.
        ///   - offersKeepScreenOn: Whether Keep Screen On is offered.
        ///   - offersPinch: Whether the device has two or more rear lenses, so Pinch applies.
        ///   - offersAssistantAccessPage: Whether the Assistant Access page can be opened.
        ///   - offersRateOrReview: Whether About shows the Rate or Review link.
        ///   - offersHelp: Whether Settings shows the Help row.
        ///   - offersShutterSoundRow: Whether the system allows silence, so the Shutter Sound
        ///     switch exists; `true` when not known.
        ///   - offersLastPhotoOpens: Whether the app can open Photos, so Last Photo Opens applies.
        ///   - offersLightMeter: Whether the camera reports exposure readings, so the Light Meter
        ///     and its settings apply.
        ///   - offersPictureStyles: Whether Settings has LUTs.
        ///   - hasPictureStyles: Whether the person has imported a picture style.
        ///   - offersVideo: Whether the camera records video.
        ///   - hasVideoFormat: Whether the lens Settings shows can record now.
        ///   - offersUncompressedSound: Whether a video recorded now would have sound, and this device
        ///     isn't known to compress it in the format in use.
        ///   - offersVideoStabilization: Whether the video format in use can be stabilized.
        ///   - offersSlowMotion: Whether the video format and size in use have a high frame rate.
        ///   - offersVideoPictureStyles: Whether the video format in use takes a LUT.
        ///   - offersNormalContrast: Whether the camera records Log video.
        ///   - offersFlickerHint: Whether a camera says when it finds light that flickers.
        ///   - offersCleanMonitor: Whether the system can show a picture of the app's own on a monitor.
        ///   - offersDrives: Whether this device can record to an external drive.
        ///   - offersPhotoDrives: Whether photos can be saved to an external drive.
        ///   - offersReservedStorage: Whether this device has Pro Video Storage.
        ///   - offersFinishSaving: Whether Finish Saving While Locked changes anything.
        ///   - offersWatchHaptics: Whether the camera records video and an Apple Watch can follow it.
        ///   - offersVideoSmoothFocus: Whether the camera records video and a lens can autofocus more slowly.
        ///   - offersOpticalStabilization: Whether a lens reports stabilization.
        ///   - offersCameraControl: Whether the device's Camera Control can show settings.
        ///   - offersTooCloseHint: Whether the ultra wide lens can autofocus.
        ///   - offersLensFocalLengths: Whether the camera shows lens buttons for lenses with a known focal length.
        init(
            hasPresets: Bool = true, offersPhotoSize: Bool = false, hasFrontCamera: Bool = true,
            offersLocation: Bool = true, offersProcessedMarker: Bool = false, offersDistortionCorrection: Bool = false,
            offersLiveActivity: Bool = false,
            offersAstro: Bool = false, offersKeepScreenOn: Bool = true,
            offersPinch: Bool = false, offersAssistantAccessPage: Bool = true, offersRateOrReview: Bool = false,
            offersHelp: Bool = false, offersShutterSoundRow: Bool = true, offersLastPhotoOpens: Bool = true,
            offersLightMeter: Bool = true,
            offersPictureStyles: Bool = true, hasPictureStyles: Bool = true, offersVideo: Bool = false,
            hasVideoFormat: Bool = false, offersUncompressedSound: Bool = false, offersVideoStabilization: Bool = false, offersSlowMotion: Bool = false,
            offersVideoPictureStyles: Bool = false,
            offersNormalContrast: Bool = false,
            offersFlickerHint: Bool = false,
            offersCleanMonitor: Bool = false,
            offersDrives: Bool = false,
            offersPhotoDrives: Bool = false,
            offersReservedStorage: Bool = false,
            offersFinishSaving: Bool = false,
            offersWatchHaptics: Bool = false,
            offersVideoSmoothFocus: Bool = false,
            offersOpticalStabilization: Bool = false,
            offersCameraControl: Bool = false,
            offersTooCloseHint: Bool = false,
            offersLensFocalLengths: Bool = false
        ) {
            self.hasPresets = hasPresets
            self.offersPhotoSize = offersPhotoSize
            self.hasFrontCamera = hasFrontCamera
            self.offersLocation = offersLocation
            self.offersProcessedMarker = offersProcessedMarker
            self.offersDistortionCorrection = offersDistortionCorrection
            self.offersLiveActivity = offersLiveActivity
            self.offersAstro = offersAstro
            self.offersKeepScreenOn = offersKeepScreenOn
            self.offersPinch = offersPinch
            self.offersAssistantAccessPage = offersAssistantAccessPage
            self.offersRateOrReview = offersRateOrReview
            self.offersHelp = offersHelp
            self.offersShutterSoundRow = offersShutterSoundRow
            self.offersLastPhotoOpens = offersLastPhotoOpens
            self.offersLightMeter = offersLightMeter
            self.offersPictureStyles = offersPictureStyles
            self.hasPictureStyles = hasPictureStyles
            self.offersVideo = offersVideo
            self.hasVideoFormat = hasVideoFormat
            self.offersUncompressedSound = offersUncompressedSound
            self.offersVideoStabilization = offersVideoStabilization
            self.offersSlowMotion = offersSlowMotion
            self.offersVideoPictureStyles = offersVideoPictureStyles
            self.offersNormalContrast = offersNormalContrast
            self.offersFlickerHint = offersFlickerHint
            self.offersCleanMonitor = offersCleanMonitor
            self.offersDrives = offersDrives
            self.offersPhotoDrives = offersPhotoDrives
            self.offersReservedStorage = offersReservedStorage
            self.offersFinishSaving = offersFinishSaving
            self.offersWatchHaptics = offersWatchHaptics
            self.offersVideoSmoothFocus = offersVideoSmoothFocus
            self.offersOpticalStabilization = offersOpticalStabilization
            self.offersCameraControl = offersCameraControl
            self.offersTooCloseHint = offersTooCloseHint
            self.offersLensFocalLengths = offersLensFocalLengths
        }

        /// Whether the Too Close Hint switch changes anything on these lenses: the camera shows the
        /// hint only to suggest the ultra wide lens, where that lens can autofocus
        /// (`DeviceCapabilities.closeUpFocusLens`).
        ///
        /// - Parameter lenses: The device's lenses.
        /// - Returns: `true` when there is such a lens.
        static func offersTooCloseHint(on lenses: [Lens]) -> Bool {
            DeviceCapabilities(lenses: lenses).closeUpFocusLens != nil
        }

        /// Whether the Optical Stabilization switch changes anything on these lenses: only where the
        /// camera reports that it can hold a lens steady for a photo (`Lens.reportsStabilization`,
        /// the photo output's `isLensStabilizationDuringBracketedCaptureSupported`).
        ///
        /// - Parameter lenses: The device's lenses.
        /// - Returns: `true` when at least one lens reports it.
        static func offersOpticalStabilization(on lenses: [Lens]) -> Bool {
            lenses.contains(where: \.reportsStabilization)
        }

        /// Whether the Smooth Autofocus switch changes anything on these lenses: only where a camera
        /// can move its lens more slowly (`AVCaptureDevice.isSmoothAutoFocusSupported`).
        ///
        /// - Parameter lenses: The device's lenses.
        /// - Returns: `true` when at least one lens can.
        static func offersSmoothFocus(on lenses: [Lens]) -> Bool {
            lenses.contains { $0.manualControls.supportsSmoothFocus }
        }

        /// Whether the Distortion Correction switch changes anything on these lenses: only on a
        /// lens that gives a processed photo (Photivra Nope Camera captures Bayer RAW on every
        /// lens that has it, `CaptureConfig`) and whose camera lets apps turn the correction off
        /// (`DistortionCorrection.isSwitchable`). RAW never has the camera's correction
        /// (AVCaptureDevice.h, `geometricDistortionCorrectionEnabled`).
        ///
        /// - Parameter lenses: The device's lenses.
        /// - Returns: `true` when at least one lens qualifies.
        static func offersDistortionCorrection(on lenses: [Lens]) -> Bool {
            lenses.contains { !$0.supportsBayerRAW && $0.distortionCorrection.isSwitchable }
        }

        /// Whether the item exists here.
        ///
        /// - Parameter id: The item.
        /// - Returns: `false` for an item this device or screen doesn't show.
        func offers(_ id: SettingsID) -> Bool {
            switch id {
            case .presets, .factoryDefaults, .saveCurrentSettings: hasPresets
            case .photoSize: offersPhotoSize
            case .savePhotosTo: offersPhotoDrives
            case .mirrorFrontCamera: hasFrontCamera
            case .detailsLocation: offersLocation
            case .showProcessedMarker, .showNoRAWOnLensButtons: offersProcessedMarker
            case .distortionCorrection: offersDistortionCorrection
            case .liveActivity: offersLiveActivity
            case .keepNightModeAfterAstro: offersAstro
            case .keepScreenOn, .dimAfter: offersKeepScreenOn
            case .pinch: offersPinch
            case .cameraControl: offersCameraControl
            case .tooCloseHint: offersTooCloseHint
            case .lensButtonsInMillimeters: offersLensFocalLengths
            case .assistantAccess, .assistantAccessSwitch, .assistantAsk: offersAssistantAccessPage
            case .rateOrReview: offersRateOrReview
            case .help: offersHelp
            case .shutterSound: offersShutterSoundRow
            case .lastPhotoOpens: offersLastPhotoOpens
            case .lightMeter, .matchYourMeter: offersLightMeter
            case .cameraModes, .video, .videoFormat, .videoTimecode, .videoSound, .videoMicrophone, .videoSoundProcessing, .videoMonitoring, .videoTimeLapse,
                .videoPhotoWhileRecording, .videoFrameGuides, .videoSafeArea, .videoFalseColor, .videoShowTimecode, .videoShowShutterAngle, .videoRedFrame, .videoTooBrightHint, .videoThemeColor,
                .videoLockExposureAndWhiteBalance, .videoCleanViewScopes, .videoCleanViewGuides:
                offersVideo
            case .videoFrameRate, .videoKeepShutterAngle: hasVideoFormat
            case .videoStabilization: offersVideoStabilization
            case .videoUncompressedSound: offersUncompressedSound
            case .videoSlowMotionPlayback: offersSlowMotion
            case .videoAlsoSaveUnmodified: offersPictureStyles && offersVideoPictureStyles
            // Save To is a row of the Settings list, so it needs video itself too.
            case .videoRecordTo, .videoClipNames: offersVideo && offersDrives
            case .videoNormalContrast: offersNormalContrast
            case .videoFlickerHint: offersFlickerHint
            case .videoCleanMonitor: offersCleanMonitor
            case .videoReservedStorage: offersReservedStorage
            case .videoFinishSavingWhileLocked: offersFinishSaving
            case .videoWatchHaptics: offersWatchHaptics
            case .videoSmoothFocus: offersVideoSmoothFocus
            case .opticalStabilization: offersOpticalStabilization
            case .pictureStyleInUse: offersPictureStyles && hasPictureStyles
            case .pictureStyles, .importPictureStyles, .exportPictureStyles, .toneCurveWithStyles,
                .alsoSaveUnmodified, .pictureStyleInRAW, .showStyleName, .showSwipeHint:
                offersPictureStyles
            default: true
            }
        }
    }

    /// The items search lists: every row and page, without the group headers.
    static let searchable: [SettingsID] = SettingsID.allCases.filter {
        ![.photos, .privacy, .camera, .screen, .lightMeter, .more, .honestyCloseUpFocus, .honestyVideo, .accessibilityShutterSound]
            .contains($0)
    }

    /// The words of a search, split at white space.
    ///
    /// - Parameter query: The search text.
    /// - Returns: Its words; none for empty or blank text.
    static func words(of query: String) -> [String] {
        query.split(whereSeparator: \.isWhitespace).map(String.init)
    }

    /// A localized keyword list split into keywords: at commas, including the full-width and
    /// ideographic commas of Chinese and Japanese, and at semicolons.
    ///
    /// - Parameter list: The list, such as "metadata, EXIF, GPS".
    /// - Returns: The trimmed, non-empty keywords.
    static func keywords(from list: String) -> [String] {
        list.split(whereSeparator: { ",，、;；".contains($0) })
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    /// Whether a search's words are in a title or its keywords, ignoring case and diacritics, as
    /// the system's standard search does: each word (`requiresAll`) or any word.
    ///
    /// - Parameters:
    ///   - words: The words of the search.
    ///   - title: The localized title.
    ///   - keywords: The localized keywords.
    ///   - requiresAll: Whether every word must be found; otherwise any one is enough.
    /// - Returns: `true` on a match; `false` with no words.
    static func matches(_ words: [String], title: String, keywords: [String], requiresAll: Bool = false) -> Bool {
        guard !words.isEmpty else { return false }
        let found = { (word: String) in
            title.localizedStandardContains(word) || keywords.contains { $0.localizedStandardContains(word) }
        }
        return requiresAll ? words.allSatisfy(found) : words.contains(where: found)
    }

    /// What a search finds: the camera pointers and the Settings items, in the order of the
    /// Settings list.
    ///
    /// An item matches when it has every word of the search, so "focus on faces" finds Focus on
    /// Faces alone. When nothing has every word, an item that has any word matches, so a search
    /// for several things at once ("shutter flash manual") lists each of them.
    ///
    /// - Parameters:
    ///   - query: The search text.
    ///   - availability: What this device and screen offer.
    /// - Returns: The matching pointers and items.
    static func results(for query: String, availability: Availability) -> (pointers: [CameraPointer], settings: [SettingsID]) {
        let words = words(of: query)
        guard !words.isEmpty else { return ([], []) }
        let items = searchable.filter(availability.offers).map { id in
            (id, String(localized: SettingsText.title(of: id)), SettingsText.keywords(of: id).map { keywords(from: String(localized: $0)) } ?? [])
        }
        let pointers = CameraPointer.all.map { pointer in
            (pointer, String(localized: pointer.title), pointer.keywords.map { keywords(from: String(localized: $0)) } ?? [])
        }
        for requiresAll in [true, false] {
            let foundItems = items.filter { matches(words, title: $0.1, keywords: $0.2, requiresAll: requiresAll) }.map(\.0)
            let foundPointers = pointers.filter { matches(words, title: $0.1, keywords: $0.2, requiresAll: requiresAll) }.map(\.0)
            if !foundItems.isEmpty || !foundPointers.isEmpty { return (foundPointers, foundItems) }
        }
        return ([], [])
    }

    /// The Settings items a search finds (``results(for:availability:)``).
    ///
    /// - Parameters:
    ///   - query: The search text.
    ///   - availability: What this device and screen offer.
    /// - Returns: The matching items.
    static func settings(matching query: String, availability: Availability) -> [SettingsID] {
        results(for: query, availability: availability).settings
    }

    /// The camera controls a search finds (``results(for:availability:)``).
    ///
    /// - Parameters:
    ///   - query: The search text.
    ///   - availability: What this device and screen offer.
    /// - Returns: The matching pointers.
    static func pointers(matching query: String, availability: Availability = Availability()) -> [CameraPointer] {
        results(for: query, availability: availability).pointers
    }

    /// Where an item is, as a search result shows it: its group for a row of the Settings list,
    /// "Group › Page" for a row on a page, with the page named as the row that opens it is
    /// ("Video › All Video Settings"), "Presets" for a row on the Presets page, and "Settings" for
    /// the Presets row, which has no group.
    ///
    /// - Parameter id: The item.
    /// - Returns: The localized place.
    static func place(of id: SettingsID) -> String {
        let group = id.group.map { String(localized: SettingsText.title(of: $0)) }
        guard let page = id.page else { return group ?? SettingsText.settingsList }
        let pageName = String(localized: SettingsText.rowTitle(of: page))
        guard let group else { return pageName }
        return SettingsText.path(group, pageName)
    }

    /// Where an item is, as VoiceOver reads it, without the separator symbol.
    ///
    /// - Parameter id: The item.
    /// - Returns: The localized place.
    static func spokenPlace(of id: SettingsID) -> String {
        let group = id.group.map { String(localized: SettingsText.title(of: $0)) }
        guard let page = id.page else { return group ?? SettingsText.settingsList }
        let pageName = String(localized: SettingsText.rowTitle(of: page))
        guard let group else { return pageName }
        return SettingsText.spokenPath(group, pageName)
    }
}

/// The search results that replace the Settings list while searching: the pointers to the
/// camera under "On the Camera", then the settings under "In Settings". Choosing a setting opens
/// its page; a pointer doesn't navigate. With no match, the system's empty search state.
struct SettingsSearchResults: View {
    /// The search text.
    let query: String

    /// What this device and screen offer.
    let availability: SettingsSearch.Availability

    /// Opens an item.
    let open: (SettingsID) -> Void

    /// What the camera offers, to say why a setting found changes nothing on it now.
    let offer: CameraModeOffer

    /// Pushes Help's home page with the search, for "Search Help for".
    @Environment(\.openHelpHome) private var openHelpHome

    /// How many Help topics the Help section lists (`docs/design/manual-1.1.md`, 20.3).
    static let helpTopicCount = 3

    /// The manual, where Settings shows Help.
    private var manual: Manual? { availability.offersHelp ? ManualLibrary.bundled : nil }

    /// Creates the results.
    ///
    /// - Parameters:
    ///   - query: The search text.
    ///   - availability: What this device and screen offer.
    ///   - offer: What the camera offers (`NopeSettings.cameraModeOffer`).
    ///   - open: Opens an item.
    init(
        query: String, availability: SettingsSearch.Availability, offer: CameraModeOffer = .photoAndVideo,
        open: @escaping (SettingsID) -> Void
    ) {
        self.offer = offer
        self.query = query
        self.availability = availability
        self.open = open
    }

    /// The results, or the empty state.
    var body: some View {
        let (pointers, settings) = SettingsSearch.results(for: query, availability: availability)
        let topics = helpTopics
        if pointers.isEmpty && settings.isEmpty && topics.isEmpty {
            ContentUnavailableView.search(text: query)
                // Its own background, so the sheet's, which night mode's red can't reach, doesn't
                // show through in Night Mode (issue #88).
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(NopeColor.pageStyle)
        } else {
            NopeForm {
                if !pointers.isEmpty {
                    Section {
                        ForEach(pointers) { pointer in
                            pointerRow(pointer)
                        }
                    } header: {
                        Text("On the Camera", bundle: .module, comment: "Settings search: header above results for camera controls that are not in Settings; each says where the control is.")
                            .accessibilityAddTraits(.isHeader)
                    }
                }
                if !settings.isEmpty {
                    Section {
                        if let note = SettingsSearch.offerToName(for: settings, offer: offer).flatMap(VideoSettingsText.searchNote) {
                            note
                                .font(.footnote)
                                .foregroundStyle(CameraStyle.secondaryText)
                                .accessibilityIdentifier("settings.search.offerNote")
                        }
                        ForEach(settings, id: \.self) { id in
                            settingRow(id)
                        }
                    } header: {
                        // Only named when pointers are listed too, as drawn.
                        if !pointers.isEmpty {
                            Text("In Settings", bundle: .module, comment: "Settings search: header above results that are settings, each of which opens its page.")
                                .accessibilityAddTraits(.isHeader)
                        }
                    }
                }
                if let manual, !topics.isEmpty {
                    helpSection(topics, in: manual)
                }
            }
            // A new list for each set of results, not the last one changed in place. On iPad,
            // "mail" typed after another search left the one setting it finds, Send Feedback,
            // undrawn and not offered to VoiceOver: its section was an empty space above Help
            // (iPad Air 11-inch (M4) Simulator, iOS 27.2, 9 times of 10; docs/TESTING.md, "UI test
            // repairs from the 1.1.0 Mac proof"); with a list of its own it is drawn.
            .id(Self.listIdentity(pointers: pointers, settings: settings, topics: topics))
        }
    }

    /// What names one set of results: every result's identifier, in order, by section.
    ///
    /// - Parameters:
    ///   - pointers: The camera controls found.
    ///   - settings: The settings found.
    ///   - topics: The Help topics found.
    /// - Returns: The identity of the list that shows them.
    static func listIdentity(pointers: [CameraPointer], settings: [SettingsID], topics: [ManualSearch.Result]) -> [[String]] {
        [pointers.map(\.id), settings.map(\.rawValue), topics.map(\.topic.rawValue)]
    }

    /// The first Help topics the same search finds (`docs/design/manual-1.1.md`, 20.3, decision
    /// M4), or none where Settings shows no Help.
    private var helpTopics: [ManualSearch.Result] {
        guard let manual else { return [] }
        return Array(
            ManualSearch.results(for: query, in: manual, lacking: availability.lacking(in: manual)).prefix(Self.helpTopicCount))
    }

    /// Help, after the settings: the first topics found, each opening the topic where it matched,
    /// and "Search Help for", which opens Help's home page with the same search. Shown only when
    /// a topic is found.
    ///
    /// - Parameters:
    ///   - topics: The topics found.
    ///   - manual: The manual.
    private func helpSection(_ topics: [ManualSearch.Result], in manual: Manual) -> some View {
        Section {
            ForEach(topics) { result in
                let topic = manual.topic(result.topic)
                let words = ManualSearch.words(of: query)
                NavigationLink(value: ManualPage.topic(result.topic, anchor: result.anchor)) {
                    ManualRowLabel(
                        title: Text(ManualSearchResults.marked(topic?.title ?? "", words: words)),
                        lines: [
                            topic.flatMap { manual.group($0.group) }.map { Text(verbatim: $0.title) },
                            Text(ManualSearchResults.marked(result.line, words: words)),
                            result.lacksFeature ? Text(ManualText.notOnThisDevice) : nil,
                        ])
                }
                .accessibilityIdentifier("settings.search.help.\(result.topic.rawValue)")
            }
            Button {
                openHelpHome?(search: query)
            } label: {
                SettingsValueRow(title: Text(HelpText.searchHelpFor(query)), value: nil, mark: .chevron)
            }
            .foregroundStyle(.primary)
            .accessibilityIdentifier("settings.search.help.searchHelp")
        } header: {
            Text(ManualText.help)
                .accessibilityAddTraits(.isHeader)
        }
    }

    /// A camera control and where it is; not a button.
    ///
    /// - Parameter pointer: The pointer.
    private func pointerRow(_ pointer: CameraPointer) -> some View {
        Label {
            VStack(alignment: .leading, spacing: NopeSpace.xxs) {
                Text(pointer.title)
                Text(pointer.place.text)
                    .font(.footnote)
                    .foregroundStyle(CameraStyle.secondaryText)
            }
            .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: "camera")
                .accessibilityHidden(true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(String(localized: pointer.title)). \(String(localized: pointer.place.text))."))
        .accessibilityIdentifier("settings.search.camera.\(pointer.id)")
    }

    /// A setting and where it is; opens it.
    ///
    /// - Parameter id: The setting.
    private func settingRow(_ id: SettingsID) -> some View {
        Button {
            open(id)
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: NopeSpace.xxs) {
                    Text(SettingsText.title(of: id))
                    Text(verbatim: SettingsSearch.place(of: id))
                        .font(.footnote)
                        .foregroundStyle(CameraStyle.secondaryText)
                }
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: NopeSpace.xs)
                Image(systemName: "chevron.forward")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(CameraStyle.secondaryText)
                    .accessibilityHidden(true)
            }
            .contentShape(.rect)
        }
        .foregroundStyle(.primary)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            Text(verbatim: SettingsText.spokenResult(String(localized: SettingsText.title(of: id)), SettingsSearch.spokenPlace(of: id))))
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("settings.search.\(id.rawValue)")
    }
}
