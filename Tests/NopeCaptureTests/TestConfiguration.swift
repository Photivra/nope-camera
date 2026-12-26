import AVFoundation
import NopeCore

@testable import NopeCapture

/// Photivra Nope Camera's 1.1.0 file values, written out here so the tests prove that passing
/// them through the package's configuration changes no byte (decision 211, items A1 to A6, A8 to
/// A11 and A14 to A16). The app's own values are pinned against the same literals in
/// App/NopeAppUnitTests/AppConfigurationTests.swift.
enum TestConfiguration {
    /// The generic camera model's text in 1.1.0, "Generic camera".
    static let metadataText = MetadataTextOptions(genericCameraModel: "Generic camera")!

    /// The DNG preview in 1.1.0: a JPEG of at most 1024 pixels and 300,000 bytes, at the first of
    /// qualities 0.8, 0.6 and 0.4 that fits.
    static let dngPreview = DNGPreviewOptions.jpeg(longestSide: 1024, maximumByteCount: 300_000, qualities: [0.8, 0.6, 0.4])

    /// 1.1.0's preview size, as the writer and the verifier take it.
    static var previewJPEG: DNGPreviewOptions.JPEG { dngPreview.jpeg! }

    /// The viewer's limits in 1.1.0: 100 records, 20 previews of at most 3072 pixels, 128 MiB of
    /// held files, a 156-pixel thumbnail and a preview quality of 0.9.
    static let viewer = ViewerLimits(
        maximumRecords: 100, maximumPreviews: 20, previewMaximumPixelSize: 3072, maximumHeldFileBytes: 134_217_728,
        thumbnailPixelSize: 156, previewQuality: 0.9)

    /// The capture options of 1.1.0, written out: a Bayer RAW session asks for zero shutter lag
    /// and responsive capture; the processed path is at `.speed` with every other switch off;
    /// brackets are not stabilized; each lens uses its first Bayer format and HEIF where it
    /// offers HEVC, compressed at the camera's own quality; and a lens with Bayer RAW captures it.
    static let capture = CaptureOptions(
        raw: RAWSessionOptions(zeroShutterLag: true, responsiveCapture: true)!,
        processed: ProcessedCaptureOptions(
            qualityPrioritization: .speed, zeroShutterLag: false, responsiveCapture: false,
            fastCapturePrioritization: false, constantColor: false, contentAwareDistortionCorrection: false,
            compressionQuality: .systemDefault)!,
        stabilizesBrackets: false, preferredBayerFormats: [], processedContainer: .heifWhereAvailable,
        preference: .bayerRAWWhereAvailable, frontLenses: .everyChoice)
}

extension ProcessingSwitches {
    /// 1.1.0's switches of every photo and of a session for the processed fallback, written out
    /// as the package held them before decision 211: `.speed`, and everything that processes,
    /// merges or buffers frames off. ``processed(_:)`` and ``bayerRAWPhoto(_:)`` must give exactly
    /// these with ``TestConfiguration/capture`` (`CapturePolicyTests`).
    static let leastProcessing = ProcessingSwitches(
        qualityPrioritization: .speed,
        appleProRAW: false,
        zeroShutterLag: false,
        responsiveCapture: false,
        fastCapturePrioritization: false,
        deferredDelivery: false,
        constantColor: false,
        contentAwareDistortionCorrection: false,
        geometricDistortionCorrection: false,
        stabilizesBrackets: false,
        videoZoomFactor: 1.0,
        flashMode: .off,
        processedCompressionQuality: nil
    )

    /// 1.1.0's session switches for a lens with Bayer RAW, written out: ``leastProcessing`` with
    /// zero shutter lag and responsive capture asked for (decision 58). ``bayerRAWSession(_:)``
    /// must give exactly these with ``TestConfiguration/capture``.
    static let bayerRAWSession = ProcessingSwitches(
        qualityPrioritization: .speed,
        appleProRAW: false,
        zeroShutterLag: true,
        responsiveCapture: true,
        fastCapturePrioritization: false,
        deferredDelivery: false,
        constantColor: false,
        contentAwareDistortionCorrection: false,
        geometricDistortionCorrection: false,
        stabilizesBrackets: false,
        videoZoomFactor: 1.0,
        flashMode: .off,
        processedCompressionQuality: nil
    )
}

extension DriveOptions {
    /// The lists and limits of 1.1.0, written out (decision 211, item A17), for the tests that
    /// make a camera model: the same values as the package's other tests and the app pass.
    static let test = DriveOptions(
        exposureBracketFrameCounts: [3, 5, 7], exposureBracketSteps: [1.0 / 3.0, 2.0 / 3.0, 1, 2],
        focusBracketFrameCounts: [3, 5, 7, 10, 12, 15, 20, 30, 40, 50],
        astroFrameCounts: [5, 10, 20, 30, 50, 100, 200, 300],
        listedIntervals: [1, 2, 3, 5, 10, 15, 20, 30, 60, 120, 300, 600, 900, 1800, 3600],
        listedPhotoCounts: [2, 3, 5, 10, 20, 30, 50, 100, 200, 500, 999], maximumBurstFrames: 50,
        torchLevels: [0.1, 0.25, 0.5, 0.75, 1], maximumPresetNameLength: 40)!
}

extension TimingOptions {
    /// The timings of 1.1.0, written out (decision 211, item A18), for the tests that make a
    /// camera model: the same values as the package's other tests and the app pass.
    static let test = TimingOptions(
        idlePause: .seconds(180), previewIdleDelay: .seconds(10), constrainedPreviewIdleDelay: .seconds(3),
        lowStoragePhotoCount: 25, lowBatteryLevel: 0.03, seriesStopBatteryLevel: 0.1, dimmedBrightness: 0.1,
        liveActivityStaleMarginSeconds: 30, liveActivitySavingStaleSeconds: 60,
        liveActivityUnattendedStaleSeconds: 600, liveActivityMinimumUpdateInterval: 30,
        liveActivityEndedDuration: 120)
}
