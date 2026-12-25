import Foundation
import NopeCore

/// Writes the files PhotoKit needs on disk, a JPEG and the alternate of a RAW pair
/// (``PhotoKitMapping/Resource/addsFromFile``), and deletes them again.
///
/// Privacy (AGENTS.md, "Photos never linger"): the file is written under a random name in the
/// app's staging folder (``TemporaryFiles/Folder/staging``) with ``protection``, and Photos moves
/// it into the library (`PHAssetResourceCreationOptions.shouldMoveFile`). ``PhotoKitLibrary``
/// deletes whatever is left as soon as the change ends, whether or not it succeeded, and the sweep
/// at launch (``TemporaryFiles/sweep()``) deletes a file an earlier run couldn't, for example when
/// the app was closed during the save (issue #135).
struct ResourceStaging: Sendable {
    /// The file protection of a staged file: encrypted until the device is first unlocked after
    /// it starts (`NSFileProtectionCompleteUntilFirstUserAuthentication`). Complete protection
    /// can't be used: Apple documents that a file with it can't be written or read while the
    /// device is locked, so every RAW pair taken with the Lock Screen camera, or still saving
    /// when the screen locks, would be split into two photos, and no JPEG could be saved. The file
    /// exists only for the moment the save takes.
    static let protection: Data.WritingOptions = .completeFileProtectionUntilFirstUserAuthentication

    /// The temporary folders the files are reserved in.
    let files: TemporaryFiles

    /// The directory the files are written to: the staging folder.
    var directory: URL { files.url(of: .staging) }

    /// Creates a stager.
    ///
    /// - Parameter files: The temporary folders. Defaults to the app's (``TemporaryFiles/app``).
    init(files: TemporaryFiles = .app) {
        self.files = files
    }

    /// Writes a file with ``protection``, never over an existing file. The file stays reserved,
    /// so a sweep doesn't delete it, until ``remove(_:)``.
    ///
    /// - Parameter file: The file to write.
    /// - Returns: Where it was written.
    /// - Throws: The file system's error, for example while the device is locked or when the
    ///   staging folder can't be created. A file the failed write left behind, part of it
    ///   written, is deleted first (Privacy: photos never linger; final review of 1.0.0, minor 2).
    func stage(_ file: PhotoFile) throws -> URL {
        let url = try files.reserve(in: .staging, pathExtension: PhotoKitMapping.fileExtension(for: file.format))
        do {
            // Not atomic: `.withoutOverwriting` can't be combined with `.atomic`.
            try file.data.write(to: url, options: [Self.protection, .withoutOverwriting])
        } catch {
            remove([url])
            throw error
        }
        return url
    }

    /// Deletes staged files and ends their reservations. A file Photos already moved is skipped.
    ///
    /// - Parameter urls: The staged files.
    func remove(_ urls: [URL]) {
        for url in urls {
            files.release(url)
        }
    }
}
