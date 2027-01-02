import AVFoundation
@_spi(NopeInternals) import NopeCore
import os

// Hardware adapter: every call here needs a drive on a device, so this file is listed in
// scripts/coverage-exclusions.txt and verified on a device (docs/TESTING.md, "External drives").
// Decisions are made in tested files: ExternalDrive (which drive, and what its loss means),
// DriveFileName (the file's name), DriveAccess+AVFoundation (the access) and DriveConcern+AVFoundation
// (why a drive isn't recommended).

/// The external drives iOS lets a camera app record to (`AVExternalStorageDevice`).
///
/// Stability: stable since 1.3.
///
/// iOS chooses where a new file goes, or the files of one photo, in the drive's `DCIM` folder, and
/// gives the app access to those alone (`AVExternalStorageDevice.nextAvailableURLs(withPathExtensions:)`): the app can't
/// list or read anything else on the drive.
///
/// **Assumptions** (docs/TESTING.md, "External drives"): that iOS allows the file to be renamed in
/// its folder, and that a drive's `uuid` stays the same when it is connected again. A file that
/// can't be renamed keeps iOS's name, and the interface says so.
public final class SystemExternalStorage: ExternalStorage {
    /// The files handed out whose access hasn't ended, so each access ends exactly once.
    private let open = OSAllocatedUnfairLock(initialState: Set<URL>())

    /// The newest finished videos, for a good take's mark.
    private let finished = OSAllocatedUnfairLock(initialState: FinishedDriveFiles())

    /// Logs failures, never a drive's or a file's name.
    private let logger: Logger

    /// Creates the adapter. It asks for nothing.
    ///
    /// - Parameter brand: The app's brand; its `NopeBrand.logSubsystem` is the subsystem of the
    ///   failure log.
    public init(brand: NopeBrand) {
        logger = Logger(subsystem: brand.logSubsystem, category: "Drives")
    }

    /// Whether iOS supports recording to drives on this device.
    public var isSupported: Bool {
        AVExternalStorageDeviceDiscoverySession.isSupported
    }

    /// Follows the discovery session's list of drives.
    ///
    /// - Returns: A stream with a value for each change, until its reader stops.
    public func changes() -> AsyncStream<Void> {
        AsyncStream { continuation in
            guard let session = AVExternalStorageDeviceDiscoverySession.shared else { return continuation.finish() }
            let observation = OSAllocatedUnfairLock<NSKeyValueObservation?>(
                uncheckedState: session.observe(\.externalStorageDevices) { _, _ in _ = continuation.yield() })
            // The observation lives as long as the stream.
            continuation.onTermination = { _ in
                observation.withLockUnchecked { observation in
                    observation?.invalidate()
                    observation = nil
                }
            }
        }
    }

    /// Reads the access, without asking.
    public func access() async -> DriveAccess {
        DriveAccess(AVExternalStorageDevice.authorizationStatus)
    }

    /// Asks for access. Side effect: iOS shows its prompt the first time only.
    ///
    /// - Returns: The access afterwards.
    public func requestAccess() async -> DriveAccess {
        _ = await AVExternalStorageDevice.requestAccess()
        return await access()
    }

    /// Reads the connected drives.
    ///
    /// - Returns: The drives; none without access, so that a drive the app can't write to is never
    ///   offered.
    public func drives() async -> [ExternalDrive] {
        guard await access() == .allowed else { return [] }
        return Self.devices().map { id, device in
            ExternalDrive(
                id: id, name: device.displayName ?? "", freeBytes: Int64(device.freeSize),
                isRecommended: !device.isNotRecommendedForCaptureUse, concerns: Self.concerns(of: device))
        }
    }

    /// The system's reasons for not recommending a drive; none before iOS 27, which doesn't name
    /// them.
    private static func concerns(of device: AVExternalStorageDevice) -> Set<DriveConcern> {
        guard #available(iOS 27.0, *) else { return [] }
        return Set(device.reasonsNotRecommendedForCaptureUse.compactMap { DriveConcern($0) })
    }

    /// Asks iOS for the next file on a drive and starts the access to it.
    ///
    /// - Parameter driveID: The drive.
    /// - Returns: Where to write.
    /// - Throws: `RecordingError.driveNotConnected` when the drive is gone or access was taken
    ///   back, or `RecordingError.startFailed` when iOS gives no file.
    public func newFile(on driveID: String) async throws(RecordingError) -> URL {
        try await newFiles(on: driveID, extensions: ["mov"])[0]
    }

