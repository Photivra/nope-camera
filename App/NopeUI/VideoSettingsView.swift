import NopeCore
import SwiftUI

/// The words of Settings › Video (issue #22; docs/design/release-1.3.md, section 5, and
/// release-1.3-ux.md, sections 6 and 15). Claims are in `Honesty.xcstrings`.
enum VideoSettingsText {
    /// A group's heading (string VT85).
    ///
    /// - Parameter group: The group.
    /// - Returns: The heading.
    static func heading(of group: VideoSettingsRows.Group) -> LocalizedStringResource {
        switch group {
        case .whatIsRecorded:
            LocalizedStringResource("What is recorded", bundle: SettingsText.bundle, comment: "Heading on the Video page in Settings, over the format, size, frame rate and stabilization of a recording (issue #22, string VT85).")
        case .focusAndExposure:
            LocalizedStringResource("Focus and exposure", bundle: SettingsText.bundle, comment: "Heading on the Video page in Settings, over what focus and exposure do in a recording (issue #22, string VT111).")
        case .sound:
            LocalizedStringResource("Video section: Sound", defaultValue: "Sound", bundle: SettingsText.bundle, comment: "Heading on the Video page in Settings, over the settings of a recording's sound (issue #22, string VT85).")
        case .whereItIsSaved:
            LocalizedStringResource("Where it is saved", bundle: SettingsText.bundle, comment: "Heading on the Video page in Settings, over where a recording is saved and how its file is named (issue #22, string VT85).")
        case .otherWays:
            LocalizedStringResource("Other ways to record", bundle: SettingsText.bundle, comment: "Heading on the Video page in Settings, over time-lapse, photos while recording and slow motion (issue #22, string VT85).")
        case .onTheScreenOnly:
            LocalizedStringResource("On the screen only", bundle: SettingsText.bundle, comment: "Heading on the Video page in Settings, over settings that change what the screen shows to help see the picture, and never what is recorded (issue #22, string VT85).")
        case .whenControlsAreHidden: CleanViewToolsText.heading
        case .signsAndHints:
            LocalizedStringResource("Signs and hints", bundle: SettingsText.bundle, comment: "Heading on the Video page in Settings, over the red frame and its color, which are signs that the camera records, and the hints the camera shows about flicker and a picture that is too bright (issue #22). Approved by the maintainer, 2026-12-28.")
        case .otherDevices:
            LocalizedStringResource("Other devices", bundle: SettingsText.bundle, comment: "Heading on the Video page in Settings, over what a connected monitor shows and what an Apple Watch plays while the camera records video (issue #22). Approved by the maintainer, 2026-12-28.")
        }
    }

    /// The note under On the Screen Only and under Signs and Hints (string VT70).
    static let screenOnlyNote = Text(
        "These change what you see. They are never recorded.", tableName: "Honesty", bundle: .module,
        comment: "Note under the groups \"On the screen only\" and \"Signs and hints\" on the Video page in Settings (issue #22, string VT70). Must not claim more than the English. Approved by the maintainer, 2026-12-23.")

    /// The line under Stabilization.
    ///
    /// - Parameter levels: The levels offered.
    /// - Returns: The line; with more than Standard to choose, it also says which levels crop more.
    static func stabilizationExplanation(for levels: [VideoStabilization]) -> LocalizedStringResource {
        levels.contains { $0 > .standard } ? cinematicStabilizationExplanation : standardStabilizationExplanation
    }

    /// The line where a Cinematic level is offered. What it says of them is Apple's documentation
    /// (`AVCaptureVideoStabilizationMode.cinematic`).
    private static let cinematicStabilizationExplanation = LocalizedStringResource(
        "Crops and steadies each frame. This is processing. The Cinematic levels crop more than Standard.", table: "Honesty", bundle: SettingsText.bundle,
        comment: "Explains the Stabilization setting on the Video page in Settings (issue #22, decision V4). Cinematic and Standard are names of its choices; use their translations. It is said only where a Cinematic level is offered. Must not claim more, or admit less, than the English. Approved by the maintainer, 2026-12-28.")

    /// The line where Standard is the only level.
    private static let standardStabilizationExplanation = LocalizedStringResource(
        "Crops and steadies each frame. This is processing.", table: "Honesty", bundle: SettingsText.bundle,
        comment: "Explains the Stabilization switch on the Video page in Settings (issue #22, decision V4). Must not claim more, or admit less, than the English. Approved by the maintainer, 2026-12-23.")

    /// The line under the iOS Sound Processing switch.
    static let soundProcessingExplanation = Text(
        "iOS shapes the sound as it does for video. Off, the app asks iOS for the least processing, and iOS may then record with one microphone.",
        tableName: "Honesty", bundle: .module,
        comment: "Explains the iOS Sound Processing switch on the Video page in Settings (issue #22). Says only what Apple documents: with the least processing, iOS uses the device's primary microphone. Never say the sound is unprocessed. Must not claim more, or admit less, than the English. Approved by the maintainer, 2026-12-29.")

    /// The line under the Smooth Autofocus switch.
    static let smoothFocusExplanation = Text(
        "Focus changes more slowly, so it looks smoother in a video.", bundle: .module,
        comment: "Explains the Smooth Autofocus switch on the Video page in Settings (decision V44, string VT97). It changes how the lens moves, not the picture. Don't claim that focus is better, or that the video is processed more or less.")

