import AVFoundation
import NopeCore

/// An app's own capture step for the photo formats it adds to the camera (`AddedPhotoFormat`),
/// passed to ``AVFoundationCaptureBackend/init(brand:capture:addedFormats:makeRenderer:)``.
///
/// Stability: stable since 1.3.
///
/// The package holds no code for any added format: which formats a camera offers, how the photo
/// output is set up for one, what a photo asks for and how its file is written are this step's
/// answers. The package keeps doing what it does for every photo: it owns the one capture session,
/// attaches the camera, starts the session, waits until the output is ready, sets the flash mode
/// and the shutter sound from the request, turns the photo upright, reports the start of the
/// exposure and keeps the file in memory only.
///
/// Honesty and privacy: none of the package's guarantees about its own formats (one checked
/// single-frame Bayer RAW, metadata built from the allowlist) is made of a photo this step takes.
/// The file ``file(of:in:metadata:)`` returns is checked by the app's own `AddedFileChecking`
/// before `PhotoSaver` saves it, and is refused without one.
///
/// Every method is called on the package's capture queue, never on the main thread, and never
/// two at once. A method must not start or stop the session, add or remove an input or an
/// output, or keep the photo output or the camera after it returns.
///
/// What ``prepare(_:camera:for:size:)`` may change: the photo output's Apple ProRAW switch, its
/// maximum photo quality prioritization, its maximum photo dimensions, its deferred delivery,
/// constant color and content-aware distortion correction switches, and the photo settings it
/// prepares. The package sets each of these again whenever the camera is configured for one of its
/// own formats, so nothing of an added format carries over. Anything else it changes stays changed.
public protocol AddedPhotoCapturing: Sendable {
    /// The formats a camera offers, read with the camera attached to the session and the photo
    /// output as the package configured it for discovery.
    ///
    /// - Parameters:
    ///   - output: The session's photo output.
    ///   - camera: The attached camera. Never a virtual multi-camera device.
    /// - Returns: The formats, in the order an interface lists them; empty for a camera that
    ///   offers none. Two formats with the same identifier are listed once, the first.
    func formats(of output: AVCapturePhotoOutput, camera: AVCaptureDevice) -> [AddedPhotoFormat]

    /// Sets the photo output up for a format, inside the package's configuration transaction,
    /// after the package's own setup for a processed photo and before the session starts.
    ///
    /// - Parameters:
    ///   - output: The session's photo output.
    ///   - camera: The attached camera.
    ///   - format: The format, one of those ``formats(of:camera:)`` returned for this camera.
    ///   - size: The photo size the app chose, one of the format's sizes, or `nil` to leave the
    ///     size to this step.
    /// - Returns: `false` when the output can't take the format now; the camera then doesn't
    ///   start (`CaptureError.configurationFailed`).
    func prepare(_ output: AVCapturePhotoOutput, camera: AVCaptureDevice, for format: AddedPhotoFormat, size: PhotoDimensions?)
        -> Bool

    /// The settings of one photo in a format. The package sets their flash mode and shutter sound
    /// from the request afterwards, and takes the photo with its own delegate.
    ///
    /// - Parameters:
    ///   - format: The format the session was prepared for.
    ///   - size: The photo size the app chose, or `nil`.
    ///   - output: The session's photo output.
    /// - Returns: New settings, never used before, or `nil` when no photo can be taken now
    ///   (`CaptureError.captureFailed`).
    func photoSettings(for format: AddedPhotoFormat, size: PhotoDimensions?, output: AVCapturePhotoOutput)
        -> AVCapturePhotoSettings?

    /// The file of a delivered photo, in memory.
    ///
    /// Privacy rule (AGENTS.md, "Build metadata from the allowlist"): build the file's metadata
    /// from `metadata`, the person's switches and the app's policy, for example with
    /// `AVCapturePhoto.fileDataRepresentation(with:)` and a customizer that returns
    /// `MetadataPlan.properties(for:from:orientation:)`. Write nothing to disk and log nothing
    /// of the photo.
    ///
    /// - Parameters:
    ///   - photo: The photo the camera delivered.
    ///   - format: The format it was taken in.
    ///   - metadata: The plan the file's metadata is built from.
    /// - Returns: The file's bytes, in the format's container, or `nil` to drop the photo
    ///   (`CaptureError.captureFailed`).
    func file(of photo: AVCapturePhoto, in format: AddedPhotoFormat, metadata: MetadataPlan) -> Data?
}
