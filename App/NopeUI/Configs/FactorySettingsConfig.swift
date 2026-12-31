import NopeCore

// Every setting's first value, and the camera the app opens on (decision 202, as changed by
// decision 209; decision 211, question 7 (a); decision 212). Each value is 1.1.0's, so a fresh
// install and Factory Defaults behave as in 1.1.0; AppConfigurationTests pins every one.

/// Photivra Nope Camera's factory settings and factory camera.
enum FactorySettingsConfig {
    /// The save settings: the package's built-in ones, with a HEIF copy beside the RAW (the
    /// maintainer's decision of 2026-12-23: a picture style shows on the copies only, so new
    /// installs start with one; a person updating from 1.1 who never chose formats keeps RAW
    /// only, `SharedSettingsStore.keepEarlierFormats`), and outside Remove All Optional Details
    /// (`MetadataConfig.itemsOutsideRemoveAll`) Lens Correction Instructions and Noise Data off.
    static var save: SaveSettings {
        var save = SaveSettings()
        save.setFormat(.heif, isSelected: true)
        save.metadata.set(.lensCorrections, isOn: false, outsideRemoveAll: MetadataConfig.itemsOutsideRemoveAll)
        save.metadata.set(.noiseData, isOn: false, outsideRemoveAll: MetadataConfig.itemsOutsideRemoveAll)
        return save
    }

    /// Every setting before the person changes it, and what Factory Defaults returns to. Each
    /// field must be written: `FactorySettings` has no default. For another app: any value of
    /// each, such as night mode on or JPEG added to the formats.
    static var values: FactorySettings {
        FactorySettings(
            // RAW and HEIF, every optional detail removed; Noise Data and Lens Correction
            // Instructions, which have switches of their own, are off too (the maintainer's
            // decisions of 2026-12-29 and 2026-12-25); signing
            // off; the RAW pairing (none: each file is its own photo), front-camera mirroring and
            // the copies' file options unset, so each reads as its built-in value and is stored
            // only once the person changes it.
            save: save,
            showsManualControls: false,
            startsInCleanView: false,
            lastPhotoOpens: .photos,
            overlays: overlays,
            // 90% in every theme: the lowest one value at which every built-in theme's text passes
            // (the maintainer's decision of 2026-12-30, issue #446; `NopeMaterial.passingDimming`).
            overlayOpacity: OverlayOpacity(percent: 90),
            // Nothing stays while the controls are hidden (the maintainer's decision of 2026-12-30,
            // issue #447), the grid, level, frame guides, focus peaking, zebras and false color included,
            // which stayed in 1.2.
            cleanViewTools: .none,
            fastShutter: .handheld,
            flashMode: .off,
            torchLevel: 0.25,
            isNightModeOn: false,
            tintsViewfinderInNightMode: false,
            keepsScreenOn: false,
            dimAfter: .twoMinutes,
            keepsNightModeAfterAstro: false,
            showsLiveActivity: false,
            followsFaces: false,
            // Photos always focus at the usual speed: the app has no setting for it (the maintainer's
            // decision of 2026-12-28). Apple describes the slower lens movement for video
            // (`isSmoothAutoFocusEnabled`).
            smoothsPhotoFocus: false,
            // Optical Stabilization starts off (the maintainer's decision of 2026-12-27): a photo is
            // taken as it always was until the person asks for the lens to be held steady.
            stabilizesLens: false,
            // The Camera Control changes nothing on a light press until the person chooses what
            // (the maintainer's decision of 2026-12-27).
            captureControlItems: [],
            // Lock Controls isn't offered until the person turns it on in Settings (the maintainer's
            // decision of 2026-12-28): Q and the camera stay as they are without it.
            offersControlsLock: false,
            pinch: .switchLenses,
            hiddenDriveModes: [],
            // Every manual control shows until the person hides one (the maintainer's decision of
            // 2026-12-29, issue #441).
            hiddenManualControls: [],
            timerDelay: .threeSeconds,
            burstSpeed: .fast,
            startsOnTimer: false,
            // No remembered interval series (issue #274): Interval starts from the factory
            // camera's series until the person changes it.
            interval: nil,
            showsSteadyHint: true,
            showsCloseUpHint: true,
            appearance: "standard",
            customColors: customColors,
            shutterSound: true,
            whenSharing: .asSaved,
            neutralFileNames: false,
            showsProcessedMarker: true,
            showsNoRAWOnLensButtons: true,
            // Lens buttons read 0.5×, 1×, 5× until the person asks for millimeters (the
            // maintainer's decision of 2026-12-29).
            showsFocalLengths: false,
            photoSizes: [:],
            assistantAccess: false,
            assistantAsk: .everyAction,
            // Distortion Correction (decision 211, item A7, as changed by the maintainer on
            // 2026-12-19): off, so the camera's geometric correction stays off on every lens that
            // lets apps turn it off, as in 1.1.0. It never changes a DNG.
            correctsDistortion: false,
            // Calibration (issue #391; the maintainer, 2026-12-22): off, so the Light Meter
            // shows the camera's own reading until the person sets an adjustment.
            meterMatch: .off,
            // Video (issue #22): the camera opens in Photo with both modes offered.
            video: VideoConfig.settings,
            cameraMode: .photo,
            cameraModeOffer: .photoAndVideo)
    }

    /// Every viewfinder overlay off, with the thirds grid, magenta focus peaking of medium strength and
    /// the clipping zebras as the styles they start with.
    static var overlays: OverlayOptions {
        var overlays = OverlayOptions()
        overlays.showsGrid = false
        overlays.gridStyle = .thirds
        overlays.showsLevel = false
        overlays.showsFocusPeaking = false
        overlays.focusPeakingColor = .magenta
        overlays.focusPeakingStrength = .medium
        overlays.showsHistogram = false
        overlays.showsWaveform = false
        overlays.waveformStyle = .brightness
        overlays.showsVectorscope = false
        overlays.showsLiveReadout = false
        overlays.showsZebras = false
        overlays.zebraLevel = .clipping
        overlays.showsFalseColor = false
        return overlays
    }

    /// The Custom appearance's colors before the person picks any: black and white.
    static let customColors = ThemeCustomColors(background: NopeRGB.black, foreground: NopeRGB.white)

    /// The camera at launch and after Factory Defaults: full auto on the default lens, in
    /// Single. For another app: any `CameraSetup`, such as a lens or a drive mode.
    static let camera = CameraSetup.factory
}
