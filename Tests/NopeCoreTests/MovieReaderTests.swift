import Foundation
import Testing

@testable @_spi(NopeInternals) import NopeCore

/// Builds QuickTime movies box by box, for the read-back tests.
enum MovieBuilder {
    static func be(_ value: Int, _ size: Int) -> [UInt8] {
        (0..<size).reversed().map { UInt8(truncatingIfNeeded: value >> ($0 * 8)) }
    }
    static func box(_ type: String, _ payload: [UInt8]...) -> [UInt8] {
        let payload = payload.flatMap { $0 }
        return be(payload.count + 8, 4) + type.unicodeScalars.map { UInt8($0.value) } + payload
    }
    static let zero4: [UInt8] = [0, 0, 0, 0]

    /// A header with its two times, version 0 or 1.
    static func header(_ type: String, version: Int = 0, created: Int = 0, modified: Int = 0) -> [UInt8] {
        let size = version == 1 ? 8 : 4
        return box(type, [UInt8(version), 0, 0, 0], be(created, size), be(modified, size), Array(repeating: 0, count: 12))
    }
    static func handler(_ type: String, name: [UInt8] = []) -> [UInt8] {
        let kind = Array("mhlr".utf8) + Array(type.utf8)
        return box("hdlr", zero4, kind, Array(repeating: 0, count: 12), name)
    }
    static func dataReference(flags: Int = 1, extra: [UInt8] = []) -> [UInt8] {
        box("dinf", box("dref", zero4, be(1, 4), box("url ", be(flags, 4), extra)))
    }
    static func videoEntry(_ codec: String = "hvc1", compressor: String = "HEVC", _ extensions: [UInt8]...) -> [UInt8] {
        let name = [UInt8(compressor.utf8.count)] + Array(compressor.utf8)
        let field = name + Array(repeating: 0, count: 32 - name.count)
        let fixed = Array<UInt8>(repeating: 0, count: 42) + field + zero4
        return box(codec, fixed, extensions.flatMap { $0 })
    }
    static func soundEntry(version: Int = 0, _ extensions: [UInt8] = []) -> [UInt8] {
        let length = [0: 28, 1: 44, 2: 64][version] ?? 28
        var fixed = [UInt8](repeating: 0, count: length)
        fixed[9] = UInt8(version)
        return box("lpcm", fixed, extensions)
    }
    /// A picture track of an iPhone's time scale, 600, whose tables say when its frames play. A part passed
    /// as `nil` is left out.
    static func timed(
        _ durations: [UInt8]?, offsets: [UInt8]? = nil, edits: [UInt8]? = nil, header: [UInt8]? = mediaHeader()
    ) -> [UInt8] {
        let table = box("stbl", box("stsd", zero4, be(1, 4), videoEntry()), durations ?? [], offsets ?? [])
        return box(
            "trak", MovieBuilder.header("tkhd"), edits.map { box("edts", $0) } ?? [],
            box("mdia", header ?? [], handler("vide"), box("minf", dataReference(), table)))
    }
    static func mediaHeader(version: Int = 0, timescale: Int = 600) -> [UInt8] {
        box("mdhd", [UInt8(version), 0, 0, 0], Array(repeating: 0, count: version == 1 ? 16 : 8), be(timescale, 4), zero4, zero4)
    }
    /// A `stts` or `ctts` table of frame counts and values.
    static func runs(_ type: String, _ runs: [(Int, Int)]) -> [UInt8] {
        box(type, zero4, be(runs.count, 4), runs.flatMap { be($0.0, 4) + be($0.1, 4) })
    }
    /// An edit list of these starts, version 0 or 1.
    static func edits(_ starts: [Int], version: Int = 0) -> [UInt8] {
        let size = version == 1 ? 8 : 4
        return box("elst", [UInt8(version), 0, 0, 0], be(starts.count, 4), starts.flatMap { be(9, size) + be($0, size) + be(65_536, 4) })
    }
    static func track(_ kind: String, entry: [UInt8], dated: Int = 0, extra: [UInt8] = [], reference: [UInt8]? = nil) -> [UInt8] {
        let table = box("stbl", box("stsd", zero4, be(1, 4), entry), box("stts", zero4))
        let media = box(
            "mdia", header("mdhd", created: dated), handler(kind), box("minf", reference ?? dataReference(), table))
        return box("trak", header("tkhd", created: dated), media, extra)
    }
    /// A `meta` box with numbered items: QuickTime's, or ISO's full box.
    static func metadata(_ items: [(String, String?)], isPlain: Bool = true) -> [UInt8] {
        let names = items.flatMap { box("mdta", Array($0.0.utf8)) }
        var values: [UInt8] = []
        for (index, item) in items.enumerated() {
            guard let text = item.1 else { continue }
            let data = box("data", be(1, 4), zero4, Array(text.utf8))
            values += be(data.count + 8, 4) + be(index + 1, 4) + data
        }
        return box(
            "meta", isPlain ? [] : zero4, handler("mdta"), box("keys", zero4, be(items.count, 4), names), box("ilst", values))
    }
    /// A `meta` box with one item of this type indicator.
    static func metadata(_ key: String, type: Int, _ value: [UInt8]) -> [UInt8] {
        let data = box("data", be(type, 4), zero4, value)
        return box(
            "meta", handler("mdta"), box("keys", zero4, be(1, 4), box("mdta", Array(key.utf8))),
            box("ilst", be(data.count + 8, 4) + be(1, 4) + data))
    }
    /// Where the first `mdat` of ``movie(_:before:)`` holds its bytes, when it is the first box
    /// `before`.
    static let firstSample = 36