    /// The line under the Keep Shutter Angle switch.
    static let keepShutterAngleExplanation = Text(
        "When the frame rate changes, the shutter speed changes to keep the angle you set, such as 180°. Applies to a shutter you set yourself.", bundle: .module,
        comment: "Explains the Keep Shutter Angle switch on the Video page in Settings (issue #22, string VT106). It applies only to a shutter speed set in Manual Controls, not to one on Auto. The angle is the part of a frame's time the picture is exposed for, in degrees: the film camera term.")

    /// The line under the Show Shutter Angle switch.
    static let showShutterAngleExplanation = Text(
        "Shows the shutter's angle, such as 180°, beside the shutter speed. Keep Shutter Angle works with it on or off.", bundle: .module,
        comment: "Explains the Show Shutter Angle switch on the Video page in Settings (issue #22). The angle is the part of a frame's time the picture is exposed for, in degrees: the film camera term. Keep Shutter Angle is the name of another switch on the page: use its translation.")

    /// The line under the Clean Picture on Monitor switch.
    static let cleanMonitorExplanation = Text(
        "In Video, a connected monitor shows only the camera's picture, without the controls. Off: it shows the iPhone's screen.", bundle: .module,
        comment: "Explains the Clean Picture on Monitor switch on the Video page in Settings. A monitor is an external display or television connected to the iPhone or iPad. With the switch off, iOS mirrors the device's screen on it. Approved by the maintainer, 2026-12-28.")

    /// What Also Save Unmodified does (decision V11).
    static let alsoSaveUnmodifiedExplanation = Text(
        "With a LUT in use, also saves the video without the LUT, as a separate video. 4K then records at up to 30 fps.", tableName: "Honesty", bundle: .module,
        comment: "Explains the Also Save Unmodified switch on the Video page in Settings: when on and a LUT is in use, the video without the LUT is saved too, as its own video (issue #362). A 4K video is then recorded at 30 frames per second at most, because the device can't encode two faster ones at once. A LUT is the person's own .cube color look. Must not claim more than the English. Approved by the maintainer, 2026-12-31.")

    /// The line under Pro Video Storage. The 10 GB are `ReservedVideoStorage.isUsed(for:)`'s.
    static let reservedStorageExplanation = Text(
        "Space iOS keeps free for ProRes. The app records ProRes videos to it while it has at least 10 GB left. Set its size in iOS Settings.",
        bundle: .module,
        comment: "Explains Pro Video Storage on the Video page in Settings (issue #22), a row that opens iOS Settings. It applies to videos recorded on the device, not to an external drive. ProRes is a name.")

    /// The second line under Pro Video Storage while it couldn't be filled up again
    /// (`VideoModel.reservedStorageWasNotFilled`).
    static let reservedStorageNotFilled = Text(
        "It couldn't be filled up again: there is too little free space.",
        bundle: .module,
        comment: "Second line under Pro Video Storage on the Video page in Settings (issue #22), shown after a video used some of the space iOS keeps free for ProRes and the device has too little free space to fill it up again. \"It\" is Pro Video Storage, named on the row above. Approved by the maintainer, 2026-12-29.")

    /// The lines under Pro Video Storage.
    ///
    /// - Parameter wasNotFilled: Whether it couldn't be filled up again after the last video.
    /// - Returns: What it is, then that it is short.
    static func reservedStorageDetails(wasNotFilled: Bool) -> [Text] {
        wasNotFilled ? [reservedStorageExplanation, reservedStorageNotFilled] : [reservedStorageExplanation]
    }

    /// How much of Pro Video Storage is left, or what iOS is doing with it.
    ///
    /// - Parameter storage: The reading.
    /// - Returns: The value of its row.
    static func value(of storage: ReservedVideoStorage) -> String {
        if storage.activities.contains(.resizing) {
            return String(localized: "Pro Video Storage: Changing Size", defaultValue: "Changing Size…", bundle: .module, comment: "Value of Pro Video Storage on the Video page in Settings while iOS creates the space or changes its size, after the person changed it in iOS Settings (issue #22). It ends in an ellipsis because it is in progress. Approved by the maintainer, 2026-12-29.")
        }
        if storage.activities.contains(.filling) {
            return String(localized: "Pro Video Storage: Filling Up", defaultValue: "Filling Up…", bundle: .module, comment: "Value of Pro Video Storage on the Video page in Settings while iOS fills the space up again after a video used some of it (issue #22). It ends in an ellipsis because it is in progress. Approved by the maintainer, 2026-12-29.")
        }
        guard storage.isSetUp else {
            return String(localized: "Pro Video Storage: Not Set Up", defaultValue: "Not Set Up", bundle: .module, comment: "Value of Pro Video Storage on the Video page in Settings: the person hasn't set any space aside in iOS Settings (issue #22).")
        }
        let left = storage.remainingBytes.formatted(.byteCount(style: .file))
        let size = storage.capacityBytes.formatted(.byteCount(style: .file))
        return String(localized: "\(left) of \(size) left", bundle: .module, comment: "Value of Pro Video Storage on the Video page in Settings (issue #22): how much of the space set aside is still free, such as 64 GB of 100 GB left. Both values are sizes with their unit.")
    }

    /// The line under the Lock Exposure and White Balance switch (string VT109).
    static let lockExposureAndWhiteBalanceExplanation = Text(
        "When a recording starts, the camera keeps its exposure and white balance until the recording stops. Focus still changes.",
        tableName: "Honesty", bundle: .module,
        comment: "Explains the Lock Exposure and White Balance switch on the Video page in Settings (issue #22, string VT109): what the camera set by itself stays at its value while a video is recorded. Must not claim more than the English. Approved by the maintainer, 2026-12-27.")

