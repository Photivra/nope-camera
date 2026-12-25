import AVFoundation
import Testing

@testable import NopeCapture
@_spi(NopeInternals) @testable import NopeCore

/// The times in a movie's headers, in files the system's own writer makes (docs/PRIVACY.md, "The
/// headers' times"). A functional test, because only these files show that iOS writes the times, and
/// that a video still plays, with the same picture, sound and timecode, once they are zero. How the
/// bytes are found and written is unit-tested in `NopeCoreTests`.
struct MovieHeaderTimesTests {
    typealias Movies = SystemMovieRewriterTests

    /// Where a copy goes: beside the recording.
    static let files = RecordingFiles(drive: nil)

    /// What a video may hold with these details on.
    static func plan(_ items: Set<MetadataItem> = [], timecode: MovieTimecode? = nil) -> MovieMetadataPlan {
        var settings = MetadataSettings()
        for item in items { settings.set(item, isOn: true) }
        var plan = MovieMetadataPlan(
            settings: settings,
            options: MovieMetadataOptions(
                policy: .documented, softwareName: "", appVersion: "", systemVersion: "", timecodeWithoutDate: .omitted),
            codec: .hevc, startedAt: Date(timeIntervalSince1970: 0), timeZone: .gmt, location: nil)
        plan.timecode = timecode
        return plan
    }

    /// What the project's reader finds in a file.
    static func inventory(_ url: URL) throws -> MovieInventory { MovieInventory(reading: try MovieFile(url: url)) }

    /// The movie's header and two for each track, which all hold a time in a file iOS wrote.
    static func headerCount(_ inventory: MovieInventory) -> Int { 1 + 2 * inventory.tracks.count }

    /// The file passed and holds no time, and AVFoundation can play it.
    static func expectBlankAndPlayable(_ prepared: MoviePreparer.Prepared, tracks: [String]) async throws {
        let inventory = try inventory(prepared.url)
        #expect(inventory.datedHeaders.isEmpty && inventory.problems.isEmpty)
        #expect(inventory.tracks.map(\.handler).sorted() == tracks)
        #expect(try await AVURLAsset(url: prepared.url).load(.isPlayable))
    }

    /// A recording that only holds the times is used as it is, without a copy: the bytes of its
    /// picture and sound stay the same.
    @Test func aRecordingsTimesAreBlankedInPlace() async throws {
        let source = try await Movies.movie([], hasSound: true)
        defer { try? FileManager.default.removeItem(at: source) }
        let before = try Self.inventory(source)
        #expect(before.datedHeaders.count == Self.headerCount(before), "iOS writes a time into every header")
        let (picture, sound) = (try await Movies.samples(source), try await Movies.samples(source, .audio))
        let prepared = try await MoviePreparer(rewriter: nil).prepare(source, plan: Self.plan(), files: Self.files)
        #expect(prepared.url == source)
        try await Self.expectBlankAndPlayable(prepared, tracks: ["soun", "vide"])
        #expect(try await Movies.samples(source) == picture)
        #expect(try await Movies.samples(source, .audio) == sound)
        #expect(try await Movies.frames(source).count == 30)
    }

    /// A copy made to leave details out has the same samples and the timecode, and no time.
    @Test func aCopyHasNoTimes() async throws {
        let source = try await Movies.movie([MovieMetadataItem(key: "com.apple.quicktime.model", text: "iPhone")], hasSound: true)
        defer { try? FileManager.default.removeItem(at: source) }
        let (picture, sound) = (try await Movies.samples(source), try await Movies.samples(source, .audio).reduce(Data(), +))
        let frames = try await Movies.frames(source)
        let prepared = try await MoviePreparer(rewriter: Movies.rewriter).prepare(
            source, plan: Self.plan(timecode: MovieTimecode(frameNumber: 108_005, frameRate: 30)), files: Self.files)
        defer { try? FileManager.default.removeItem(at: prepared.url) }
        #expect(prepared.url != source && prepared.hasPlannedTimecode)
        try await Self.expectBlankAndPlayable(prepared, tracks: ["soun", "tmcd", "vide"])
        #expect(try Self.inventory(prepared.url).tracks.compactMap(\.timecode).map(\.firstFrame) == [108_005])
        #expect(try await Movies.samples(prepared.url) == picture)
        #expect(try await Movies.samples(prepared.url, .audio).reduce(Data(), +) == sound)
        let after = try await Movies.frames(prepared.url)
        #expect(after.map(\.luma) == frames.map(\.luma) && after.map(\.time) == frames.map(\.time))
    }

    /// A video recorded through a LUT, written by the app's own writer: it passes the read-back as it is,
    /// with its sound, and keeps every frame.
    @Test func aVideoWithALookHasNoTimes() async throws {
        let url = Movies.newFile()
        defer { try? FileManager.default.removeItem(at: url) }
        let writer = try #require(LookMovieWriterTests.writer(url, hasSound: true))
        try await LookMovieWriterTests.record(30, from: 100, hasSound: true, to: writer)
        _ = try await LookMovieWriterTests.finish(writer).get()
        let before = try Self.inventory(url)
        #expect(!before.datedHeaders.isEmpty)
        var list = Self.plan().allowlist()
        list.allowsHeaderDates = true
        #expect(list.violations(in: before).isEmpty, "\(list.violations(in: before))")
        let prepared = try await MoviePreparer(rewriter: nil).prepare(url, plan: Self.plan(), files: Self.files)
        #expect(prepared.url == url)
        try await Self.expectBlankAndPlayable(prepared, tracks: ["soun", "vide"])
        let frames = try await Movies.frames(url)
        #expect(frames.count == 30 && frames.allSatisfy { abs($0.luma - 940) <= 8 })
    }

    /// A time-lapse, written by the app's own writer while it records.
    @Test func aTimeLapseHasNoTimes() async throws {
        let url = TimeLapseWriterTests.newFile()
        defer { try? FileManager.default.removeItem(at: url) }
        let timeLapse = TimeLapse(interval: 2, playbackRate: 25)
        let writer = try #require(
            TimeLapseWriter(
                url, timeLapse: timeLapse, cameraFrameRate: 1,
                settings: TimeLapseWriter.videoSettings(
                    TimeLapseWriterTests.settings, codec: .hevc, timeLapse: timeLapse, bitsPerSecond: nil),
                rotation: 0, metadata: [], freeBytes: { nil }))
        for second in [0.0, 2, 4] { #expect(try await TimeLapseWriterTests.append(second, to: writer) == .written) }
        _ = try await TimeLapseWriterTests.finish(writer).get()
        let picture = try await Movies.samples(url)
        #expect(try !Self.inventory(url).datedHeaders.isEmpty)
        let prepared = try await MoviePreparer(rewriter: nil).prepare(url, plan: Self.plan(), files: Self.files)
        try await Self.expectBlankAndPlayable(prepared, tracks: ["vide"])
        #expect(try await Movies.samples(url) == picture)
        #expect(try await TimeLapseWriterTests.times(url, rate: 25) == [0, 1, 2])
    }

    /// With the date and its time zone kept, the headers keep their times.
    @Test func theTimesStayWithTheDate() async throws {
        let source = try await Movies.movie([])
        defer { try? FileManager.default.removeItem(at: source) }
        let prepared = try await MoviePreparer(rewriter: Movies.rewriter).prepare(
            source, plan: Self.plan([.dateAndTime, .timeZone]), files: Self.files)
        defer { try? FileManager.default.removeItem(at: prepared.url) }
        let inventory = try Self.inventory(prepared.url)
        #expect(inventory.datedHeaders.count == Self.headerCount(inventory))
    }
}
