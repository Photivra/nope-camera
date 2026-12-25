import CoreGraphics
import Foundation
import ImageIO
@_spi(NopeInternals) import NopeCore

/// Adds a small JPEG preview to a DNG, so Finder, Files and other file browsers can show a
/// thumbnail of a RAW file (issue #131; docs/design/release-1.1.md, sections 19 and 40).
///
/// Stability: stable since 1.2.
///
/// The preview is made by the app from the file's own RAW data, with the same ImageIO decoding
/// the Last Photo viewer's preview uses (``ImageIOPreviewer``), at most the app's longest side
/// (`DNGPreviewOptions`, decision 211, item A15) on its longest side, and encoded with the system
/// JPEG encoder at the first of the app's qualities that fits its byte budget. It is placed by ``DNGPreviewLayout`` in a
/// directory of its own, reached through a `SubIFDs` entry in IFD0, the place DNG gives previews
/// (DNG 1.7, chapter 3: "reduced resolution (or quality) thumbnails or previews, if any, should
/// use NewSubFileType equal to 1"). IFD0 stays where it is and keeps the RAW; the RAW image data
/// is not changed, only moved 12 bytes later with everything after the new entry.
///
/// Why a `SubIFDs` directory and not a second directory chained after IFD0: measured with
/// ImageIO on macOS 27 (2026-11-29, a 256 × 256 test DNG), both are found and used as the file's
/// thumbnail, but with a chained directory ImageIO reports that directory's `Compression` (7)
/// and `Orientation` as the RAW's own; with `SubIFDs` it reports the RAW's (1). Finder, Files and
/// Photos on the devices are device check 19 (docs/plans/1.1.0.md, 4.5 and 7).
///
/// The preview is stored in the RAW's own pixel orientation, not turned upright: ImageIO applies
/// IFD0's `Orientation` to the preview too (measured as above: an orientation of 6 turned a
/// 256 × 192 preview into 192 × 256), as DNG applies IFD0's orientation to the whole file.
///
/// Honesty: the preview is a processed picture, and the app names it wherever the file's
/// contents are listed (What's in This Photo). The RAW is still the same single unprocessed
/// frame: the read-back compares its image data with the camera's byte for byte.
///
/// Privacy rule: the preview carries no details of its own. Its directory holds only what the
/// picture needs to open, and its JPEG only what the system encoder writes to describe a picture
/// (`DNGPreviewRules`); the read-back rejects anything else, and the file is then saved without
/// the preview (AGENTS.md, "Fail closed"). Nothing is written to disk or cached.
public struct DNGPreviewWriter: DNGPreviewing {
    /// The longest sides tried in turn, in pixels: the app's longest side, then three quarters of
    /// it when no quality fits the budget at the first (the owner, 2026-11-30, for 1024 and 768;
    /// provisional until device check 19).
    ///
    /// - Parameter jpeg: The app's preview size.
    /// - Returns: The sides, largest first.
    static func longestSides(for jpeg: DNGPreviewOptions.JPEG) -> [Int] {
        [jpeg.longestSide, jpeg.longestSide * 3 / 4]
    }

    /// Decodes a DNG to the preview's picture, at most a given number of pixels on its longest
    /// side, or `nil` when it can't. Tests pass a fake: ImageIO doesn't decode a hand-built DNG
    /// in the Simulator.
    let picture: @Sendable (Data, Int) -> CGImage?

    /// Creates the app's writer, which decodes with ImageIO.
    public init() {
        self.init(picture: Self.decodedPicture(of:maximumPixelSize:))
    }

    /// Creates a writer with another decoder.
    ///
    /// - Parameter picture: Decodes a DNG's bytes to a picture of at most the given longest side.
    init(picture: @escaping @Sendable (Data, Int) -> CGImage?) {
        self.picture = picture
    }

