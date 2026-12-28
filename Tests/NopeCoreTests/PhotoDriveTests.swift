import Foundation
import Testing

@_spi(NopeInternals) @testable import NopeCore

/// Photos saved to an external drive: the files on it, what happens when it can't take them, and what
/// the camera says about it.
@MainActor
struct PhotoDriveTests {
    nonisolated static let drive = ExternalDrive(id: "ssd", name: "T7", freeBytes: 1_000_000_000_000)

    /// Settings for photos on the drive, unsigned and with random names.
    nonisolated static func settings(_ formats: Set<PhotoFormat> = [.raw, .heif], drive: String? = "ssd") -> SaveSettings {
        var settings = SaveSettings()
        for format in PhotoFormat.allCases.filter(formats.contains) { settings.setFormat(format, isSelected: true) }
        for format in PhotoFormat.allCases where !formats.contains(format) { settings.setFormat(format, isSelected: false) }
        settings.photoDriveID = drive
        return settings
    }

    /// The names of the files in a drive's folder, sorted.
    nonisolated static func names(_ storage: SimulatedExternalStorage, drive: String = "ssd") -> [String] {
        let folder = storage.root.appendingPathComponent(drive).path
        return ((try? FileManager.default.contentsOfDirectory(atPath: folder)) ?? []).sorted()
    }

    /// The bytes of a file on the drive.
    nonisolated static func bytes(_ name: String, in storage: SimulatedExternalStorage) throws -> Data {
        try Data(contentsOf: storage.root.appendingPathComponent("ssd").appendingPathComponent(name))
    }

    /// Finished files of made-up bytes.
    nonisolated static func files(_ formats: [PhotoFormat]) -> [PhotoFile] {
        formats.enumerated().map { PhotoFile(format: $1, data: Data([UInt8($0), 1, 2])) }
    }

    /// Running drives with a folder that is deleted at the end.
    static func withStorage(
        _ storage: SimulatedExternalStorage, _ body: (SimulatedExternalStorage) async throws -> Void
    ) async rethrows {
        defer { try? FileManager.default.removeItem(at: storage.root) }
        try await body(storage)
    }

    /// A camera that saves to the drives, with its photos in `library`.
    static func camera(
        _ storage: SimulatedExternalStorage, library: FakeLibrary = FakeLibrary(), settings: SaveSettings = settings(),
        status: (any DeviceStatusReading)? = nil
    ) async -> CameraModel {
        let model = CameraModel(
            driveOptions: .test, timingOptions: .test, backend: ScriptedBackend(capabilities: CameraModelTests.oneLens),
            saver: PhotoSaverTests.saver(library: library).savingToDrives(of: storage), sleep: { _ in },
            deviceStatusReader: status)
        model.video.storage = storage
        model.saveSettings = settings
        await model.send(.start)
        return model
    }

    // MARK: - The files

    @Test func aPhotoForADriveIsOnlyOnTheDrive() async throws {
        try await Self.withStorage(SimulatedExternalStorage(drives: [Self.drive])) { storage in
            let library = FakeLibrary()
            var settings = Self.settings()
            settings.rawPairing = .heif
            let saver = PhotoSaverTests.saver(library: library).savingToDrives(of: storage)
            let result = try await saver.saveReturningFiles(PhotoSaverTests.rawPhoto(), settings: settings, captureDuration: nil)
            #expect(result.saved.place == .drive(Self.drive))
            #expect(await library.added.isEmpty, "nothing goes to Photos as well")
            let names = Self.names(storage)
            #expect(names.map { ($0 as NSString).pathExtension } == ["dng", "heic"])
            #expect(Set(names.map { ($0 as NSString).deletingPathExtension }).count == 1, "one photo, one name")
            #expect(!names[0].hasPrefix("IMG_"), "the app's own name")
            #expect(try Self.bytes(names[0], in: storage) == result.files[0].data)
            #expect(try Self.bytes(names[1], in: storage) == result.files[1].data)
            #expect(result.saved.details?.inPhotos == nil, "pairing is how Photos keeps files")
            #expect(storage.openFileCount == 0)
            #expect(storage.accessRequestCount == 0, "only Settings asks")
        }
    }

