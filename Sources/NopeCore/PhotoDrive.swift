import Foundation

/// Where a photo was saved.
///
/// Stability: stable since 1.3.
public enum PhotoPlace: Equatable, Sendable {
    /// Photos, as the person chose.
    case photos
    /// An external drive, and only there (the maintainer's decision of 2026-12-26).
    case drive(ExternalDrive)
    /// Photos, because the drive the person chose couldn't take the photo. An interface says so.
    case photosInstead(PhotoDriveProblem)

    /// The drive, or `nil`.
    public var drive: ExternalDrive? {
        if case .drive(let drive) = self { drive } else { nil }
    }
}

/// Why photos meant for a drive are saved to Photos.
///
/// Stability: stable since 1.3.
public enum PhotoDriveProblem: Error, Equatable, Sendable, CaseIterable {
    /// The drive isn't connected.
    case notConnected
    /// The app may not write to drives.
    case accessDenied
    /// The photo doesn't fit on the drive.
    case full
    /// The drive refused the files, or writing them failed.
    case failed

    /// What a failed write means.
    ///
    /// - Parameter error: The file system's error.
    init(writing error: any Error) {
        let isFull = (error as? CocoaError)?.code == .fileWriteOutOfSpace || (error as? POSIXError)?.code == .ENOSPC
        self = isFull ? .full : .failed
    }
}

extension ExternalDrive {
    /// Whether files of this size fit. `true` when the free space is unknown: the write then tells.
    ///
    /// - Parameter bytes: The files' size.
    func fits(bytes: Int64) -> Bool {
        freeBytes.map { $0 >= bytes } ?? true
    }
}

/// Writes one photo's finished files to an external drive: all of them, or none.
struct PhotoDriveWriter {
    /// The drives.
    let storage: any ExternalStorage

    /// Creates a writer.
    ///
    /// - Parameter storage: The drives.
    init(storage: any ExternalStorage) {
        self.storage = storage
    }

    /// Writes the files, and gives them their name once every one is complete on the drive.
    ///
    /// Privacy: the files go from memory to the drive and nowhere else; what was written of a photo
    /// that fails is deleted. Access is never asked for here: only the person's tap in Settings does
    /// (``CameraModel/findDrives()``).
    ///
    /// - Parameters:
    ///   - groups: The files that share a name; those of a later group get a number added.
    ///   - name: The name, without an extension.
    ///   - driveID: The drive.
    /// - Returns: The drive.
    /// - Throws: Why the drive can't take the photo.
    func save(
        _ groups: [[PhotoFile]], named name: String, on driveID: String
    ) async throws(PhotoDriveProblem) -> ExternalDrive {
        guard await storage.access() == .allowed else { throw .accessDenied }
        guard let drive = await connected(driveID) else { throw .notConnected }
        let groups = groups.filter { !$0.isEmpty }
        guard drive.fits(bytes: groups.joined().reduce(0) { $0 + Int64($1.data.count) }) else { throw .full }
        var written: [[URL]] = []
        do {
            for group in groups {
                let places = try await storage.newFiles(
                    on: driveID, extensions: group.map { ExportFileName.pathExtension(for: $0.format) })
                written.append(places)
                for (file, place) in zip(group, places) { try Self.write(file.data, to: place) }
            }
        } catch {
            for place in written.joined() { storage.discard(place) }
            // A drive pulled out meanwhile is why the write failed.
            guard await connected(driveID) != nil else { throw .notConnected }
            throw PhotoDriveProblem(writing: error)
        }
        for places in written { _ = await storage.finish(places, named: name) }
        return drive
    }

    /// The drive, if it is connected now.
    ///
    /// - Parameter driveID: The drive's identifier.
    private func connected(_ driveID: String) async -> ExternalDrive? {
        await storage.drives().first { $0.id == driveID }
    }

    /// Writes a new file and waits until the drive has it, so that a photo is never called saved
    /// while its bytes are only in the device's cache (`FileHandle.synchronize()`).
    ///
    /// - Parameters:
    ///   - data: The file's bytes.
    ///   - place: Where to write. A file that is there already is an error, never replaced.
    static func write(_ data: Data, to place: URL) throws {
        try data.write(to: place, options: .withoutOverwriting)
        let handle = try FileHandle(forWritingTo: place)
        defer { try? handle.close() }
        try handle.synchronize()
    }
}

extension CameraModel {
    /// The connected drive the next photo is saved to, or `nil` when photos go to Photos: none is
    /// chosen, this device or app saves to none, or the chosen one isn't connected.
    ///
    /// Stability: stable since 1.3.
    public var photoDrive: ExternalDrive? {
        guard let id = chosenPhotoDriveID else { return nil }
        return video.drives.connected.first { $0.id == id }
    }

    /// Why photos meant for the chosen drive are saved to Photos, or `nil` while there is nothing to
    /// say. An interface says it for as long as it holds, since the person expects the photos on the
    /// drive.
    ///
    /// It is known before a photo is taken when the drive is missing or not allowed. After a photo
    /// the drive had no room for or couldn't take, it stays until
    /// one is saved there, the drives change or another place is chosen. In Video only such a photo,
    /// taken while recording, gives a value: the recording's own place is ``VideoModel/place``.
    ///
    /// Stability: stable since 1.3.
    public var photoDriveProblem: PhotoDriveProblem? {
        guard chosenPhotoDriveID != nil else { return nil }
        guard !video.isOn, video.drives.haveBeenRead else { return lastPhotoDriveProblem }
        guard photoDrive == nil else { return lastPhotoDriveProblem }
        return video.drives.access == .allowed ? .notConnected : .accessDenied
    }

    /// The chosen drive, where this device and app save to drives.
    private var chosenPhotoDriveID: String? {
        video.drives.isSupported ? saveSettings.photoDriveID : nil
    }

    /// Notes where a photo was saved, and reads the drive's free space again after one that was
    /// meant for it.
    ///
    /// - Parameter photo: The saved photo.
    func notePlace(of photo: SavedPhoto) {
        switch photo.place {
        case .photos: return
        case .drive: lastPhotoDriveProblem = nil
        case .photosInstead(let problem): lastPhotoDriveProblem = problem
        }
        Task { await video.readDrives() }
    }
}
