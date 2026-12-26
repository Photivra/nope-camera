import CoreGraphics
import Foundation
import ImageIO
@_spi(NopeInternals) import NopeCore
import Testing

@testable import NopeDevelop

/// Writes small DNGs byte by byte, in either byte order, for the preview writer's tests: IFD0
/// with the tags a DNG needs to pass the read-back, an EXIF directory, and the RAW strip after
/// them. Test-only: the app's DNGs are written by AVFoundation.
enum PreviewTestDNG {
    /// One field: its tag, type, count and its value's bytes in the file's byte order.
    struct Field {
        let tag: UInt16
        let type: UInt16
        let count: Int
        let bytes: [UInt8]
    }

    /// The RAW strip's bytes: 256 × 256 16-bit samples.
    static func pixels(width: Int = 256, height: Int = 256) -> [UInt8] {
        (0..<(width * height * 2)).map { UInt8(truncatingIfNeeded: $0 &* 7 &+ $0 >> 9) }
    }

    /// A 16-bit value.
    static func u16(_ value: Int, _ bigEndian: Bool) -> [UInt8] {
        let pair = [UInt8(value >> 8 & 0xFF), UInt8(value & 0xFF)]
        return bigEndian ? pair : pair.reversed()
    }

    /// A 32-bit value.
    static func u32(_ value: Int, _ bigEndian: Bool) -> [UInt8] {
        let high = u16(value >> 16 & 0xFFFF, bigEndian), low = u16(value & 0xFFFF, bigEndian)
        return bigEndian ? high + low : low + high
    }

    static func short(_ tag: UInt16, _ values: [Int], _ bigEndian: Bool) -> Field {
        Field(tag: tag, type: 3, count: values.count, bytes: values.flatMap { u16($0, bigEndian) })
    }

    static func long(_ tag: UInt16, _ values: [Int], _ bigEndian: Bool) -> Field {
        Field(tag: tag, type: 4, count: values.count, bytes: values.flatMap { u32($0, bigEndian) })
    }

    static func ascii(_ tag: UInt16, _ text: String) -> Field {
        let bytes = Array(text.utf8) + [0]
        return Field(tag: tag, type: 2, count: bytes.count, bytes: bytes)
    }

    static func signedRationals(_ tag: UInt16, _ values: [Int], _ bigEndian: Bool) -> Field {
        Field(tag: tag, type: 10, count: values.count, bytes: values.flatMap { u32($0, bigEndian) + u32(10_000, bigEndian) })
    }

    /// One directory at an offset: the entries in ascending order, the next-directory field, then
    /// each value that doesn't fit its entry, on a word boundary.
    static func directory(_ fields: [Field], at offset: Int, next: Int = 0, _ bigEndian: Bool) -> [UInt8] {
        let sorted = fields.sorted { $0.tag < $1.tag }
        var head = u16(sorted.count, bigEndian)
        var tail: [UInt8] = []
        let valuesStart = offset + 2 + sorted.count * 12 + 4
        for field in sorted {
            head += u16(Int(field.tag), bigEndian) + u16(Int(field.type), bigEndian) + u32(field.count, bigEndian)
            if field.bytes.count <= 4 {
                head += field.bytes + [UInt8](repeating: 0, count: 4 - field.bytes.count)
            } else {
                head += u32(valuesStart + tail.count, bigEndian)
                tail += field.bytes + (field.bytes.count % 2 == 1 ? [0] : [])
            }
        }
        return head + u32(next, bigEndian) + tail
    }

    /// A DNG that passes the read-back with the first-launch settings.
    ///
    /// - Parameters:
    ///   - bigEndian: The byte order.
    ///   - extra: More IFD0 fields.
    ///   - orientation: IFD0's `Orientation`.
    /// - Returns: The file.
    ///   - side: The RAW's width and height. ImageIO recognizes a DNG of 256 × 256; the fuzz test
    ///     uses a small one.
    static func make(bigEndian: Bool = false, extra: [Field] = [], orientation: Int = 1, side: Int = 256) -> Data {
        let strip = pixels(width: side, height: side)
        func primary(stripOffset: Int, exifOffset: Int) -> [Field] {
            [
                long(0x00FE, [0], bigEndian), long(0x0100, [side], bigEndian), long(0x0101, [side], bigEndian),
                short(0x0102, [16], bigEndian), short(0x0103, [1], bigEndian), short(0x0106, [32803], bigEndian),
                long(0x0111, [stripOffset], bigEndian), short(0x0112, [orientation], bigEndian),
                short(0x0115, [1], bigEndian), long(0x0116, [side], bigEndian), long(0x0117, [strip.count], bigEndian),
                short(0x828D, [2, 2], bigEndian), Field(tag: 0x828E, type: 1, count: 4, bytes: [0, 1, 1, 2]),
                long(0x8769, [exifOffset], bigEndian), Field(tag: 0xC612, type: 1, count: 4, bytes: [1, 4, 0, 0]),
                ascii(0xC614, "Generic camera"),
                signedRationals(0xC621, [10_000, 0, 0, 0, 10_000, 0, 0, 0, 10_000], bigEndian),
            ] + extra
        }
        let exif = [Field(tag: 0x9000, type: 7, count: 4, bytes: Array("0232".utf8))]
        let ifd0Size = directory(primary(stripOffset: 0, exifOffset: 0), at: 8, bigEndian).count
        let exifOffset = 8 + ifd0Size + ifd0Size % 2
        let exifSize = directory(exif, at: exifOffset, bigEndian).count
        let stripOffset = exifOffset + exifSize + exifSize % 2
        var bytes = (bigEndian ? Array("MM".utf8) : Array("II".utf8)) + u16(42, bigEndian) + u32(8, bigEndian)
        bytes += directory(primary(stripOffset: stripOffset, exifOffset: exifOffset), at: 8, bigEndian)
        bytes += [UInt8](repeating: 0, count: exifOffset - bytes.count)
        bytes += directory(exif, at: exifOffset, bigEndian)
        bytes += [UInt8](repeating: 0, count: stripOffset - bytes.count)
        return Data(bytes + strip)
    }

