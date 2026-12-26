import NopeCore

/// The consumer's own brand and configuration: every value the package takes from an app, written
/// out, as another app would (docs/PACKAGE.md). None of them names Photivra Nope Camera.
enum ConsumerConfiguration {
    /// The names the package writes into files and logs.
    static let brand = NopeBrand(
        fullName: "Package Consumer", signerName: "Package Consumer",
        certificateName: "Package Consumer signer", softwareName: "Package Consumer",
        logSubsystem: "org.example.consumer")

    /// The lists and limits of the controls.
    static let drive = DriveOptions(
        exposureBracketFrameCounts: [3, 5], exposureBracketSteps: [1],
        focusBracketFrameCounts: [3, 5], astroFrameCounts: [5, 10],
        listedIntervals: [1, 5, 60], listedPhotoCounts: [2, 10, 100], maximumBurstFrames: 20,
        torchLevels: [0.5, 1], maximumPresetNameLength: 30)!

    /// The timings and warning thresholds.
    static let timing = TimingOptions(
        idlePause: .seconds(120), previewIdleDelay: .seconds(10), constrainedPreviewIdleDelay: .seconds(3),
        lowStoragePhotoCount: 10, lowBatteryLevel: 0.05, seriesStopBatteryLevel: 0.1, dimmedBrightness: 0.2,
        liveActivityStaleMarginSeconds: 30, liveActivitySavingStaleSeconds: 60,
        liveActivityUnattendedStaleSeconds: 600, liveActivityMinimumUpdateInterval: 30,
        liveActivityEndedDuration: 120)

    /// The whole configuration: the package's documented metadata policy, every setting at its
    /// built-in value, full auto on the default lens, and copies developed with nothing added.
    static let configuration = NopeConfiguration(
        metadataPolicy: .documented,
        factorySettings: .empty,
        factoryCamera: .factory,
        itemsOnWhenCustomizing: [.dateAndTime], itemsOutsideRemoveAll: [],
        development: DevelopmentOptions(
            luminanceNoiseReduction: 0, colorNoiseReduction: 0, sharpness: 0, lensCorrection: false,
            detail: 0, moireReduction: 0, localContrast: 0, localToneMapping: 0, toneCurveAmount: 0, look: .none),
        metadataText: MetadataTextOptions(genericCameraModel: "Camera")!,
        dngPreview: .jpeg(longestSide: 1024, maximumByteCount: 1_048_576, qualities: [0.8]),
        viewer: ViewerLimits(
            maximumRecords: 20, maximumPreviews: 5, previewMaximumPixelSize: 2048,
            maximumHeldFileBytes: 67_108_864, thumbnailPixelSize: 128, previewQuality: 0.8),
        capture: CaptureOptions(
            raw: RAWSessionOptions(zeroShutterLag: true, responsiveCapture: true)!,
            processed: ProcessedCaptureOptions(
                qualityPrioritization: .speed, zeroShutterLag: false, responsiveCapture: false,
                fastCapturePrioritization: false, constantColor: false,
                contentAwareDistortionCorrection: false, compressionQuality: .maximum)!,
            stabilizesBrackets: false, preferredBayerFormats: [],
            processedContainer: .heifWhereAvailable, preference: .bayerRAWWhereAvailable, frontLenses: .everyChoice),
        timing: timing,
        drive: drive)
}
