import Foundation

/// Reads parts of a movie file on demand, so a recording of many gigabytes is never held in memory.
@_spi(NopeInternals) public protocol MovieByteSource {
    /// The file's size, in bytes.
    var count: Int { get }

    /// Reads a range.
    ///
    /// - Parameter range: The bytes, inside the file.
    /// - Returns: Exactly those bytes, or `nil` when they couldn't be read.
    func bytes(in range: Range<Int>) -> [UInt8]?
}

/// A movie in memory, for tests and small files.
@_spi(NopeInternals) public struct MovieData: MovieByteSource {
    /// The file.
    private let data: [UInt8]

    /// Wraps a file's bytes.
    ///
    /// - Parameter data: The bytes.
    public init(_ data: [UInt8]) {
        self.data = data
    }

    /// The file's size, in bytes.
    public var count: Int { data.count }

    /// Copies a range.
    ///
    /// - Parameter range: The bytes, inside the file.
    /// - Returns: The bytes, or `nil` outside the file.
    public func bytes(in range: Range<Int>) -> [UInt8]? {
        guard range.lowerBound >= 0, range.upperBound <= data.count else { return nil }
        return Array(data[range])
    }
}

/// A movie on disk.
@_spi(NopeInternals) public final class MovieFile: MovieByteSource {
    /// The open file.
    private let handle: FileHandle

    /// The file's size, in bytes, when it was opened.
    public let count: Int

    /// Opens a file for reading.
    ///
    /// - Parameter url: The file.
    /// - Throws: The system's error when it can't be opened.
    public init(url: URL) throws {
        handle = try FileHandle(forReadingFrom: url)
        count = Int(try handle.seekToEnd())
    }

    deinit {
        try? handle.close()
    }

    /// Reads a range from disk.
    ///
    /// - Parameter range: The bytes, inside the file.
    /// - Returns: The bytes, or `nil` when the file no longer gives them all.
    public func bytes(in range: Range<Int>) -> [UInt8]? {
        guard range.lowerBound >= 0, range.upperBound <= count else { return nil }
        guard !range.isEmpty else { return [] }
        guard (try? handle.seek(toOffset: UInt64(range.lowerBound))) != nil,
            let data = try? handle.read(upToCount: range.count), data.count == range.count
        else { return nil }
        return Array(data)
    }
}

/// Lists every box, track, sample format, metadata item and date of a QuickTime or MP4 movie.
///
/// Read-only, bounds-checked and fuzz-tested, like ``HEIFReader``. Written from ISO/IEC 14496-12
/// (ISOBMFF: box headers 4.2, `moov` 8.2, `hdlr` 8.4.3, `stsd` 8.5.2, `dref` 8.7.2, `free` 8.1.2,
/// `meta` 8.11.1) and Apple's QuickTime File Format documentation (user data lists, metadata `keys`
/// and `ilst`, sound sample descriptions versions 0 to 2, timed metadata `mebx`).
///
/// Samples (`mdat`) are never read, except a timecode's: the reader says what a track is, not what
/// is in it.
struct MovieReader {
    /// The most boxes read before giving up.
    static let maximumBoxes = 65_536
    /// The deepest nesting followed: `moov/trak/mdia/minf/stbl/stsd` and an entry inside it need 8.
    static let maximumDepth = 12
    /// The largest box read into memory: metadata lists and sample descriptions are far smaller.
    static let maximumPayload = 1 << 22
    /// The most `free` space checked for leftovers, in bytes; more is a problem, not a pass.
    static let maximumFreeSpace = 1 << 26

    /// The most sound channels taken for real; an iPhone records at most four.
    static let maximumSoundChannels = 64
    /// The largest table of frame times read into memory: 8 bytes for each of
    /// ``MovieFrameTimes/maximumFrames``, and its count.
    static let maximumTimes = MovieFrameTimes.maximumFrames * 8 + 8
    /// The highest sample rate taken for real, in hertz: above any the system records.
    static let maximumSampleRate = 768_000.0

