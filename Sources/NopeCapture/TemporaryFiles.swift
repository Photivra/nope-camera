import Foundation
import os

/// The app's own temporary folders, and the sweep that empties them (issue #135, "Leave less
/// behind").
///
/// Stability: stable since 1.2.
///
/// Privacy (AGENTS.md, "Photos never linger"): every temporary file the app writes goes in one of
/// four folders of its own inside the temporary directory, so nothing else needs to know where
/// such files are, and the folders can be emptied without touching anything the system keeps
/// there:
///
/// - ``Folder/staging``: the alternate of a RAW pair, which PhotoKit takes only from a file
///   (``ResourceStaging``).
/// - ``Folder/share``: the copies a share hands to the share sheet (issue #132).
/// - ``Folder/recording``: the movie being recorded (issue #22).
/// - ``Folder/recordingWhileLocked``: the same, where its save may end while the device is locked.
///
/// A file is ``reserve(in:pathExtension:)``d before it is written and ``release(_:)``d when it is
/// done with, which deletes it. ``sweep()`` runs once at launch, in the app and in the Lock Screen
/// camera, before the camera starts: it deletes whatever an earlier run left in any folder, for
/// example after the app was closed during a save, and the files the app's first release (1.0.0)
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
        @_spi(NopeInternals) case staging = "NopeStaging"

        /// The copies handed to the share sheet (issue #132).
        case share = "NopeShare"

        /// The movie being recorded, and until it is saved (issue #22).
        @_spi(NopeInternals) case recording = "NopeRecording"

        /// The same as ``recording``, while the person lets a save go on once the device is locked
        /// (`VideoSettings.finishesSavingWhileLocked`). A folder of its own, because a file takes the
        /// protection of the folder it is made in, and the signed or cleaned copy is made beside it.
        @_spi(NopeInternals) case recordingWhileLocked = "NopeRecordingWhileLocked"

        /// The folder for a recording.
        ///
        /// - Parameter readableWhileLocked: Whether its files can be opened while the device is locked.
        /// - Returns: The folder.
        static func recording(readableWhileLocked: Bool) -> Folder {
            readableWhileLocked ? .recordingWhileLocked : .recording
        }

        /// The file protection the folder is created with, which new files in it take unless
        /// they are written with their own.
        ///
        /// The staging folder uses protection until first unlock, as each staged file does
        /// (``ResourceStaging/protection``): a RAW pair taken with the Lock Screen camera is
        /// staged while the device is locked. The share folder uses complete protection
        /// (AGENTS.md, "Photos never linger"), because a share needs an unlocked device. A recording is too
        /// large for memory, and the camera must be able to finish writing it when the screen locks.
        /// Privacy: ``recording`` uses complete protection unless open, so a finished file can't be
        /// read back, copied or saved until the device is unlocked. ``recordingWhileLocked`` uses
        /// protection until first unlock, as the staging folder does, so that the save can end. That
        /// is Apple's description of the classes; spike VS4 checks both on a device
        /// (docs/plans/1.3.0.md, 3.2).
        @_spi(NopeInternals) public var protection: FileProtectionType {
            switch self {
            case .staging, .recordingWhileLocked: .completeUntilFirstUserAuthentication
            case .share: .complete
            case .recording: .completeUnlessOpen
            }
        }
    }

    /// The temporary folders of this process, in the system's temporary directory.
    public static let app = TemporaryFiles()

    /// The directory that holds the folders: the system's temporary directory unless a test
    /// gives another.
    @_spi(NopeInternals) public let root: URL

    /// The reserved files, which the sweep and ``empty(_:)`` keep, by ``key(of:)``: the folder's
    /// name and the file's name, never the full path. A full path can be spelled two ways: the
    /// temporary directory is under `/private/var` on a device, and Foundation reports it as
    /// `/var` once a file exists there, so a set of paths would miss a reserved file.
    private let reserved = OSAllocatedUnfairLock<Set<String>>(initialState: [])

    /// The file name extensions the app's first release (1.0.0) gave the files it staged in the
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
    @_spi(NopeInternals) public func reserve(in folder: Folder, pathExtension: String) throws -> URL {
        let url = url(of: folder).appending(path: UUID().uuidString).appendingPathExtension(pathExtension)
        try reserved.withLock { reserved in
            try FileManager.default.createDirectory(
                at: self.url(of: folder), withIntermediateDirectories: true,
                attributes: [.protectionKey: folder.protection])
            reserved.insert(Self.key(of: url))
        }
        return url
    }

    /// The key of a file in one of the folders: `<folder name>/<file name>`, the same however
    /// the path to the temporary directory is spelled.
    ///
    /// - Parameter url: The file.
    /// - Returns: The key.
    static func key(of url: URL) -> String {
        url.deletingLastPathComponent().lastPathComponent + "/" + url.lastPathComponent
    }

    /// How many files are reserved now, for the tests.
    var reservedCount: Int {
        reserved.withLock { $0.count }
    }

    /// Deletes a reserved file, if it is still there, and ends its reservation. A file Photos
    /// already moved is skipped. A file that was not reserved is deleted only when it is in one
    /// of the folders; anything else is left alone.
    ///
    /// - Parameter url: The file, from ``reserve(in:pathExtension:)``.
    @_spi(NopeInternals) public func release(_ url: URL) {
        reserved.withLock { reserved in
            if reserved.remove(Self.key(of: url)) != nil || self.isInAFolder(url) {
                Self.remove(url)
            }
        }
    }

    /// Whether a file is directly inside one of the folders, comparing paths with their
    /// symbolic links resolved (`/private/var` and `/var` are the same place).
    ///
    /// - Parameter url: The file.
    /// - Returns: `true` when its folder is one of ``Folder``'s.
    func isInAFolder(_ url: URL) -> Bool {
        let parent = url.deletingLastPathComponent().resolvingSymlinksInPath().path
        return Folder.allCases.contains { self.url(of: $0).resolvingSymlinksInPath().path == parent }
    }

    /// Deletes everything in a folder except the reserved files.
    ///
    /// - Parameter folder: The folder, for example ``Folder/share`` when a share ends.
    @_spi(NopeInternals) public func empty(_ folder: Folder) {
        reserved.withLock { reserved in
            for item in Self.contents(of: self.url(of: folder)) where !reserved.contains(Self.key(of: item)) {
                Self.remove(item)
            }
        }
    }

    /// Empties every folder, keeping only reserved files, and deletes the files the app's
    /// first release (1.0.0) staged in the temporary directory itself (a UUID name with a photo's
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
    @_spi(NopeInternals) public func leftovers() -> [URL] {
        Folder.allCases.flatMap { Self.contents(of: url(of: $0)) }.sorted { $0.path < $1.path }
    }

    /// Whether an item in the temporary directory is a file 1.0.0 staged there: a regular file
    /// with a UUID name and one of ``legacyStagedExtensions``. A folder or a link is never one.
    ///
    /// - Parameter url: The item.
    /// - Returns: `true` for a 1.0.0 staged file.
    static func isLegacyStagedFile(_ url: URL) -> Bool {
        legacyStagedExtensions.contains(url.pathExtension)
            && UUID(uuidString: url.deletingPathExtension().lastPathComponent) != nil
            && (try? url.resourceValues(forKeys: [.isRegularFileKey]))?.isRegularFile == true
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
