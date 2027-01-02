import Foundation
import Testing

@testable @_spi(NopeInternals) import NopeCore

/// Recording to an external drive (issue #251): which drive, what the camera can record on it, and
/// what happens when it is missing, full or pulled out.
@Suite(.timeLimit(.minutes(1)))
@MainActor
struct ExternalDriveTests {
    nonisolated static let drive = ExternalDrive(id: "ssd", name: "T7", freeBytes: 1_000_000_000_000)
    nonisolated static let other = ExternalDrive(id: "stick", name: "Stick", freeBytes: nil, isRecommended: false)

    /// A wide lens whose ProRes needs a drive.
    static let recordable = VideoCapabilities(options: [
        "wide": [VideoFixture.option(.appleLogProRes, storage: .externalDrive), VideoFixture.option(.standard)]
    ])

    /// Settings that record to a drive.
    static func settings(_ id: String? = drive.id, clip: String? = nil) -> VideoSettings {
        var settings = VideoSettings.neutral
        settings.driveID = id
        settings.namesClips = clip != nil
        settings.clipScene = clip ?? ""
        return settings
    }

    /// A camera in Video with these drives, recording to the first.
    static func camera(
        _ storage: SimulatedExternalStorage?, backend: ScriptedVideoBackend = ScriptedVideoBackend(recordable: recordable),
        saver: any RecordingSaving = FakeRecordingSaver(), settings: VideoSettings = settings()
    ) async -> (CameraModel, Task<Void, Never>) {
        let model = VideoModelTests.model(backend, saver: saver)
        model.video.storage = storage
        await model.send(.video(.setSettings(settings)))
        await model.send(.start)
        await model.send(.video(.setMode(.video)))
        let events = Task {
            async let camera: Void = model.observeEvents()
            await model.observeDrives()
            await camera
        }
        return (model, events)
    }

    // MARK: - Values

    @Test func aDrivesNameIsMadeSafeToShow() {
        #expect(ExternalDrive(id: "a", name: " My\u{0}\n Drive ", freeBytes: 5).name == "My Drive")
        #expect(ExternalDrive(id: "a", name: String(repeating: "x", count: 500), freeBytes: 5).name.count == 60)
        #expect(ExternalDrive(id: "a", name: "", freeBytes: -1).freeBytes == nil, "the system couldn't say")
        #expect(ExternalDrive(id: "a", name: "", freeBytes: 0).freeBytes == 0)
    }

    /// iOS names its reasons from iOS 27 on, so a drive that isn't recommended can have none.
    @Test func aDriveHasTheSystemsReasonsAndShowsTheFirst() {
        #expect(Self.other.concerns.isEmpty)
        #expect(Self.other.mainConcern == nil)
        #expect(DriveConcern.allCases == [.encrypted, .unsupportedFormat, .slow, .speedUnknown], "the order shown")
        for concern in DriveConcern.allCases {
            let drive = ExternalDrive(id: "a", name: "", freeBytes: nil, isRecommended: false, concerns: [concern])
            #expect(drive.concerns == [concern])
            #expect(drive.mainConcern == concern)
        }
        let both = ExternalDrive(id: "a", name: "", freeBytes: nil, isRecommended: false, concerns: [.slow, .encrypted])
        #expect(both.mainConcern == .encrypted, "what the person can change about the drive comes first")
        #expect(both != Self.other)
    }

    @Test func thePlaceIsTheChosenDriveOrNothing() {
        let drives = ExternalDrivesModel()
        #expect(drives.place(for: Self.settings()) == .device, "a preset's drive on a device without drives")
        drives.isSupported = true
        #expect(drives.place(for: Self.settings(nil)) == .device)
        #expect(drives.place(for: Self.settings()) == .missingDrive)
        drives.connected = [Self.other, Self.drive]
        #expect(drives.place(for: Self.settings()) == .drive(Self.drive))
        #expect(RecordingPlace.missingDrive.drive == nil)
    }

    @Test func aSavedPlaceKnowsWhetherTheClipNameWasUsed() {
        let place = { SavedRecordingPlace.drive(Self.drive, fileName: $0, clipName: $1) }
        #expect(place("Kitchen_T1.mov", "Kitchen_T1").savedClipName == "Kitchen_T1")
        #expect(place("Kitchen_T1 2.mov", "Kitchen_T1").savedClipName == "Kitchen_T1")
        #expect(place("Kitchen_T12.mov", "Kitchen_T1").isMissingClipName)
        #expect(!place("Kitchen_T1.mov", "Kitchen_T1").isMissingClipName)
        #expect(!place("IMG_0001.MOV", nil).isMissingClipName && place("IMG_0001.MOV", nil).savedClipName == nil)
        #expect(!SavedRecordingPlace.photos.isMissingClipName && SavedRecordingPlace.photos.savedClipName == nil)
        #expect(SavedRecordingPlace.photos.drive == nil && place("a", nil).drive == Self.drive)
    }