    /// The line under the Uncompressed Sound switch.
    static let uncompressedSoundExplanation = Text(
        "Records sound without compression, as Linear PCM. Off, or where iOS doesn't allow it, sound is saved in the best compressed format iOS offers.", tableName: "Honesty", bundle: .module,
        comment: "Explains the Uncompressed Sound switch on the Video page in Settings (issue #22). Linear PCM is the name of a sound format; don't translate it. iOS may refuse it, so the text says what is saved then. Must not claim more than the English. Approved by the maintainer, 2026-12-28.")

    /// The line under the Finish Saving While Locked switch.
    static let finishSavingWhileLockedExplanation = Text(
        "If the device locks while a video is saving, the app can go on saving it for a short time. Until it is saved, the app can still read its temporary file. Off, the video may be lost.",
        tableName: "Honesty", bundle: .module,
        comment: "Explains the Finish Saving While Locked switch on the Video page in Settings (issue #22). The temporary file is the app's own copy, deleted after the save. Privacy wording: must not claim more than the English. Approved by the maintainer, 2026-12-23.")

    /// The line under Photo While Recording.
    static let photoWhileRecordingExplanation = LocalizedStringResource(
        "Shows a photo button while you record. Without RAW, the photo is saved as HEIF.",
        table: "Honesty", bundle: SettingsText.bundle,
        comment: "Explains Photo While Recording on the Video page in Settings (issue #22). RAW When Available is a choice on the same row; the camera gives no RAW during some recordings. Processing wording: must not claim more than the English. Approved by the maintainer, 2026-12-28.")

    /// Why Photo While Recording changes nothing now, or `nil` when it does.
    ///
    /// - Parameters:
    ///   - offer: What the camera offers.
    ///   - plan: What the lens records, or `nil` when it can record nothing.
    /// - Returns: The reason.
    static func noPhotoReason(offer: CameraModeOffer, plan: VideoPlan?) -> LocalizedStringResource? {
        if !offer.allows(.photo) {
            return LocalizedStringResource("The camera is set to Video Only.", bundle: SettingsText.bundle, comment: "Under Photo While Recording on the Video page in Settings, whose row is dimmed: Camera Modes in Settings is Video Only, which takes no photos (issue #22, string VT93).")
        }
        if plan?.allowsPhotos == false {
            return LocalizedStringResource("The camera takes no photos while it records Apple Log 2.", bundle: SettingsText.bundle, comment: "Under Photo While Recording on the Video page in Settings, while the format is Apple Log 2 (issue #22). Apple Log 2 is a name.")
        }
        return nil
    }

    /// A choice of Photo While Recording.
    ///
    /// - Parameter choice: The choice.
    /// - Returns: Its name.
    @MainActor static func name(of choice: VideoSettings.PhotoWhileRecording) -> String {
        switch choice {
        case .leastProcessed:
            String(localized: "RAW When Available", bundle: .module, comment: "Choice of Photo While Recording on the Video page in Settings: RAW where the camera gives it during a recording, otherwise HEIF (issue #22). RAW is a file format name.")
        case .heif:
            FormatsSettingsView.name(of: .heif)
        case .off:
            String(localized: "Photo While Recording: Off", defaultValue: "Off", bundle: .module, comment: "Choice of Photo While Recording on the Video page in Settings: no photo can be taken during a recording (issue #22).")
        }
    }

    /// The line under Frame Rate while the rates above `VideoPlan.fastestRateOfTwoFiles` are dimmed.
    static let twoFilesLimit = LocalizedStringResource(
        "With a LUT and Also Save Unmodified on, 4K records at up to 30 fps.", bundle: SettingsText.bundle,
        comment: "Under Frame Rate on the Format page of the video settings, while faster rates are dimmed (issue #22): why. Also Save Unmodified is the switch's name. The device can't encode two 4K videos at once at a faster rate. Approved by the maintainer, 2026-12-31.")

    /// The lines under Frame Rate: why rates are dimmed, and what the fast rates are for or where to find them.
    ///
    /// - Parameters:
    ///   - slowMotion: Where the lens has them, or `nil` when there is nothing to say.
    ///   - isLimited: Whether rates are dimmed (``twoFilesLimit``).
    /// - Returns: The lines. None for `VideoChoices.SlowMotion.inResolution(_:)`, which this app, with no
    ///   size to choose, never gets.
    static func frameRateHints(_ slowMotion: VideoChoices.SlowMotion?, isLimited: Bool) -> [LocalizedStringResource] {
        (isLimited ? [twoFilesLimit] : []) + slowMotionHints(slowMotion)
    }

