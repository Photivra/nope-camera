import Foundation
import NopeCore

/// Writes a DNG copy that holds only the tags of a metadata plan: the RAW of the copy without
/// optional details (issue #132; docs/design/release-1.1.md, 7.4).
///
/// The copy is a new classic TIFF in the saved file's byte order. It is built from the copy
/// plan's allowlist (`MetadataPlan.allowlist(for: .raw, signed: false)`), never by deleting known
/// tags: every entry of IFD0, the EXIF, GPS and interoperability directories and the directories
/// reached through `SubIFDs` (the preview for file browsers, issue #131) is kept only if the
/// allowlist allows its tag in that directory, and a directory left with no entry is dropped with
/// its pointer. An ASCII value with a text rule that the saved value doesn't meet is replaced by
/// the value the rule asks for: `.exactly(s)` gives `s`, and `.blankDate` the Exif standard's
/// unknown date (`MetadataPlan.unknownDateTime`). Every other value, the RAW image data (IFD0's
/// strips or tiles) and the preview's JPEG are copied byte for byte; only their offsets change.
/// The Content Credentials tag and its store are not on an unsigned allowlist, so the copy has no
/// signature (string 32).
///
/// Privacy rule (AGENTS.md, "remove metadata through system APIs, never by editing bytes, and
/// fuzz any byte-level code that can't be avoided"): ImageIO can read a DNG but not write one, and
/// AVFoundation writes only the files it captures, so no system API can write this copy; this is
/// the byte-level code that can't be avoided. It is written from TIFF 6.0 (section 2: header,
/// directories, field types, ascending tags, word alignment), EXIF 3.0 (4.6.3, the pointers) and
/// DNG 1.7 (`SubIFDs`). Every read is bounds-checked, each directory is visited once, the walk is
/// capped at ``maximumDirectories``, and anything it can't walk safely is refused (``Failure``).
/// It is fuzzed in `DNGDetailFreeWriterTests`. What it returns is still read back with the
/// project's own reader before anything is shared (AGENTS.md, "Fail closed").
enum DNGDetailFreeWriter {
    /// Why a DNG can't be copied.
    enum Failure: Error, Equatable, Sendable {
        /// The bytes aren't a classic TIFF, or a directory or value lies outside the file, a
        /// directory is linked twice, there are too many, a field type is unknown, a tag is given
        /// twice in one directory, or image data is given without its lengths.
        case unreadable
        /// Two directories, values or pieces of image data share bytes.
        case overlappingData
        /// The allowlist keeps image data offsets without their lengths, or the reverse.
        case unpairedImageData
        /// A value with a text rule can't be made to meet it.
        case valueNotAllowed
        /// IFD0 keeps no image data.
        case noImage
        /// The copy or one of its SHORT offsets wouldn't fit its field.
        case tooLarge
    }

    /// More directories than any DNG the app writes; a file with more is refused.
    static let maximumDirectories = 64
    /// The largest file a classic TIFF can address: its offsets are 32-bit (TIFF 6.0, section 2).
    static let maximumFileSize = Int(UInt32.max)
    /// The SHORT field type.
    static let shortType = 3
    /// The LONG field type.
    static let longType = 4
    /// The TIFF field type RATIONAL: two LONGs, a numerator and a denominator.
    static let rationalType = 5
    /// The ASCII field type.
    static let asciiType = 2
    /// Bytes per value of each TIFF field type (TIFF 6.0, section 2; type 13, IFD, from TIFF
    /// Technical Note 1).
    static let typeSizes: [Int: Int] = [
        1: 1, 2: 1, 3: 2, 4: 4, 5: 8, 6: 1, 7: 1, 8: 2, 9: 4, 10: 8, 11: 4, 12: 8, 13: 4,
    ]
    /// Offsets of image data, with the tag that holds each one's lengths: `StripOffsets`,
    /// `TileOffsets` and `JPEGInterchangeFormat` (TIFF 6.0, sections 3, 15 and 22).
    static let dataOffsetTags: [UInt16: UInt16] = [0x0111: 0x0117, 0x0144: 0x0145, 0x0201: 0x0202]

