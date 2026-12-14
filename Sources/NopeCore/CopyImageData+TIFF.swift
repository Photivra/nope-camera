import Foundation

/// The DNG part of ``CopyImageData``: walks a classic TIFF and says what each byte is
/// (issue #132; ``CopyImageAccount``).
///
/// Accounted for: the 8-byte header; each directory's entry count, entries and next-directory
/// field; every value that doesn't fit its entry; the image data each directory points to
/// (`StripOffsets`, `TileOffsets`, `JPEGInterchangeFormat`, each with its lengths); and at most one
/// padding byte before an item that starts on a word boundary (TIFF 6.0, section 2: "the value
/// must begin on a word boundary"). The image data is IFD0's tiles or strips, joined (the RAW, as
/// ``MetadataFileReader`` reads it), then the strips of each directory reached through `SubIFDs`,
/// joined (the preview for file browsers, issue #131).
///
/// Image data anywhere else is left over, like a gap: a second set of image data in IFD0 (strips
/// beside its tiles), tiles or a `JPEGInterchangeFormat` picture in a preview's directory, and any
/// image data in another directory. It would be compared with nothing and read by no reader, so a
/// copy that holds some is never shared.
///
/// Privacy rule (AGENTS.md, "Fail closed"): this only reads. Every read is bounds-checked, each
/// directory is visited once, the walk is capped at ``maximumDirectories``, and anything it can't
/// walk (an unknown field type, a value outside the file, a loop, items that share bytes) gives
/// `nil`, which fails the copy. It is fuzzed in `CopyImageDataTIFFTests`.
enum TIFFCopyAccount {
    /// The most directories walked; the app's DNG has up to four (IFD0, its preview, EXIF, GPS).
    static let maximumDirectories = 64

    /// Bytes per value of each TIFF field type (TIFF 6.0, section 2; type 13, IFD, from TIFF
    /// Technical Note 1).
    static let typeSizes: [Int: Int] = [
        1: 1, 2: 1, 3: 2, 4: 4, 5: 8, 6: 1, 7: 1, 8: 2, 9: 4, 10: 8, 11: 4, 12: 8, 13: 4,
    ]

    /// Tags that point to child directories: `SubIFDs`, the EXIF, GPS and interoperability
    /// pointers (DNG 1.7; EXIF 3.0, 4.6.3).
    static let directoryPointerTags: Set<Int> = [0x014A, 0x8769, 0x8825, 0xA005]

    /// The `SubIFDs` tag, whose directories hold the preview.
    static let subIFDsTag = 0x014A

    /// Offsets of image data, with the tag that holds each one's lengths: `StripOffsets` with
    /// `StripByteCounts`, `TileOffsets` with `TileByteCounts`, `JPEGInterchangeFormat` with its
    /// length (TIFF 6.0, sections 3, 15 and 22).
    static let dataOffsetTags: [Int: Int] = [0x0111: 0x0117, 0x0144: 0x0145, 0x0201: 0x0202]

    /// `StripOffsets`.
    static let stripOffsetsTag = 0x0111
    /// `TileOffsets`.
    static let tileOffsetsTag = 0x0144

    /// The account of a file, or `nil` when it can't be walked to its end.
    ///
    /// - Parameter bytes: The file's bytes.
    /// - Returns: The account, or `nil`.
    static func account(_ bytes: [UInt8]) -> CopyImageAccount? {
        var walk = Walk(bytes: bytes)
        return try? walk.run()
    }

    /// Why a walk stopped.
    struct Unwalkable: Error {
        /// Creates the error.
        init() {}
    }

    /// One walk over a file.
    struct Walk {
        /// The file.
        let bytes: [UInt8]
        /// Whether the file is big-endian (`MM`).
        var bigEndian = false
        /// Directories already read, against loops.
        var visited: Set<Int> = []
        /// Every byte range accounted for, apart from padding.
        var ranges: [Range<Int>] = [0..<8]
        /// IFD0's image data.
        var primary: [UInt8]?
        /// The image data of each directory reached through `SubIFDs`, in walk order.
        var previews: [[UInt8]] = []
        /// The bytes of image data that is neither IFD0's RAW nor a preview's strips.
        var otherImageDataByteCount = 0

        /// Creates the value.
        ///
        /// - Parameters:
        ///   - bytes: The file.
        ///   - bigEndian: Whether the file is big-endian (`MM`).
        ///   - visited: Directories already read, against loops.
        ///   - ranges: Every byte range accounted for, apart from padding.
        ///   - primary: IFD0's image data.
        ///   - previews: The image data of each directory reached through `SubIFDs`, in walk order.
        ///   - otherImageDataByteCount: The bytes of image data that is neither IFD0's RAW nor a preview's strips.
        init(
            bytes: [UInt8],
            bigEndian: Bool = false,
            visited: Set<Int> = [],
            ranges: [Range<Int>] = [0..<8],
            primary: [UInt8]? = nil,
            previews: [[UInt8]] = [],
            otherImageDataByteCount: Int = 0
        ) {
            self.bytes = bytes
            self.bigEndian = bigEndian
            self.visited = visited
            self.ranges = ranges
            self.primary = primary
            self.previews = previews
            self.otherImageDataByteCount = otherImageDataByteCount
        }

        /// Walks the whole file.
        ///
        /// - Returns: The account.
        /// - Throws: ``Unwalkable`` for anything that can't be walked.
        mutating func run() throws(Unwalkable) -> CopyImageAccount {
            guard bytes.count >= 8 else { throw Unwalkable() }
            switch (bytes[0], bytes[1]) {
            case (0x49, 0x49): bigEndian = false
            case (0x4D, 0x4D): bigEndian = true
            default: throw Unwalkable()
            }
            guard u16(2) == 42 else { throw Unwalkable() }
            try chain(from: u32(4), isPrimary: true, isPreview: false)
            guard let primary else { throw Unwalkable() }
            return CopyImageAccount(
                imageData: [Data(primary)] + previews.map { Data($0) }, unaccountedByteCount: try unaccounted())
        }

