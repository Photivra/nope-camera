import Foundation
import Testing

@testable @_spi(NopeInternals) import NopeCore

/// How many frames a recording's file shows as missing, and that it says nothing when it can't tell.
struct MovieFrameTimesTests {
    typealias B = MovieBuilder
    typealias Run = MovieFrameTimes.Run

    /// Times of a track at 600 units a second: a frame at 30 frames a second lasts 20.
    static func times(_ durations: [Run], offsets: [Run]? = nil, start: Int? = nil, timescale: Int = 600) -> MovieFrameTimes {
        MovieFrameTimes(timescale: timescale, durations: durations, offsets: offsets, start: start)
    }
    static func dropped(_ track: [UInt8]..., rate: VideoFrameRate = 30) -> Int? {
        MovieReader.frameTimes(in: MovieData(B.movie(B.header("mvhd"), track.flatMap { $0 })))?.droppedFrames(frameRate: rate)
    }

    // MARK: - Counting

    @Test func aGapIsAsManyFramesAsFitInIt() {
        #expect(Self.times([Run(count: 90, value: 20)]).droppedFrames(frameRate: 30) == 0)
        let gaps = Self.times([Run(count: 30, value: 20), Run(count: 1, value: 40), Run(count: 30, value: 20), Run(count: 1, value: 80), Run(count: 1, value: 20)])
        #expect(gaps.droppedFrames(frameRate: 30) == 4)
        #expect(Self.times([Run(count: 90, value: 5)]).droppedFrames(frameRate: 120) == 0)
    }

    /// The camera's times vary a little, and the last frame may last a little longer.
    @Test func smallVariationsAreNoGaps() {
        let varied = Self.times([Run(count: 1, value: 29), Run(count: 1, value: 11), Run(count: 1, value: 20), Run(count: 1, value: 69)])
        #expect(varied.droppedFrames(frameRate: 30) == 0)
        #expect(Self.times([Run(count: 1, value: 30), Run(count: 1, value: 20)]).droppedFrames(frameRate: 30) == 1)
    }

    /// A last frame that lasts much too long stands in for the frames that never came. The first case is
    /// the picture of an iPhone 18 Pro's ProRes video on a slow drive: 16 frames are missing in it, and
    /// 24 at its end, over which its picture stands still.
    @Test func framesMissingAtTheEndCount() {
        let measured = [Run(count: 145, value: 20), Run(count: 1, value: 340), Run(count: 9, value: 20), Run(count: 1, value: 499)]
        #expect(Self.times(measured).droppedFrames(frameRate: 30) == 16 + 24)
        // From a tenth of a second on, at every rate: 3 frames at 30 a second, 24 at 240.
        func end(_ value: Int, _ rate: VideoFrameRate, frame: Int) -> Int? {
            Self.times([Run(count: 9, value: frame), Run(count: 1, value: value)], timescale: 2400).droppedFrames(frameRate: rate)
        }
        #expect(end(240, 30, frame: 80) == 0 && end(320, 30, frame: 80) == 3)
        #expect(end(240, 240, frame: 10) == 0 && end(250, 240, frame: 10) == 24)
        // Frames shown in another order: at 0, 20, 40 and 60, the last for 200.
        let reordered = Self.times(
            [Run(count: 3, value: 20), Run(count: 1, value: 200)],
            offsets: [Run(count: 1, value: 0), Run(count: 1, value: 40), Run(count: 2, value: -20)])
        #expect(reordered.droppedFrames(frameRate: 30) == 9)
        // A pause just before the end leaves its gap there too.
        #expect(Self.times([Run(count: 9, value: 20), Run(count: 1, value: 200)]).droppedFrames(frameRate: 30, pauses: [0.4]) == 0)
    }

