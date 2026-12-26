import Foundation

/// Why a picture style backup couldn't be made. An interface says plainly that the backup
/// failed, never a path or the system's error text.
public enum PictureStyleExportError: Error, Equatable, Sendable {
    /// A file couldn't be written, or the system couldn't make the archive.
    case failed
}

/// Turns a folder into one ZIP file (plan decision PS12).
public protocol PictureStyleArchiving: Sendable {
    /// Archives a folder.
    ///
    /// - Parameters:
    ///   - folder: The folder to archive.
    ///   - destination: Where to write the ZIP. An existing file there is replaced.
    /// - Throws: ``PictureStyleExportError/failed`` when the archive couldn't be made or
    ///   written.
    func archive(_ folder: URL, to destination: URL) throws(PictureStyleExportError)
}

/// Archives a folder with the system: `NSFileCoordinator` reading the folder with the
/// `forUploading` option, which "creates a zip file containing the item" (Apple,
/// `NSFileCoordinator.ReadingOptions.forUploading`), so the app bundles no archive code.
///
/// The system's ZIP is temporary and valid only inside the coordinator's block, so it is copied
/// to `destination` there, with complete file protection.
public struct SystemFolderArchiver: PictureStyleArchiving {
    /// Creates the archiver.
    public init() {}

    /// Archives a folder through the file coordinator and copies the system's ZIP out.
    ///
    /// - Parameters:
    ///   - folder: The folder to archive.
    ///   - destination: Where to write the ZIP, with complete file protection.
    /// - Throws: ``PictureStyleExportError/failed`` when the coordinator reports an error, or the
    ///   ZIP couldn't be read or written to `destination`.
    public func archive(_ folder: URL, to destination: URL) throws(PictureStyleExportError) {
        var coordinationError: NSError?
        var copied = false
        NSFileCoordinator().coordinate(readingItemAt: folder, options: .forUploading, error: &coordinationError) { zip in
            copied = (try? Data(contentsOf: zip).write(to: destination, options: [.atomic, .completeFileProtection])) != nil
        }
        guard coordinationError == nil, copied else { throw .failed }
    }
}

extension PictureStyleBackup {
    /// The name of the backup's ZIP file.
    public static let archiveName = "Picture Styles.zip"

    /// Makes the backup ZIP of a library (plan section 4.6).
    ///
    /// The files of ``files(of:)`` are made and written one at a time to a folder inside
    /// `staging`, with complete file
    /// protection, and archived to ``archiveName`` in `staging`. The interface offers the ZIP to
    /// the person to save, then calls ``removeStaging(_:)`` when the export ends; the app also
    /// calls it at the next launch.
    ///
    /// - Parameters:
    ///   - library: The person's styles.
    ///   - staging: A folder of the app's own, emptied first.
    ///   - archiver: Makes the ZIP.
    /// - Returns: The ZIP's URL.
    /// - Throws: ``PictureStyleExportError/failed`` when a file or the archive couldn't be made.
    ///
    /// It reads each style's table and writes files, so an interface calls
    /// ``makeArchiveInBackground(of:in:archiver:)``, which runs it off the main thread.
    public static func makeArchive(
        of library: PictureStyleLibrary, in staging: URL, archiver: any PictureStyleArchiving
    ) throws(PictureStyleExportError) -> URL {
        removeStaging(staging)
        let folder = staging.appendingPathComponent("Picture Styles", isDirectory: true)
        let destination = staging.appendingPathComponent(archiveName)
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try eachFile(of: library) { file in
                try file.data.write(
                    to: folder.appendingPathComponent(file.fileName), options: [.atomic, .completeFileProtection])
            }
        } catch {
            throw .failed
        }
        try archiver.archive(folder, to: destination)
        return destination
    }

    /// Makes the backup ZIP as ``makeArchive(of:in:archiver:)`` does, off the main thread.
    ///
    /// - Parameters:
    ///   - library: The person's styles.
    ///   - staging: A folder of the app's own, emptied first.
    ///   - archiver: Makes the ZIP.
    /// - Returns: The ZIP's URL, or `nil` when a file or the archive couldn't be made.
    public static func makeArchiveInBackground(
        of library: PictureStyleLibrary, in staging: URL, archiver: any PictureStyleArchiving
    ) async -> URL? {
        await Task.detached(priority: .userInitiated) {
            try? makeArchive(of: library, in: staging, archiver: archiver)
        }.value
    }

    /// Deletes the staging folder and everything in it. Nothing happens when it doesn't exist.
    ///
    /// - Parameter staging: The staging folder.
    public static func removeStaging(_ staging: URL) {
        try? FileManager.default.removeItem(at: staging)
    }
}
