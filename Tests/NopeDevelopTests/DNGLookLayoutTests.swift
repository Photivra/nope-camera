import Foundation
@_spi(NopeInternals) @testable import NopeCore
import Testing

@testable import NopeDevelop

/// The byte-level placement of a picture style's develop settings (issue #362): exactly one entry
/// added to IFD0, the packet at the end, the RAW image data byte for byte the same, every other
/// tag unchanged, and every file that can't take them safely refused. Fuzzed.
struct DNGLookLayoutTests {
    typealias Failure = DNGPreviewLayout.Failure
    typealias Field = PreviewTestDNG.Field

    /// Stands in for a packet: the layout doesn't read it.
    static let packet = Data("<x:xmpmeta/>!".utf8)

    static func insert(
        _ dng: Data, packet: Data = packet, maximumFileSize: Int = DNGPreviewLayout.maximumFileSize
    ) -> Result<Data, Failure> {
        Result { () throws(Failure) -> Data in
            try DNGLookLayout.insert(packet: packet, into: dng, maximumFileSize: maximumFileSize)
        }
    }

    static func number(_ bytes: [UInt8], at: Int, size: Int, bigEndian: Bool) -> Int {
        (0..<size).reduce(0) { $0 | Int(bytes[at + $1]) << (8 * (bigEndian ? size - 1 - $1 : $1)) }
    }

    /// Byte for byte: with the 12-byte entry taken out and the packet cut off the end, the file is
    /// the original, except IFD0's entry count and the offset fields, each exactly 12 more.
    @Test(arguments: [false, true])
    func onlyTheEntryTheCountAndTheOffsetsChange(bigEndian: Bool) throws {
        let original = [UInt8](PreviewTestDNG.make(bigEndian: bigEndian))
        let result = [UInt8](try Self.insert(Data(original)).get())
        let count = Self.number(original, at: 8, size: 2, bigEndian: bigEndian)
        let tags = (0..<count).map { Self.number(original, at: 10 + $0 * 12, size: 2, bigEndian: bigEndian) }
        let point = 10 + tags.filter { $0 < 0x02BC }.count * 12
        // The entry: tag 700, BYTE, the packet's length, and an even offset where it starts.
        #expect(Self.number(result, at: 8, size: 2, bigEndian: bigEndian) == count + 1)
        #expect(Self.number(result, at: point, size: 2, bigEndian: bigEndian) == 0x02BC)
        #expect(Self.number(result, at: point + 2, size: 2, bigEndian: bigEndian) == 1)
        #expect(Self.number(result, at: point + 4, size: 4, bigEndian: bigEndian) == Self.packet.count)
        let start = Self.number(result, at: point + 8, size: 4, bigEndian: bigEndian)
        #expect(start % 2 == 0)
        #expect((original.count + 12...original.count + 13).contains(start))
        #expect(Data(result[start...]) == Self.packet)
        let restored = Array(result[0..<point] + result[point + 12..<original.count + 12])
        var differing = (0..<original.count).filter { restored[$0] != original[$0] && !(8..<10).contains($0) }
        while let first = differing.first {
            let field = (max(0, first - 3)...first).first {
                $0 + 4 <= original.count
                    && Self.number(restored, at: $0, size: 4, bigEndian: bigEndian)
                        == Self.number(original, at: $0, size: 4, bigEndian: bigEndian) + 12
            }
            let changed = try #require(field, "byte \(first) changed outside an offset field")
            differing.removeAll { $0 >= changed && $0 < changed + 4 }
        }
    }

    /// The reader finds the same RAW image data and the same tags, and tag 700 more.
    @Test(arguments: [false, true])
    func theReaderFindsOnlyOneMoreTag(bigEndian: Bool) throws {
        let original = PreviewTestDNG.make(bigEndian: bigEndian)
        let result = try Self.insert(original).get()
        let before = MetadataFileReader.read(original, format: .raw)
        let after = MetadataFileReader.read(result, format: .raw)
        #expect(after.inventory.problems.isEmpty)
        #expect(after.rawImageData == Data(PreviewTestDNG.pixels()))
        #expect(before.inventory.tags.allSatisfy(after.inventory.tags.contains))
        let added = after.inventory.tags.filter { !before.inventory.tags.contains($0) }
        #expect(added.map(\.tag) == [0x02BC])
        #expect(added.first?.directory == .primary)
    }

    /// The preview goes in after the settings, as in a save, and leaves them as they are.
    @Test func aPreviewCanFollow() throws {
        let styled = try Self.insert(PreviewTestDNG.make()).get()
        let both = try DNGPreviewLayoutTests.insert(styled, jpeg: CleanJPEG.bytes).get()
        let bytes = [UInt8](both)
        let entry = DNGPreviewLayoutTests.entryPosition(of: 0x02BC, in: bytes)
        let start = Self.number(bytes, at: entry + 8, size: 4, bigEndian: false)
        #expect(Data(bytes[start..<start + Self.packet.count]) == Self.packet)
        let read = MetadataFileReader.read(both, format: .raw)
        #expect(read.inventory.problems.isEmpty)
        #expect(read.inventory.previews.count == 1)
        #expect(read.rawImageData == Data(PreviewTestDNG.pixels()))
        // With the preview there first, the settings still fit: SubIFDs is refused only for a preview.
        let previewFirst = try DNGPreviewLayoutTests.insert(PreviewTestDNG.make(), jpeg: CleanJPEG.bytes).get()
        #expect(MetadataFileReader.read(try Self.insert(previewFirst).get(), format: .raw).inventory.previews.count == 1)
    }

