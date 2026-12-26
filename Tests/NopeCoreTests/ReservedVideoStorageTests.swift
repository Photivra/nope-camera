import Foundation
import Testing

@_spi(NopeInternals) @testable import NopeCore

/// The space iOS keeps free for ProRes (Pro Video Storage): when a recording uses it, the time left in
/// it, and filling it up again.
@Suite(.timeLimit(.minutes(1)))
@MainActor
struct ReservedVideoStorageTests {
    /// A reading in gigabytes.
    static func storage(_ capacity: Int64, _ remaining: Int64, isBusy: Bool = false) -> ReservedVideoStorage {
        ReservedVideoStorage(capacityBytes: capacity * 1_000_000_000, remainingBytes: remaining * 1_000_000_000, isBusy: isBusy)
    }

    @Test func aFailedReadingCountsAsNothing() {
        let failed = ReservedVideoStorage(capacityBytes: -1, remainingBytes: -1)
        #expect(failed.capacityBytes == 0 && failed.remainingBytes == 0 && !failed.isSetUp)
        #expect(Self.storage(20, 0).isSetUp)
    }

    @Test func proResUsesItWhileEnoughIsLeft() {
        #expect(Self.storage(20, 10).isUsed(for: .proRes422HQ) && Self.storage(20, 10).isUsed(for: .proResRAW))
        #expect(!Self.storage(20, 10).isUsed(for: .hevc))
        #expect(!Self.storage(20, 9).isUsed(for: .proRes422HQ))
        #expect(!Self.storage(20, 20, isBusy: true).isUsed(for: .proRes422HQ))
    }

    @Test func itIsFilledOnlyWithRoomLeftForPhotos() {
        let used = Self.storage(50, 20)
        #expect(used.canBeFilled(freeBytes: 35_000_000_000))
        #expect(!used.canBeFilled(freeBytes: 34_999_999_999))
        #expect(!used.canBeFilled(freeBytes: nil))
        #expect(!Self.storage(50, 50).canBeFilled(freeBytes: 900_000_000_000))
        #expect(!Self.storage(50, 20, isBusy: true).canBeFilled(freeBytes: 900_000_000_000))
    }

    /// The time left is the reserved space's while a recording uses it, and the ordinary storage must
    /// hold a signed copy too.
    @Test func theTimeLeftIsTheReservedSpaces() async throws {
        let (model, backend, reader) = await VideoChoicesTests.model(bytes: 1_107_000_000_000)
        let ordinary = try #require(model.recordingSecondsLeft(at: .now))
        #expect(model.video.reservedStorage == nil)
        await backend.setReserved(ReservedVideoStorage(capacityBytes: 200_000_000_000, remainingBytes: 110_700_000_000))
        await model.send(.video(.readReservedStorage))
        let reserved = try #require(model.recordingSecondsLeft(at: .now))
        #expect(abs(reserved - ordinary / 10) < 0.001)
        model.saveSettings.metadata.signsPhotos = true
        #expect(model.recordingSecondsLeft(at: .now) == reserved)
        reader.bytes = 55_350_000_000
        model.deviceStatus.refresh()
        #expect(abs(try #require(model.recordingSecondsLeft(at: .now)) - reserved / 2) < 0.001)
        reader.bytes = nil
        model.deviceStatus.refresh()
        #expect(model.recordingSecondsLeft(at: .now) == reserved)
    }

    /// Too little left: the ordinary storage's time, as the recording goes there.
    @Test func nearlyEmptySpaceIsNotCounted() async {
        let (model, backend, _) = await VideoChoicesTests.model(bytes: 1_107_000_000_000)
        let ordinary = model.recordingSecondsLeft(at: .now)
        await backend.setReserved(Self.storage(200, 1))
        await model.send(.video(.readReservedStorage))
        #expect(model.recordingSecondsLeft(at: .now) == ordinary)
    }

    /// After a recording the space is filled again; while iOS does it, it counts as busy.
    @Test func aRecordingIsFollowedByAFill() async {
        let (model, backend, _) = await VideoChoicesTests.model(bytes: 1_000_000_000_000)
        let events = Task { await model.observeEvents() }
        defer { events.cancel() }
        model.video.saver = FakeRecordingSaver()
        let seen = Seen()
        await backend.setReserved(Self.storage(100, 40)) { await seen.take(model) }
        await model.send(.video(.startRecording))
        await model.send(.video(.stopRecording))
        backend.emit(.recordingFinished(VideoModelTests.movie()))
        await waitUntil { model.video.reservedStorage == Self.storage(100, 100) }
        #expect(await backend.reservedFills == 1)
        #expect(seen.storage == Self.storage(100, 40, isBusy: true))
    }

    /// Nothing to fill: no device space, or it is full.
    @Test func aFillIsAskedForOnlyWhenSomethingIsMissing() async {
        let (model, backend, _) = await VideoChoicesTests.model(bytes: 1_000_000_000_000)
        for storage in [nil, Self.storage(100, 100)] {
            await backend.setReserved(storage)
            model.fillReservedStorage()
            await model.reservedStorageFill?.value
            #expect(model.video.reservedStorage == storage)
        }
        #expect(await backend.reservedFills == 0)
    }

    @Test func thePersonsTapOpensTheSystemsSettings() async {
        let (model, backend, _) = await VideoChoicesTests.model(bytes: nil)
        await model.send(.video(.openReservedStorageSettings))
        #expect(await backend.reservedSettingsOpenings == 1)
    }

    /// The simulated camera has the space it was given; it fills nothing and opens nothing.
    @Test func aCameraWithoutItNeedsNothing() async {
        let backend = SimulatedCaptureBackend(
            permission: .authorized, reservedStorage: Self.storage(20, 10), capturePreference: .bayerRAWWhereAvailable)
        await backend.fillReservedVideoStorage()
        await backend.openReservedVideoStorageSettings()
        #expect(await backend.reservedVideoStorage() == Self.storage(20, 10))
    }

    /// Keeps the reading an interface sees during a fill.
    @MainActor
    final class Seen {
        /// The reading.
        private(set) var storage: ReservedVideoStorage?

        /// Takes the model's reading.
        func take(_ model: CameraModel) { storage = model.video.reservedStorage }
    }
}