    /// The DNG with its preview: at the first of ``longestSides(for:)`` whose picture fits the
    /// budget at one of the app's qualities (`DNGPreviewOptions.JPEG.qualities`).
    ///
    /// - Parameters:
    ///   - dng: The DNG as the camera wrote it.
    ///   - options: The app's preview size and qualities (`DNGPreviewOptions`); the read-back
    ///     checks the preview against the size.
    /// - Returns: The same file with the preview added, or `nil` for a HEIF or JPEG, when the RAW
    ///   can't be decoded, the JPEG doesn't fit the budget at any size and quality, or the file
    ///   can't take the preview safely (``DNGPreviewLayout/Failure``).
    public func addingPreview(to dng: PhotoFile, jpeg options: DNGPreviewOptions.JPEG) -> PhotoFile? {
        guard dng.format == .raw else { return nil }
        for side in Self.longestSides(for: options) {
            guard let image = picture(dng.data, side), max(image.width, image.height) <= side else { return nil }
            guard let jpeg = Self.encoded(image, qualities: options.qualities, maximumByteCount: options.maximumByteCount)
            else { continue }
            let data = try? DNGPreviewLayout.insert(jpeg: jpeg, width: image.width, height: image.height, into: dng.data)
            return data.map { PhotoFile(format: .raw, data: $0) }
        }
        return nil
    }

    /// The picture as a JPEG within the size budget, at the first of the qualities that fits, or
    /// `nil` when none fits or the encoder fails. The encoder embeds no thumbnail.
    ///
    /// - Parameters:
    ///   - image: The picture.
    ///   - qualities: The qualities to try in turn, from 0 to 1: the app's.
    ///   - maximumByteCount: The budget, in bytes: the app's.
    /// - Returns: The JPEG's bytes.
    static func encoded(_ image: CGImage, qualities: [Double], maximumByteCount: Int) -> Data? {
        for quality in qualities {
            let options: [String: Any] = [
                kCGImageDestinationLossyCompressionQuality as String: quality,
                kCGImageDestinationEmbedThumbnail as String: false,
            ]
            let data = try? PhotoEncoder.encode(image, typeIdentifier: ImageIOPreviewer.jpegType, options: options)
            if let data, data.count <= maximumByteCount { return data }
        }
        return nil
    }

    /// Decodes a DNG's RAW data with ImageIO at a reduced size, in the RAW's own orientation
    /// (`kCGImageSourceCreateThumbnailWithTransform` off), always from the RAW data itself
    /// (`kCGImageSourceCreateThumbnailFromImageAlways`), without caching, and draws it into a new
    /// 8-bit sRGB image with none of the file's properties.
    ///
    /// - Parameters:
    ///   - data: The DNG's bytes.
    ///   - maximumPixelSize: The longest side, in pixels.
    /// - Returns: The picture, or `nil` if ImageIO can't decode the file.
    static func decodedPicture(of data: Data, maximumPixelSize: Int) -> CGImage? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: false,
            kCGImageSourceThumbnailMaxPixelSize: maximumPixelSize,
            kCGImageSourceShouldCache: false,
        ]
        // The picture is drawn into a new opaque 8-bit sRGB bitmap, a form the JPEG encoder takes
        // (`ImageIOThumbnailer.drawnImage(of:maximumPixelSize:)` explains why).
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
            let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary),
            let space = CGColorSpace(name: CGColorSpace.sRGB),
            let context = CGContext(
                data: nil, width: image.width, height: image.height, bitsPerComponent: 8,
                bytesPerRow: image.width * PhotoThumbnail.bytesPerPixel, space: space,
                bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
        else { return nil }
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        return context.makeImage()
    }
}

extension RAWDeveloper: DNGPreviewing {
    /// The DNG with its preview for file browsers, made by ``DNGPreviewWriter``: the developer
    /// that develops the HEIF and JPEG copies also gives the DNG its preview, so every save
    /// pipeline that develops with it, the Lock Screen camera's included, saves DNGs with one.
    ///
    /// - Parameters:
    ///   - dng: The DNG as the camera wrote it.
    ///   - jpeg: The app's preview size (`DNGPreviewOptions`), from the save's plan.
    /// - Returns: The file with the preview, or `nil` when none can be made.
    public func addingPreview(to dng: PhotoFile, jpeg: DNGPreviewOptions.JPEG) -> PhotoFile? {
        DNGPreviewWriter().addingPreview(to: dng, jpeg: jpeg)
    }
}

