import AVFoundation
import NopeCore

/// The processing switches the app applies to every session and photo, as plain values.
///
/// They follow docs/research/capability-survey.md, item 12 ("Avoiding processing"), and Apple's
/// Bayer RAW rules in `AVCapturePhotoOutput.h` (`capturePhoto(with:delegate:)`): Bayer RAW
/// requires `.speed` prioritization and a zoom factor of 1.0. Keeping them in one value means
/// a test asserts every switch, and the hardware adapter only applies them.
struct ProcessingSwitches: Equatable, Sendable {
    /// `.speed` for the output's maximum and for every photo. Required for Bayer RAW, and the
    /// least processing for the fallback.
    let qualityPrioritization: AVCapturePhotoOutput.QualityPrioritization
    /// Apple ProRAW: demosaiced and possibly multi-frame, so always off.
    let appleProRAW: Bool
    /// Zero shutter lag: takes the photo from a buffer of earlier frames. Off, so the photo is
    /// the frame exposed after the shutter, and because it is meant for `.balanced` and
    /// `.quality` (`AVCapturePhotoOutput.isZeroShutterLagEnabled`). It is on by default for
    /// apps built for iOS 17 or later.
    let zeroShutterLag: Bool
    /// Responsive capture (overlapping captures). Off; it requires zero shutter lag.
    let responsiveCapture: Bool
    /// Deferred photo delivery (processing later). Off.
    let deferredDelivery: Bool
    /// Constant color (flash-based color correction). Off; RAW requires it off.
    let constantColor: Bool
    /// Content-aware distortion correction, a processing step. Off.
    let contentAwareDistortionCorrection: Bool
    /// The device's geometric distortion correction. Off where it can be turned off.
    let geometricDistortionCorrection: Bool
    /// The device zoom factor. 1.0: Bayer RAW requires it, and the app never zooms digitally.
    let videoZoomFactor: Double
    /// The flash. Off for starting the camera and for brackets (which don't support it,
    /// `AVCapturePhotoBracketSettings`); a single photo takes the request's mode
    /// (``CapturePolicy/photoSettings(_:flashMode:)``). The flash only adds light: no
    /// processing switch changes with it.
    let flashMode: AVCaptureDevice.FlashMode

    /// Creates a set of switches. The app uses only ``leastProcessing``.
    ///
    /// - Parameters:
    ///   - qualityPrioritization: The output's maximum and every photo's prioritization.
    ///   - appleProRAW: Whether Apple ProRAW is enabled.
    ///   - zeroShutterLag: Whether zero shutter lag is enabled.
    ///   - responsiveCapture: Whether responsive capture is enabled.
    ///   - deferredDelivery: Whether deferred photo delivery is enabled.
    ///   - constantColor: Whether constant color is enabled.
    ///   - contentAwareDistortionCorrection: Whether content-aware distortion correction is on.
    ///   - geometricDistortionCorrection: Whether geometric distortion correction is on.
    ///   - videoZoomFactor: The device zoom factor.
    ///   - flashMode: The flash mode.
    init(
        qualityPrioritization: AVCapturePhotoOutput.QualityPrioritization, appleProRAW: Bool, zeroShutterLag: Bool,
        responsiveCapture: Bool, deferredDelivery: Bool, constantColor: Bool, contentAwareDistortionCorrection: Bool,
        geometricDistortionCorrection: Bool, videoZoomFactor: Double, flashMode: AVCaptureDevice.FlashMode
    ) {
        self.qualityPrioritization = qualityPrioritization
        self.appleProRAW = appleProRAW
        self.zeroShutterLag = zeroShutterLag
        self.responsiveCapture = responsiveCapture
        self.deferredDelivery = deferredDelivery
        self.constantColor = constantColor
        self.contentAwareDistortionCorrection = contentAwareDistortionCorrection
        self.geometricDistortionCorrection = geometricDistortionCorrection
        self.videoZoomFactor = videoZoomFactor
        self.flashMode = flashMode
    }

    /// The same switches with another flash mode.
    ///
    /// - Parameter mode: The flash mode.
    /// - Returns: A copy with `flashMode` replaced.
    func withFlashMode(_ mode: AVCaptureDevice.FlashMode) -> ProcessingSwitches {
        ProcessingSwitches(
            qualityPrioritization: qualityPrioritization, appleProRAW: appleProRAW, zeroShutterLag: zeroShutterLag,
            responsiveCapture: responsiveCapture, deferredDelivery: deferredDelivery, constantColor: constantColor,
            contentAwareDistortionCorrection: contentAwareDistortionCorrection,
            geometricDistortionCorrection: geometricDistortionCorrection, videoZoomFactor: videoZoomFactor,
            flashMode: mode)
    }

