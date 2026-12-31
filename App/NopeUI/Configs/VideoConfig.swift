import NopeCore

// Photivra Nope Camera's video choices (issue #22; docs/plans/1.3.0.md, 3.7): which formats it
// offers, which it starts with, and every video setting's first value. Honesty rule (AGENTS.md,
// rule 3): what the app says about its video rests on these values. Whatever an app passes, the
// package never turns on video HDR, Cinematic video, Center Stage or spatial video.
//
// The app and its Lock Screen camera pass the same values.

/// Photivra Nope Camera's video options and factory settings.
enum VideoConfig {
    /// Every format the lens has is offered (decisions V12 and V13) but ProRes 422 Proxy: ProRes RAW
    /// HQ and ProRes RAW, Apple Log 2, Apple Log and standard video in ProRes 422 HQ, 422 and 422 LT,
    /// and standard video in HEVC, which every lens has (the maintainer's decisions of 2026-12-28).
    /// ProRes 422 Proxy keeps the least of the ProRes codecs, so this app leaves it out (the
    /// maintainer's decision of 2026-12-29); the package still records it for an app that offers it.
    /// A stored choice of it is recorded in ProRes 422 LT, the nearest codec, and the camera says so.
    /// It starts with the highest
    /// quality the lens records to the storage in use (the maintainer's decision of 2026-12-28): ProRes
    /// RAW HQ, then ProRes RAW, where a drive takes them; else ProRes 422 HQ in Apple Log 2, then in
    /// Apple Log, then as standard video; and HEVC on a lens without ProRes. Standard video is labeled
    /// as processed (V39).
    /// HEVC is recorded at a high data rate, with no setting (the maintainer's decision of
    /// 2026-12-24, V43).
    /// Photo and Video each keep their own ISO, shutter speed and aperture, so a shutter for a video
    /// doesn't reach a photo (the maintainer's decision of 2026-12-28).
    /// Every video has the largest size the lens has in its format and at its frame rate, open gate
    /// included, so there is no Resolution setting (the maintainer's decisions of 2026-12-28).
    /// The largest size wins over the format to start with: a preferred format that would record a
    /// smaller size than another is passed over until the person chooses it (the maintainer's
    /// decision of 2026-12-28). Open gate counts as 4K for that, so HEVC in open gate doesn't pass over
    /// ProRes in 4K (the maintainer's decision of 2026-12-29).
    /// For another app: any formats, any to start with, one set of values for both modes, and the
    /// size left to the person (`recordsLargestSize: false`).
    static let options = VideoOptions(
        offeredFormats: Set(VideoFormat.allCases.filter { $0.codec != .proRes422Proxy }), preferredFormats: [.proResRAWHQ, .proResRAW, .appleLog2ProRes, .appleLogProRes, .standardProRes, .standard],
        hevcDataRate: .high,
        // `A001_Kitchen_T3`, and `A001_Kitchen_T3_G` once it is marked as a good take. A mark can't
        // be taken back in the app. For another app: any prefix and suffix, or no suffix for no mark.
        clipNames: ClipNamePattern(reelDigits: 3, takePrefix: "T", goodTakeSuffix: "_G"),
        keepsExposurePerMode: true, recordsLargestSize: true,
        // This app offers no photo during a recording for now (the maintainer's decision of 2026-12-31):
        // no button, no setting, and a stored choice of one is left unread. For another app: `true`, the default.
        offersPhotoWhileRecording: false)

    /// What a recording may say about itself (issue #22): the documented video allowlist
    /// (docs/PRIVACY.md, "Videos"), under the same switches as a photo's details.
    ///
    /// While the person's Date and Time detail is off, a timecode of the time of day would still
    /// say when the video was recorded, so it counts from zero then (the maintainer's decision of
    /// 2026-12-23, which narrows V15). `VideoTimecodeText.timecodeExplanation` describes the value; change both together.
    /// Record Run holds no time of day, so it goes on then (the maintainer's decision of 2026-12-28).
    /// For another app: any `MovieMetadataPolicy`, which is then that app's allowlist to document.
    ///
    /// - Parameter appVersion: The app's version, written only while its detail is on.
    /// - Returns: The options.
    static func metadata(appVersion: String) -> MovieMetadataOptions {
        // The same choice as for photos: an entry the policy doesn't name is kept and marked.
        var policy = MovieMetadataPolicy.documented
        policy.unrecognizedEntries = MetadataConfig.unrecognizedEntries
        policy.blockedEntries = MetadataConfig.blockedEntriesInVideo
        return MovieMetadataOptions(
            policy: policy, softwareName: NopeBrand.app.softwareName, appVersion: appVersion, timecodeWithoutDate: .fromZero,
            keepsRecordRunWithoutDate: true)
    }