    /// The next take follows only the clip that was saved under its name.
    @Test func theTakeRisesAfterItsClip() {
        var settings = Self.settings(clip: "Kitchen")
        settings.advanceClipTake(after: nil, pattern: VideoFixture.clipNames)
        settings.advanceClipTake(after: "Hall_T1", pattern: VideoFixture.clipNames)
        #expect(settings.clipTake == 1, "the scene was changed meanwhile")
        settings.advanceClipTake(after: "Kitchen_T1", pattern: VideoFixture.clipNames)
        #expect(settings.clipTake == 2)
    }

    // MARK: - What the camera records

    /// A drive makes the formats that need one available, and taking it away goes back.
    @Test func theCameraFollowsTheDrive() async {
        let storage = SimulatedExternalStorage(drives: [])
        let (model, events) = await Self.camera(storage)
        defer { events.cancel() }
        #expect(model.video.place == .missingDrive && model.video.plan?.format == .standard)
        await waitUntil { storage.isFollowed }
        storage.connect([Self.drive])
        await waitUntil { model.video.plan?.format == .appleLogProRes }
        #expect(model.video.place == .drive(Self.drive))
        #expect(model.recordingSecondsLeft(at: .now)! > 60, "the drive's room, not the device's")
        storage.connect([Self.other])
        await waitUntil { model.video.plan?.format == .standard }
        #expect(model.video.place == .missingDrive)
    }

    /// Without drives nothing is asked or read, and a drive in the settings changes nothing.
    @Test func aDeviceWithoutDrivesRecordsToItself() async {
        for storage in [nil, SimulatedExternalStorage(drives: [Self.drive], isSupported: false)] {
            let backend = ScriptedVideoBackend(recordable: Self.recordable)
            let (model, events) = await Self.camera(storage, backend: backend)
            await model.send(.video(.findDrives))
            await model.send(.video(.startRecording))
            #expect(model.video.state.isActive && model.video.place == .device)
            #expect(await backend.recordingFiles == [nil])
            #expect(storage?.accessRequestCount ?? 0 == 0)
            #expect(model.video.drives.connected.isEmpty)
            events.cancel()
        }
    }

    /// Only the person's tap asks for access, and only once.
    @Test func accessIsAskedForOnce() async {
        let storage = SimulatedExternalStorage(drives: [Self.drive], access: .notDetermined)
        let (model, events) = await Self.camera(storage)
        defer { events.cancel() }
        #expect(storage.accessRequestCount == 0 && model.video.place == .missingDrive)
        await model.send(.video(.findDrives))
        await model.send(.video(.findDrives))
        #expect(storage.accessRequestCount == 1)
        #expect(model.video.drives.access == .allowed && model.video.drives.connected == [Self.drive])
        let refused = SimulatedExternalStorage(drives: [Self.drive], access: .notDetermined, answer: .denied)
        let (second, more) = await Self.camera(refused)
        defer { more.cancel() }
        await second.send(.video(.findDrives))
        #expect(second.video.drives.access == .denied && second.video.drives.connected.isEmpty)
    }

    // MARK: - A recording

    @Test func aRecordingGoesToTheDrive() async throws {
        let storage = SimulatedExternalStorage(drives: [Self.drive])
        let backend = ScriptedVideoBackend(recordable: Self.recordable)
        let saver = FakeRecordingSaver()
        let (model, events) = await Self.camera(storage, backend: backend, saver: saver, settings: Self.settings(clip: "Kitchen"))
        defer { events.cancel() }
        await model.send(.video(.startRecording))
        #expect(model.watchStatus == .recording(WatchRecording(isOnDrive: true, isNightMode: false)))
        let file = try #require(await backend.recordingFiles.first ?? nil)
        #expect(file.path.hasPrefix(storage.root.path))
        // A choice made meanwhile is for the next recording.
        await model.send(.video(.setSettings(Self.settings(nil))))
        #expect(model.video.place == .drive(Self.drive))
        backend.emit(.recordingFinished(VideoModelTests.movie(url: file)))
        await waitUntil { if case .saved = model.video.state { true } else { false } }
        #expect(await saver.destinations == [.drive(Self.drive, clipName: "Kitchen_T1")])
        #expect(model.video.place == .device)
        // The next one goes to the device, once the camera has restarted for it.
        await waitUntil { model.runningVideoRequest?.plan.format == .standard && model.canStartRecording }
        await model.send(.video(.startRecording))
        #expect(await backend.recordingFiles.last == .some(nil))
        backend.emit(.recordingFinished(VideoModelTests.movie()))
        await waitUntil { if case .saved = model.video.state { true } else { false } }
        #expect(await saver.destinations.last == .photos)
    }

