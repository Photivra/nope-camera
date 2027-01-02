import AVFoundation
import NopeCore

/// The processing switches the backend applies to every session and photo, as plain values.
///
/// They are made from the app's `CaptureOptions` (decision 211) by ``processed(_:)``,
/// ``bayerRAWPhoto(_:)`` and ``bayerRAWSession(_:)``. What the options can't change follows
/// Apple's Bayer RAW rules in `AVCapturePhotoOutput.h` (`capturePhoto(with:delegate:)`): Bayer RAW
/// requires `.speed` prioritization and a zoom factor of 1.0; Apple ProRAW and deferred delivery
/// stay off (docs/research/capability-survey.md, item 12, "Avoiding processing"). Keeping them in
/// one value means a test asserts every switch, and the hardware adapter only applies them.
struct ProcessingSwitches: Equatable, Sendable {
    /// The output's maximum and every photo's prioritization: `.speed` for Bayer RAW, which
    /// requires it, and the app's `ProcessedCaptureOptions/qualityPrioritization` for the
    /// processed path.
    let qualityPrioritization: AVCapturePhotoOutput.QualityPrioritization
    /// Apple ProRAW: demosaiced and possibly multi-frame, so always off.
    let appleProRAW: Bool
    /// Zero shutter lag: the photo output keeps its most recent frames, so the photo can be the
    /// frame from the moment of the press. Still one exposure: the frames not used are never
    /// delivered. The app's choice for each path (`RAWSessionOptions/zeroShutterLag`,
    /// `ProcessedCaptureOptions/zeroShutterLag`); `CaptureOptions/leastProcessing` asks for it
    /// on a Bayer RAW session only (decision 58, docs/design/release-1.1.md, 37.4). It is applied
    /// only where the output reports it supported
    /// (``CapturePolicy/zeroShutterLag(requested:supported:refused:)``).
    /// `AVCapturePhotoOutput.isZeroShutterLagEnabled`: "Zero shutter lag isn't available when
    /// using manual exposure or bracketed capture", and it is on by default for apps built for
    /// iOS 17 or later, so the app always sets it explicitly.
    let zeroShutterLag: Bool
    /// Responsive capture: buffering between capture and processing, so the next capture can
    /// start while the previous photo is processed (`AVCapturePhotoOutput.h`,
    /// `responsiveCaptureEnabled`). Nothing about the photo changes; "Processed photos continue to
    /// be delivered in the order they were captured". "Responsive capture is only supported when
    /// zero shutter lag is enabled", so it follows ``zeroShutterLag``.
    let responsiveCapture: Bool
    /// Fast capture prioritization. With it the output may "automatically reduce capture quality
    /// from the selected AVCapturePhotoQualityPrioritization" during rapid captures
    /// (`AVCapturePhotoOutput.h`, `fastCapturePrioritizationEnabled`). Always off on a Bayer RAW
    /// session, whose photos the single-frame check refuses with it; the app's
    /// `ProcessedCaptureOptions/fastCapturePrioritization` on the processed path
    /// (`CaptureOptions/leastProcessing`: off, plan 3.56; design 37.4, rule 4).
    let fastCapturePrioritization: Bool
    /// Deferred photo delivery (processing later). Off.
    let deferredDelivery: Bool
    /// Constant color (flash-based color correction). Off for Bayer RAW, which requires it off;
    /// the app's `ProcessedCaptureOptions/constantColor` on the processed path.
    let constantColor: Bool
    /// Content-aware distortion correction, a processing step. Off for Bayer RAW, whose photos
    /// the single-frame check refuses with it; the app's
    /// `ProcessedCaptureOptions/contentAwareDistortionCorrection` on the processed path.
    let contentAwareDistortionCorrection: Bool
    /// The device's geometric distortion correction (`AVCaptureDevice.h`,
    /// `geometricDistortionCorrectionEnabled`), set only where the camera reports it supported.
    /// Off for Bayer RAW and for the processed path, unless the request asks for it on a
    /// processed photo of a lens with the switch (`CaptureRequest.correctsDistortion`,
    /// ``CapturePolicy/correctsDistortion(for:)``; decision 211, item A7). Apple's header says
    /// "RAW photo captures never have GDC applied, regardless of the value of
    /// AVCaptureDevice.geometricDistortionCorrectionEnabled"; the package keeps it off on a Bayer
    /// RAW session all the same, so the viewfinder shows the picture the DNG holds.
    let geometricDistortionCorrection: Bool
    /// Whether a manual exposure bracket asks for lens stabilization, where the photo output
    /// supports it (`CaptureOptions/stabilizesBrackets`; ``PhotoSettingsFactory``).
    let stabilizesBrackets: Bool
    /// The device zoom factor. 1.0: Bayer RAW requires it, and the app never zooms digitally.
    let videoZoomFactor: Double
    /// The flash. Off for starting the camera and for brackets (which don't support it,
    /// `AVCapturePhotoBracketSettings`); a single photo takes the request's mode
    /// (``CapturePolicy/photoSettings(_:flashMode:)``). The flash only adds light: no
    /// processing switch changes with it.
    let flashMode: AVCaptureDevice.FlashMode
    /// The processed photo's `AVVideoQualityKey`, from 0.0 to 1.0, or `nil` to pass none, so the
    /// camera uses its own compression: the app's `ProcessedCaptureOptions/compressionQuality` on
    /// the processed path, and `nil` for Bayer RAW, which has no processed format
    /// (``PhotoSettingsFactory/format(for:quality:)``). It changes how the file is compressed, not
    /// what the camera does to the picture.
    let processedCompressionQuality: Double?

