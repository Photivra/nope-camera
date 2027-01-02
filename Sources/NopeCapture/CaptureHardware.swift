import Foundation
import NopeCore

/// The camera calls that need hardware, behind a protocol so ``AVFoundationCaptureBackend``
/// can be tested with a fake (AGENTS.md, "Full test coverage").
///
/// ``SystemCaptureHardware`` implements it with AVFoundation and is verified on a device.
/// Every decision (which lens, which format, which processing switches) is made before a call
/// reaches the hardware, in ``CapturePolicy``.
protocol CaptureHardware: Sendable {
    /// Interruptions, heat changes and runtime errors.
    var events: AsyncStream<CaptureEvent> { get }

    /// The handle the app turns into the live viewfinder.
    var previewSource: any CameraPreviewSource { get }

    /// Lists every camera with its photo format and RAW formats.
    ///
    /// Side effect: briefly attaches each camera to the capture session to read its formats.
    ///
    /// - Returns: The cameras, including any virtual ones, which ``LensCatalog`` drops.
    func discoverCameras() async -> [CameraDeviceDescription]

    /// Lists the system's rear virtual multi-camera devices, for the zoom factors they assign
    /// their cameras. Reads values only: never attaches a virtual device.
    ///
    /// - Returns: The virtual cameras, in the order the system reports them.
    func discoverVirtualCameras() async -> [VirtualCameraDescription]

    /// Whether the photo output lets the app take a photo without the shutter sound
    /// (`AVCapturePhotoOutput.isShutterSoundSuppressionSupported`, issue #128). Read after
    /// ``discoverCameras()``; published as `DeviceCapabilities.allowsSilentCapture`.
    ///
    /// - Returns: `false` where the system always plays the sound.
    func shutterSoundSuppressionSupported() async -> Bool

    /// Configures the session for one camera, starts it if needed, and prepares the photo
    /// output for the planned photo settings.
    ///
    /// - Parameter configuration: What to configure.
    /// - Throws: `CaptureError.configurationFailed` if the camera can't be opened,
    ///   added or locked, or the session doesn't start.
    func configure(_ configuration: SessionConfiguration) async throws(CaptureError)

    /// Stops the session and tears it down, in order: `stopRunning()` on the session queue,
    /// which returns only once the session has completely stopped, then the camera input and
    /// the photo output are removed in one configuration. The next ``configure(_:)`` rebuilds
    /// the session from scratch. Returns after the teardown has finished.
    func stop() async

    /// Takes one photo and writes its file with metadata built from the allowlist.
    ///
    /// The file is flattened with `AVCapturePhoto.fileDataRepresentation(with:)` and a
    /// customizer whose `replacementMetadata(for:)` returns
    /// `MetadataPlan.properties(for:from:orientation:)` for the system's metadata: the header
    /// says the returned dictionary replaces the photo's metadata (`AVCapturePhotoOutput.h`,
    /// `AVCapturePhotoFileDataRepresentationCustomizer`). AVFoundation itself writes the RAW
    /// image data, so the sensor data isn't re-encoded by the app. For a RAW photo the system's
    /// own DNG is also flattened once, only to keep its RAW image data as a reference.
    ///
    /// - Parameters:
    ///   - plan: The photo settings to use.
    ///   - metadata: The plan the file's metadata is built from.
    /// - Returns: The file bytes, the reference RAW image data, a few bytes sampled from the
    ///   photo's pixel buffer, and capture details.
    /// - Throws: `CaptureError.notRunning` if the session isn't running or the attached camera
    ///   isn't the plan's (`CapturePolicy.camera(_:matches:)`), or
    ///   `CaptureError.captureFailed` if the system reports an error or no file.
    func capture(_ plan: PhotoSettingsPlan, metadata: MetadataPlan) async throws(CaptureError) -> HardwarePhoto

    /// What the camera is using now, at most one reading per ``ReadingThrottle/interval``,
    /// while readings are on.
    var exposureReadings: AsyncStream<ExposureReading> { get }