    /// A chosen drive that isn't there, or that the app may not use: the video goes to Photos until it
    /// is back (the maintainer's decision of 2026-12-29).
    @Test(arguments: [DriveAccess.allowed, .denied])
    func aMissingDriveRecordsToTheDevice(access: DriveAccess) async {
        let storage = SimulatedExternalStorage(drives: access == .allowed ? [Self.other] : [Self.drive], access: access)
        let backend = ScriptedVideoBackend(recordable: Self.recordable)
        let saver = FakeRecordingSaver()
        let (model, events) = await Self.camera(storage, backend: backend, saver: saver, settings: Self.settings(clip: "Kitchen"))
        defer { events.cancel() }
        #expect(model.video.place == .missingDrive && model.video.place.isOnDevice && model.canStartRecording)
        #expect(model.recordingSecondsLeft(at: .now) == Self.deviceSecondsLeft(model), "the device's room")
        await model.send(.video(.startRecording))
        #expect(model.video.state.isActive && model.video.place == .missingDrive, "the line goes on saying so")
        #expect(model.watchStatus == .recording(WatchRecording(isOnDrive: false, isNightMode: false)))
        #expect(await backend.recordingFiles == [nil], "the camera's own file")
        #expect(storage.openFileCount == 0 && storage.accessRequestCount == 0)
        backend.emit(.recordingFinished(VideoModelTests.movie()))
        await waitUntil { if case .saved = model.video.state { true } else { false } }
        #expect(await saver.destinations == [.photos], "no clip name either: those are for drives")
        #expect(model.video.place == .missingDrive)
    }

    /// The drive comes back: the next video is on it, in the format that needs it.
    @Test func theDriveIsUsedAgainOnceItIsBack() async throws {
        let storage = SimulatedExternalStorage(drives: [])
        let backend = ScriptedVideoBackend(recordable: Self.recordable)
        let saver = FakeRecordingSaver()
        var settings = Self.settings()
        settings.format = .appleLogProRes
        let (model, events) = await Self.camera(storage, backend: backend, saver: saver, settings: settings)
        defer { events.cancel() }
        await waitUntil { storage.isFollowed }
        #expect(model.video.plan?.format == .standard && model.video.plan?.replacesChosenFormat == true)
        await model.send(.video(.startRecording))
        // Connected during the recording: this one stays where it started.
        storage.connect([Self.drive])
        await waitUntil { model.video.drives.connected == [Self.drive] }
        #expect(model.video.place == .missingDrive && model.video.settings.format == .appleLogProRes)
        backend.emit(.recordingFinished(VideoModelTests.movie()))
        await waitUntil { model.runningVideoRequest?.plan.format == .appleLogProRes && model.canStartRecording }
        #expect(await saver.destinations == [.photos] && model.video.place == .drive(Self.drive))
        await model.send(.video(.startRecording))
        let file = try #require(await backend.recordingFiles.last ?? nil)
        #expect(file.path.hasPrefix(storage.root.path))
    }

    /// The drive left a moment ago and the camera still runs in a format only a drive can take: nothing
    /// is recorded, and nothing of that format reaches the device.
    @Test func aFormatThatNeedsTheMissingDriveIsNotRecorded() async {
        let storage = SimulatedExternalStorage(drives: [Self.drive])
        let backend = ScriptedVideoBackend(recordable: Self.recordable)
        let model = VideoModelTests.model(backend)
        model.video.storage = storage
        await model.send(.video(.setSettings(Self.settings())))
        await model.send(.start)
        await model.send(.video(.setMode(.video)))
        #expect(model.runningVideoRequest?.plan.format == .appleLogProRes)
        // Nothing follows the drives here, so the camera hasn't changed its format yet.
        storage.connect([])
        await model.send(.video(.startRecording))
        #expect(model.video.state == .failed(.driveNotConnected, nil))
        #expect(await backend.recordingStarts == 0 && model.video.place == .missingDrive)
    }

    /// About how long the device has room for, as the camera counts it.
    static func deviceSecondsLeft(_ model: CameraModel) -> Double? {
        guard let rate = model.video.plan?.estimatedBytesPerSecond, let free = model.deviceStatus.availableStorageBytes else {
            return nil
        }
        return RecordingTimeLeft.seconds(freeBytes: free, reservedBytes: 0, recordedBytes: 0, bytesPerSecond: rate, isSigned: false)
    }