    /// Without drives in the pipeline (the Lock Screen camera), on a device without them and with
    /// Photos chosen, the photo goes to Photos and there is nothing to say.
    @Test func photosIsTheDefault() async throws {
        try await Self.withStorage(SimulatedExternalStorage(drives: [Self.drive])) { storage in
            let unsupported = SimulatedExternalStorage(drives: [Self.drive], isSupported: false)
            for (drives, chosen) in [(nil, "ssd"), (unsupported, "ssd"), (storage, nil)] as [(SimulatedExternalStorage?, String?)] {
                let library = FakeLibrary()
                let saver = PhotoSaverTests.saver(library: library).savingToDrives(of: drives)
                let saved = try await saver.save(PhotoSaverTests.rawPhoto(), settings: Self.settings(drive: chosen))
                #expect(saved.place == .photos)
                #expect(await library.added.count == 1)
            }
            #expect(Self.names(storage).isEmpty)
        }
        #expect(PhotoPlace.photos.drive == nil && PhotoPlace.drive(Self.drive).drive == Self.drive)
    }

    @Test func eachGroupHasANameOfItsOwn() async throws {
        try await Self.withStorage(SimulatedExternalStorage(drives: [Self.drive])) { storage in
            let writer = PhotoDriveWriter(storage: storage)
            let groups = [Self.files([.raw, .heif]), Self.files([.heif])]
            #expect(try await writer.save(groups, named: "ABC", on: "ssd") == Self.drive)
            #expect(Self.names(storage) == ["ABC 2.heic", "ABC.dng", "ABC.heic"])
            _ = try await writer.save([Self.files([.jpeg]), []], named: "ABC", on: "ssd")
            #expect(Self.names(storage).contains("ABC 3.jpg"), "never the name of another photo in another format")
        }
    }

    /// A drive that keeps its own names keeps one for both files.
    @Test func aRefusedNameLeavesTheSystemsOwn() async throws {
        try await Self.withStorage(SimulatedExternalStorage(drives: [Self.drive], allowsRenaming: false)) { storage in
            _ = try await PhotoDriveWriter(storage: storage).save([Self.files([.raw, .jpeg])], named: "ABC", on: "ssd")
            #expect(Self.names(storage) == ["IMG_0001.DNG", "IMG_0001.JPG"])
        }
    }