    /// Frames stored in another order than they are shown in are put in order first. Shown at 0, 20, 40
    /// and 60, or with the one at 40 missing.
    @Test func framesAreCountedInTheOrderTheyAreShown() {
        let whole = Self.times(
            [Run(count: 4, value: 20)], offsets: [Run(count: 1, value: 0), Run(count: 1, value: 40), Run(count: 2, value: -20)])
        #expect(whole.droppedFrames(frameRate: 30) == 0)
        let gap = Self.times([Run(count: 3, value: 20)], offsets: [Run(count: 1, value: 0), Run(count: 1, value: 40), Run(count: 1, value: -20)])
        #expect(gap.droppedFrames(frameRate: 30) == 1)
    }

    /// A gap the movie leaves out before it starts isn't in the video.
    @Test func aGapBeforeTheStartIsNotCounted() {
        let runs = [Run(count: 1, value: 100), Run(count: 1, value: 20), Run(count: 1, value: 40), Run(count: 1, value: 20)]
        #expect(Self.times(runs).droppedFrames(frameRate: 30) == 5)
        #expect(Self.times(runs, start: 100).droppedFrames(frameRate: 30) == 1)
    }

    /// 29.97 frames a second for an hour, at its own units: none is missing, and one gap is one frame.
    @Test func aBroadcastRateDoesNotDriftIntoGaps() {
        let hour = Run(count: 107_892, value: 1001)
        #expect(Self.times([hour], timescale: 30_000).droppedFrames(frameRate: .fps29_97) == 0)
        let gap = [hour, Run(count: 1, value: 2002), Run(count: 9, value: 1001)]
        #expect(Self.times(gap, timescale: 30_000).droppedFrames(frameRate: .fps29_97) == 1)
    }

    /// The gap at a pause is no missing frame; every other gap is. Frames play at 0.5 s, 1 s and so on:
    /// a gap of 3 frames at 1 s and one of 1 frame at 4 s.
    @Test func aPauseIsNoMissingFrame() {
        let runs = [Run(count: 30, value: 20), Run(count: 1, value: 80), Run(count: 85, value: 20), Run(count: 1, value: 40), Run(count: 30, value: 20)]
        let times = Self.times(runs)
        #expect(times.droppedFrames(frameRate: 30) == 4)
        #expect(times.droppedFrames(frameRate: 30, pauses: [1.02]) == 1)
        #expect(times.droppedFrames(frameRate: 30, pauses: [1, 4]) == 0)
        #expect(times.droppedFrames(frameRate: 30, pauses: [2.5]) == 4, "no gap near it")
        #expect(times.droppedFrames(frameRate: 30, pauses: [1, 1.1]) == 1, "two pauses, one gap")
        // Times count from where the movie starts.
        #expect(Self.times(runs, start: 1200).droppedFrames(frameRate: 30, pauses: [2]) == 0)
        // Of two gaps near a pause the larger is the pause's.
        let close = Self.times([Run(count: 10, value: 20), Run(count: 1, value: 40), Run(count: 1, value: 100), Run(count: 9, value: 20)])
        #expect(close.droppedFrames(frameRate: 30, pauses: [0.35]) == 1)
    }

    /// Unknown is never none.
    @Test func whatCannotBeToldIsUnknown() {
        let fine = [Run(count: 3, value: 20)]
        #expect(Self.times(fine, timescale: 0).droppedFrames(frameRate: 30) == nil)
        #expect(Self.times([Run(count: 1, value: 20)]).droppedFrames(frameRate: 30) == nil)
        #expect(Self.times([]).droppedFrames(frameRate: 30) == nil)
        #expect(Self.times([], offsets: []).droppedFrames(frameRate: 30) == nil)
        #expect(Self.times([Run(count: MovieFrameTimes.maximumFrames + 1, value: 20)]).droppedFrames(frameRate: 30) == nil)
        #expect(Self.times(fine, offsets: [Run(count: 2, value: 0)]).droppedFrames(frameRate: 30) == nil)
    }

    @Test func ofTwoFilesTheOneThatMissesMoreCounts() {
        #expect(MovieFrameTimes.most(2, 5) == 5 && MovieFrameTimes.most(0, 0) == 0)
        #expect(MovieFrameTimes.most(nil, 3) == 3 && MovieFrameTimes.most(3, nil) == 3)
        #expect(MovieFrameTimes.most(nil, 0) == nil && MovieFrameTimes.most(0, nil) == nil && MovieFrameTimes.most(nil, nil) == nil)
    }