    /// Every video setting before the person changes it, each written out
    /// (docs/design/release-1.3.md, section 5): the least processing and the least added.
    static var settings: VideoSettings {
        var settings = VideoSettings()
        // The app's own first choice on each lens (`options`).
        settings.format = nil
        // Never read: `options` records the largest size.
        settings.resolution = nil
        settings.frameRate = 30
        // A shutter speed set by hand follows the frame rate. For another app: `false` leaves it as set.
        settings.keepsShutterAngle = true
        // Stabilization crops and warps each frame, so it is off (decision V4).
        settings.stabilization = .off
        // The camera's noise reduction for low light changes the picture, so it is always off: this
        // app has no setting for it (the maintainer's decisions of 2026-12-29). iOS turns it on by
        // itself unless an app says no.
        settings.reducesLowLightNoise = false
        // The lens moves more slowly, so a change of focus stands out less in the recording (the
        // maintainer's decision of 2026-12-27). It changes no pixel, so it isn't processing.
        settings.smoothsFocus = true
        // The camera goes on adjusting to the light, as it does before a recording.
        settings.locksExposureAndWhiteBalance = false
        settings.recordsSound = true
        settings.soundChannels = .stereo
        // The microphone's own samples, where iOS allows it (the maintainer's decision of 2026-12-28). For
        // another app: `false` leaves the format to iOS.
        settings.recordsUncompressedSound = true
        // The least sound processing iOS has, until the person turns iOS's processing for video on
        // (the maintainer's decision of 2026-12-29).
        settings.usesSystemSoundProcessing = false
        settings.microphoneID = nil
        // iOS chooses the side the built-in microphones record from.
        settings.microphoneDirection = nil
        settings.inputGain = nil
        settings.monitorsSound = false
        settings.monitorVolume = nil
        settings.driveID = nil
        settings.alsoSavesUnmodified = false
        // A video still saving when the device locks isn't lost (the maintainer's decision of 2026-12-23).
        settings.finishesSavingWhileLocked = true
        settings.timecode = .timeOfDay
        settings.showsTimecode = false
        // The shutter reads as a speed alone until the person asks for the angle (the maintainer's
        // decision of 2026-12-28).
        settings.showsShutterAngle = false
        // A connected monitor mirrors the iPhone, as iOS does by itself, until the person asks for
        // the picture alone.
        settings.showsCleanMonitorPicture = false
        settings.slowMotionPlayback = .atRateRecorded
        settings.isTimeLapse = false
        settings.timeLapseInterval = 2
        settings.timeLapsePlaybackRate = 30
        // Never read: `options` offers no photo during a recording.
        settings.photoWhileRecording = .off
        settings.frameGuide = .off
        settings.showsSafeArea = false
        settings.viewfinderLook = .asRecorded
        settings.viewfinderTable = nil
        settings.showsRedFrame = true
        settings.showsFlickerHint = true
        // On, and the person can turn it off (the maintainer's decision of 2026-12-28).
        settings.showsTooBrightHint = true
        // Red by default, and a theme may recolor it (the maintainer's decision of 2026-12-21).
        settings.recordsInThemeColor = false
        settings.namesClips = false
        settings.clipCamera = ""
        settings.clipReel = 1
        settings.clipScene = ""
        settings.clipTake = 1
        settings.watchHaptics = WatchRecordingHaptics(
            isOn: true, started: .init(isOn: true, pattern: .start), saved: .init(isOn: true, pattern: .stop),
            failed: .init(isOn: true, pattern: .error))
        return settings
    }
}