    /// The switches the app uses.
    static let leastProcessing = ProcessingSwitches(
        qualityPrioritization: .speed,
        appleProRAW: false,
        zeroShutterLag: false,
        responsiveCapture: false,
        deferredDelivery: false,
        constantColor: false,
        contentAwareDistortionCorrection: false,
        geometricDistortionCorrection: false,
        videoZoomFactor: 1.0,
        flashMode: .off
    )
}

/// What ``CaptureHardware/configure(_:)`` sets up: one camera, its photo size and the photo
/// settings to prepare.
struct SessionConfiguration: Equatable, Sendable {
    /// The camera's `uniqueID`.
    let deviceID: String
    /// The photo output's `maxPhotoDimensions`, which must be one of the active format's
    /// `supportedMaxPhotoDimensions`; `nil` when the lens reported none.
    let maxPhotoDimensions: PhotoDimensions?
    /// The photo settings to prepare with `setPreparedPhotoSettingsArray(_:completionHandler:)`.
    let photoSettings: PhotoSettingsPlan
    /// The processing switches.
    let switches: ProcessingSwitches

    /// Creates a session configuration.
    ///
    /// - Parameters:
    ///   - deviceID: The camera's `uniqueID`.
    ///   - maxPhotoDimensions: The photo output's maximum photo size, or `nil`.
    ///   - photoSettings: The photo settings to prepare.
    ///   - switches: The processing switches.
    init(
        deviceID: String, maxPhotoDimensions: PhotoDimensions?, photoSettings: PhotoSettingsPlan,
        switches: ProcessingSwitches
    ) {
        self.deviceID = deviceID
        self.maxPhotoDimensions = maxPhotoDimensions
        self.photoSettings = photoSettings
        self.switches = switches
    }
}

/// What one photo asks for: Bayer RAW only, or one processed fallback format, from one camera.
struct PhotoSettingsPlan: Equatable, Sendable {
    /// The Bayer RAW pixel format code, or `nil` for the processed fallback.
    let rawPixelFormat: UInt32?
    /// The processed format, or `nil` for a RAW-only capture.
    let processedFormat: ProcessedFallback?
    /// The processing switches.
    let switches: ProcessingSwitches
    /// The `uniqueID` of the camera the plan was made for, or `nil` for a plan not yet tied to
    /// a camera (``CapturePolicy/photoSettings(for:)``). The hardware takes a photo only with
    /// that camera attached (``CapturePolicy/camera(_:matches:)``).
    let deviceID: String?
    /// Whether the photo asks the system not to play its shutter sound (`CaptureRequest.silent`,
    /// issue #128). Not a processing switch: it changes nothing in the file.
    /// ``PhotoSettingsFactory`` sets `isShutterSoundSuppressionEnabled` from it only where the
    /// photo output reports `isShutterSoundSuppressionSupported`.
    let silent: Bool

    /// Creates a photo plan.
    ///
    /// - Parameters:
    ///   - rawPixelFormat: The Bayer RAW pixel format code, or `nil`.
    ///   - processedFormat: The processed format, or `nil`.
    ///   - switches: The processing switches.
    ///   - deviceID: The camera's `uniqueID`, or `nil` for a plan not yet tied to a camera.
    ///   - silent: Whether the photo asks for silence. Defaults to `true`, as
    ///     `CaptureRequest.silent` does.
    init(
        rawPixelFormat: UInt32?, processedFormat: ProcessedFallback?, switches: ProcessingSwitches,
        deviceID: String? = nil, silent: Bool = true
    ) {
        self.rawPixelFormat = rawPixelFormat
        self.processedFormat = processedFormat
        self.switches = switches
        self.deviceID = deviceID
        self.silent = silent
    }

    /// The same plan, made for one camera.
    ///
    /// - Parameter deviceID: The camera's `uniqueID`.
    /// - Returns: The plan with ``deviceID`` set.
    func forCamera(_ deviceID: String) -> PhotoSettingsPlan {
        PhotoSettingsPlan(
            rawPixelFormat: rawPixelFormat, processedFormat: processedFormat, switches: switches, deviceID: deviceID,
            silent: silent)
    }

    /// The same plan, asking for silence or not.
    ///
    /// - Parameter silent: Whether the photo asks for silence (`CaptureRequest.silent`).
    /// - Returns: The plan with ``silent`` set.
    func askingForSilence(_ silent: Bool) -> PhotoSettingsPlan {
        PhotoSettingsPlan(
            rawPixelFormat: rawPixelFormat, processedFormat: processedFormat, switches: switches, deviceID: deviceID,
            silent: silent)
    }
}

