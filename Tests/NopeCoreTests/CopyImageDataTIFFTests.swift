import Foundation
import Testing

@_spi(NopeInternals) @testable import NopeCore

/// The DNG part of the copy's byte check (issue #132): what each byte of a TIFF is.
struct CopyImageDataTIFFTests {
    /// A clean DNG for the first-launch settings, with its preview.
    static func clean(bigEndian: Bool = false) -> [UInt8] {
        let allowlist = MetadataPlan(policy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview).allowlist(for: .raw, signed: false)
        return TIFFBuilder.build(CleanFiles.tiff(for: allowlist), bigEndian: bigEndian)
    }

    /// A little-endian file by hand: IFD0 with a 5-byte ASCII value right after it and the strip
    /// at an offset, so the gaps are known.
    static func handmade(stripOffset: Int, extra: [UInt8] = []) -> [UInt8] {
        func le(_ value: Int, _ width: Int) -> [UInt8] { (0..<width).map { UInt8(value >> (8 * $0) & 0xFF) } }
        var bytes: [UInt8] = [0x49, 0x49, 42, 0] + le(8, 4)
        bytes += le(3, 2)
        bytes += le(0x0111, 2) + le(4, 2) + le(1, 4) + le(stripOffset, 4)
        bytes += le(0x0117, 2) + le(4, 2) + le(1, 4) + le(4, 4)
        bytes += le(0x9999, 2) + le(2, 2) + le(5, 4) + le(50, 4)
        bytes += le(0, 4)
        bytes += Array("abcd".utf8) + [0]
        bytes += [UInt8](repeating: 0, count: stripOffset - bytes.count)
        return bytes + [1, 2, 3, 4] + extra
    }

    @Test(arguments: [false, true])
    func aCleanDNGIsAllAccountedFor(bigEndian: Bool) throws {
        let bytes = Self.clean(bigEndian: bigEndian)
        let account = try #require(CopyImageData.account(Data(bytes), format: .raw))
        #expect(account.unaccountedByteCount == 0)
        #expect(account.imageData == [Data(CleanFiles.rawImageData), Data(CleanFiles.previewJPEG())])
    }

    @Test func gapsAreCountedButOnePaddingByteBeforeAWordIsNot() throws {
        // IFD0 ends at 50 and its value at 55: the strip at 56 follows one padding byte.
        #expect(TIFFCopyAccount.account(Self.handmade(stripOffset: 56))?.unaccountedByteCount == 0)
        #expect(TIFFCopyAccount.account(Self.handmade(stripOffset: 57))?.unaccountedByteCount == 2)
        #expect(TIFFCopyAccount.account(Self.handmade(stripOffset: 58))?.unaccountedByteCount == 3)
        #expect(TIFFCopyAccount.account(Self.handmade(stripOffset: 56, extra: [0]))?.unaccountedByteCount == 1)
        #expect(TIFFCopyAccount.account(Self.clean() + [7, 7, 7])?.unaccountedByteCount == 3)
        #expect(TIFFCopyAccount.account(Self.handmade(stripOffset: 56))?.imageData == [Data([1, 2, 3, 4])])
    }

    @Test func tilesAreTheRAWWhenADirectoryHasBoth() throws {
        let file = TIFFBuilder.build(
            TIFFBuilder.Directory([
                (0x0111, .blobs([[1]])), (0x0117, .long([1])), (0x0144, .blobs([[2, 3], [4]])), (0x0145, .long([2, 1])),
            ]))
        #expect(TIFFCopyAccount.account(file)?.imageData == [Data([2, 3, 4])])
        // The strip beside the tiles is compared with nothing, so it is left over.
        #expect(TIFFCopyAccount.account(file)?.unaccountedByteCount == 1)
    }