    /// The copy, or `nil` when it can't be made safely.
    ///
    /// - Parameters:
    ///   - dng: The saved DNG.
    ///   - plan: The plan of the copy.
    /// - Returns: The copy's bytes, or `nil`.
    static func copy(of dng: Data, plan: MetadataPlan) -> Data? {
        try? write(dng, allowlist: plan.allowlist(for: .raw, signed: false))
    }

    /// The copy.
    ///
    /// - Parameters:
    ///   - dng: The saved DNG.
    ///   - allowlist: What the copy may hold: the copy plan's unsigned DNG allowlist.
    ///   - maximumFileSize: The largest copy allowed. Tests pass a smaller one.
    /// - Returns: The copy's bytes.
    /// - Throws: ``Failure`` when the file can't be copied safely.
    static func write(
        _ dng: Data, allowlist: MetadataAllowlist, maximumFileSize: Int = maximumFileSize
    ) throws(Failure) -> Data {
        var source = try Source(bytes: [UInt8](dng))
        try source.walk()
        let builder = Builder(source: source, allowlist: allowlist)
        guard let root = try builder.chain(source.first),
            root.entries.contains(where: { $0.tag == 0x0111 || $0.tag == 0x0144 })
        else { throw .noImage }
        return Data(try Layout(root: root, source: source).bytes(maximumFileSize: maximumFileSize))
    }

    /// The directory a pointer tag leads to, or `nil` if the tag isn't a pointer there, as the
    /// project's reader follows them (EXIF 3.0, 4.6.3; DNG 1.7, `SubIFDs`).
    ///
    /// - Parameters:
    ///   - tag: The tag.
    ///   - directory: The directory the tag is in.
    /// - Returns: The child directory's kind.
    static func childKind(of tag: UInt16, in directory: TIFFDirectory) -> TIFFDirectory? {
        switch (directory, tag) {
        case (.primary, 0x014A), (.subImage, 0x014A), (.followingImage, 0x014A): .subImage
        case (.primary, 0x8769), (.followingImage, 0x8769): .exif
        case (.primary, 0x8825), (.followingImage, 0x8825): .gps
        case (.exif, 0xA005): .interoperability
        default: nil
        }
    }
}

extension DNGDetailFreeWriter {
    /// One entry of the saved file.
    struct SourceEntry {
        /// The tag.
        let tag: UInt16
        /// The field type.
        let type: Int
        /// The number of values.
        let count: Int
        /// The value's bytes, in the file's byte order.
        let value: [UInt8]
        /// The directories it points to, by index into ``Source/directories``, for a pointer.
        var children: [Int] = []
        /// The image data it points to, for an offsets tag.
        var blocks: [Range<Int>] = []
        /// Whether it is exactly one RATIONAL of 0/0, the DNG specification's "unknown" (DNG 1.7,
        /// `NoiseReductionApplied`), which holds no figure.
        var isUnknownRational: Bool {
            type == DNGDetailFreeWriter.rationalType && count == 1 && value.allSatisfy { $0 == 0 }
        }

        /// Creates the value.
        ///
        /// - Parameters:
        ///   - tag: The tag.
        ///   - type: The field type.
        ///   - count: The number of values.
        ///   - value: The value's bytes, in the file's byte order.
        ///   - children: The directories it points to, by index into ``Source/directories``, for a pointer.
        ///   - blocks: The image data it points to, for an offsets tag.
        init(tag: UInt16, type: Int, count: Int, value: [UInt8], children: [Int] = [], blocks: [Range<Int>] = []) {
            self.tag = tag
            self.type = type
            self.count = count
            self.value = value
            self.children = children
            self.blocks = blocks
        }
    }