    /// The lines under Frame Rate on slow motion.
    ///
    /// - Parameter slowMotion: Where the lens has its rates, or `nil` when there is nothing to say.
    /// - Returns: The lines (``frameRateHints(_:isLimited:)``).
    private static func slowMotionHints(_ slowMotion: VideoChoices.SlowMotion?) -> [LocalizedStringResource] {
        switch slowMotion {
        case .offered(let inSmallerSize):
            let purpose = LocalizedStringResource("Rates above 60 fps are for slow motion. Slow the video down in an editor.", bundle: SettingsText.bundle, comment: "Under Frame Rate on the Format page of the video settings, where the list holds a rate such as 120 fps (issue #22): what those rates are for. The file keeps every frame, and an editor slows it down. Approved by the maintainer, 2026-12-28.")
            let size = LocalizedStringResource("They may record in a smaller size.", bundle: SettingsText.bundle, comment: "Under Frame Rate on the Format page of the video settings, after the line about slow motion (issue #22): the rates above 60 fps may record in a smaller size than the usual rates, such as 1080p instead of 4K. Approved by the maintainer, 2026-12-28.")
            return inSmallerSize ? [purpose, size] : [purpose]
        case .inFormat(let format):
            return [LocalizedStringResource("For slow motion, choose \(VideoText.name(of: format)), which has rates above 60 fps.", bundle: SettingsText.bundle, comment: "Under Frame Rate on the Format page of the video settings, where the chosen format has no rate for slow motion but another has (issue #22). The placeholder is a format of the list above, such as HEVC · Processed. Approved by the maintainer, 2026-12-28.")]
        case .notOnThisLens:
            return [LocalizedStringResource("This lens has no rates above 60 fps for slow motion.", bundle: SettingsText.bundle, comment: "Under Frame Rate on the Format page of the video settings, where the lens in use has no rate for slow motion in any format (issue #22). Lens is the camera's, such as the ultra wide. Approved by the maintainer, 2026-12-28.")]
        case .inResolution, nil:
            return []
        }
    }

    /// The line under Slow Motion Playback.
    static let slowMotionExplanation = LocalizedStringResource(
        "For videos above 60 fps. Tells other apps how to play them. Not every app follows it.", bundle: SettingsText.bundle,
        comment: "Explains Slow Motion Playback on the Video page in Settings (issue #22): the file says whether it is meant to play at full speed or in slow motion.")

    /// A choice of Slow Motion Playback.
    ///
    /// - Parameter playback: The choice.
    /// - Returns: Its name.
    static func name(of playback: VideoSettings.SlowMotionPlayback) -> String {
        switch playback {
        case .atRateRecorded:
            String(localized: "At the Rate Recorded", bundle: .module, comment: "Choice of Slow Motion Playback on the Video page in Settings: the video is meant to play at full speed (issue #22).")
        case .markedAsSlowMotion:
            String(localized: "Marked as Slow Motion", bundle: .module, comment: "Choice of Slow Motion Playback on the Video page in Settings: the file says that it is meant to play in slow motion (issue #22).")
        }
    }

    /// The line under Frame Guides.
    static let frameGuidesExplanation = LocalizedStringResource(
        "Lines on the picture that show the shape of another frame.", bundle: SettingsText.bundle,
        comment: "Explains Frame Guides on the Video page in Settings: thin lines, with the picture darker outside them (issue #22). Nothing is cropped.")

    /// The line under the False Color switch.
    static let falseColorExplanation = Text(
        "Shows the picture's brightness as colors, with a legend. Photos use this setting too.", bundle: .module,
        comment: "Explains the False Color switch on the Video page in Settings (issue #22). The same switch is on Viewfinder Overlays.")

    /// The line under the Red Frame While Recording switch (string VT33).
    static let redFrameExplanation = Text(
        "Shows a red frame around the picture while recording, so you can see it from a distance.", bundle: .module,
        comment: "Explains the Red Frame While Recording switch on the Video page in Settings (issue #22, string VT33).")

    /// The line under the Flicker Hint switch (string VT116).
    static let flickerHintExplanation = Text(
        "Shows a hint when the camera reports flickering lights and the shutter speed may show them as bands. After you close it, it stays away for an hour.",
        bundle: .module,
        comment: "Explains the Flicker Hint switch on the Video page in Settings (string VT116). The hour is the app's own (TimingConfig). Approved by the maintainer, 2026-12-27.")

    /// The line under the Too Bright Hint switch.
    static let tooBrightHintExplanation = Text(
        "Shows a hint when the video is too bright for the shutter you set and the camera can't make it darker. After you close it, it stays away for an hour.",
        bundle: .module,
        comment: "Explains the Too Bright Hint switch on the Video page in Settings. \"The shutter you set\" is a shutter speed set by hand. The hour is the app's own (TimingConfig). Approved by the maintainer, 2026-12-28.")

    /// The line under the Theme Color for Recording switch.
    static let themeColorExplanation = Text(
        "The record button, the dot beside REC and the frame use the theme's color instead of red. With the Standard theme they stay red.",
        bundle: .module,
        comment: "Explains the Theme Color for Recording switch on the Video page in Settings (issue #22). REC is the text beside the recording time: keep it unchanged. Standard is the name of the app's first color theme.")

    /// The line under a picture's formats in the list of formats: what the picture is for, and what
    /// it costs (string V39 for standard video; the maintainer's wish of 2026-12-28 for the others).
    ///
    /// - Parameter picture: What the picture is.
    /// - Returns: The line.
    static func explanation(of picture: VideoFormat.Picture) -> LocalizedStringResource {
        switch picture {
        case .raw:
            LocalizedStringResource(
                "The sensor's data, for an editor to develop. Very large files.", table: "Honesty", bundle: SettingsText.bundle,
                comment: "Under the ProRes RAW formats in the list of video formats in Settings (issue #22). An editor is a video editing app, which develops the raw data. Must not claim more than the English. Approved by the maintainer, 2026-12-28.")
        case .appleLog2, .appleLog:
            LocalizedStringResource(
                "For color grading. ProRes 422 HQ keeps the most detail. Each one after it makes smaller files and keeps less.", table: "Honesty", bundle: SettingsText.bundle,
                comment: "Under the Apple Log and the Apple Log 2 formats in the list of video formats in Settings, which are ProRes 422 HQ, ProRes 422 and ProRes 422 LT in that order (issue #22). Color grading is adjusting a video's colors in an editing app; ProRes 422 HQ is a name. Must not claim more than the English. Approved by the maintainer, 2026-12-28.")
        case .standard:
            LocalizedStringResource(
                "The least processed standard video this device records.", table: "Honesty", bundle: SettingsText.bundle,
                comment: "Under the formats of standard video, such as HEVC · Processed, in the list of video formats in Settings (issue #22, decision V39). The camera processes this video; this is the least it can. Must not claim more than the English. Approved by the maintainer, 2026-12-23.")
        }
    }

