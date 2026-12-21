import Foundation
import NopeCore

/// Writes the files a share hands to the share sheet, each under its export name, and removes
/// them when the share ends (issue #132; docs/design/release-1.1.md, 7.3).
///
/// Stability: stable since 1.2.
///
/// Privacy (AGENTS.md, "Photos never linger"): each share's files go in a folder of their own
/// with a random name inside the app's share folder (``TemporaryFiles/Folder/share``), written
/// with complete file protection (``protection``), so they can't be read while the device is
/// locked. The folder is reserved while the share lasts and released, with its files, when the
/// share ends, finished, canceled or failed; the sweep at launch removes a folder an earlier
/// run left (issue #135). The files are never in Caches or the App Group.
///
/// The folder exists so each file can have its export name (`ExportFileName`): the share sheet
/// and the app that receives the file show that name.
public struct ShareStaging: SharedFileStaging {
    /// The file protection of a shared file: complete (`NSFileProtectionComplete`). A share
    /// needs an unlocked device, so the file never has to be read while the device is locked.
    static let protection: Data.WritingOptions = .completeFileProtection

    /// The temporary folders the files are reserved in.
    let files: TemporaryFiles

    /// Creates a stager.
    ///
    /// - Parameter files: The temporary folders. Defaults to the app's (``TemporaryFiles/app``).
    public init(files: TemporaryFiles = .app) {
        self.files = files
    }

    /// Writes one photo's files, each under the name with its own extension, in a new reserved
    /// folder.
    ///
    /// - Parameters:
    ///   - photoFiles: The files.
    ///   - name: Their name.
    /// - Returns: Where each file was written, in order.
    /// - Throws: The file system's error, for example with no free space. The folder and
    ///   whatever was written are removed first.
    public func stage(_ photoFiles: [PhotoFile], name: ExportFileName) throws -> [URL] {
        // A reserved name without an extension: the folder for this share's files.
        let folder = try files.reserve(in: .share, pathExtension: "")
        do {
            try FileManager.default.createDirectory(
                at: folder, withIntermediateDirectories: false,
                attributes: [.protectionKey: TemporaryFiles.Folder.share.protection])
            return try photoFiles.map { file in
                let url = folder.appending(path: name.fileName(for: file.format), directoryHint: .notDirectory)
                // Not atomic: `.withoutOverwriting` can't be combined with `.atomic`.
                try file.data.write(to: url, options: [Self.protection, .withoutOverwriting])
                return url
            }
        } catch {
            files.release(folder)
            throw error
        }
    }

    /// Removes a share's files and the folder that holds them, and ends its reservation.
    ///
    /// - Parameter urls: The files ``stage(_:name:)`` wrote.
    public func remove(_ urls: [URL]) {
        for folder in Set(urls.map { $0.deletingLastPathComponent() }) {
            files.release(folder)
        }
    }
}
