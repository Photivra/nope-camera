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

    /// A device that records ProRes inside only in this space, such as an iPhone 18 Pro.
    nonisolated static func required(_ capacity: Int64, _ remaining: Int64, isBusy: Bool = false) -> ReservedVideoStorage {
        ReservedVideoStorage(
            capacityBytes: capacity * 1_000_000_000, remainingBytes: remaining * 1_000_000_000, isBusy: isBusy, isRequired: true)
    }

    @Test func whereItIsRequiredProResNeedsEnoughOfIt() {
        #expect(Self.storage(0, 0).allowsProRes)
        #expect(!Self.required(0, 0).allowsProRes && !Self.required(50, 9).allowsProRes && Self.required(50, 10).allowsProRes)
        #expect(Self.required(50, 0, isBusy: true).allowsProRes, "it is being filled up")
        #expect(!Self.required(0, 0, isBusy: true).allowsProRes)
    }

    /// Without the space ProRes is a drive's; HEVC isn't touched. The interface can say which would do.
    @Test func withoutTheRequiredSpaceProResNeedsADrive() {
        let options = [VideoFixture.option(.proResRAW, storage: .externalDrive), VideoFixture.option(.appleLogProRes), VideoFixture.option(.standard)]
        func choices(hasDrive: Bool = false, inside: Bool) -> VideoChoices {
            VideoChoices(
                settings: .neutral, options: options, app: VideoFixture.app, hasDrive: hasDrive, microphoneIsAllowed: true,
                recordsProResInside: inside)
        }
        let without = choices(inside: false)
        #expect(without.plan?.format == .standard)
        #expect(without.formats.map(\.needsDrive) == [true, true, false])
        #expect(without.formats.map(\.needsReservedStorage) == [false, true, false])
        #expect(choices(inside: true).plan?.format == .appleLogProRes)
        #expect(choices(inside: true).formats.allSatisfy { !$0.needsReservedStorage })
        #expect(choices(hasDrive: true, inside: false).plan?.format == .appleLogProRes)
        #expect(choices(hasDrive: true, inside: false).formats.allSatisfy { !$0.needsDrive && !$0.needsReservedStorage })
    }

    /// A camera that needs the space for ProRes, in Video.
    static func modelThatNeedsIt(_ storage: ReservedVideoStorage) async -> (CameraModel, ScriptedVideoBackend) {
        let backend = ScriptedVideoBackend(
            recordable: VideoCapabilities(options: ["wide": [VideoFixture.option(.appleLogProRes), VideoFixture.option(.standard)]]))
        await backend.setReserved(storage)
        let model = CameraModel(
            driveOptions: .test, timingOptions: .test, backend: backend, saver: nil, now: { .now },
            deviceStatusReader: FakeStatusReader(bytes: 1_000_000_000_000))
        model.video.options = VideoFixture.app
        model.video.saver = FakeRecordingSaver()
        await model.send(.start)
        await model.send(.video(.setMode(.video)))
        return (model, backend)
    }

    /// The space isn't set up: Video starts in a format that records, never in ProRes, and in ProRes once
    /// the person has set it up. An iPhone 18 Pro ended the app at the first recording (2026-12-29).
    @Test func theCameraStartsInAFormatTheDeviceRecords() async {
        let (model, backend) = await Self.modelThatNeedsIt(Self.required(0, 0))
        #expect(await backend.videoStarts.map(\.plan.format) == [.standard])
        await model.send(.video(.startRecording))
        #expect(await backend.recordingStarts == 1, "HEVC needs none of it")
        await model.send(.video(.stopRecording))
        model.video.state = .idle
        await backend.setReserved(Self.required(50, 50))
        await model.send(.video(.readReservedStorage))
        #expect(await backend.videoStarts.last?.plan.format == .appleLogProRes && model.video.plan?.format == .appleLogProRes)
        await backend.setReserved(Self.required(50, 5))
        await model.send(.video(.readReservedStorage))
        #expect(model.video.plan?.format == .standard)
    }

    /// The space went away, or iOS is busy with it, since it was read: the camera isn't asked to record.
    @Test(arguments: [required(0, 0), required(50, 50, isBusy: true)])
    func aRecordingItCantTakeIsNotStarted(_ storage: ReservedVideoStorage) async {
        let (model, backend) = await Self.modelThatNeedsIt(Self.required(50, 50))
        await backend.setReserved(storage)
        await model.send(.video(.startRecording))
        #expect(model.video.state == .failed(.startFailed, nil))
        #expect(await backend.recordingStarts == 0)
    }

    /// The device was taken for one that records ProRes without the space, and refuses the recording:
    /// the start fails, the space is read again, now as required, and the camera goes on in a format
    /// that records. A recording then starts.
    @Test func aRefusedProResStartGoesOnInAFormatThatRecords() async {
        let backend = ScriptedVideoBackend(
            recordable: VideoCapabilities(options: ["wide": [VideoFixture.option(.appleLogProRes), VideoFixture.option(.standard)]]),
            recordingError: .formatRefused)
        await backend.setReserved(Self.storage(0, 0))
        let model = CameraModel(
            driveOptions: .test, timingOptions: .test, backend: backend, saver: nil, now: { .now },
            deviceStatusReader: FakeStatusReader(bytes: 1_000_000_000_000))
        model.video.options = VideoFixture.app
        model.video.saver = FakeRecordingSaver()
        await model.send(.start)
        await model.send(.video(.setMode(.video)))
        #expect(model.video.plan?.format == .appleLogProRes)
        await backend.setOnStartRecording { await backend.setReserved(Self.required(0, 0)) }
        await model.send(.video(.startRecording))
        #expect(model.video.state == .failed(.formatRefused, nil))
        #expect(model.video.reservedStorage == Self.required(0, 0))
        #expect(await backend.videoStarts.last?.plan.format == .standard && model.video.plan?.format == .standard)
    }

    /// A device that refuses ProRes and has no such space to blame, as an iPad may: the camera says that
    /// the format didn't start, and keeps the format the person chose.
    @Test func aRefusedProResStartKeepsTheChosenFormat() async {
        let backend = ScriptedVideoBackend(
            recordable: VideoCapabilities(options: ["wide": [VideoFixture.option(.appleLogProRes), VideoFixture.option(.standard)]]),
            recordingError: .formatRefused)
        let model = CameraModel(
            driveOptions: .test, timingOptions: .test, backend: backend, saver: nil, now: { .now },
            deviceStatusReader: FakeStatusReader(bytes: 1_000_000_000_000))
        model.video.options = VideoFixture.app
        model.video.saver = FakeRecordingSaver()
        await model.send(.start)
        await model.send(.video(.setMode(.video)))
        await model.send(.video(.startRecording))
        #expect(model.video.state == .failed(.formatRefused, nil))
        #expect(model.video.reservedStorage == nil && model.video.plan?.format == .appleLogProRes)
    }

    /// A failed HEVC start reads nothing again: the space has no part in it.
    @Test func aFailedHEVCStartLeavesTheSpaceAlone() async {
        let backend = ScriptedVideoBackend(
            recordable: VideoCapabilities(options: ["wide": [VideoFixture.option(.standard)]]), recordingError: .startFailed)
        await backend.setReserved(Self.storage(0, 0))
        let model = CameraModel(
            driveOptions: .test, timingOptions: .test, backend: backend, saver: nil, now: { .now },
            deviceStatusReader: FakeStatusReader(bytes: 1_000_000_000_000))
        model.video.options = VideoFixture.app
        model.video.saver = FakeRecordingSaver()
        await model.send(.start)
        await model.send(.video(.setMode(.video)))
        await backend.setOnStartRecording { await backend.setReserved(Self.required(0, 0)) }
        await model.send(.video(.startRecording))
        #expect(model.video.state == .failed(.startFailed, nil))
        #expect(model.video.reservedStorage == Self.storage(0, 0))
    }

    /// The record button waits for the space to be filled up, and the camera keeps ProRes meanwhile.
    @Test func aRecordingWaitsForTheFill() async {
        let (model, backend) = await Self.modelThatNeedsIt(Self.required(50, 50))
        let starts = await backend.videoStarts.count
        await backend.setReserved(Self.required(50, 5))
        model.fillReservedStorage()
        await model.send(.video(.startRecording))
        #expect(await backend.reservedFills == 1)
        #expect(await backend.recordingStarts == 1)
        #expect(await backend.videoStarts.count == starts)
        #expect(model.video.reservedStorage == Self.required(50, 50))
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
        #expect(seen.storage == ReservedVideoStorage(capacityBytes: 100_000_000_000, remainingBytes: 40_000_000_000, activities: [.filling]))
        #expect(!model.video.reservedStorageWasNotFilled)
    }

    /// What iOS does with the space makes it busy, and an interface can say which it is.
    @Test func whatIOSDoesWithItMakesItBusy() {
        for activity in ReservedVideoStorage.Activity.allCases {
            let storage = ReservedVideoStorage(capacityBytes: 50_000_000_000, remainingBytes: 50_000_000_000, activities: [activity])
            #expect(storage.isBusy && storage.activities == [activity] && !storage.isUsed(for: .proRes422HQ))
        }
        #expect(Self.storage(50, 50).activities.isEmpty && !Self.storage(50, 50).isBusy)
        #expect(Self.storage(50, 50, isBusy: true).activities.isEmpty, "busy for a reason iOS didn't name")
    }

    /// Short: some was used and iOS isn't filling it.
    @Test func itIsShortWhileSomeIsMissing() {
        #expect(Self.storage(50, 20).isShort)
        #expect(!Self.storage(50, 50).isShort)
        #expect(!Self.storage(50, 20, isBusy: true).isShort)
        #expect(!Self.storage(0, 0).isShort)
    }

    /// iOS couldn't fill it up again: the model says so, until a later reading finds it full.
    @Test func aFillThatFallsShortIsReported() async {
        let (model, backend, _) = await VideoChoicesTests.model(bytes: 1_000_000_000_000)
        await backend.setReserved(Self.storage(100, 40), fillsUp: false)
        model.fillReservedStorage()
        await model.reservedStorageFill?.value
        #expect(await backend.reservedFills == 1)
        #expect(model.video.reservedStorageWasNotFilled)
        #expect(model.video.reservedStorage == Self.storage(100, 40))
        await backend.setReserved(Self.storage(100, 100))
        await model.send(.video(.readReservedStorage))
        #expect(!model.video.reservedStorageWasNotFilled)
    }

    /// Filling it would leave too little for photos: it isn't asked for, and the model says that it is short.
    @Test func aFillThatWouldCrowdOutPhotosIsReported() async {
        let (model, backend, reader) = await VideoChoicesTests.model(bytes: 1_000_000_000_000)
        reader.bytes = 20_000_000_000
        await backend.setReserved(Self.storage(100, 40))
        model.fillReservedStorage()
        await model.reservedStorageFill?.value
        #expect(await backend.reservedFills == 0)
        #expect(model.video.reservedStorageWasNotFilled)
        await backend.setReserved(nil)
        await model.send(.video(.readReservedStorage))
        #expect(!model.video.reservedStorageWasNotFilled, "the space is gone")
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
