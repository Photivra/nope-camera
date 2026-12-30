#if DEBUG
// Debug-only: lists what the camera and the app write into files (issue #22). Compiled only in the
// Debug configuration.
//
// Privacy: names, paths, types and lengths only. Bytes are kept only of entries that aren't on the
// app's lists, at most `FileEntryList.keptBytes` of each, and never of picture or sound data.

import Foundation
import ImageIO

@testable @_spi(NopeInternals) import NopeCore

/// The entries found in the sweep's files, by name, with the formats they came from.
struct FileEntryList {
    /// The most bytes kept of one unlisted entry.
    static let keptBytes = 512

    /// An entry that isn't on today's lists.
    struct Unlisted {
        /// What it is, such as `box`, `item` or `tag`.
        let kind: String
        /// The first format it was found in.
        let format: String
        /// Its length in bytes, or `nil` when only its name was read.
        let byteCount: Int?
        /// Its first bytes in hexadecimal, or its value as text.
        let content: String
    }

    /// The formats each entry was found in.
    private(set) var formats: [String: Set<String>] = [:]
    /// The entries that aren't on today's lists, by name.
    private(set) var unlisted: [String: Unlisted] = [:]

    /// One line for each entry and format: the name or path, a tab, the format. Sorted, each once.
    var lines: String {
        formats.flatMap { name, formats in formats.map { "\(name)\t\($0)" } }.sorted().joined(separator: "\n") + "\n"
    }

    /// One line for each unlisted entry: its name, kind, length, first format and bytes, separated by tabs.
    var unlistedLines: String {
        unlisted.sorted { $0.key < $1.key }.map { name, entry in
            [name, entry.kind, entry.byteCount.map(String.init) ?? "-", entry.format, entry.content].joined(separator: "\t")
        }.joined(separator: "\n") + "\n"
    }

    /// Adds an entry.
    ///
    /// - Parameters:
    ///   - name: Its name or path.
    ///   - format: The format it came from.
    ///   - kind: What it is.
    ///   - isListed: Whether it is on today's lists.
    ///   - byteCount: Its length.
    ///   - content: Its bytes or value, used only when it isn't listed.
    private mutating func add(
        _ name: String, _ format: String, kind: String, isListed: Bool, byteCount: Int? = nil, content: @autoclosure () -> String = ""
    ) {
        let name = Self.printable(name)
        formats[name, default: []].insert(format)
        if !isListed, unlisted[name] == nil {
            unlisted[name] = Unlisted(kind: kind, format: format, byteCount: byteCount, content: content())
        }
    }

    /// A name without control characters, so that one entry is one line.
    private static func printable(_ name: String) -> String {
        String(name.unicodeScalars.map { $0.value < 32 || $0.value == 127 ? "\u{FFFD}" : Character($0) })
    }

    /// Bytes as hexadecimal text.
    static func hex(_ bytes: some Sequence<UInt8>) -> String {
        bytes.map { String(format: "%02x", $0) }.joined()
    }

    // MARK: - Movies

    /// Everything a movie of this app may hold today, whatever the switches and the codec.
    static let movieList: MovieAllowlist = {
        var settings = MetadataSettings()
        for item in MetadataItem.allCases { settings.set(item, isOn: true) }
        var all = MovieAllowlist.playable(.hevc)
        for codec in [.hevc, .proRes422HQ, .proRes422, .proRes422LT, .proRes422Proxy, .proResRAWHQ, .proResRAW] as [VideoFormat.Codec] {
            for curve in [nil, .appleLog, .appleLog2] as [VideoFormat.LogCurve?] {
                var plan = MovieMetadataPlan(
                    settings: settings, options: VideoConfig.metadata(appVersion: "1"), codec: codec, startedAt: .now,
                    timeZone: .current, location: PhotoLocation(latitude: 1, longitude: 1), playback: .markedAsSlowMotion,
                    logCurve: curve)
                plan.timecode = MovieTimecode(frameNumber: 0, frameRate: 30)
                let list = plan.allowlist()
                all.boxes.formUnion(list.boxes)
                all.handlers.formUnion(list.handlers)
                all.codecs.formUnion(list.codecs)
                all.entryExtensions.formUnion(list.entryExtensions)
                all.items.formUnion(list.items)
                all.timedKeys.formUnion(list.timedKeys)
                all.handlerNames.formUnion(list.handlerNames)
                all.compressorNames.formUnion(list.compressorNames)
            }
        }
        return all
    }()

