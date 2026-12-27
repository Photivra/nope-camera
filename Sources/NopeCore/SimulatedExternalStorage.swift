import Foundation
import os

/// Drives without hardware, for tests, previews and UI tests: each is a folder.
///
/// Stability: stable since 1.3.
public final class SimulatedExternalStorage: ExternalStorage {
    /// What changes while it runs.
    private struct State {
        /// The connected drives.
        var drives: [ExternalDrive]
        /// The access.
        var access: DriveAccess
        /// The files handed out and neither finished nor discarded.
        var open: Set<URL> = []
        /// How many times access was asked for.
        var requests = 0
        /// How many files were handed out, for their names.
        var files = 0
        /// Feeds the newest stream of ``SimulatedExternalStorage/changes()``.
        var continuation: AsyncStream<Void>.Continuation?
    }

    /// Whether this device can record to a drive.
    public let isSupported: Bool

    /// The folder that holds the drives' folders.
    public let root: URL

    /// Whether files can be renamed.
    private let allowsRenaming: Bool

    /// The access after the person is asked.
    private let answer: DriveAccess

    /// The state.
    private let state: OSAllocatedUnfairLock<State>

    /// Creates the storage.
    ///
    /// - Parameters:
    ///   - drives: The connected drives.
    ///   - isSupported: Whether the device can record to a drive.
    ///   - access: The access before asking.
    ///   - answer: The access after the person is asked.
    ///   - allowsRenaming: Whether files can be renamed.
    ///   - root: The folder for the drives' folders. Defaults to a new one in the temporary directory.
    public init(
        drives: [ExternalDrive], isSupported: Bool = true, access: DriveAccess = .allowed, answer: DriveAccess = .allowed,
        allowsRenaming: Bool = true, root: URL? = nil
    ) {
        self.isSupported = isSupported
        self.answer = answer
        self.allowsRenaming = allowsRenaming
        self.root = root ?? FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        state = OSAllocatedUnfairLock(initialState: State(drives: drives, access: access))
    }

    /// Replaces the connected drives and reports the change.
    ///
    /// - Parameter drives: The drives connected now.
    public func connect(_ drives: [ExternalDrive]) {
        state.withLock { state in
            state.drives = drives
            _ = state.continuation?.yield()
        }
    }

    /// Sends a value for each ``connect(_:)``.
    public func changes() -> AsyncStream<Void> {
        let (stream, continuation) = AsyncStream.makeStream(of: Void.self)
        state.withLock { $0.continuation = continuation }
        return stream
    }

    /// Whether a stream of ``changes()`` was started.
    public var isFollowed: Bool {
        state.withLock { $0.continuation != nil }
    }

    /// How many files are neither finished nor discarded.
    public var openFileCount: Int {
        state.withLock { $0.open.count }
    }

    /// How many times access was asked for.
    public var accessRequestCount: Int {
        state.withLock { $0.requests }
    }

    /// Returns the access.
    public func access() async -> DriveAccess {
        state.withLock { $0.access }
    }

    /// Gives the scripted answer, without a prompt.
    public func requestAccess() async -> DriveAccess {
        state.withLock { state in
            state.requests += 1
            state.access = answer
            return answer
        }
    }

    /// Returns the drives while access is allowed.
    public func drives() async -> [ExternalDrive] {
        state.withLock { $0.access == .allowed ? $0.drives : [] }
    }

    /// Chooses `IMG_0001.MOV` and so on in the drive's folder, which it makes.
    ///
    /// - Parameter driveID: The drive.
    /// - Returns: Where to write.
    /// - Throws: ``RecordingError/driveNotConnected``.
    public func newFile(on driveID: String) async throws(RecordingError) -> URL {
        try makeFiles(on: driveID, extensions: ["MOV"])[0]
    }

    /// Chooses `IMG_0001.DNG`, `IMG_0001.HEIC` and so on in the drive's folder, which it makes.
    ///
    /// - Parameters:
    ///   - driveID: The drive.
    ///   - extensions: Each file's extension.
    /// - Returns: Where to write.
    /// - Throws: ``RecordingError/driveNotConnected``.
    public func newFiles(on driveID: String, extensions: [String]) async throws(RecordingError) -> [URL] {
        try makeFiles(on: driveID, extensions: extensions.map { $0.uppercased() })
    }