    @Test func theFilesOfAPhotoKeepOneNameWhenOneCantBeRenamed() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let raw = folder.appendingPathComponent("IMG_0001.DNG")
        try Data([1]).write(to: raw)
        let gone = folder.appendingPathComponent("IMG_0001.HEIC")
        #expect(DriveFileName.rename([raw, gone], to: "ABC") == ["IMG_0001.DNG", "IMG_0001.HEIC"])
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path) == ["IMG_0001.DNG"])
        #expect(DriveFileName.rename([raw], to: "../ABC") == ["IMG_0001.DNG"])
        #expect(DriveFileName.rename([], to: "ABC").isEmpty)
    }

    // MARK: - A drive that can't take the photo

    /// The photo is saved to Photos, paired as chosen, and the record says why.
    @Test func aPhotoTheDriveCantTakeGoesToPhotos() async throws {
        let cases: [(SimulatedExternalStorage, PhotoDriveProblem)] = [
            (SimulatedExternalStorage(drives: []), .notConnected),
            (SimulatedExternalStorage(drives: [Self.drive], access: .denied), .accessDenied),
            (SimulatedExternalStorage(drives: [Self.drive], access: .notDetermined), .accessDenied),
            (SimulatedExternalStorage(drives: [ExternalDrive(id: "ssd", name: "T7", freeBytes: 10)]), .full),
        ]
        for (storage, problem) in cases {
            try await Self.withStorage(storage) { storage in
                let library = FakeLibrary()
                var settings = Self.settings()
                settings.rawPairing = .heif
                let saved = try await PhotoSaverTests.saver(library: library).savingToDrives(of: storage)
                    .save(PhotoSaverTests.rawPhoto(), settings: settings)
                #expect(saved.place == .photosInstead(problem) && saved.place.drive == nil)
                #expect(await library.added.first?.count == 1, "one paired item")
                #expect(saved.details?.inPhotos != nil)
                #expect(Self.names(storage).isEmpty && storage.accessRequestCount == 0)
            }
        }
    }

    /// Photos' own failure is the photo's.
    @Test func aPhotoThatFitsNowhereIsAnError() async throws {
        let library = FakeLibrary(error: .photosAccessDenied)
        let saver = PhotoSaverTests.saver(library: library).savingToDrives(of: SimulatedExternalStorage(drives: []))
        await #expect(throws: CaptureError.photosAccessDenied) {
            try await saver.save(PhotoSaverTests.rawPhoto(), settings: Self.settings())
        }
    }

    /// Nothing of a photo stays on a drive that failed, not even the files that were complete.
    @Test func aFailedWriteLeavesNothingOnTheDrive() async throws {
        for (fault, problem) in [
            (FaultyStorage.Fault.refusesSecondGroup, PhotoDriveProblem.failed), (.blocksSecondFile, .failed), (.isPulledOut, .notConnected),
        ] {
            await Self.withStorage(SimulatedExternalStorage(drives: [Self.drive])) { base in
                let writer = PhotoDriveWriter(storage: FaultyStorage(base: base, fault: fault))
                await #expect(throws: problem) {
                    try await writer.save([Self.files([.raw, .heif]), Self.files([.heif])], named: "ABC", on: "ssd")
                }
                #expect(Self.names(base).isEmpty, "\(fault)")
                #expect(base.openFileCount == 0)
            }
        }
    }

    @Test func aFullDriveIsToldFromAnyOtherFailure() {
        #expect(PhotoDriveProblem(writing: CocoaError(.fileWriteOutOfSpace)) == .full)
        #expect(PhotoDriveProblem(writing: POSIXError(.ENOSPC)) == .full)
        #expect(PhotoDriveProblem(writing: POSIXError(.EIO)) == .failed)
        #expect(PhotoDriveProblem(writing: CocoaError(.fileWriteNoPermission)) == .failed)
        #expect(ExternalDrive(id: "a", name: "", freeBytes: nil).fits(bytes: .max), "the write tells")
    }

    @Test func aFileThatIsThereIsNeverReplaced() throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        try PhotoDriveWriter.write(Data([1]), to: file)
        #expect(throws: (any Error).self) { try PhotoDriveWriter.write(Data([2]), to: file) }
        #expect(try Data(contentsOf: file) == Data([1]))
    }

    // MARK: - Settings and records

    @Test func theDriveIsStoredAndOlderSettingsMeanPhotos() throws {
        var settings = SaveSettings()
        #expect(settings.photoDriveID == nil)
        let older = try JSONEncoder().encode(settings)
        #expect(!String(decoding: older, as: UTF8.self).contains("Drive"))
        #expect(try JSONDecoder().decode(SaveSettings.self, from: older).photoDriveID == nil)
        settings.photoDriveID = "ssd"
        #expect(try JSONDecoder().decode(SaveSettings.self, from: JSONEncoder().encode(settings)) == settings)

        let store = InMemorySettingsStore()
        let all = NopeSettings(store: store, configuration: .test)
        all.setPhotoDrive("ssd")
        #expect(NopeSettings(store: store, configuration: .test).save.photoDriveID == "ssd")
        all.setPhotoDrive(nil)
        #expect(NopeSettings(store: store, configuration: .test).save.photoDriveID == nil)
    }

    @Test func aRecordKeepsItsPlace() {
        var photo = SavedPhoto(formats: [.raw], isProcessedFallback: false, signature: .signed, metadata: [:])
        #expect(photo.place == .photos)
        photo.place = .drive(Self.drive)
        let frame = BracketFramePlan(
            number: 1, requestedOffset: 0, offset: 0, frame: BracketFrame(iso: 100, exposureDuration: 0.01),
            limitingFrameNumber: nil)
        let place = BracketPlace(type: .exposure, frame: frame, count: 3, offsets: [-1, 0, 1], order: .darkestFirst)
        #expect(photo.placed(in: place).place == .drive(Self.drive))
    }

    /// The Lock Screen camera saves to no drive, so the small copy of the settings it gets leaves the
    /// drive out and keeps the rest.
    @Test func theLockScreenCopyLeavesTheDriveOut() throws {
        let settings = NopeSettings(store: InMemorySettingsStore(), configuration: .test)
        settings.setFormat(.jpeg, isSelected: true)
        let before = try settings.makeLockScreenSnapshot()
        settings.setPhotoDrive("ssd")
        let lockScreen = NopeSettings(store: InMemorySettingsStore(), configuration: .test)
        #expect(lockScreen.applyLockScreenCopy(try settings.makeLockScreenSnapshot()))
        #expect(lockScreen.save.photoDriveID == nil)
        #expect(lockScreen.save.formats == settings.save.formats)
        #expect(lockScreen.applyLockScreenCopy(before))
        #expect(lockScreen.save.formats == settings.save.formats)
        #expect(settings.save.photoDriveID == "ssd", "the app keeps its drive")

        /// The save settings in a new copy.
        func copiedSave() throws -> Data {
            let values = try PropertyListSerialization.propertyList(from: settings.makeLockScreenSnapshot().values, format: nil)
            return try #require((values as? [String: Any])?[NopeSettings.Key.save] as? Data)
        }
        let first = try copiedSave()
        for _ in 0..<20 { #expect(try copiedSave() == first, "the same settings give the same copy") }
    }

    // MARK: - The camera

    /// Waits until the camera has read the drives after a photo.
    static func untilFree(_ bytes: Int64, _ model: CameraModel) async {
        for _ in 0..<2_000 where model.photoDrive?.freeBytes != bytes { await Task.yield() }
    }

    @Test func theCameraSaysWhyPhotosDontGoToTheDrive() async throws {
        await Self.withStorage(SimulatedExternalStorage(drives: [Self.drive])) { storage in
            let model = await Self.camera(storage)
            #expect(model.photoDrive == Self.drive && model.photoDriveProblem == nil)
            storage.connect([])
            await model.drivesDidChange()
            #expect(model.photoDrive == nil && model.photoDriveProblem == .notConnected)
            await model.send(.capture)
            #expect(model.lastPressPhotos.first?.place == .photosInstead(.notConnected))

            // A drive with no room says so after the first photo it couldn't take, and until one fits.
            storage.connect([ExternalDrive(id: "ssd", name: "T7", freeBytes: 10)])
            await model.drivesDidChange()
            #expect(model.photoDriveProblem == nil)
            await model.send(.capture)
            #expect(model.photoDriveProblem == .full)
            storage.connect([Self.drive])
            await model.send(.capture)
            #expect(model.photoDriveProblem == nil)
            #expect(model.lastPressPhotos.first?.place == .drive(Self.drive))
            await Self.untilFree(1_000_000_000_000, model)

            // Another place chosen, or a drive connected, starts afresh.
            model.lastPhotoDriveProblem = .failed
            #expect(model.photoDriveProblem == .failed)
            await model.drivesDidChange()
            #expect(model.photoDriveProblem == nil)
            model.lastPhotoDriveProblem = .failed
            model.saveSettings.photoDriveID = nil
            #expect(model.lastPhotoDriveProblem == nil && model.photoDriveProblem == nil && model.photoDrive == nil)
        }
    }

    /// An app that offers no video still knows its drives as soon as the camera starts.
    @Test func theDrivesAreKnownFromTheStartWithoutVideo() async {
        await Self.withStorage(SimulatedExternalStorage(drives: [])) { storage in
            let model = CameraModel(
                driveOptions: .test, timingOptions: .test, backend: ScriptedBackend(capabilities: CameraModelTests.oneLens))
            model.video.storage = storage
            model.saveSettings = Self.settings()
            #expect(model.photoDriveProblem == nil, "no drive is missing before they are read")
            await model.send(.start)
            #expect(model.video.options == nil)
            #expect(model.photoDriveProblem == .notConnected)
        }
    }

    @Test func accessIsWhatIsMissingWithoutIt() async {
        await Self.withStorage(SimulatedExternalStorage(drives: [Self.drive], access: .denied)) { storage in
            let model = await Self.camera(storage)
            await model.drivesDidChange()
            #expect(model.photoDriveProblem == .accessDenied)
        }
    }

    /// Video says where the recording goes; of photos it says only what became of one.
    @Test func inVideoOnlyAPhotoTakenThereIsSaid() async {
        await Self.withStorage(SimulatedExternalStorage(drives: [])) { storage in
            let model = await Self.camera(storage)
            await model.drivesDidChange()
            model.video.mode = .video
            #expect(model.photoDriveProblem == nil)
            model.lastPhotoDriveProblem = .notConnected
            #expect(model.photoDriveProblem == .notConnected)
        }
    }

    // MARK: - Room for photos

    @Test func theStorageWarningIsAboutThePlaceThePhotosGo() async throws {
        let bytes = PhotoSizeEstimate.bytes(for: CameraModelTests.wideRAW, settings: Self.settings())
        let small = { ExternalDrive(id: "ssd", name: "T7", freeBytes: bytes * $0 + 1) }
        await Self.withStorage(SimulatedExternalStorage(drives: [small(2)])) { storage in
            let status = FakeStatusReader(bytes: bytes * 3)
            let model = await Self.camera(storage, status: status)
            model.deviceStatus.refresh()
            model.saveSettings.photoDriveID = nil
            #expect(model.storageWarningDrive == nil && model.storageWarning == .low(photosThatFit: 3), "the device")
            model.saveSettings.photoDriveID = "ssd"
            #expect(model.storageWarningDrive == small(2) && model.storageWarning == .low(photosThatFit: 2))
            #expect(model.deviceStatus.photosThatFit(bytesPerPhoto: bytes) == 5, "the drive, then the device")
            #expect(model.deviceStatus.fits(bytes: bytes * 3) && !model.deviceStatus.fits(bytes: bytes * 4))
            #expect(model.intervalEstimate?.photosThatFit == 5)
            status.bytes = 0
            model.deviceStatus.refresh()
            #expect(model.deviceStatus.fits(bytes: bytes), "on the drive")
            storage.connect([small(0)])
            await model.drivesDidChange()
            #expect(model.storageWarning == .full)
            // The photo that didn't fit went to Photos: from here the device's room counts.
            model.lastPhotoDriveProblem = .full
            status.bytes = bytes
            model.deviceStatus.refresh()
            #expect(model.storageWarningDrive == nil && model.storageWarning == .low(photosThatFit: 1))
            storage.connect([ExternalDrive(id: "ssd", name: "T7", freeBytes: nil)])
            await model.drivesDidChange()
            #expect(model.storageWarning == nil && model.deviceStatus.photosThatFit(bytesPerPhoto: bytes) == nil)
        }
    }
}