    /// Sets exposure, focus, white balance and metering on the attached camera.
    ///
    /// - Parameter controls: The controls, already checked against the lens by `NopeCore`.
    /// - Throws: `CaptureError.notRunning` if no camera is attached, or
    ///   `CaptureError.configurationFailed` if the camera can't be locked for configuration.
    func apply(_ controls: DeviceControls) async throws(CaptureError)

    /// Locks focus at a lens position and returns the position the camera reports once the move
    /// is applied (`setFocusModeLocked(lensPosition:completionHandler:)`, whose handler runs
    /// when the position has been applied).
    ///
    /// - Parameter lensPosition: The position, from 0 to 1.
    /// - Returns: The camera's `lensPosition` when the handler has run.
    /// - Throws: `CaptureError.notRunning` if no camera is attached, or
    ///   `CaptureError.configurationFailed` if its focus can't be locked at a position.
    func setFocus(lensPosition: Double) async throws(CaptureError) -> Double

    /// Reads, once, the attached camera's gains for a neutral white point
    /// (`AVCaptureDevice.grayWorldDeviceWhiteBalanceGains`) as a temperature and a tint. Nothing is
    /// set on the camera.
    ///
    /// - Returns: The measurement, and whether the camera's gain limit was reached.
    /// - Throws: `CaptureError.notRunning` if no camera is attached, or
    ///   `CaptureError.configurationFailed` if its white balance can't be locked at set gains or
    ///   the gains aren't numbers above zero.
    func measureWhiteBalance() async throws(CaptureError) -> MeasuredWhiteBalance

    /// Whether the attached camera is adjusting its exposure or its white balance now. `false` without
    /// a camera.
    func isAdjusting() async -> Bool

    /// Starts or stops observing the attached camera's exposure, focus and white balance.
    ///
    /// - Parameter enabled: Whether to send readings.
    func setReadingsEnabled(_ enabled: Bool) async

    /// Takes a manual exposure bracket: one photo per frame, each file written with metadata
    /// built from the plan, as for ``capture(_:metadata:)``.
    ///
    /// - Parameters:
    ///   - plan: The photo settings each frame uses.
    ///   - frames: Each frame's ISO and exposure duration.
    ///   - metadata: The plan each file's metadata is built from.
    /// - Returns: The photos, in the order the system delivered them.
    /// - Throws: `CaptureError.notRunning` if the session isn't running or the attached camera
    ///   isn't the plan's (`CapturePolicy.camera(_:matches:)`), or
    ///   `CaptureError.captureFailed` if the system reports an error.
    func captureBracket(_ plan: PhotoSettingsPlan, frames: [BracketFrame], metadata: MetadataPlan)
        async throws(CaptureError) -> [HardwarePhoto]

    /// Turns the attached camera's torch on at a level, or off.
    ///
    /// The system may refuse a level while the device is hot (`AVErrorTorchLevelUnavailable`)
    /// or make the torch unavailable (`isTorchAvailable`); the light then stays off.
    ///
    /// - Parameter level: The brightness, from just above 0 to 1, or `nil` for off.
    /// - Returns: The light's state afterwards. While no camera with a torch is attached (during
    ///   discovery, a teardown or a reconfiguration), a request for the light is
    ///   `TorchStatus.pending` and a request to turn it off is `TorchStatus.off` (issue #75).
    func setTorch(level: Double?) async -> TorchStatus
}

extension CaptureHardware {
    /// No virtual cameras: lens names then come from the fields of view.
    func discoverVirtualCameras() async -> [VirtualCameraDescription] { [] }

    /// A hardware that doesn't say when it adjusts.
    func isAdjusting() async -> Bool { false }

    /// A hardware that can't measure a white balance: every request fails.
    ///
    /// - Returns: Never returns.
    /// - Throws: `CaptureError.configurationFailed`, always.
    func measureWhiteBalance() async throws(CaptureError) -> MeasuredWhiteBalance {
        throw .configurationFailed
    }
}

