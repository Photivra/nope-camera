import Foundation

/// What ``CameraModel`` asks a ``CaptureBackend`` to set up or capture: one lens and one format.
///
/// Stability: stable since 1.2.
///
/// The model builds it from the selected lens and the app's capture preference with
/// ``CaptureFormat/init(for:preference:)``, or from the format the app added and chose
/// (``CameraModel/addedFormat``), so the format decision stays in `NopeCore`.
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
    /// ``Lens/photoDimensions``, from ``Lens/photoSize(for:)``. `nil` for the lens's default. For
    /// a format the app added, one of the format's ``AddedPhotoFormat/sizes``, or `nil` to leave
    /// the size to the app's capture code.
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

    /// Whether the photo asks the camera to hold its lens steady while it is taken (Optical
    /// Stabilization; new in 1.3): the person's ``NopeSettings/stabilizesLens``, which
    /// ``CameraModel`` passes from ``CameraIntent/setLensStabilization(_:)``.
    ///
    /// The lens, or the sensor behind it, moves to counter hand shake; the picture isn't processed,
    /// and the photo is still one frame. The camera takes the request only with a bracket
    /// (`AVCapturePhotoBracketSettings.isLensStabilizationEnabled`: "the photo output uses optical
    /// image stabilization to hold the lens steady for the duration of the bracketed capture"), so
    /// a backend takes a single photo as a bracket of one frame, and asks only on a lens that
    /// reports stabilization (``Lens/reportsStabilization``). It doesn't ask for a photo whose
    /// flash may fire, because a bracket takes no flash, and a stabilized photo doesn't use zero
    /// shutter lag, which brackets don't have (`AVCapturePhotoOutput.h`). An exposure bracket's
    /// frames are stabilized together. It applies to this photo only, like ``flashMode``: the
    /// session is never configured by it.
    public let stabilizesLens: Bool

    /// Whether a processed photo taken with the flash lets the camera reduce red eyes (new in
    /// 1.3): the app's choice, which ``CameraModel`` passes from
    /// ``CameraIntent/setRedEyeReduction(_:)``.
    ///
    /// The package's AVFoundation backend sets `AVCapturePhotoSettings.isAutoRedEyeReductionEnabled`
    /// from it on every photo, so the camera never decides by itself: `false` asks for none, and
    /// `true` asks only where the photo output supports it. Apple's documentation: "AVFoundation
    /// applies a red-eye reduction effect only when needed", on flash captures, and with a RAW
    /// and a processed photo together only to the processed one
    /// (`AVCapturePhotoOutput.isAutoRedEyeReductionSupported`). A Bayer RAW request never asks.
    public let reducesRedEye: Bool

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
    ///   - stabilizesLens: Whether the photo asks the camera to hold its lens steady. Defaults to
    ///     `false`; ``CameraModel`` always passes the app's value (``CameraModel/stabilizesLens``).
    ///   - reducesRedEye: Whether a processed flash photo lets the camera reduce red eyes.
    ///     Defaults to `false`; ``CameraModel`` always passes the app's value
    ///     (``CameraModel/reducesRedEye``).
    ///   - preference: The app's capture preference (``CaptureOptions/preference``), as the
    ///     backend reports it (``CaptureBackend/capturePreference``). Required: the package has
    ///     no default (decision 209).
    ///   - addedFormat: The app's choice of a format it added (``CameraModel/addedFormat``), or
    ///     `nil`, the default. When the lens offers the chosen format, the request asks for it at
    ///     the choice's size, and `photoSize` and `preference` are not read; otherwise the choice
    ///     is ignored.
    public init(
        lens: Lens, metadata: MetadataPlan = unkeptPlan, flashMode: FlashMode = .off, photoSize: PhotoDimensions? = nil,
        silent: Bool = true, correctsDistortion: Bool = false, stabilizesLens: Bool = false,
        reducesRedEye: Bool = false, preference: CapturePreference, addedFormat: AddedFormatChoice? = nil
    ) {
        self.lens = lens
        if let added = lens.addedFormat(withID: addedFormat?.id) {
            self.format = .added(added)
            self.photoSize = added.size(for: addedFormat?.size)
        } else {
            self.format = CaptureFormat(for: lens, preference: preference)
            self.photoSize = photoSize
        }
        self.metadata = metadata
        self.flashMode = flashMode
        self.silent = silent
        self.correctsDistortion = correctsDistortion
        self.stabilizesLens = stabilizesLens
        self.reducesRedEye = reducesRedEye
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
        stabilizesLens = request.stabilizesLens
        reducesRedEye = request.reducesRedEye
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
    /// capture makes no sound where the system allows that, for no distortion correction
    /// (``correctsDistortion``) for no lens stabilization (``stabilizesLens``) and for no red-eye reduction
    /// (``reducesRedEye``).
    public init(lens: Lens, format: CaptureFormat, metadata: MetadataPlan = unkeptPlan) {
        self.lens = lens
        self.format = format
        self.metadata = metadata
        self.flashMode = .off
        self.photoSize = nil
        self.silent = true
        self.correctsDistortion = false
        self.stabilizesLens = false
        self.reducesRedEye = false
    }
}
