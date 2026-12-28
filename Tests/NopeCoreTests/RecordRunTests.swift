import Foundation
import Testing

@testable import NopeCore

/// Record Run timecode: each recording starts where the last saved one ended (issue #22).
@MainActor
struct RecordRunTests {
    /// A counter after a recording that started at a frame.
    static func run(_ frame: Int, _ rate: VideoFrameRate) -> RecordRun {
        RecordRun(end: MovieTimecode(frameNumber: frame, frameRate: rate))
    }

    // MARK: - The counter

    @Test func aRecordingStartsWhereTheLastOneEnded() {
        #expect(RecordRun.zero.start(at: 24).text == "00:00:00:00")
        #expect(RecordRun.zero.start(at: .fps59_94).text == "00:00:00;00")
        let first = RecordRun.after(MovieTimecode(frameNumber: 0, frameRate: 24), lasting: 10.5)
        #expect(first.start(at: 24).text == "00:00:10:12")
        let second = RecordRun.after(first.start(at: 24), lasting: 1)
        #expect(second.start(at: 24).text == "00:00:11:12")
    }

    /// The frames in the file, whatever the last digits of its length say, and at least none.
    @Test func theCounterMovesOnByTheFramesInTheFile() {
        let start = MovieTimecode(frameNumber: 0, frameRate: .fps29_97)
        // 1,800 frames at 30000/1001 last 60.06 s, and the next number after 00:00:59;29 is 00:01:00;02.
        for seconds in [60.06, 60.06 - 1e-6, 60.06 + 1e-6] {
            #expect(RecordRun.after(start, lasting: seconds).start(at: .fps29_97).text == "00:01:00;02")
        }
        #expect(RecordRun.after(start, lasting: 0.05).end.frameNumber == 2, "a frame begun is used")
        #expect(RecordRun.after(start, lasting: 0).end.frameNumber == 0)
        #expect(RecordRun.after(start, lasting: -1).end.frameNumber == 0)
    }

    @Test func itStartsAgainAfter24Hours() {
        let last = MovieTimecode(frameNumber: 24 * 3600 * 25 - 1, frameRate: 25)
        #expect(last.text == "23:59:59:24")
        #expect(RecordRun.after(last, lasting: 0.04).start(at: 25).text == "00:00:00:00")
        #expect(RecordRun(end: last).start(at: 30).text == "00:00:00:00", "the next whole second is the next day's")
    }

    /// Another rate counts frames differently: it starts at the next second no number of which is used.
    @Test func anotherFrameRateStartsAtTheNextWholeSecond() {
        #expect(Self.run(24 * 10 + 1, 24).start(at: 30).text == "00:00:11:00")
        #expect(Self.run(24 * 10, 24).start(at: 30).text == "00:00:10:00", "second 10 isn't used yet")
        #expect(Self.run(30 * 59 + 1, 30).start(at: .fps29_97).text == "00:01:00;02", "0 and 1 are left out there")
        #expect(Self.run(30 * 59 + 1, 30).start(at: .fps59_94).text == "00:01:00;04")
        #expect(Self.run(30 * 599 + 1, 30).start(at: .fps29_97).text == "00:10:00;00")
        // 00:01:00;02 is the first number of its second in drop-frame timecode.
        #expect(Self.run(1800, .fps29_97).start(at: 30).text == "00:01:00:00")
        #expect(Self.run(1801, .fps29_97).start(at: 30).text == "00:01:01:00")
    }

    /// The first timecode of a second is the smallest one with that second, at every rate.
    @Test(arguments: [24, 60, .fps23_98, .fps29_97, .fps59_94] as [VideoFrameRate])
    func theFirstTimecodeOfASecond(rate: VideoFrameRate) {
        for second in [0, 1, 59, 60, 61, 599, 600, 601, 660, 3600, 36_061, 86_399] {
            let first = MovieTimecode(startOfSecond: second, frameRate: rate)
            #expect(first.secondOfDay == second, "\(second)")
            if second > 0 {
                #expect(MovieTimecode(frameNumber: first.frameNumber - 1, frameRate: rate).secondOfDay == second - 1, "\(second)")
            }
        }
    }

    // MARK: - Stored

    @Test func theCountIsKeptOnTheDevice() {
        let store = InMemorySettingsStore()
        let settings = NopeSettings(store: store, configuration: .test), other = NopeSettings(store: store, configuration: .test)
        #expect(settings.recordRun == .zero)
        for run in [Self.run(77, .fps29_97), Self.run(5, 24)] {
            settings.setRecordRun(run)
            #expect(NopeSettings(store: store, configuration: .test).recordRun == run)
            #expect(other.reload() && other.recordRun == run)
        }
    }

    @Test func aCountThatCannotBeReadStartsAtZero() throws {
        let store = InMemorySettingsStore()
        for text in ["", "{}", "{\"frameNumber\":3}", "{\"frameNumber\":\"3\",\"frameRate\":24}"] {
            store.set(Data(text.utf8), forKey: NopeSettings.Key.recordRun)
            #expect(NopeSettings(store: store, configuration: .test).recordRun == .zero, "\(text)")
        }
        let past = try JSONDecoder().decode(RecordRun.self, from: Data("{\"frameNumber\":-1,\"frameRate\":25}".utf8))
        #expect(past.start(at: 25).text == "23:59:59:24", "brought inside a day")
    }