    /// A plain red JPEG made by the system encoder, as the writer makes one.
    static func jpeg(width: Int = 64, height: Int = 48) throws -> (Data, CGImage) {
        let image = try redImage(width: width, height: height)
        return (try #require(DNGPreviewWriter.encoded(image, qualities: TestConfiguration.previewJPEG.qualities, maximumByteCount: 300_000)), image)
    }

    /// An opaque red 8-bit sRGB image.
    static func redImage(width: Int, height: Int) throws -> CGImage {
        let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try #require(
            CGContext(
                data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
        context.setFillColor(red: 1, green: 0, blue: 0, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        return try #require(context.makeImage())
    }

    /// An image of seeded noise, which compresses poorly.
    static func noise(side: Int, seed: UInt64) throws -> CGImage {
        var state = seed
        let bytes = (0..<(side * side * 4)).map { _ -> UInt8 in
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return UInt8(truncatingIfNeeded: state >> 33)
        }
        let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        let provider = try #require(CGDataProvider(data: Data(bytes) as CFData))
        return try #require(
            CGImage(
                width: side, height: side, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: side * 4, space: space,
                bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue), provider: provider,
                decode: nil, shouldInterpolate: false, intent: .defaultIntent))
    }
}

/// The byte-level placement of the preview (issue #131): exactly one entry and one directory
/// added, the RAW image data byte for byte the same, every other tag unchanged, and every file
/// that can't take a preview safely refused. Fuzzed.
struct DNGPreviewLayoutTests {
    typealias Failure = DNGPreviewLayout.Failure

    static let jpeg: [UInt8] = [0xFF, 0xD8, 0xFF, 0xD9]

    static func insert(_ dng: Data, jpeg: [UInt8] = jpeg, maximumFileSize: Int = DNGPreviewLayout.maximumFileSize)
        -> Result<Data, Failure>
    {
        Result { () throws(Failure) -> Data in
            try DNGPreviewLayout.insert(
                jpeg: Data(jpeg), width: 1024, height: 768, into: dng, maximumFileSize: maximumFileSize)
        }
    }

