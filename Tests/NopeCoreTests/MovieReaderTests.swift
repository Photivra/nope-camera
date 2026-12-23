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

    /// The timed metadata, timecode and unknown tracks a camera could add.
    @Test func otherTracksAreFound() {
        let key = B.box("keyd", Array("mdta".utf8), Array("com.apple.quicktime.detected-face".utf8))
        let timed = B.box("mebx", Array(repeating: 0, count: 8), B.box("keys", B.box("abcd", key)))
        let timecode = B.box("tmcd", Array(repeating: 0, count: 26), B.box("name", [1]))
        let movie = Self.read(
            B.movie(
                B.header("mvhd"), B.picture, B.track("meta", entry: timed), B.track("tmcd", entry: timecode),
                B.track("text", entry: B.box("text", [1, 2]))))
        #expect(movie.problems.isEmpty)
        #expect(movie.tracks[1].entries[0].timedKeys == ["mdta:com.apple.quicktime.detected-face"])
        #expect(movie.tracks[2].entries[0].extensions == ["name"])
        #expect(movie.tracks[3].entries == [.init(codec: "text", compressorName: "", extensions: [], timedKeys: [])])
        let violations = MovieAllowlist.playable(.hevc).violations(in: movie)
        #expect(violations.contains(.unexpectedTrack("meta")) && violations.contains(.unexpectedCodec("tmcd")))
        #expect(violations.contains(.unexpectedItem("mdta:com.apple.quicktime.detected-face")))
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

    /// Bytes left in free space are listed: nothing else would show them.
    @Test func leftoversInFreeSpaceAreFound() {
        let clean = Self.read(B.movie(B.header("mvhd"), B.picture, before: B.box("free", [0, 0, 0])))
        #expect(clean.boxes.contains("free") && MovieAllowlist.playable(.hevc).violations(in: clean).isEmpty)
        let left = Self.read(B.movie(B.header("mvhd"), B.picture, before: B.box("skip", [0, 7])))
        #expect(MovieAllowlist.playable(.hevc).violations(in: left) == [.unexpectedBox("skip:data")])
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
        let codecs: [(VideoFormat.Codec, String)] = [(.hevc, "hvc1"), (.proRes422HQ, "apch"), (.proResRAW, "aprn")]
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
            B.box("udta", B.box("©xyz", [0, 1, 0, 0, 65])))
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