    /// Creates a set of switches.
    ///
    /// - Parameters:
    ///   - qualityPrioritization: The output's maximum and every photo's prioritization.
    ///   - appleProRAW: Whether Apple ProRAW is enabled.
    ///   - zeroShutterLag: Whether zero shutter lag is enabled.
    ///   - responsiveCapture: Whether responsive capture is enabled.
    ///   - fastCapturePrioritization: Whether fast capture prioritization is enabled. Defaults to
    ///     `false`, the only value the app uses.
    ///   - deferredDelivery: Whether deferred photo delivery is enabled.
    ///   - constantColor: Whether constant color is enabled.
    ///   - contentAwareDistortionCorrection: Whether content-aware distortion correction is on.
    ///   - geometricDistortionCorrection: Whether geometric distortion correction is on.
    ///   - stabilizesBrackets: Whether a bracket asks for lens stabilization where supported.
    ///   - videoZoomFactor: The device zoom factor.
    ///   - flashMode: The flash mode.
    ///   - processedCompressionQuality: The processed photo's `AVVideoQualityKey`, or `nil` for
    ///     none.
    init(
        qualityPrioritization: AVCapturePhotoOutput.QualityPrioritization, appleProRAW: Bool, zeroShutterLag: Bool,
        responsiveCapture: Bool, fastCapturePrioritization: Bool = false, deferredDelivery: Bool, constantColor: Bool,
        contentAwareDistortionCorrection: Bool, geometricDistortionCorrection: Bool, stabilizesBrackets: Bool,
        videoZoomFactor: Double, flashMode: AVCaptureDevice.FlashMode, processedCompressionQuality: Double?
    ) {
        self.qualityPrioritization = qualityPrioritization
        self.appleProRAW = appleProRAW
        self.zeroShutterLag = zeroShutterLag
        self.responsiveCapture = responsiveCapture
        self.fastCapturePrioritization = fastCapturePrioritization
        self.deferredDelivery = deferredDelivery
        self.constantColor = constantColor
        self.contentAwareDistortionCorrection = contentAwareDistortionCorrection
        self.geometricDistortionCorrection = geometricDistortionCorrection
        self.stabilizesBrackets = stabilizesBrackets
        self.videoZoomFactor = videoZoomFactor
        self.flashMode = flashMode
        self.processedCompressionQuality = processedCompressionQuality
    }

    /// The same switches with another flash mode.
    ///
    /// - Parameter mode: The flash mode.
    /// - Returns: A copy with `flashMode` replaced.
    func withFlashMode(_ mode: AVCaptureDevice.FlashMode) -> ProcessingSwitches {
        ProcessingSwitches(
            qualityPrioritization: qualityPrioritization, appleProRAW: appleProRAW, zeroShutterLag: zeroShutterLag,
            responsiveCapture: responsiveCapture, fastCapturePrioritization: fastCapturePrioritization,
            deferredDelivery: deferredDelivery, constantColor: constantColor,
            contentAwareDistortionCorrection: contentAwareDistortionCorrection,
            geometricDistortionCorrection: geometricDistortionCorrection, stabilizesBrackets: stabilizesBrackets,
            videoZoomFactor: videoZoomFactor, flashMode: mode, processedCompressionQuality: processedCompressionQuality)
    }

    /// The same switches with the geometric distortion correction as given.
    ///
    /// - Parameter isOn: Whether the device's geometric distortion correction is on.
    /// - Returns: A copy with ``geometricDistortionCorrection`` replaced.
    func correctingDistortion(_ isOn: Bool) -> ProcessingSwitches {
        ProcessingSwitches(
            qualityPrioritization: qualityPrioritization, appleProRAW: appleProRAW, zeroShutterLag: zeroShutterLag,
            responsiveCapture: responsiveCapture, fastCapturePrioritization: fastCapturePrioritization,
            deferredDelivery: deferredDelivery, constantColor: constantColor,
            contentAwareDistortionCorrection: contentAwareDistortionCorrection,
            geometricDistortionCorrection: isOn, stabilizesBrackets: stabilizesBrackets,
            videoZoomFactor: videoZoomFactor, flashMode: flashMode,
            processedCompressionQuality: processedCompressionQuality)
    }

