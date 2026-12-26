import Foundation
import Testing

@testable import NopeCore
@testable import NopeUI

/// A copier whose copies wait until the test lets each one finish; no copy can be made.
final class GatedCopier: PhotoDeveloping, DetailFreeCopying, @unchecked Sendable {
    /// One gate per copy, in the order the copies were asked for.
    let gates = [DispatchSemaphore(value: 0), DispatchSemaphore(value: 0)]
    private let lock = NSLock()
    private var asked = 0
    private var done = 0

    /// How many copies have been asked for.
    var started: Int { lock.withLock { asked } }

    /// How many copies have finished.
    var finished: Int { lock.withLock { done } }

    func develop(_ raw: PhotoFile, to format: PhotoFormat, metadata: MetadataPlan)
        async throws(CaptureError) -> PhotoFile
    {
        throw .developmentFailed
    }

    func detailFreeCopy(of file: PhotoFile, plan: MetadataPlan) -> PhotoFile? {
        let index = lock.withLock {
            defer { asked += 1 }
            return asked
        }
        gates[min(index, gates.count - 1)].wait()
        lock.withLock { done += 1 }
        return nil
    }
}

/// Reads any file back as one without tags.
struct EmptyReader: MetadataReading {
    func readBack(_ file: PhotoFile) throws(CaptureError) -> MetadataReadBack {
        MetadataReadBack(file: MetadataFileReader.Result(inventory: MetadataInventory(), rawImageData: nil), imageIOKeys: [])
    }
}

/// Adds nothing.
struct NoLibrary: PhotoLibrary {
    func add(_ assets: [PhotoLibraryAsset]) async throws(CaptureError) {}
}

/// Stages nothing.
struct NoStaging: SharedFileStaging {
    func stage(_ files: [PhotoFile], name: ExportFileName) throws -> [URL] { [] }
    func remove(_ urls: [URL]) {}
}

/// The viewer's share session (issue #132): what a finished effect may reach.
@MainActor
struct ShareSessionTests {
    /// Waits until a condition holds, for at most five seconds.
    static func wait(until condition: () -> Bool) async {
        for _ in 0..<500 where !condition() {
            try? await Task.sleep(for: .milliseconds(10))
        }
    }

    /// A camera that holds one saved JPEG and makes its share copies with a copier.
    ///
    /// - Parameters:
    ///   - copier: Makes the copies.
    ///   - place: Where the photo was saved.
    static func camera(copier: GatedCopier, place: PhotoPlace = .photos) -> CameraModel {
        let saver = PhotoSaver(
            developer: copier, signer: nil, reader: EmptyReader(), library: NoLibrary(), appVersion: "1.1.0", softwareName: TestBrand.softwareName,
            shareStaging: NoStaging(), metadataPolicy: NopeConfiguration.app.metadataPolicy, metadataText: NopeConfiguration.app.metadataText, dngPreview: NopeConfiguration.app.dngPreview, viewer: NopeConfiguration.app.viewer)
        let model = CameraModel(driveOptions: DriveConfig.options, timingOptions: TimingConfig.options, backend: SimulatedCaptureBackend(permission: .authorized, capturePreference: .bayerRAWWhereAvailable), saver: saver)
        var save = model.saveSettings
        save.whenSharing = .withoutOptionalDetails
        model.saveSettings = save
        var saved = SavedPhoto(
            formats: [.jpeg], isProcessedFallback: false, signature: .unsigned(.turnedOff), metadata: [.jpeg: MetadataInventory()])
        saved.place = place
        model.keepInSession((saved, nil), lens: PhotoViewerTests.wide, takenAt: Date(timeIntervalSince1970: 0))
        model.holdSavedFiles([PhotoFile(format: .jpeg, data: Data([1]))])
        return model
    }

    /// The share step's note says where the photo is, in Photos or on a drive (issue #251).
    @Test func aShareKnowsWhereItsPhotoIs() throws {
        for (place, isOnDrive) in [(PhotoPlace.photos, false), (.drive(PhotoDriveTextTests.drive), true)] {
            let copier = GatedCopier()
            let model = Self.camera(copier: copier, place: place)
            let session = ShareSession(model: model)
            session.begin(try #require(model.sessionPhotos.photos.last?.id))
            #expect(session.isOnDrive == isOnDrive)
            session.end()
            copier.gates[0].signal()
        }
    }

    @Test func aCopyThatFinishesAfterItsShareEndedNeverReachesTheNextShare() async throws {
        let copier = GatedCopier()
        let model = Self.camera(copier: copier)
        let id = try #require(model.sessionPhotos.photos.last?.id)
        #expect(model.canShare(id))

        // The first share's copy is slow; the person cancels and shares again.
        let session = ShareSession(model: model)
        session.begin(id)
        #expect(session.screen == .makingCopy)
        // The first copy holds the first gate before the second share begins.
        await Self.wait { copier.started == 1 }
        #expect(copier.started == 1)
        session.end()
        #expect(session.screen == .ended)
        session.begin(id)
        #expect(session.screen == .makingCopy)

        // The first share's copy finishes now. Its outcome is not the second share's.
        copier.gates[0].signal()
        await Self.wait { copier.finished == 1 }
        try await Task.sleep(for: .milliseconds(300))
        #expect(session.screen == .makingCopy, "the first share's outcome reached the second share")

        // The second share's own copy finishes: no copy could be made.
        copier.gates[1].signal()
        await Self.wait { session.screen == .failed(.couldNotMake) }
        #expect(session.screen == .failed(.couldNotMake))
        session.end()
        #expect(session.screen == .ended)
    }
}
