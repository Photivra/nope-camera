import Foundation
import Observation

/// An external drive that is connected to the device and can take recordings and photos (issue
/// #251).
///
/// Stability: stable since 1.3.
public struct ExternalDrive: Equatable, Identifiable, Sendable {
    /// The longest name kept, in characters.
    static let maximumNameLength = 60

    /// The drive's identifier, the same each time it is connected. ``VideoSettings/driveID`` stores
    /// it. It stays on the device and is never written into a file.
    public let id: String

    /// The drive's name for the interface, empty when it has none. It is text from outside the app,
    /// so control characters are left out and a very long name is cut.
    public let name: String

    /// The free space, in bytes, or `nil` when the system can't say.
    public let freeBytes: Int64?

    /// Whether the system finds the drive suitable for recording. An interface says so when it
    /// doesn't; the person may still use it.
    public let isRecommended: Bool

    /// Why the system doesn't recommend the drive, empty when it gives no reason: iOS names its
    /// reasons from iOS 27 on, so a drive that isn't recommended can have none.
    public let concerns: Set<DriveConcern>

    /// The one reason an interface with room for a single line shows: the first of ``concerns`` in
    /// the order of ``DriveConcern``'s cases, or `nil` when the system gave none.
    public var mainConcern: DriveConcern? {
        DriveConcern.allCases.first { concerns.contains($0) }
    }

    /// Describes a drive.
    ///
    /// - Parameters:
    ///   - id: The identifier.
    ///   - name: The name as the system gives it.
    ///   - freeBytes: The free space in bytes; a negative number counts as unknown.
    ///   - isRecommended: Whether the system finds it suitable for recording.
    ///   - concerns: The system's reasons when it doesn't; none when it gives none.
    public init(
        id: String, name: String, freeBytes: Int64?, isRecommended: Bool = true, concerns: Set<DriveConcern> = []
    ) {
        self.id = id
        let shown = name.components(separatedBy: CharacterSet.controlCharacters.union(.newlines)).joined()
        self.name = String(shown.trimmingCharacters(in: .whitespaces).prefix(Self.maximumNameLength))
        self.freeBytes = freeBytes.flatMap { $0 < 0 ? nil : $0 }
        self.isRecommended = isRecommended
        self.concerns = concerns
    }
}

/// A reason the system gives for not recommending a drive for recording (issue #251). Apple lists
/// what it asks of a drive in "About Apple ProRes on iPhone" (https://support.apple.com/109041).
///
/// The cases are in the order an interface shows them when it has room for one: what the person
/// can change about the drive itself comes first.
///
/// Stability: stable since 1.3.
public enum DriveConcern: Equatable, Hashable, Sendable, CaseIterable {
    /// The drive is encrypted.
    case encrypted
    /// The drive's file system isn't one the system supports for recording.
    case unsupportedFormat
    /// The system finds that the drive writes too slowly.
    case slow
    /// The system couldn't tell how fast the drive writes.
    case speedUnknown
}

/// Whether the app may write to external drives.
///
/// Stability: stable since 1.3.
public enum DriveAccess: Equatable, Sendable, CaseIterable {
    /// The person hasn't been asked yet.
    case notDetermined
    /// The person declined, or a restriction doesn't allow it. Only iOS Settings can change it.
    case denied
    /// Allowed.
    case allowed
}

/// The external drives of a device, and the files the app makes on them.
///
/// Stability: stable since 1.3.
///
/// `NopeCapture`'s `SystemExternalStorage` implements it. An app without one, and a device that
/// can't record to a drive, offer none.
///
/// Every file from ``newFile(on:)`` and ``newFiles(on:extensions:)`` ends with one of the two
/// `finish` functions, which keep it, ``discard(_:)``, which deletes it, and ``leave(_:)``, for one on
/// a drive that is gone.
public protocol ExternalStorage: Sendable {
    /// Whether this device can record to a drive at all.
    var isSupported: Bool { get }