    @Test(arguments: [false, true])
    func thePreviewIsAddedAndNothingElseChanges(bigEndian: Bool) throws {
        let original = PreviewTestDNG.make(bigEndian: bigEndian)
        let jpeg = CleanJPEG.bytes
        let result = try Self.insert(original, jpeg: jpeg).get()
        let before = MetadataFileReader.read(original, format: .raw)
        let after = MetadataFileReader.read(result, format: .raw)
        #expect(after.inventory.problems.isEmpty)
        #expect(after.rawImageData == before.rawImageData)
        #expect(after.rawImageData == Data(PreviewTestDNG.pixels()))
        // Every tag the file had is there with the same value; the new ones are the preview's.
        let added = after.inventory.tags.filter { !before.inventory.tags.contains($0) }
        #expect(Set(added.map { "\($0.directory.rawValue) \($0.tag)" }) == Set(["primary 330"] + [
            0x00FE, 0x0100, 0x0101, 0x0102, 0x0103, 0x0106, 0x0111, 0x0115, 0x0116, 0x0117, 0x011C,
        ].map { "subImage \($0)" }))
        #expect(before.inventory.tags.allSatisfy(after.inventory.tags.contains))
        let preview = try #require(after.inventory.previews.first)
        #expect(after.inventory.previews.count == 1)
        #expect(DNGPreviewRules.problems(in: preview, jpeg: TestConfiguration.previewJPEG).isEmpty, "\(DNGPreviewRules.problems(in: preview, jpeg: TestConfiguration.previewJPEG))")
        #expect(preview.width == 1024 && preview.height == 768 && preview.byteCount == jpeg.count)
        // The JPEG is the file's last bytes, and the preview's directory is on a word boundary.
        #expect(Array(result.suffix(jpeg.count)) == jpeg)
        #expect((result.count - jpeg.count - 2 - 11 * 12 - 4 - 8) % 2 == 0)
        // The file passes the read-back: its tags are exactly the allowlist's.
        let violations = MetadataVerifier.violations(
            in: MetadataReadBack(file: after, imageIOKeys: []), allowlist: MetadataPlan(policy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview).allowlist(for: .raw, signed: false),
            expectedRawImageData: Data(PreviewTestDNG.pixels()))
        #expect(violations.isEmpty, "\(violations)")
        // A file that already has a preview can't take a second.
        #expect(Self.insert(result) == .failure(.alreadyHasSubImages))
    }

    @Test func filesThatCantTakeAPreviewAreRefused() throws {
        let dng = PreviewTestDNG.make()
        let bytes = [UInt8](dng)
        #expect(Self.insert(Data([0x49, 0x49])) == .failure(.unreadable))
        #expect(Self.insert(Data(Array("XX*\0\u{8}\0\0\0".utf8))) == .failure(.unreadable))
        #expect(Self.insert(Data([0x49, 0x49, 43, 0, 8, 0, 0, 0])) == .failure(.unreadable))
        #expect(Self.insert(Data([0x49, 0x49, 42, 0, 200, 0, 0, 0])) == .failure(.unreadable))
        #expect(Self.insert(Data([0x49, 0x49, 42, 0, 0, 0, 0, 0])) == .failure(.unreadable))
        #expect(Self.insert(Data([0x49, 0x49, 42, 0, 8, 0, 0, 0, 5, 0])) == .failure(.unreadable))
        #expect(Self.insert(Data(bytes.prefix(60))) == .failure(.unreadable))
        #expect(Self.insert(dng, jpeg: []) == .failure(.emptyPreview))
        #expect(
            Result { () throws(Failure) -> Data in try DNGPreviewLayout.insert(jpeg: Data([1]), width: 0, height: 4, into: dng) }
                == .failure(.emptyPreview))
        #expect(
            Result { () throws(Failure) -> Data in try DNGPreviewLayout.insert(jpeg: Data([1]), width: 4, height: 0, into: dng) }
                == .failure(.emptyPreview))
        let signed = PreviewTestDNG.make(extra: [Field(tag: 0xCD41, type: 7, count: 8, bytes: Array("c2pa\0\0\0\0".utf8))])
        #expect(Self.insert(signed) == .failure(.alreadySigned))
        let unknownType = PreviewTestDNG.make(extra: [Field(tag: 0xC7FF, type: 99, count: 1, bytes: [0, 0, 0, 0])])
        #expect(Self.insert(unknownType) == .failure(.unreadable))
        // A value whose offset points past the end.
        let outside = PreviewTestDNG.make(extra: [Field(tag: 0xC7FF, type: 4, count: 1, bytes: [0, 0, 0, 0])])
        var past = [UInt8](outside)
        let entry = Self.entryPosition(of: 0xC7FF, in: past)
        past.replaceSubrange(entry + 4..<entry + 12, with: PreviewTestDNG.u32(4, false) + PreviewTestDNG.u32(0x0FFF_FFF0, false))
        #expect(Self.insert(Data(past)) == .failure(.unreadable))
        // A strip that runs past the end.
        var longStrip = bytes
        let counts = Self.entryPosition(of: 0x0117, in: longStrip)
        longStrip.replaceSubrange(counts + 8..<counts + 12, with: PreviewTestDNG.u32(bytes.count, false))
        #expect(Self.insert(Data(longStrip)) == .failure(.unreadable))
        // Strip offsets and counts that don't match.
        let mismatched = PreviewTestDNG.make(extra: [])
        var pair = [UInt8](mismatched)
        let countsAt = Self.entryPosition(of: 0x0117, in: pair)
        pair.replaceSubrange(countsAt + 4..<countsAt + 8, with: PreviewTestDNG.u32(2, false))
        #expect(Self.insert(Data(pair)) == .failure(.unreadable))
        // An offset tag of a type that holds no offsets.
        var asciiStrip = bytes
        let stripAt = Self.entryPosition(of: 0x0111, in: asciiStrip)
        asciiStrip.replaceSubrange(stripAt + 2..<stripAt + 4, with: PreviewTestDNG.u16(2, false))
        #expect(Self.insert(Data(asciiStrip)) == .failure(.unreadable))
        // Strip offsets without their lengths.
        var noLengths = bytes
        let lengthsAt = Self.entryPosition(of: 0x0117, in: noLengths)
        noLengths.replaceSubrange(lengthsAt..<lengthsAt + 2, with: PreviewTestDNG.u16(0xC7FE, false))
        #expect(Self.insert(Data(noLengths)) == .failure(.unreadable))
        // The same image data tag twice.
        var twice = bytes
        let lengthAt = Self.entryPosition(of: 0x0117, in: twice)
        twice.replaceSubrange(lengthAt + 12..<lengthAt + 14, with: PreviewTestDNG.u16(0x0117, false))
        #expect(Self.insert(Data(twice)) == .failure(.unreadable))
        var offsetsTwice = bytes
        let offsetAt = Self.entryPosition(of: 0x0111, in: offsetsTwice)
        offsetsTwice.replaceSubrange(offsetAt - 12..<offsetAt - 10, with: PreviewTestDNG.u16(0x0111, false))
        offsetsTwice.replaceSubrange(offsetAt - 10..<offsetAt - 8, with: PreviewTestDNG.u16(4, false))
        #expect(Self.insert(Data(offsetsTwice)) == .failure(.unreadable))
    }

    /// Directories or values that share bytes, or offsets of free space without their lengths,
    /// are refused.
    @Test func overlapsAndUnpairedFreeSpaceAreRefused() {
        // The EXIF pointer leads into IFD0's own entries.
        var intoIFD0 = [UInt8](PreviewTestDNG.make())
        let exif = Self.entryPosition(of: 0x8769, in: intoIFD0)
        intoIFD0.replaceSubrange(exif + 8..<exif + 12, with: PreviewTestDNG.u32(10, false))
        #expect(Self.insert(Data(intoIFD0)) == .failure(.unreadable))
        // A chained directory whose next directory starts inside it.
        var chain = [UInt8](PreviewTestDNG.make())
        let start = chain.count + chain.count % 2
        chain += [UInt8](repeating: 0, count: start - chain.count)
        chain += PreviewTestDNG.u16(1, false) + [0x03, 0x01, 0x03, 0x00] + [UInt8](repeating: 0, count: 8)
        chain += PreviewTestDNG.u32(start + 6, false)
        let count = Int(chain[8]) | Int(chain[9]) << 8
        chain.replaceSubrange(10 + count * 12..<14 + count * 12, with: PreviewTestDNG.u32(start, false))
        #expect(Self.insert(Data(chain)) == .failure(.overlappingData))
        // Two values that share their bytes.
        var shared = [UInt8](PreviewTestDNG.make(extra: [Field(tag: 0x0110, type: 1, count: 16, bytes: Array(repeating: 1, count: 16))]))
        let matrix = Self.entryPosition(of: 0xC621, in: shared), model = Self.entryPosition(of: 0x0110, in: shared)
        shared.replaceSubrange(model + 8..<model + 12, with: Array(shared[matrix + 8..<matrix + 12]))
        #expect(Self.insert(Data(shared)) == .failure(.overlappingData))
        let unpaired = PreviewTestDNG.make(extra: [PreviewTestDNG.short(0x0120, [8], false)])
        #expect(Self.insert(unpaired) == .failure(.unreadable))
    }

    @Test func loopsAndTooManyDirectoriesAreRefused() {
        var looped = [UInt8](PreviewTestDNG.make())
        let count = Int(looped[8]) | Int(looped[9]) << 8
        looped.replaceSubrange(10 + count * 12..<14 + count * 12, with: PreviewTestDNG.u32(8, false))
        #expect(Self.insert(Data(looped)) == .failure(.unreadable))
        // A chain of more directories than any DNG has.
        var chain: [UInt8] = Array("II".utf8) + PreviewTestDNG.u16(42, false) + PreviewTestDNG.u32(8, false)
        for index in 0...DNGPreviewLayout.maximumDirectories {
            chain += PreviewTestDNG.u16(0, false) + PreviewTestDNG.u32(8 + (index + 1) * 6, false)
        }
        #expect(Self.insert(Data(chain)) == .failure(.unreadable))
    }

    /// Data that starts before the new entry and ends after it shares bytes with IFD0's entries,
    /// so it can't be moved safely.
    @Test func dataAcrossTheInsertionPointIsRefused() {
        var bytes = [UInt8](PreviewTestDNG.make(extra: [Field(tag: 0x0110, type: 1, count: 16, bytes: Array(repeating: 1, count: 16))]))
        let model = Self.entryPosition(of: 0x0110, in: bytes)
        // Twelve IFD0 entries come before SubIFDs' place, so the new entry goes at 10 + 12 × 12;
        // make the value start just before it and run past it.
        #expect(model == 10 + 6 * 12)
        bytes.replaceSubrange(model + 8..<model + 12, with: PreviewTestDNG.u32(10 + 12 * 12 - 4, false))
        #expect(Self.insert(Data(bytes)) == .failure(.overlappingData))
    }

    @Test func fieldsThatWouldOverflowAreRefused() throws {
        #expect(Self.insert(PreviewTestDNG.make(), maximumFileSize: 1000) == .failure(.tooLarge))
        // A SHORT offset that would pass 65,535 once moved.
        var short: [UInt8] = Array("II".utf8) + PreviewTestDNG.u16(42, false) + PreviewTestDNG.u32(8, false)
        short += PreviewTestDNG.directory(
            [PreviewTestDNG.short(0x0120, [65_530], false), PreviewTestDNG.short(0x0121, [2], false)], at: 8, false)
        short += [UInt8](repeating: 0, count: 65_534 - short.count)
        #expect(Self.insert(Data(short)) == .failure(.tooLarge))
        // An IFD0 already holding the most entries a directory can.
        var full: [UInt8] = Array("II".utf8) + PreviewTestDNG.u16(42, false) + PreviewTestDNG.u32(8, false)
        full += PreviewTestDNG.u16(0xFFFF, false)
        for _ in 0..<0xFFFF { full += PreviewTestDNG.u16(0x0100, false) + PreviewTestDNG.u16(3, false) + PreviewTestDNG.u32(1, false) + [1, 0, 0, 0] }
        full += PreviewTestDNG.u32(0, false)
        #expect(Self.insert(Data(full)) == .failure(.tooLarge))
    }

    /// The SHORT or LONG values of an IFD0 entry of a little-endian file, inline or out of line.
    static func values(of tag: UInt16, in bytes: [UInt8]) -> [Int] {
        let at = entryPosition(of: tag, in: bytes)
        let type = Int(bytes[at + 2]) | Int(bytes[at + 3]) << 8
        let count = Int(bytes[at + 4]) | Int(bytes[at + 5]) << 8
        let size = type == 3 ? 2 : 4
        let start = size * count <= 4 ? at + 8 : (0..<4).reduce(0) { $0 | Int(bytes[at + 8 + $1]) << (8 * $1) }
        return (0..<count).map { index in
            (0..<size).reduce(0) { $0 | Int(bytes[start + index * size + $1]) << (8 * $1) }
        }
    }

    /// SHORT FreeOffsets, JPEGInterchangeFormat and TileOffsets whose data lies after the new
    /// entry: each moves by exactly 12 and still points at the same bytes; the tiles, which the
    /// reader takes as the RAW data, read back the same. A chained directory and the EXIF
    /// directory move too.
    @Test func everyKindOfOffsetMovesWithTheBytes() throws {
        func fields(free: Int, jpeg: Int, tiles: [Int]) -> [Field] {
            [
                PreviewTestDNG.short(0x0120, [free], false), PreviewTestDNG.short(0x0121, [4], false),
                PreviewTestDNG.short(0x0144, tiles, false), PreviewTestDNG.short(0x0145, [8, 8], false),
                PreviewTestDNG.short(0x0201, [jpeg], false), PreviewTestDNG.short(0x0202, [6], false),
            ]
        }
        let length = PreviewTestDNG.make(extra: fields(free: 0, jpeg: 0, tiles: [0, 0]), side: 16).count
        let base = length + length % 2
        let free = base, jpeg = base + 4, tiles = [base + 10, base + 18]
        var bytes = [UInt8](PreviewTestDNG.make(extra: fields(free: free, jpeg: jpeg, tiles: tiles), side: 16))
        bytes += [UInt8](repeating: 0, count: base - bytes.count)
        bytes += [1, 2, 3, 4] + [5, 6, 7, 8, 9, 10] + Array(11...26)
        // Chain a second directory after IFD0, at the end.
        let count = Int(bytes[8]) | Int(bytes[9]) << 8
        let chained = bytes.count + bytes.count % 2
        bytes += [UInt8](repeating: 0, count: chained - bytes.count)
        bytes += PreviewTestDNG.directory([PreviewTestDNG.short(0x0103, [6], false)], at: chained, false)
        bytes.replaceSubrange(10 + count * 12..<14 + count * 12, with: PreviewTestDNG.u32(chained, false))
        let result = [UInt8](try Self.insert(Data(bytes)).get())
        for (tag, lengthTag) in [(UInt16(0x0120), UInt16(0x0121)), (0x0201, 0x0202), (0x0144, 0x0145)] {
            let old = Self.values(of: tag, in: bytes), new = Self.values(of: tag, in: result)
            #expect(new == old.map { $0 + 12 }, "\(tag)")
            for (index, length) in Self.values(of: lengthTag, in: bytes).enumerated() {
                #expect(result[new[index]..<new[index] + length] == bytes[old[index]..<old[index] + length], "\(tag)")
            }
        }
        let before = MetadataFileReader.read(Data(bytes), format: .raw)
        let after = MetadataFileReader.read(Data(result), format: .raw)
        #expect(after.inventory.problems.isEmpty)
        #expect(before.rawImageData == Data(Array(11...26)))
        #expect(after.rawImageData == before.rawImageData)
        #expect(after.inventory.tags.contains { $0.directory == .followingImage && $0.tag == 0x0103 && $0.values == [6] })
        #expect(after.inventory.tags.contains { $0.directory == .exif && $0.tag == 0x9000 })
    }

    /// Byte for byte: with the 12-byte entry taken out and the preview cut off the end, the file
    /// is the original, except IFD0's entry count and the offset fields, each exactly 12 more.
    @Test(arguments: [false, true])
    func onlyTheEntryTheCountAndTheOffsetsChange(bigEndian: Bool) throws {
        let original = [UInt8](PreviewTestDNG.make(bigEndian: bigEndian))
        let result = [UInt8](try Self.insert(Data(original)).get())
        let u16 = { (bytes: [UInt8], at: Int) in
            bigEndian ? Int(bytes[at]) << 8 | Int(bytes[at + 1]) : Int(bytes[at]) | Int(bytes[at + 1]) << 8
        }
        let u32 = { (bytes: [UInt8], at: Int) in
            bigEndian ? u16(bytes, at) << 16 | u16(bytes, at + 2) : u16(bytes, at) | u16(bytes, at + 2) << 16
        }
        let count = u16(original, 8)
        let lower = (0..<count).filter { u16(original, 10 + $0 * 12) < 0x014A }.count
        let point = 10 + lower * 12
        #expect(u16(result, point) == 0x014A)
        #expect(u16(result, 8) == count + 1)
        let restored = Array(result[0..<point] + result[point + 12..<original.count + 12])
        var differing = (0..<original.count).filter { restored[$0] != original[$0] && !(8..<10).contains($0) }
        // Each run of differing bytes lies in one 4-byte field that holds its old value plus 12.
        while let first = differing.first {
            let field = (max(0, first - 3)...first).first { start in
                start + 4 <= original.count && u32(restored, start) == u32(original, start) + 12
            }
            let start = try #require(field, "byte \(first) changed outside an offset field")
            differing.removeAll { $0 >= start && $0 < start + 4 }
        }
        // Everything after the original length is the preview's directory, its values and the JPEG.
        #expect(Array(result.suffix(Self.jpeg.count)) == Self.jpeg)
    }

    /// Truncated files, offsets past the end, random damage: the writer never crashes, and
    /// whenever it adds a preview, the RAW image data the reader finds is what it was.
    @Test func damagedFilesNeverCrashTheWriter() {
        var state: UInt64 = 131
        func random(_ range: Range<Int>) -> Int {
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return range.lowerBound + Int(state >> 33) % range.count
        }
        let seeds = [PreviewTestDNG.make(side: 4), PreviewTestDNG.make(bigEndian: true, side: 4)].map { [UInt8]($0) }
        var added = 0
        for seed in seeds {
            for _ in 0..<4000 {
                var bytes = seed
                for _ in 0..<random(1..<6) {
                    let position = random(0..<bytes.count)
                    switch random(0..<4) {
                    case 0: bytes[position] = UInt8(random(0..<256))
                    case 1: bytes[position] ^= UInt8(1 << random(0..<8))
                    case 2: bytes.removeSubrange(position...)
                    default: bytes.insert(UInt8(random(0..<256)), at: position)
                    }
                    if bytes.isEmpty { bytes = [0] }
                }
                guard case .success(let result) = Self.insert(Data(bytes)) else { continue }
                added += 1
                let before = MetadataFileReader.read(Data(bytes), format: .raw)
                let after = MetadataFileReader.read(result, format: .raw)
                if before.inventory.problems.isEmpty, let data = before.rawImageData {
                    #expect(after.rawImageData == data)
                }
                // Nothing but the preview is added: every tag after is one before, or the preview's.
                if before.inventory.problems.isEmpty {
                    let added = after.inventory.tags.filter { !before.inventory.tags.contains($0) }
                    #expect(added.allSatisfy { $0.directory == .subImage || ($0.directory == .primary && $0.tag == 0x014A) })
                }
            }
        }
        #expect(added > 0)
    }

    /// Where an IFD0 entry starts, in a little-endian file.
    static func entryPosition(of tag: UInt16, in bytes: [UInt8]) -> Int {
        let count = Int(bytes[8]) | Int(bytes[9]) << 8
        let index = (0..<count).first { Int(bytes[10 + $0 * 12]) | Int(bytes[11 + $0 * 12]) << 8 == Int(tag) } ?? 0
        return 10 + index * 12
    }

    typealias Field = PreviewTestDNG.Field
}