    /// The line under a format's name: about how large its files are (the maintainer's decision of
    /// 2026-12-28 to offer every ProRes codec, which differ in just that).
    ///
    /// Honesty: an estimate, from the data rate each codec aims for, and the line says "About".
    ///
    /// - Parameters:
    ///   - bytesPerMinute: About how many bytes a minute takes.
    ///   - locale: The locale to format for.
    /// - Returns: The line, such as "About 6.6 GB a minute".
    static func size(bytesPerMinute: Int64, locale: Locale = .current) -> String {
        let size = bytesPerMinute.formatted(.byteCount(style: .file).locale(locale))
        return String(localized: "About \(size) a minute", table: "Honesty", bundle: .module, locale: locale, comment: "Under a video format in the list of video formats in Settings: about how large its files are, with the size and frame rate in use (issue #22). The value is a file size, such as 6.6 GB. An estimate: never leave out \"About\". Approved by the maintainer, 2026-12-28.")
    }

    /// Why a format can't be chosen now (string VT95).
    ///
    /// - Parameter format: The format.
    /// - Returns: The sentence.
    static func needsDrive(_ format: VideoFormat) -> String {
        String(localized: "Connect an external drive to record \(VideoText.name(of: format)).", bundle: .module, comment: "Under a dimmed video format in Settings: the device records it only to an external drive, and none is connected (issue #22, string VT95). The value is the format's name, such as ProRes RAW.")
    }

    /// Why a format can't be chosen now on a device that records ProRes inside only in Pro Video Storage.
    ///
    /// The 10 GB are `ReservedVideoStorage.isUsed(for:)`'s.
    ///
    /// - Parameter format: The format.
    /// - Returns: The sentence.
    static func needsReservedStorage(_ format: VideoFormat) -> String {
        String(localized: "\(VideoText.name(of: format)) needs at least 10 GB of Pro Video Storage, set up in iOS Settings, or an external drive.", bundle: .module, comment: "Under a dimmed ProRes format in Settings, on an iPhone that records ProRes only to Pro Video Storage or to an external drive, while neither is there (issue #22). The value is the format's name, such as Apple Log · ProRes 422 HQ. Pro Video Storage is Apple's name: use the words of iOS Settings in your language. Approved by the maintainer, 2026-12-29.")
            .replacing(" GB", with: "\u{00A0}GB")
    }

    /// The note among search results for what the camera doesn't offer now (string VT65).
    ///
    /// - Parameter offer: The choice of Settings › Camera › Camera Modes.
    /// - Returns: The note, or `nil` when the camera offers both.
    static func searchNote(for offer: CameraModeOffer) -> Text? {
        switch offer {
        case .photoAndVideo: nil
        case .photoOnly:
            VideoText.photoOnlyNote
        case .videoOnly:
            VideoText.videoOnlyNote
        }
    }
}

/// Settings › Video: every choice for a recording, in groups named for what they decide (issue
/// #22; docs/design/release-1.3-ux.md, section 6; figure `release-1.3/settings-video.html`).
///
/// The first line is the format line as the camera shows it, so the result of the rows below is
/// always in view. The choices are those of `CameraModel.videoSettingsLens`, worked out by the
/// package (`VideoChoices`). The groups and their rows are ``VideoSettingsRows``, which also says
/// how to add a row.
struct VideoSettingsView: View {
    /// The settings to show and change.
    let settings: NopeSettings

    /// The camera, for what its lens can record.
    let camera: CameraModel

    /// What this device and screen offer.
    let availability: SettingsSearch.Availability

    /// Where Settings is, to scroll to a row search opened, or `nil`.
    @Environment(SettingsNavigation.self) private var navigation: SettingsNavigation?

    /// Whether the app is in front: the person may have been to iOS Settings meanwhile.
    @Environment(\.sceneActivity) private var sceneActivity

    /// Creates the page.
    ///
    /// - Parameters:
    ///   - settings: The settings to show and change.
    ///   - camera: The camera.
    ///   - availability: What this device and screen offer.
    init(settings: NopeSettings, camera: CameraModel, availability: SettingsSearch.Availability) {
        self.settings = settings
        self.camera = camera
        self.availability = availability
    }