    /// The boxes that hold only other boxes.
    static let containers: Set<String> = [
        "moov", "trak", "mdia", "minf", "stbl", "edts", "dinf", "tref", "gmhd", "tapt", "mvex", "moof", "traf", "mfra",
    ]
    /// The boxes that hold no data of their own: free space, and the room kept before `mdat`.
    static let spaceTypes: Set<String> = ["free", "skip", "wide"]
    /// The boxes of a track that say how its samples are coded, where they are and when they play.
    static let sampleTables: Set<String> = ["stsd", "stsz", "stco", "co64", "mdhd", "elst", "stts", "ctts"]
    /// The headers that hold a creation and a modification time first.
    static let datedHeaders: Set<String> = ["mvhd", "tkhd", "mdhd"]

    /// One box.
    private struct Box {
        /// The four-character type, with the identifier for a `uuid` box.
        let type: String
        /// The type's 4 bytes as a number, which is an item's place in `keys`.
        let number: Int
        /// The bytes after the header.
        let payload: Range<Int>
    }

    /// The file.
    private let source: any MovieByteSource
    /// What has been found so far.
    private var inventory = MovieInventory()
    /// Where the headers' times that aren't zero are in the file.
    private var headerTimes: [Range<Int>] = []
    /// The number of boxes read so far.
    private var boxCount = 0
    /// The `free` bytes checked so far.
    private var freeCount = 0
    /// The boxes of the current track that say where its samples are and when they play, by type.
    private var sampleTable: [String: Box] = [:]
    /// The same boxes of the first picture track.
    private var pictureTable: [String: Box] = [:]

    /// Creates a reader.
    ///
    /// - Parameter source: The file.
    private init(source: any MovieByteSource) {
        self.source = source
    }

    /// Reads a movie.
    ///
    /// - Parameter source: The file.
    /// - Returns: What it carries, and any problem.
    static func read(_ source: any MovieByteSource) -> MovieInventory {
        var reader = MovieReader(source: source)
        reader.run()
        return reader.inventory
    }

    /// Finds the creation and modification times in the movie, track and media headers.
    ///
    /// - Parameter source: The file.
    /// - Returns: The bytes of each header's two times, for each header where they aren't both zero.
    ///   Empty when there is any problem with the file, whose boxes then can't be trusted.
    static func headerTimes(in source: any MovieByteSource) -> [Range<Int>] {
        var reader = MovieReader(source: source)
        reader.run()
        return reader.inventory.problems.isEmpty ? reader.headerTimes : []
    }

    /// Reads when the frames of the first picture track play.
    ///
    /// A table that can't be read says nothing about the rest of the file, so it is no problem with it.
    ///
    /// - Parameter source: The file.
    /// - Returns: The times, or `nil` when there is any problem with the file, no picture, a table that
    ///   can't be read, or an edit that plays more than one part of the track.
    static func frameTimes(in source: any MovieByteSource) -> MovieFrameTimes? {
        var reader = MovieReader(source: source)
        reader.run()
        guard reader.inventory.problems.isEmpty, let timescale = reader.pictureTimescale(),
            let durations = reader.runs("stts")
        else { return nil }
        let offsets = reader.runs("ctts"), edits = reader.editStarts()
        guard (offsets != nil) == (reader.pictureTable["ctts"] != nil), let edits,
            // An empty edit, -1, only delays the start; after another it would be a gap of its own.
            edits.dropFirst().allSatisfy({ $0 >= 0 }), edits.count(where: { $0 >= 0 }) <= 1
        else { return nil }
        return MovieFrameTimes(
            timescale: timescale, durations: durations, offsets: offsets, start: edits.first { $0 >= 0 })
    }

    /// Reads the top-level boxes and everything inside `moov`.
    private mutating func run() {
        let topLevel = boxes(in: 0..<source.count)
        // QuickTime allows a movie without `ftyp`; the files the camera writes have one.
        guard topLevel.first?.type == "ftyp" else { return problem("no ftyp box first") }
        guard topLevel.contains(where: { $0.type == "moov" }) else { return problem("no moov box") }
        for box in topLevel { read(box, in: "", depth: 0) }
    }