/// Places a JPEG preview in a DNG: one `SubIFDs` entry (`0x014A`) inserted into IFD0, and the
/// preview's directory, its values and the JPEG appended at the end of the file.
///
/// This is byte-level code that can't be avoided (no system API adds a preview to a DNG it
/// didn't write), so it follows AGENTS.md: it is written from TIFF 6.0 (section 2: header, IFDs,
/// field types, ascending tag order and word alignment), TIFF Technical Note 2 (`Compression` 7)
/// and DNG 1.7 (chapter 3, `SubIFDs` and previews), every read is bounds-checked, the walk is
/// capped and visits each directory once, and it is fuzz-tested (`DNGPreviewTests`). It adds and
/// changes nothing else: no tag is removed or rewritten, and every offset that points past the new
/// entry moves 12 bytes, the entry's size, which keeps every value on its word boundary. The same
/// insertion is what `NopeSigning`'s manifest slot makes for the signature, which is applied after
/// this and finds the preview's directory through `SubIFDs` like any other. ``DNGLookLayout`` uses
/// the same walk and insertion for a picture style's develop settings, before the preview.
///
/// A file it can't change safely is refused (``Failure``), and the DNG is saved as the camera
/// wrote it. Whatever it returns is read back against the allowlist before it is kept.
enum DNGPreviewLayout {
    /// Why a file can't take a preview, or another entry in IFD0.
    enum Failure: Error, Equatable, Sendable {
        /// The bytes aren't a classic TIFF, or a directory or value lies outside the file.
        case unreadable
        /// IFD0 already has `SubIFDs`: the file already holds a preview or another image.
        case alreadyHasSubImages
        /// IFD0 already has a Content Credentials store: a preview added now would break the
        /// signature, which must cover it.
        case alreadySigned
        /// Two directories, values or pieces of image data share bytes, so a change to one would
        /// change the other: a value that crosses the insertion point always shares bytes with
        /// IFD0's own entries.
        case overlappingData
        /// An offset stored as SHORT, the directory's entry count, or the grown file wouldn't
        /// fit its field.
        case tooLarge
        /// The preview is empty or has no pixels.
        case emptyPreview
        /// IFD0 already has develop settings (``DNGLookLayout``).
        case alreadyHasSettings
        /// The develop settings are too short to be a value of their own (``DNGLookLayout``).
        case emptySettings
        /// IFD0 already has lens correction instructions (``DNGLensCorrectionLayout``).
        case alreadyHasLensCorrections
        /// The instructions are too short to be a value of their own (``DNGLensCorrectionLayout``).
        case emptyLensCorrections
    }

    /// The `SubIFDs` tag (TIFF-EP; DNG 1.7, chapter 4).
    static let subIFDsTag = 0x014A
    /// The Content Credentials tag (C2PA 2.2, appendix A.3.3).
    static let contentCredentialsTag = 0xCD41
    /// The size of one IFD entry, and so how far every later byte moves.
    static let entrySize = 12
    /// More directories than any DNG the app writes; a file with more is refused, so a loop or a
    /// hostile file can't make the walk unbounded.
    static let maximumDirectories = 64
    /// The largest file a classic TIFF can address: its offsets are 32-bit (TIFF 6.0, section 2).
    static let maximumFileSize = Int(UInt32.max)
    /// The SHORT and LONG field types (TIFF 6.0, section 2).
    static let shortType = 3
    /// The LONG field type.
    static let longType = 4

    /// Pointer tags whose values are offsets of child directories: SubIFDs, the EXIF, GPS and
    /// interoperability directories (TIFF 6.0 supplements, EXIF 3.0).
    static let directoryPointerTags: Set<Int> = [0x014A, 0x8769, 0x8825, 0xA005]
    /// Offsets of image data, with the tag that holds each one's length: StripOffsets with
    /// StripByteCounts, TileOffsets with TileByteCounts, FreeOffsets with FreeByteCounts and
    /// JPEGInterchangeFormat with its length (TIFF 6.0, sections 3, 15 and 22).
    static let dataOffsetTags: [Int: Int] = [0x0111: 0x0117, 0x0144: 0x0145, 0x0120: 0x0121, 0x0201: 0x0202]
    /// Bytes per value of each TIFF field type (TIFF 6.0, section 2; type 13, IFD, from
    /// TIFF Technical Note 1).
    static let typeSizes: [Int: Int] = [
        1: 1, 2: 1, 3: 2, 4: 4, 5: 8, 6: 1, 7: 1, 8: 2, 9: 4, 10: 8, 11: 4, 12: 8, 13: 4,
    ]

