import Foundation
@_spi(NopeInternals) @testable import NopeCore
import Testing

@testable import NopeDevelop

/// The byte-level placement of the camera's lens correction instructions: exactly one entry added to
/// IFD0, the list directly after IFD0, the RAW image data byte for byte the same, every other tag unchanged,
/// and every file that can't take them safely refused. Fuzzed.
struct DNGLensCorrectionLayoutTests {
    typealias Failure = DNGPreviewLayout.Failure
    typealias Field = PreviewTestDNG.Field

    /// One `FixVignetteRadial`, 76 bytes (DNG 1.7, chapter 7).
    static let instructions = Data([0, 0, 0, 1, 0, 0, 0, 3, 1, 3, 0, 0, 0, 0, 0, 1, 0, 0, 0, 56] + (100..<156))

    static func insert(
        _ dng: Data, instructions: Data = instructions, maximumFileSize: Int = DNGPreviewLayout.maximumFileSize
    ) -> Result<Data, Failure> {
        Result { () throws(Failure) -> Data in
            try DNGLensCorrectionLayout.insert(instructions: instructions, into: dng, maximumFileSize: maximumFileSize)
        }
    }

    /// Byte for byte: with the 12-byte entry and the list taken out, the file is the original,
    /// except IFD0's entry count and the offset fields, each more by exactly what was put in, an
    /// even number of bytes for every length of the list.
    @Test(arguments: [false, true], [5, 76, 77, 149_076])
    func onlyTheEntryTheListTheCountAndTheOffsetsChange(bigEndian: Bool, length: Int) throws {
        let original = [UInt8](PreviewTestDNG.make(bigEndian: bigEndian))
        let list = Data((0..<length).map { UInt8(truncatingIfNeeded: $0 &* 31 &+ 5) })
        let result = [UInt8](try Self.insert(Data(original), instructions: list).get())
        func number(_ bytes: [UInt8], at: Int, size: Int) -> Int {
            DNGLookLayoutTests.number(bytes, at: at, size: size, bigEndian: bigEndian)
        }
        let count = number(original, at: 8, size: 2)
        let point = 10 + (0..<count).filter { number(original, at: 10 + $0 * 12, size: 2) < 0xC74E }.count * 12
        let end = 10 + count * 12 + 4
        let growth = 12 + length + length % 2
        // The entry: OpcodeList3, UNDEFINED, the list's length, and where it starts: after IFD0.
        #expect(result.count == original.count + growth)
        #expect(number(result, at: 8, size: 2) == count + 1)
        #expect(number(result, at: point, size: 2) == 0xC74E)
        #expect(number(result, at: point + 2, size: 2) == 7)
        #expect(number(result, at: point + 4, size: 4) == length)
        #expect(number(result, at: point + 8, size: 4) == end + 12)
        #expect(Data(result[end + 12..<end + 12 + length]) == list)
        let restored = Array(result[0..<point] + result[point + 12..<end + 12] + result[(end + growth)...])
        try #require(restored.count == original.count)
        var differing = (0..<original.count).filter { restored[$0] != original[$0] && !(8..<10).contains($0) }
        while let first = differing.first {
            let field = (max(0, first - 3)...first).first {
                $0 + 4 <= original.count && number(restored, at: $0, size: 4) == number(original, at: $0, size: 4) + growth
            }
            let changed = try #require(field, "byte \(first) changed outside an offset field")
            differing.removeAll { $0 >= changed && $0 < changed + 4 }
        }
        // The largest file allowed is met exactly.
        #expect((try? Self.insert(Data(original), instructions: list, maximumFileSize: result.count).get()) != nil)
        #expect(Self.insert(Data(original), instructions: list, maximumFileSize: result.count - 1) == .failure(.tooLarge))
    }