    /// The format line, the groups, then links to where the details of each file are set and to
    /// what each format still processes, on the Honesty page.
    var body: some View {
        NopeForm {
            if let plan = camera.videoChoices(settings.video)?.plan {
                Section {
                    Text(verbatim: VideoText.formatLine(plan, place: camera.video.place, guide: settings.video.frameGuide))
                        .accessibilityIdentifier("settings.video.formatLine")
                }
            }
            ForEach(VideoSettingsRows.groups(availability: availability), id: \.self) { group in
                Section {
                    ForEach(VideoSettingsRows.rows(in: group, availability: availability), id: \.self) { id in
                        row(id)
                    }
                    // A row rather than a section footer, so it follows Dynamic Type at the largest
                    // sizes, as on Viewfinder Overlays.
                    if group.hasScreenOnlyNote {
                        VideoSettingsText.screenOnlyNote
                            .font(.footnote)
                            .foregroundStyle(CameraStyle.secondaryText)
                    }
                    if group == .whenControlsAreHidden {
                        CleanViewToolsText.videoNote
                            .font(.footnote)
                            .foregroundStyle(CameraStyle.secondaryText)
                    }
                } header: {
                    Text(VideoSettingsText.heading(of: group))
                }
            }
            // Details in Each File and Honesty each have one place on the Settings list, under Privacy
            // and under More (the maintainer's decisions of 2026-12-29): a link to either here read as
            // a second page for videos.
        }
        .navigationTitle(Text(SettingsText.video))
        .task(id: sceneActivity) {
            if sceneActivity == .active { await camera.send(.video(.readReservedStorage)) }
        }
        .modifier(SettingsScrollTarget(navigation: navigation, page: .video))
    }

    /// One row.
    ///
    /// - Parameter id: The row, one of ``VideoSettingsRows/all(in:)``.
    @ViewBuilder private func row(_ id: SettingsID) -> some View {
        switch id {
        case .videoKeepShutterAngle:
            toggle(id, explanation: VideoSettingsText.keepShutterAngleExplanation)
        case .videoStabilization:
            if let choices = camera.videoChoices(settings.video), let plan = choices.plan {
                // The level in use, which is a weaker one where the format doesn't have the person's.
                SettingsChoiceRow(
                    title: SettingsText.videoStabilization,
                    selection: Binding(
                        get: { plan.stabilization }, set: { level in settings.changeVideo { $0.stabilization = level } }),
                    choices: [[.off] + choices.stabilizationLevels],
                    details: [VideoSettingsText.stabilizationExplanation(for: choices.stabilizationLevels)],
                    menuName: { VideoText.name(of: $0) })
                .settingsContainerRow(id)
            }
        case .videoSoundProcessing:
            toggle(id, explanation: VideoSettingsText.soundProcessingExplanation)
                .disabled(camera.video.state.isActive)
        case .videoSmoothFocus:
            toggle(id, explanation: VideoSettingsText.smoothFocusExplanation)
        case .videoLockExposureAndWhiteBalance:
            toggle(id, explanation: VideoSettingsText.lockExposureAndWhiteBalanceExplanation)
        case .videoAlsoSaveUnmodified:
            toggle(id, explanation: VideoSettingsText.alsoSaveUnmodifiedExplanation)
        case .videoTimecode:
            TimecodeSettingRow(video: Binding(get: { settings.video }, set: { video in settings.changeVideo { $0 = video } }))
                .settingsContainerRow(id)
            if let start = VideoSettingsRows.recordRunStart(settings, options: camera.video.metadataOptions, plan: camera.videoChoices(settings.video)?.plan) {
                RecordRunRows(start: start) { settings.setRecordRun(.zero) }
            }
        case .videoSound:
            SoundSettingRow(settings: settings, camera: camera)
        case .videoMicrophone:
            SettingsPageRow(page: .videoMicrophone, value: nil)
        case .videoUncompressedSound:
            // Dimmed with Sound, whose row says why.
            toggle(id, explanation: VideoSettingsText.uncompressedSoundExplanation)
                .disabled(camera.video.state.isActive)
        case .videoMonitoring:
            SettingsPageRow(page: .videoMonitoring, value: nil)
        case .videoClipNames:
            ClipNamesSettingRows(
                video: Binding(get: { settings.video }, set: { video in settings.changeVideo { $0 = video } }),
                pattern: camera.video.options?.clipNames)
        case .videoReservedStorage:
            ReservedStorageRow(camera: camera)
        case .videoFinishSavingWhileLocked:
            toggle(id, explanation: VideoSettingsText.finishSavingWhileLockedExplanation)
        case .videoTimeLapse:
            SettingsPageRow(page: .videoTimeLapse, value: TimeLapseText.value(of: settings.video))
        case .videoPhotoWhileRecording:
            let reason = VideoSettingsText.noPhotoReason(
                offer: settings.cameraModeOffer, plan: camera.videoChoices(settings.video)?.plan)
            SettingsChoiceRow(
                title: SettingsText.videoPhotoWhileRecording,
                selection: Binding(
                    get: { settings.video.photoWhileRecording },
                    set: { choice in settings.changeVideo { $0.photoWhileRecording = choice } }),
                choices: [VideoSettings.PhotoWhileRecording.allCases],
                details: [VideoSettingsText.photoWhileRecordingExplanation] + [reason].compactMap { $0 },
                menuName: { VideoSettingsText.name(of: $0) })
            // Apple Log 2 only sets it aside: another format uses it again.
            .disabled(!settings.cameraModeOffer.allows(.photo))
            .settingsContainerRow(id)
        case .videoSlowMotionPlayback:
            SettingsChoiceRow(
                title: SettingsText.videoSlowMotionPlayback,
                selection: Binding(
                    get: { settings.video.slowMotionPlayback },
                    set: { playback in settings.changeVideo { $0.slowMotionPlayback = playback } }),
                choices: [VideoSettings.SlowMotionPlayback.allCases], details: [VideoSettingsText.slowMotionExplanation],
                menuName: { VideoSettingsText.name(of: $0) })
            .settingsContainerRow(id)
        case .videoNormalContrast:
            toggle(id, explanation: NormalContrastText.explanation)
        case .videoFrameGuides:
            SettingsChoiceRow(
                title: SettingsText.videoFrameGuides,
                selection: Binding(
                    get: { settings.video.frameGuide }, set: { guide in settings.changeVideo { $0.frameGuide = guide } }),
                choices: [VideoSettings.FrameGuide.allCases], details: [VideoSettingsText.frameGuidesExplanation],
                menuName: { FrameGuideText.name(of: $0) })
            .settingsContainerRow(id)
        case .videoSafeArea:
            toggle(id, explanation: Text(verbatim: FrameGuideText.safeAreaExplanation))
        case .videoFalseColor:
            // The switch of Viewfinder Overlays, which photos use too.
            ExplainedToggle(
                isOn: Binding(get: { settings.overlays.showsFalseColor }, set: { settings.setShowsFalseColor($0) }),
                title: Text(SettingsText.title(of: id)), explanation: VideoSettingsText.falseColorExplanation)
            .settingsRow(id)
        case .videoShowTimecode:
            toggle(id, explanation: VideoTimecodeText.showTimecodeExplanation)
        case .videoShowShutterAngle:
            toggle(id, explanation: VideoSettingsText.showShutterAngleExplanation)
        case .videoCleanMonitor:
            toggle(id, explanation: VideoSettingsText.cleanMonitorExplanation)
        case .videoCleanViewScopes, .videoCleanViewGuides:
            CleanViewToolToggle(id, settings: settings)
        case .videoRedFrame:
            toggle(id, explanation: VideoSettingsText.redFrameExplanation)
        case .videoFlickerHint:
            toggle(id, explanation: VideoSettingsText.flickerHintExplanation)
        case .videoTooBrightHint:
            toggle(id, explanation: VideoSettingsText.tooBrightHintExplanation)
        case .videoThemeColor:
            toggle(id, explanation: VideoSettingsText.themeColorExplanation)
        case .videoWatchHaptics:
            SettingsPageRow(page: .videoWatchHaptics, value: WatchHapticsText.value(isOn: settings.video.watchHaptics.isOn))
        default:
            EmptyView()
        }
    }