    /// Adds a JPEG preview to a DNG.
    ///
    /// - Parameters:
    ///   - jpeg: The preview, a complete JPEG stream.
    ///   - width: The preview's width, in pixels.
    ///   - height: The preview's height, in pixels.
    ///   - dng: The DNG as the camera wrote it.
    ///   - maximumFileSize: The largest file allowed. Tests pass a smaller one.
    /// - Returns: The DNG with the preview.
    /// - Throws: ``Failure`` if the file can't take the preview safely.
    static func insert(
        jpeg: Data, width: Int, height: Int, into dng: Data, maximumFileSize: Int = DNGPreviewLayout.maximumFileSize
    ) throws(Failure) -> Data {
        guard !jpeg.isEmpty, width > 0, height > 0 else { throw .emptyPreview }
        var layout = try Layout(bytes: [UInt8](dng))
        try layout.walk(refusing: [subIFDsTag: .alreadyHasSubImages, contentCredentialsTag: .alreadySigned])
        return Data(
            try layout.inserting(preview: [UInt8](jpeg), width: width, height: height, maximumFileSize: maximumFileSize))
    }
}

extension DNGPreviewLayout {
    /// One offset field somewhere in the file, and the offset it holds.
    struct Offset: Equatable {
        /// Where the field is.
        let position: Int
        /// Whether the field is a SHORT (2 bytes) rather than a LONG.
        let isShort: Bool
        /// The offset it holds.
        let value: Int

        /// Creates an offset field.
        ///
        /// - Parameters:
        ///   - position: Where the field is.
        ///   - isShort: Whether the field is a SHORT rather than a LONG.
        ///   - value: The offset it holds.
        init(position: Int, isShort: Bool, value: Int) {
            self.position = position
            self.isShort = isShort
            self.value = value
        }
    }

    /// The parsed file: its byte order, IFD0, every offset field and every byte range a value or
    /// image data takes.
    struct Layout {
        /// The file.
        let bytes: [UInt8]
        /// Whether the file is big-endian (`MM`).
        let bigEndian: Bool
        /// Where IFD0 starts.
        let firstDirectory: Int
        /// Every offset field.
        private(set) var offsets: [Offset] = []
        /// Every out-of-line value and every piece of image data, as byte ranges.
        private(set) var ranges: [Range<Int>] = []
        /// Directories already read, against loops.
        private var visited: Set<Int> = []
        /// The byte range of each directory read: its count, entries and next-directory field.
        private var directories: [Range<Int>] = []
        /// IFD0's tags that refuse the file, each with its reason (``walk(refusing:)``).
        private var refusedTags: [Int: Failure] = [:]

        /// Reads the header.
        ///
        /// - Parameter bytes: The file.
        /// - Throws: ``Failure/unreadable`` for anything but a classic TIFF header.
        init(bytes: [UInt8]) throws(Failure) {
            guard bytes.count >= 8 else { throw .unreadable }
            switch (bytes[0], bytes[1]) {
            case (0x49, 0x49): bigEndian = false
            case (0x4D, 0x4D): bigEndian = true
            default: throw .unreadable
            }
            self.bytes = bytes
            guard Self.u16(bytes, 2, bigEndian: bigEndian) == 42 else { throw .unreadable }
            firstDirectory = Self.u32(bytes, 4, bigEndian: bigEndian)
            // A file with no IFD0 has no RAW to take a preview.
            guard firstDirectory != 0 else { throw .unreadable }
        }