    @Test func imageDataThatIsComparedWithNothingIsLeftOver() throws {
        let raw: [(UInt16, TIFFBuilder.Value)] = [(0x0111, .blobs([[1, 2]])), (0x0117, .long([2]))]
        func leftOver(_ entries: [(UInt16, TIFFBuilder.Value)], next: TIFFBuilder.Directory? = nil) -> Int? {
            TIFFCopyAccount.account(TIFFBuilder.build(TIFFBuilder.Directory(raw + entries, next: next)))?.unaccountedByteCount
        }
        #expect(leftOver([]) == 0)
        // A picture beside the RAW in IFD0.
        #expect(leftOver([(0x0201, .blobs([[7, 7, 7, 7]])), (0x0202, .long([4]))]) == 4)
        // Image data in a directory chained after IFD0.
        #expect(leftOver([], next: TIFFBuilder.Directory([(0x0111, .blobs([[9, 9]])), (0x0117, .long([2]))])) == 2)
        // A preview's strips are compared; tiles in its directory are not.
        let preview = TIFFBuilder.Directory([(0x0111, .blobs([[5, 5]])), (0x0117, .long([2]))])
        #expect(leftOver([(0x014A, .directories([preview]))]) == 0)
        let tiled = TIFFBuilder.Directory([(0x0144, .blobs([[5, 5, 5]])), (0x0145, .long([3]))])
        #expect(leftOver([(0x014A, .directories([tiled]))]) == 3)
    }

    @Test func filesThatCantBeWalkedHaveNoAccount() {
        let good = Self.handmade(stripOffset: 56)
        func none(_ bytes: [UInt8], sourceLocation: SourceLocation = #_sourceLocation) {
            #expect(TIFFCopyAccount.account(bytes) == nil, sourceLocation: sourceLocation)
        }
        none(Array(good.prefix(7)))
        none([0x41, 0x41] + good.dropFirst(2))
        none(Array(good.prefix(2)) + [43, 0] + good.dropFirst(4))
        none(Array(good.prefix(4)) + [0, 0, 0, 0] + good.dropFirst(8))
        none(Array(good.prefix(4)) + [0xFF, 0xFF, 0, 0] + good.dropFirst(8))
        var manyEntries = good
        manyEntries[8] = 0xFF
        none(manyEntries)
        var looped = good
        looped[46] = 8
        none(looped)
        var unknownType = good
        unknownType[10 + 24 + 2] = 99
        none(unknownType)
        var farValue = good
        farValue[10 + 24 + 8] = 0xF0
        none(farValue)
        var farStrip = good
        farStrip[10 + 8] = 0xF0
        none(farStrip)
        var overlapping = good
        // The strip at the ASCII value's offset.
        overlapping[10 + 8] = 50
        none(overlapping)
        var chain: TIFFBuilder.Directory?
        for _ in 0..<70 { chain = TIFFBuilder.Directory([(0x9999, .short([1]))], next: chain) }
        none(TIFFBuilder.build(TIFFBuilder.Directory([(0x0111, .blobs([[1]])), (0x0117, .long([1]))], next: chain)))
        none(TIFFBuilder.build(TIFFBuilder.Directory([(0x0111, .blobs([[1]]))])))
        none(TIFFBuilder.build(TIFFBuilder.Directory([(0x0111, .blobs([[1]])), (0x0117, .long([1, 1]))])))
        none(TIFFBuilder.build(TIFFBuilder.Directory([(0x0111, .ascii("x")), (0x0117, .long([1]))])))
        none(TIFFBuilder.build(TIFFBuilder.Directory([(0x0111, .blobs([[1]])), (0x0117, .long([1])), (0x014A, .ascii("x"))])))
        none(TIFFBuilder.build(TIFFBuilder.Directory([(0x0111, .blobs([[1]])), (0x0117, .long([1])), (0x0117, .long([1]))])))
        none(TIFFBuilder.build(TIFFBuilder.Directory([(0x9999, .short([1]))])))
    }

    @Test func damagedFilesNeverCrashTheAccount() {
        var generator = SeededGenerator(seed: 0xACC0_0217)
        let base = Self.clean()
        var accounted = 0
        for round in 0..<3000 {
            var bytes = base
            if round % 3 == 2 {
                bytes = Array(bytes.prefix(Int(generator.next() % UInt64(bytes.count))))
            } else {
                for _ in 0..<(1 + Int(generator.next() % 4)) {
                    let range = round % 3 == 0 ? bytes.count : min(bytes.count, 400)
                    bytes[Int(generator.next() % UInt64(range))] = UInt8(truncatingIfNeeded: generator.next())
                }
            }
            guard let account = TIFFCopyAccount.account(bytes) else { continue }
            accounted += 1
            // The RAW data it finds is the reader's.
            #expect(account.imageData.first == MetadataFileReader.rawImageData(ofDNG: Data(bytes)))
        }
        #expect(accounted > 0)
    }
}