    /// A row that is a switch, of the setting ``VideoSettingsRows/switchedSetting(of:)`` names.
    ///
    /// - Parameters:
    ///   - id: The row.
    ///   - explanation: What it does.
    @ViewBuilder private func toggle(_ id: SettingsID, explanation: Text) -> some View {
        if let value = VideoSettingsRows.switchedSetting(of: id) {
            ExplainedToggle(
                isOn: Binding(get: { settings.video[keyPath: value] }, set: { isOn in settings.changeVideo { $0[keyPath: value] = isOn } }),
                title: Text(SettingsText.title(of: id)), explanation: explanation)
            .settingsRow(id)
        }
    }
}

/// Settings › Video › Format: Frame Rate (the maintainer's decision of 2026-12-28), whose choices
/// are the format's, then every format the lens has, the least processed first: a group for each
/// picture, with a row for each codec and a line that says what the picture is for. A format that
/// needs an external drive while none is connected stays in the list, dimmed, with the reason
/// (decision V35).
///
/// Frame Rate comes first since the list holds every ProRes codec: under up to fifteen formats it
/// would be far from the top, and the camera's format line opens this page for it too.
struct VideoFormatSettingsView: View {
    /// The settings to show and change.
    let settings: NopeSettings

    /// The camera, for the formats of its lens.
    let camera: CameraModel

    /// What this device and screen offer, which decides the rows beside the formats.
    let availability: SettingsSearch.Availability

    /// The Settings navigation, so that a search result scrolls to Frame Rate; `nil` outside Settings.
    @Environment(SettingsNavigation.self) private var navigation: SettingsNavigation?

    /// Whether the app is in front: the person may have been to iOS Settings meanwhile.
    @Environment(\.sceneActivity) private var sceneActivity

    /// Creates the page.
    ///
    /// - Parameters:
    ///   - settings: The settings to show and change.
    ///   - camera: The camera.
    ///   - availability: What this device and screen offer.
    init(settings: NopeSettings, camera: CameraModel, availability: SettingsSearch.Availability) {
        self.settings = settings
        self.camera = camera
        self.availability = availability
    }

    /// Frame Rate, then the groups. The checkmark is on the format that is recorded, which is another
    /// than the person chose while the lens can't record that one.
    var body: some View {
        let choices = camera.videoChoices(settings.video)
        NopeForm {
            let rows = VideoSettingsRows.formatPageRows(
                availability: availability, waitsForStorage: choices?.formats.contains(where: \.needsReservedStorage) ?? false)
            if !rows.isEmpty {
                Section {
                    ForEach(rows, id: \.self) { settingRow($0) }
                }
            }
            ForEach(VideoFormatSections.sections(of: choices?.formats ?? [])) { section in
                Section {
                    ForEach(section.choices, id: \.format) { choice in
                        row(choice, isSelected: choice.format == choices?.plan?.format)
                    }
                } header: {
                    Text(verbatim: VideoText.heading(of: section.picture))
                } footer: {
                    Text(VideoSettingsText.explanation(of: section.picture))
                }
            }
        }
        .navigationTitle(Text(SettingsText.videoFormat))
        // The person may have set Pro Video Storage up in iOS Settings meanwhile.
        .task(id: sceneActivity) {
            if sceneActivity == .active { await camera.send(.video(.readReservedStorage)) }
        }
        .modifier(SettingsScrollTarget(navigation: navigation, page: .videoFormat))
    }

