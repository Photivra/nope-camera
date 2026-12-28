import Foundation
import Testing

@_spi(NopeInternals) @testable import NopeCore

/// Which frames a time-lapse takes, and which an automatic one keeps (V17).
struct TimeLapseTests {
    /// Runs a camera and returns the times of the frames taken, with the schedule.
    static func run(
        _ interval: Double?, seconds: Double, cameraFrameRate: Int = 30, dropping: (Double) -> Bool = { _ in false }
    ) -> (times: [Double], schedule: TimeLapseSchedule) {
        var schedule = TimeLapseSchedule(TimeLapse(interval: interval, playbackRate: 30), cameraFrameRate: VideoFrameRate(cameraFrameRate))
        var times: [Double] = []
        for frame in 0..<Int(seconds * Double(cameraFrameRate)) {
            let time = Double(frame) / Double(cameraFrameRate)
            guard !dropping(time), schedule.isDue(at: time) else { continue }
            schedule.take(at: time)
            times.append(time)
        }
        return (times, schedule)
    }

    @Test(arguments: [0.5, 1, 2, 5, 10, 30, 60]) func oneFrameIsTakenEachInterval(_ interval: Double) {
        let (times, schedule) = Self.run(interval, seconds: interval * 5)
        #expect(times.count == 5 && schedule.count == 5)
        for (index, time) in times.enumerated() { #expect(abs(time - Double(index) * interval) < 1.0 / 60) }
        #expect(schedule.selection == nil && schedule.missedCount == 0)
    }

    /// The camera's frames don't fall on the interval: the error doesn't add up.
    @Test func theSpacingDoesNotDrift() {
        let (times, _) = Self.run(0.5, seconds: 1000, cameraFrameRate: 25)
        #expect(times.count == 2000)
        for (index, time) in times.enumerated() { #expect(abs(time - Double(index) * 0.5) < 0.021) }
    }

    /// A late frame fills its slot; a slot without any stays empty and later ones keep their time.
    @Test func droppedFramesLeaveNoCopies() {
        let (times, schedule) = Self.run(1, seconds: 6) { (1.9..<2.5).contains($0) || (2.95..<4.5).contains($0) }
        #expect(times.count == 5, "the slot at 3 s stays empty")
        #expect(schedule.missedCount == 1)
        #expect(times.prefix(2) == [0, 1])
        #expect(abs(times[2] - 2.5) < 0.04 && abs(times[3] - 4.5) < 0.04 && times[4] == 5)
    }

    @Test func aShortAutomaticTimeLapseKeepsEveryFrame() {
        let (times, schedule) = Self.run(nil, seconds: 599)
        #expect(times.count == 1198)
        #expect(schedule.selection == nil)
    }

    /// However long it runs, what is kept is evenly spaced and plays 20 to 40 seconds.
    @Test(arguments: [600.0, 1500, 3600, 18_000]) func aLongAutomaticTimeLapseIsEvenlySpaced(_ seconds: Double) throws {
        let (times, schedule) = Self.run(nil, seconds: seconds, cameraFrameRate: 10)
        let selection = try #require(schedule.selection)
        #expect(selection.playbackRate == 30)
        #expect((600...1200).contains(selection.frames.count))
        #expect((20...40).contains(selection.duration))
        let kept = selection.frames.map { times[$0] }
        let gaps = zip(kept, kept.dropFirst()).map { $1 - $0 }
        #expect(kept.first == 0)
        #expect((gaps.max() ?? 0) - (gaps.min() ?? 1) < 1e-6)
        #expect(times.count < 6000, "the file stays small")
    }

    /// Of an automatic time-lapse, only the frames missing at the last spacing count: the others are left
    /// out of the file anyway.
    @Test func anAutomaticTimeLapseCountsWhatIsMissingAtItsLastSpacing() {
        #expect(TimeLapseSchedule(TimeLapse(interval: nil, playbackRate: 30), cameraFrameRate: 30).missedCount == 0)
        #expect(Self.run(nil, seconds: 100, cameraFrameRate: 10).schedule.missedCount == 0)
        #expect(Self.run(nil, seconds: 100, cameraFrameRate: 10) { (9.9..<11.5).contains($0) }.schedule.missedCount == 3)
        // Doubled once: a frame a second. Seconds 10 and 11 are missing.
        let (_, long) = Self.run(nil, seconds: 700, cameraFrameRate: 10) { (9.9..<11.5).contains($0) }
        #expect(long.selection != nil && long.missedCount == 2)
        #expect(Self.run(nil, seconds: 700, cameraFrameRate: 10).schedule.missedCount == 0)
    }

    @Test func unusableValuesAreRepaired() {
        var schedule = TimeLapseSchedule(TimeLapse(interval: 0, playbackRate: 0), cameraFrameRate: 0)
        #expect(schedule.isDue(at: -1))
        schedule.take(at: -1)
        #expect(schedule.count == 1)
        #expect(MovieFrameSelection(frames: [0, 1], playbackRate: 0).duration == 2)
    }

    /// The timecode counts the file's frames, and the screen stays awake: Auto-Lock would end it.
    @MainActor @Test func aTimeLapseRecordingKeepsTheScreenAwake() async throws {
        for isTimeLapse in [false, true] {
            let backend = ScriptedVideoBackend()
            let (model, events) = await VideoModelTests.recordingModel(backend)
            defer { events.cancel() }
            var settings = model.video.settings
            settings.isTimeLapse = isTimeLapse
            settings.timeLapsePlaybackRate = 24
            await model.send(.video(.setSettings(settings)))
            #expect(await backend.videoStarts.last?.plan.timeLapse == (isTimeLapse ? TimeLapse(interval: 2, playbackRate: 24) : nil))
            #expect(!model.keepsScreenForSeries && !model.keepsScreenForRecording)
            await model.send(.video(.startRecording))
            #expect(model.keepsScreenForSeries == isTimeLapse)
            #expect(model.keepsScreenForRecording)
            // Until the file is saved: it can't be read back once the phone is locked.
            model.video.state = .saving
            #expect(!model.keepsScreenForSeries && model.keepsScreenForRecording)
            model.video.state = .idle
            #expect(!model.keepsScreenForRecording)
        }
    }
}