    /// One directory of the saved file.
    struct SourceDirectory {
        /// Its kind.
        let kind: TIFFDirectory
        /// Its entries, in file order.
        var entries: [SourceEntry]
        /// The next directory of its chain, by index, or `nil`.
        var next: Int?

        /// Creates the value.
        ///
        /// - Parameters:
        ///   - kind: Its kind.
        ///   - entries: Its entries, in file order.
        ///   - next: The next directory of its chain, by index, or `nil`.
        init(kind: TIFFDirectory, entries: [SourceEntry], next: Int?) {
            self.kind = kind
            self.entries = entries
            self.next = next
        }
    }

    /// The saved file, walked.
    struct Source {
        /// The file.
        let bytes: [UInt8]
        /// Whether it is big-endian (`MM`).
        let bigEndian: Bool
        /// Every directory read.
        var directories: [SourceDirectory] = []
        /// IFD0, by index.
        var first: Int? = nil
        /// Offsets of the directories read, against loops.
        private var visited: Set<Int> = []
        /// Every byte range a directory, a value or image data takes.
        private var ranges: [Range<Int>] = []

        /// Reads the header.
        ///
        /// - Parameter bytes: The file.
        /// - Throws: ``Failure/unreadable`` for anything but a classic TIFF header with an IFD0.
        init(bytes: [UInt8]) throws(Failure) {
            guard bytes.count >= 8 else { throw .unreadable }
            switch (bytes[0], bytes[1]) {
            case (0x49, 0x49): bigEndian = false
            case (0x4D, 0x4D): bigEndian = true
            default: throw .unreadable
            }
            self.bytes = bytes
            guard u16(2) == 42, u32(4) != 0 else { throw .unreadable }
        }

        /// Walks every directory reachable from the header.
        ///
        /// - Throws: ``Failure`` for anything that can't be walked safely.
        mutating func walk() throws(Failure) {
            first = try chain(from: u32(4), kind: .primary)
            let all = ranges.filter { !$0.isEmpty }.sorted { $0.lowerBound < $1.lowerBound }
            guard zip(all, all.dropFirst()).allSatisfy({ $0.upperBound <= $1.lowerBound }) else { throw .overlappingData }
        }

        /// Walks a chain of directories.
        ///
        /// - Parameters:
        ///   - start: The first directory's offset, 0 for none.
        ///   - kind: The first directory's kind; IFD0's chain continues as following images.
        /// - Returns: The first directory's index, or `nil` for none.
        private mutating func chain(from start: Int, kind: TIFFDirectory) throws(Failure) -> Int? {
            var offset = start
            var kind = kind
            var head: Int?
            var previous: Int?
            while offset != 0 {
                let (index, next) = try directory(at: offset, kind: kind)
                if let previous { directories[previous].next = index } else { head = index }
                previous = index
                offset = next
                if kind == .primary { kind = .followingImage }
            }
            return head
        }

        /// Reads one directory and its children.
        ///
        /// - Parameters:
        ///   - start: Where it starts.
        ///   - kind: Its kind.
        /// - Returns: Its index and the next directory's offset.
        private mutating func directory(at start: Int, kind: TIFFDirectory) throws(Failure) -> (Int, Int) {
            guard visited.count < DNGDetailFreeWriter.maximumDirectories, visited.insert(start).inserted,
                start + 2 <= bytes.count
            else { throw .unreadable }
            let count = u16(start)
            let end = start + 2 + count * 12 + 4
            guard end <= bytes.count else { throw .unreadable }
            ranges.append(start..<end)
            var entries: [SourceEntry] = []
            for index in 0..<count {
                let entry = try self.entry(at: start + 2 + index * 12)
                guard !entries.contains(where: { $0.tag == entry.tag }) else { throw .unreadable }
                entries.append(entry)
            }
            try pairImageData(in: &entries)
            let index = directories.count
            directories.append(SourceDirectory(kind: kind, entries: entries, next: nil))
            for (position, entry) in entries.enumerated() {
                guard let child = DNGDetailFreeWriter.childKind(of: entry.tag, in: kind) else { continue }
                var heads: [Int] = []
                for offset in try numbers(of: entry) {
                    if let head = try chain(from: offset, kind: child) { heads.append(head) }
                }
                directories[index].entries[position].children = heads
            }
            return (index, u32(end - 4))
        }