    /// A timecode's sample description: its flags are the bytes 13 to 16, and its frames per second the
    /// 25th.
    static func timecodeEntry(rate: Int = 30, flags: Int = 0, _ extensions: [UInt8] = []) -> [UInt8] {
        box("tmcd", Array(repeating: 0, count: 12), be(flags, 4), Array(repeating: 0, count: 8), [UInt8(rate), 0], extensions)
    }
    /// A timecode track, as Apple's "Timecode media" describes it. A part passed as `nil` is left out.
    static func timecode(
        entry: [UInt8]? = timecodeEntry(), sizes: [UInt8]? = box("stsz", zero4, be(4, 4), be(1, 4)),
        offsets: [UInt8]? = box("stco", zero4, be(1, 4), be(firstSample, 4))
    ) -> [UInt8] {
        let header = box("gmhd", box("gmin", [0]), box("tmcd", box("tcmi", [0])))
        let table = box("stbl", entry.map { box("stsd", zero4, be(1, 4), $0) } ?? [], sizes ?? [], offsets ?? [])
        return box(
            "trak", MovieBuilder.header("tkhd"),
            box("mdia", MovieBuilder.header("mdhd"), handler("tmcd"), box("minf", header, dataReference(), table)))
    }
    static let referringPicture = track(
        "vide", entry: videoEntry("hvc1", box("hvcC", [1])), extra: box("tref", box("tmcd", be(2, 4))))
    /// A clean HEVC movie with a timecode track that starts at a frame, and more boxes in `moov`.
    static func movie(startingAt frame: Int, rate: Int = 30, flags: Int = 0, _ more: [UInt8] = []) -> [UInt8] {
        movie(
            header("mvhd"), referringPicture, sound, timecode(entry: timecodeEntry(rate: rate, flags: flags)), more,
            before: box("mdat", be(frame, 4)))
    }

    static let picture = track("vide", entry: videoEntry("hvc1", box("hvcC", [1]), box("colr", [2])))
    static let sound = track("soun", entry: soundEntry(box("chan", [3])))
    static let ftyp = box("ftyp", Array("qt  ".utf8), zero4, Array("qt  ".utf8))

    /// A whole movie around the boxes inside `moov`.
    static func movie(_ inside: [UInt8]..., before: [UInt8] = []) -> [UInt8] {
        ftyp + box("wide") + before + box("mdat", [9, 9, 9]) + box("moov", inside.flatMap { $0 })
    }
    /// A clean HEVC movie with sound.
    static let clean = movie(header("mvhd"), picture, sound)
}

/// The reader that lists everything in a recording, and the allowlist check on top of it.
struct MovieReaderTests {
    typealias B = MovieBuilder

    static func read(_ bytes: [UInt8]) -> MovieInventory {
        MovieInventory(reading: MovieData(bytes))
    }

    // MARK: - What it finds