/// The camera calls for a photo format the app added (`AddedPhotoFormat`), which only hardware
/// that was given the app's capture step has (``AddedPhotoCapturing``).
///
/// ``CaptureHardware/discoverCameras()`` lists each camera's added formats, and
/// ``CaptureHardware/configure(_:)`` prepares the photo output for the one a configuration names
/// (``SessionConfiguration/added``).
protocol AddedFormatHardware: Sendable {
    /// Takes one photo in the added format the session was configured for, with the app's capture
    /// step, in memory only.
    ///
    /// - Parameters:
    ///   - added: The format and size the session was configured for.
    ///   - plan: The session's photo plan, with the photo's flash mode and silence; its
    ///     ``PhotoSettingsPlan/deviceID`` names the camera the photo is for.
    ///   - metadata: The plan the file's metadata is built from.
    /// - Returns: The file bytes and the photo's size; no RAW reference data, lens corrections,
    ///   pixel sample or clipping, which the package reads only of its own formats.
    /// - Throws: `CaptureError.notRunning` if the session isn't running or the attached camera
    ///   isn't the plan's, or `CaptureError.captureFailed` if the step gives no settings or no
    ///   file, or the system reports an error.
    func captureAdded(_ added: AddedFormatSession, plan: PhotoSettingsPlan, metadata: MetadataPlan)
        async throws(CaptureError) -> HardwarePhoto
}

/// One photo as the hardware returned it.
struct HardwarePhoto: Equatable, Sendable {
    /// The file bytes from `AVCapturePhoto.fileDataRepresentation(with:)`, with metadata built
    /// from the allowlist.
    let data: Data
    /// For RAW, the RAW image data of the system's own DNG (`MetadataFileReader.rawImageData(ofDNG:)`);
    /// `nil` for a processed photo.
    let rawImageData: Data?
    /// For Bayer RAW, the lens correction instructions (`OpcodeList3`) of the system's own DNG, or
    /// `nil`.
    let lensCorrections: Data?
    /// The resolved photo size, in pixels.
    let dimensions: PhotoDimensions
    /// The exposure duration read just before the capture, in seconds.
    let exposureDuration: Double?
    /// The ISO read just before the capture.
    let iso: Double?
    /// The bytes at ``PictureCheck/sampleOffsets(byteCount:)`` of the photo's pixel buffer, or
    /// `nil` when the photo has none (a compressed HEIF or JPEG). Used only to detect a blank
    /// buffer; never stored or logged.
    let pixelSample: [UInt8]?
    /// For RAW, the clipping counted from the photo's sensor buffer (``RAWClippingMeter``);
    /// `nil` for a processed photo.
    let rawClipping: RAWClippingResult?

    /// Creates a photo result.
    ///
    /// - Parameters:
    ///   - data: The file bytes.
    ///   - dimensions: The resolved photo size, in pixels.
    ///   - exposureDuration: The exposure duration before the capture, in seconds.
    ///   - iso: The ISO before the capture.
    ///   - pixelSample: The sampled pixel buffer bytes, or `nil`.
    ///   - rawImageData: The reference RAW image data, or `nil`.
    ///   - lensCorrections: The lens correction instructions, or `nil`.
    ///   - rawClipping: The RAW clipping, or `nil`.
    init(
        data: Data, dimensions: PhotoDimensions, exposureDuration: Double?, iso: Double?, pixelSample: [UInt8]?,
        rawImageData: Data? = nil, lensCorrections: Data? = nil, rawClipping: RAWClippingResult? = nil
    ) {
        self.data = data
        self.rawImageData = rawImageData
        self.lensCorrections = lensCorrections
        self.rawClipping = rawClipping
        self.dimensions = dimensions
        self.exposureDuration = exposureDuration
        self.iso = iso
        self.pixelSample = pixelSample
    }
}
