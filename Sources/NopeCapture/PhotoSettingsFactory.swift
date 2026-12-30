import AVFoundation
import NopeCore

/// Builds `AVCapturePhotoSettings` from a ``PhotoSettingsPlan``.
///
/// Creating settings needs no camera, so this is tested; the hardware adapter only passes the
/// result to `capturePhoto(with:delegate:)` or `setPreparedPhotoSettingsArray`.
enum PhotoSettingsFactory {
    /// Creates settings for one photo. Settings can't be reused, so call it for every capture.
    ///
    /// - A RAW plan gives a RAW-only capture, written as DNG (`rawFileType: .dng`), with no
    ///   processed image and no embedded thumbnail.
    /// - A fallback plan gives one HEVC (HEIF) or JPEG image in its file container, compressed at
    ///   the plan's quality where it has one (``format(for:quality:)``).
    ///
    /// Every photo uses the plan's prioritization (`.speed` for Bayer RAW; the app's for the
    /// processed path, decision 211), the plan's flash mode (off unless the person chose the
    /// flash, issue #38), and the plan's content-aware distortion correction and constant color
    /// (always off for Bayer RAW). No location is supplied, so no GPS
    /// metadata is written by the app. The shutter sound is suppressed as
    /// ``suppressesShutterSound(_:supported:)`` decides.
    ///
    /// - Parameters:
    ///   - plan: What to capture.
    ///   - maxPhotoDimensions: The photo output's `maxPhotoDimensions`, or `nil` to keep the
    ///     default.
    ///   - shutterSoundSuppressionSupported: The photo output's
    ///     `isShutterSoundSuppressionSupported`. Defaults to `false`, which never suppresses.
    ///   - redEyeReductionSupported: The photo output's `isAutoRedEyeReductionSupported`.
    ///     Defaults to `false`, which never asks for red-eye reduction.
    /// - Returns: New settings.
    static func makeSettings(
        for plan: PhotoSettingsPlan, maxPhotoDimensions: PhotoDimensions?, shutterSoundSuppressionSupported: Bool = false,
        redEyeReductionSupported: Bool = false
    ) -> AVCapturePhotoSettings {
        let settings: AVCapturePhotoSettings
        if let raw = plan.rawPixelFormat {
            settings = AVCapturePhotoSettings(
                rawPixelFormatType: raw, rawFileType: .dng, processedFormat: nil, processedFileType: nil)
        } else {
            let processed = plan.processedFormat ?? .heif
            settings = AVCapturePhotoSettings(
                rawPixelFormatType: 0, rawFileType: nil,
                processedFormat: format(for: processed, quality: plan.switches.processedCompressionQuality),
                processedFileType: fileType(for: processed))
        }
        settings.photoQualityPrioritization = plan.switches.qualityPrioritization
        settings.flashMode = plan.switches.flashMode
        settings.isAutoContentAwareDistortionCorrectionEnabled = plan.switches.contentAwareDistortionCorrection
        settings.isConstantColorEnabled = plan.switches.constantColor
        // Honesty: red-eye reduction changes the eyes in the picture, so every photo says whether
        // it is wanted; the camera never decides (``reducesRedEye(_:supported:)``).
        settings.isAutoRedEyeReductionEnabled = reducesRedEye(plan, supported: redEyeReductionSupported)
        settings.isShutterSoundSuppressionEnabled = suppressesShutterSound(
            plan, supported: shutterSoundSuppressionSupported)
        if let maxPhotoDimensions {
            settings.maxPhotoDimensions = CMVideoDimensions(
                width: Int32(maxPhotoDimensions.width), height: Int32(maxPhotoDimensions.height))
        }
        return settings
    }

    /// Whether a photo's settings let the camera reduce red eyes (Red-Eye Reduction; new in 1.3):
    /// only for a processed photo whose plan allows it (``PhotoSettingsPlan/reducesRedEye``), and
    /// only where the photo output supports it. A Bayer RAW photo never asks.
    ///
    /// Apple's documentation of `AVCapturePhotoSettings.isAutoRedEyeReductionEnabled`: "A Boolean
    /// value that determines whether to use auto red-eye reduction on flash captures", and of
    /// `AVCapturePhotoOutput.isAutoRedEyeReductionSupported`: "AVFoundation applies a red-eye
    /// reduction effect only when needed." Before 1.3 the package left the value unset, so the
    /// camera chose; now every photo's settings carry the answer.
    ///
    /// - Parameters:
    ///   - plan: The photo's plan.
    ///   - supported: The photo output's `isAutoRedEyeReductionSupported`.
    /// - Returns: The value for `isAutoRedEyeReductionEnabled`.
    static func reducesRedEye(_ plan: PhotoSettingsPlan, supported: Bool) -> Bool {
        plan.reducesRedEye && plan.rawPixelFormat == nil && supported
    }