    /// Starts following the drives.
    ///
    /// - Returns: A stream that sends a value each time a drive is connected or disconnected, until
    ///   its reader stops. Only the newest stream has to send.
    func changes() -> AsyncStream<Void>

    /// The access now, without asking.
    ///
    /// - Returns: The access.
    func access() async -> DriveAccess

    /// Asks for access if the person hasn't been asked yet. Side effect: may show the system prompt.
    ///
    /// - Returns: The access afterwards.
    func requestAccess() async -> DriveAccess

    /// Reads the connected drives and their free space.
    ///
    /// - Returns: The drives; none without access.
    func drives() async -> [ExternalDrive]

    /// Chooses the place of a new movie file on a drive and starts the app's access to it. The file
    /// itself isn't made.
    ///
    /// - Parameter driveID: The drive (``ExternalDrive/id``).
    /// - Returns: Where to write.
    /// - Throws: ``RecordingError/driveNotConnected``, or ``RecordingError/startFailed`` when the
    ///   drive refuses.
    func newFile(on driveID: String) async throws(RecordingError) -> URL

    /// Keeps a finished file, renames it where the system allows that, and ends the app's access.
    ///
    /// - Parameters:
    ///   - file: The file, from ``newFile(on:)``.
    ///   - name: The name wanted, without an extension. A number is added while a file has it.
    /// - Returns: The name the file has now, with its extension: the system's own when it refused
    ///   the one wanted.
    func finish(_ file: URL, named name: String) async -> String

    /// Chooses the places of one photo's files on a drive, which share one name, and starts the
    /// app's access to them. The files themselves aren't made.
    ///
    /// - Parameters:
    ///   - driveID: The drive (``ExternalDrive/id``).
    ///   - extensions: Each file's extension, all different, such as `dng` and `heic`.
    /// - Returns: Where to write, in the order of `extensions`.
    /// - Throws: ``RecordingError/driveNotConnected``, or ``RecordingError/startFailed`` when the
    ///   drive refuses.
    func newFiles(on driveID: String, extensions: [String]) async throws(RecordingError) -> [URL]

    /// Keeps the finished files of one photo, gives them one new name where the system allows that,
    /// and ends the app's access.
    ///
    /// - Parameters:
    ///   - files: The files, from ``newFiles(on:extensions:)``.
    ///   - name: The name wanted, without an extension. A number is added while a file has it.
    /// - Returns: The names the files have now, with their extensions: the system's own when it
    ///   refused the one wanted.
    func finish(_ files: [URL], named name: String) async -> [String]

    /// Adds a text to the names of the newest video files the app finished on a drive, before their
    /// extensions: `Kitchen_T3.mov` becomes `Kitchen_T3_G.mov`. What the files hold isn't touched.
    ///
    /// Only for files from ``finish(_:named:)-(URL,_)`` since the app was opened: at least those of the
    /// newest recording, which are at most two.
    ///
    /// - Parameters:
    ///   - suffix: The text.
    ///   - fileNames: The names the files have, with their extensions.
    ///   - driveID: The drive (``ExternalDrive/id``).
    /// - Returns: The files' new names, in the order of `fileNames`. A number is added while a file has
    ///   the name.
    /// - Throws: ``RecordingError/driveNotConnected``, or ``RecordingError/saveFailed`` when a file isn't
    ///   there or can't be renamed. Every file then has the name it had.
    func append(_ suffix: String, toNamesOf fileNames: [String], on driveID: String) async throws(RecordingError) -> [String]

    /// Deletes a file if it is there, and ends the app's access. Does nothing for a file that was
    /// finished or discarded before.
    ///
    /// - Parameter file: The file, from ``newFile(on:)`` or ``newFiles(on:extensions:)``.
    func discard(_ file: URL)

