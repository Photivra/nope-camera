import Foundation

/// One finished capture, held in memory.
///
/// Stability: stable since 1.2.
///
/// Privacy: the photo is never written to a file. ``PhotoSaver`` takes it from memory to Photos
/// (AGENTS.md, "Photos never linger").
public struct CapturedPhoto: Equatable, Sendable {
    /// The file bytes: a DNG for Bayer RAW, or a HEIF or JPEG for the fallback. The capture
    /// backend writes them with metadata built from the request's ``CaptureRequest/metadata``
    /// plan; ``PhotoSaver`` reads them back before saving.
    public let data: Data

    /// For Bayer RAW, the RAW image data of the system's own DNG, taken before the app wrote its
    /// metadata; `nil` for the fallback. The read-back compares the saved DNG's image data with
    /// it, so a changed pixel rejects the photo.
    public let rawImageData: Data?

    /// For Bayer RAW, the lens correction instructions (`OpcodeList3`) of the system's own DNG, or
    /// `nil`.
    public let lensCorrections: Data?

    /// For Bayer RAW, the clipping counted from the photo's sensor buffer at capture time, or why
    /// it wasn't measured; `nil` for the fallback or when the backend doesn't measure it.
    public let rawClipping: RAWClippingResult?

    /// The format of ``data``.
    public let format: CaptureFormat

    /// The lens that took the photo.
    public let lensID: Lens.ID

    /// Whether the device's camera processed the photo although its lens can save Bayer RAW: the
    /// processed photo an app chose with ``CapturePreference/processedAlways``
    /// (``CaptureFormat/isProcessedByChoice(on:)``). Always `false` for Bayer RAW and for the
    /// processed photo of a lens without Bayer RAW. ``PhotoSaver`` carries it to the saved file
    /// (``PhotoFile/isProcessedByChoice``), so the signed claim never says "this lens can't save
    /// RAW" of a lens that can (decision 211, question 9).
    public let isProcessedByChoice: Bool

    /// Whether the device's camera may have merged several frames into this processed photo:
    /// the capture asked for a quality prioritization of balanced or quality, at which the photo
    /// output "is capable of applying a variety of multi-image fusion techniques"
    /// (`AVCapturePhotoOutput.h`, `maxPhotoQualityPrioritization`). Always `false` for Bayer RAW,
    /// which is one checked frame, and for a processed photo asked for at speed. No public API
    /// reports whether frames were in fact merged, so this is what the capture asked for.
    /// ``PhotoSaver`` carries it to the saved file (``PhotoFile/mayMergeFrames``), and the signed
    /// claim's IPTC digital source type follows it (decision 211, question 9, decided by the
    /// maintainer on 2026-12-19).
    public let mayMergeFrames: Bool

    /// The photo's size, in pixels, as the system resolved it.
    public let dimensions: PhotoDimensions

    /// The exposure duration the camera used, in seconds, read just before the capture, or
    /// `nil` when unknown.
    public let exposureDuration: Double?

    /// The ISO the camera used, read just before the capture, or `nil` when unknown.
    public let iso: Double?

    /// The camera's own small preview of this photo, delivered with it, or `nil` when the camera
    /// delivered none. The Last Photo spot shows it, marked as saving, until the photo is saved
    /// (``CameraModel/pendingPhoto``; issue #129, decision 12). It is never a frame of the
    /// viewfinder, which is not the photo.
    ///
    /// Privacy: it lives in memory only. It is not part of ``data``, is never written to a file
    /// or saved, and is dropped when the save fails the metadata check (AGENTS.md, "Photos never
    /// linger").
    public let preview: PhotoThumbnail?

    /// Creates a captured photo.
    ///
    /// - Parameters:
    ///   - data: The file bytes.
    ///   - format: The format of the bytes.
    ///   - lensID: The lens that took the photo.
    ///   - dimensions: The photo's size, in pixels.
    ///   - exposureDuration: The exposure duration in seconds, or `nil`.
    ///   - iso: The ISO, or `nil`.
    ///   - rawImageData: The reference RAW image data, or `nil`.
    ///   - lensCorrections: The lens correction instructions, or `nil`.
    ///   - rawClipping: The RAW clipping, or `nil`.
    ///   - preview: The camera's own preview of the photo, or `nil`.
    ///   - isProcessedByChoice: Whether the camera processed the photo although its lens can save
    ///     Bayer RAW, as ``CaptureFormat/isProcessedByChoice(on:)`` gives it for the request.
    ///     Required, so a backend states it; `false` for Bayer RAW.
    ///   - mayMergeFrames: Whether the capture asked for a quality prioritization at which the
    ///     camera may merge several frames (balanced or quality). Required, so a backend states
    ///     it; ignored for Bayer RAW.
    public init(
        data: Data, format: CaptureFormat, lensID: Lens.ID, dimensions: PhotoDimensions,
        exposureDuration: Double?, iso: Double?, rawImageData: Data? = nil, lensCorrections: Data? = nil,
        rawClipping: RAWClippingResult? = nil,
        preview: PhotoThumbnail? = nil, isProcessedByChoice: Bool, mayMergeFrames: Bool
    ) {
        self.data = data
        self.rawImageData = rawImageData
        self.lensCorrections = lensCorrections
        self.rawClipping = rawClipping
        self.format = format
        self.lensID = lensID
        self.dimensions = dimensions
        self.exposureDuration = exposureDuration
        self.iso = iso
        self.preview = preview
        self.isProcessedByChoice = isProcessedByChoice && !format.isBayerRAW
        self.mayMergeFrames = mayMergeFrames && !format.isBayerRAW
    }
}