        /// Walks every directory reachable from the header.
        ///
        /// - Parameter refusedTags: The tags IFD0 may not have, each with the reason thrown.
        /// - Throws: ``Failure`` for an unreadable directory or value, or an IFD0 that has one of
        ///   those tags.
        mutating func walk(refusing refusedTags: [Int: Failure]) throws(Failure) {
            self.refusedTags = refusedTags
            try walkChain(from: firstDirectory, isMain: true)
            // No two of them may share bytes (TIFF 6.0 gives each its own place): otherwise the
            // entry's 12 bytes, a moved offset or the new entry count would change another one.
            let all = (ranges + directories).filter { !$0.isEmpty }.sorted { $0.lowerBound < $1.lowerBound }
            guard zip(all, all.dropFirst()).allSatisfy({ $0.upperBound <= $1.lowerBound }) else { throw .overlappingData }
        }

        /// Walks a directory and the directories chained after it.
        ///
        /// - Parameters:
        ///   - start: The first directory's offset.
        ///   - isMain: Whether this is IFD0's chain.
        private mutating func walkChain(from start: Int, isMain: Bool) throws(Failure) {
            var next = start
            var first = isMain
            while next != 0 {
                next = try walkDirectory(at: next, isFirst: first)
                first = false
            }
        }

        /// Records one directory's offsets and ranges, walks its children, and returns the next
        /// directory's offset.
        ///
        /// - Parameters:
        ///   - start: Where the directory starts.
        ///   - isFirst: Whether it is IFD0.
        /// - Returns: The next directory's offset, 0 for none.
        private mutating func walkDirectory(at start: Int, isFirst: Bool) throws(Failure) -> Int {
            guard visited.count < maximumDirectories, visited.insert(start).inserted, start + 2 <= bytes.count
            else { throw .unreadable }
            let count = u16(start)
            let nextField = start + 2 + count * entrySize
            guard nextField + 4 <= bytes.count else { throw .unreadable }
            directories.append(start..<nextField + 4)
            var dataOffsets: [Int: [Int]] = [:]
            var lengths: [Int: [Int]] = [:]
            for index in 0..<count {
                let entry = try walkEntry(at: start + 2 + index * entrySize, inFirst: isFirst)
                // A tag given twice would leave which data is the image's in doubt.
                if let tag = entry.dataOffsetTag {
                    guard dataOffsets.updateValue(entry.values, forKey: tag) == nil else { throw .unreadable }
                }
                if let tag = entry.lengthTag {
                    guard lengths.updateValue(entry.values, forKey: tag) == nil else { throw .unreadable }
                }
            }
            for (tag, lengthTag) in dataOffsetTags {
                // Offsets without their lengths, or lengths without their offsets, leave where the
                // data is in doubt (a reader may pair strip offsets with tile lengths).
                guard (dataOffsets[tag] == nil) == (lengths[lengthTag] == nil) else { throw .unreadable }
                guard let starts = dataOffsets[tag], let counts = lengths[lengthTag] else { continue }
                guard starts.count == counts.count, zip(starts, counts).allSatisfy({ $0 + $1 <= bytes.count })
                else { throw .unreadable }
                ranges += zip(starts, counts).map { $0..<$0 + $1 }
            }
            offsets.append(Offset(position: nextField, isShort: false, value: u32(nextField)))
            return u32(nextField)
        }

        /// What one entry gave the directory's walk: offsets of image data, or their lengths.
        struct EntryValues {
            /// The tag, when it holds offsets of image data.
            let dataOffsetTag: Int?
            /// The tag, when it holds the lengths of image data.
            let lengthTag: Int?
            /// Its SHORT or LONG values, for those two kinds; otherwise none.
            let values: [Int]

            /// Creates an entry's values.
            ///
            /// - Parameters:
            ///   - dataOffsetTag: The tag, when it holds offsets of image data.
            ///   - lengthTag: The tag, when it holds the lengths of image data.
            ///   - values: Its SHORT or LONG values, for those two kinds; otherwise none.
            init(dataOffsetTag: Int?, lengthTag: Int?, values: [Int]) {
                self.dataOffsetTag = dataOffsetTag
                self.lengthTag = lengthTag
                self.values = values
            }
        }