    /// Whether a photo's settings suppress the shutter sound (Shutter Sound, issue #128): only
    /// when the plan asks for silence and the photo output supports it.
    ///
    /// Never where it isn't supported: `AVCapturePhotoOutput.h` says the output "throws an
    /// NSInvalidArgumentException in `-capturePhotoWithSettings:`" if
    /// `isShutterSoundSuppressionEnabled` is set while `shutterSoundSuppressionSupported` is
    /// `NO`, which it is "in jurisdictions where shutter sound production cannot be disabled".
    /// The app ships no sound of its own and never changes the volume: when this is `false`, the
    /// system plays its own sound by its own rules.
    ///
    /// - Parameters:
    ///   - plan: The photo's plan (``PhotoSettingsPlan/silent``).
    ///   - supported: The photo output's `isShutterSoundSuppressionSupported`.
    /// - Returns: The value for `isShutterSoundSuppressionEnabled`.
    static func suppressesShutterSound(_ plan: PhotoSettingsPlan, supported: Bool) -> Bool {
        plan.silent && supported
    }

    /// Creates settings for a manual exposure bracket: the same format as `makeSettings(for:maxPhotoDimensions:)`,
    /// with one `AVCaptureManualExposureBracketedStillImageSettings` per frame. Each frame is
    /// delivered as its own photo; nothing is merged. Lens stabilization during the bracket
    /// (`AVCapturePhotoBracketSettings.isLensStabilizationEnabled`) is on only where the app's
    /// options or the photo's request ask for it and the output supports it (``stabilizesBracket(_:supported:)``); otherwise it is
    /// off, its default. The shutter sound is suppressed for every frame as for a single photo
    /// (``suppressesShutterSound(_:supported:)``).
    ///
    /// - Parameters:
    ///   - plan: What each frame captures.
    ///   - frames: Each frame's ISO and exposure duration, at least one.
    ///   - maxPhotoDimensions: The photo output's `maxPhotoDimensions`, or `nil`.
    ///   - shutterSoundSuppressionSupported: The photo output's
    ///     `isShutterSoundSuppressionSupported`. Defaults to `false`, which never suppresses.
    ///   - lensStabilizationSupported: The photo output's
    ///     `isLensStabilizationDuringBracketedCaptureSupported`.
    /// - Returns: New bracket settings.
    static func makeBracketSettings(
        for plan: PhotoSettingsPlan, frames: [BracketFrame], maxPhotoDimensions: PhotoDimensions?,
        shutterSoundSuppressionSupported: Bool = false, lensStabilizationSupported: Bool
    ) -> AVCapturePhotoBracketSettings {
        let bracketed = frames.map { frame in
            AVCaptureManualExposureBracketedStillImageSettings.manualExposureSettings(
                exposureDuration: CMTime(seconds: frame.exposureDuration, preferredTimescale: durationTimescale),
                iso: Float(frame.iso))
        }
        let settings: AVCapturePhotoBracketSettings
        if let raw = plan.rawPixelFormat {
            settings = AVCapturePhotoBracketSettings(
                rawPixelFormatType: raw, rawFileType: .dng, processedFormat: nil, processedFileType: nil,
                bracketedSettings: bracketed)
        } else {
            let processed = plan.processedFormat ?? .heif
            settings = AVCapturePhotoBracketSettings(
                rawPixelFormatType: 0, rawFileType: nil,
                processedFormat: format(for: processed, quality: plan.switches.processedCompressionQuality),
                processedFileType: fileType(for: processed), bracketedSettings: bracketed)
        }
        settings.photoQualityPrioritization = plan.switches.qualityPrioritization
        settings.isAutoContentAwareDistortionCorrectionEnabled = plan.switches.contentAwareDistortionCorrection
        settings.isConstantColorEnabled = plan.switches.constantColor
        // A bracket never fires the flash here, so it never asks for red-eye reduction.
        settings.isAutoRedEyeReductionEnabled = false
        settings.isShutterSoundSuppressionEnabled = suppressesShutterSound(
            plan, supported: shutterSoundSuppressionSupported)
        settings.isLensStabilizationEnabled = stabilizesBracket(plan, supported: lensStabilizationSupported)
        if let maxPhotoDimensions {
            settings.maxPhotoDimensions = CMVideoDimensions(
                width: Int32(maxPhotoDimensions.width), height: Int32(maxPhotoDimensions.height))
        }
        return settings
    }