    /// Reads one box and what is inside it.
    ///
    /// - Parameters:
    ///   - box: The box.
    ///   - parent: The path of the box around it, or empty.
    ///   - depth: How many boxes are around it.
    private mutating func read(_ box: Box, in parent: String, depth: Int) {
        let path = parent.isEmpty ? box.type : "\(parent)/\(box.type)"
        guard depth < Self.maximumDepth else { return problem("boxes nested too deep") }
        // `wide` keeps room for a 64-bit size and holds nothing; anything in it would go unseen
        // like a leftover in free space (AGENTS.md, "Fail closed").
        if Self.spaceTypes.contains(box.type) {
            inventory.boxes.append(isZero(box.payload) ? path : "\(path):data")
            return
        }
        inventory.boxes.append(path)
        if box.type == "trak" {
            inventory.tracks.append(MovieInventory.Track())
            sampleTable = [:]
        }
        // A timecode's media header holds a box named like the media, around the text style.
        if Self.containers.contains(box.type) || path.hasSuffix("gmhd/tmcd") {
            for child in boxes(in: box.payload) { read(child, in: path, depth: depth + 1) }
            if box.type == "stbl", inventory.tracks.last?.handler == "tmcd" { readTimecode() }
            if box.type == "trak", inventory.tracks.last?.handler == "vide", pictureTable.isEmpty { pictureTable = sampleTable }
            return
        }
        if Self.sampleTables.contains(box.type) { sampleTable[box.type] = box }
        switch box.type {
        case "ftyp": readBrands(box)
        case "mvhd", "tkhd", "mdhd": readDates(box, path: path)
        case "hdlr": readHandler(box, path: path)
        case "stsd": readSampleEntries(box)
        case "dref": readDataReferences(box)
        case "udta": readUserData(box, path: path, depth: depth)
        case "meta": readMetadata(box, path: path, depth: depth)
        default: break
        }
    }

    /// Reads `ftyp`: the major brand, its version (skipped) and the compatible brands.
    ///
    /// - Parameter box: The box.
    private mutating func readBrands(_ box: Box) {
        guard let bytes = payload(box), bytes.count >= 8, bytes.count % 4 == 0 else { return problem("unreadable ftyp") }
        for start in stride(from: 0, to: bytes.count, by: 4) where start != 4 {
            let brand = Self.name(bytes[start..<start + 4])
            // QuickTime pads the list with zeros.
            if bytes[start..<start + 4].contains(where: { $0 != 0 }), !inventory.brands.contains(brand) {
                inventory.brands.append(brand)
            }
        }
    }

    /// Notes a header whose creation or modification time isn't zero.
    ///
    /// - Parameters:
    ///   - box: The header, a full box that starts with both times.
    ///   - path: Its path.
    private mutating func readDates(_ box: Box, path: String) {
        // Version 1 holds 64-bit times, version 0 holds 32-bit ones (ISO/IEC 14496-12, 8.2.2).
        guard let version = bytes(at: box.payload.lowerBound, count: 1, in: box)?.first,
            let times = bytes(at: box.payload.lowerBound + 4, count: version == 1 ? 16 : 8, in: box)
        else { return problem("unreadable \(box.type)") }
        guard times.contains(where: { $0 != 0 }) else { return }
        inventory.datedHeaders.append(path)
        let start = box.payload.lowerBound + 4
        headerTimes.append(start..<start + times.count)
    }

    /// Reads a handler: the kind of a track's media, and the name it carries.
    ///
    /// - Parameters:
    ///   - box: The `hdlr` box.
    ///   - path: Its path: only the one directly in `mdia` says what the track is.
    private mutating func readHandler(_ box: Box, path: String) {
        guard let bytes = payload(box), bytes.count >= 24 else { return problem("unreadable hdlr") }
        if path.hasSuffix("trak/mdia/hdlr"), !inventory.tracks.isEmpty {
            inventory.tracks[inventory.tracks.count - 1].handler = Self.name(bytes[8..<12])
        }
        // QuickTime writes a counted string, ISO a NUL-terminated one.
        var name = bytes[24...]
        if let length = name.first, Int(length) == name.count - 1 { name = name.dropFirst() }
        // Everything up to the last byte that isn't zero is the name, so that nothing after a
        // terminator goes unseen by the allowlist check (AGENTS.md, "Fail closed").
        let end = name.lastIndex(where: { $0 != 0 }).map { $0 + 1 } ?? name.startIndex
        let text = String(decoding: name[..<end], as: UTF8.self)
        if !text.isEmpty, !inventory.handlerNames.contains(text) { inventory.handlerNames.append(text) }
    }