        /// Reads one entry and its value.
        ///
        /// - Parameter position: Where the entry starts.
        /// - Returns: The entry.
        private mutating func entry(at position: Int) throws(Failure) -> SourceEntry {
            let type = u16(position + 2)
            let count = u32(position + 4)
            // An unknown type's size is unknown, so where its value is can't be known either.
            guard let size = DNGDetailFreeWriter.typeSizes[type] else { throw .unreadable }
            let length = size * count
            var start = position + 8
            if length > 4 {
                start = u32(position + 8)
                guard start + length <= bytes.count else { throw .unreadable }
                ranges.append(start..<start + length)
            }
            return SourceEntry(tag: UInt16(u16(position)), type: type, count: count, value: Array(bytes[start..<start + length]))
        }

        /// Finds the image data of each offsets tag, with its lengths tag.
        ///
        /// - Parameter entries: The directory's entries.
        private mutating func pairImageData(in entries: inout [SourceEntry]) throws(Failure) {
            for (tag, lengthTag) in DNGDetailFreeWriter.dataOffsetTags {
                let offsetsIndex = entries.firstIndex { $0.tag == tag }
                let lengths = entries.first { $0.tag == lengthTag }
                // Offsets without their lengths, or lengths without their offsets, leave where the
                // data is in doubt.
                guard (offsetsIndex == nil) == (lengths == nil) else { throw .unreadable }
                guard let offsetsIndex, let lengths else { continue }
                let starts = try numbers(of: entries[offsetsIndex])
                let counts = try numbers(of: lengths)
                guard starts.count == counts.count, zip(starts, counts).allSatisfy({ $0 + $1 <= bytes.count })
                else { throw .unreadable }
                let blocks = zip(starts, counts).map { $0..<$0 + $1 }
                ranges += blocks
                entries[offsetsIndex].blocks = blocks
            }
        }

        /// The SHORT, LONG or IFD values of an entry that holds offsets or lengths.
        ///
        /// - Parameter entry: The entry.
        /// - Returns: Its values.
        /// - Throws: ``Failure/unreadable`` for another type.
        func numbers(of entry: SourceEntry) throws(Failure) -> [Int] {
            switch entry.type {
            case 3: return (0..<entry.count).map { Self.u16(entry.value, $0 * 2, bigEndian: bigEndian) }
            case 4, 13: return (0..<entry.count).map { Self.u32(entry.value, $0 * 4, bigEndian: bigEndian) }
            default: throw .unreadable
            }
        }

        /// A 16-bit value of the file; the caller has checked the bounds.
        private func u16(_ offset: Int) -> Int { Self.u16(bytes, offset, bigEndian: bigEndian) }

        /// A 32-bit value of the file; the caller has checked the bounds.
        private func u32(_ offset: Int) -> Int { Self.u32(bytes, offset, bigEndian: bigEndian) }

        /// A 16-bit value in a byte order.
        ///
        /// - Parameters:
        ///   - bytes: The bytes.
        ///   - offset: Where the value starts; `offset + 2` is within them.
        ///   - bigEndian: The byte order.
        static func u16(_ bytes: [UInt8], _ offset: Int, bigEndian: Bool) -> Int {
            let (first, second) = (Int(bytes[offset]), Int(bytes[offset + 1]))
            return bigEndian ? first << 8 | second : second << 8 | first
        }