/// A clean JPEG stream with the segments the system encoder writes, for the layout tests, which
/// don't run ImageIO.
enum CleanJPEG {
    static let bytes: [UInt8] = {
        var exif = Array("Exif".utf8) + [0, 0] + Array("MM".utf8) + [0, 42, 0, 0, 0, 8]
        exif += [0, 1] + [0x87, 0x69, 0, 4, 0, 0, 0, 1, 0, 0, 0, 26] + [0, 0, 0, 0]
        exif += [0, 1] + [0xA0, 0x01, 0, 3, 0, 0, 0, 1, 0, 1, 0, 0] + [0, 0, 0, 0]
        var bytes: [UInt8] = [0xFF, 0xD8]
        for (marker, payload) in [(UInt8(0xE0), Array("JFIF".utf8) + [0, 1, 1, 0, 0, 72, 0, 72, 0, 0]), (0xE1, exif)] {
            bytes += [0xFF, marker, UInt8((payload.count + 2) >> 8), UInt8((payload.count + 2) & 0xFF)] + payload
        }
        bytes += [0xFF, 0xDB, 0, 3, 1] + [0xFF, 0xC0, 0, 3, 8] + [0xFF, 0xC4, 0, 3, 0]
        return bytes + [0xFF, 0xDA, 0, 3, 1] + [0x12, 0x34] + [0xFF, 0xD9]
    }()
}