    @Test func filesThatCantTakeTheSettingsAreRefused() throws {
        let dng = PreviewTestDNG.make()
        #expect(Self.insert(try Self.insert(dng).get()) == .failure(.alreadyHasSettings))
        let signed = PreviewTestDNG.make(extra: [Field(tag: 0xCD41, type: 7, count: 8, bytes: Array("c2pa\0\0\0\0".utf8))])
        #expect(Self.insert(signed) == .failure(.alreadySigned))
        #expect(Self.insert(dng, packet: Data()) == .failure(.emptySettings))
        #expect(Self.insert(dng, packet: Data([1, 2, 3, 4])) == .failure(.emptySettings))
        #expect(Self.insert(Data([0x49, 0x49])) == .failure(.unreadable))
        #expect(Self.insert(Data(dng.prefix(60))) == .failure(.unreadable))
        #expect(Self.insert(dng, maximumFileSize: dng.count) == .failure(.tooLarge))
    }

    /// Truncated files, offsets past the end, random damage: the writer never crashes, and
    /// whenever it adds settings, the RAW image data and every other tag are what they were.
    @Test func damagedFilesNeverCrashTheWriter() {
        var state: UInt64 = 362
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
                #expect(result.suffix(Self.packet.count) == Self.packet)
                let before = MetadataFileReader.read(Data(bytes), format: .raw)
                guard before.inventory.problems.isEmpty else { continue }
                let after = MetadataFileReader.read(result, format: .raw)
                #expect(after.rawImageData == before.rawImageData)
                let new = after.inventory.tags.filter { !before.inventory.tags.contains($0) }
                #expect(new.allSatisfy { $0.directory == .primary && $0.tag == 0x02BC })
            }
        }
        #expect(added > 0)
    }

    /// The copy without optional details leaves the style out: its plan has no packet to check the
    /// tag against, so the tag isn't on its allowlist, and neither the look nor its name is
    /// anywhere in the copy. The copy passes its read-back and holds the same RAW image data.
    @Test(arguments: [false, true])
    func theCopyWithoutDetailsHoldsNoStyle(preview: Bool) throws {
        let gray = ColorLookupTable.Color(red: 0.5, green: 0.5, blue: 0.5)
        let table = try ColorLookupTable(size: 2, entries: Array(repeating: gray, count: 8))
        let look = DNGLookSettings(table: table, name: "Unmistakable", group: "Tests", baseCurve: nil)
        let saved = try Self.insert(DetailedTestDNG.saved(preview: preview, signed: false), packet: look.packet).get()
        #expect(saved.range(of: Data("Unmistakable".utf8)) != nil)
        let plan = DetailedTestDNG.copyPlan()
        let copy = try #require(DNGDetailFreeWriter.copy(of: saved, plan: plan))
        #expect(DetailedTestDNG.violations(of: copy, saved: saved, plan: plan).isEmpty)
        #expect(!MetadataFileReader.read(copy, format: .raw).inventory.tags.contains { $0.tag == DNGLookSettings.tag })
        #expect(copy.range(of: Data("Unmistakable".utf8)) == nil)
        #expect(copy.range(of: Data("xpacket".utf8)) == nil)
        #expect(
            ShareWithoutDetails.imageDataMatches(
                saved: PhotoFile(format: .raw, data: saved), copy: PhotoFile(format: .raw, data: copy)))
    }

    /// The app's developer: a DNG gets the packet of its look; a HEIF, or a file that can't take
    /// it, gets nothing.
    @Test func theDeveloperAddsALook() throws {
        let gray = ColorLookupTable.Color(red: 0.5, green: 0.5, blue: 0.5)
        let table = try ColorLookupTable(size: 2, entries: Array(repeating: gray, count: 8))
        let look = DNGLookSettings(table: table, name: "Test", group: "Tests", baseCurve: nil)
        let developer = RAWDeveloper(options: .neutral)
        let dng = PhotoFile(format: .raw, data: PreviewTestDNG.make())
        let file = try #require(developer.addingLook(look, to: dng))
        #expect(file.format == .raw)
        #expect(file.data == (try Self.insert(dng.data, packet: look.packet).get()))
        #expect(developer.addingLook(look, to: PhotoFile(format: .heif, data: dng.data)) == nil)
        #expect(developer.addingLook(look, to: PhotoFile(format: .raw, data: Data([1, 2, 3]))) == nil)
    }
}
