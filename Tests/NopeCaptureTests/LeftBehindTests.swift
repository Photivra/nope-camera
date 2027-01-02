import Foundation
import Testing

@_spi(NopeInternals) @testable import NopeCapture
@testable import NopeCore

/// Leave less behind (issue #135): the app's two temporary folders, the sweep at launch, and the
/// staged file of a RAW pair, each in a temporary directory of the test's own.
struct LeftBehindTests {
    /// A new, empty directory for one test, standing in for the system's temporary directory.
    static func root() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appending(path: "LeftBehindTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    /// Writes a small file.
    static func write(_ url: URL, _ bytes: [UInt8] = [1]) throws {
        try Data(bytes).write(to: url)
    }

    /// The names of the items directly inside a directory, sorted.
    static func names(in directory: URL) throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: directory.path).sorted()
    }

    /// Whether a file exists.
    static func exists(_ url: URL) -> Bool {
        FileManager.default.fileExists(atPath: url.path)
    }

    // MARK: - The folders

    @Test func theFoldersAreTheAppsOwnInsideTheRoot() throws {
        let root = try Self.root()
        defer { try? FileManager.default.removeItem(at: root) }
        let files = TemporaryFiles(root: root)
        #expect(TemporaryFiles.Folder.allCases == [.staging, .share, .recording, .recordingWhileLocked])
        #expect(files.url(of: .staging).lastPathComponent == "NopeStaging")
        #expect(files.url(of: .share).lastPathComponent == "NopeShare")
        #expect(files.url(of: .recording).lastPathComponent == "NopeRecording")
        #expect(files.url(of: .recordingWhileLocked).lastPathComponent == "NopeRecordingWhileLocked")
        for folder in TemporaryFiles.Folder.allCases {
            #expect(files.url(of: folder).deletingLastPathComponent().standardizedFileURL == root.standardizedFileURL)
        }
        // Nothing is created until a file is reserved.
        #expect(try Self.names(in: root).isEmpty)
        #expect(files.leftovers().isEmpty)
    }

    @Test func theAppsFoldersAreInTheSystemsTemporaryDirectory() {
        #expect(TemporaryFiles.app.root == FileManager.default.temporaryDirectory)
        #expect(TemporaryFiles().root == FileManager.default.temporaryDirectory)
    }

    /// A recording of the simulated camera is in the folder the sweep empties, so one that a UI test
    /// leaves behind is gone at the next launch.
    @Test func aSimulatedRecordingIsInTheSweptFolder() async throws {
        #expect(SimulatedCaptureBackend.recordingFolder == TemporaryFiles.Folder.recording.rawValue)
        let backend = SimulatedCaptureBackend(permission: .authorized, capturePreference: .bayerRAWWhereAvailable)
        var events = backend.events.makeAsyncIterator()
        try await backend.startRecording(metadata: [], to: nil, readableWhileLocked: false, look: nil)
        await backend.stopRecording()
        guard case .recordingFinished(let movie) = await events.next() else { Issue.record("no recording"); return }
        #expect(Self.exists(movie.url))
        #expect(TemporaryFiles.app.isInAFolder(movie.url))
        TemporaryFiles.app.release(movie.url)
        #expect(!Self.exists(movie.url))
    }

    /// The staging folder can be written while the device is locked (a RAW pair from the Lock
    /// Screen camera); the share folder has complete protection; a recording can be finished once the
    /// screen has locked, and read back then where the person lets a save go on.
    @Test func eachFolderHasItsProtection() throws {
        #expect(TemporaryFiles.Folder.staging.protection == .completeUntilFirstUserAuthentication)
        #expect(TemporaryFiles.Folder.share.protection == .complete)
        #expect(TemporaryFiles.Folder.recording(readableWhileLocked: false).protection == .completeUnlessOpen)
        #expect(TemporaryFiles.Folder.recording(readableWhileLocked: true).protection == .completeUntilFirstUserAuthentication)
        let root = try Self.root()
        defer { try? FileManager.default.removeItem(at: root) }
        let files = TemporaryFiles(root: root)
        for folder in TemporaryFiles.Folder.allCases {
            _ = try files.reserve(in: folder, pathExtension: "dng")
            let attributes = try FileManager.default.attributesOfItem(atPath: files.url(of: folder).path)
            // The Simulator may not report a protection class; a device does.
            if let protection = attributes[.protectionKey] as? FileProtectionType {
                #expect(protection == folder.protection)
            }
        }
    }

    @Test func reservingCreatesTheFolderAndAFreshNameWithTheExtension() throws {
        let root = try Self.root()
        defer { try? FileManager.default.removeItem(at: root) }
        let files = TemporaryFiles(root: root)
        let first = try files.reserve(in: .share, pathExtension: "heic")
        let second = try files.reserve(in: .share, pathExtension: "heic")
        #expect(first != second)
        #expect(first.pathExtension == "heic")
        #expect(UUID(uuidString: first.deletingPathExtension().lastPathComponent) != nil)
        #expect(first.deletingLastPathComponent().standardizedFileURL == files.url(of: .share).standardizedFileURL)
        var isDirectory: ObjCBool = false
        #expect(FileManager.default.fileExists(atPath: files.url(of: .share).path, isDirectory: &isDirectory))
        #expect(isDirectory.boolValue)
        // The file itself is the caller's to write.
        #expect(!Self.exists(first))
        #expect(try Self.names(in: root) == ["NopeShare"])
    }

    @Test func reservingFailsWhenTheFolderCantBeCreated() {
        let files = TemporaryFiles(root: URL(fileURLWithPath: "/nonexistent-\(UUID().uuidString)"))
        #expect(throws: (any Error).self) { try files.reserve(in: .staging, pathExtension: "dng") }
    }

    @Test func releasingDeletesTheFileAndEndsItsReservation() throws {
        let root = try Self.root()
        defer { try? FileManager.default.removeItem(at: root) }
        let files = TemporaryFiles(root: root)
        let url = try files.reserve(in: .share, pathExtension: "jpg")
        try Self.write(url)
        files.release(url)
        #expect(!Self.exists(url))
        // Released: a file at the same place is no longer kept.
        try Self.write(url)
        files.empty(.share)
        #expect(!Self.exists(url))
        // Releasing a file that is already gone (Photos moved it) does nothing.
        files.release(url)
        #expect(files.leftovers().isEmpty)
    }

    // MARK: - Emptying and the sweep

    @Test func emptyingAFolderKeepsOnlyReservedFiles() throws {
        let root = try Self.root()
        defer { try? FileManager.default.removeItem(at: root) }
        let files = TemporaryFiles(root: root)
        let kept = try files.reserve(in: .share, pathExtension: "dng")
        try Self.write(kept)
        let share = files.url(of: .share)
        try Self.write(share.appending(path: "left.heic"))
        try FileManager.default.createDirectory(at: share.appending(path: "nested"), withIntermediateDirectories: true)
        try Self.write(share.appending(path: "nested/inner.jpg"))
        let staged = try files.reserve(in: .staging, pathExtension: "dng")
        try Self.write(staged)
        files.release(staged)
        let other = files.url(of: .staging).appending(path: "other.dng")
        try Self.write(other)

        files.empty(.share)

        #expect(files.leftovers() == [kept, other].sorted { $0.path < $1.path })
        // The folder itself stays, so a file being reserved in it can still be written.
        #expect(try Self.names(in: share) == [kept.lastPathComponent])
        files.release(kept)
        files.empty(.staging)
        #expect(files.leftovers().isEmpty)
    }

    @Test func emptyingAFolderThatDoesntExistDoesNothing() throws {
        let root = try Self.root()
        defer { try? FileManager.default.removeItem(at: root) }
        let files = TemporaryFiles(root: root)
        files.empty(.staging)
        files.sweep()
        #expect(try Self.names(in: root).isEmpty)
    }

    /// The sweep at launch: what an earlier run left in any folder, and the files 1.0.0
    /// staged in the temporary directory itself, are deleted; nothing else in the temporary
    /// directory is touched.
    @Test func theSweepEmptiesEveryFolderAndRemoves100sStagedFiles() throws {
        let root = try Self.root()
        defer { try? FileManager.default.removeItem(at: root) }
        let files = TemporaryFiles(root: root)
        for folder in TemporaryFiles.Folder.allCases {
            try FileManager.default.createDirectory(at: files.url(of: folder), withIntermediateDirectories: true)
            try Self.write(files.url(of: folder).appending(path: "\(UUID().uuidString).dng"))
        }
        let legacy = ["dng", "heic", "jpg"].map { root.appending(path: "\(UUID().uuidString).\($0)") }
        for url in legacy { try Self.write(url) }
        let others = [
            "viewfinder-still.png", "\(UUID().uuidString).png", "\(UUID().uuidString)", "photo.dng", "not-a-uuid.heic",
        ]
        for name in others { try Self.write(root.appending(path: name)) }
        try FileManager.default.createDirectory(at: root.appending(path: "\(UUID().uuidString).dng.d"), withIntermediateDirectories: true)
        // A folder with a 1.0.0 file's name is not a file 1.0.0 staged.
        try FileManager.default.createDirectory(at: root.appending(path: "\(UUID().uuidString).dng"), withIntermediateDirectories: true)

        files.sweep()

        #expect(files.leftovers().isEmpty)
        for url in legacy { #expect(!Self.exists(url)) }
        let remaining = try Self.names(in: root)
        // The app's four folders and the two folders made above.
        #expect(remaining.count == others.count + 6)
        for name in others { #expect(remaining.contains(name)) }
        #expect(remaining.contains("NopeStaging"))
        #expect(remaining.contains("NopeShare"))
        #expect(remaining.contains("NopeRecording") && remaining.contains("NopeRecordingWhileLocked"))
    }

    /// A recording that waits for the person's answer ("Keep This Video?") keeps its file through a sweep in
    /// the same run. If the app ends while it waits, the next launch deletes the file: it never stays
    /// unnoticed.
    @Test(arguments: [false, true])
    func aRecordingWaitingForAnAnswerIsGoneAfterTheAppEnded(readableWhileLocked: Bool) throws {
        let root = try Self.root()
        defer { try? FileManager.default.removeItem(at: root) }
        let running = TemporaryFiles(root: root)
        let held = try running.reserve(in: .recording(readableWhileLocked: readableWhileLocked), pathExtension: "mov")
        try Self.write(held)
        running.sweep()
        #expect(Self.exists(held))

        let nextLaunch = TemporaryFiles(root: root)
        nextLaunch.sweep()
        #expect(!Self.exists(held) && nextLaunch.leftovers().isEmpty)
    }

    @Test func only100sStagedFilesCountAsLegacy() throws {
        let root = try Self.root()
        defer { try? FileManager.default.removeItem(at: root) }
        let uuid = UUID().uuidString
        #expect(TemporaryFiles.legacyStagedExtensions == ["dng", "heic", "jpg"])
        for name in ["\(uuid).dng", "\(uuid).heic", "\(uuid).jpg", "\(uuid).png", uuid, "IMG_0001.dng"] {
            try Self.write(root.appending(path: name))
        }
        #expect(TemporaryFiles.isLegacyStagedFile(root.appending(path: "\(uuid).dng")))
        #expect(TemporaryFiles.isLegacyStagedFile(root.appending(path: "\(uuid).heic")))
        #expect(TemporaryFiles.isLegacyStagedFile(root.appending(path: "\(uuid).jpg")))
        #expect(!TemporaryFiles.isLegacyStagedFile(root.appending(path: "\(uuid).png")))
        #expect(!TemporaryFiles.isLegacyStagedFile(root.appending(path: uuid)))
        #expect(!TemporaryFiles.isLegacyStagedFile(root.appending(path: "IMG_0001.dng")))
        // Only a regular file: not a folder or a link with such a name, and not a missing file.
        let folder = root.appending(path: "\(UUID().uuidString).dng")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        #expect(!TemporaryFiles.isLegacyStagedFile(folder))
        let link = root.appending(path: "\(UUID().uuidString).heic")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: root.appending(path: "\(uuid).dng"))
        #expect(!TemporaryFiles.isLegacyStagedFile(link))
        #expect(!TemporaryFiles.isLegacyStagedFile(root.appending(path: "\(UUID().uuidString).jpg")))
    }

    /// The temporary directory is under `/private/var` on a device, and Foundation reports a file
    /// there as `/var/...` once it exists: a reserved file is kept however its path is spelled.
    @Test func aReservedFileIsKeptWhenTheRootIsSpelledThroughPrivate() throws {
        let root = URL(fileURLWithPath: "/private/tmp/LeftBehindTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let files = TemporaryFiles(root: root)
        let url = try files.reserve(in: .staging, pathExtension: "dng")
        try Self.write(url)
        files.sweep()
        files.empty(.staging)
        #expect(Self.exists(url), "a reserved file was swept")
        // Released through the other spelling of its path, it is deleted.
        let other = URL(fileURLWithPath: String(url.path.dropFirst("/private".count)))
        #expect(other.path.hasPrefix("/tmp/"))
        files.release(other)
        #expect(!Self.exists(url))
        #expect(files.reservedCount == 0)
    }

    /// Releasing a file that was never reserved deletes it only inside one of the folders.
    @Test func releasingAFileThatWasntReservedLeavesFilesOutsideTheFoldersAlone() throws {
        let root = try Self.root()
        defer { try? FileManager.default.removeItem(at: root) }
        let files = TemporaryFiles(root: root)
        let outside = root.appending(path: "keep.dng")
        try Self.write(outside)
        files.release(outside)
        #expect(Self.exists(outside))
        _ = try files.reserve(in: .share, pathExtension: "dng")
        let inside = files.url(of: .share).appending(path: "stray.dng")
        try Self.write(inside)
        files.release(inside)
        #expect(!Self.exists(inside))
        #expect(files.reservedCount == 1)
    }

    /// A save that starts while the sweep runs keeps its file: reserved files are never swept,
    /// and a folder is never deleted under a file being written.
    @Test func aSaveStartedDuringTheSweepKeepsItsFile() async throws {
        let root = try Self.root()
        defer { try? FileManager.default.removeItem(at: root) }
        let files = TemporaryFiles(root: root)
        let staging = ResourceStaging(files: files)
        let staged = try await withThrowingTaskGroup(of: URL?.self) { group in
            for index in 0..<40 {
                group.addTask { files.sweep(); return nil }
                group.addTask { try staging.stage(PhotoFile(format: .raw, data: Data([UInt8(index)]))) }
            }
            var staged: [URL] = []
            for try await url in group {
                if let url { staged.append(url) }
            }
            return staged
        }
        #expect(staged.count == 40)
        files.sweep()
        for url in staged {
            #expect(Self.exists(url), "a staged file was swept before its save ended")
        }
        staging.remove(staged)
        #expect(files.leftovers().isEmpty)
    }

    // MARK: - The staged file of a RAW pair

    @Test func stagesInTheStagingFolderWithTheFormatsExtensionAndRemovesAfterwards() throws {
        let root = try Self.root()
        defer { try? FileManager.default.removeItem(at: root) }
        let files = TemporaryFiles(root: root)
        let staging = ResourceStaging(files: files)
        #expect(staging.directory == files.url(of: .staging))
        let heif = try staging.stage(PhotoFile(format: .heif, data: Data([1, 2])))
        let jpeg = try staging.stage(PhotoFile(format: .jpeg, data: Data([3])))
        #expect(heif.pathExtension == "heic")
        #expect(jpeg.pathExtension == "jpg")
        #expect(heif.deletingLastPathComponent().standardizedFileURL == staging.directory.standardizedFileURL)
        #expect(try Data(contentsOf: heif) == Data([1, 2]))
        #expect(heif != jpeg)
        // Staged files survive a sweep until their save ends.
        files.sweep()
        #expect(Self.exists(heif) && Self.exists(jpeg))
        // A file Photos already moved is skipped.
        try FileManager.default.removeItem(at: jpeg)
        staging.remove([heif, jpeg])
        #expect(try Self.names(in: staging.directory).isEmpty)
    }

    @Test func stagingFailsWhenTheFolderCantBeCreated() {
        let staging = ResourceStaging(files: TemporaryFiles(root: URL(fileURLWithPath: "/nonexistent-\(UUID().uuidString)")))
        #expect(throws: (any Error).self) { try staging.stage(PhotoFile(format: .heif, data: Data([1]))) }
    }

    /// A write that fails after the name was reserved (here, the folder is read-only) ends that
    /// file's reservation: only the reservation made before it is left.
    @Test func aFailedWriteEndsTheReservation() throws {
        let root = try Self.root()
        defer { try? FileManager.default.removeItem(at: root) }
        let files = TemporaryFiles(root: root)
        let staging = ResourceStaging(files: files)
        // Make the staging folder read-only, so the write fails after the reservation.
        _ = try files.reserve(in: .staging, pathExtension: "dng")
        try FileManager.default.setAttributes([.posixPermissions: 0o500], ofItemAtPath: staging.directory.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: staging.directory.path) }
        #expect(throws: (any Error).self) { try staging.stage(PhotoFile(format: .heif, data: Data([1]))) }
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: staging.directory.path)
        #expect(files.reservedCount == 1)
        #expect(files.leftovers().isEmpty)
    }

    /// A staged file can be written and read while the device is locked (the Lock Screen
    /// camera, a save that ends after the screen locks): protected until the first unlock, not
    /// with complete protection.
    @Test func stagedFilesAreProtectedUntilTheFirstUnlock() throws {
        #expect(ResourceStaging.protection == .completeFileProtectionUntilFirstUserAuthentication)
        let root = try Self.root()
        defer { try? FileManager.default.removeItem(at: root) }
        let url = try ResourceStaging(files: TemporaryFiles(root: root)).stage(PhotoFile(format: .heif, data: Data([1])))
        let attributes = try FileManager.default.attributesOfItem(atPath: url.path)
        // The Simulator may not report a protection class; a device does.
        if let protection = attributes[.protectionKey] as? FileProtectionType {
            #expect(protection == .completeUntilFirstUserAuthentication)
        }
    }

    @Test func theDefaultFoldersAreTheApps() {
        #expect(ResourceStaging().files === TemporaryFiles.app)
        #expect(ResourceStaging().directory.path == FileManager.default.temporaryDirectory.appending(path: "NopeStaging").path)
    }
}