/// Drives that fail in the middle of a photo.
private struct FaultyStorage: ExternalStorage {
    /// What goes wrong.
    enum Fault {
        /// The drive gives no files for the second group.
        case refusesSecondGroup
        /// The second file of a photo can't be written: a folder is in its place.
        case blocksSecondFile
        /// The drive is gone once the files are chosen.
        case isPulledOut
    }

    let base: SimulatedExternalStorage
    let fault: Fault

    var isSupported: Bool { base.isSupported }
    func changes() -> AsyncStream<Void> { base.changes() }
    func access() async -> DriveAccess { await base.access() }
    func requestAccess() async -> DriveAccess { await base.requestAccess() }
    func drives() async -> [ExternalDrive] { await base.drives() }
    func newFile(on driveID: String) async throws(RecordingError) -> URL { try await base.newFile(on: driveID) }
    func newFiles(on driveID: String, extensions: [String]) async throws(RecordingError) -> [URL] {
        if fault == .refusesSecondGroup, extensions.count == 1 { throw .startFailed }
        var files = try await base.newFiles(on: driveID, extensions: extensions)
        switch fault {
        case .refusesSecondGroup: break
        case .blocksSecondFile:
            guard files.count > 1 else { break }
            base.leave(files[1])
            files[1] = files[1].deletingLastPathComponent().appendingPathComponent("missing/IMG.HEIC")
        case .isPulledOut:
            base.connect([])
            for file in files { base.leave(file) }
            files = files.map { $0.deletingLastPathComponent().appendingPathComponent("missing/\($0.lastPathComponent)") }
        }
        return files
    }
    func finish(_ file: URL, named name: String) async -> String { await base.finish(file, named: name) }
    func append(_ suffix: String, toNamesOf fileNames: [String], on driveID: String) async throws(RecordingError) -> [String] {
        try await base.append(suffix, toNamesOf: fileNames, on: driveID)
    }
    func finish(_ files: [URL], named name: String) async -> [String] { await base.finish(files, named: name) }
    func discard(_ file: URL) { base.discard(file) }
    func leave(_ file: URL) { base.leave(file) }
}