        /// Records one entry's out-of-line value, the offsets it holds, and its child directories.
        ///
        /// - Parameters:
        ///   - position: Where the entry starts.
        ///   - inFirst: Whether the entry is in IFD0.
        /// - Returns: The entry's image data offsets or lengths, if it holds either.
        /// - Throws: ``Failure`` for an unreadable value or an IFD0 with a refused tag.
        private mutating func walkEntry(at position: Int, inFirst: Bool) throws(Failure) -> EntryValues {
            let tag = u16(position)
            let type = u16(position + 2)
            let count = u32(position + 4)
            if inFirst, let refusal = refusedTags[tag] { throw refusal }
            // An unknown type's size is unknown, so where its value is can't be known either.
            guard let size = typeSizes[type] else { throw .unreadable }
            let length = size * count
            var valueStart = position + 8
            if length > 4 {
                valueStart = u32(position + 8)
                guard valueStart + length <= bytes.count else { throw .unreadable }
                offsets.append(Offset(position: position + 8, isShort: false, value: valueStart))
                ranges.append(valueStart..<valueStart + length)
            }
            let pointsToDirectories = directoryPointerTags.contains(tag)
            let holdsOffsets = pointsToDirectories || dataOffsetTags.keys.contains(tag)
            let holdsLengths = dataOffsetTags.values.contains(tag)
            guard holdsOffsets || holdsLengths else { return EntryValues(dataOffsetTag: nil, lengthTag: nil, values: []) }
            guard type == shortType || type == longType || type == 13 else { throw .unreadable }
            let values = (0..<count).map { index in size == 2 ? u16(valueStart + index * 2) : u32(valueStart + index * 4) }
            guard holdsOffsets else { return EntryValues(dataOffsetTag: nil, lengthTag: tag, values: values) }
            for (index, value) in values.enumerated() {
                offsets.append(Offset(position: valueStart + index * size, isShort: size == 2, value: value))
                if pointsToDirectories { try walkChain(from: value, isMain: false) }
            }
            return EntryValues(dataOffsetTag: pointsToDirectories ? nil : tag, lengthTag: nil, values: values)
        }

        /// The insertion point of a tag: after IFD0's entries with a lower tag number.
        ///
        /// - Parameter tag: The new entry's tag.
        /// - Returns: Where the entry goes.
        func insertionPoint(of tag: Int) -> Int {
            let count = u16(firstDirectory)
            let lower = (0..<count).filter { u16(firstDirectory + 2 + $0 * entrySize) < tag }.count
            return firstDirectory + 2 + lower * entrySize
        }

        /// Builds the new file.
        ///
        /// - Parameters:
        ///   - preview: The JPEG.
        ///   - width: Its width in pixels.
        ///   - height: Its height in pixels.
        ///   - maximumFileSize: The largest file allowed.
        /// - Returns: The file with the entry, the preview's directory and the JPEG.
        /// - Throws: ``Failure`` if a field overflows.
        func inserting(preview: [UInt8], width: Int, height: Int, maximumFileSize: Int) throws(Failure) -> [UInt8] {
            // The JPEG follows its directory, whose size doesn't depend on where it starts.
            try inserting(tag: subIFDsTag, type: longType, count: 1, maximumFileSize: maximumFileSize) { start in
                previewDirectory(at: start, jpegLength: preview.count, width: width, height: height) + preview
            }
        }

