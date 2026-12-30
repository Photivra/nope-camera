import Foundation
import NopeCore

/// The real `CaptureBackend`: the device's cameras through AVFoundation.
///
/// Stability: stable since 1.2.
///
/// It discovers physical cameras only, publishes their capabilities as plain values, and
/// captures single-frame Bayer RAW, or the labeled processed fallback on a lens without Bayer
/// RAW. Each photo's file is written with metadata built from the request's allowlist plan and
/// returned in memory; nothing is written to disk or saved here (`PhotoSaver` saves it).
///
/// The decisions live here and in ``LensCatalog`` and ``CapturePolicy``, all tested with fakes.
/// The calls that need a camera are in ``SystemCaptureHardware``, which is excluded from the
/// coverage gate and verified on a device (docs/TESTING.md).
///
/// An app that adds photo formats of its own passes its capture step
/// (``AddedPhotoCapturing``): a photo in such a format is taken with that step, and none of the
/// statements above is made of it.
///
/// Create it with ``init(brand:capture:makeRenderer:)`` in the app target, or with
/// ``init(brand:capture:addedFormats:makeRenderer:)`` in an app that adds formats.
public actor AVFoundationCaptureBackend: ManualCaptureBackend, LightCaptureBackend {
    /// Interruptions, heat changes and runtime errors from the hardware, and, from hardware that
    /// reports it, the start of each photo's exposure (`CaptureEvent.exposureStarted`): the photo
    /// capture delegate's `photoOutput(_:willCapturePhotoFor:)`, the moment the system takes the
    /// photo (issue #129). They are passed on as the hardware sends them.
    public nonisolated let events: AsyncStream<CaptureEvent>

    /// What the camera is using now, while readings are on.
    public nonisolated let exposureReadings: AsyncStream<ExposureReading>

    /// A ``CaptureSessionPreviewSource`` for the app's viewfinder.
    public nonisolated let previewSource: (any CameraPreviewSource)?

    /// The camera calls.
    private let hardware: any CaptureHardware

    /// The live view calls, or `nil` when the hardware has none.
    nonisolated let liveHardware: (any LiveViewHardware)?

    /// The comparison shot's camera call (issue #55), or `nil` when the hardware has none.
    nonisolated let comparisonHardware: (any ComparisonHardware)?

    /// The viewfinder rate call (plan 3.56, part 6), or `nil` when the hardware has none.
    nonisolated let previewRateHardware: (any PreviewRateHardware)?

    /// The video calls (issue #22), or `nil` when the hardware has none.
    nonisolated let videoHardware: (any VideoHardware)?

    /// The sound calls of video, or `nil` when the hardware has none.
    nonisolated let soundHardware: (any SoundHardware)?

    /// The capture button's picker calls (the Camera Control), or `nil` when the hardware has none.
    nonisolated let controlsHardware: (any CaptureControlsHardware)?

    /// The calls for a photo format the app added, or `nil` when the hardware has none.
    nonisolated let addedHardware: (any AddedFormatHardware)?

    /// Camera permission.
    private let authorization: any CameraAuthorizing

    /// The app's capture options (decision 211): the switches of each session and photo
    /// (``CapturePolicy``) and each lens's RAW and processed formats (``LensCatalog``).
    nonisolated let capture: CaptureOptions

    /// The app's `CaptureOptions/preference`, which `CameraModel` chooses each request's format
    /// by.
    public nonisolated var capturePreference: CapturePreference {
        capture.preference
    }

    /// The lens identifiers found by the last ``deviceCapabilities()``.
    private(set) var knownLensIDs: Set<Lens.ID> = []

    /// The configuration the session runs with, or `nil` when it is stopped.
    private(set) var activeConfiguration: SessionConfiguration?

    /// Whether the session runs configured for video (``startVideoSession(_:)``).
    private(set) var isVideoSession = false

    /// What a photo during a recording asks for, or `nil` when the video session takes none.
    private(set) var videoPhotoPlan: PhotoSettingsPlan?

    /// Creates a backend from its parts. The app uses ``init(brand:capture:makeRenderer:)``; tests pass fakes.
    ///
    /// - Parameters:
    ///   - hardware: The camera calls.
    ///   - authorization: Camera permission.
    ///   - capture: The app's capture options.
    init(hardware: any CaptureHardware, authorization: any CameraAuthorizing, capture: CaptureOptions) {
        self.hardware = hardware
        self.authorization = authorization
        self.capture = capture
        liveHardware = hardware as? any LiveViewHardware
        comparisonHardware = hardware as? any ComparisonHardware
        previewRateHardware = hardware as? any PreviewRateHardware
        videoHardware = hardware as? any VideoHardware
        soundHardware = hardware as? any SoundHardware
        addedHardware = hardware as? any AddedFormatHardware
        controlsHardware = hardware as? any CaptureControlsHardware
        events = hardware.events
        exposureReadings = hardware.exposureReadings
        previewSource = hardware.previewSource
    }

    /// Returns the current camera permission without asking.
    public func currentPermission() async -> CameraPermission {
        await authorization.currentPermission()
    }

    /// Asks for camera access. Side effect: may show the system prompt.
    public func requestPermission() async -> CameraPermission {
        await authorization.requestPermission()
    }

    /// Discovers the physical cameras and their capabilities.
    ///
    /// Side effect: briefly attaches each camera to the session to read its formats.
    ///
    /// - Returns: The lenses ``LensCatalog`` builds from the cameras found, and whether the
    ///   system lets a photo be taken without the shutter sound (issue #128).
    public func deviceCapabilities() async -> DeviceCapabilities {
        let cameras = await hardware.discoverCameras()
        let lenses = LensCatalog.lenses(
            from: cameras, virtualCameras: await hardware.discoverVirtualCameras(), options: capture)
        knownLensIDs = Set(lenses.map(\.id))
        return DeviceCapabilities(lenses: lenses, allowsSilentCapture: await hardware.shutterSoundSuppressionSupported())
    }

    /// Configures the session for the request's lens and format, and starts it.
    ///
    /// - Parameter request: The lens and format.
    /// - Throws: `CaptureError.configurationFailed` if the lens wasn't discovered, the format is
    ///   invalid, the format is one the app added and the backend has no capture step for it, or
    ///   the hardware can't be configured.
    public func startSession(_ request: CaptureRequest) async throws(CaptureError) {
        guard knownLensIDs.contains(request.lens.id),
            let configuration = CapturePolicy.sessionConfiguration(for: request, options: capture),
            configuration.added == nil || addedHardware != nil
        else { throw .configurationFailed }
        sessionWillStart()
        try await hardware.configure(configuration)
        activeConfiguration = configuration
    }

    /// Stops the session and tears it down; returns once the hardware has finished
    /// (``CaptureHardware/stop()``).
    public func stopSession() async {
        sessionWillStart()
        await hardware.stop()
    }

    /// Forgets the session as it was configured, before it is configured again or stopped.
    func sessionWillStart() {
        activeConfiguration = nil
        isVideoSession = false
        videoPhotoPlan = nil
    }

    /// Records that the session now runs configured for video.
    ///
    /// - Parameter photo: What a photo during a recording asks for, or `nil` for none.
    func videoSessionDidStart(photo: PhotoSettingsPlan?) {
        isVideoSession = true
        videoPhotoPlan = photo
    }

    /// Whether the session runs, for photos or for video.
    private var isConfigured: Bool {
        activeConfiguration != nil || isVideoSession
    }

    /// Takes one photo, in memory only, and rejects it if its pixel buffer is blank.
    ///
    /// - Parameter request: The lens and format; must match the last ``startSession(_:)``. Its
    ///   flash mode and its `CaptureRequest.silent` apply to this photo only.
    /// - Returns: The photo; in a format the app added, the one its capture step took
    ///   (``AddedPhotoCapturing``). It carries no preview (`CapturedPhoto.preview` is `nil`): the
    ///   hardware doesn't ask the camera for one yet, so the Last Photo spot shows the neutral
    ///   Saving tile until it does (issue #129, decision 12).
    /// - Throws: `CaptureError.notRunning` if the session isn't configured for this request,
    ///   `CaptureError.blankPicture` if ``PictureCheck`` finds the photo's buffer zero-filled
    ///   (the photo is dropped), or the hardware's error.
    public func capturePhoto(_ request: CaptureRequest) async throws(CaptureError) -> CapturedPhoto {
        guard let configuration = activeConfiguration,
            configuration == CapturePolicy.sessionConfiguration(for: request, options: capture)
        else { throw .notRunning }
        if let added = configuration.added {
            let plan = CapturePolicy.photoSettings(configuration.photoSettings, flashMode: request.flashMode)
                .askingForSilence(request.silent)
            return try await takeAddedPhoto(added, plan: plan, request: request)
        }
        return try await takePhoto(configuration.photoSettings, request: request)
    }

    /// Takes one photo with the flash, the silence and the lens stabilization its request asks for,
    /// and rejects a blank one.
    ///
    /// - Parameters:
    ///   - settings: What the session is ready to take.
    ///   - request: The photo's lens, format and details.
    /// - Returns: The photo.
    /// - Throws: `CaptureError.blankPicture` for a zero-filled buffer, or the hardware's error.
    func takePhoto(_ settings: PhotoSettingsPlan, request: CaptureRequest) async throws(CaptureError) -> CapturedPhoto {
        let plan = CapturePolicy.photoSettings(settings, flashMode: request.flashMode).askingForSilence(request.silent)
            .askingForLensStabilization(request.stabilizesLens).allowingRedEyeReduction(request.reducesRedEye)
        let photo = try await hardware.capture(plan, metadata: request.metadata)
        guard !PictureCheck.isBlank(photo.pixelSample) else { throw .blankPicture }
        return CapturedPhoto(
            data: photo.data,
            format: request.format,
            lensID: request.lens.id,
            dimensions: photo.dimensions,
            exposureDuration: photo.exposureDuration,
            iso: photo.iso,
            rawImageData: photo.rawImageData,
            lensCorrections: photo.lensCorrections,
            rawClipping: photo.rawClipping,
            isProcessedByChoice: request.format.isProcessedByChoice(on: request.lens),
            mayMergeFrames: CapturePolicy.mayMergeFrames(plan)
        )
    }

    /// Takes one photo in the format the app added, with the app's capture step.
    ///
    /// Honesty: the photo is labeled with the added format, never as Bayer RAW or as the processed
    /// fallback, and says that frames may have been merged when the format says so. The package
    /// reads no RAW reference data, lens corrections or clipping of it and doesn't check its
    /// picture: what the file holds is the app's to check (`AddedFileChecking`).
    ///
    /// ``startSession(_:)`` refuses an added format without hardware for it, so
    /// ``capturePhoto(_:)`` never gets here then; the refusal stays, because an ordinary photo must
    /// not be taken in its place.
    ///
    /// - Parameters:
    ///   - added: The format and size the session is configured for.
    ///   - plan: The session's photo plan with the request's flash mode and silence.
    ///   - request: The photo's lens, format and details.
    /// - Returns: The photo.
    /// - Throws: `CaptureError.captureFailed` without hardware for added formats, or the
    ///   hardware's error.
    func takeAddedPhoto(_ added: AddedFormatSession, plan: PhotoSettingsPlan, request: CaptureRequest)
        async throws(CaptureError) -> CapturedPhoto
    {
        guard let addedHardware else { throw .captureFailed }
        let photo = try await addedHardware.captureAdded(added, plan: plan, metadata: request.metadata)
        return CapturedPhoto(
            data: photo.data, format: .added(added.format), lensID: request.lens.id, dimensions: photo.dimensions,
            exposureDuration: photo.exposureDuration, iso: photo.iso, rawImageData: nil, isProcessedByChoice: false,
            mayMergeFrames: added.format.mayMergeFrames)
    }

    /// Sets exposure, focus, white balance and metering on the running camera.
    ///
    /// - Parameter controls: The controls, already checked against the lens.
    /// - Throws: `CaptureError.notRunning` if the session isn't configured, or the hardware's
    ///   error.
    public func applyControls(_ controls: DeviceControls) async throws(CaptureError) {
        guard isConfigured else { throw .notRunning }
        try await hardware.apply(controls)
    }

    /// The time between two questions of ``waitUntilSteady(atMost:)``: about one and a half frames at 30
    /// frames a second, as the camera adjusts at most once a frame.
    static let steadyCheckInterval = Duration.milliseconds(50)

    /// Waits until the camera has finished adjusting exposure and white balance
    /// (`AVCaptureDevice.isAdjustingExposure` and `isAdjustingWhiteBalance`).
    ///
    /// - Parameter longest: The longest time to wait, in whole steps of ``steadyCheckInterval``.
    public func waitUntilSteady(atMost longest: Duration) async {
        for _ in 0..<Int(longest / Self.steadyCheckInterval) {
            guard isConfigured, await hardware.isAdjusting() else { return }
            try? await Task.sleep(for: Self.steadyCheckInterval)
        }
    }

    /// Locks focus at a lens position and returns the position the camera reports once it is
    /// applied: the step before each frame of a focus bracket.
    ///
    /// - Parameter lensPosition: The position, from 0 to 1.
    /// - Returns: The reported position.
    /// - Throws: `CaptureError.notRunning` if the camera isn't running, or
    ///   `CaptureError.configurationFailed` if its focus can't be locked at a position.
    public func setFocus(lensPosition: Double) async throws(CaptureError) -> Double {
        guard isConfigured else { throw .notRunning }
        return try await hardware.setFocus(lensPosition: lensPosition)
    }

    /// Reads the camera's white balance for a neutral surface in the middle of the picture, once.
    /// Nothing is set on the camera.
    ///
    /// - Returns: The measurement, and whether the camera's limit was reached.
    /// - Throws: `CaptureError.notRunning` if the camera isn't running, or
    ///   `CaptureError.configurationFailed` if the lens can't hold a set white balance or gave no
    ///   usable value.
    public func measureWhiteBalance() async throws(CaptureError) -> MeasuredWhiteBalance {
        guard isConfigured else { throw .notRunning }
        return try await hardware.measureWhiteBalance()
    }

    /// Turns the camera's readings on or off.
    ///
    /// - Parameter enabled: Whether to send readings.
    public func setExposureReadingsEnabled(_ enabled: Bool) async {
        await hardware.setReadingsEnabled(enabled)
    }

    /// Takes a manual exposure bracket, in memory only, and rejects it if any frame is blank.
    ///
    /// - Parameters:
    ///   - request: The lens and format; must match the last ``startSession(_:)``.
    ///   - frames: Each frame's ISO and exposure duration, from 1 to the lens's
    ///     `maxBracketedPhotoCount`.
    /// - Returns: One photo per frame, in order, each a separate single-frame photo.
    /// - Throws: `CaptureError.notRunning` if the session isn't configured for this request,
    ///   `CaptureError.captureFailed` for an invalid frame count, a missing photo or a session
    ///   that takes a format the app added,
    ///   `CaptureError.blankPicture` if any frame is blank (all are dropped), or the hardware's
    ///   error.
    public func captureBracket(_ request: CaptureRequest, frames: [BracketFrame]) async throws(CaptureError)
        -> [CapturedPhoto]
    {
        guard let configuration = activeConfiguration,
            configuration == CapturePolicy.sessionConfiguration(for: request, options: capture)
        else { throw .notRunning }
        // The camera's bracket call covers the package's own formats only.
        guard configuration.added == nil, !frames.isEmpty, frames.count <= request.lens.maxBracketedPhotoCount else {
            throw .captureFailed
        }
        let photos = try await hardware.captureBracket(
            configuration.photoSettings.askingForSilence(request.silent).askingForLensStabilization(request.stabilizesLens),
            frames: frames, metadata: request.metadata)
        guard photos.count == frames.count else { throw .captureFailed }
        guard !photos.contains(where: { PictureCheck.isBlank($0.pixelSample) }) else { throw .blankPicture }
        return photos.map { photo in
            CapturedPhoto(
                data: photo.data,
                format: request.format,
                lensID: request.lens.id,
                dimensions: photo.dimensions,
                exposureDuration: photo.exposureDuration,
                iso: photo.iso,
                rawImageData: photo.rawImageData,
                lensCorrections: photo.lensCorrections,
                rawClipping: photo.rawClipping,
                isProcessedByChoice: request.format.isProcessedByChoice(on: request.lens),
                mayMergeFrames: CapturePolicy.mayMergeFrames(configuration.photoSettings)
            )
        }
    }

    /// Turns the running lens's torch on at a level, or off.
    ///
    /// - Parameter level: The brightness, from just above 0 to 1, or `nil` for off.
    /// - Returns: The light's state. While the session isn't configured (before a start, or
    ///   while it is reconfigured), a request for the light is `TorchStatus.pending`, never a
    ///   silent `TorchStatus.off` (issue #75); `LightModel` applies it after the start.
    public func setTorch(level: Double?) async -> TorchStatus {
        guard isConfigured else { return level == nil ? .off : .pending }
        return await hardware.setTorch(level: level)
    }
}