    /// One row under the formats.
    ///
    /// - Parameter id: The row, one of ``VideoSettingsRows/formatPageRows``.
    @ViewBuilder private func settingRow(_ id: SettingsID) -> some View {
        switch id {
        case .videoFrameRate:
            if let choices = camera.videoChoices(settings.video), let plan = choices.plan {
                // A time-lapse plays at its own rate, on its page.
                let isTimeLapse = plan.timeLapse != nil
                SettingsChoiceRow(
                    title: SettingsText.videoFrameRate,
                    selection: Binding(
                        get: { isTimeLapse ? settings.video.frameRate : plan.frameRate },
                        set: { rate in settings.changeVideo { $0.frameRate = rate } }),
                    choices: [choices.frameRates], dimmed: Set(choices.frameRatesTooFastForTwoFiles),
                    details: isTimeLapse
                        ? [TimeLapseText.frameRateNote]
                        : VideoSettingsText.frameRateHints(
                            choices.slowMotion, isLimited: !choices.frameRatesTooFastForTwoFiles.isEmpty),
                    menuName: { VideoText.frameRate($0) })
                .disabled(isTimeLapse)
                .settingsContainerRow(id)
            }
        case .videoReservedStorage:
            ReservedStorageRow(camera: camera)
        default:
            EmptyView()
        }
    }

    /// One format's row.
    ///
    /// - Parameters:
    ///   - choice: The format.
    ///   - isSelected: Whether it is recorded.
    private func row(_ choice: VideoChoices.FormatChoice, isSelected: Bool) -> some View {
        RowTarget { height in
            Button {
                settings.changeVideo { $0.format = choice.format }
            } label: {
                CheckmarkRow(isSelected: isSelected) {
                    VStack(alignment: .leading, spacing: NopeSpace.xxs) {
                        Text(verbatim: VideoText.name(of: choice.format.codec))
                            .nopeRowLabel()
                        if let caption = caption(for: choice) {
                            Text(verbatim: caption)
                                .font(.footnote)
                                .foregroundStyle(CameraStyle.secondaryText)
                        }
                    }
                }
                .rowTargetLabel(height)
            }
            // Not `.plain`, which fades a disabled row: the disabled color replaces that.
            .buttonStyle(NopeRowButtonStyle())
            .disabled(choice.needsDrive)
            // The codec alone names two rows alike, one under each Log curve: VoiceOver and Voice Control
            // get the whole name, as the camera's format line has it.
            .accessibilityLabel(Text(verbatim: VideoText.name(of: choice.format)))
            // Voice Control takes the name on the row, and the whole name where two rows share it.
            .accessibilityInputLabels([Text(verbatim: VideoText.name(of: choice.format.codec)), Text(verbatim: VideoText.name(of: choice.format))])
            .accessibilityValue(Text(verbatim: caption(for: choice) ?? ""))
            .accessibilityAddTraits(isSelected ? .isSelected : [])
            .accessibilityIdentifier("\(SettingsID.videoFormat.rawValue).\(choice.format.rawValue)")
        }
    }

    /// The line under a format's name: why it can't be chosen, or about how large its files are.
    ///
    /// - Parameter choice: The format.
    /// - Returns: The line, or `nil` where nothing says how large they are.
    private func caption(for choice: VideoChoices.FormatChoice) -> String? {
        if choice.needsReservedStorage { return VideoSettingsText.needsReservedStorage(choice.format) }
        return choice.needsDrive
            ? VideoSettingsText.needsDrive(choice.format)
            : VideoFormatSections.bytesPerMinute(of: choice).map { VideoSettingsText.size(bytesPerMinute: $0) }
    }
}

/// The Pro Video Storage row: what is left of the space iOS keeps free for ProRes, or what iOS is
/// doing with it, and a tap opens its page in iOS Settings. Shown on the Video page, and on the Format
/// page while a format waits for the space. Nothing on a device without it.
struct ReservedStorageRow: View {
    /// The camera, which reads the space.
    let camera: CameraModel

    /// Creates the row.
    ///
    /// - Parameter camera: The camera, which reads the space.
    init(camera: CameraModel) {
        self.camera = camera
    }

    /// The row, or nothing where the device has no such space.
    var body: some View {
        if let storage = camera.video.reservedStorage {
            Button {
                Task { await camera.send(.video(.openReservedStorageSettings)) }
            } label: {
                SettingsValueRow(
                    title: SettingsText.videoReservedStorage, value: Text(verbatim: VideoSettingsText.value(of: storage)),
                    mark: .chevron,
                    details: VideoSettingsText.reservedStorageDetails(wasNotFilled: camera.video.reservedStorageWasNotFilled))
            }
            .foregroundStyle(.primary)
            .modifier(SettingsRowButtonStyling())
            .settingsRow(.videoReservedStorage)
        }
    }
}

extension CameraModel {
    /// What Settings offers for a recording, on the lens it shows (`videoSettingsLens`).
    ///
    /// - Parameter settings: The person's choices.
    /// - Returns: The choices, or `nil` where the camera can't record video.
    func videoChoices(_ settings: VideoSettings) -> VideoChoices? {
        videoSettingsLens.flatMap { video.choices(for: $0, settings: settings) }
    }
}

extension NopeSettings {
    /// Changes one or more video settings and leaves the others.
    ///
    /// - Parameter change: Makes the change.
    func changeVideo(_ change: (inout VideoSettings) -> Void) {
        var video = self.video
        change(&video)
        setVideo(video)
    }
}
