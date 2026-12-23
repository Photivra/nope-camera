import Foundation
import Testing

@testable import NopeCore

/// What Settings offers for a lens, and how long a recording can go on.
@MainActor
struct VideoChoicesTests {
    /// The choices of a lens with every format, of which RAW needs a drive (``VideoPlanTests/options``).
    static func choices(hasDrive: Bool = false, _ change: (inout VideoSettings) -> Void = { _ in }) -> VideoChoices {
        VideoChoices(
            settings: VideoPlanTests.settings(change), options: VideoPlanTests.options, app: VideoFixture.app,
            hasDrive: hasDrive, microphoneIsAllowed: true)
    }

    /// A model running in Video with some free storage, on a lens that records ProRes in 4K.
    static func model(
        bytes: Int64?, format: VideoFormat = .appleLogProRes, clock: @escaping @Sendable () -> ContinuousClock.Instant = { .now }
    ) async -> (CameraModel, ScriptedVideoBackend, FakeStatusReader) {
        let backend = ScriptedVideoBackend(
            recordable: VideoCapabilities(options: ["wide": [VideoFixture.option(format, rates: [30])]]))
        let reader = FakeStatusReader(bytes: bytes)
        let model = CameraModel(
            driveOptions: .test, timingOptions: .test, backend: backend, saver: nil, now: clock, deviceStatusReader: reader)
        model.video.options = VideoFixture.app
        model.video.saver = FakeRecordingSaver()
        await model.send(.start)
        await model.send(.video(.setMode(.video)))
        return (model, backend, reader)
    }

    // MARK: - The choices

    @Test func aFormatThatNeedsADriveIsListedAndMarked() {
        let choices = Self.choices()
        #expect(choices.formats.map(\.format) == [.proResRAW, .appleLogProRes, .appleLogHEVC, .standard])
        #expect(choices.formats.map(\.needsDrive) == [true, false, false, false])
        #expect(Self.choices(hasDrive: true).formats.allSatisfy { !$0.needsDrive })
    }

    @Test func theSizesAndRatesAreThoseOfTheFormatInUse() {
        let log = Self.choices { $0.format = .appleLogHEVC }
        #expect(log.resolutions == [.uhd4K, .hd1080], "largest first")
        #expect(log.frameRates == [24, 30, 60, 120])
        #expect(log.offersStabilization)
        let smaller = Self.choices {
            $0.format = .appleLogHEVC
            $0.resolution = .hd1080
        }
        #expect(smaller.frameRates == [24, 30, 60])
        #expect(!smaller.offersStabilization)
        // The 4K ProRes option needs a drive, so only the smaller size is offered without one.
        #expect(Self.choices().resolutions == [.hd1080])
        #expect(Self.choices(hasDrive: true).resolutions == [.uhd4K, .hd1080])
    }

    /// The camera lists 4K ProRes twice, for a drive and for the device: one size.
    @Test func aSizeIsListedOnce() {
        let options = [
            VideoFixture.option(.appleLogProRes, rates: [30, 60], storage: .externalDrive),
            VideoFixture.option(.appleLogProRes, rates: [30]),
        ]
        let choices = VideoChoices(
            settings: .neutral, options: options, app: VideoFixture.app, hasDrive: true, microphoneIsAllowed: true)
        #expect(choices.resolutions == [.uhd4K])
        #expect(choices.frameRates == [30, 60])
    }

    @Test func withNothingToRecordTheListStillSaysWhy() {
        let choices = VideoChoices(
            settings: .neutral, options: [VideoFixture.option(.proResRAW, storage: .externalDrive)], app: VideoFixture.app,
            hasDrive: false, microphoneIsAllowed: true)
        #expect(choices.plan == nil)
        #expect(choices.formats == [.init(format: .proResRAW, needsDrive: true)])
        #expect(choices.resolutions.isEmpty && choices.frameRates.isEmpty && !choices.offersStabilization)
    }

