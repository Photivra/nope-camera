import Foundation
import os

/// The app's own temporary folders, and the sweep that empties them (issue #135, "Leave less
/// behind").
///
/// Privacy (AGENTS.md, "Photos never linger"): every temporary file the app writes goes in one of
/// two folders of its own inside the temporary directory, so nothing else needs to know where
/// such files are, and both folders can be emptied without touching anything the system keeps
/// there:
///
/// - ``Folder/staging``: the alternate of a RAW pair, which PhotoKit takes only from a file
///   (``ResourceStaging``).
/// - ``Folder/share``: the copies a share hands to the share sheet (issue #132).
///
/// A file is ``reserve(in:pathExtension:)``d before it is written and ``release(_:)``d when it is
/// done with, which deletes it. ``sweep()`` runs once at launch, in the app and in the Lock Screen
/// camera, before the camera starts: it deletes whatever an earlier run left in either folder, for
/// example after the app was closed during a save, and the files Photivra Nope Camera 1.0.0
/// staged in the temporary directory itself. ``empty(_:)`` empties one folder, for example the
/// share folder when a share ends.
///
/// A file that is reserved is never deleted by ``sweep()`` or ``empty(_:)``: a save or share that
/// starts while they run keeps its file. Reserving, sweeping and emptying take one lock, so a
/// folder is never deleted between being created for a file and the file being written. The
/// lock covers this process only; the app and the Lock Screen camera each have their own
/// container.
///
/// Thread safety: every method may be called from any thread.
public final class TemporaryFiles: Sendable {
    /// One of the app's temporary folders.
    public enum Folder: String, CaseIterable, Sendable {
        /// The alternate file of a RAW pair while Photos adds the pair (``ResourceStaging``).
        case staging = "NopeStaging"

        /// The copies handed to the share sheet (issue #132).
        case share = "NopeShare"

        /// The file protection the folder is created with, which new files in it take unless
        /// they are written with their own.
        ///
        /// The staging folder uses protection until first unlock, as each staged file does
        /// (``ResourceStaging/protection``): a RAW pair taken with the Lock Screen camera is
        /// staged while the device is locked. The share folder uses complete protection
        /// (AGENTS.md, "Photos never linger"), because a share needs an unlocked device.
        public var protection: FileProtectionType {
            switch self {
            case .staging: .completeUntilFirstUserAuthentication
            case .share: .complete
            }
        }
    }

    /// The temporary folders of this process, in the system's temporary directory.
    public static let app = TemporaryFiles()

    /// The directory that holds the folders: the system's temporary directory unless a test
    /// gives another.
    public let root: URL

    /// The paths of the reserved files, which the sweep and ``empty(_:)`` keep.
    private let reserved = OSAllocatedUnfairLock<Set<String>>(initialState: [])

    /// The file name extensions Photivra Nope Camera 1.0.0 gave the files it staged in the
    /// temporary directory itself (`PhotoKitMapping.fileExtension(for:)`).
    static let legacyStagedExtensions: Set<String> = ["dng", "heic", "jpg"]

    /// Creates the folders' owner.
    ///
    /// - Parameter root: The directory that holds the folders. Defaults to the system's
    ///   temporary directory.
    public init(root: URL = FileManager.default.temporaryDirectory) {
        self.root = root
    }

    /// Where a folder is. It may not exist yet: ``reserve(in:pathExtension:)`` creates it.
    ///
    /// - Parameter folder: The folder.
    /// - Returns: The folder's location.
    public func url(of folder: Folder) -> URL {
        root.appending(path: folder.rawValue, directoryHint: .isDirectory)
    }

    /// Reserves a new file with a random name in a folder, creating the folder with its
    /// ``Folder/protection`` if needed. The file itself is not created: the caller writes it.
    ///
    /// The file is kept by ``sweep()`` and ``empty(_:)`` until ``release(_:)``.
    ///
    /// - Parameters:
    ///   - folder: The folder.
    ///   - pathExtension: The file name extension, such as `dng`.
    /// - Returns: Where to write the file.
    /// - Throws: The file system's error when the folder can't be created.
    public func reserve(in folder: Folder, pathExtension: String) throws -> URL {
        let url = url(of: folder).appending(path: UUID().uuidString).appendingPathExtension(pathExtension)
        try reserved.withLock { reserved in
            try FileManager.default.createDirectory(
                at: self.url(of: folder), withIntermediateDirectories: true,
                attributes: [.protectionKey: folder.protection])
            reserved.insert(url.standardizedFileURL.path)
        }
        return url
    }

    /// Deletes a reserved file, if it is still there, and ends its reservation. A file Photos
    /// already moved is skipped.
    ///
    /// - Parameter url: The file, from ``reserve(in:pathExtension:)``.
    public func release(_ url: URL) {
        reserved.withLock { reserved in
            Self.remove(url)
            reserved.remove(url.standardizedFileURL.path)
        }
    }

    /// Deletes everything in a folder except the reserved files.
    ///
    /// - Parameter folder: The folder, for example ``Folder/share`` when a share ends.
    public func empty(_ folder: Folder) {
        reserved.withLock { reserved in
            for item in Self.contents(of: self.url(of: folder)) where !reserved.contains(item.standardizedFileURL.path) {
                Self.remove(item)
            }
        }
    }

    /// Empties every folder, keeping only reserved files, and deletes the files Photivra Nope
    /// Camera 1.0.0 staged in the temporary directory itself (a UUID name with a photo's
    /// extension). Run once at launch, before the camera starts.
    public func sweep() {
        for folder in Folder.allCases {
            empty(folder)
        }
        for item in Self.contents(of: root) where Self.isLegacyStagedFile(item) {
            Self.remove(item)
        }
    }

    /// What is left in the folders: every file and folder inside them, reserved or not. The
    /// container scan and the tests read it.
    ///
    /// - Returns: The items, sorted by path.
    public func leftovers() -> [URL] {
        Folder.allCases.flatMap { Self.contents(of: url(of: $0)) }.sorted { $0.path < $1.path }
    }

    /// Whether an item in the temporary directory is a file 1.0.0 staged there: a UUID name and
    /// one of ``legacyStagedExtensions``.
    ///
    /// - Parameter url: The item.
    /// - Returns: `true` for a 1.0.0 staged file.
    static func isLegacyStagedFile(_ url: URL) -> Bool {
        legacyStagedExtensions.contains(url.pathExtension)
            && UUID(uuidString: url.deletingPathExtension().lastPathComponent) != nil
    }

    /// The items directly inside a directory, or none when it doesn't exist.
    ///
    /// - Parameter directory: The directory.
    /// - Returns: The items.
    private static func contents(of directory: URL) -> [URL] {
        (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
    }

    /// Deletes an item if it exists; a failure leaves it for the next sweep.
    ///
    /// - Parameter url: The item.
    private static func remove(_ url: URL) {
        try? FileManager.default.removeItem(at: url)
    }
}