    /// Lists a movie.
    ///
    /// - Parameters:
    ///   - url: Its file.
    ///   - format: The format it came from.
    /// - Returns: Anything the app's own reader couldn't read, or the reason the file wasn't opened.
    mutating func addMovie(_ url: URL, _ format: String) -> [String] {
        guard let file = try? MovieFile(url: url) else { return ["the file can't be opened"] }
        let list = Self.movieList, inventory = MovieInventory(reading: file)
        for box in BoxWalker.boxes(in: file) {
            let isListed =
                switch box.place {
                case .file: list.boxes.contains(box.path)
                case .sampleEntry: list.codecs.contains(box.type)
                case .inSampleEntry: list.entryExtensions.contains(box.type)
                }
            add(box.path, format, kind: "box", isListed: isListed, byteCount: box.payload.count, content: Self.hex(file.first(Self.keptBytes, of: box.payload)))
        }
        for brand in inventory.brands { add(brand, format, kind: "brand", isListed: true) }
        for name in inventory.handlerNames { add(name, format, kind: "handler name", isListed: list.handlerNames.contains(name)) }
        for item in inventory.items {
            add(item.key, format, kind: "item in \(item.place)", isListed: list.items.contains(item.key), content: item.text ?? "")
        }
        for track in inventory.tracks {
            add(track.handler, format, kind: "track", isListed: list.handlers.contains(track.handler))
            for entry in track.entries {
                if !entry.compressorName.isEmpty {
                    add(entry.compressorName, format, kind: "compressor name", isListed: list.compressorNames.contains(entry.compressorName))
                }
                for key in entry.timedKeys { add(key, format, kind: "timed key", isListed: list.timedKeys.contains(key)) }
                if let curve = entry.logCurveName {
                    add(curve, format, kind: "log curve", isListed: VideoFormat.LogCurve.allNames.contains(curve))
                }
            }
        }
        return inventory.problems
    }

    // MARK: - Photos

    /// HEIF boxes that only hold or place others, which the app's reader opens without listing them.
    private static let heifStructure: Set<String> = ["ipco", "ipma", "infe"]

    /// Lists a photo.
    ///
    /// - Parameters:
    ///   - data: Its file.
    ///   - kind: The kind of file.
    ///   - format: The format it came from.
    ///   - allowlist: Everything a photo of this kind may hold today, whatever the switches.
    /// - Returns: Anything the app's own reader couldn't read.
    mutating func addPhoto(_ data: Data, _ kind: PhotoFormat, _ format: String, allowlist: MetadataAllowlist) -> [String] {
        let bytes = [UInt8](data), inventory = MetadataFileReader.read(data, format: kind).inventory
        for field in TIFFFields.fields(in: bytes, isTIFF: kind == .raw) {
            let isListed = field.directory.map { allowlist.allows(MetadataAllowlist.TagID($0, field.tag)) } ?? false
            add(field.name, format, kind: "tag", isListed: isListed, byteCount: field.byteCount, content: field.summary)
        }
        if kind == .heif {
            let file = MovieData(bytes)
            for box in BoxWalker.boxes(in: file) {
                add(
                    box.path, format, kind: "box", isListed: Self.heifStructure.contains(box.type) || allowlist.blocks.contains { $0.hasSuffix(":\(box.type)") },
                    byteCount: box.payload.count, content: Self.hex(file.first(Self.keptBytes, of: box.payload)))
            }
        }
        for block in inventory.blocks { add(block, format, kind: "block", isListed: allowlist.blocks.contains(block)) }
        for property in inventory.xmpProperties {
            let name = MetadataAllowlist.XMPName(property.namespace, property.name)
            add("\(property.namespace)\(property.name)", format, kind: "XMP", isListed: allowlist.xmpProperties.contains(name), content: property.value)
        }
        return inventory.problems
    }
}

extension VideoFormat.LogCurve {
    /// The names of every curve the app knows.
    fileprivate static var allNames: Set<String> { [Self.appleLog.movieName, Self.appleLog2.movieName] }
}

extension MovieByteSource {
    /// The start of a range.
    fileprivate func first(_ count: Int, of range: Range<Int>) -> [UInt8] {
        bytes(in: range.lowerBound..<min(range.upperBound, range.lowerBound + count)) ?? []
    }
}

/// Walks the boxes of a movie or a HEIF file (ISO/IEC 14496-12, 4.2), also those the app's own reader
/// doesn't open.
enum BoxWalker {
    /// Where a box is.
    enum Place { case file, sampleEntry, inSampleEntry }