    /// Ends the app's access to a file and touches nothing on the drive.
    ///
    /// - Parameter file: The file, from ``newFile(on:)`` or ``newFiles(on:extensions:)``.
    func leave(_ file: URL)
}

/// Where recordings are written now: Settings › Video › Save To, with the drives there are.
///
/// Stability: stable since 1.3.
public enum RecordingPlace: Equatable, Sendable {
    /// The device, and from there Photos.
    case device
    /// A connected drive. The recording is only on the drive (decision V7).
    case drive(ExternalDrive)
    /// The chosen drive isn't connected, or the app may not use drives. Until it is, recordings are
    /// written to the device, and from there Photos, as photos are
    /// (``PhotoDriveProblem/notConnected``; the maintainer's decision of 2026-12-29), and an
    /// interface says so. A format that needs a drive isn't recorded meanwhile: ``VideoPlan`` goes
    /// to another, and back when the drive is connected again.
    case missingDrive

    /// The drive, or `nil`.
    public var drive: ExternalDrive? {
        if case .drive(let drive) = self { drive } else { nil }
    }

    /// Whether recordings are written to the device, and from there Photos: no drive is chosen, or
    /// the chosen one is missing.
    public var isOnDevice: Bool {
        drive == nil
    }
}

/// Where a finished recording is to be kept.
///
/// Stability: stable since 1.3.
public enum RecordingDestination: Equatable, Sendable {
    /// Photos.
    case photos
    /// The drive it was recorded to. `clipName` is the person's name for it by scene and take,
    /// without an extension, or `nil` for a name by date and time.
    case drive(ExternalDrive, clipName: String?)
}

/// Where a recording was saved.
///
/// Stability: stable since 1.3.
public enum SavedRecordingPlace: Equatable, Sendable {
    /// Photos.
    case photos
    /// An external drive, with the name the file has there, and the name by scene and take it
    /// was to have, or `nil`.
    case drive(ExternalDrive, fileName: String, clipName: String?)

    /// The drive, or `nil`.
    public var drive: ExternalDrive? {
        if case .drive(let drive, _, _) = self { drive } else { nil }
    }

    /// The name the file has on a drive, with its extension, or `nil` in Photos.
    var fileName: String? {
        if case .drive(_, let fileName, _) = self { fileName } else { nil }
    }

    /// The clip name the file on a drive has, or `nil` when it has another or none was asked for.
    ///
    /// A number the drive needed added still counts: `Kitchen_T3 2.mov` is `Kitchen_T3`.
    public var savedClipName: String? {
        guard case .drive(_, let fileName, let clipName?) = self else { return nil }
        let name = (fileName as NSString).deletingPathExtension
        return name == clipName || name.hasPrefix("\(clipName) ") ? clipName : nil
    }

    /// Whether the person's clip name couldn't be used. An interface says so, with the file's name.
    public var isMissingClipName: Bool {
        guard case .drive(_, _, .some) = self else { return false }
        return savedClipName == nil
    }
}

/// The external drives, for Settings and for the camera.
///
/// Stability: stable since 1.3.
///
/// ``VideoModel/drives`` owns one. An interface reads it and runs ``CameraModel/observeDrives()``
/// for as long as the camera screen is visible; only the camera model changes it.
@MainActor
@Observable
public final class ExternalDrivesModel {
    /// Whether this device can record to a drive. An interface shows nothing about drives
    /// otherwise.
    public internal(set) var isSupported = false

    /// The access, as last read.
    public internal(set) var access = DriveAccess.notDetermined

    /// The connected drives, as last read.
    public internal(set) var connected: [ExternalDrive] = []

    /// Whether the drives were read since the app started: before that, no drive counts as missing
    /// for photos (``CameraModel/photoDriveProblem``).
    var haveBeenRead = false

    /// Creates the model without drives.
    init() {}