/// The writer with ImageIO: the preview's picture, its encoding within the budget, and the whole
/// step on a DNG that ImageIO opens.
extension ImageIOTests {
    struct DNGPreviewWriterTests {
        /// A writer whose decoder returns this picture.
        static func writer(_ picture: CGImage?) -> DNGPreviewWriter {
            DNGPreviewWriter(picture: { _, _ in picture })
        }

        /// 1.1.0's longest side, 1024 pixels, with another byte budget.
        static func jpeg(_ budget: Int) -> DNGPreviewOptions.JPEG {
            DNGPreviewOptions.jpeg(longestSide: 1024, maximumByteCount: budget, qualities: [0.8, 0.6, 0.4]).jpeg!
        }

        @Test func aDNGGetsAPreviewThatDecodesAndThatImageIOUsesAsItsThumbnail() throws {
            let image = try PreviewTestDNG.redImage(width: 1024, height: 768)
            let dng = PhotoFile(format: .raw, data: PreviewTestDNG.make())
            let file = try #require(Self.writer(image).addingPreview(to: dng, jpeg: TestConfiguration.previewJPEG))
            #expect(file.format == .raw)
            let readBack = try ImageIOReadBack().readBack(file)
            let preview = try #require(readBack.file.inventory.previews.first)
            #expect(DNGPreviewRules.problems(in: preview, jpeg: TestConfiguration.previewJPEG).isEmpty, "\(DNGPreviewRules.problems(in: preview, jpeg: TestConfiguration.previewJPEG))")
            #expect(preview.longestSide == 1024)
            #expect(preview.byteCount <= 300_000)
            #expect(readBack.file.rawImageData == Data(PreviewTestDNG.pixels()))
            let violations = MetadataVerifier.violations(
                in: readBack, allowlist: MetadataPlan(policy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview).allowlist(for: .raw, signed: false),
                expectedRawImageData: Data(PreviewTestDNG.pixels()))
            #expect(violations.isEmpty, "\(violations)")
            // The preview's JPEG decodes as the picture: red, at its size.
            let jpegData = file.data.suffix(preview.byteCount)
            let source = try #require(CGImageSourceCreateWithData(Data(jpegData) as CFData, nil))
            #expect(CGImageSourceGetType(source) as String? == "public.jpeg")
            let decoded = try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
            #expect(decoded.width == 1024 && decoded.height == 768)
        }