    /// The switches of the processed path, for its session and every photo: the app's
    /// `CaptureOptions/processed` (decision 211, items A1 to A6), with Apple ProRAW and deferred
    /// delivery off and zoom 1.0, which the options can't change, and the app's compression of the
    /// processed photo.
    ///
    /// With `CaptureOptions/leastProcessing` nothing that processes, merges or buffers frames is
    /// asked for: `.speed`, and every other switch off.
    ///
    /// - Parameter options: The app's capture options.
    /// - Returns: The switches.
    static func processed(_ options: CaptureOptions) -> ProcessingSwitches {
        let processed = options.processed
        return ProcessingSwitches(
            qualityPrioritization: processed.qualityPrioritization.photoQualityPrioritization,
            appleProRAW: false,
            zeroShutterLag: processed.zeroShutterLag,
            responsiveCapture: processed.responsiveCapture,
            fastCapturePrioritization: processed.fastCapturePrioritization,
            deferredDelivery: false,
            constantColor: processed.constantColor,
            contentAwareDistortionCorrection: processed.contentAwareDistortionCorrection,
            geometricDistortionCorrection: false,
            stabilizesBrackets: options.stabilizesBrackets,
            videoZoomFactor: 1.0,
            flashMode: .off,
            processedCompressionQuality: processed.compressionQuality.lossyCompressionQuality)
    }

    /// The switches of every Bayer RAW photo: `.speed` and zoom 1.0, as Apple's Bayer RAW rules
    /// require, and nothing that processes, merges or buffers frames, whatever the app's
    /// processed path asks for (decision 211, section 2.2, B1). Only bracket stabilization is the
    /// app's (`CaptureOptions/stabilizesBrackets`).
    ///
    /// - Parameter options: The app's capture options.
    /// - Returns: The switches.
    static func bayerRAWPhoto(_ options: CaptureOptions) -> ProcessingSwitches {
        bayerRAW(options, zeroShutterLag: false, responsiveCapture: false)
    }

    /// The session switches for a lens with Bayer RAW: ``bayerRAWPhoto(_:)`` with the app's zero
    /// shutter lag and responsive capture (`CaptureOptions/raw`; decision 211, items A2 and A3).
    /// `CaptureOptions/leastProcessing` asks for both (decision 58, decided by the owner on
    /// 2026-11-29; plan 3.56, part 1). They change when the next photo can start, never what a
    /// photo is: every photo still asks for one Bayer RAW frame at `.speed`, fast capture
    /// prioritization stays off, and each delivered photo is checked to be one unmerged,
    /// unprocessed Bayer frame before it is accepted
    /// (``CapturePolicy/isSingleUnprocessedFrame(_:plan:bracketFrameCount:)``).
    ///
    /// - Parameter options: The app's capture options.
    /// - Returns: The switches.
    static func bayerRAWSession(_ options: CaptureOptions) -> ProcessingSwitches {
        bayerRAW(options, zeroShutterLag: options.raw.zeroShutterLag, responsiveCapture: options.raw.responsiveCapture)
    }

    /// The Bayer RAW switches with zero shutter lag and responsive capture as given.
    ///
    /// - Parameters:
    ///   - options: The app's capture options, for bracket stabilization.
    ///   - zeroShutterLag: Whether zero shutter lag is asked for.
    ///   - responsiveCapture: Whether responsive capture is asked for.
    /// - Returns: The switches.
    private static func bayerRAW(_ options: CaptureOptions, zeroShutterLag: Bool, responsiveCapture: Bool)
        -> ProcessingSwitches
    {
        ProcessingSwitches(
            qualityPrioritization: .speed,
            appleProRAW: false,
            zeroShutterLag: zeroShutterLag,
            responsiveCapture: responsiveCapture,
            fastCapturePrioritization: false,
            deferredDelivery: false,
            constantColor: false,
            contentAwareDistortionCorrection: false,
            geometricDistortionCorrection: false,
            stabilizesBrackets: options.stabilizesBrackets,
            videoZoomFactor: 1.0,
            flashMode: .off,
            processedCompressionQuality: nil)
    }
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
    /// The format the app added that the session takes, and its size, or `nil` for one of the
    /// package's own formats. With it, the camera is first set up as for a processed photo
    /// (``photoSettings``, ``switches``), and the app's capture step then prepares the photo
    /// output (``AddedPhotoCapturing``).
    let added: AddedFormatSession?

    /// Creates a session configuration.
    ///
    /// - Parameters:
    ///   - deviceID: The camera's `uniqueID`.
    ///   - maxPhotoDimensions: The photo output's maximum photo size, or `nil`.
    ///   - photoSettings: The photo settings to prepare.
    ///   - switches: The processing switches.
    ///   - added: The format the app added that the session takes. Defaults to `nil`, one of
    ///     the package's own formats.
    init(
        deviceID: String, maxPhotoDimensions: PhotoDimensions?, photoSettings: PhotoSettingsPlan,
        switches: ProcessingSwitches, added: AddedFormatSession? = nil
    ) {
        self.deviceID = deviceID
        self.maxPhotoDimensions = maxPhotoDimensions
        self.photoSettings = photoSettings
        self.switches = switches
        self.added = added
    }
}

/// The format an app added that a session takes (`AddedPhotoFormat`), with the size the app
/// chose.
struct AddedFormatSession: Equatable, Sendable {
    /// The format.
    let format: AddedPhotoFormat
    /// The photo size, one of the format's sizes, or `nil` to leave the size to the app's capture
    /// step.
    let size: PhotoDimensions?