    @Test func theModelGivesALensItsChoices() async throws {
        let (model, _, _) = await Self.model(bytes: nil)
        let wide = try #require(model.selectedLens)
        var settings = VideoSettings.neutral
        settings.frameRate = 24
        #expect(model.video.choices(for: wide, settings: settings)?.plan == model.video.plan(for: wide))
        model.video.options = nil
        #expect(model.video.choices(for: wide, settings: settings) == nil)
        #expect(model.video.plan(for: wide) == nil)
    }

    /// Settings shows the lens in use, or one that records where that one can't.
    @Test func settingsShowsALensThatRecords() async {
        let (model, _, _) = await Self.model(bytes: nil)
        #expect(model.videoSettingsLens?.id == "wide")
        await model.send(.video(.setMode(.photo)))
        await model.send(.selectLens("tele"))
        #expect(model.selectedLens?.id == "tele")
        #expect(model.videoSettingsLens?.id == "wide")
        #expect(VideoModelTests.model(ScriptedVideoBackend()).videoSettingsLens == nil, "before the camera is read")
    }

    // MARK: - The time left

    /// The white paper's table (April 2022), in megabits a second, within 1%.
    @Test(arguments: [(VideoResolution.uhd4K, 24, 707.0), (.uhd4K, 30, 884), (.uhd4K, 60, 1768), (.hd1080, 30, 220)])
    func theProResRateIsApples(resolution: VideoResolution, rate: Int, megabits: Double) throws {
        let settings = VideoPlanTests.settings { $0.frameRate = rate }
        let plan = try #require(
            VideoPlanTests.plan(settings, options: [VideoFixture.option(.appleLogProRes, resolution, rates: [rate])]))
        // The table's 24, 30 and 60 are 23.976, 29.97 and 59.94.
        let measured = try #require(plan.estimatedBytesPerSecond) * 8 / 1_000_000 / 1.001
        #expect(abs(measured / megabits - 1) < 0.01)
    }

    @Test(arguments: [VideoFormat.proResRAW, .appleLogHEVC, .appleLog2HEVC, .standard])
    func aFormatWithoutAPublishedRateHasNoEstimate(format: VideoFormat) async throws {
        #expect(try #require(VideoPlanTests.plan(options: [VideoFixture.option(format)])).estimatedBytesPerSecond == nil)
        let (model, _, _) = await Self.model(bytes: 1_000_000_000, format: format)
        #expect(model.recordingSecondsLeft(at: .now) == nil)
    }

    @Test func theTimeLeftFollowsTheFreeSpace() async throws {
        let (model, _, _) = await Self.model(bytes: 110_700_000_000)
        // About 110.7 megabytes a second.
        let seconds = try #require(model.recordingSecondsLeft(at: .now))
        #expect(abs(seconds - 1000) < 5)
        model.saveSettings.metadata.signsPhotos = true
        let signed = try #require(model.recordingSecondsLeft(at: .now))
        #expect(abs(signed - seconds / 2) < 0.001, "room for the signed copy")
        let (unknown, _, _) = await Self.model(bytes: nil)
        #expect(unknown.recordingSecondsLeft(at: .now) == nil)
    }

    @Test func theTimeLeftCountsDownFromTheStart() async throws {
        let start = ContinuousClock.now
        let (model, backend, reader) = await Self.model(bytes: 110_700_000_000, clock: { start })
        let events = Task { await model.observeEvents() }
        defer { events.cancel() }
        let atStart = try #require(model.recordingSecondsLeft(at: start))
        await model.send(.video(.startRecording))
        // The storage read again meanwhile doesn't count the recording twice.
        reader.bytes = 1
        model.deviceStatus.refresh()
        #expect(model.recordingSecondsLeft(at: start) == atStart)
        #expect(try #require(model.recordingSecondsLeft(at: start + .seconds(60))) == atStart - 60)
        #expect(model.recordingSecondsLeft(at: start + .seconds(100_000)) == 0)
        await model.send(.video(.stopRecording))
        #expect(model.recordingSecondsLeft(at: start) == atStart, "while the file is finished")
        // Saved: the free space is read again.
        reader.bytes = 0
        backend.emit(.recordingFinished(VideoModelTests.movie()))
        while model.recordingSecondsLeft(at: start) != 0 { await Task.yield() }
    }
}