/// Turns a `NopeCore` capture request into hardware settings.
enum CapturePolicy {
    /// The session configuration for a request.
    ///
    /// The photo size is the request's (the person's choice for a lens without Bayer RAW,
    /// `Lens.photoSizeChoices`, issue #57) when the lens reports it, and otherwise the lens's
    /// smallest supported size: on 48 MP sensors that is the native 12 MP binned readout, the
    /// same size as the Bayer RAW (capability survey, item 1). Larger processed sizes are made
    /// by the camera's pipeline, and 24 MP needs deferred delivery, which the app turns off
    /// (`AVCapturePhotoOutput.h`).
    ///
    /// - Parameter request: The lens and format.
    /// - Returns: The configuration, or `nil` if the request's RAW format code is invalid.
    static func sessionConfiguration(for request: CaptureRequest) -> SessionConfiguration? {
        guard let plan = photoSettings(for: request.format) else { return nil }
        return SessionConfiguration(
            deviceID: request.lens.id,
            maxPhotoDimensions: request.photoSize.flatMap { request.lens.photoDimensions.contains($0) ? $0 : nil }
                ?? request.lens.defaultPhotoSize,
            photoSettings: plan.forCamera(request.lens.id),
            switches: .leastProcessing
        )
    }

    /// A photo plan with the request's flash mode. The session is configured and prepared with
    /// the flash off, so the session configuration never depends on the flash; each photo
    /// takes the mode it was asked for. Bayer RAW supports the flash: the RAW rules in
    /// `AVCapturePhotoOutput.h` don't restrict it; the mode must be one of the output's
    /// `supportedFlashModes`, which `Lens.flashModes` lists.
    ///
    /// - Parameters:
    ///   - plan: The session's photo plan.
    ///   - flashMode: When the flash fires.
    /// - Returns: The plan with the flash mode applied.
    static func photoSettings(_ plan: PhotoSettingsPlan, flashMode: FlashMode) -> PhotoSettingsPlan {
        PhotoSettingsPlan(
            rawPixelFormat: plan.rawPixelFormat, processedFormat: plan.processedFormat,
            switches: plan.switches.withFlashMode(flashMode.captureFlashMode), deviceID: plan.deviceID,
            silent: plan.silent)
    }

    /// Whether the attached camera is the one a photo was planned for, so the hardware may take
    /// it.
    ///
    /// The capture backend is an actor, and an actor runs other calls while one waits: a lens
    /// change can reconfigure the session while a photo waits for the output to be ready, so
    /// the attached camera may no longer be the plan's (issue #96). The model doesn't change the
    /// lens while a photo is taken (`CameraModel.canChangeLens`); this is the backend's own
    /// check, made on the session queue just before the capture starts. A plan not tied to a
    /// camera never matches.
    ///
    /// - Parameters:
    ///   - deviceID: The attached camera's `uniqueID`.
    ///   - plan: The photo's plan.
    /// - Returns: Whether they match.
    static func camera(_ deviceID: String, matches plan: PhotoSettingsPlan) -> Bool {
        plan.deviceID == deviceID
    }

    /// The camera to take a photo with: the attached camera, when the session runs and it is the
    /// one the plan was made for (``camera(_:matches:)``); otherwise `nil`, and the capture fails
    /// with `CaptureError.notRunning`. The one check before every capture in
    /// `SystemCaptureHardware` (a photo, a bracket and the comparison shot), made on the session
    /// queue; kept here so it is tested without camera hardware.
    ///
    /// - Parameters:
    ///   - attached: The session's camera now, or `nil` when none is attached.
    ///   - id: The camera's `uniqueID`.
    ///   - isRunning: Whether the capture session is running.
    ///   - plan: The photo's plan.
    /// - Returns: The camera, or `nil` when no photo may be taken with it.
    static func cameraToCapture<Camera>(
        _ attached: Camera?, id: (Camera) -> String, isRunning: Bool, plan: PhotoSettingsPlan
    ) -> Camera? {
        guard isRunning, let attached, camera(id(attached), matches: plan) else { return nil }
        return attached
    }

    /// The format of the file a plan produces: DNG for RAW, otherwise the processed format.
    ///
    /// - Parameter plan: The photo plan.
    /// - Returns: The file's format, which chooses its metadata allowlist.
    static func fileFormat(of plan: PhotoSettingsPlan) -> PhotoFormat {
        guard plan.rawPixelFormat == nil else { return .raw }
        return plan.processedFormat == .jpeg ? .jpeg : .heif
    }

    /// The photo settings for a format: a RAW-only capture with no processed image for Bayer
    /// RAW (capability survey, item 12), or one processed image for the fallback.
    ///
    /// - Parameter format: The format the model chose.
    /// - Returns: The plan, or `nil` if a Bayer pixel format isn't a valid four-character code.
    static func photoSettings(for format: CaptureFormat) -> PhotoSettingsPlan? {
        switch format {
        case .bayerRAW(let pixelFormat):
            guard let code = FourCharacterCode.code(pixelFormat) else { return nil }
            return PhotoSettingsPlan(rawPixelFormat: code, processedFormat: nil, switches: .leastProcessing)
        case .processedFallback(let fallback):
            return PhotoSettingsPlan(rawPixelFormat: nil, processedFormat: fallback, switches: .leastProcessing)
        }
    }
}
