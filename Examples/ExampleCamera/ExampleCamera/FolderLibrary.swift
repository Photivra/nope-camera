import Foundation
import NopeCore

/// A save destination of the example's own: each photo's files are written into a folder of the
/// app's container instead of Photos, so the example needs no Photos access.
///
/// An app that passes its own `PhotoLibrary` owns what happens to the files it is given
/// (AGENTS.md, "The package's guarantees"). Here every file is written with complete file
/// protection, so it can't be read while the device is locked, and never replaces another file.
struct FolderLibrary: PhotoLibrary {
    /// The folder the files are written into. It is made on the first save.
    let folder: URL

    /// The example's folder: "Photos" in the app's Documents folder.
    static var standard: FolderLibrary {
        FolderLibrary(folder: URL.documentsDirectory.appending(path: "Photos", directoryHint: .isDirectory))
    }

    /// Writes every file of every asset into ``folder``, each under a new random name with the
    /// extension of its format.
    ///
    /// Side effects: creates ``folder`` if needed and writes files into it.
    ///
    /// - Parameter assets: The assets to save, already checked against the app's metadata policy.
    /// - Throws: ``CaptureError/saveFailed`` when the folder or a file can't be written.
    func add(_ assets: [PhotoLibraryAsset]) async throws(CaptureError) {
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            for asset in assets {
                for file in [asset.primary] + [asset.alternate].compactMap(\.self) {
                    let url = folder.appending(path: "\(UUID().uuidString).\(Self.fileExtension(of: file.format))")
                    try file.data.write(to: url, options: [.completeFileProtection, .withoutOverwriting])
                }
            }
        } catch {
            throw .saveFailed
        }
    }

    /// The file name extension of a format.
    ///
    /// - Parameter format: The file's format.
    /// - Returns: `dng`, `heic` or `jpg`.
    static func fileExtension(of format: PhotoFormat) -> String {
        switch format {
        case .raw: "dng"
        case .heif: "heic"
        case .jpeg: "jpg"
        }
    }
}