        /// The bytes no range or padding covers.
        ///
        /// - Returns: Their count.
        /// - Throws: ``Unwalkable`` when two ranges share bytes.
        func unaccounted() throws(Unwalkable) -> Int {
            var cursor = 0
            var left = 0
            for range in ranges.filter({ !$0.isEmpty }).sorted(by: { $0.lowerBound < $1.lowerBound }) {
                guard range.lowerBound >= cursor else { throw Unwalkable() }
                let gap = range.lowerBound - cursor
                // One byte before a word-aligned item is its padding (TIFF 6.0, section 2).
                if !(gap == 1 && range.lowerBound % 2 == 0) { left += gap }
                cursor = range.upperBound
            }
            return left + bytes.count - cursor + otherImageDataByteCount
        }

        /// Walks a directory and the ones chained after it.
        ///
        /// - Parameters:
        ///   - start: The first directory's offset; 0 for none.
        ///   - isPrimary: Whether the first is IFD0.
        ///   - isPreview: Whether the chain was reached through `SubIFDs`.
        mutating func chain(from start: Int, isPrimary: Bool, isPreview: Bool) throws(Unwalkable) {
            var next = start
            var first = isPrimary
            // IFD0 must exist: a file without it has no RAW.
            guard !isPrimary || next != 0 else { throw Unwalkable() }
            while next != 0 {
                next = try directory(at: next, isPrimary: first, isPreview: isPreview)
                first = false
            }
        }

        /// Walks one directory and its children.
        ///
        /// - Parameters:
        ///   - start: Where it starts.
        ///   - isPrimary: Whether it is IFD0.
        ///   - isPreview: Whether it was reached through `SubIFDs`.
        /// - Returns: The next directory's offset.
        mutating func directory(at start: Int, isPrimary: Bool, isPreview: Bool) throws(Unwalkable) -> Int {
            guard visited.count < maximumDirectories, visited.insert(start).inserted, start + 2 <= bytes.count
            else { throw Unwalkable() }
            let count = u16(start)
            let end = start + 2 + count * 12 + 4
            guard end <= bytes.count else { throw Unwalkable() }
            ranges.append(start..<end)
            var values: [Int: [Int]] = [:]
            var children: [(tag: Int, offsets: [Int])] = []
            for index in 0..<count {
                let position = start + 2 + index * 12
                let tag = u16(position)
                let type = u16(position + 2)
                let valueCount = u32(position + 4)
                guard let size = typeSizes[type] else { throw Unwalkable() }
                let length = size * valueCount
                var valueStart = position + 8
                if length > 4 {
                    valueStart = u32(position + 8)
                    guard valueStart + length <= bytes.count else { throw Unwalkable() }
                    ranges.append(valueStart..<valueStart + length)
                }
                let holdsNumbers = directoryPointerTags.contains(tag) || dataOffsetTags.keys.contains(tag)
                    || dataOffsetTags.values.contains(tag)
                guard holdsNumbers else { continue }
                guard type == 3 || type == 4 || type == 13 else { throw Unwalkable() }
                let numbers = (0..<valueCount).map { size == 2 ? u16(valueStart + $0 * 2) : u32(valueStart + $0 * 4) }
                guard values.updateValue(numbers, forKey: tag) == nil else { throw Unwalkable() }
                if directoryPointerTags.contains(tag) { children.append((tag, numbers)) }
            }
            var data: [Int: [UInt8]] = [:]
            for (tag, lengthTag) in dataOffsetTags {
                guard (values[tag] == nil) == (values[lengthTag] == nil) else { throw Unwalkable() }
                guard let starts = values[tag], let lengths = values[lengthTag] else { continue }
                guard starts.count == lengths.count, zip(starts, lengths).allSatisfy({ $0 + $1 <= bytes.count })
                else { throw Unwalkable() }
                ranges += zip(starts, lengths).map { $0..<$0 + $1 }
                data[tag] = zip(starts, lengths).flatMap { bytes[$0..<$0 + $1] }
            }
            // The one set of image data this directory may hold: IFD0's RAW (its tiles, or else its
            // strips) or a preview's strips. Whatever else it points to is left over.
            var compared: Int?
            if isPrimary {
                compared = data[tileOffsetsTag] == nil ? stripOffsetsTag : tileOffsetsTag
                primary = data[tileOffsetsTag] ?? data[stripOffsetsTag]
            } else if isPreview {
                compared = stripOffsetsTag
                if let strips = data[stripOffsetsTag] { previews.append(strips) }
            }
            otherImageDataByteCount += data.filter { $0.key != compared }.reduce(0) { $0 + $1.value.count }
            let next = u32(end - 4)
            for child in children {
                for offset in child.offsets {
                    try chain(from: offset, isPrimary: false, isPreview: child.tag == subIFDsTag)
                }
            }
            return next
        }

        /// A 16-bit value; the caller has checked the bounds.
        func u16(_ offset: Int) -> Int {
            let (first, second) = (Int(bytes[offset]), Int(bytes[offset + 1]))
            return bigEndian ? first << 8 | second : second << 8 | first
        }

        /// A 32-bit value; the caller has checked the bounds.
        func u32(_ offset: Int) -> Int {
            let (first, second) = (u16(offset), u16(offset + 2))
            return bigEndian ? first << 16 | second : second << 16 | first
        }
    }
}