    /// Presets, Factory Defaults and the Lock Screen camera's copy keep the choice, never the count.
    @Test func presetsDoNotCarryTheCount() throws {
        let settings = NopeSettings(store: InMemorySettingsStore(), configuration: .test)
        settings.setRecordRun(Self.run(5, 24))
        var video = settings.video
        video.timecode = .recordRun
        settings.setVideo(video)
        let snapshot = try settings.makeSnapshot()
        settings.setRecordRun(Self.run(9, 24))
        video.timecode = .timeOfDay
        settings.setVideo(video)
        settings.apply(snapshot)
        #expect(settings.video.timecode == .recordRun && settings.recordRun == Self.run(9, 24))
    }

    // MARK: - The timecode

    /// Privacy: while the date detail is off, Record Run is set aside unless the app keeps it.
    @Test func theDateDetailSetsItAside() {
        let run = Self.run(90, 30)
        func text(_ items: Set<MetadataItem>, _ without: MovieMetadataOptions.TimecodeWithoutDate, keeps: Bool = false) -> String? {
            let options = MovieMetadataOptions(
                policy: .documented, softwareName: "", appVersion: "", timecodeWithoutDate: without,
                keepsRecordRunWithoutDate: keeps)
            return MovieMetadataPlanTests.plan(items, options: options)
                .timecode(.recordRun, frameRate: 30, at: MovieMetadataPlanTests.date, recordRun: run)?.text
        }
        for without in MovieMetadataOptions.TimecodeWithoutDate.allCases {
            #expect(text([.dateAndTime], without) == "00:00:03:00")
            #expect(text([], without, keeps: true) == "00:00:03:00")
        }
        #expect(text([], .fromZero) == "00:00:00:00")
        #expect(text([], .omitted) == nil)
        #expect(text([], .timeOfDay) == "00:00:03:00")
        #expect(!MovieMetadataOptions.nothing.keepsRecordRunWithoutDate)
        #expect(!MovieMetadataPlanTests.options().countsRecordRun(.timeOfDay, settings: MetadataSettings()))
    }

    // MARK: - The camera

    /// A model that records with Record Run at 30 fps, from a count.
    static func model(
        _ backend: ScriptedVideoBackend, saver: FakeRecordingSaver = FakeRecordingSaver(), from run: RecordRun, keepsDate: Bool = true
    ) async -> (CameraModel, Task<Void, Never>) {
        let (model, events) = await VideoModelTests.recordingModel(backend, saver: saver)
        model.video.metadataOptions = MovieMetadataPlanTests.options()
        model.saveSettings.metadata.set(.dateAndTime, isOn: keepsDate)
        var settings = VideoSettings()
        settings.timecode = .recordRun
        await model.send(.video(.setSettings(settings)))
        await model.send(.video(.setRecordRun(run)))
        return (model, events)
    }

    /// Records for the four seconds of `VideoModelTests.movie()`.
    static func record(_ model: CameraModel, _ backend: ScriptedVideoBackend, during: () async -> Void = {}) async {
        await model.send(.video(.startRecording))
        await during()
        backend.emit(.recordingFinished(VideoModelTests.movie()))
        await waitUntil { !model.video.state.isActive && model.video.state != .saving }
    }

    @Test func eachSavedRecordingMovesItOn() async {
        let backend = ScriptedVideoBackend(), saver = FakeRecordingSaver()
        let (model, events) = await Self.model(backend, saver: saver, from: Self.run(15, 30))
        defer { events.cancel() }
        await Self.record(model, backend)
        #expect(model.video.recordRun == Self.run(135, 30))
        await Self.record(model, backend)
        #expect(await saver.saved.map { $0.details.timecode?.text } == ["00:00:00:15", "00:00:04:15"])
        #expect(await saver.saved.allSatisfy { $0.details.countsRecordRun })
        #expect(model.video.recordRun == Self.run(255, 30))
    }

    @Test func aRecordingThatWasNotSavedDoesNotMoveIt() async {
        let backend = ScriptedVideoBackend()
        let (model, events) = await Self.model(backend, saver: FakeRecordingSaver(error: .saveFailed), from: Self.run(15, 30))
        defer { events.cancel() }
        await Self.record(model, backend)
        #expect(model.video.recordRun == Self.run(15, 30))
    }

    @Test func aRecordingThatDoesNotCountFromItDoesNotMoveIt() async {
        let backend = ScriptedVideoBackend(), saver = FakeRecordingSaver()
        let (model, events) = await Self.model(backend, saver: saver, from: Self.run(15, 30), keepsDate: false)
        defer { events.cancel() }
        await Self.record(model, backend)
        #expect(model.video.recordRun == Self.run(15, 30))
        #expect(await saver.saved.map { $0.details.timecode?.text } == ["00:00:00:00"])
    }

    /// Reset while a video records: the video keeps its start, and the next one starts at zero.
    @Test func aResetDuringARecordingStays() async {
        let backend = ScriptedVideoBackend(), saver = FakeRecordingSaver()
        let (model, events) = await Self.model(backend, saver: saver, from: Self.run(15, 30))
        defer { events.cancel() }
        await Self.record(model, backend) { await model.send(.video(.setRecordRun(.zero))) }
        #expect(await saver.saved.map { $0.details.timecode?.text } == ["00:00:00:15"])
        #expect(model.video.recordRun == .zero)
    }
}
