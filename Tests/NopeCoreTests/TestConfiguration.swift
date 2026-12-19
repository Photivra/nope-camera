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
        preference: .bayerRAWWhereAvailable)

    /// A second set of capture options, every field other than 1.1.0's, for the tests that show the
    /// options are the app's.
    static let secondCapture = CaptureOptions(
        raw: RAWSessionOptions(zeroShutterLag: false, responsiveCapture: false)!,
        processed: ProcessedCaptureOptions(
            qualityPrioritization: .quality, zeroShutterLag: true, responsiveCapture: true,
            fastCapturePrioritization: true, constantColor: true, contentAwareDistortionCorrection: true,
            compressionQuality: .medium)!,
        stabilizesBrackets: true, preferredBayerFormats: ["bgg4"], processedContainer: .jpeg,
        preference: .processedAlways)

    /// A second set of limits, inside the bounds, for the tests that show the limits are the
    /// app's.
    static let secondViewer = ViewerLimits(
        maximumRecords: 3, maximumPreviews: 2, previewMaximumPixelSize: 1024, maximumHeldFileBytes: 1000,
        thumbnailPixelSize: 64, previewQuality: 0.5)

    /// Every setting's first value in 1.1.0, written out (decision 211, question 7 (a)): the
    /// package's built-in values, which a fresh install of 1.1.0 read from an empty store.
    static var values110: FactorySettings {
        var overlays = OverlayOptions()
        overlays.showsGrid = false
        overlays.gridStyle = .thirds
        overlays.showsLevel = false
        overlays.showsFocusPeaking = false
        overlays.showsHistogram = false
        overlays.showsLiveReadout = false
        overlays.pinsLiveReadout = false
        overlays.showsZebras = false
        overlays.zebraLevel = .clipping
        overlays.showsFalseColor = false
        return FactorySettings(
            save: SaveSettings(), showsManualControls: false, startsInCleanView: false, lastPhotoOpens: .photos,
            overlays: overlays, fastShutter: .handheld, flashMode: .off, torchLevel: 0.25, isNightModeOn: false,
            tintsViewfinderInNightMode: false, keepsScreenOn: false, dimAfter: .twoMinutes, keepsNightModeAfterAstro: false,
            showsLiveActivity: false, followsFaces: false, pinch: .switchLenses, hiddenDriveModes: [],
            timerDelay: .threeSeconds, burstSpeed: .fast, startsOnTimer: false, showsSteadyHint: true,
            appearance: "standard",
            customColors: ThemeCustomColors(background: NopeRGB(hex: 0x000000), foreground: NopeRGB(hex: 0xFFFFFF)),
            shutterSound: true, whenSharing: .asSaved, neutralFileNames: false, showsProcessedMarker: true, photoSizes: [:],
            assistantAccess: false, assistantAsk: .everyAction, correctsDistortion: false)
    }
}

extension NopeConfiguration {
    /// The tests' configuration: the documented policy, no factory values (every setting has the
    /// package's built-in value), full auto on the default lens, 1.1.0's details on when
    /// customizing, and 1.1.0's generic camera model, DNG preview, viewer limits and capture
    /// options.
    static let test = NopeConfiguration(
        metadataPolicy: .documented, factorySettings: .empty, factoryCamera: .factory,
        itemsOnWhenCustomizing: TestConfiguration.itemsOnWhenCustomizing, development: .neutral,
        metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview,
        viewer: TestConfiguration.viewer, capture: TestConfiguration.capture)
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