    // MARK: - Reading a file

    @Test func aFilesTablesAreRead() {
        let gap = B.runs("stts", [(10, 20), (1, 60), (5, 20)])
        #expect(Self.dropped(B.timed(gap)) == 2)
        #expect(Self.dropped(B.timed(gap, header: B.mediaHeader(version: 1))) == 2)
        #expect(Self.dropped(B.timed(gap, header: B.mediaHeader(timescale: 1200))) == 1)
        #expect(Self.dropped(B.sound, B.timed(gap), B.timed(B.runs("stts", [(9, 90)]))) == 2, "the first picture track")
        let offsets = B.runs("ctts", [(1, 0), (1, 40), (1, -20)])
        #expect(Self.dropped(B.timed(B.runs("stts", [(3, 20)]), offsets: offsets)) == 1)
    }

    @Test(arguments: [0, 1]) func theStartOfTheMovieIsRead(version: Int) {
        let runs = B.runs("stts", [(1, 100), (1, 20), (1, 40), (1, 20)])
        #expect(Self.dropped(B.timed(runs, edits: B.edits([0], version: version))) == 5)
        #expect(Self.dropped(B.timed(runs, edits: B.edits([-1, 100], version: version))) == 1)
        #expect(Self.dropped(B.timed(runs, edits: B.edits([], version: version))) == 5)
        #expect(Self.dropped(B.timed(runs, edits: B.edits([0, 100], version: version))) == nil, "two parts")
        #expect(Self.dropped(B.timed(runs, edits: B.edits([0, -1], version: version))) == nil, "a gap of its own")
    }

    /// A table that is missing, cut off or too large says nothing, and is no problem with the file.
    @Test func anUnreadableTableIsUnknown() {
        let fine = B.runs("stts", [(3, 20)]), cut = [UInt8]([0, 0, 0, 0, 0, 0, 0, 9, 1])
        #expect(Self.dropped(B.timed(fine)) == 0)
        #expect(Self.dropped(B.timed(nil)) == nil)
        #expect(Self.dropped(B.timed(B.box("stts", B.zero4))) == nil)
        #expect(Self.dropped(B.timed(B.box("stts", cut))) == nil)
        #expect(Self.dropped(B.timed(fine, offsets: B.box("ctts", cut))) == nil)
        #expect(Self.dropped(B.timed(fine, edits: B.box("elst", cut))) == nil)
        #expect(Self.dropped(B.timed(fine, header: nil)) == nil)
        #expect(Self.dropped(B.timed(fine, header: B.box("mdhd", Array(repeating: 0, count: 12)))) == nil)
        #expect(Self.dropped(B.timed(B.box("stts", Array(repeating: 0, count: MovieReader.maximumTimes + 1)))) == nil)
        #expect(Self.dropped(B.sound) == nil)
        #expect(MovieReader.frameTimes(in: MovieData([1, 2, 3])) == nil)
        #expect(MovieInventory(reading: MovieData(B.movie(B.header("mvhd"), B.timed(B.box("stts", cut))))).problems.isEmpty)
    }

    /// Any damage gives a count or nothing, never a crash.
    @Test func damagedTablesAreHarmless() {
        let movie = B.movie(
            B.header("mvhd"),
            B.timed(B.runs("stts", [(3, 20), (2, 40)]), offsets: B.runs("ctts", [(5, 0)]), edits: B.edits([-1, 0], version: 1)))
        for index in movie.indices {
            for value in [UInt8(0), 0x7F, 0xFF] {
                var damaged = movie
                damaged[index] = value
                #expect((MovieReader.frameTimes(in: MovieData(damaged))?.droppedFrames(frameRate: 240) ?? 0) >= 0)
            }
        }
    }

    // MARK: - Saving

    static func movie(_ runs: [(Int, Int)]) -> [UInt8] { B.movie(B.header("mvhd"), B.timed(B.runs("stts", runs))) }