    /// The reader finds the same RAW image data, the same tags and one more, and the same bytes.
    @Test(arguments: [false, true])
    func theReaderFindsOnlyOneMoreTag(bigEndian: Bool) throws {
        let original = PreviewTestDNG.make(bigEndian: bigEndian)
        let result = try Self.insert(original).get()
        #expect(result.count == original.count + 12 + 76)
        // The list follows IFD0, whose 18 entries and next-directory field now end at 230.
        #expect(result.range(of: Self.instructions)?.lowerBound == 10 + 18 * 12 + 4)
        let before = MetadataFileReader.read(original, format: .raw)
        let after = MetadataFileReader.read(result, format: .raw)
        #expect(after.inventory.problems.isEmpty)
        #expect(after.rawImageData == Data(PreviewTestDNG.pixels()))
        #expect(before.lensCorrections == nil && after.lensCorrections == Self.instructions)
        #expect(before.inventory.tags.allSatisfy(after.inventory.tags.contains))
        let added = after.inventory.tags.filter { !before.inventory.tags.contains($0) }
        #expect(added.map(\.tag) == [0xC74E])
        #expect(added.first?.directory == .primary)
    }

    /// ImageIO still decodes the RAW: with the list after the image data it gives no picture.
    @Test(arguments: [false, true])
    func theFileStillOpens(bigEndian: Bool) throws {
        let dng = PhotoFile(format: .raw, data: try Self.insert(PreviewTestDNG.make(bigEndian: bigEndian)).get())
        let file = try #require(RAWDeveloper(options: .neutral).addingPreview(to: dng, jpeg: TestConfiguration.previewJPEG))
        #expect(MetadataFileReader.read(file.data, format: .raw).lensCorrections == Self.instructions)
    }

    /// A list of an odd length is padded, so what follows stays on a word boundary.
    @Test func anOddLengthIsPadded() throws {
        let original = PreviewTestDNG.make()
        let list = Self.instructions + [1]
        let result = try Self.insert(original, instructions: list).get()
        #expect(result.count == original.count + 12 + 78)
        let read = MetadataFileReader.read(result, format: .raw)
        #expect(read.lensCorrections == list)
        #expect(read.rawImageData == Data(PreviewTestDNG.pixels()))
    }

    /// A SHORT offset that would pass 65,535 once moved, and an IFD0 with the most entries it can
    /// hold.
    @Test func fieldsThatWouldOverflowAreRefused() {
        let header = Array("II".utf8) + PreviewTestDNG.u16(42, false) + PreviewTestDNG.u32(8, false)
        var short = header
        short += PreviewTestDNG.directory(
            [PreviewTestDNG.short(0x0120, [65_500], false), PreviewTestDNG.short(0x0121, [2], false)], at: 8, false)
        short += [UInt8](repeating: 0, count: 65_502 - short.count)
        // The entry alone would fit; the entry and the list don't.
        #expect(Self.insert(Data(short)) == .failure(.tooLarge))
        let entry = PreviewTestDNG.u16(0x0100, false) + PreviewTestDNG.u16(3, false) + PreviewTestDNG.u32(1, false) + [1, 0, 0, 0]
        let full = header + PreviewTestDNG.u16(0xFFFF, false)
            + [[UInt8]](repeating: entry, count: 0xFFFF).flatMap { $0 } + PreviewTestDNG.u32(0, false)
        #expect(Self.insert(Data(full)) == .failure(.tooLarge))
    }

    /// A style and then a preview go in after the instructions, as in a save, and all three stay.
    @Test func aStyleAndAPreviewCanFollow() throws {
        let corrected = try Self.insert(PreviewTestDNG.make()).get()
        let styled = try DNGLookLayoutTests.insert(corrected).get()
        let read = MetadataFileReader.read(
            try DNGPreviewLayoutTests.insert(styled, jpeg: CleanJPEG.bytes).get(), format: .raw)
        #expect(read.inventory.problems.isEmpty)
        #expect(read.lensCorrections == Self.instructions)
        #expect(read.developSettings == [DNGLookLayoutTests.packet])
        #expect(read.inventory.previews.count == 1)
        #expect(read.rawImageData == Data(PreviewTestDNG.pixels()))
    }

    @Test func filesThatCantTakeTheInstructionsAreRefused() throws {
        let dng = PreviewTestDNG.make()
        #expect(Self.insert(try Self.insert(dng).get()) == .failure(.alreadyHasLensCorrections))
        let signed = PreviewTestDNG.make(extra: [Field(tag: 0xCD41, type: 7, count: 8, bytes: Array("c2pa\0\0\0\0".utf8))])
        #expect(Self.insert(signed) == .failure(.alreadySigned))
        #expect(Self.insert(dng, instructions: Data([0, 0, 0, 0])) == .failure(.emptyLensCorrections))
        #expect(Self.insert(Data([0x49, 0x49])) == .failure(.unreadable))
        #expect(Self.insert(Data(dng.prefix(60))) == .failure(.unreadable))
        #expect(Self.insert(dng, maximumFileSize: dng.count) == .failure(.tooLarge))
    }