        /// A 32-bit value in a byte order.
        ///
        /// - Parameters:
        ///   - bytes: The bytes.
        ///   - offset: Where the value starts; `offset + 4` is within them.
        ///   - bigEndian: The byte order.
        static func u32(_ bytes: [UInt8], _ offset: Int, bigEndian: Bool) -> Int {
            let (first, second) = (u16(bytes, offset, bigEndian: bigEndian), u16(bytes, offset + 2, bigEndian: bigEndian))
            return bigEndian ? first << 16 | second : second << 16 | first
        }
    }
}

extension DNGDetailFreeWriter {
    /// What one kept entry holds.
    enum Payload {
        /// Its value's bytes, unchanged or replaced to meet a text rule.
        case bytes([UInt8])
        /// Child directories, whose offsets are its values.
        case directories([OutputDirectory])
        /// Image data, whose offsets are its values.
        case data([Range<Int>])
    }

    /// One entry of the copy.
    final class OutputEntry {
        /// The tag.
        let tag: UInt16
        /// The field type.
        let type: Int
        /// The number of values.
        let count: Int
        /// What it holds.
        let payload: Payload
        /// Where its value goes when it doesn't fit the entry, set by ``Layout``.
        var valueOffset = 0
        /// Where each piece of its image data goes, set by ``Layout``.
        var blockOffsets: [Int] = []

        /// Creates an entry.
        ///
        /// - Parameters:
        ///   - tag: The tag.
        ///   - type: The field type.
        ///   - count: The number of values.
        ///   - payload: What it holds.
        init(tag: UInt16, type: Int, count: Int, payload: Payload) {
            self.tag = tag
            self.type = type
            self.count = count
            self.payload = payload
        }

        /// The size of its value, in bytes.
        ///
        /// Values are kept whole, pointers are LONG or IFD, and image data offsets are SHORT, LONG
        /// or IFD (``Source`` refuses any other type for them).
        var length: Int {
            switch payload {
            case .bytes(let bytes): bytes.count
            case .directories(let children): children.count * 4
            case .data: count * (type == DNGDetailFreeWriter.shortType ? 2 : 4)
            }
        }
    }

    /// One directory of the copy.
    final class OutputDirectory {
        /// Its entries, in ascending tag order.
        let entries: [OutputEntry]
        /// The next directory of its chain, or `nil`.
        var next: OutputDirectory?
        /// Where it goes, set by ``Layout``.
        var offset = 0

        /// Creates a directory.
        ///
        /// - Parameter entries: Its entries, in ascending tag order.
        init(entries: [OutputEntry]) {
            self.entries = entries
        }
    }

    /// Chooses what the copy keeps, from the allowlist.
    struct Builder {
        /// The saved file.
        let source: Source
        /// The copy plan's allowlist.
        let allowlist: MetadataAllowlist

        /// Creates the value.
        ///
        /// - Parameters:
        ///   - source: The saved file.
        ///   - allowlist: The copy plan's allowlist.
        init(source: Source, allowlist: MetadataAllowlist) {
            self.source = source
            self.allowlist = allowlist
        }

        /// The kept directories of a chain.
        ///
        /// - Parameter head: The chain's first directory, by index, or `nil`.
        /// - Returns: The first kept directory, or `nil` when none keeps an entry.
        func chain(_ head: Int?) throws(Failure) -> OutputDirectory? {
            var kept: [OutputDirectory] = []
            var index = head
            while let current = index {
                if let directory = try directory(source.directories[current]) { kept.append(directory) }
                index = source.directories[current].next
            }
            for (directory, next) in zip(kept, kept.dropFirst()) { directory.next = next }
            return kept.first
        }

        /// The kept entries of a directory.
        ///
        /// - Parameter directory: The saved directory.
        /// - Returns: The copy's directory, or `nil` when it keeps no entry.
        func directory(_ directory: SourceDirectory) throws(Failure) -> OutputDirectory? {
            var entries: [OutputEntry] = []
            for entry in directory.entries.sorted(by: { $0.tag < $1.tag }) {
                if let kept = try self.entry(entry, in: directory) { entries.append(kept) }
            }
            return entries.isEmpty ? nil : OutputDirectory(entries: entries)
        }