    /// Checks that the samples are in this file: an entry that points elsewhere holds a path or an
    /// alias.
    ///
    /// - Parameter box: The `dref` box.
    private mutating func readDataReferences(_ box: Box) {
        for entry in boxes(in: box.payload.dropFirst(8)) {
            // The flag 1 says that the data is in the same file; there is nothing else then, so
            // an entry that holds more is refused with one that points elsewhere.
            guard entry.payload.count == 4, source.bytes(in: entry.payload) == [0, 0, 0, 1] else {
                problem("a data reference to another file")
                continue
            }
        }
    }

    // MARK: - Frame times

    /// The units of time in a second of the first picture track, from its `mdhd`: after the version, the
    /// flags and two times of 4 bytes, or of 8 in version 1 (ISO/IEC 14496-12, 8.4.2).
    ///
    /// - Returns: `nil` without a picture track.
    private func pictureTimescale() -> Int? {
        guard let header = pictureTable["mdhd"], let version = bytes(at: header.payload.lowerBound, count: 1, in: header)?.first
        else { return nil }
        return bytes(at: header.payload.lowerBound + (version == 1 ? 20 : 12), count: 4, in: header).map(Self.integer)
    }

    /// Reads one of the first picture track's tables of runs: a count, then a number of frames and a
    /// value of 4 bytes each. An offset may be negative (`ctts`).
    ///
    /// - Parameter type: The box.
    /// - Returns: The runs, or `nil` when it is missing or can't be read.
    private func runs(_ type: String) -> [MovieFrameTimes.Run]? {
        entries(type) { _ in 8 }?.entries.map { entry in
            let value = Self.integer(Array(entry.suffix(4)))
            return MovieFrameTimes.Run(
                count: Self.integer(Array(entry.prefix(4))),
                value: type == "ctts" ? Int(Int32(truncatingIfNeeded: value)) : value)
        }
    }

    /// Where in the first picture track each part of its edit list starts, in the track's time scale: -1
    /// for an empty one.
    ///
    /// - Returns: The starts, empty without an edit list, or `nil` when it can't be read.
    private func editStarts() -> [Int]? {
        guard pictureTable["elst"] != nil else { return [] }
        // A length, a start and a rate of 4 bytes; the first two have 8 in version 1 (8.6.6).
        guard let (version, entries) = entries("elst", size: { $0 == 1 ? 20 : 12 }) else { return nil }
        return entries.map { entry in
            guard version == 1 else { return Int(Int32(truncatingIfNeeded: Self.integer(Array(entry.dropFirst(4).prefix(4))))) }
            return Int(truncatingIfNeeded: entry.dropFirst(8).prefix(8).reduce(UInt64(0)) { $0 << 8 | UInt64($1) })
        }
    }

    /// Splits one of the first picture track's tables into its entries.
    ///
    /// - Parameters:
    ///   - type: The box.
    ///   - size: An entry's bytes, for the box's version.
    /// - Returns: The version and the entries, or `nil` when the box is missing, too large, or doesn't
    ///   hold as many as it says.
    private func entries(_ type: String, size: (UInt8) -> Int) -> (version: UInt8, entries: [ArraySlice<UInt8>])? {
        guard let box = pictureTable[type], (8...Self.maximumTimes).contains(box.payload.count),
            let bytes = source.bytes(in: box.payload)
        else { return nil }
        let size = size(bytes[0]), count = Self.integer(Array(bytes[4..<8]))
        guard 8 + count * size <= bytes.count else { return nil }
        return (bytes[0], (0..<count).map { bytes[8 + $0 * size..<8 + ($0 + 1) * size] })
    }

    // MARK: - Sample entries

    /// Reads `stsd`: how the track's samples are coded.
    ///
    /// - Parameter box: The box.
    private mutating func readSampleEntries(_ box: Box) {
        guard !inventory.tracks.isEmpty else { return problem("a sample description outside a track") }
        let handler = inventory.tracks[inventory.tracks.count - 1].handler
        for entry in boxes(in: box.payload.dropFirst(8)) {
            guard let fixed = fixedLength(of: entry, handler: handler), fixed <= entry.payload.count else {
                problem("unreadable sample entry")
                continue
            }
            let children = boxes(in: entry.payload.dropFirst(fixed), mayEndWithZero: true)
            inventory.tracks[inventory.tracks.count - 1].entries.append(
                MovieInventory.SampleEntry(
                    codec: entry.type, compressorName: handler == "vide" ? compressorName(of: entry) : "",
                    extensions: children.map(\.type),
                    timedKeys: children.filter { entry.type == "mebx" && $0.type == "keys" }.flatMap { timedKeys(in: $0) },
                    sound: handler == "soun"
                        ? bytes(at: entry.payload.lowerBound, count: fixed, in: entry)
                            .flatMap { Self.sound(fixedPart: $0, codec: entry.type) } : nil,
                    logCurveName: logCurveName(in: children),
                    ambientViewingEnvironments: children.filter { $0.type == "amve" }.map { payload($0) ?? [] }))
        }
    }