    /// Chooses the next name in the drive's folder for some files.
    ///
    /// - Parameters:
    ///   - driveID: The drive.
    ///   - extensions: Each file's extension, as written in its name.
    /// - Returns: Where to write.
    /// - Throws: ``RecordingError/driveNotConnected``.
    private func makeFiles(on driveID: String, extensions: [String]) throws(RecordingError) -> [URL] {
        let number: Int? = state.withLock { state in
            guard state.access == .allowed, state.drives.contains(where: { $0.id == driveID }) else { return nil }
            state.files += 1
            return state.files
        }
        guard let number else { throw .driveNotConnected }
        let folder = root.appendingPathComponent(driveID)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let digits = String(number)
        let name = "IMG_" + String(repeating: "0", count: max(4 - digits.count, 0)) + digits
        let files = extensions.map { folder.appendingPathComponent("\(name).\($0)") }
        state.withLock { $0.open.formUnion(files) }
        return files
    }

    /// Renames the file, unless this storage refuses.
    ///
    /// - Parameters:
    ///   - file: The file.
    ///   - name: The name wanted.
    /// - Returns: The file's name.
    public func finish(_ file: URL, named name: String) async -> String {
        state.withLock { _ = $0.open.remove(file) }
        return allowsRenaming ? DriveFileName.rename(file, to: name) : file.lastPathComponent
    }

    /// Renames a photo's files, unless this storage refuses.
    ///
    /// - Parameters:
    ///   - files: The files.
    ///   - name: The name wanted.
    /// - Returns: The files' names.
    public func finish(_ files: [URL], named name: String) async -> [String] {
        state.withLock { $0.open.subtract(files) }
        return allowsRenaming ? DriveFileName.rename(files, to: name) : files.map(\.lastPathComponent)
    }

    /// Deletes the file.
    ///
    /// - Parameter file: The file.
    public func discard(_ file: URL) {
        guard state.withLock({ $0.open.remove(file) }) != nil else { return }
        try? FileManager.default.removeItem(at: file)
    }

    /// Leaves the file.
    ///
    /// - Parameter file: The file.
    public func leave(_ file: URL) {
        state.withLock { _ = $0.open.remove(file) }
    }
}

/// Gives finished files on a drive their name.
@_spi(NopeInternals) public enum DriveFileName {
    /// Renames a file in its folder, with a number added while another file has the name.
    ///
    /// - Parameters:
    ///   - file: The file.
    ///   - name: The name wanted, without an extension.
    /// - Returns: The name the file has afterwards: its old one when it can't be renamed, or when
    ///   the name wanted isn't the name of one file in that folder.
    public static func rename(_ file: URL, to name: String) -> String {
        rename([file], to: name)[0]
    }

    /// Renames files that belong together in their folder, to one name with each file's own
    /// extension in lowercase, and with a number added while another file has the name.
    ///
    /// - Parameters:
    ///   - files: The files, all in one folder and with different extensions.
    ///   - name: The name wanted, without an extension.
    /// - Returns: The names the files have afterwards, in the same order: all of their old ones when
    ///   one can't be renamed, or when the name wanted isn't the name of one file in that folder.
    public static func rename(_ files: [URL], to name: String) -> [String] {
        let current = files.map(\.lastPathComponent)
        // The app writes only to the files iOS gave it (AGENTS.md, "Prevention first"): a name that
        // could lead out of their folder, or hide a file, is not used.
        guard isOneVisibleName(name), let folder = files.first?.deletingLastPathComponent() else { return current }
        let extensions = files.map { $0.pathExtension.lowercased() }
        let target = { (name: String, type: String) in folder.appendingPathComponent("\(name).\(type)") }
        // A photo doesn't take the name of another photo in another format either: the two would
        // look like one photo's files.
        let photos = Set(PhotoFormat.allCases.map(ExportFileName.pathExtension))
        let looked = photos.isDisjoint(with: extensions) ? Set(extensions) : photos
        let free = ClipName.free(name) { name in
            looked.contains { FileManager.default.fileExists(atPath: target(name, $0).path) }
        }
        let targets = extensions.map { target(free, $0) }
        for (index, file) in files.enumerated() {
            do {
                // Never replaces a file: moving onto one that exists is an error.
                try FileManager.default.moveItem(at: file, to: targets[index])
            } catch {
                // The files of a photo keep one name between them, so those already renamed go back.
                for done in 0..<index { try? FileManager.default.moveItem(at: targets[done], to: files[done]) }
                return current
            }
        }
        return targets.map(\.lastPathComponent)
    }

    /// Whether a text names one file that shows in its folder: not empty, no path separator or NUL,
    /// and no dot first, which also rules out `.` and `..`.
    ///
    /// - Parameter name: The name wanted, without an extension.
    /// - Returns: `false` for a name that could lead to another folder or hide the file.
    static func isOneVisibleName(_ name: String) -> Bool {
        !name.isEmpty && !name.hasPrefix(".") && !name.contains { $0 == "/" || $0 == "\\" || $0 == "\0" }
    }
}