    @Test(arguments: [
        (RecordingError.storageFull, true, RecordingError.driveFull), (.startFailed, true, .startFailed),
        (.startFailed, false, .driveNotConnected),
    ])
    func aStartThatFailsLeavesNoFile(error: RecordingError, staysConnected: Bool, shown: RecordingError) async {
        let storage = SimulatedExternalStorage(drives: [Self.drive])
        let backend = ScriptedVideoBackend(recordable: Self.recordable, recordingError: error)
        let (model, events) = await Self.camera(storage, backend: backend)
        defer { events.cancel() }
        await backend.setOnStartRecording { if !staysConnected { storage.connect([]) } }
        await model.send(.video(.startRecording))
        #expect(model.video.state == .failed(shown, nil))
        await waitUntil { storage.openFileCount == 0 }
    }

    /// The drive is pulled out: the recording stops, and nothing claims that it was saved.
    @Test(arguments: [true, false])
    func aDriveThatIsPulledOutEndsTheRecording(isFinished: Bool) async throws {
        let storage = SimulatedExternalStorage(drives: [Self.drive])
        let backend = ScriptedVideoBackend(recordable: Self.recordable)
        let (model, events) = await Self.camera(storage, backend: backend, saver: FakeRecordingSaver(error: .metadataNotAllowed))
        defer { events.cancel() }
        await waitUntil { storage.isFollowed }
        await model.send(.video(.startRecording))
        storage.connect([])
        await waitUntil { model.video.state == .stopping }
        #expect(await backend.recordingStops == 1)
        let file = try #require(await backend.recordingFiles.first ?? nil)
        _ = FileManager.default.createFile(atPath: file.path, contents: Data([1]))
        backend.emit(isFinished ? .recordingFinished(VideoModelTests.movie(url: file)) : .recordingFailed(.recordingFailed))
        await waitUntil { if case .failed = model.video.state { true } else { false } }
        #expect(model.video.state == .failed(.driveDisconnected, .driveDisconnected))
        #expect(FileManager.default.fileExists(atPath: file.path), "it may be all there is")
        try FileManager.default.removeItem(at: storage.root)
    }

    /// The camera can report the end before the list of drives changes.
    @Test func theCameraMayNoticeFirst() async {
        let storage = SimulatedExternalStorage(drives: [Self.drive])
        let backend = ScriptedVideoBackend(recordable: Self.recordable)
        let model = VideoModelTests.model(backend)
        model.video.storage = storage
        await model.send(.video(.setSettings(Self.settings())))
        await model.send(.start)
        await model.send(.video(.setMode(.video)))
        let events = Task { await model.observeEvents() }
        defer { events.cancel() }
        await model.send(.video(.startRecording))
        storage.connect([])
        backend.emit(.recordingFailed(.recordingFailed))
        await waitUntil { !model.video.state.isActive }
        #expect(model.video.state == .failed(.driveDisconnected, .driveDisconnected))
    }

    /// A failure with the drive still there deletes what can't be played.
    @Test func aFailedRecordingLeavesNoFile() async throws {
        let storage = SimulatedExternalStorage(drives: [Self.drive])
        let backend = ScriptedVideoBackend(recordable: Self.recordable)
        let (model, events) = await Self.camera(storage, backend: backend)
        defer { events.cancel() }
        await model.send(.video(.startRecording))
        let file = try #require(await backend.recordingFiles.first ?? nil)
        _ = FileManager.default.createFile(atPath: file.path, contents: Data([1]))
        backend.emit(.recordingFailed(.storageFull))
        await waitUntil { !model.video.state.isActive }
        #expect(model.video.state == .failed(.driveFull, .storageFull))
        await waitUntil { !FileManager.default.fileExists(atPath: file.path) }
        #expect(storage.openFileCount == 0)
    }

    /// A recorder with a style in use that keeps the unmodified video too.
    static func styledCamera(
        _ storage: any ExternalStorage, backend: ScriptedVideoBackend
    ) async throws -> (CameraModel, Task<Void, Never>) {
        let style = try PhotoSaverStyleTests.style()
        let model = VideoModelTests.model(backend)
        model.video.storage = storage
        model.video.pictureStyleOptions = PhotoSaverStyleTests.options
        model.pictureStyles = PictureStyleLibrary(styles: [style], capacity: 1)
        model.saveSettings.chosenPictureStyle = style.id
        var settings = Self.settings()
        settings.format = .standard
        settings.alsoSavesUnmodified = true
        await model.send(.video(.setSettings(settings)))
        await model.send(.start)
        await model.send(.video(.setMode(.video)))
        return (model, Task { await model.observeEvents() })
    }

