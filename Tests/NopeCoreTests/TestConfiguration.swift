import Foundation

@testable import NopeCore

// The package has no default configuration (decision 209): every app passes its own. The tests
// pass this one, Photivra Nope Camera's 1.1.0 values written out, so each test that predates the
// change keeps asserting the same output. The app's own values are pinned against these in
// App/NopeAppUnitTests/AppConfigurationTests.swift.

/// The values the package's tests configure.
enum TestConfiguration {
    /// The details 1.1.0 turns on when "Remove all optional details" is turned off: the "Default"
    /// column of `docs/PRIVACY.md`.
    static let itemsOnWhenCustomizing: Set<MetadataItem> = [
        .dateAndTime, .cameraMakeAndModel, .lensMakeAndModel, .exactCameraModel, .lensCorrections,
        .exposureSettings, .appNameAndVersion,
    ]

    /// The generic camera model's text in 1.1.0, "Generic camera" (decision 211, item A14).
    static let metadataText = MetadataTextOptions(genericCameraModel: "Generic camera")!

    /// A second text, which the tests run through the written properties, the allowlist's text
    /// rule, the read-back and the share copy.
    static let secondMetadataText = MetadataTextOptions(genericCameraModel: "Example camera 2")!

    /// The DNG preview in 1.1.0: a JPEG of at most 1024 pixels and 300,000 bytes (decision 211,
    /// item A15).
    static let dngPreview = DNGPreviewOptions.jpeg(longestSide: 1024, maximumByteCount: 300_000, qualities: [0.8, 0.6, 0.4])

    /// 1.1.0's preview size, as the writer and the verifier take it.
    static var previewJPEG: DNGPreviewOptions.JPEG { dngPreview.jpeg! }

    /// The viewer's limits in 1.1.0 (decision 211, item A16): 100 records, 20 previews of at most
    /// 3072 pixels, 128 MiB of held files, a 156-pixel thumbnail and a preview quality of 0.9.
    static let viewer = ViewerLimits(
        maximumRecords: 100, maximumPreviews: 20, previewMaximumPixelSize: 3072, maximumHeldFileBytes: 134_217_728,
        thumbnailPixelSize: 156, previewQuality: 0.9)

    /// The capture options of 1.1.0, written out (decision 211, items A1 to A6 and A8 to A11): a
    /// Bayer RAW session asks for zero shutter lag and responsive capture; the processed path is at
    /// `.speed` with every other switch off; brackets are not stabilized; each lens uses its first
    /// Bayer format and HEIF where it offers HEVC; and a lens with Bayer RAW captures it.
    static let capture = CaptureOptions(
        raw: RAWSessionOptions(zeroShutterLag: true, responsiveCapture: true)!,
        processed: ProcessedCaptureOptions(
            qualityPrioritization: .speed, zeroShutterLag: false, responsiveCapture: false,
            fastCapturePrioritization: false, constantColor: false, contentAwareDistortionCorrection: false,
            compressionQuality: .systemDefault)!,
        stabilizesBrackets: false, preferredBayerFormats: [], processedContainer: .heifWhereAvailable,
        preference: .bayerRAWWhereAvailable, frontLenses: .everyChoice)

    /// A second set of capture options, every field other than 1.1.0's, for the tests that show the
    /// options are the app's.
    static let secondCapture = CaptureOptions(
        raw: RAWSessionOptions(zeroShutterLag: false, responsiveCapture: false)!,
        processed: ProcessedCaptureOptions(
            qualityPrioritization: .quality, zeroShutterLag: true, responsiveCapture: true,
            fastCapturePrioritization: true, constantColor: true, contentAwareDistortionCorrection: true,
            compressionQuality: .medium)!,
        stabilizesBrackets: true, preferredBayerFormats: ["bgg4"], processedContainer: .jpeg,
        preference: .processedAlways, frontLenses: .uncroppedOnly)

    /// A second set of limits, inside the bounds, for the tests that show the limits are the
    /// app's.
    static let secondViewer = ViewerLimits(
        maximumRecords: 3, maximumPreviews: 2, previewMaximumPixelSize: 1024, maximumHeldFileBytes: 1000,
        thumbnailPixelSize: 64, previewQuality: 0.5)

    /// The timings and thresholds of 1.1.0, written out (decision 211, item A18): the idle pause
    /// after 3 minutes, the viewfinder's lower rate after 10 seconds (3 when hot or in Low Power
    /// Mode), the storage warning below 25 photos, the battery warning at 3%, a series' stop at
    /// 10%, the dimmed screen at 0.1, and the Live Activity's 30, 60, 600, 30 and 120 seconds.
    static let timing = TimingOptions(
        idlePause: .seconds(180), previewIdleDelay: .seconds(10), constrainedPreviewIdleDelay: .seconds(3),
        lowStoragePhotoCount: 25, lowBatteryLevel: 0.03, seriesStopBatteryLevel: 0.1, dimmedBrightness: 0.1,
        liveActivityStaleMarginSeconds: 30, liveActivitySavingStaleSeconds: 60,
        liveActivityUnattendedStaleSeconds: 600, liveActivityMinimumUpdateInterval: 30,
        liveActivityEndedDuration: 120)

    /// A second set of timings, every value other than 1.1.0's and inside the bounds, for the
    /// tests that show the timings are the app's.
    static let secondTiming = TimingOptions(
        idlePause: .seconds(60), previewIdleDelay: .seconds(20), constrainedPreviewIdleDelay: .seconds(5),
        lowStoragePhotoCount: 5, lowBatteryLevel: 0.2, seriesStopBatteryLevel: 0.3, dimmedBrightness: 0.4,
        liveActivityStaleMarginSeconds: 5, liveActivitySavingStaleSeconds: 10,
        liveActivityUnattendedStaleSeconds: 100, liveActivityMinimumUpdateInterval: 7,
        liveActivityEndedDuration: 15, steadyHintQuietTime: .seconds(600), flickerHintQuietTime: .seconds(300), tooBrightHintQuietTime: .seconds(240),
        closeUpHintQuietTime: .seconds(180), recordingLockSettleTime: .seconds(2), recordingPauseLimit: .seconds(60))