    /// Creates the value.
    ///
    /// - Parameters:
    ///   - format: The format.
    ///   - size: The photo size, or `nil`.
    init(format: AddedPhotoFormat, size: PhotoDimensions?) {
        self.format = format
        self.size = size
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
    /// a camera (``CapturePolicy/photoSettings(for:options:)``). The hardware takes a photo only with
    /// that camera attached (``CapturePolicy/camera(_:matches:)``).
    let deviceID: String?
    /// Whether the photo asks the system not to play its shutter sound (`CaptureRequest.silent`,
    /// issue #128). Not a processing switch: it changes nothing in the file.
    /// ``PhotoSettingsFactory`` sets `isShutterSoundSuppressionEnabled` from it only where the
    /// photo output reports `isShutterSoundSuppressionSupported`.
    let silent: Bool
    /// Whether the photo asks the camera to hold its lens steady (`CaptureRequest.stabilizesLens`).
    /// Not a processing switch: the lens moves, and nothing in the file is changed.
    /// ``PhotoSettingsFactory`` asks only where the photo output reports
    /// `isLensStabilizationDuringBracketedCaptureSupported`
    /// (``PhotoSettingsFactory/stabilizedFrame(for:supported:maxBracketedPhotoCount:iso:exposureDuration:)``,
    /// ``PhotoSettingsFactory/stabilizesBracket(_:supported:)``).
    let stabilizesLens: Bool
    /// Whether a processed photo taken with the flash lets the camera reduce red eyes
    /// (`CaptureRequest.reducesRedEye`). A processing switch of one photo, not of the session:
    /// the camera changes the eyes in the picture where it finds red ones. ``PhotoSettingsFactory``
    /// sets `AVCapturePhotoSettings.isAutoRedEyeReductionEnabled` from it on every photo
    /// (``PhotoSettingsFactory/reducesRedEye(_:supported:)``), so the camera never decides.
    let reducesRedEye: Bool

    /// Creates a photo plan.
    ///
    /// - Parameters:
    ///   - rawPixelFormat: The Bayer RAW pixel format code, or `nil`.
    ///   - processedFormat: The processed format, or `nil`.
    ///   - switches: The processing switches.
    ///   - deviceID: The camera's `uniqueID`, or `nil` for a plan not yet tied to a camera.
    ///   - silent: Whether the photo asks for silence. Defaults to `true`, as
    ///     `CaptureRequest.silent` does.
    ///   - stabilizesLens: Whether the photo asks for lens stabilization. Defaults to `false`, as
    ///     `CaptureRequest.stabilizesLens` does.
    ///   - reducesRedEye: Whether a processed flash photo lets the camera reduce red eyes.
    ///     Defaults to `false`, as `CaptureRequest.reducesRedEye` does.
    init(
        rawPixelFormat: UInt32?, processedFormat: ProcessedFallback?, switches: ProcessingSwitches,
        deviceID: String? = nil, silent: Bool = true, stabilizesLens: Bool = false, reducesRedEye: Bool = false
    ) {
        self.rawPixelFormat = rawPixelFormat
        self.processedFormat = processedFormat
        self.switches = switches
        self.deviceID = deviceID
        self.silent = silent
        self.stabilizesLens = stabilizesLens
        self.reducesRedEye = reducesRedEye
    }

    /// The same plan, made for one camera.
    ///
    /// - Parameter deviceID: The camera's `uniqueID`.
    /// - Returns: The plan with ``deviceID`` set.
    func forCamera(_ deviceID: String) -> PhotoSettingsPlan {
        PhotoSettingsPlan(
            rawPixelFormat: rawPixelFormat, processedFormat: processedFormat, switches: switches, deviceID: deviceID,
            silent: silent, stabilizesLens: stabilizesLens, reducesRedEye: reducesRedEye)
    }

    /// The same plan, asking for silence or not.
    ///
    /// - Parameter silent: Whether the photo asks for silence (`CaptureRequest.silent`).
    /// - Returns: The plan with ``silent`` set.
    func askingForSilence(_ silent: Bool) -> PhotoSettingsPlan {
        PhotoSettingsPlan(
            rawPixelFormat: rawPixelFormat, processedFormat: processedFormat, switches: switches, deviceID: deviceID,
            silent: silent, stabilizesLens: stabilizesLens, reducesRedEye: reducesRedEye)
    }

    /// The same plan, asking for lens stabilization or not.
    ///
    /// - Parameter stabilizesLens: Whether the photo asks the camera to hold its lens steady
    ///   (`CaptureRequest.stabilizesLens`).
    /// - Returns: The plan with ``stabilizesLens`` set.
    func askingForLensStabilization(_ stabilizesLens: Bool) -> PhotoSettingsPlan {
        PhotoSettingsPlan(
            rawPixelFormat: rawPixelFormat, processedFormat: processedFormat, switches: switches, deviceID: deviceID,
            silent: silent, stabilizesLens: stabilizesLens, reducesRedEye: reducesRedEye)
    }

    /// The same plan, letting the camera reduce red eyes or not.
    ///
    /// - Parameter reducesRedEye: Whether a processed flash photo lets the camera reduce red eyes
    ///   (`CaptureRequest.reducesRedEye`).
    /// - Returns: The plan with ``reducesRedEye`` set.
    func allowingRedEyeReduction(_ reducesRedEye: Bool) -> PhotoSettingsPlan {
        PhotoSettingsPlan(
            rawPixelFormat: rawPixelFormat, processedFormat: processedFormat, switches: switches, deviceID: deviceID,
            silent: silent, stabilizesLens: stabilizesLens, reducesRedEye: reducesRedEye)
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
    /// The switches come from the app's capture options: ``ProcessingSwitches/processed(_:)`` for
    /// the processed path and ``ProcessingSwitches/bayerRAWSession(_:)`` for Bayer RAW, with the
    /// geometric distortion correction of ``correctsDistortion(for:)`` in both the session's and
    /// the photo plan's switches.
    ///
    /// - Parameters:
    ///   - request: The lens and format.
    ///   - options: The app's capture options.
    ///
    /// For a format the app added (`CaptureFormat.added`), the camera is set up as for a processed
    /// photo at the lens's default size, with the distortion correction off, and the configuration
    /// names the format and the size the app chose (``SessionConfiguration/added``): the app's
    /// capture step prepares the photo output for it afterwards, the size included.
    ///
    /// - Returns: The configuration, or `nil` if the request's RAW format code is invalid.
    static func sessionConfiguration(for request: CaptureRequest, options: CaptureOptions) -> SessionConfiguration? {
        guard let plan = photoSettings(for: request.format, options: options) else { return nil }
        let correctsDistortion = correctsDistortion(for: request)
        let session: ProcessingSwitches = plan.rawPixelFormat == nil ? .processed(options) : .bayerRAWSession(options)
        let added = request.format.addedFormat.map { AddedFormatSession(format: $0, size: request.photoSize) }
        return SessionConfiguration(
            deviceID: request.lens.id,
            // An added format's size is its own, not one of the lens's: the app's step sets it.
            maxPhotoDimensions: added == nil
                ? request.photoSize.flatMap { request.lens.photoDimensions.contains($0) ? $0 : nil }
                    ?? request.lens.defaultPhotoSize
                : request.lens.defaultPhotoSize,
            photoSettings: PhotoSettingsPlan(
                rawPixelFormat: plan.rawPixelFormat, processedFormat: plan.processedFormat,
                switches: plan.switches.correctingDistortion(correctsDistortion), deviceID: request.lens.id,
                silent: plan.silent),
            switches: session.correctingDistortion(correctsDistortion),
            added: added
        )
    }

    /// Whether the camera's geometric distortion correction is on for a request (decision 211,
    /// item A7): only for a processed photo, on a lens whose camera lets apps turn it off
    /// (`Lens.distortionCorrection`), when the request asks for it
    /// (`CaptureRequest.correctsDistortion`). Never for a format the app added, whose own capture
    /// step configures the camera. Never for Bayer RAW: Apple's header says "RAW photo
    /// captures never have GDC applied" (`AVCaptureDevice.h`), and keeping it off on a Bayer RAW
    /// session leaves the DNG and the viewfinder as they were. On a lens without the switch the
    /// value would not be applied (``SystemCaptureHardware`` sets it only where
    /// `isGeometricDistortionCorrectionSupported`), so it stays off and a change of the setting
    /// doesn't reconfigure that camera.
    ///
    /// - Parameter request: The request.
    /// - Returns: The value of ``ProcessingSwitches/geometricDistortionCorrection``.
    static func correctsDistortion(for request: CaptureRequest) -> Bool {
        request.format.isProcessedFallback && request.correctsDistortion && request.lens.distortionCorrection.isSwitchable
    }

    /// Whether the photo output's zero shutter lag is turned on (design 37.4, rule 1): only when
    /// the session asks for it (``ProcessingSwitches/zeroShutterLag``), the output reports it
    /// supported for the session as configured (`isZeroShutterLagSupported`; setting it otherwise
    /// "throws an NSInvalidArgumentException"), and no photo of this camera has been refused
    /// since the app started (rule 3, ``ZeroShutterLagRefusals``).
    ///
    /// - Parameters:
    ///   - requested: The session's ``ProcessingSwitches/zeroShutterLag``.
    ///   - supported: The output's `isZeroShutterLagSupported`.
    ///   - refused: Whether this camera has had a photo refused (``ZeroShutterLagRefusals``).
    /// - Returns: The value for `isZeroShutterLagEnabled`.
    static func zeroShutterLag(requested: Bool, supported: Bool, refused: Bool) -> Bool {
        requested && supported && !refused
    }

    /// Whether the photo output's responsive capture is turned on (plan 3.56, part 1): only with
    /// zero shutter lag on, which Apple requires ("Responsive capture is only supported when zero
    /// shutter lag is enabled"), when the session asks for it and the output reports it supported.
    /// The output's support is read after zero shutter lag is set, because enabling zero shutter
    /// lag may change it (`AVCapturePhotoOutput.h`, `responsiveCaptureSupported`).
    ///
    /// - Parameters:
    ///   - requested: The session's ``ProcessingSwitches/responsiveCapture``.
    ///   - zeroShutterLagOn: The value ``zeroShutterLag(requested:supported:refused:)`` gave.
    ///   - supported: The output's `isResponsiveCaptureSupported`, read after zero shutter lag
    ///     was set.
    /// - Returns: The value for `isResponsiveCaptureEnabled`.
    static func responsiveCapture(requested: Bool, zeroShutterLagOn: Bool, supported: Bool) -> Bool {
        requested && zeroShutterLagOn && supported
    }

    /// Whether a photo request may start now, or must wait for the request in flight to end
    /// (issue 29 of the 1.1 device findings). A Bayer RAW request waits while another request is in
    /// flight unless responsive capture is on; the processed fallback and responsive capture keep
    /// the overlap of `CaptureQueue` (docs/design/BURST.md, section 9).
    ///
    /// Measured on an iPad Air 5 with iPadOS 27.2.1: on the rear camera, with zero shutter lag on and
    /// responsive capture reported unsupported, a second RAW request started while one was in
    /// flight failed every time (`AVFoundationErrorDomain` -11800), though `captureReadiness` read
    /// `.ready`; holding it until the first ended gave 23 photos in 4.1 s with no failure.
    /// Responsive capture is Apple's documented way to start a capture while the previous photo is
    /// processed (`AVCapturePhotoOutput.h`, `responsiveCaptureEnabled`), so with it on the request
    /// starts at once, as before.
    ///
    /// - Parameters:
    ///   - inFlight: How many requests the photo output has in flight.
    ///   - responsiveCaptureOn: The output's `isResponsiveCaptureEnabled`.
    ///   - plan: The request's plan.
    /// - Returns: `true` when the request may start now.
    static func mayStartCapture(inFlight: Int, responsiveCaptureOn: Bool, plan: PhotoSettingsPlan) -> Bool {
        inFlight == 0 || responsiveCaptureOn || plan.rawPixelFormat == nil
    }

    /// Whether zero shutter lag can have chosen a photo's frame, for the timing signposts that
    /// device check 39 reads (design 37.4, rule 2). It can't when the output has it off, for the
    /// processed fallback, for a bracket frame or a manual exposure ("Zero shutter lag isn't
    /// available when using manual exposure or bracketed capture", `AVCapturePhotoOutput.h`), or
    /// when the flash fired. The flash is an assumption from Apple's WWDC23 session "Create a more
    /// responsive camera experience", not the header; device check 39 confirms it. Nothing else
    /// depends on this value: the guard that keeps every photo a single frame is
    /// ``isSingleUnprocessedFrame(_:plan:bracketFrameCount:)``, for every photo.
    ///
    /// - Parameters:
    ///   - outputEnabled: The output's `isZeroShutterLagEnabled` when the photo was asked for.
    ///   - plan: The photo's plan.
    ///   - isBracketFrame: Whether the photo is a frame of a bracket.
    ///   - exposureIsCustom: Whether the camera's exposure mode was custom (manual) at the request.
    ///   - flashFired: The resolved settings' `isFlashEnabled`.
    /// - Returns: Whether zero shutter lag may have applied.
    static func zeroShutterLagMayApply(
        outputEnabled: Bool, plan: PhotoSettingsPlan, isBracketFrame: Bool, exposureIsCustom: Bool, flashFired: Bool
    ) -> Bool {
        outputEnabled && plan.rawPixelFormat != nil && !isBracketFrame && !exposureIsCustom && !flashFired
    }

    /// Whether a delivered photo is what the app asked for: one unmerged, unprocessed Bayer RAW
    /// frame (design 37.4, rule 3; AGENTS.md, rule 3, "single-frame Bayer RAW, never ProRAW or
    /// multi-frame capture"). Checked for every photo of a RAW plan, with zero shutter lag on or
    /// off, before the photo is accepted. A photo that fails is not saved (the capture fails
    /// closed, as for an unexpected tag) and zero shutter lag is turned off for that camera
    /// (``ZeroShutterLagRefusals``).
    ///
    /// The photo must be a RAW photo whose buffer is a Bayer format (not Apple ProRAW), with no
    /// deferred proxy, no virtual-device fusion, no content-aware distortion correction and no
    /// fast capture prioritization; and the request must deliver exactly one photo
    /// (`expectedPhotoCount`), or one for each bracket frame with this photo's place in the
    /// bracket (`sequenceCount`, which is 0 outside a bracket).
    ///
    /// A processed companion image is refused by that count, not by the resolved sizes. A
    /// companion is always delivered as an `AVCapturePhoto` of its own, which `expectedPhotoCount`
    /// counts (`AVCaptureResolvedPhotoSettings`: "if you've requested an auto exposure bracket of
    /// 3 with JPEG and RAW, the expectedPhotoCount is 6"), so a RAW-only request that delivers
    /// one photo has none; and `isRAW` with `isBayerRAW` refuse a processed or ProRAW photo
    /// itself. The sizes are not used: `AVCapturePhotoOutput.h` says `photoDimensions` resolves
    /// to 0 × 0 for a RAW capture with no processed companion, but an iPhone 16 Pro Max on iOS
    /// 27.2 resolves it to the RAW's own size, and another device may resolve another size, so
    /// a rule on them could refuse every RAW photo on a device not yet measured.
    ///
    /// A plan for the processed path isn't checked here: its file is the phone's own by design
    /// (docs/PRIVACY.md, "Processing"), and its switches are the app's
    /// (``ProcessingSwitches/processed(_:)``; `CaptureOptions/leastProcessing` asks for no zero
    /// shutter lag on it).
    ///
    /// - Parameters:
    ///   - photo: What the camera reported for the photo.
    ///   - plan: The photo's plan.
    ///   - bracketFrameCount: The number of frames of the bracket the photo belongs to, or `nil`
    ///     for a single photo.
    /// - Returns: `true` when the photo may be accepted.
    static func isSingleUnprocessedFrame(
        _ photo: DeliveredPhotoReport, plan: PhotoSettingsPlan, bracketFrameCount: Int?
    ) -> Bool {
        guard plan.rawPixelFormat != nil else { return true }
        let expectedCount = bracketFrameCount ?? 1
        let placeInBracket = bracketFrameCount.map { (1...max($0, 1)).contains(photo.sequenceCount) } ?? (photo.sequenceCount == 0)
        return photo.isRAW && photo.isBayerRAW && !photo.hasDeferredProxy
            && !photo.virtualDeviceFusion && !photo.contentAwareDistortionCorrection
            && !photo.fastCapturePrioritization && photo.expectedPhotoCount == expectedCount && placeInBracket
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
            silent: plan.silent, stabilizesLens: plan.stabilizesLens, reducesRedEye: plan.reducesRedEye)
    }

    /// What a photo taken during a recording asks for (decision V18): the least processed photo the
    /// photo output gives beside the recording, which is Bayer RAW where there is one, else HEIF. Apple
    /// ProRAW is never taken. Whether a camera gives Bayer RAW then isn't documented, so the output is
    /// asked each time (`AVCapturePhotoOutput.availableRawPhotoPixelFormatTypes`).
    ///
    /// The photo gets the switches of any photo in its format, without zero shutter lag: nothing is
    /// buffered beside the recording.
    ///
    /// - Parameters:
    ///   - offer: What the photo output gives.
    ///   - wanted: The person's choice.
    ///   - lens: The lens.
    ///   - options: The app's capture options.
    /// - Returns: The plan, or `nil` when no photo can or should be taken.
    static func videoPhoto(
        _ offer: VideoPhotoOffer, wanted: VideoSettings.PhotoWhileRecording, lens: Lens, options: CaptureOptions
    ) -> PhotoSettingsPlan? {
        // An app that never takes RAW, or a lens it doesn't offer RAW on, doesn't get it here either.
        let takesRAW = wanted == .leastProcessed && CaptureFormat(for: lens, preference: options.preference).isBayerRAW
        let raw = takesRAW ? offer.rawPixelFormats.first(where: offer.bayerPixelFormats.contains) : nil
        guard wanted != .off, raw != nil || offer.hasHEIF else { return nil }
        return PhotoSettingsPlan(
            rawPixelFormat: raw, processedFormat: raw == nil ? .heif : nil,
            switches: raw == nil ? .processed(options) : .bayerRAWPhoto(options), deviceID: lens.id)
    }

    /// The format a photo plan takes, as `NopeCore` names it: the other way round from
    /// ``photoSettings(for:options:)``.
    ///
    /// - Parameter plan: The plan.
    /// - Returns: The format.
    static func captureFormat(of plan: PhotoSettingsPlan) -> CaptureFormat {
        plan.rawPixelFormat.map { .bayerRAW(pixelFormat: FourCharacterCode.string($0)) }
            ?? .processedFallback(plan.processedFormat ?? .heif)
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

    /// Whether a photo taken with a plan may be several frames merged into one (decision 211,
    /// question 9): a processed photo asked for at a quality prioritization of balanced or
    /// quality. `AVCapturePhotoOutput.h` says the output "is capable of applying a variety of
    /// multi-image fusion techniques to improve photo quality", and that the prioritization
    /// trades that quality against speed (`maxPhotoQualityPrioritization`,
    /// `photoQualityPrioritization`). No public API reports per photo whether frames were merged
    /// (`AVCaptureResolvedPhotoSettings` reports virtual-device fusion only, and the package
    /// attaches physical cameras only), so the request decides. A Bayer RAW plan is one checked
    /// frame at `.speed` (``isSingleUnprocessedFrame(_:plan:bracketFrameCount:)``), and is never
    /// counted.
    ///
    /// Whether a processed photo at `.speed` can itself be merged from several frames is not
    /// stated in the header; the package counts it as one frame, as the maintainer decided.
    ///
    /// - Parameter plan: The photo's plan.
    /// - Returns: `true` for a processed plan at `.balanced` or `.quality`.
    static func mayMergeFrames(_ plan: PhotoSettingsPlan) -> Bool {
        plan.rawPixelFormat == nil && plan.switches.qualityPrioritization != .speed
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
    /// RAW (capability survey, item 12), or one processed image for the processed path.
    ///
    /// - Parameters:
    ///   - format: The format the model chose.
    ///   - options: The app's capture options: ``ProcessingSwitches/bayerRAWPhoto(_:)`` for Bayer
    ///     RAW, ``ProcessingSwitches/processed(_:)`` for the processed path.
    ///
    /// A format the app added gets the processed path's plan, in JPEG when its file is a JPEG and
    /// otherwise in HEIF: the photo output is prepared with it before the app's capture step sets
    /// the output up for the format itself, and no photo of an added format is taken with it.
    ///
    /// - Returns: The plan, or `nil` if a Bayer pixel format isn't a valid four-character code.
    static func photoSettings(for format: CaptureFormat, options: CaptureOptions) -> PhotoSettingsPlan? {
        switch format {
        case .bayerRAW(let pixelFormat):
            guard let code = FourCharacterCode.code(pixelFormat) else { return nil }
            return PhotoSettingsPlan(rawPixelFormat: code, processedFormat: nil, switches: .bayerRAWPhoto(options))
        case .processedFallback(let fallback):
            return PhotoSettingsPlan(rawPixelFormat: nil, processedFormat: fallback, switches: .processed(options))
        case .added(let added):
            return PhotoSettingsPlan(
                rawPixelFormat: nil, processedFormat: added.container == .jpeg ? .jpeg : .heif, switches: .processed(options))
        }
    }
}

/// What the camera reported for one delivered photo, as plain values, for
/// ``CapturePolicy/isSingleUnprocessedFrame(_:plan:bracketFrameCount:)``. ``SystemCaptureHardware``
/// reads them from `AVCapturePhoto` and its `resolvedSettings`; tests build them by hand.
struct DeliveredPhotoReport: Equatable, Sendable {
    /// `AVCapturePhoto.isRawPhoto`.
    var isRAW: Bool
    /// Whether the photo's pixel buffer is a Bayer RAW format
    /// (`AVCapturePhotoOutput.isBayerRAWPixelFormat(_:)`), not Apple ProRAW.
    var isBayerRAW: Bool
    /// Whether `resolvedSettings.deferredPhotoProxyDimensions` is other than 0 × 0.
    var hasDeferredProxy: Bool
    /// `resolvedSettings.isVirtualDeviceFusionEnabled`.
    var virtualDeviceFusion: Bool
    /// `resolvedSettings.isContentAwareDistortionCorrectionEnabled`.
    var contentAwareDistortionCorrection: Bool
    /// `resolvedSettings.isFastCapturePrioritizationEnabled`.
    var fastCapturePrioritization: Bool
    /// `resolvedSettings.expectedPhotoCount`.
    var expectedPhotoCount: Int
    /// `AVCapturePhoto.sequenceCount`: the photo's place in a bracket from 1, or 0 outside one.
    var sequenceCount: Int

    /// Creates a report. The defaults describe a single, unprocessed Bayer RAW photo.
    ///
    /// - Parameters:
    ///   - isRAW: Whether the photo is a RAW photo.
    ///   - isBayerRAW: Whether its buffer is a Bayer RAW format.
    ///   - hasDeferredProxy: Whether a deferred proxy was made.
    ///   - virtualDeviceFusion: Whether virtual-device fusion was used.
    ///   - contentAwareDistortionCorrection: Whether content-aware distortion correction was used.
    ///   - fastCapturePrioritization: Whether fast capture prioritization was used.
    ///   - expectedPhotoCount: The number of photos the request delivers.
    ///   - sequenceCount: The photo's place in a bracket, or 0.
    init(
        isRAW: Bool = true, isBayerRAW: Bool = true, hasDeferredProxy: Bool = false,
        virtualDeviceFusion: Bool = false, contentAwareDistortionCorrection: Bool = false,
        fastCapturePrioritization: Bool = false, expectedPhotoCount: Int = 1, sequenceCount: Int = 0
    ) {
        self.isRAW = isRAW
        self.isBayerRAW = isBayerRAW
        self.hasDeferredProxy = hasDeferredProxy
        self.virtualDeviceFusion = virtualDeviceFusion
        self.contentAwareDistortionCorrection = contentAwareDistortionCorrection
        self.fastCapturePrioritization = fastCapturePrioritization
        self.expectedPhotoCount = expectedPhotoCount
        self.sequenceCount = sequenceCount
    }
}

/// The cameras whose zero shutter lag is off for as long as the app runs, because a photo taken
/// with it was not a single unprocessed Bayer frame (design 37.4, rule 3). ``SystemCaptureHardware``
/// keeps one, consults it each time it configures a camera
/// (``CapturePolicy/zeroShutterLag(requested:supported:refused:)``), and turns zero shutter lag
/// off on the running session the first time a camera is added.
struct ZeroShutterLagRefusals: Equatable, Sendable {
    /// The refused cameras' `uniqueID`s.
    private(set) var cameraIDs: Set<String> = []

    /// Creates an empty set: no camera refused.
    init() {}

    /// Records that a photo of a camera was refused.
    ///
    /// - Parameter cameraID: The camera's `uniqueID`.
    /// - Returns: `true` the first time the camera is refused, when zero shutter lag must be
    ///   turned off on the running session; `false` if it already was.
    mutating func refuse(_ cameraID: String) -> Bool {
        cameraIDs.insert(cameraID).inserted
    }

    /// Whether a camera has had a photo refused.
    ///
    /// - Parameter cameraID: The camera's `uniqueID`.
    func isRefused(_ cameraID: String) -> Bool {
        cameraIDs.contains(cameraID)
    }
}