    /// Where recordings are written with some settings.
    ///
    /// On a device that can't record to a drive, a drive in the settings (from a preset) counts as
    /// the device: there is no setting there to change it with.
    ///
    /// - Parameter settings: The person's settings.
    /// - Returns: The place.
    public func place(for settings: VideoSettings) -> RecordingPlace {
        guard isSupported, let id = settings.driveID else { return .device }
        return connected.first { $0.id == id }.map(RecordingPlace.drive) ?? .missingDrive
    }
}

extension VideoModel {
    /// Where the recording in progress is written, or where the next one will be.
    public var place: RecordingPlace {
        state.isActive || state == .saving ? recordingPlace : drives.place(for: settings)
    }

    /// Reads the drives again, with their free space.
    func readDrives() async {
        guard drives.isSupported, let storage else { return }
        drives.access = await storage.access()
        drives.connected = await storage.drives()
        drives.haveBeenRead = true
    }

    /// Whether the drive being recorded to is gone, by the drives as last read.
    var hasLostDrive: Bool {
        guard let drive = recordingPlace.drive else { return false }
        return !drives.connected.contains { $0.id == drive.id }
    }

    /// Chooses the files of the recording that starts, and notes where they go.
    ///
    /// A chosen drive that is missing gives the camera's own files, and the recording goes to Photos
    /// (``RecordingPlace/missingDrive``; the maintainer's decision of 2026-12-29). Only while the
    /// camera still runs in a format that needs a drive, because the drive left a moment ago,
    /// nothing is recorded: the camera then changes to a format the device can hold
    /// (``CameraModel/drivesDidChange()``), and the next press records.
    ///
    /// - Parameters:
    ///   - count: How many it makes: two while the unmodified recording is made beside the one
    ///     with the picture style.
    ///   - needsDrive: Whether the format the camera runs in can only be written to a drive
    ///     (``VideoFormatOption/StorageNeed/externalDrive``).
    /// - Returns: The files on the drive, or none for files of the camera's own.
    /// - Throws: ``RecordingError/driveNotConnected`` for a format that needs the missing drive, or
    ///   ``RecordingError/startFailed``.
    func newRecordingFiles(_ count: Int, needsDrive: Bool) async throws(RecordingError) -> [URL] {
        recordingPlace = .device
        destination = .photos
        driveFiles = []
        guard drives.isSupported, settings.driveID != nil, let storage else { return [] }
        // The names and the drive are the person's at the start, whatever changes meanwhile.
        let settings = settings
        await readDrives()
        guard let drive = drives.place(for: settings).drive else {
            guard !needsDrive else { throw .driveNotConnected }
            // An interface goes on saying that the drive is missing while this one is recorded.
            recordingPlace = .missingDrive
            return []
        }
        // Kept one by one, so a first file is discarded when there is no second.
        for _ in 0..<count { driveFiles.append(try await storage.newFile(on: drive.id)) }
        recordingPlace = .drive(drive)
        destination = .drive(drive, clipName: settings.namesClips ? options?.clipNames.name(for: settings) : nil)
        return driveFiles
    }

    /// What an error means for a recording on a drive: a drive that is gone or full is said as
    /// such.
    ///
    /// - Parameters:
    ///   - error: The camera's or the saver's error.
    ///   - hasStarted: Whether anything was recorded.
    /// - Returns: The error to show.
    func driveError(_ error: RecordingError, hasStarted: Bool) -> RecordingError {
        guard recordingPlace.drive != nil else { return error }
        if hasLostDrive { return hasStarted ? .driveDisconnected : .driveNotConnected }
        return error == .storageFull ? .driveFull : error
    }

    /// Deletes the drive's files of a recording that left nothing to keep. A drive that is gone keeps
    /// what it has, also when it is connected again at once: it may be all there is.
    func discardDriveFiles() {
        guard !driveFiles.isEmpty, let storage else { return }
        let files = driveFiles
        driveFiles = []
        guard !hasLostDrive else {
            for file in files { storage.leave(file) }
            return
        }
        // Off the main actor: deleting a large file on a slow drive takes time.
        Task.detached { for file in files { storage.discard(file) } }
    }
}