        /// One entry as the copy keeps it, or `nil` when the allowlist doesn't keep it.
        ///
        /// - Parameters:
        ///   - entry: The saved entry.
        ///   - directory: Its directory.
        /// - Returns: The copy's entry, or `nil`.
        func entry(_ entry: SourceEntry, in directory: SourceDirectory) throws(Failure) -> OutputEntry? {
            let kind = directory.kind
            let id = MetadataAllowlist.TagID(kind, entry.tag)
            let offsetsTag = DNGDetailFreeWriter.dataOffsetTags.first { $0.value == entry.tag }?.key
            let partner = DNGDetailFreeWriter.dataOffsetTags[entry.tag] ?? offsetsTag
            // Image data and its lengths are kept together or not at all.
            if let partner, allowlist.allows(id) != allowlist.allows(MetadataAllowlist.TagID(kind, partner)) {
                throw .unpairedImageData
            }
            guard allowlist.allows(id) else { return nil }
            // Privacy rule: a tag the plan allows only as "unknown" (one RATIONAL of 0/0, as
            // NoiseReductionApplied while Noise Data is off) is left out with any figure in it.
            if allowlist.unknownRationalTags.contains(id), !entry.isUnknownRational { return nil }
            if DNGDetailFreeWriter.childKind(of: entry.tag, in: kind) != nil {
                var children: [OutputDirectory] = []
                for head in entry.children {
                    if let child = try chain(head) { children.append(child) }
                }
                // A pointer to nothing kept goes with its directories. Offsets are written as
                // LONG unless the saved file used IFD (13).
                guard !children.isEmpty else { return nil }
                let type = entry.type == 13 ? 13 : DNGDetailFreeWriter.longType
                return OutputEntry(tag: entry.tag, type: type, count: children.count, payload: .directories(children))
            }
            if DNGDetailFreeWriter.dataOffsetTags[entry.tag] != nil {
                return OutputEntry(tag: entry.tag, type: entry.type, count: entry.count, payload: .data(entry.blocks))
            }
            guard let rule = allowlist.textRules[id] else {
                return OutputEntry(tag: entry.tag, type: entry.type, count: entry.count, payload: .bytes(entry.value))
            }
            let text = entry.type == DNGDetailFreeWriter.asciiType
                ? String(decoding: entry.value.prefix { $0 != 0 }, as: UTF8.self) : nil
            if rule.accepts(text) {
                return OutputEntry(tag: entry.tag, type: entry.type, count: entry.count, payload: .bytes(entry.value))
            }
            let replacement: String
            switch rule {
            case .exactly(let value): replacement = value
            case .blankDate: replacement = MetadataPlan.unknownDateTime
            case .prefix, .oneOf, .any: throw .valueNotAllowed
            }
            let bytes = Array(replacement.utf8) + [0]
            return OutputEntry(tag: entry.tag, type: DNGDetailFreeWriter.asciiType, count: bytes.count, payload: .bytes(bytes))
        }
    }

    /// Places and writes the copy: the header, then each directory followed by its values and
    /// its children, and the image data last, every item on a word boundary.
    struct Layout {
        /// The copy's IFD0.
        let root: OutputDirectory
        /// The saved file.
        let source: Source

        /// Creates the value.
        ///
        /// - Parameters:
        ///   - root: The copy's IFD0.
        ///   - source: The saved file.
        init(root: OutputDirectory, source: Source) {
            self.root = root
            self.source = source
        }

        /// Every directory, in the order they are placed.
        var order: [OutputDirectory] {
            var result: [OutputDirectory] = []
            func visit(_ directory: OutputDirectory?) {
                guard let directory else { return }
                result.append(directory)
                for entry in directory.entries {
                    if case .directories(let children) = entry.payload { children.forEach(visit) }
                }
                visit(directory.next)
            }
            visit(root)
            return result
        }