    /// One box.
    struct Box {
        /// The types of the boxes around it and its own, separated by slashes.
        let path: String
        /// Its own type.
        let type: String
        /// Its bytes after the header.
        let payload: Range<Int>
        /// Where it is.
        let place: Place
    }

    /// Boxes that hold nothing but boxes.
    private static let containers: Set<String> = [
        "moov", "trak", "mdia", "minf", "stbl", "edts", "dinf", "udta", "gmhd", "tapt", "tref", "mvex", "moof", "traf", "iprp", "ipco",
        "wave", "sinf", "schi",
    ]

    /// The bytes of a sample entry before its boxes, by the kind of track: picture and sound (QuickTime
    /// File Format, "Sample descriptions"), timed metadata (8).
    private static func fixedPart(_ handler: String, _ file: some MovieByteSource, _ entry: Range<Int>) -> Int? {
        switch handler {
        case "vide": 78
        case "soun":
            switch number(file, entry.lowerBound + 8, 2) {
            case 1: 44
            case 2: 64
            default: 28
            }
        case "meta": 8
        default: nil
        }
    }

    /// Every box, in file order.
    ///
    /// - Parameter file: The file.
    static func boxes(in file: some MovieByteSource) -> [Box] {
        var found: [Box] = [], handler = ""
        func walk(_ range: Range<Int>, _ parent: String, _ place: Place, _ depth: Int) {
            guard depth < 16 else { return }
            for (type, payload) in children(range, of: file) {
                let path = parent.isEmpty ? type : "\(parent)/\(type)"
                found.append(Box(path: path, type: type, payload: payload, place: place))
                let next: Place = place == .file ? .file : .inSampleEntry
                if place == .sampleEntry {
                    if let skipped = fixedPart(handler, file, payload), payload.count > skipped {
                        walk(payload.lowerBound + skipped..<payload.upperBound, path, .inSampleEntry, depth + 1)
                    }
                } else if type == "hdlr", path.hasSuffix("mdia/hdlr") {
                    handler = name(file, payload.lowerBound + 8)
                } else if type == "stsd" {
                    walk(rest(payload, 8), path, .sampleEntry, depth + 1)
                } else if type == "meta" {
                    // ISO's has a version and flags first, QuickTime's hasn't.
                    let isPlain = name(file, payload.lowerBound + 4) == "hdlr"
                    walk(rest(payload, isPlain ? 0 : 4), path, next, depth + 1)
                } else if type == "iinf" {
                    walk(rest(payload, number(file, payload.lowerBound, 1) == 0 ? 6 : 8), path, next, depth + 1)
                } else if type == "iref" || type == "dref" {
                    walk(rest(payload, type == "iref" ? 4 : 8), path, next, depth + 1)
                } else if containers.contains(type) || path.hasSuffix("gmhd/tmcd") {
                    walk(payload, path, next, depth + 1)
                }
            }
        }
        walk(0..<file.count, "", .file, 0)
        return found
    }

    /// A range without its first bytes.
    private static func rest(_ range: Range<Int>, _ count: Int) -> Range<Int> {
        min(range.lowerBound + count, range.upperBound)..<range.upperBound
    }

    /// The boxes directly in a range; what is left after the last whole one isn't listed.
    private static func children(_ range: Range<Int>, of file: some MovieByteSource) -> [(type: String, payload: Range<Int>)] {
        var result: [(String, Range<Int>)] = [], at = range.lowerBound
        while at + 8 <= range.upperBound {
            var size = number(file, at, 4), header = 8
            if size == 1, at + 16 <= range.upperBound { (size, header) = (number(file, at + 8, 8), 16) }
            if size == 0 { size = range.upperBound - at }
            guard size >= header, size <= range.upperBound - at else { break }
            let isUUID = name(file, at + 4) == "uuid" && size >= header + 16
            let type = isUUID ? "uuid-" + FileEntryList.hex(file.bytes(in: at + header..<at + header + 16) ?? []) : name(file, at + 4)
            result.append((type, at + header..<at + size))
            at += size
        }
        return result
    }

    /// A big-endian number, or 0 outside the file.
    private static func number(_ file: some MovieByteSource, _ at: Int, _ count: Int) -> Int {
        guard at >= 0, at + count <= file.count, let bytes = file.bytes(in: at..<at + count) else { return 0 }
        return Int(truncatingIfNeeded: bytes.reduce(UInt64(0)) { $0 << 8 | UInt64($1) })
    }