    /// Asks iOS for the next files with one name on a drive and starts the access to each.
    ///
    /// - Parameters:
    ///   - driveID: The drive.
    ///   - extensions: Each file's extension.
    /// - Returns: Where to write, in the order of `extensions`.
    /// - Throws: `RecordingError.driveNotConnected` when the drive is gone or access was taken
    ///   back, or `RecordingError.startFailed` when iOS doesn't give every file.
    public func newFiles(on driveID: String, extensions: [String]) async throws(RecordingError) -> [URL] {
        guard await access() == .allowed, let device = Self.devices().first(where: { $0.id == driveID })?.device else {
            throw .driveNotConnected
        }
        // "each element has a different path extension", in the order asked for
        // (https://developer.apple.com/documentation/avfoundation/avexternalstoragedevice/nextavailableurls(withpathextensions:)).
        let files = (try? device.nextAvailableURLs(withPathExtensions: extensions)) ?? []
        let opened = files.filter { $0.startAccessingSecurityScopedResource() }
        open.withLock { $0.formUnion(opened) }
        guard !extensions.isEmpty, opened.map({ $0.pathExtension.lowercased() }) == extensions else {
            for file in opened { leave(file) }
            logger.error("Drives: iOS gave no file to write")
            throw .startFailed
        }
        return opened
    }

    /// Renames the finished file and ends the access to it.
    ///
    /// - Parameters:
    ///   - file: The file.
    ///   - name: The name wanted, without an extension.
    /// - Returns: The name the file has.
    public func finish(_ file: URL, named name: String) async -> String {
        defer { leave(file) }
        let fileName = DriveFileName.rename(file, to: name)
        finished.withLock { $0.add(file, named: fileName) }
        return fileName
    }

    /// Renames finished videos, with the app's access to the places iOS gave for them started again for
    /// that time.
    ///
    /// **Assumption** (docs/TESTING.md, "External drives"): that the access also covers the name the file
    /// was given since, as it does for the first renaming.
    ///
    /// - Parameters:
    ///   - suffix: The text to add.
    ///   - fileNames: The files' names.
    ///   - driveID: The drive.
    /// - Returns: The new names.
    /// - Throws: `RecordingError.driveNotConnected`, or `RecordingError.saveFailed` when a file isn't there
    ///   or iOS refuses.
    public func append(
        _ suffix: String, toNamesOf fileNames: [String], on driveID: String
    ) async throws(RecordingError) -> [String] {
        guard await drives().contains(where: { $0.id == driveID }) else { throw .driveNotConnected }
        guard let files = finished.withLock({ $0.files(named: fileNames) }) else { throw .saveFailed }
        let opened = files.filter { $0.granted.startAccessingSecurityScopedResource() }
        defer { for file in opened { file.granted.stopAccessingSecurityScopedResource() } }
        guard opened.count == files.count, let names = DriveFileName.append(suffix, to: files.map(\.current)) else {
            logger.error("Drives: a finished video couldn't be renamed")
            throw .saveFailed
        }
        finished.withLock { finished in
            for (file, name) in zip(files, names) { finished.add(file.granted, named: name) }
        }
        return names
    }

    /// Renames a photo's finished files and ends the access to them.
    ///
    /// - Parameters:
    ///   - files: The files.
    ///   - name: The name wanted, without an extension.
    /// - Returns: The names the files have.
    public func finish(_ files: [URL], named name: String) async -> [String] {
        defer { for file in files { leave(file) } }
        return DriveFileName.rename(files, to: name)
    }

    /// Deletes a file the app made and ends the access to it.
    ///
    /// - Parameter file: The file.
    public func discard(_ file: URL) {
        guard open.withLock({ $0.contains(file) }) else { return }
        try? FileManager.default.removeItem(at: file)
        leave(file)
    }

    /// Ends the access to a file.
    ///
    /// - Parameter file: The file.
    public func leave(_ file: URL) {
        if open.withLock({ $0.remove(file) }) != nil { file.stopAccessingSecurityScopedResource() }
    }

    /// The connected drives with their identifiers. A drive without any identifier can't be chosen
    /// again, so it is left out.
    private static func devices() -> [(id: String, device: AVExternalStorageDevice)] {
        (AVExternalStorageDeviceDiscoverySession.shared?.externalStorageDevices ?? []).compactMap { device in
            guard device.isConnected, let id = device.uuid?.uuidString ?? device.displayName else { return nil }
            return (id, device)
        }
    }
}