        /// The copy's bytes.
        ///
        /// - Parameter maximumFileSize: The largest copy allowed.
        /// - Returns: The bytes.
        /// - Throws: ``Failure/tooLarge`` when the copy or a SHORT offset doesn't fit.
        func bytes(maximumFileSize: Int) throws(Failure) -> [UInt8] {
            let directories = order
            var position = 8
            func align() { position += position % 2 }
            for directory in directories {
                align()
                directory.offset = position
                position += 2 + directory.entries.count * 12 + 4
                for entry in directory.entries where entry.length > 4 {
                    align()
                    entry.valueOffset = position
                    position += entry.length
                }
            }
            for directory in directories {
                for entry in directory.entries {
                    guard case .data(let blocks) = entry.payload else { continue }
                    entry.blockOffsets = blocks.map { block in
                        align()
                        defer { position += block.count }
                        return position
                    }
                }
            }
            guard position <= maximumFileSize else { throw .tooLarge }
            var file = [UInt8](repeating: 0, count: position)
            put(source.bigEndian ? [0x4D, 0x4D] : [0x49, 0x49], at: 0, into: &file)
            put(short(42) + long(directories[0].offset), at: 2, into: &file)
            for directory in directories {
                try write(directory, into: &file)
            }
            return file
        }

        /// Writes one directory, its values and its image data.
        ///
        /// - Parameters:
        ///   - directory: The directory, placed.
        ///   - file: The copy.
        private func write(_ directory: OutputDirectory, into file: inout [UInt8]) throws(Failure) {
            var table = short(directory.entries.count)
            for entry in directory.entries {
                let value = try self.value(of: entry)
                table += short(Int(entry.tag)) + short(entry.type) + long(entry.count)
                if value.count > 4 {
                    table += long(entry.valueOffset)
                    put(value, at: entry.valueOffset, into: &file)
                } else {
                    // A value that fits is left-justified in the entry (TIFF 6.0, section 2).
                    table += value + [UInt8](repeating: 0, count: 4 - value.count)
                }
                if case .data(let blocks) = entry.payload {
                    for (block, offset) in zip(blocks, entry.blockOffsets) {
                        put(Array(source.bytes[block]), at: offset, into: &file)
                    }
                }
            }
            put(table + long(directory.next?.offset ?? 0), at: directory.offset, into: &file)
        }

        /// The bytes of an entry's value, with offsets filled in.
        ///
        /// - Parameter entry: The entry, placed.
        /// - Returns: The value's bytes.
        private func value(of entry: OutputEntry) throws(Failure) -> [UInt8] {
            let offsets: [Int]
            switch entry.payload {
            case .bytes(let bytes): return bytes
            case .directories(let children): offsets = children.map(\.offset)
            case .data: offsets = entry.blockOffsets
            }
            guard entry.type == DNGDetailFreeWriter.shortType else { return offsets.flatMap(long) }
            guard offsets.allSatisfy({ $0 <= Int(UInt16.max) }) else { throw .tooLarge }
            return offsets.flatMap(short)
        }

        /// A SHORT in the copy's byte order.
        private func short(_ value: Int) -> [UInt8] {
            let pair = [UInt8(truncatingIfNeeded: value >> 8), UInt8(truncatingIfNeeded: value)]
            return source.bigEndian ? pair : pair.reversed()
        }

        /// A LONG in the copy's byte order.
        private func long(_ value: Int) -> [UInt8] {
            let (high, low) = (short(value >> 16), short(value))
            return source.bigEndian ? high + low : low + high
        }

        /// Copies bytes into the copy.
        ///
        /// - Parameters:
        ///   - bytes: The bytes.
        ///   - position: Where they go.
        ///   - file: The copy.
        private func put(_ bytes: [UInt8], at position: Int, into file: inout [UInt8]) {
            file.replaceSubrange(position..<position + bytes.count, with: bytes)
        }
    }
}
