import Foundation
import NopeCore
import Photos
import os

/// Adds recordings to the photo library with add-only access (PhotoKit).
///
/// Stability: stable since 1.3.
///
/// Thin adapter, like ``PhotoKitLibrary``: asking for access shows a system prompt and adding
/// changes the person's library, so it is excluded from the coverage gate and verified on a device
/// (docs/TESTING.md). The movie's file is moved into the library, not copied. No location or
/// creation date is set on the asset. A failure's domain and code are logged, marked private.
public struct PhotoKitMovieLibrary: MovieLibrary {
    /// Logs why a save failed, under the app's subsystem.
    private let logger: Logger

    /// Creates the library adapter.
    ///
    /// - Parameter brand: The app's brand; its `NopeBrand.logSubsystem` is the subsystem of the
    ///   failure log.
    public init(brand: NopeBrand) {
        logger = Logger(subsystem: brand.logSubsystem, category: "Photos")
    }

    /// Asks for add-only access if it hasn't been asked yet, then moves a movie into the library.
    ///
    /// - Parameters:
    ///   - url: The movie's file.
    ///   - fileName: The name Photos keeps for it.
    /// - Throws: `RecordingError.photosAccessDenied` without access, or
    ///   `RecordingError.saveFailed` if PhotoKit reports an error.
    public func add(_ url: URL, named fileName: String) async throws(RecordingError) {
        var status = PHPhotoLibrary.authorizationStatus(for: .addOnly)
        if status == .notDetermined {
            status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        }
        guard PhotoKitMapping.canAdd(status) else { throw .photosAccessDenied }
        do {
            try await PHPhotoLibrary.shared().performChanges {
                let options = PHAssetResourceCreationOptions()
                options.shouldMoveFile = true
                options.originalFilename = fileName
                PHAssetCreationRequest.forAsset().addResource(with: .video, fileURL: url, options: options)
            }
        } catch {
            let reason = PhotoKitMapping.logDescription(of: error)
            logger.error("Adding a video to Photos failed: \(reason, privacy: .private)")
            throw .saveFailed
        }
    }
}