    /// The name of the log curve a picture entry's `logs` box holds: text that fills the box.
    ///
    /// - Parameter children: The boxes inside the entry.
    /// - Returns: The text of every such box, so that a second one goes no more unseen than the first, or
    ///   `nil` without one.
    private mutating func logCurveName(in children: [Box]) -> String? {
        let names = children.filter { $0.type == "logs" }.map { String(decoding: payload($0) ?? [], as: UTF8.self) }
        return names.isEmpty ? nil : names.joined(separator: ", ")
    }

    /// The bit of a timecode sample description's flags for drop-frame timecode (Apple's QuickTime File
    /// Format, "Timecode sample description", `0x0001`).
    private static let dropFrameFlag: UInt8 = 1

    /// Reads how a timecode track counts and its first sample, the one sample the reader ever reads:
    /// a time of day in it would say when the video was recorded.
    ///
    /// Apple's QuickTime File Format: a timecode sample description holds, after the 8 bytes every
    /// entry starts with, a reserved number, flags, a time scale, a frame duration and the frames
    /// counted in a second (1 byte); each sample is a 32-bit frame number.
    private mutating func readTimecode() {
        guard let table = sampleTable["stsd"], let sizes = sampleTable["stsz"],
            // The entry starts 8 bytes into the table, and its flags 20 bytes into the entry.
            let description = bytes(at: table.payload.lowerBound + 28, count: 13, in: table),
            let count = bytes(at: sizes.payload.lowerBound + 8, count: 4, in: sizes),
            let start = firstChunk(), let sample = source.bytes(in: start..<start + 4)
        else { return problem("unreadable timecode") }
        inventory.tracks[inventory.tracks.count - 1].timecode = MovieTimecodeTrack(
            frameRate: Int(description[12]), isDropFrame: description[3] & Self.dropFrameFlag != 0,
            sampleCount: Self.integer(count), firstFrame: Self.integer(sample))
    }

    /// Where the current track's first samples are in the file: the first entry of its chunk
    /// offsets, 32 or 64 bits long.
    ///
    /// - Returns: The offset, or `nil` when there is none in the file.
    private func firstChunk() -> Int? {
        let size = sampleTable["stco"] == nil ? 8 : 4
        guard let box = sampleTable["stco"] ?? sampleTable["co64"],
            let bytes = bytes(at: box.payload.lowerBound + 8, count: size, in: box),
            let offset = Int(exactly: bytes.reduce(UInt64(0)) { $0 << 8 | UInt64($1) }), offset <= source.count
        else { return nil }
        return offset
    }

    /// The bytes of a sample entry before the boxes inside it.
    ///
    /// - Parameters:
    ///   - entry: The entry.
    ///   - handler: The track's handler.
    /// - Returns: The length, or `nil` when it can't be read. An entry of a kind the reader doesn't
    ///   know is all fixed: its codec says enough to refuse it.
    private func fixedLength(of entry: Box, handler: String) -> Int? {
        // Every entry starts with 6 reserved bytes and a data reference index.
        switch (handler, entry.type) {
        case ("vide", _): return 78  // VisualSampleEntry, 12.1.3
        case ("soun", _):
            // QuickTime sound sample descriptions: versions 1 and 2 add fields to version 0's 28 bytes.
            guard let version = bytes(at: entry.payload.lowerBound + 8, count: 2, in: entry) else { return nil }
            switch version {
            case [0, 1]: return 44
            case [0, 2]: return 64
            default: return 28
            }
        case (_, "mebx"): return 8
        case (_, "tmcd"): return 26
        default: return entry.payload.count
        }
    }

