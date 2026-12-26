import Foundation

/// What ``CameraModel`` asks a ``CaptureBackend`` to set up or capture: one lens and one format.
///
/// Stability: stable since 1.2.
///
/// The model builds it from the selected lens and the app's capture preference with
/// ``CaptureFormat/init(for:preference:)``, so the format decision stays in `NopeCore`.
public struct CaptureRequest: Equatable, Sendable {
    /// The plan of a request whose file is not kept: starting or reconfiguring the camera, which
    /// takes no photo, and a test. Every optional detail removed, under the documented allowlist
    /// (``MetadataPolicy/documented``), with no DNG preview. ``CameraModel`` gives every photo it
    /// saves the app's own plan (``PhotoSaver/plan(for:)``), so this is never an app's policy for
    /// a saved photo.
    ///
    /// Its generic camera model is "Generic camera", the text the package wrote before it became
    /// the app's (decision 211, item A14). A plan must carry one, and a request whose file is not
    /// kept has no app's configuration to take it from; no file made with this plan is saved, so
    /// the text never reaches a person's file.
    public static let unkeptPlan = MetadataPlan(
        policy: .documented, metadataText: MetadataTextOptions(unkeptText: "Generic camera"), dngPreview: .none)

    /// The lens to use.
    public let lens: Lens

    /// The format to capture.
    public let format: CaptureFormat

    /// The plan the photo's metadata is built from. The backend writes the file with
    /// ``MetadataPlan/properties(for:from:orientation:)``, never with the system's full
    /// metadata.
    public let metadata: MetadataPlan

    /// When the flash fires for this photo. ``FlashMode/off`` for starting the camera, and
    /// whenever ``LightModel/flashModeForCapture`` says so (no flash on the lens, or the torch
    /// is on). A bracket never uses the flash: AVFoundation doesn't support it in brackets.
    public let flashMode: FlashMode

    /// The photo size to configure (`AVCapturePhotoOutput.maxPhotoDimensions`): one of the lens's
    /// ``Lens/photoDimensions``, from ``Lens/photoSize(for:)``. `nil` for the lens's default.
    public let photoSize: PhotoDimensions?

    /// Whether the photo asks the system not to play its shutter sound
    /// (`AVCapturePhotoSettings.isShutterSoundSuppressionEnabled`; issue #128): `true` only while
    /// the person has Shutter Sound off (``NopeSettings/shutterSound``, on by default since
    /// issue #233; ``ShutterSoundState/asksForSilence``). The hardware asks only where the system allows
    /// silence (``DeviceCapabilities/allowsSilentCapture``); elsewhere the system plays its sound
    /// whatever this says. It applies to this photo only, like ``flashMode``: the session is
    /// never configured by it, so a change applies from the next photo.
    public let silent: Bool

    /// Whether a processed photo keeps the camera's geometric distortion correction on, on a lens
    /// that lets apps turn it off (``DistortionCorrection``; decision 211, item A7): the person's
    /// ``NopeSettings/correctsDistortion``, which ``CameraModel`` passes from
    /// ``CameraIntent/setDistortionCorrection(_:)``. It configures the camera
    /// (`AVCaptureDevice.isGeometricDistortionCorrectionEnabled`), so a change applies from the
    /// camera's next start. A Bayer RAW request ignores it: Apple's documentation says "RAW photo
    /// captures never have GDC applied" (`AVCaptureDevice.h`), and the package keeps the
    /// correction off while a Bayer RAW session runs.
    public let correctsDistortion: Bool

    /// Creates a request for a lens, choosing the format with ``CaptureFormat/init(for:preference:)``.
    ///
    /// - Parameters:
    ///   - lens: The lens to use.
    ///   - metadata: The metadata plan. Defaults to ``unkeptPlan``, for a request whose file is not
    ///     kept, such as starting the camera; a photo that is saved always has the app's plan.
    ///   - flashMode: When the flash fires. Defaults to off.
    ///   - photoSize: The photo size to configure, or `nil` for the lens's default.
    ///   - silent: Whether the photo asks for silence. Defaults to `true`, which is not the
    ///     first-launch setting (Shutter Sound is on by default, issue #233): ``CameraModel``
    ///     always passes the setting (``CameraModel/shutterSoundIsOn``).
    ///   - correctsDistortion: Whether a processed photo keeps the camera's geometric distortion
    ///     correction on. Defaults to `false`, the correction off; ``CameraModel`` always passes
    ///     the app's value (``CameraModel/correctsDistortion``).
    ///   - preference: The app's capture preference (``CaptureOptions/preference``), as the
    ///     backend reports it (``CaptureBackend/capturePreference``). Required: the package has
    ///     no default (decision 209).
    public init(
        lens: Lens, metadata: MetadataPlan = unkeptPlan, flashMode: FlashMode = .off, photoSize: PhotoDimensions? = nil,
        silent: Bool = true, correctsDistortion: Bool = false, preference: CapturePreference
    ) {
        self.lens = lens
        self.format = CaptureFormat(for: lens, preference: preference)
        self.metadata = metadata
        self.flashMode = flashMode
        self.photoSize = photoSize
        self.silent = silent
        self.correctsDistortion = correctsDistortion
    }

    /// The same request in another format: a photo during a recording, whose format the camera
    /// reports (``VideoCaptureBackend/videoPhotoFormat()``).
    ///
    /// - Parameters:
    ///   - request: The request.
    ///   - format: The format to capture. A Bayer RAW format must be one the lens supports.
    init(_ request: CaptureRequest, format: CaptureFormat) {
        lens = request.lens
        self.format = format
        metadata = request.metadata
        flashMode = request.flashMode
        photoSize = request.photoSize
        silent = request.silent
        correctsDistortion = request.correctsDistortion
    }

    /// Creates a request for a lens with an explicit format.
    ///
    /// ``CameraModel`` never uses it: it always lets ``CaptureFormat/init(for:preference:)`` decide. It
    /// exists for diagnostics that must capture a lens's processed fallback even though the lens
    /// has Bayer RAW, such as the Debug-only tag check (docs/TESTING.md, "Tag check").
    ///
    /// - Parameters:
    ///   - lens: The lens to use.
    ///   - format: The format to capture. A Bayer RAW format must be one the lens supports.
    ///   - metadata: The metadata plan. Defaults to ``unkeptPlan``.
    ///
    /// The photo asks for silence (``silent``), as with Shutter Sound off, so a diagnostic
    /// capture makes no sound where the system allows that, and for no distortion correction
    /// (``correctsDistortion``).
    public init(lens: Lens, format: CaptureFormat, metadata: MetadataPlan = unkeptPlan) {
        self.lens = lens
        self.format = format
        self.metadata = metadata
        self.flashMode = .off
        self.photoSize = nil
        self.silent = true
        self.correctsDistortion = false
    }
}