    @Test func aCleanMovieIsListedWhole() {
        let movie = Self.read(B.clean)
        #expect(movie.problems.isEmpty)
        #expect(movie.brands == ["qt  "])
        #expect(movie.tracks.map(\.handler) == ["vide", "soun"])
        #expect(
            movie.tracks[0].entries == [
                .init(codec: "hvc1", compressorName: "HEVC", extensions: ["hvcC", "colr"], timedKeys: [])
            ])
        #expect(movie.tracks[1].entries.map(\.extensions) == [["chan"]])
        #expect(movie.boxes.prefix(6) == ["ftyp", "wide", "mdat", "moov", "moov/mvhd", "moov/trak"])
        #expect(movie.boxes.contains("moov/trak/mdia/minf/stbl/stsd"))
        #expect(movie.items.isEmpty && movie.datedHeaders.isEmpty && movie.handlerNames.isEmpty)
        #expect(MovieAllowlist.playable(.hevc).violations(in: movie).isEmpty)
    }

    /// A key hidden anywhere is found: movie or track metadata, QuickTime or ISO form, user data,
    /// a name without a value, and iTunes-style items without `keys`.
    @Test func everyMetadataItemIsFound() {
        let location = ("com.apple.quicktime.location.ISO6709", "+00.0000+000.0000/")
        let text = B.box("©xyz", B.be(3, 2), [0x15, 0xC7], Array("abc".utf8))
        let userData = B.box("udta", text, B.box("name", [1]), B.metadata([("com.a", "b")], isPlain: false), B.zero4)
        let tunes = B.box("meta", B.zero4, B.handler("mdir"), B.box("ilst", B.box("©too", B.box("data", B.be(13, 4), B.zero4))))
        let movie = Self.read(
            B.movie(
                B.header("mvhd"), B.track("vide", entry: B.videoEntry(), extra: tunes), B.metadata([location, ("com.empty", nil)]),
                userData))
        #expect(movie.problems.isEmpty)
        #expect(
            movie.items == [
                .init(place: "moov/trak/meta", key: "©too", text: nil),
                .init(place: "moov/meta", key: "mdta:\(location.0)", text: location.1),
                .init(place: "moov/meta", key: "mdta:com.empty", text: nil), .init(place: "moov/udta", key: "©xyz", text: "abc"),
                .init(place: "moov/udta", key: "name", text: nil), .init(place: "moov/udta/meta", key: "mdta:com.a", text: "b"),
            ])
        let violations = MovieAllowlist.playable(.hevc).violations(in: movie)
        for item in movie.items { #expect(violations.contains(.unexpectedItem(item.key))) }
        #expect(violations.contains(.unexpectedBox("moov/udta")) && violations.contains(.unexpectedBox("moov/meta/ilst")))
    }

    @Test func datesInAnyHeaderAreFound() {
        let modified = Self.read(B.movie(B.header("mvhd", version: 1, modified: 5), B.track("vide", entry: B.videoEntry(), dated: 1)))
        #expect(modified.datedHeaders == ["moov/mvhd", "moov/trak/tkhd", "moov/trak/mdia/mdhd"])
        var list = MovieAllowlist.playable(.hevc)
        #expect(list.violations(in: modified) == modified.datedHeaders.map(MovieViolation.unexpectedDate))
        list.allowsHeaderDates = true
        #expect(list.violations(in: modified).isEmpty)
    }

    /// Only the times are written over, in both header versions; nothing else changes, and a file with
    /// a problem isn't touched.
    @Test func onlyTheHeadersTimesAreBlanked() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        func movie(_ time: Int) -> [UInt8] {
            B.movie(
                B.header("mvhd", version: 1, created: time, modified: time), B.track("vide", entry: B.videoEntry(), dated: time),
                B.metadata([("com.a", "b")]))
        }
        try Data(movie(3_900_000_000)).write(to: url)
        try MovieHeaderTimes.blank(in: url)
        #expect(try Data(contentsOf: url) == Data(movie(0)))
        // Already blank.
        try MovieHeaderTimes.blank(in: url)
        #expect(try Data(contentsOf: url) == Data(movie(0)))

        let damaged = movie(7) + [0, 0, 0]
        #expect(!Self.read(damaged).problems.isEmpty)
        try Data(damaged).write(to: url)
        try MovieHeaderTimes.blank(in: url)
        #expect(try Data(contentsOf: url) == Data(damaged))

        #expect(throws: (any Error).self) { try MovieHeaderTimes.blank(in: url.appendingPathExtension("none")) }
    }

    /// In random files the places are inside the file, don't overlap and are the only bytes that make
    /// the difference (AGENTS.md, "fuzz any byte-level code").
    @Test func headerTimesOfRandomFilesAreInsideTheFile() {
        var generator = SeededGenerator(seed: 34)
        let source = B.movie(B.header("mvhd", version: 1, created: 5), B.track("vide", entry: B.videoEntry(), dated: 9), B.sound)
        var found = 0
        for _ in 0..<3000 {
            var bytes = source
            for _ in 0..<Int.random(in: 0...3, using: &generator) {
                bytes[Int.random(in: 0..<bytes.count, using: &generator)] = UInt8.random(in: 0...255, using: &generator)
            }
            let places = MovieReader.headerTimes(in: MovieData(bytes))
            var last = 0
            for place in places {
                #expect(place.lowerBound >= last && place.upperBound <= bytes.count && (place.count == 8 || place.count == 16))
                last = place.upperBound
                bytes.replaceSubrange(place, with: Array(repeating: 0, count: place.count))
            }
            guard !places.isEmpty else { continue }
            found += 1
            let blanked = Self.read(bytes)
            #expect(blanked.datedHeaders.isEmpty && blanked.problems.isEmpty)
        }
        #expect(found > 100)
    }

    /// The timed metadata, timecode and unknown tracks a camera could add.
    @Test func otherTracksAreFound() {
        let key = B.box("keyd", Array("mdta".utf8), Array("com.apple.quicktime.detected-face".utf8))
        let timed = B.box("mebx", Array(repeating: 0, count: 8), B.box("keys", B.box("abcd", key)))
        let movie = Self.read(
            B.movie(
                B.header("mvhd"), B.picture, B.track("meta", entry: timed), B.timecode(entry: B.timecodeEntry(B.box("name", [1]))),
                B.track("text", entry: B.box("text", [1, 2])), before: B.box("mdat", B.be(9, 4))))
        #expect(movie.problems.isEmpty)
        #expect(movie.tracks[1].entries[0].timedKeys == ["mdta:com.apple.quicktime.detected-face"])
        #expect(movie.tracks[2].entries[0].extensions == ["name"])
        #expect(movie.tracks[3].entries == [.init(codec: "text", compressorName: "", extensions: [], timedKeys: [])])
        let violations = MovieAllowlist.playable(.hevc).violations(in: movie)
        #expect(violations.contains(.unexpectedTrack("meta")) && violations.contains(.unexpectedCodec("tmcd")))
        #expect(violations.contains(.unexpectedItem("mdta:com.apple.quicktime.detected-face")))
    }

    // MARK: - Timecode

    /// The rate, the number of samples and the first frame, from 32- and 64-bit offsets.
    @Test func aTimecodeIsRead() {
        let long = B.timecode(offsets: B.box("co64", B.zero4, B.be(1, 4), B.be(B.firstSample, 8)))
        let sample = B.box("mdat", B.be(108_000, 4))
        for movie in [B.movie(startingAt: 108_000), B.movie(B.header("mvhd"), B.referringPicture, B.sound, long, before: sample)] {
            let read = Self.read(movie)
            #expect(read.problems.isEmpty)
            #expect(read.tracks[0].timecode == nil)
            #expect(read.tracks[2].timecode == MovieTimecodeTrack(frameRate: 30, sampleCount: 1, firstFrame: 108_000))
            #expect(MovieAllowlist.playable(.hevc).violations(in: read).contains(.unexpectedTimecode))
            var list = MovieAllowlist.playable(.hevc)
            list.allowTimecode(MovieTimecode(frameNumber: 108_000, frameRate: 30))
            #expect(list.violations(in: read).isEmpty)
        }
    }

    /// Only the one timecode asked for passes: not another start or rate, two tracks, or none.
    @Test func anotherTimecodeIsRefused() {
        var list = MovieAllowlist.playable(.hevc)
        list.allowTimecode(MovieTimecode(frameNumber: 5, frameRate: 30))
        #expect(list.violations(in: Self.read(B.movie(startingAt: 5))).isEmpty)
        let others = [
            B.movie(startingAt: 6), B.movie(startingAt: 5, rate: 25), B.movie(startingAt: 5, B.timecode()), B.clean,
        ]
        for other in others { #expect(list.violations(in: Self.read(other)) == [.unexpectedTimecode]) }
        let named = B.timecode(entry: B.timecodeEntry(B.box("name", [1])))
        let reel = B.movie(B.header("mvhd"), B.referringPicture, named, before: B.box("mdat", B.be(5, 4)))
        #expect(list.violations(in: Self.read(reel)) == [.unexpectedBox("name")])
    }

    /// Drop-frame timecode passes only where the flag says so: without it, a player would show every
    /// number and so another time. The flag for 24 hours beside it changes nothing.
    @Test func dropFrameTimecodeNeedsItsFlag() {
        var list = MovieAllowlist.playable(.hevc)
        list.allowTimecode(MovieTimecode(frameNumber: 5, frameRate: .fps29_97))
        for flags in [1, 3] { #expect(list.violations(in: Self.read(B.movie(startingAt: 5, flags: flags))).isEmpty) }
        for flags in [0, 2] {
            #expect(list.violations(in: Self.read(B.movie(startingAt: 5, flags: flags))) == [.unexpectedTimecode])
        }
    }

    @Test func aTimecodeThatCantBeReadIsAProblem() {
        func offset(_ value: Int, _ size: Int = 4) -> [UInt8] {
            B.box(size == 4 ? "stco" : "co64", B.zero4, B.be(1, 4), B.be(value, size))
        }
        let damaged = [
            B.timecode(entry: nil), B.timecode(sizes: nil), B.timecode(offsets: nil), B.timecode(entry: B.box("tmcd", [1])),
            B.timecode(sizes: B.box("stsz", [0])), B.timecode(offsets: B.box("stco", [0])), B.timecode(offsets: offset(1 << 30)),
            B.timecode(offsets: offset(-1, 8)), B.timecode(offsets: offset(.max, 8)),
        ]
        for (index, track) in damaged.enumerated() {
            let movie = Self.read(B.movie(B.header("mvhd"), B.picture, track, before: B.box("mdat", B.be(5, 4))))
            #expect(!movie.problems.isEmpty && movie.tracks[1].timecode == nil, "case \(index)")
        }
        // The sample table of the track before is never used for a timecode track without its own.
        let bare = Self.read(B.movie(startingAt: 5, B.timecode(entry: nil, sizes: nil, offsets: nil)))
        #expect(bare.tracks.last?.timecode == nil && !bare.problems.isEmpty)
    }

    /// An item the app writes must hold the app's text; iOS's own may hold any.
    @Test func aTextIsCompared() {
        var list = MovieAllowlist.playable(.hevc)
        list.allowMetadata(["mdta:a", "mdta:b"])
        list.textRules["mdta:a"] = .exactly("1")
        func violations(_ items: [(String, String?)]) -> [MovieViolation] {
            list.violations(in: Self.read(B.movie(B.header("mvhd"), B.picture, B.metadata(items))))
        }
        #expect(violations([("a", "1"), ("b", "any")]).isEmpty && violations([]).isEmpty)
        #expect(violations([("a", "2")]) == [.unexpectedText("mdta:a")])
        #expect(violations([("a", nil)]) == [.unexpectedText("mdta:a")])
        #expect(violations([("c", "1")]) == [.unexpectedItem("mdta:c")])
    }

    /// A whole number is compared by its digits; a value of another type has no text.
    @Test(arguments: [
        (21, [1], "1"), (21, [0xFF], "-1"), (21, [0xFF, 0xFE], "-2"), (22, [0xFF], "255"), (65, [0x80], "-128"),
        (66, [1, 0], "256"), (67, [0, 0, 0, 1], "1"), (67, [0, 0, 0, 0], "0"), (22, [0xFF, 0xFF, 0xFF, 0xFF], "4294967295"),
        (67, [], nil), (21, [0, 0, 0, 0, 1], nil), (23, [0, 0, 0, 0], nil), (0, [1], nil),
    ] as [(Int, [UInt8], String?)])
    func aWholeNumberIsReadAsItsDigits(type: Int, value: [UInt8], text: String?) {
        let movie = Self.read(B.movie(B.header("mvhd"), B.picture, B.metadata("a", type: type, value)))
        #expect(movie.items.map(\.key) == ["mdta:a"] && movie.items.map(\.text) == [text])
        #expect(movie.problems.isEmpty)
    }

    @Test(arguments: [0, 1, 2])
    func everySoundDescriptionVersionIsRead(version: Int) {
        let entry = B.soundEntry(version: version, B.box("chan", [1]) + B.zero4)
        let movie = Self.read(B.movie(B.header("mvhd"), B.track("soun", entry: entry)))
        #expect(movie.problems.isEmpty && movie.tracks[0].entries[0].extensions == ["chan"])
        #expect(MovieAllowlist.playable(.hevc).violations(in: movie) == [.noPicture])
    }

    @Test func handlerNamesAreReadCountedOrTerminated() {
        func names(_ name: [UInt8]) -> [String] {
            Self.read(B.movie(B.box("udta", B.box("meta", B.handler("mdir", name: name))))).handlerNames
        }
        #expect(names([3] + Array("abc".utf8)) == ["abc"])
        #expect(names(Array("abc".utf8) + [0]) == ["abc"])
        #expect(names([0]).isEmpty)
    }

    /// A handler's name and an encoder's name are free text, so only the listed ones pass, and
    /// bytes after a name's end are part of it.
    @Test func onlyListedNamesPass() {
        var list = MovieAllowlist.playable(.hevc)
        list.allowMetadata([])
        func handlerViolations(_ name: [UInt8]) -> [MovieViolation] {
            list.violations(in: Self.read(B.movie(B.header("mvhd"), B.picture, B.box("meta", B.handler("mdta", name: name)))))
        }
        #expect(handlerViolations(Array("Core Media Metadata".utf8) + [0]).isEmpty)
        #expect(handlerViolations([4] + Array("Mine".utf8)) == [.unexpectedName("Mine")])
        #expect(handlerViolations(Array("Core Media Metadata".utf8) + [0, 65]) == [.unexpectedName("Core Media Metadata\u{0}A")])

        func entryViolations(_ entry: [UInt8]) -> [MovieViolation] {
            list.violations(in: Self.read(B.movie(B.header("mvhd"), B.track("vide", entry: entry))))
        }
        #expect(entryViolations(B.videoEntry(compressor: "")).isEmpty)
        let names = [
            "HEVC", "Apple ProRes 422 HQ", "Apple ProRes 422", "Apple ProRes 422 LT", "Apple ProRes 422 Proxy", "Apple ProRes RAW",
            "Apple ProRes RAW HQ",
        ]
        #expect(list.compressorNames == Set(names))
        for name in names { #expect(entryViolations(B.videoEntry(compressor: name)).isEmpty, "\(name)") }
        #expect(entryViolations(B.videoEntry(compressor: "Mine")) == [.unexpectedName("Mine")])
        // The field starts after the box's 8-byte header and the entry's 42 fixed bytes.
        var hidden = B.videoEntry()
        hidden[8 + 42 + 6] = 65
        #expect(entryViolations(hidden) == [.unexpectedName("HEVC\u{0}A")])
        var uncounted = B.videoEntry(compressor: "")
        uncounted[8 + 42 + 2] = 65
        #expect(entryViolations(uncounted) == [.unexpectedName("\u{0}A")])
    }

    /// A Log recording's picture names its curve in a box of its own. Only the curve recorded passes, with
    /// nothing beside its name, and a file of another recording may have no such box.
    @Test func onlyTheRecordedLogCurveIsNamed() {
        func violations(_ list: MovieAllowlist, _ boxes: [UInt8]...) -> [MovieViolation] {
            let entry = B.videoEntry("apch", compressor: "Apple ProRes 422 HQ", boxes.flatMap { $0 })
            return list.violations(in: Self.read(B.movie(B.header("mvhd"), B.track("vide", entry: entry))))
        }
        func box(_ text: String) -> [UInt8] { B.box("logs", Array(text.utf8)) }
        var list = MovieAllowlist.playable(.proRes422HQ)
        let appleLog = VideoFormat.LogCurve.appleLog.movieName, appleLog2 = VideoFormat.LogCurve.appleLog2.movieName
        #expect(violations(list).isEmpty)
        #expect(violations(list, box(appleLog)) == [.unexpectedBox("logs")])
        list.allowLogCurve(.appleLog)
        #expect(violations(list, box(appleLog)).isEmpty)
        #expect(violations(list).isEmpty, "a file that isn't marked is the same recording")
        #expect(violations(list, box(appleLog2)) == [.unexpectedName(appleLog2)])
        #expect(violations(list, box(appleLog + "\u{0}A")) == [.unexpectedName(appleLog + "\u{0}A")])
        #expect(violations(list, box("")) == [.unexpectedName("")])
        #expect(violations(list, box(appleLog), box("A")) == [.unexpectedName("\(appleLog), A")])
        let large = MovieReader.maximumPayload + 1
        #expect(violations(list, B.box("logs", Array(repeating: 65, count: large))).contains(.unexpectedName("")))
    }

    /// iOS marks standard ProRes with the light of a nominal room, always the same. That value passes in
    /// ProRes 422 only; any other could be a measurement of the place, so it doesn't, in any codec.
    @Test(arguments: VideoFormat.Codec.allCases) func onlyTheNominalViewingEnvironmentPasses(codec: VideoFormat.Codec) {
        let list = MovieAllowlist.playable(codec)
        let code = MovieAllowlist.codecs(of: codec).sorted()[0]
        func violations(_ boxes: [UInt8]...) -> [MovieViolation] {
            let entry = B.videoEntry(code, compressor: "", boxes.flatMap { $0 })
            return list.violations(in: Self.read(B.movie(B.header("mvhd"), B.track("vide", entry: entry))))
        }
        // 314 lux, x 0.3127, y 0.3290, as an iPhone 16 Pro Max wrote them.
        let nominal: [UInt8] = [0x00, 0x2F, 0xE9, 0xA0, 0x3D, 0x13, 0x40, 0x42]
        let takesIt = [.proRes422HQ, .proRes422, .proRes422LT, .proRes422Proxy].contains(codec)
        #expect(violations().isEmpty)
        #expect(violations(B.box("amve", nominal)) == (takesIt ? [] : [.unexpectedBox("amve")]))
        var measured = nominal
        measured[3] += 1
        for other in [measured, [], Array(nominal.dropLast()), nominal + [0]] {
            #expect(violations(B.box("amve", other)) == [.unexpectedValue("amve")] + (takesIt ? [] : [.unexpectedBox("amve")]))
        }
        #expect(violations(B.box("amve", nominal), B.box("amve", measured)).contains(.unexpectedValue("amve")))
        let large = [UInt8](repeating: 0, count: MovieReader.maximumPayload + 1)
        #expect(violations(B.box("amve", large)).contains(.unexpectedValue("amve")))
    }

    /// From 60 frames a second, iOS lists an HEVC picture's sample groups in QuickTime's compact form.
    @Test func theCompactSampleGroupsPassInASampleTableOnly() {
        let groups = B.box("csgm", B.zero4 + Array("tscl".utf8) + B.be(0, 4))
        let table = B.box("stbl", B.box("stsd", B.zero4, B.be(1, 4), B.videoEntry()), B.box("stts", B.zero4), groups)
        func violations(_ extra: [UInt8]) -> [MovieViolation] {
            let media = B.box("mdia", B.header("mdhd"), B.handler("vide"), B.box("minf", B.dataReference(), table))
            let movie = B.movie(B.header("mvhd"), B.box("trak", B.header("tkhd"), media, extra))
            return MovieAllowlist.playable(.hevc).violations(in: Self.read(movie))
        }
        #expect(violations([]).isEmpty)
        #expect(violations(groups) == [.unexpectedBox("moov/trak/csgm")])
    }

    /// Bytes left in free space are listed: nothing else would show them.
    @Test func leftoversInFreeSpaceAreFound() {
        let clean = Self.read(B.movie(B.header("mvhd"), B.picture, before: B.box("free", [0, 0, 0])))
        #expect(clean.boxes.contains("free") && MovieAllowlist.playable(.hevc).violations(in: clean).isEmpty)
        let left = Self.read(B.movie(B.header("mvhd"), B.picture, before: B.box("skip", [0, 7])))
        #expect(MovieAllowlist.playable(.hevc).violations(in: left) == [.unexpectedBox("skip:data")])
    }

    /// Nothing sits beside what the list compares: the room kept before the samples, a second box
    /// or value in a metadata item, and a data reference that holds more than its flag.
    @Test func nothingIsLeftUnreadBesideWhatIsCompared() {
        var list = MovieAllowlist.playable(.hevc)
        let room = Self.read(B.movie(B.header("mvhd"), B.picture, before: B.box("wide", [0, 7])))
        #expect(list.violations(in: room) == [.unexpectedBox("wide:data")])
        let empty = Self.read(B.movie(B.header("mvhd"), B.picture, before: B.box("wide", [0, 0])))
        #expect(list.violations(in: empty).isEmpty)
        let reference = B.track("vide", entry: B.videoEntry(), reference: B.dataReference(extra: [7]))
        #expect(
            list.violations(in: Self.read(B.movie(B.header("mvhd"), reference)))
                == [.unreadable("movie: a data reference to another file")])

        let key = "com.apple.quicktime.make"
        func violations(_ values: [UInt8]...) -> [MovieViolation] {
            let item = values.flatMap { $0 }
            let metadata = B.box(
                "meta", B.handler("mdta"), B.box("keys", B.zero4, B.be(1, 4), B.box("mdta", Array(key.utf8))),
                B.box("ilst", B.be(item.count + 8, 4) + B.be(1, 4) + item))
            return list.violations(in: Self.read(B.movie(B.header("mvhd"), B.picture, metadata)))
        }
        list.allowMetadata(["mdta:\(key)"])
        let value = B.box("data", B.be(1, 4), B.zero4, Array("a".utf8))
        #expect(violations(value).isEmpty)
        #expect(violations(value, B.box("name", [7])) == [.unexpectedBox("moov/meta/ilst/name")])
        #expect(violations(value, value) == [.unreadable("movie: a metadata item with more than one value")])
    }

    @Test func aUUIDBoxShowsItsIdentifier() {
        let id = (1...16).map { UInt8($0) }
        let movie = Self.read(B.movie(B.header("mvhd"), B.picture, before: B.box("uuid", id)))
        #expect(movie.boxes.contains("uuid:0102030405060708090a0b0c0d0e0f10"))
        #expect(Self.read(B.clean + B.box("a\u{1}bc")).boxes.last == "0x61016263", "an unprintable type")
    }

    /// A 64-bit size, and a size of 0 for "to the end".
    @Test func bothLongSizesAreRead() {
        let moov = B.box("moov", B.header("mvhd"), B.picture)
        let name = Array("mdat".utf8)
        let long: [UInt8] = B.be(1, 4) + name + B.be(19, 8) + [1, 2, 3]
        #expect(Self.read(B.ftyp + long + moov).problems.isEmpty)
        let toTheEnd: [UInt8] = B.zero4 + name + [1, 2]
        #expect(Self.read(B.ftyp + moov + toTheEnd).problems.isEmpty)
        let endless: [UInt8] = B.be(1, 4) + name + Array(repeating: 0xFF, count: 8)
        #expect(!Self.read(B.ftyp + moov + endless).problems.isEmpty)
    }

    @Test func eachCodecAllowsItsOwn() {
        let codecs: [(VideoFormat.Codec, String)] = [
            (.hevc, "hvc1"), (.proRes422HQ, "apch"), (.proRes422, "apcn"), (.proRes422LT, "apcs"), (.proRes422Proxy, "apco"),
            (.proResRAWHQ, "aprh"), (.proResRAW, "aprn"),
        ]
        #expect(Set(codecs.map(\.0)) == Set(VideoFormat.Codec.allCases))
        for (codec, name) in codecs {
            let movie = Self.read(B.movie(B.header("mvhd"), B.track("vide", entry: B.videoEntry(name))))
            for (other, _) in codecs {
                let expected: [MovieViolation] = other == codec ? [] : [.unexpectedCodec(name)]
                #expect(MovieAllowlist.playable(other).violations(in: movie) == expected)
            }
        }
    }

    // MARK: - What it can't read

    @Test func damageIsAProblem() {
        let noKeyd = B.box("mebx", Array(repeating: 0, count: 8), B.box("keys", B.box("abcd")))
        let deep = (0..<13).reduce([UInt8]()) { inside, _ in B.box("trak", inside) }
        let badValue = B.be(16, 4) + B.be(1, 4) + B.box("data")
        func meta(_ item: [UInt8]) -> [UInt8] {
            B.box("meta", B.handler("mdta"), B.box("keys", B.zero4, B.be(1, 4), B.box("mdta", [65])), B.box("ilst", item))
        }
        let damaged: [[UInt8]] = [
            [], B.box("moov"), B.ftyp, B.box("ftyp", [1]) + B.box("moov"), B.clean + [0, 0], B.clean + B.be(99, 4) + Array("free".utf8),
            B.clean + B.be(4, 4) + Array("free".utf8), B.movie(B.box("mvhd", [0])), B.movie(B.box("mvhd")), B.movie(B.box("hdlr")),
            B.movie(B.track("vide", entry: B.box("hvc1", [1]))), B.movie(B.track("soun", entry: B.box("lpcm", [1]))),
            B.movie(B.track("vide", entry: B.videoEntry(), reference: B.dataReference(flags: 0, extra: Array("file:///a".utf8)))),
            B.movie(B.box("stsd")), B.movie(B.track("meta", entry: noKeyd)), B.movie(deep), B.movie(meta(badValue)),
            B.movie(meta(B.be(8, 4) + B.be(7, 4))),
        ]
        for (index, bytes) in damaged.enumerated() {
            let movie = Self.read(bytes)
            #expect(!movie.problems.isEmpty, "case \(index)")
            #expect(!MovieAllowlist.playable(.hevc).violations(in: movie).isEmpty)
        }
    }

    /// A source whose size is larger than what it gives, and one that reports a huge file.
    struct FailingSource: MovieByteSource {
        let start: [UInt8]
        var count: Int
        func bytes(in range: Range<Int>) -> [UInt8]? {
            range.upperBound <= start.count ? Array(start[range]) : nil
        }
    }

    @Test func whatCantBeReadIsNeverClean() {
        // The free space's payload can't be read, then is too long to check.
        let start = B.ftyp + B.box("moov", B.header("mvhd"), B.picture)
        for size in [100, MovieReader.maximumFreeSpace + 100] {
            let free = B.be(size, 4) + Array("free".utf8)
            let bytes = start + free + Array(repeating: 0, count: 24)
            let movie = MovieInventory(reading: FailingSource(start: bytes, count: start.count + size))
            #expect(movie.boxes.last == "free:data")
        }
        // The file ends early, at every byte: a disk error or a file still being written.
        let whole = B.ftyp + B.box("moov", B.header("mvhd"), B.picture, B.metadata([(String(repeating: "k", count: 40), "v")]))
        for length in 0..<whole.count {
            let movie = MovieInventory(reading: FailingSource(start: Array(whole.prefix(length)), count: whole.count))
            #expect(!MovieAllowlist.playable(.hevc).violations(in: movie).isEmpty, "\(length)")
        }
        // A metadata box too large to read.
        let large = MovieReader.maximumPayload + 9
        let udta = B.be(large + 8, 4) + Array("udta".utf8) + B.be(large, 4) + Array("©xyz".unicodeScalars.map { UInt8($0.value) })
        let moov = B.be(large + 16, 4) + Array("moov".utf8) + udta
        let bytes = B.ftyp + moov + Array(repeating: 0, count: 32)
        let movie = MovieInventory(reading: FailingSource(start: bytes, count: B.ftyp.count + large + 16))
        #expect(!movie.problems.isEmpty && movie.items.map(\.key) == ["©xyz"])
    }

    @Test func tooManyBoxesEndTheReading() {
        let many = [UInt8]((0...MovieReader.maximumBoxes).flatMap { _ in B.box("wide") })
        #expect(Self.read(B.ftyp + B.box("moov") + many).problems == ["movie: too many boxes"])
    }

    // MARK: - Files, and damage at random

    @Test func aFileOnDiskReadsAsInMemory() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).mov")
        defer { try? FileManager.default.removeItem(at: url) }
        try Data(B.clean).write(to: url)
        let file = try MovieFile(url: url)
        #expect(file.count == B.clean.count)
        #expect(MovieInventory(reading: file) == Self.read(B.clean))
        #expect(file.bytes(in: file.count - 1..<file.count + 1) == nil)
        #expect(file.bytes(in: -1..<2) == nil && MovieData([1]).bytes(in: 0..<2) == nil)
        #expect(file.bytes(in: 0..<0) == [])
        #expect(throws: (any Error).self) { try MovieFile(url: url.appendingPathExtension("none")) }
    }

    /// A file that gets shorter while it is open gives no part of a range it no longer holds.
    @Test func aFileCutShortWhileOpenIsNotRead() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).mov")
        defer { try? FileManager.default.removeItem(at: url) }
        try Data(B.clean).write(to: url)
        let file = try MovieFile(url: url)
        let writer = try FileHandle(forWritingTo: url)
        try writer.truncate(atOffset: 4)
        try writer.close()
        #expect(file.bytes(in: 0..<8) == nil)
        #expect(!MovieAllowlist.playable(.hevc).violations(in: MovieInventory(reading: file)).isEmpty)
    }

    /// Random damage never crashes or hangs the reader (AGENTS.md, "fuzz any byte-level code").
    @Test func randomDamageIsHandled() {
        var generator = SeededGenerator(seed: 22)
        let source = B.movie(
            B.header("mvhd"), B.picture, B.sound, B.metadata([("com.a", "b"), ("com.b", "c")]),
            B.box("udta", B.box("©xyz", [0, 1, 0, 0, 65])), B.timecode())
        for _ in 0..<3000 {
            var bytes = source
            for _ in 0..<Int.random(in: 1...8, using: &generator) {
                bytes[Int.random(in: 0..<bytes.count, using: &generator)] = UInt8.random(in: 0...255, using: &generator)
            }
            if Bool.random(using: &generator) { bytes.removeLast(Int.random(in: 0..<bytes.count, using: &generator)) }
            _ = MovieAllowlist.playable(.hevc).violations(in: Self.read(bytes))
        }
        for length in 0..<source.count { _ = Self.read(Array(source.prefix(length))) }
    }
}