    /// The channels and the sample rate of a sound entry (Apple's QuickTime File Format, "Sound sample
    /// descriptions"). Versions 0 and 1 hold a 16-bit channel count and a 16.16 fixed-point rate;
    /// version 2 holds a 64-bit floating-point rate and a 32-bit channel count.
    ///
    /// They are only shown, never checked, so numbers that can't be right are left out instead of
    /// being a problem with the file.
    ///
    /// - Parameters:
    ///   - bytes: The entry's fixed part.
    ///   - codec: The entry's type.
    /// - Returns: The sound, or `nil`, also when there are too few bytes for the version.
    static func sound(fixedPart bytes: [UInt8], codec: String) -> VideoDetails.Sound? {
        guard bytes.count >= 28 else { return nil }
        let channelCount: Int, sampleRate: Double
        if bytes[8..<10] == [0, 2] {
            guard bytes.count >= 44 else { return nil }
            sampleRate = Double(bitPattern: bytes[32..<40].reduce(UInt64(0)) { $0 << 8 | UInt64($1) })
            channelCount = Self.integer(Array(bytes[40..<44]))
        } else {
            channelCount = Self.integer(Array(bytes[16..<18]))
            sampleRate = Double(Self.integer(Array(bytes[24..<28]))) / 65_536
        }
        // A damaged number must not reach the screen: not a number, endless or absurd.
        guard (1...Self.maximumSoundChannels).contains(channelCount), sampleRate >= 1, sampleRate <= Self.maximumSampleRate
        else { return nil }
        return VideoDetails.Sound(channelCount: channelCount, sampleRate: sampleRate, codec: codec)
    }

    /// The name an encoder wrote into a video entry: a counted string in 32 bytes.
    ///
    /// - Parameter entry: The entry.
    /// - Returns: The name, or empty.
    private func compressorName(of entry: Box) -> String {
        guard let field = bytes(at: entry.payload.lowerBound + 42, count: 32, in: entry) else { return "" }
        // The whole field counts, not only the counted part: bytes after it would otherwise go
        // unseen by the allowlist check (AGENTS.md, "Fail closed").
        let name = field.dropFirst()
        let counted = name.startIndex + min(Int(field[0]), name.count)
        let end = name.lastIndex(where: { $0 != 0 }).map { max($0 + 1, counted) } ?? counted
        return String(decoding: name[..<end], as: UTF8.self)
    }

    /// The keys a timed metadata track declares: boxes named by a number, each with a `keyd` box
    /// that holds the namespace and the name.
    ///
    /// - Parameter box: The entry's `keys` box.
    /// - Returns: The keys.
    private mutating func timedKeys(in box: Box) -> [String] {
        var keys: [String] = []
        for key in boxes(in: box.payload) {
            guard let declaration = boxes(in: key.payload).first(where: { $0.type == "keyd" }),
                let bytes = payload(declaration), bytes.count >= 4
            else {
                problem("unreadable timed metadata key")
                continue
            }
            keys.append(Self.key(bytes))
        }
        return keys
    }

    // MARK: - Metadata

    /// Reads a user data list: each entry is an item, except a `meta` box and named containers.
    ///
    /// - Parameters:
    ///   - box: The `udta` box.
    ///   - path: Its path.
    ///   - depth: How many boxes are around it.
    private mutating func readUserData(_ box: Box, path: String, depth: Int) {
        for entry in boxes(in: box.payload, mayEndWithZero: true) {
            if entry.type == "meta" {
                read(entry, in: path, depth: depth + 1)
                continue
            }
            // International text (`©` types): a 16-bit length and a language, then the text.
            var text: String?
            if entry.type.hasPrefix("©"), let bytes = payload(entry), bytes.count >= 4 {
                text = String(decoding: bytes.dropFirst(4).prefix(Int(bytes[0]) << 8 | Int(bytes[1])), as: UTF8.self)
            }
            inventory.items.append(MovieInventory.Item(place: path, key: entry.type, text: text))
        }
    }

    /// Reads a metadata box: the names in `keys` and the values in `ilst`.
    ///
    /// - Parameters:
    ///   - box: The `meta` box.
    ///   - path: Its path.
    ///   - depth: How many boxes are around it.
    private mutating func readMetadata(_ box: Box, path: String, depth: Int) {
        // In ISO files `meta` is a full box, with 4 bytes of version and flags; in QuickTime it
        // holds its boxes at once, and `hdlr` is the first.
        let isPlain = bytes(at: box.payload.lowerBound + 4, count: 4, in: box) == Array("hdlr".utf8)
        var keys: [String] = []
        for child in boxes(in: isPlain ? box.payload : box.payload.dropFirst(4)) {
            switch child.type {
            case "keys":
                keys = metadataKeys(in: child)
                inventory.boxes.append("\(path)/keys")
            case "ilst":
                inventory.boxes.append("\(path)/ilst")
                readItems(child, keys: keys, place: path)
            default: read(child, in: path, depth: depth + 1)
            }
        }
    }