    /// Four bytes as a type; a byte that isn't a letter, a digit or a sign as hexadecimal.
    private static func name(_ file: some MovieByteSource, _ at: Int) -> String {
        guard at >= 0, at + 4 <= file.count, let bytes = file.bytes(in: at..<at + 4) else { return "" }
        return bytes.map { (32..<127).contains($0) ? String(UnicodeScalar($0)) : $0 == 0xA9 ? "©" : String(format: "\\x%02x", $0) }.joined()
    }
}

/// Reads the fields of a TIFF or EXIF block, with their type and size (TIFF 6.0, section 2).
enum TIFFFields {
    /// One field.
    struct Field {
        /// The directory's name and the tag, such as `IFD0 0xC761`.
        let name: String
        /// The directory as the app's lists name it, or `nil` for one they don't have.
        let directory: TIFFDirectory?
        /// The tag.
        let tag: UInt16
        /// The TIFF type.
        let type: Int
        /// The number of values.
        let count: Int
        /// The length of the values, in bytes.
        let byteCount: Int
        /// The first bytes of the values.
        let bytes: [UInt8]

        /// The type, the number of values and the first bytes.
        var summary: String { "type \(type), count \(count), \(FileEntryList.hex(bytes))" }
    }

    /// The bytes of one value, by type.
    private static let sizes = [1: 1, 2: 1, 3: 2, 4: 4, 5: 8, 6: 1, 7: 1, 8: 2, 9: 4, 10: 8, 11: 4, 12: 8, 13: 4, 16: 8, 17: 8, 18: 8]

    /// The fields of a file: a TIFF, or the first EXIF block in a HEIF or JPEG file.
    ///
    /// - Parameters:
    ///   - file: The file.
    ///   - isTIFF: Whether the file itself is a TIFF, as a DNG is.
    static func fields(in file: [UInt8], isTIFF: Bool) -> [Field] {
        var start = 0
        if !isTIFF {
            let mark = Array("Exif\0\0".utf8)
            guard
                let found = (0..<max(file.count - 14, 0)).first(where: { at in
                    file[at] == mark[0] && file[at..<at + 6].elementsEqual(mark) && ([0x49, 0x4D].contains(file[at + 6]) && file[at + 6] == file[at + 7])
                })
            else { return [] }
            start = found + 6
        }
        let block = file[start...]
        guard block.count > 8 else { return [] }
        let isLittle = block[start] == 0x49
        func number(_ at: Int, _ count: Int) -> Int? {
            guard at >= 0, start + at + count <= file.count else { return nil }
            let bytes = file[start + at..<start + at + count]
            return Int(truncatingIfNeeded: (isLittle ? Array(bytes.reversed()) : Array(bytes)).reduce(UInt64(0)) { $0 << 8 | UInt64($1) })
        }
        var result: [Field] = [], seen: Set<Int> = []
        func read(_ offset: Int, _ name: String, _ directory: TIFFDirectory?) {
            guard offset > 0, seen.insert(offset).inserted, let count = number(offset, 2), count < 1000 else { return }
            for index in 0..<count {
                let at = offset + 2 + index * 12
                guard let tag = number(at, 2), let type = number(at + 2, 2), let values = number(at + 4, 4) else { return }
                let length = values * (sizes[type] ?? 1), place = length <= 4 ? at + 8 : number(at + 8, 4) ?? 0
                let end = min(start + place + min(length, 64), file.count)
                result.append(
                    Field(
                        name: "\(name) 0x\(String(format: "%04X", tag))", directory: directory, tag: UInt16(tag), type: type,
                        count: values, byteCount: length, bytes: start + place < end ? Array(file[start + place..<end]) : []))
                let child: (String, TIFFDirectory?)? =
                    switch tag {
                    case 0x8769: ("Exif", .exif)
                    case 0x8825: ("GPS", .gps)
                    case 0xA005: ("Interop", .interoperability)
                    case 0x014A: ("SubIFD", .subImage)
                    default: nil
                    }
                if let child {
                    for value in 0..<min(values, 16) { read(number((length <= 4 ? at + 8 : place) + value * 4, 4) ?? 0, child.0, child.1) }
                }
            }
            if let next = number(offset + 2 + count * 12, 4), next > 0 { read(next, "IFD1", .followingImage) }
        }
        read(number(4, 4) ?? 0, "IFD0", .primary)
        return result
    }
}
#endif