        /// Builds the new file with one more entry in IFD0, whose value is the offset of a block
        /// appended at the end of the file, on a word boundary (TIFF 6.0, section 2). IFD0 stays
        /// where it is, and every offset that points past the new entry moves by its size.
        ///
        /// - Parameters:
        ///   - tag: The entry's tag, which IFD0 doesn't have.
        ///   - type: Its field type.
        ///   - count: Its number of values.
        ///   - maximumFileSize: The largest file allowed.
        ///   - block: Makes the block from where it starts in the new file.
        /// - Returns: The file with the entry and the block.
        /// - Throws: ``Failure`` if a field overflows.
        func inserting(
            tag: Int, type: Int, count: Int, maximumFileSize: Int, block: (_ start: Int) -> [UInt8]
        ) throws(Failure) -> [UInt8] {
            let point = insertionPoint(of: tag)
            guard u16(firstDirectory) < Int(UInt16.max) else { throw .tooLarge }
            var file = bytes
            for offset in offsets where offset.value >= point {
                let moved = offset.value + entrySize
                guard !offset.isShort || moved <= Int(UInt16.max) else { throw .tooLarge }
                write(moved, at: offset.position, isShort: offset.isShort, into: &file)
            }
            write(u16(firstDirectory) + 1, at: firstDirectory, isShort: true, into: &file)
            let shiftedLength = file.count + entrySize
            let start = shiftedLength + shiftedLength % 2
            let appended = block(start)
            guard start + appended.count <= maximumFileSize else { throw .tooLarge }
            file.insert(contentsOf: entry(tag: tag, type: type, count: count, value: start), at: point)
            file += [UInt8](repeating: 0, count: start - file.count)
            return file + appended
        }

        /// Builds the new file with one more entry in IFD0, whose value follows IFD0 directly, before
        /// the image data. IFD0 stays where it is, and every offset that points past the new entry
        /// moves by the entry and the value, padded to a word boundary (TIFF 6.0, section 2).
        ///
        /// For a value ImageIO needs to decode the RAW: with an opcode list after the image data it
        /// gives no picture (measured with macOS 27.3 and the iOS 27.2 Simulator, 2026-12-24).
        ///
        /// - Parameters:
        ///   - tag: The entry's tag, which IFD0 doesn't have.
        ///   - type: Its field type, of one byte per value.
        ///   - value: Its value, longer than 4 bytes.
        ///   - maximumFileSize: The largest file allowed.
        /// - Returns: The file with the entry and the value.
        /// - Throws: ``Failure`` if a field overflows.
        func inserting(tag: Int, type: Int, value: [UInt8], maximumFileSize: Int) throws(Failure) -> [UInt8] {
            let point = insertionPoint(of: tag)
            let count = u16(firstDirectory)
            let end = firstDirectory + 2 + count * entrySize + 4
            let padded = value + [UInt8](repeating: 0, count: value.count % 2)
            let growth = entrySize + padded.count
            guard count < Int(UInt16.max), bytes.count + growth <= maximumFileSize else { throw .tooLarge }
            var file = bytes
            for offset in offsets where offset.value >= point {
                let moved = offset.value + growth
                guard !offset.isShort || moved <= Int(UInt16.max) else { throw .tooLarge }
                write(moved, at: offset.position, isShort: offset.isShort, into: &file)
            }
            write(count + 1, at: firstDirectory, isShort: true, into: &file)
            file.insert(contentsOf: padded, at: end)
            file.insert(contentsOf: entry(tag: tag, type: type, count: value.count, value: end + entrySize), at: point)
            return file
        }

        /// The preview's directory and its out-of-line value, ready to append; the JPEG follows
        /// it. Its tags are exactly the preview tags of `MetadataField.catalog`, in ascending
        /// order: what a JPEG picture needs to open, and nothing about the photo.
        ///
        /// - Parameters:
        ///   - start: Where the directory starts.
        ///   - jpegLength: The JPEG's length.
        ///   - width: The preview's width.
        ///   - height: The preview's height.
        /// - Returns: The directory's bytes.
        func previewDirectory(at start: Int, jpegLength: Int, width: Int, height: Int) -> [UInt8] {
            let entryCount = 11
            let bitsOffset = start + 2 + entryCount * entrySize + 4
            // BitsPerSample's three SHORTs, padded to a word boundary; the JPEG follows.
            let jpegOffset = bitsOffset + 6 + 2
            let entries: [[UInt8]] = [
                entry(tag: 0x00FE, type: longType, count: 1, value: DNGPreviewRules.newSubFileType),  // NewSubFileType
                entry(tag: 0x0100, type: longType, count: 1, value: width),  // ImageWidth
                entry(tag: 0x0101, type: longType, count: 1, value: height),  // ImageLength
                entry(tag: 0x0102, type: shortType, count: 3, value: bitsOffset),  // BitsPerSample, out of line
                entry(tag: 0x0103, type: shortType, count: 1, value: DNGPreviewRules.compression),  // Compression
                entry(tag: 0x0106, type: shortType, count: 1, value: DNGPreviewRules.photometricInterpretation),
                entry(tag: 0x0111, type: longType, count: 1, value: jpegOffset),  // StripOffsets
                entry(tag: 0x0115, type: shortType, count: 1, value: DNGPreviewRules.samplesPerPixel),
                entry(tag: 0x0116, type: longType, count: 1, value: height),  // RowsPerStrip: one strip
                entry(tag: 0x0117, type: longType, count: 1, value: jpegLength),  // StripByteCounts
                entry(tag: 0x011C, type: shortType, count: 1, value: Int(DNGPreviewRules.planarConfiguration)),
            ]
            var directory = short(entryCount) + entries.flatMap { $0 } + long(0)
            for bits in DNGPreviewRules.bitsPerSample { directory += short(bits) }
            return directory + [0, 0]
        }