    /// Reads a `keys` box: a count, then one namespace and name each.
    ///
    /// - Parameter box: The box.
    /// - Returns: The keys, in order: `ilst` counts them from 1.
    private mutating func metadataKeys(in box: Box) -> [String] {
        var keys: [String] = []
        for entry in boxes(in: box.payload.dropFirst(8)) {
            // The entry's type is the namespace, and its payload the name.
            guard let name = payload(entry) else { break }
            keys.append("\(entry.type):\(String(decoding: name, as: UTF8.self))")
        }
        return keys
    }

    /// Reads an `ilst` box: one item per box, named by its number in `keys`, or by its own type in
    /// a file without `keys` (iTunes metadata).
    ///
    /// - Parameters:
    ///   - box: The box.
    ///   - keys: The names.
    ///   - place: The path of the `meta` box.
    private mutating func readItems(_ box: Box, keys: [String], place: String) {
        var used: Set<Int> = []
        for item in boxes(in: box.payload) {
            let number = item.number
            let isNumbered = number >= 1 && number <= keys.count
            if !isNumbered, !keys.isEmpty { problem("a metadata item without a key") }
            if isNumbered { used.insert(number) }
            var text: String?
            // A `data` box: a type indicator (1 is UTF-8), a locale and the value. An item holds
            // one; a second value, or any other box, would be in the file without being compared
            // with the allowlist (AGENTS.md, "Fail closed").
            var valueCount = 0
            for value in boxes(in: item.payload) {
                guard value.type == "data" else {
                    inventory.boxes.append("\(place)/ilst/\(value.type)")
                    continue
                }
                valueCount += 1
                guard let bytes = payload(value), bytes.count >= 8 else {
                    problem("unreadable metadata value")
                    continue
                }
                text = Self.text(of: Array(bytes[8...]), type: Self.integer(Array(bytes[0..<4]))) ?? text
            }
            if valueCount > 1 { problem("a metadata item with more than one value") }
            inventory.items.append(
                MovieInventory.Item(place: place, key: isNumbered ? keys[number - 1] : item.type, text: text))
        }
        // A name without a value is still in the file.
        for (index, key) in keys.enumerated() where !used.contains(index + 1) {
            inventory.items.append(MovieInventory.Item(place: place, key: key, text: nil))
        }
    }

    /// A metadata value as text: UTF-8 as it is, and a whole number's digits.
    ///
    /// - Parameters:
    ///   - bytes: The value.
    ///   - type: Its type indicator (Apple's QuickTime File Format, "Well-known types"): 1 is UTF-8, 21
    ///     and 22 are signed and unsigned big-endian integers of 1 to 4 bytes, and 65 to 67 signed ones
    ///     of 8, 16 and 32 bits.
    /// - Returns: The text, or `nil` for a value of another type.
    private static func text(of bytes: [UInt8], type: Int) -> String? {
        switch type {
        case 1: return String(decoding: bytes, as: UTF8.self)
        case 21, 22, 65...67:
            guard (1...4).contains(bytes.count) else { return nil }
            let value = integer(bytes), isNegative = type != 22 && bytes[0] >= 0x80
            return String(isNegative ? value - 1 << (8 * bytes.count) : value)
        default: return nil
        }
    }

    // MARK: - Boxes and bytes