    /// The camera gets a file on the drive for each video, and one it doesn't report is deleted.
    @Test func bothVideosGoToTheDrive() async throws {
        let storage = SimulatedExternalStorage(drives: [Self.drive])
        defer { try? FileManager.default.removeItem(at: storage.root) }
        let backend = ScriptedVideoBackend(recordable: Self.recordable)
        let (model, events) = try await Self.styledCamera(storage, backend: backend)
        defer { events.cancel() }
        await model.send(.video(.startRecording))
        let file = try #require(await backend.recordingFiles.first ?? nil)
        let look = try #require(await backend.recordingLooks.first ?? nil)
        let second = try #require(look.unmodifiedFile)
        #expect(file != second && [file, second].allSatisfy { $0.path.hasPrefix(storage.root.path) })
        #expect(storage.openFileCount == 2)
        for url in [file, second] { try Data([1]).write(to: url) }
        backend.emit(.recordingFinished(VideoModelTests.movie(url: file)))
        await waitUntil { !FileManager.default.fileExists(atPath: second.path) }
        #expect(FileManager.default.fileExists(atPath: file.path), "it is the saver's now")
        #expect(storage.openFileCount == 1)
    }

    /// Without a second file there is no recording, and the first file goes.
    @Test func aDriveThatGivesOneFileRecordsNothing() async throws {
        let storage = OneFileStorage(Self.drive)
        defer { try? FileManager.default.removeItem(at: storage.base.root) }
        let backend = ScriptedVideoBackend(recordable: Self.recordable)
        let (model, events) = try await Self.styledCamera(storage, backend: backend)
        defer { events.cancel() }
        await model.send(.video(.startRecording))
        #expect(model.video.state == .failed(.startFailed, nil))
        #expect(await backend.recordingStarts == 0)
        await waitUntil { storage.base.openFileCount == 0 }
    }

    @Test func followingDrivesNeedsStorage() async {
        await VideoModelTests.model(ScriptedVideoBackend()).observeDrives()
    }

    // MARK: - The simulated drives

    @Test func aDriveWithoutAccessGivesNoFile() async throws {
        let storage = SimulatedExternalStorage(drives: [Self.drive], access: .denied)
        await #expect(throws: RecordingError.driveNotConnected) { try await storage.newFile(on: "ssd") }
        #expect(await storage.drives().isEmpty)
    }

    /// The app writes to the one file iOS gave it: a name is used only when it is the name of one
    /// file that shows in that file's folder.
    @Test func aNameThatLeadsOutOfTheFolderIsNotUsed() async throws {
        let storage = SimulatedExternalStorage(drives: [Self.drive])
        defer { try? FileManager.default.removeItem(at: storage.root) }
        let file = try await storage.newFile(on: "ssd")
        try Data([1]).write(to: file)
        let folder = file.deletingLastPathComponent()
        for name in ["../A", "a/b", "..", ".", ".hidden", "", "a\\b", "a\0b"] {
            #expect(DriveFileName.rename(file, to: name) == file.lastPathComponent, "\(name.debugDescription)")
        }
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path) == [file.lastPathComponent])
        #expect(!FileManager.default.fileExists(atPath: folder.deletingLastPathComponent().appendingPathComponent("A.mov").path))
        #expect(DriveFileName.rename(file, to: "A") == "A.mov")
    }

    @Test func aFileIsNamedDeletedOrLeft() async throws {
        let storage = SimulatedExternalStorage(drives: [Self.drive])
        defer { try? FileManager.default.removeItem(at: storage.root) }
        func file() async throws -> URL {
            let url = try await storage.newFile(on: "ssd")
            try Data([1]).write(to: url)
            return url
        }
        let first = try await file()
        #expect(first.lastPathComponent == "IMG_0001.MOV")
        #expect(await storage.finish(first, named: "A") == "A.mov")
        #expect(await storage.finish(try await file(), named: "A") == "A 2.mov", "no file is replaced")
        let left = try await file(), deleted = try await file()
        storage.leave(left)
        storage.discard(left)
        storage.discard(deleted)
        let folder = first.deletingLastPathComponent()
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted() == ["A 2.mov", "A.mov", "IMG_0003.MOV"])
        #expect(DriveFileName.rename(deleted, to: "B") == "IMG_0004.MOV", "a file that can't be renamed keeps its name")
    }
}