        /// A blue picture with a red square in its top-left corner, as stored.
        static func markedImage(width: Int, height: Int) throws -> CGImage {
            let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
            let context = try #require(
                CGContext(
                    data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                    bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
            context.setFillColor(red: 0, green: 0, blue: 1, alpha: 1)
            context.fill(CGRect(x: 0, y: 0, width: width, height: height))
            context.setFillColor(red: 1, green: 0, blue: 0, alpha: 1)
            // Core Graphics counts from the bottom: the top-left corner is at the largest y.
            context.fill(CGRect(x: 0, y: height - 48, width: 48, height: 48))
            return try #require(context.makeImage())
        }

        /// Which corner of an image is red: "top-left", "top-right", "bottom-left" or "bottom-right".
        static func redCorner(of image: CGImage) throws -> String? {
            let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
            let context = try #require(
                CGContext(
                    data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4,
                    space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
            context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
            let pixels = try #require(context.data).assumingMemoryBound(to: UInt8.self)
            // The bitmap's first row is the picture's top.
            func isRed(_ x: Int, _ y: Int) -> Bool {
                let at = (y * image.width + x) * 4
                return pixels[at] > 200 && pixels[at + 2] < 60
            }
            let inset = 6
            let corners = [
                ("top-left", inset, inset), ("top-right", image.width - 1 - inset, inset),
                ("bottom-left", inset, image.height - 1 - inset), ("bottom-right", image.width - 1 - inset, image.height - 1 - inset),
            ]
            let red = corners.filter { isRed($0.1, $0.2) }.map(\.0)
            return red.count == 1 ? red[0] : nil
        }

        /// The preview is stored in the RAW's own orientation, and ImageIO turns it with IFD0's
        /// `Orientation`, so it shows upright for every orientation a photo is taken in: the
        /// stored top-left corner lands where EXIF 3.0's `Orientation` puts the 0th row and column.
        @Test(arguments: [
            (1, "top-left"), (2, "top-right"), (3, "bottom-right"), (4, "bottom-left"), (5, "top-left"), (6, "top-right"),
            (7, "bottom-right"), (8, "bottom-left"),
        ])
        func thePreviewShowsUprightForEveryOrientation(orientation: Int, corner: String) throws {
            let image = try Self.markedImage(width: 256, height: 192)
            #expect(try Self.redCorner(of: image) == "top-left")
            let dng = PhotoFile(format: .raw, data: PreviewTestDNG.make(orientation: orientation))
            let file = try #require(Self.writer(image).addingPreview(to: dng, jpeg: TestConfiguration.previewJPEG))
            let source = try #require(CGImageSourceCreateWithData(file.data as CFData, nil))
            let options: [CFString: Any] = [kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: 256]
            let thumbnail = try #require(CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary))
            // Orientations 5 to 8 turn the picture a quarter turn (EXIF 3.0, Orientation).
            #expect((thumbnail.width < thumbnail.height) == (orientation >= 5), "\(thumbnail.width) × \(thumbnail.height)")
            #expect(try Self.redCorner(of: thumbnail) == corner, "orientation \(orientation)")
        }

        @Test func noPreviewWhenItCantBeMadeOrPlaced() throws {
            let dng = PhotoFile(format: .raw, data: PreviewTestDNG.make())
            #expect(Self.writer(nil).addingPreview(to: dng, jpeg: TestConfiguration.previewJPEG) == nil)
            let image = try PreviewTestDNG.redImage(width: 64, height: 48)
            #expect(Self.writer(image).addingPreview(to: PhotoFile(format: .heif, data: dng.data), jpeg: TestConfiguration.previewJPEG) == nil)
            #expect(Self.writer(image).addingPreview(to: PhotoFile(format: .raw, data: Data([1, 2, 3])), jpeg: TestConfiguration.previewJPEG) == nil)
            let large = try PreviewTestDNG.redImage(width: 1024 + 1, height: 10)
            #expect(Self.writer(large).addingPreview(to: dng, jpeg: TestConfiguration.previewJPEG) == nil)
            let noisy = try PreviewTestDNG.noise(side: 1024, seed: 7)
            #expect(Self.writer(noisy).addingPreview(to: dng, jpeg: TestConfiguration.previewJPEG) == nil)
            // The app's developer: a DNG ImageIO can't decode gets no preview.
            #expect(RAWDeveloper(options: .neutral).addingPreview(to: PhotoFile(format: .raw, data: Data([1, 2, 3])), jpeg: TestConfiguration.previewJPEG) == nil)
        }

        /// The first quality that fits the budget is used.
        /// Smaller steps before giving up: each quality at 1024 px, then each at 768 px.
        @Test func aSmallerPreviewIsTriedBeforeNone() throws {
            #expect(DNGPreviewWriter.longestSides(for: TestConfiguration.previewJPEG) == [1024, 768])
            let dng = PhotoFile(format: .raw, data: PreviewTestDNG.make())
            let noisy: @Sendable (Data, Int) -> CGImage? = { _, side in try? PreviewTestDNG.noise(side: side, seed: 11) }
            let small = try #require(DNGPreviewWriter.encoded(try PreviewTestDNG.noise(side: 768, seed: 11), qualities: TestConfiguration.previewJPEG.qualities, maximumByteCount: .max))
            let large = try #require(DNGPreviewWriter.encoded(try PreviewTestDNG.noise(side: 1024, seed: 11), qualities: TestConfiguration.previewJPEG.qualities, maximumByteCount: .max))
            #expect(small.count < large.count)
            // A budget the 1024-px picture misses at every quality, but the 768-px one meets.
            let lowest = { (side: Int) throws -> Int in
                let image = try PreviewTestDNG.noise(side: side, seed: 11)
                var budget = Int.max
                while let fit = DNGPreviewWriter.encoded(image, qualities: TestConfiguration.previewJPEG.qualities, maximumByteCount: budget) { budget = fit.count - 1 }
                return budget + 1
            }
            let budget = try lowest(768)
            #expect(try lowest(1024) > budget)
            let file = try #require(DNGPreviewWriter(picture: noisy).addingPreview(to: dng, jpeg: Self.jpeg(budget)))
            let preview = try #require(MetadataFileReader.read(file.data, format: .raw).inventory.previews.first)
            #expect(preview.longestSide == 768)
            #expect(DNGPreviewWriter(picture: noisy).addingPreview(to: dng, jpeg: Self.jpeg(budget - 1)) == nil)
            // A picture larger than the size asked for is refused at the second size too.
            let always1024: @Sendable (Data, Int) -> CGImage? = { _, _ in try? PreviewTestDNG.noise(side: 1024, seed: 11) }
            #expect(DNGPreviewWriter(picture: always1024).addingPreview(to: dng, jpeg: Self.jpeg(budget)) == nil)
        }

        /// Another app's size (decision 211, item A15): the writer makes the preview at that
        /// longest side, then three quarters of it, and the read-back checks it against the same
        /// size, so 1.1.0's 1024-pixel preview is too large for it.
        @Test func thePreviewFollowsTheAppsSize() throws {
            let second = try #require(DNGPreviewOptions.jpeg(longestSide: 512, maximumByteCount: 100_000, qualities: [0.8, 0.6, 0.4]).jpeg)
            #expect(DNGPreviewWriter.longestSides(for: second) == [512, 384])
            let dng = PhotoFile(format: .raw, data: PreviewTestDNG.make())
            let sized = DNGPreviewWriter(picture: { _, side in try? PreviewTestDNG.redImage(width: side, height: side * 3 / 4) })
            let file = try #require(sized.addingPreview(to: dng, jpeg: second))
            let preview = try #require(MetadataFileReader.read(file.data, format: .raw).inventory.previews.first)
            #expect(preview.longestSide == 512)
            #expect(DNGPreviewRules.problems(in: preview, jpeg: second).isEmpty)
            let at110 = try #require(sized.addingPreview(to: dng, jpeg: TestConfiguration.previewJPEG))
            let larger = try #require(MetadataFileReader.read(at110.data, format: .raw).inventory.previews.first)
            #expect(larger.longestSide == 1024)
            #expect(DNGPreviewRules.problems(in: larger, jpeg: TestConfiguration.previewJPEG).isEmpty)
            #expect(DNGPreviewRules.problems(in: larger, jpeg: second) == ["its size is missing or too large"])
            // A picture larger than the side asked for is refused.
            #expect(Self.writer(try PreviewTestDNG.redImage(width: 513, height: 10)).addingPreview(to: dng, jpeg: second) == nil)
        }

        /// The qualities are the app's, tried in order: 1.0 is used where it fits, and the next one
        /// only when it doesn't.
        @Test func theAppsQualitiesAreTriedInOrder() throws {
            let image = try PreviewTestDNG.noise(side: 128, seed: 3)
            let maximum = try #require(DNGPreviewWriter.encoded(image, qualities: [1.0], maximumByteCount: .max))
            let high = try #require(DNGPreviewWriter.encoded(image, qualities: [0.8], maximumByteCount: .max))
            #expect(high.count < maximum.count)
            #expect(DNGPreviewWriter.encoded(image, qualities: [1.0, 0.8], maximumByteCount: .max) == maximum)
            #expect(DNGPreviewWriter.encoded(image, qualities: [1.0, 0.8], maximumByteCount: maximum.count - 1) == high)
            #expect(DNGPreviewWriter.encoded(image, qualities: [], maximumByteCount: .max) == nil)
            // Through the writer: a budget that holds the 1.0 JPEG keeps it.
            let dng = PhotoFile(format: .raw, data: PreviewTestDNG.make())
            let options = try #require(
                DNGPreviewOptions.jpeg(longestSide: 1024, maximumByteCount: 4_194_304, qualities: [1.0, 0.8]).jpeg)
            let file = try #require(Self.writer(image).addingPreview(to: dng, jpeg: options))
            let preview = try #require(MetadataFileReader.read(file.data, format: .raw).inventory.previews.first)
            #expect(preview.byteCount == maximum.count)
        }

        @Test func theFirstQualityThatFitsIsUsed() throws {
            let image = try PreviewTestDNG.noise(side: 128, seed: 3)
            #expect(TestConfiguration.previewJPEG.qualities == [0.8, 0.6, 0.4])
            let best = try #require(DNGPreviewWriter.encoded(image, qualities: TestConfiguration.previewJPEG.qualities, maximumByteCount: .max))
            let lower = try #require(DNGPreviewWriter.encoded(image, qualities: TestConfiguration.previewJPEG.qualities, maximumByteCount: best.count - 1))
            #expect(lower.count < best.count)
            #expect(DNGPreviewWriter.encoded(image, qualities: TestConfiguration.previewJPEG.qualities, maximumByteCount: 10) == nil)
        }

        /// The app's decoder keeps the stored orientation and the size limit.
        @Test func thePictureIsDecodedUnturnedAndSmall() throws {
            let settings = try #require(EncodingSettings(format: .jpeg))
            let data = try PhotoEncoder.encode(
                try testImage(width: 320, height: 240), settings: settings,
                properties: MetadataPlan(policy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview).properties(for: .jpeg, from: [:], orientation: 6))
            let picture = try #require(DNGPreviewWriter.decodedPicture(of: data, maximumPixelSize: 160))
            #expect(picture.width == 160 && picture.height == 120)
            #expect(picture.bitsPerComponent == 8)
            #expect(DNGPreviewWriter.decodedPicture(of: Data([1, 2, 3]), maximumPixelSize: 160) == nil)
            // The default writer decodes with it.
            #expect(DNGPreviewWriter().picture(data, 160)?.width == 160)
        }
    }
}