    /// Truncated files, offsets past the end, random damage: the writer never crashes, and
    /// whenever it adds instructions, the RAW image data and every other tag are what they were.
    @Test func damagedFilesNeverCrashTheWriter() {
        var state: UInt64 = 3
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
                // Lists of odd, even and large lengths, and a limit near the size of the result.
                let length = [random(5..<200), random(5..<200), random(5..<70_000)][random(0..<3)]
                let list = Data((0..<length).map { UInt8(truncatingIfNeeded: $0 &* 13 &+ 1) })
                let limit = bytes.count + 12 + length + random(0..<40)
                guard case .success(let result) = Self.insert(Data(bytes), instructions: list, maximumFileSize: limit)
                else { continue }
                added += 1
                #expect(result.count == bytes.count + 12 + length + length % 2 && result.count <= limit)
                let before = MetadataFileReader.read(Data(bytes), format: .raw)
                guard before.inventory.problems.isEmpty else { continue }
                let after = MetadataFileReader.read(result, format: .raw)
                #expect(after.rawImageData == before.rawImageData)
                #expect(after.lensCorrections == list)
                let new = after.inventory.tags.filter { !before.inventory.tags.contains($0) }
                #expect(new.allSatisfy { $0.directory == .primary && $0.tag == 0xC74E })
            }
        }
        #expect(added > 0)
    }

    /// The copy without optional details holds neither the tag nor the list's bytes.
    @Test(arguments: [false, true])
    func theCopyWithoutDetailsHoldsNoInstructions(preview: Bool) throws {
        let jpeg = preview ? [UInt8](try PreviewTestDNG.jpeg().0) : nil
        let plan = DetailedTestDNG.copyPlan()
        let tree = DetailedTestDNG.tree(for: plan.allowlist(for: .raw, signed: false), preview: jpeg, signed: false)
        let saved = try Self.insert(CopyTestTIFF.build(tree)).get()
        #expect(saved.range(of: Self.instructions) != nil)
        let copy = try #require(DNGDetailFreeWriter.copy(of: saved, plan: plan))
        #expect(DetailedTestDNG.violations(of: copy, saved: saved, plan: plan).isEmpty)
        #expect(!MetadataFileReader.read(copy, format: .raw).inventory.tags.contains { $0.tag == 0xC74E })
        #expect(copy.range(of: Self.instructions.suffix(56)) == nil)
    }

    /// The app's developer: a DNG gets the instructions; a HEIF, or a file that can't take them, gets
    /// nothing.
    @Test func theDeveloperAddsTheInstructions() throws {
        let developer = RAWDeveloper(options: .neutral)
        let dng = PhotoFile(format: .raw, data: PreviewTestDNG.make())
        let file = try #require(developer.addingLensCorrections(Self.instructions, to: dng))
        #expect(file.format == .raw)
        #expect(file.data == (try Self.insert(dng.data).get()))
        #expect(developer.addingLensCorrections(Self.instructions, to: PhotoFile(format: .heif, data: dng.data)) == nil)
        #expect(developer.addingLensCorrections(Self.instructions, to: PhotoFile(format: .raw, data: Data([1, 2, 3]))) == nil)
    }

    /// Fail closed: instructions with which the DNG gives no picture are left out. The check asks for
    /// a small picture of the DNG that already holds them.
    @Test(arguments: [false, true])
    func instructionsAreKeptOnlyWithAPicture(opens: Bool) throws {
        let dng = PhotoFile(format: .raw, data: PreviewTestDNG.make())
        let expected = try Self.insert(dng.data).get()
        let image = try PreviewTestDNG.redImage(width: 4, height: 3)
        let writer = DNGLensCorrectionWriter(picture: { data, side in
            data == expected && side == DNGLensCorrectionWriter.checkedLongestSide && opens ? image : nil
        })
        #expect(writer.addingLensCorrections(Self.instructions, to: dng)?.data == (opens ? expected : nil))
    }
}
