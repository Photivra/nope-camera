import AVFoundation
import NopeCapture
import NopeCore

/// A photo format this app adds to the package, with plain imports only: the camera's own HEIF
/// photo, taken on purpose on any lens. It shows the two pieces an app writes for a format of
/// its own (docs/BUILDING-YOUR-OWN-CAMERA.md, "A photo format of your own"): the capture step
/// and the check of the file.
enum ConsumerAddedFormat {
    /// The format's identifier, this app's own.
    static let identifier = "consumer-camera-heif"

    /// The format: a HEIF file for which the device's camera may merge frames.
    static let format = AddedPhotoFormat(id: identifier, container: .heif, mayMergeFrames: true)
}

/// The capture step: says which cameras offer the format, and takes its photos.
struct ConsumerAddedCapture: AddedPhotoCapturing {
    /// The format, on a camera whose photo output can encode HEVC.
    func formats(of output: AVCapturePhotoOutput, camera: AVCaptureDevice) -> [AddedPhotoFormat] {
        guard output.availablePhotoCodecTypes.contains(.hevc) else { return [] }
        return [ConsumerAddedFormat.format].compactMap(\.self)
    }

    /// Nothing to set up: the package's own setup for a processed photo is what this format uses.
    func prepare(_ output: AVCapturePhotoOutput, camera: AVCaptureDevice, for format: AddedPhotoFormat, size: PhotoDimensions?)
        -> Bool
    {
        output.availablePhotoCodecTypes.contains(.hevc)
    }

    /// The settings of one HEIF photo.
    func photoSettings(for format: AddedPhotoFormat, size: PhotoDimensions?, output: AVCapturePhotoOutput)
        -> AVCapturePhotoSettings?
    {
        guard output.availablePhotoCodecTypes.contains(.hevc) else { return nil }
        return AVCapturePhotoSettings(format: [AVVideoCodecKey: AVVideoCodecType.hevc])
    }

    /// The photo's file, with its metadata built from the plan rather than taken from the camera.
    func file(of photo: AVCapturePhoto, in format: AddedPhotoFormat, metadata: MetadataPlan) -> Data? {
        photo.fileDataRepresentation(with: PlannedMetadata(plan: metadata))
    }
}

/// Replaces a photo's metadata with what the metadata plan allows in a HEIF.
final class PlannedMetadata: NSObject, AVCapturePhotoFileDataRepresentationCustomizer {
    /// The person's switches and the app's policy.
    private let plan: MetadataPlan

    /// Creates the customizer.
    ///
    /// - Parameter plan: The plan the metadata is built from.
    init(plan: MetadataPlan) {
        self.plan = plan
    }

    /// The metadata the file is written with.
    func replacementMetadata(for photo: AVCapturePhoto) -> [String: Any]? {
        plan.properties(for: .heif, from: photo.metadata)
    }
}

/// The check of the file: it is saved only if everything in it is on the plan's allowlist.
struct ConsumerAddedFileCheck: AddedFileChecking {
    /// The file as captured: its metadata was already built from the plan.
    func prepared(_ file: PhotoFile, plan: MetadataPlan) -> PhotoFile? {
        file.addedFormat?.id == ConsumerAddedFormat.identifier ? file : nil
    }

    /// Whether every tag and block the read-back found is on the plan's allowlist for a HEIF.
    func accepts(_ readBack: MetadataReadBack, signed: Bool, plan: MetadataPlan) -> Bool {
        let allowlist = plan.allowlist(for: .heif, signed: signed)
        let inventory = readBack.file.inventory
        return inventory.problems.isEmpty
            && inventory.tags.allSatisfy { allowlist.allows(MetadataAllowlist.TagID($0.directory, $0.tag)) }
            && inventory.blocks.allSatisfy(allowlist.blocks.contains)
    }
}
