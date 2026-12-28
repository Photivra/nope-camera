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
        #expect(choices.formats.map(\.format) == [.proResRAW, .appleLogProRes, .appleLogProRes422, .standard])
        #expect(choices.formats.map(\.needsDrive) == [true, false, false, false])
        #expect(Self.choices(hasDrive: true).formats.allSatisfy { !$0.needsDrive })
    }

    /// Where slow motion is, from the choice in use outward: its own rates, another size, another format.
    @Test func whereSlowMotionIsFound() {
        func found(_ options: [VideoFormatOption], hasDrive: Bool = false) -> VideoChoices.SlowMotion? {
            VideoChoices(
                settings: VideoPlanTests.settings {
                    $0.format = .appleLogProRes422
                    $0.resolution = .uhd4K
                }, options: options, app: VideoFixture.app, hasDrive: hasDrive, microphoneIsAllowed: true).slowMotion
        }
        let slow = VideoFixture.option(.appleLogProRes422), fast: [VideoFrameRate] = [30, 120]
        let small = VideoFixture.option(.appleLogProRes422, .hd1080, rates: fast)
        let standard = VideoFixture.option(.standard, rates: fast)
        #expect(found([VideoFixture.option(.appleLogProRes422, rates: fast), small]) == .offered(inSmallerSize: false))
        #expect(found([slow, small, standard]) == .inResolution(.hd1080))
        #expect(found([slow, standard, VideoFixture.option(.appleLogProRes, rates: fast)]) == .inFormat(.appleLogProRes))
        #expect(found([slow]) == .notOnThisLens, "60 fps isn't slow motion")
        #expect(found([]) == nil)
        let onADrive = VideoFixture.option(.appleLogProRes, rates: fast, storage: .externalDrive)
        #expect(found([slow, onADrive]) == nil, "only with a drive")
        #expect(found([slow, onADrive], hasDrive: true) == .inFormat(.appleLogProRes))
    }

    @Test func theSizesAndRatesAreThoseOfTheFormatInUse() {
        let log = Self.choices { $0.format = .appleLogProRes422 }
        #expect(log.resolutions == [.uhd4K, .hd1080], "largest first")
        #expect(log.frameRates == [24, 30, 60, 120])
        #expect(log.stabilizationLevels == [.standard, .cinematicExtended], "the weakest first")
        #expect(
            Self.choices {
                $0.format = .appleLogProRes422
                $0.frameRate = 60
            }.stabilizationLevels == [.standard], "those of the frame rate")
        let smaller = Self.choices {
            $0.format = .appleLogProRes422
            $0.resolution = .hd1080
        }
        #expect(smaller.frameRates == [24, 30, 60])
        #expect(smaller.stabilizationLevels.isEmpty)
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
        #expect(choices.resolutions.isEmpty && choices.frameRates.isEmpty && choices.stabilizationLevels.isEmpty)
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
    @Test(arguments: [
        (.uhd4K, .fps23_98, 707), (.uhd4K, .fps29_97, 884), (.uhd4K, .fps59_94, 1768), (.hd1080, .fps29_97, 220),
    ] as [(VideoResolution, VideoFrameRate, Double)])
    func theProResRateIsApples(resolution: VideoResolution, rate: VideoFrameRate, megabits: Double) throws {
        let settings = VideoPlanTests.settings { $0.frameRate = rate }
        let plan = try #require(
            VideoPlanTests.plan(settings, options: [VideoFixture.option(.appleLogProRes, resolution, rates: [rate])]))
        let measured = try #require(plan.estimatedBytesPerSecond) * 8 / 1_000_000
        #expect(abs(measured / megabits - 1) < 0.01)
    }

    /// Each ProRes codec is counted at the rate of Apple's table for 4K at 29.97 frames a second, and
    /// each ProRes RAW codec at the upper end of what Apple says about it: ProRes RAW HQ at ProRes
    /// 4444's rate, ProRes RAW at ProRes 422 HQ's.
    @Test(arguments: [
        (.proResRAWHQ, 1326), (.proResRAW, 884), (.appleLog2ProRes, 884), (.appleLogProRes, 884), (.standardProRes, 884),
        (.appleLog2ProRes422, 589), (.appleLogProRes422, 589), (.standardProRes422, 589), (.appleLog2ProResLT, 410),
        (.appleLogProResLT, 410), (.standardProResLT, 410), (.appleLog2ProResProxy, 182), (.appleLogProResProxy, 182),
        (.standardProResProxy, 182),
    ] as [(VideoFormat, Double)])
    func eachProResCodecHasItsTableRate(format: VideoFormat, megabits: Double) throws {
        let plan = try #require(
            VideoPlanTests.plan(
                VideoPlanTests.settings { $0.frameRate = 30 }, options: [VideoFixture.option(format, rates: [30])]))
        let measured = try #require(plan.estimatedBytesPerSecond) * 8 / 1_000_000
        #expect(abs(measured / megabits - 1) < 0.01)
        #expect(VideoPlan.tableMegabitsPerSecond(of: format.codec) == megabits)
    }

    /// HEVC has no rate in the table: the app asks for its own.
    @Test func hevcHasNoTableRate() {
        #expect(VideoPlan.tableMegabitsPerSecond(of: .hevc) == nil && VideoPlan.bitsPerPixel(of: .hevc) == nil)
    }

    /// Each format on the list says about how large its files are with the other choices as they are;
    /// one that can't be recorded now says nothing.
    @Test func eachFormatOnTheListHasItsOwnSize() throws {
        let options = [
            VideoFixture.option(.proResRAW, rates: [30], storage: .externalDrive), VideoFixture.option(.appleLogProRes, rates: [30]),
            VideoFixture.option(.appleLogProResProxy, rates: [30]), VideoFixture.option(.standard, rates: [30]),
        ]
        let app = VideoOptions(
            offeredFormats: Set(VideoFormat.allCases), preferredFormats: [.appleLogProRes], hevcDataRate: .high,
            clipNames: VideoFixture.clipNames)
        let choices = VideoChoices(
            settings: VideoPlanTests.settings { $0.frameRate = 30 }, options: options, app: app, hasDrive: false,
            microphoneIsAllowed: true)
        let megabits = choices.formats.map { $0.estimatedBytesPerSecond.map { ($0 * 8 / 1_000_000).rounded() } }
        #expect(choices.formats.map(\.format) == [.proResRAW, .appleLogProRes, .appleLogProResProxy, .standard])
        #expect(megabits == [nil, 885, 182, 100], "ProRes RAW needs a drive that isn't there")
        let plan = try #require(choices.plan)
        #expect(plan.format == .appleLogProRes)
        #expect(choices.formats.first { $0.format == plan.format }?.estimatedBytesPerSecond == plan.estimatedBytesPerSecond)
    }

    /// HEVC is counted at the rate the encoder is asked for; a rate left to iOS is unknown.
    @Test func hevcHasTheRateItIsAskedFor() async throws {
        let format = VideoFormat.standard
        let options = [VideoFixture.option(format, rates: [30])]
        let high = VideoOptions(offeredFormats: [format], preferredFormats: [], hevcDataRate: .high, clipNames: VideoFixture.clipNames)
        #expect(try #require(VideoPlanTests.plan(options: options, app: high)).estimatedBytesPerSecond == 12_500_000)
        #expect(try #require(VideoPlanTests.plan(options: options)).estimatedBytesPerSecond == nil)
        // Uncompressed sound adds its samples: 3 bytes for each channel, 48,000 times a second.
        for (channels, bytes) in [(VideoSettings.SoundChannels.stereo, 288_000.0), (.mono, 144_000)] {
            let settings = VideoPlanTests.settings {
                $0.recordsUncompressedSound = true
                $0.soundChannels = channels
            }
            #expect(try #require(VideoPlanTests.plan(settings, options: options, app: high)).estimatedBytesPerSecond == 12_500_000 + bytes)
        }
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

    /// A recording saved with and without its picture style is two files.
    @Test func aSecondFileHalvesTheTimeLeft() async throws {
        let (model, _, _) = await Self.model(bytes: 12_500_000_000, format: .standard)
        model.video.options = VideoOptions(offeredFormats: [.standard], preferredFormats: [], hevcDataRate: .high, clipNames: VideoFixture.clipNames)
        model.video.pictureStyleOptions = PhotoSaverStyleTests.options
        await model.send(.video(.setSettings(VideoSettings())))
        let one = try #require(model.recordingSecondsLeft(at: .now))
        #expect(abs(one - 1000) < 1)
        let style = try PhotoSaverStyleTests.style()
        model.pictureStyles = PictureStyleLibrary(styles: [style], capacity: 1)
        model.saveSettings.chosenPictureStyle = style.id
        #expect(model.recordingSecondsLeft(at: .now) == one)
        var settings = VideoSettings()
        settings.alsoSavesUnmodified = true
        await model.send(.video(.setSettings(settings)))
        let two = try #require(model.recordingSecondsLeft(at: .now))
        #expect(abs(two - one / 2) < 0.001)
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