        /// One IFD entry in the file's byte order. A SHORT that fits in the entry is written in
        /// its first two bytes, as TIFF 6.0 requires ("left-justified").
        ///
        /// - Parameters:
        ///   - tag: The tag.
        ///   - type: The field type.
        ///   - count: The number of values.
        ///   - value: The value, or the offset of the values.
        /// - Returns: 12 bytes.
        func entry(tag: Int, type: Int, count: Int, value: Int) -> [UInt8] {
            let inline = type == shortType && count == 1 ? short(value) + [0, 0] : long(value)
            return short(tag) + short(type) + long(count) + inline
        }

        /// A SHORT in the file's byte order.
        private func short(_ value: Int) -> [UInt8] {
            var bytes = [UInt8](repeating: 0, count: 2)
            write(value, at: 0, isShort: true, into: &bytes)
            return bytes
        }

        /// A LONG in the file's byte order.
        private func long(_ value: Int) -> [UInt8] {
            var bytes = [UInt8](repeating: 0, count: 4)
            write(value, at: 0, isShort: false, into: &bytes)
            return bytes
        }

        /// Writes a SHORT or LONG in the file's byte order.
        ///
        /// - Parameters:
        ///   - value: The value; it fits the field.
        ///   - position: Where the field is.
        ///   - isShort: Whether it is 2 bytes rather than 4.
        ///   - target: The bytes to change.
        private func write(_ value: Int, at position: Int, isShort: Bool, into target: inout [UInt8]) {
            let width = isShort ? 2 : 4
            for index in 0..<width {
                let shift = 8 * (bigEndian ? width - 1 - index : index)
                target[position + index] = UInt8(truncatingIfNeeded: value >> shift)
            }
        }

        /// A 16-bit value; the caller has checked the bounds.
        private func u16(_ offset: Int) -> Int {
            Self.u16(bytes, offset, bigEndian: bigEndian)
        }

        /// A 32-bit value; the caller has checked the bounds.
        private func u32(_ offset: Int) -> Int {
            Self.u32(bytes, offset, bigEndian: bigEndian)
        }

        /// A 16-bit value in a byte order.
        ///
        /// - Parameters:
        ///   - bytes: The file.
        ///   - offset: Where the value starts; `offset + 2` is within the file.
        ///   - bigEndian: The byte order.
        static func u16(_ bytes: [UInt8], _ offset: Int, bigEndian: Bool) -> Int {
            let (first, second) = (Int(bytes[offset]), Int(bytes[offset + 1]))
            return bigEndian ? first << 8 | second : second << 8 | first
        }

        /// A 32-bit value in a byte order.
        ///
        /// - Parameters:
        ///   - bytes: The file.
        ///   - offset: Where the value starts; `offset + 4` is within the file.
        ///   - bigEndian: The byte order.
        static func u32(_ bytes: [UInt8], _ offset: Int, bigEndian: Bool) -> Int {
            let (first, second) = (u16(bytes, offset, bigEndian: bigEndian), u16(bytes, offset + 2, bigEndian: bigEndian))
            return bigEndian ? first << 16 | second : second << 16 | first
        }
    }
}