    /// Splits a range of the file into boxes.
    ///
    /// - Parameters:
    ///   - range: The bytes to split.
    ///   - mayEndWithZero: Whether 32 zero bits may end the list, as in QuickTime user data and
    ///     sample entries.
    /// - Returns: The boxes; reading stops at the first that doesn't fit, with a problem.
    private mutating func boxes(in range: Range<Int>, mayEndWithZero: Bool = false) -> [Box] {
        var result: [Box] = []
        var position = range.lowerBound
        while position < range.upperBound {
            boxCount += 1
            guard boxCount <= Self.maximumBoxes else {
                problem("too many boxes")
                break
            }
            let left = range.upperBound - position
            if mayEndWithZero, left == 4, source.bytes(in: position..<range.upperBound) == [0, 0, 0, 0] { break }
            guard left >= 8, let header = source.bytes(in: position..<position + min(left, 32)) else {
                problem("a box header is cut off")
                break
            }
            var size = Self.integer(Array(header[0..<4])), headerSize = 8
            if size == 1, header.count >= 16 {
                // A 64-bit size follows the type. One past Int is past the file too.
                size = Int(exactly: header[8..<16].reduce(UInt64(0)) { $0 << 8 | UInt64($1) }) ?? .max
                headerSize = 16
            } else if size == 0 {
                size = left  // to the end of what holds it
            }
            var type = Self.name(header[4..<8])
            if type == "uuid", header.count >= headerSize + 16 {
                type += ":" + header[headerSize..<headerSize + 16].map { String(format: "%02x", $0) }.joined()
            }
            guard size >= headerSize, size <= left else {
                problem("a \(type) box doesn't fit")
                break
            }
            let number = Self.integer(Array(header[4..<8]))
            result.append(Box(type: type, number: number, payload: position + headerSize..<position + size))
            position += size
        }
        return result
    }

    /// A box's payload, read whole.
    ///
    /// - Parameter box: The box.
    /// - Returns: The bytes, or `nil` with a problem when it is too large or can't be read.
    private mutating func payload(_ box: Box) -> [UInt8]? {
        guard box.payload.count <= Self.maximumPayload, let bytes = source.bytes(in: box.payload) else {
            problem("a \(box.type) box can't be read")
            return nil
        }
        return bytes
    }

    /// A few bytes.
    ///
    /// - Parameters:
    ///   - start: The first byte's offset in the file.
    ///   - count: How many.
    ///   - box: The box they must be in.
    /// - Returns: The bytes, or `nil` when they aren't all there.
    private func bytes(at start: Int, count: Int, in box: Box) -> [UInt8]? {
        guard start + count <= box.payload.upperBound else { return nil }
        return source.bytes(in: start..<start + count)
    }

    /// Whether a free space holds only zeros. An editor or a recorder that leaves old bytes there
    /// (such as a movie header it replaced) would leave metadata nothing else lists.
    ///
    /// - Parameter range: The payload.
    /// - Returns: `false` for any other byte, and for more space than is checked.
    private mutating func isZero(_ range: Range<Int>) -> Bool {
        freeCount += range.count
        guard freeCount <= Self.maximumFreeSpace else { return false }
        for start in stride(from: range.lowerBound, to: range.upperBound, by: Self.maximumPayload) {
            let part = start..<min(start + Self.maximumPayload, range.upperBound)
            guard let bytes = source.bytes(in: part), !bytes.contains(where: { $0 != 0 }) else { return false }
        }
        return true
    }

    /// Records something that couldn't be read.
    ///
    /// - Parameter text: What.
    private mutating func problem(_ text: String) {
        inventory.problems.append("movie: \(text)")
    }

    /// A big-endian number.
    ///
    /// - Parameter bytes: Up to 4 bytes.
    /// - Returns: The number.
    private static func integer(_ bytes: [UInt8]) -> Int {
        bytes.reduce(0) { $0 << 8 | Int($1) }
    }

    /// A key declaration: 4 bytes of namespace, then the name.
    ///
    /// - Parameter bytes: The bytes, at least 4.
    /// - Returns: The key as ``MovieInventory/Item/key`` writes it.
    private static func key(_ bytes: [UInt8]) -> String {
        "\(name(bytes[0..<4])):\(String(decoding: bytes[4...], as: UTF8.self))"
    }

    /// A four-character code as text: ASCII and `©` as they are, anything else in hexadecimal, so
    /// that two different codes never read the same.
    ///
    /// - Parameter code: The 4 bytes.
    /// - Returns: The text.
    private static func name(_ code: ArraySlice<UInt8>) -> String {
        guard code.allSatisfy({ (0x20...0x7E).contains($0) || $0 == 0xA9 }) else {
            return "0x" + code.map { String(format: "%02x", $0) }.joined()
        }
        return String(String.UnicodeScalarView(code.map { Unicode.Scalar($0) }))
    }
}

extension MovieInventory {
    /// Reads what a movie carries.
    ///
    /// - Parameter source: The movie.
    public init(reading source: any MovieByteSource) {
        self = MovieReader.read(source)
    }
}