/// The mark of a good take on the newest recording (``VideoModel/goodTake``).
///
/// Stability: stable since 1.3.
public enum GoodTakeMark: Equatable, Sendable, CaseIterable {
    /// The recording can be marked.
    case offered
    /// Its file is being renamed.
    case marking
    /// Marked: its name on the drive ends with ``ClipNamePattern/goodTakeSuffix``.
    case marked
    /// Not marked, because the drive isn't connected. Nothing changed, and it can be tried again.
    case driveNotConnected
    /// Not marked, because the file couldn't be renamed. Nothing changed.
    case failed

    /// Whether ``VideoIntent/markGoodTake`` does something now.
    public var canMark: Bool {
        switch self {
        case .offered, .driveNotConnected: true
        case .marking, .marked, .failed: false
        }
    }
}

extension VideoModel {
    /// Whether a recording can be marked as a good take: it is on a drive under the person's clip name,
    /// so the drive lets the app rename it.
    ///
    /// - Parameter recording: The recording.
    /// - Returns: ``GoodTakeMark/offered``, or `nil`.
    func goodTakeOffer(for recording: SavedRecording) -> GoodTakeMark? {
        guard recording.place.savedClipName != nil, storage != nil, options?.clipNames.goodTakeSuffix.isEmpty == false
        else { return nil }
        return .offered
    }

    /// Marks the newest recording as a good take, by its file's name on the drive only. The unmodified
    /// file beside it is the same take, so it is marked too.
    ///
    /// Privacy rule (docs/PRIVACY.md, "Videos"): the mark is never written inside the file.
    ///
    /// - Returns: The recording before and after, or `nil` when it wasn't marked.
    func markGoodTake() async -> (old: SavedRecording, new: SavedRecording)? {
        guard case .saved(let recording) = state, goodTake?.canMark == true, let storage,
            let suffix = options?.clipNames.goodTakeSuffix, case .drive(let drive, let fileName, _) = recording.place
        else { return nil }
        goodTake = .marking
        var marked: SavedRecording?
        let result: GoodTakeMark
        do throws(RecordingError) {
            let names = try await storage.append(
                suffix, toNamesOf: [fileName] + [recording.unmodifiedFileName].compactMap(\.self), on: drive.id)
            marked = recording.renamed(names)
            result = .marked
        } catch {
            result = error == .driveNotConnected ? .driveNotConnected : .failed
        }
        // The message may have been closed, or another recording started, meanwhile.
        if goodTake == .marking, state == .saved(recording) { goodTake = result }
        return marked.map { (recording, $0) }
    }
}

extension CameraModel {
    /// Follows drives being connected and disconnected until their stream ends. Run it for as long
    /// as the camera screen is visible, beside ``observeEvents()``.
    ///
    /// Side effects: a recording to a drive that is gone stops, and the camera changes to what can
    /// be recorded with the drives there are.
    public func observeDrives() async {
        guard video.drives.isSupported, let storage = video.storage else { return }
        await drivesDidChange()
        for await _ in storage.changes() { await drivesDidChange() }
    }

    /// Applies a change of the drives.
    func drivesDidChange() async {
        await video.readDrives()
        // A drive that was connected again, or another one, may take the next photo.
        lastPhotoDriveProblem = nil
        if video.state.isActive, video.hasLostDrive { await video.requestStop(.driveDisconnected) }
        await applyWaitingVideoChanges()
    }

    /// Asks for access to drives if the person hasn't been asked, and reads them. Only ever for
    /// the person's own tap in Settings (docs/design/release-1.3-ux.md, section 5).
    func findDrives() async {
        guard video.drives.isSupported, let storage = video.storage else { return }
        if await storage.access() == .notDetermined { _ = await storage.requestAccess() }
        await drivesDidChange()
    }
}