    /// The lists and limits of 1.1.0, written out (decision 211, item A17): exposure brackets of
    /// 3, 5 or 7 frames 1/3, 2/3, 1 or 2 EV apart, focus brackets of 3 to 50 frames, astro runs of
    /// 5 to 300 frames, Interval Shooting's listed intervals and counts, bursts of up to 50
    /// frames, the torch's five levels and preset names of up to 40 characters.
    static let drive = DriveOptions(
        exposureBracketFrameCounts: [3, 5, 7], exposureBracketSteps: [1.0 / 3.0, 2.0 / 3.0, 1, 2],
        focusBracketFrameCounts: [3, 5, 7, 10, 12, 15, 20, 30, 40, 50],
        astroFrameCounts: [5, 10, 20, 30, 50, 100, 200, 300],
        listedIntervals: [1, 2, 3, 5, 10, 15, 20, 30, 60, 120, 300, 600, 900, 1800, 3600],
        listedPhotoCounts: [2, 3, 5, 10, 20, 30, 50, 100, 200, 500, 999], maximumBurstFrames: 50,
        torchLevels: [0.1, 0.25, 0.5, 0.75, 1], maximumPresetNameLength: 40)!

    /// A second set of lists and limits, every value other than 1.1.0's and inside the bounds,
    /// for the tests that show the lists are the app's.
    static let secondDrive = DriveOptions(
        exposureBracketFrameCounts: [2, 5], exposureBracketSteps: [0.5, 1.5], focusBracketFrameCounts: [4, 8, 16],
        astroFrameCounts: [7, 70], listedIntervals: [4, 40], listedPhotoCounts: [6, 60], maximumBurstFrames: 16,
        torchLevels: [0.3, 0.9], maximumPresetNameLength: 12)!

    /// Every setting's first value in 1.1.0, written out (decision 211, question 7 (a)): the
    /// package's built-in values, which a fresh install of 1.1.0 read from an empty store.
    static var values110: FactorySettings {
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
        return FactorySettings(
            save: SaveSettings(), showsManualControls: false, startsInCleanView: false, lastPhotoOpens: .photos,
            overlays: overlays, overlayOpacity: .solid, cleanViewTools: .none, fastShutter: .handheld, flashMode: .off, torchLevel: 0.25, isNightModeOn: false,
            tintsViewfinderInNightMode: false, keepsScreenOn: false, dimAfter: .twoMinutes, keepsNightModeAfterAstro: false,
            showsLiveActivity: false, followsFaces: false, smoothsPhotoFocus: false, stabilizesLens: false,
            captureControlItems: [], offersControlsLock: false,
            pinch: .switchLenses, hiddenDriveModes: [], hiddenManualControls: [],
            timerDelay: .threeSeconds, burstSpeed: .fast, startsOnTimer: false, interval: nil,
            showsSteadyHint: true, showsCloseUpHint: true,
            appearance: "standard",
            customColors: ThemeCustomColors(background: NopeRGB(hex: 0x000000), foreground: NopeRGB(hex: 0xFFFFFF)),
            shutterSound: true, whenSharing: .asSaved, neutralFileNames: false, showsProcessedMarker: true, showsNoRAWOnLensButtons: true, showsFocalLengths: false, photoSizes: [:],
            assistantAccess: false, assistantAsk: .everyAction, correctsDistortion: false,
            meterMatch: .off, video: .neutral, cameraMode: .photo, cameraModeOffer: .photoAndVideo)
    }
}

extension NopeConfiguration {
    /// The tests' configuration: the documented policy, no factory values (every setting has the
    /// package's built-in value), full auto on the default lens, 1.1.0's details on when
    /// customizing, and 1.1.0's generic camera model, DNG preview, viewer limits, capture
    /// options, timings and lists.
    static let test = NopeConfiguration(
        metadataPolicy: .documented, factorySettings: .empty, factoryCamera: .factory,
        itemsOnWhenCustomizing: TestConfiguration.itemsOnWhenCustomizing, itemsOutsideRemoveAll: [], development: .neutral,
        metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview,
        viewer: TestConfiguration.viewer, capture: TestConfiguration.capture, timing: TestConfiguration.timing,
        drive: TestConfiguration.drive)
}

extension DriveOptions {
    /// The tests' lists and limits: 1.1.0's (``TestConfiguration/drive``).
    static let test = TestConfiguration.drive
}

extension TimingOptions {
    /// The tests' timings: 1.1.0's (``TestConfiguration/timing``).
    static let test = TestConfiguration.timing
}

extension NopeSettings {
    /// Loads the settings from a `UserDefaults` with the tests' configuration, as the removed
    /// `init(defaults:)` did with the package's.
    ///
    /// - Parameter defaults: The store to read and write.
    convenience init(defaults: UserDefaults) {
        self.init(store: UserDefaultsSettingsStore(defaults), configuration: .test)
    }
}

extension MetadataSettings {
    /// Turns "Remove all optional details" on or off with the tests' details on when customizing.
    ///
    /// - Parameter isOn: `true` turns every item off; `false` turns on 1.1.0's details.
    mutating func setRemovesAllOptionalDetails(_ isOn: Bool) {
        setRemovesAllOptionalDetails(isOn, customizing: TestConfiguration.itemsOnWhenCustomizing)
    }
}