    /// The one frame a single photo is taken as when it asks for lens stabilization, or `nil` when
    /// it is taken as a plain photo.
    ///
    /// The camera takes the request only with a bracket: `AVCapturePhotoBracketSettings.isLensStabilizationEnabled`
    /// "specifies whether to stabilize the lens for the duration of the bracketed capture", and
    /// `AVCapturePhoto.lensStabilizationStatus` is off for a photo "not from a bracketed capture
    /// where OIS was requested" (developer.apple.com/documentation/avfoundation). So the photo is
    /// asked for as a manual exposure bracket of one frame, at the ISO and the shutter the camera
    /// is using at that moment, which are the values a plain photo is recorded with
    /// (`PhotoCaptureDelegate`). It is still one photo of one frame, and a RAW one is checked as
    /// every bracket frame is (``CapturePolicy/isSingleUnprocessedFrame(_:plan:bracketFrameCount:)``).
    ///
    /// Not asked for:
    /// - unless the plan asks (``PhotoSettingsPlan/stabilizesLens``) and the output supports it:
    ///   setting it elsewhere raises an exception;
    /// - with a flash mode other than off: "Bracketed capture does not support flash";
    /// - where the output takes no bracket (`maxBracketedCapturePhotoCount` below 1);
    /// - when the camera's ISO or shutter isn't a number above zero.
    ///
    /// Untested on a device: that the picture is as bright as a plain photo's, and how much later
    /// the shutter opens without zero shutter lag, which brackets don't have (docs/TESTING.md,
    /// "Optical Stabilization on a device").
    ///
    /// - Parameters:
    ///   - plan: The photo's plan.
    ///   - supported: The photo output's `isLensStabilizationDuringBracketedCaptureSupported`.
    ///   - maxBracketedPhotoCount: The photo output's `maxBracketedCapturePhotoCount`.
    ///   - iso: The camera's `iso` now.
    ///   - exposureDuration: The camera's `exposureDuration` now, in seconds.
    /// - Returns: The frame for ``makeBracketSettings(for:frames:maxPhotoDimensions:shutterSoundSuppressionSupported:lensStabilizationSupported:)``,
    ///   or `nil`.
    static func stabilizedFrame(
        for plan: PhotoSettingsPlan, supported: Bool, maxBracketedPhotoCount: Int, iso: Double, exposureDuration: Double
    ) -> BracketFrame? {
        guard plan.stabilizesLens, supported, plan.switches.flashMode == .off, maxBracketedPhotoCount >= 1,
            iso.isFinite, iso > 0, exposureDuration.isFinite, exposureDuration > 0
        else { return nil }
        return BracketFrame(iso: iso, exposureDuration: exposureDuration)
    }

    /// Whether a bracket asks for lens stabilization: only when the app's options ask for it for
    /// brackets (``ProcessingSwitches/stabilizesBrackets``; decision 211, item A8) or the photo's
    /// request does (``PhotoSettingsPlan/stabilizesLens``), and the photo output supports it.
    /// `AVCapturePhotoOutput.h` (`AVCapturePhotoBracketSettings.lensStabilizationEnabled`):
    /// "Default value is NO. This property may only be set to YES if AVCapturePhotoOutput's
    /// isLensStabilizationDuringBracketedCaptureSupported is YES." A plan that doesn't ask sets
    /// the default, so the bracket is as it always was.
    ///
    /// - Parameters:
    ///   - plan: The bracket's plan.
    ///   - supported: The photo output's `isLensStabilizationDuringBracketedCaptureSupported`.
    /// - Returns: The value for `isLensStabilizationEnabled`.
    static func stabilizesBracket(_ plan: PhotoSettingsPlan, supported: Bool) -> Bool {
        (plan.switches.stabilizesBrackets || plan.stabilizesLens) && supported
    }

    /// The timescale for exposure durations: nanoseconds, finer than any shutter speed.
    static let durationTimescale: CMTimeScale = 1_000_000_000

    /// The format dictionary of a processed photo: its codec, and the app's quality when it passes
    /// one.
    ///
    /// `AVCapturePhotoOutput.h` (`photoSettingsWithFormat:` and the RAW-plus-processed
    /// initializers): "If you are specifying a compressed format, the AVVideoCompressionPropertiesKey
    /// is also supported, with a payload dictionary containing a single AVVideoQualityKey."
    /// `AVVideoSettings.h` (`AVVideoQualityKey`): "0.0-1.0, JPEG, HEIC and Apple ProRAW only. With
    /// HEIC and Apple ProRAW, 1.0 indicates lossless compression". With no quality, the dictionary
    /// is the codec alone, as the package has always passed.
    ///
    /// - Parameters:
    ///   - format: The processed format.
    ///   - quality: The `AVVideoQualityKey`, from 0.0 to 1.0, or `nil` for the camera's own.
    /// - Returns: The dictionary for `processedFormat`.
    static func format(for format: ProcessedFallback, quality: Double?) -> [String: Any] {
        var dictionary: [String: Any] = [AVVideoCodecKey: codec(for: format)]
        if let quality {
            dictionary[AVVideoCompressionPropertiesKey] = [AVVideoQualityKey: quality]
        }
        return dictionary
    }

    /// The codec for a processed format: HEVC for HEIF, JPEG for JPEG.
    ///
    /// - Parameter format: The processed format.
    static func codec(for format: ProcessedFallback) -> AVVideoCodecType {
        format == .heif ? .hevc : .jpeg
    }

    /// The file container for a processed format: HEIC for HEIF, JPEG for JPEG.
    ///
    /// - Parameter format: The processed format.
    static func fileType(for format: ProcessedFallback) -> AVFileType {
        format == .heif ? .heic : .jpg
    }
}