    @Test func aSavedRecordingSaysHowManyFramesAreMissing() async throws {
        for (bytes, count) in [(Self.movie([(5, 20)]), 0), (Self.movie([(5, 20), (1, 60), (2, 20)]), 2), (B.clean, nil)] {
            let saved = try await RecordingSaverTests.save(bytes, library: .init()).result.get()
            #expect(saved.droppedFrames == count)
        }
    }

    /// A pause the camera noted is left out of a saved recording's count.
    @Test func aSavedRecordingsPauseIsNotCounted() async throws {
        for (pauses, count) in [([], 2), ([0.2], 0), ([.nan], 2)] as [([Double], Int)] {
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).mov")
            try Data(Self.movie([(5, 20), (1, 60), (2, 20)])).write(to: url)
            let plan = try #require(
                VideoPlan(
                    settings: .neutral, options: [VideoFixture.option(.standard)], app: VideoFixture.app, hasDrive: false,
                    microphoneIsAllowed: true))
            let saver = RecordingSaver(library: RecordingSaverTests.FakeMovieLibrary(), rewriter: nil, signer: nil)
            let saved = try await saver.save(
                RecordedMovie(url: url, duration: 1, byteCount: 1, pauses: pauses), plan: plan, end: .person,
                settings: SaveSettings(), details: MovieMetadataPlanTests.plan([], codec: .hevc), to: .photos) { _ in }
            #expect(saved.droppedFrames == count)
        }
    }

    /// The other file counts too, except one that isn't saved.
    @Test func bothFilesOfARecordingCount() async throws {
        let whole = Self.movie([(5, 20)]), gap = Self.movie([(1, 40), (4, 20)])
        let refused = B.movie(B.header("mvhd"), B.timed(B.runs("stts", [(9, 80)])), B.metadata([("com.a", "b")]))
        func save(_ first: [UInt8], _ second: [UInt8]) async throws -> SavedRecording {
            try await RecordingSaverTests.save(first, library: .init(), hasLook: true, beside: .file(second)).result.get()
        }
        func expect(_ first: [UInt8], _ second: [UInt8], _ count: Int?, in file: RecordingFile?) async throws {
            let saved = try await save(first, second)
            #expect(saved.droppedFrames == count && saved.droppedFramesFile == file && saved.missesFrames == ((count ?? 0) > 0))
        }
        try await expect(whole, gap, 1, in: .unmodified)
        try await expect(gap, whole, 1, in: .recording)
        try await expect(gap, gap, 1, in: nil)
        try await expect(whole, whole, 0, in: nil)
        try await expect(gap, B.clean, 1, in: .recording)
        try await expect(whole, B.clean, nil, in: nil)
        let alone = try await save(whole, refused)
        #expect(alone.unmodified == .failed && alone.droppedFrames == 0 && alone.droppedFramesFile == nil)
        let other = try await save(refused, gap)
        #expect(other.unmodified == .off && other.droppedFrames == 1 && other.droppedFramesFile == nil)
    }

    /// A time-lapse's file has a frame at every time, so only the camera knows.
    @Test func aTimeLapseCountsWhatTheCameraMissed() async throws {
        var settings = VideoSettings.neutral
        settings.isTimeLapse = true
        let plan = try #require(
            VideoPlan(
                settings: settings, options: [VideoFixture.option(.standard)], app: VideoFixture.app, hasDrive: false,
                microphoneIsAllowed: true))
        for missed in [nil, 0, 4] {
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).mov")
            try Data(Self.movie([(1, 60), (4, 20)])).write(to: url)
            let saver = RecordingSaver(library: RecordingSaverTests.FakeMovieLibrary(), rewriter: nil, signer: nil)
            let saved = try await saver.save(
                RecordedMovie(url: url, duration: 1, byteCount: 1, missedFrames: missed), plan: plan, end: .person,
                settings: SaveSettings(), details: MovieMetadataPlanTests.plan([], codec: .hevc), to: .photos) { _ in }
            #expect(saved.droppedFrames == missed)
        }
    }
}
