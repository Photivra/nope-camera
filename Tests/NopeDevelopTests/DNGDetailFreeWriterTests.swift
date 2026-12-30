import Foundation
@_spi(NopeInternals) @testable import NopeCore
import Testing

@testable import NopeDevelop

/// Builds TIFF structures from a tree of directories, in either byte order, for the DNG copy's
/// tests. Test-only: the app's DNGs are written by AVFoundation.
enum CopyTestTIFF {
    /// One entry's value.
    enum Value {
        /// SHORT values.
        case short([UInt16])
        /// LONG values.
        case long([UInt32])
        /// An ASCII text, with its closing NUL.
        case ascii(String)
        /// A field of any type code and count, with these bytes.
        case raw(type: UInt16, count: UInt32, bytes: [UInt8])
        /// Pointers to child directories, of this type (LONG or IFD).
        case directories([Directory], type: UInt16)
        /// Offsets of blobs appended at the end, of this type (SHORT or LONG).
        case blobs([[UInt8]], type: UInt16)
    }

    /// One directory, and the directory chained after it.
    final class Directory {
        /// Its entries.
        var entries: [(UInt16, Value)]
        /// The next directory.
        var next: Directory?

        /// Creates a directory.
        init(_ entries: [(UInt16, Value)], next: Directory? = nil) {
            self.entries = entries
            self.next = next
        }
    }

    /// Builds a file.
    static func build(_ root: Directory, bigEndian: Bool = false) -> Data {
        var writer = Writer(bigEndian: bigEndian)
        writer.bytes = bigEndian ? [0x4D, 0x4D] : [0x49, 0x49]
        writer.bytes += writer.u16(42) + writer.u32(8)
        _ = writer.write(root)
        return Data(writer.bytes)
    }

    /// Lays out directories, values, children and blobs, each on a word boundary.
    struct Writer {
        let bigEndian: Bool
        var bytes: [UInt8] = []

        func u16(_ value: UInt16) -> [UInt8] {
            let pair = [UInt8(value >> 8), UInt8(value & 0xFF)]
            return bigEndian ? pair : pair.reversed()
        }

        func u32(_ value: UInt32) -> [UInt8] {
            let (high, low) = (u16(UInt16(value >> 16)), u16(UInt16(value & 0xFFFF)))
            return bigEndian ? high + low : low + high
        }

        mutating func patch(_ at: Int, _ value: [UInt8]) {
            for (index, byte) in value.enumerated() { bytes[at + index] = byte }
        }

        mutating func align() {
            if bytes.count % 2 == 1 { bytes.append(0) }
        }

        mutating func write(_ directory: Directory) -> UInt32 {
            align()
            let start = bytes.count
            let entries = directory.entries.sorted { $0.0 < $1.0 }
            bytes += u16(UInt16(entries.count)) + Array(repeating: 0, count: entries.count * 12 + 4)
            var pending: [(Int, [Directory], UInt16)] = []
            var blobs: [(Int, [[UInt8]], UInt16)] = []
            for (index, (tag, value)) in entries.enumerated() {
                let at = start + 2 + index * 12
                let (type, count, payload): (UInt16, UInt32, [UInt8])
                switch value {
                case .short(let values): (type, count, payload) = (3, UInt32(values.count), values.flatMap(u16))
                case .long(let values): (type, count, payload) = (4, UInt32(values.count), values.flatMap(u32))
                case .ascii(let text):
                    let characters = Array(text.utf8) + [0]
                    (type, count, payload) = (2, UInt32(characters.count), characters)
                case .raw(let rawType, let rawCount, let rawBytes): (type, count, payload) = (rawType, rawCount, rawBytes)
                case .directories(let children, let pointerType):
                    (type, count, payload) = (pointerType, UInt32(children.count), Array(repeating: 0, count: children.count * 4))
                case .blobs(let values, let offsetType):
                    let size = offsetType == 3 ? 2 : 4
                    (type, count, payload) = (offsetType, UInt32(values.count), Array(repeating: 0, count: values.count * size))
                }
                patch(at, u16(tag) + u16(type) + u32(count))
                var valueAt = at + 8
                if payload.count > 4 {
                    align()
                    patch(at + 8, u32(UInt32(bytes.count)))
                    valueAt = bytes.count
                    bytes += payload
                } else {
                    patch(at + 8, payload + Array(repeating: 0, count: 4 - payload.count))
                }
                if case .directories(let children, let pointerType) = value { pending.append((valueAt, children, pointerType)) }
                if case .blobs(let values, let offsetType) = value { blobs.append((valueAt, values, offsetType)) }
            }
            for (valueAt, children, _) in pending {
                for (index, child) in children.enumerated() {
                    let offset = write(child)
                    patch(valueAt + index * 4, u32(offset))
                }
            }
            for (valueAt, values, offsetType) in blobs {
                for (index, blob) in values.enumerated() {
                    align()
                    if offsetType == 3 {
                        patch(valueAt + index * 2, u16(UInt16(bytes.count)))
                    } else {
                        patch(valueAt + index * 4, u32(UInt32(bytes.count)))
                    }
                    bytes += blob
                }
            }
            if let next = directory.next {
                let offset = write(next)
                patch(start + 2 + entries.count * 12, u32(offset))
            }
            return UInt32(start)
        }
    }
}

/// The saved DNGs the copy is made from: every detail of a photo with every switch on.
enum DetailedTestDNG {
    /// The RAW image data.
    static let raw = PreviewTestDNG.pixels(width: 16, height: 16)

    /// Realistic text for the ASCII tags a photo with details holds, by directory and tag.
    static let texts: [MetadataAllowlist.TagID: String] = [
        .init(.primary, 0x010F): "Apple", .init(.primary, 0x0110): "iPhone 18 Pro",
        .init(.primary, 0x0131): "Photivra Nope Camera 1.1.0 (27.2)", .init(.primary, 0x0132): "2026:11:22 14:03:07",
        .init(.primary, 0x013B): "Ada Lovelace", .init(.primary, 0x8298): "© Ada Lovelace",
        .init(.primary, 0xC614): "Apple iPhone 18 Pro", .init(.exif, 0x9003): "2026:11:22 14:03:07",
        .init(.exif, 0x9004): "2026:11:22 14:03:07", .init(.exif, 0x9010): "+01:00", .init(.exif, 0x9011): "+01:00",
        .init(.exif, 0x9012): "+01:00", .init(.exif, 0x9290): "123", .init(.exif, 0x9291): "123",
        .init(.exif, 0x9292): "123", .init(.exif, 0xA433): "Apple", .init(.exif, 0xA434): "iPhone 18 Pro back camera",
        .init(.gps, 0x0001): "N", .init(.gps, 0x0003): "E",
    ]

    /// Every switch on, with a name and a copyright, signing on.
    static var detailsSettings: MetadataSettings {
        var settings = MetadataSettings()
        for item in MetadataItem.allCases { settings.set(item, isOn: true) }
        settings.ownerName = "Ada Lovelace"
        settings.copyrightNotice = "© Ada Lovelace"
        settings.signsPhotos = true
        return settings
    }

    /// The plan of a copy without optional details.
    static func copyPlan(
        standardFileTags: Bool = true, metadataText: MetadataTextOptions = TestConfiguration.metadataText
    ) -> MetadataPlan {
        var settings = MetadataSettings()
        settings.writesColorSpaceTags = standardFileTags
        return MetadataPlan(
            settings: settings, appVersion: "1.1.0", softwareName: TestBrand.softwareName, policy: .documented,
            metadataText: metadataText, dngPreview: TestConfiguration.dngPreview)
    }

    /// The preview's directory as `DNGPreviewWriter` writes it.
    static func previewDirectory(jpeg: [UInt8]) -> CopyTestTIFF.Directory {
        CopyTestTIFF.Directory([
            (0x00FE, .long([1])), (0x0100, .long([64])), (0x0101, .long([48])), (0x0102, .short([8, 8, 8])),
            (0x0103, .short([7])), (0x0106, .short([6])), (0x0111, .blobs([jpeg], type: 4)), (0x0115, .short([3])),
            (0x0116, .long([48])), (0x0117, .long([UInt32(jpeg.count)])), (0x011C, .short([1])),
        ])
    }

    /// The directories of a DNG holding every tag an allowlist allows, as a saved photo would.
    static func tree(for allowlist: MetadataAllowlist, preview: [UInt8]?, signed: Bool) -> CopyTestTIFF.Directory {
        var byDirectory: [TIFFDirectory: [(UInt16, CopyTestTIFF.Value)]] = [:]
        let special: Set<UInt16> = [0x8769, 0x8825, 0x0111, 0x0117, 0x0144, 0x0145, 0x014A, 0xCD41]
        for id in allowlist.tags where !special.contains(id.tag) && id.directory != .subImage {
            let value: CopyTestTIFF.Value =
                if let text = texts[id] {
                    .ascii(text)
                } else if allowlist.textRules[id] != nil {
                    .ascii("text")
                } else if allowlist.unknownRationalTags.contains(id) {
                    .raw(type: 5, count: 1, bytes: Array(repeating: 0, count: 8))
                } else {
                    .short([1])
                }
            byDirectory[id.directory, default: []].append((id.tag, value))
        }
        var primary = byDirectory[.primary] ?? []
        primary += [(0x0111, .blobs([raw], type: 4)), (0x0117, .long([UInt32(raw.count)]))]
        if let exif = byDirectory[.exif] { primary.append((0x8769, .directories([CopyTestTIFF.Directory(exif)], type: 4))) }
        if let gps = byDirectory[.gps] { primary.append((0x8825, .directories([CopyTestTIFF.Directory(gps)], type: 4))) }
        if let preview { primary.append((0x014A, .directories([previewDirectory(jpeg: preview)], type: 4))) }
        if signed { primary.append((0xCD41, .raw(type: 7, count: 40, bytes: Array(repeating: 0x6A, count: 40)))) }
        return CopyTestTIFF.Directory(primary)
    }

    /// A saved DNG with every detail.
    static func saved(bigEndian: Bool = false, preview: Bool = true, signed: Bool = true) throws -> Data {
        let allowlist = MetadataPlan(settings: detailsSettings, appVersion: "1.1.0", softwareName: TestBrand.softwareName, policy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview).allowlist(for: .raw, signed: signed)
        let jpeg = preview ? [UInt8](try PreviewTestDNG.jpeg().0) : nil
        return CopyTestTIFF.build(tree(for: allowlist, preview: jpeg, signed: signed), bigEndian: bigEndian)
    }

    /// The violations of a copy against the copy plan, with the saved file's RAW data.
    static func violations(of copy: Data, saved: Data, plan: MetadataPlan) -> [MetadataViolation] {
        let readBack = MetadataReadBack(file: MetadataFileReader.read(copy, format: .raw), imageIOKeys: [])
        return MetadataVerifier.violations(
            in: readBack, allowlist: plan.allowlist(for: .raw, signed: false),
            expectedRawImageData: MetadataFileReader.rawImageData(ofDNG: saved))
    }

    /// An allowlist of only these tags, for the tests of the writer's own rules.
    static func allowlist(_ tags: [(TIFFDirectory, UInt16)], textRules: [MetadataAllowlist.TagID: MetadataAllowlist.TextRule] = [:])
        -> MetadataAllowlist
    {
        MetadataAllowlist(
            format: .raw, tags: Set(tags.map { MetadataAllowlist.TagID($0.0, $0.1) }), wildcardDirectories: [], blocks: [],
            xmpProperties: [], imageIOKeys: [], wildcardImageIODictionaries: [], requiredTags: [], textRules: textRules,
            dngPreview: TestConfiguration.dngPreview, xmpTextRules: [:], allowsSubSecondDates: false,
            allowsTimeZoneDates: false)
    }

    /// The strip tags, which every test allowlist keeps.
    static let strips: [(TIFFDirectory, UInt16)] = [(.primary, 0x0111), (.primary, 0x0117)]

    /// A small file: IFD0 with the strip, and these entries.
    static func small(_ entries: [(UInt16, CopyTestTIFF.Value)], next: CopyTestTIFF.Directory? = nil, bigEndian: Bool = false) -> Data {
        CopyTestTIFF.build(
            CopyTestTIFF.Directory(
                [(0x0111, .blobs([[1, 2, 3, 4, 5]], type: 4)), (0x0117, .long([5]))] + entries, next: next),
            bigEndian: bigEndian)
    }
}

struct DNGDetailFreeWriterTests {
    typealias Value = CopyTestTIFF.Value
    typealias Directory = CopyTestTIFF.Directory

    /// The share copy follows the plan's generic camera model (decision 211, item A14): with
    /// another app's text the copy's `UniqueCameraModel` is that text, and the copy passes its
    /// plan's read-back; with 1.1.0's it is "Generic camera".
    @Test func theCopysCameraModelIsThePlansText() throws {
        let saved = try DetailedTestDNG.saved()
        let second = try #require(MetadataTextOptions(genericCameraModel: "Example camera 2"))
        for (text, expected) in [(second, "Example camera 2"), (TestConfiguration.metadataText, "Generic camera")] {
            let plan = DetailedTestDNG.copyPlan(metadataText: text)
            let copy = try #require(DNGDetailFreeWriter.copy(of: saved, plan: plan))
            #expect(DetailedTestDNG.violations(of: copy, saved: saved, plan: plan) == [])
            let inventory = MetadataFileReader.read(copy, format: .raw).inventory
            #expect(inventory.tags.first { $0.directory == .primary && $0.tag == 0xC614 }?.text == expected)
        }
    }

    @Test(arguments: [false, true], [false, true])
    func theCopyHoldsOnlyTheCopyPlansDetails(bigEndian: Bool, preview: Bool) throws {
        for standardFileTags in [true, false] {
            let saved = try DetailedTestDNG.saved(bigEndian: bigEndian, preview: preview)
            let plan = DetailedTestDNG.copyPlan(standardFileTags: standardFileTags)
            let copy = try #require(DNGDetailFreeWriter.copy(of: saved, plan: plan))
            #expect(DetailedTestDNG.violations(of: copy, saved: saved, plan: plan) == [])
            #expect(copy.prefix(2) == saved.prefix(2))
            let inventory = MetadataFileReader.read(copy, format: .raw).inventory
            #expect(!inventory.tags.contains { $0.directory == .gps || $0.tag == 0x8825 || $0.tag == 0xCD41 })
            #expect(inventory.previews.count == (preview ? 1 : 0))
            func text(_ tag: UInt16) -> String? { inventory.tags.first { $0.directory == .primary && $0.tag == tag }?.text }
            #expect(text(0x0131) == "")
            #expect(text(0x010F) == "")
            #expect(text(0xC614) == "Generic camera")
            #expect(text(0x0132) == MetadataPlan.unknownDateTime)
            // Every byte of the copy is accounted for, and its image data is the saved file's.
            let account = try #require(CopyImageData.account(copy, format: .raw))
            let savedAccount = try #require(CopyImageData.account(saved, format: .raw))
            #expect(account.unaccountedByteCount == 0)
            #expect(account.imageData == savedAccount.imageData)
            #expect(account.imageData.count == (preview ? 2 : 1))
        }
    }

    /// `NoiseReductionApplied` goes into the copy only as one RATIONAL of 0/0, "unknown": any
    /// figure, and any other form, is left out, and the copy passes its check.
    @Test func noiseReductionAppliedStaysOnlyAsUnknown() throws {
        let plan = DetailedTestDNG.copyPlan()
        let tree = DetailedTestDNG.tree(for: plan.allowlist(for: .raw, signed: false), preview: nil, signed: false)
        let values: [(value: Value, isKept: Bool)] = [
            (.raw(type: 5, count: 1, bytes: Array(repeating: 0, count: 8)), true),
            (.raw(type: 5, count: 1, bytes: [1, 0, 0, 0, 2, 0, 0, 0]), false),
            (.raw(type: 5, count: 1, bytes: [0, 0, 0, 0, 1, 0, 0, 0]), false),
            (.raw(type: 5, count: 2, bytes: Array(repeating: 0, count: 16)), false),
            (.raw(type: 10, count: 1, bytes: Array(repeating: 0, count: 8)), false),
        ]
        for (value, isKept) in values {
            let saved = CopyTestTIFF.build(Directory(tree.entries.map { ($0.0, $0.0 == 0xC6F7 ? value : $0.1) }))
            let copy = try #require(DNGDetailFreeWriter.copy(of: saved, plan: plan))
            let tag = MetadataFileReader.read(copy, format: .raw).inventory.tags.first { $0.tag == 0xC6F7 }
            #expect((tag != nil) == isKept, "\(value)")
            #expect(tag?.isUnknownRational ?? true)
            #expect(DetailedTestDNG.violations(of: copy, saved: saved, plan: plan) == [])
        }
    }

    @Test func anUnsignedSavedFileGivesTheSameKindOfCopy() throws {
        let saved = try DetailedTestDNG.saved(signed: false)
        let copy = try #require(DNGDetailFreeWriter.copy(of: saved, plan: DetailedTestDNG.copyPlan()))
        #expect(DetailedTestDNG.violations(of: copy, saved: saved, plan: DetailedTestDNG.copyPlan()) == [])
    }

    @Test func valuesThatAlreadyMeetTheirRulesAreKept() throws {
        let plan = DetailedTestDNG.copyPlan()
        let allowlist = plan.allowlist(for: .raw, signed: false)
        // Text the rules accept: what a file saved with every detail removed holds.
        let clean = CopyTestTIFF.build(
            Directory(
                DetailedTestDNG.tree(for: allowlist, preview: nil, signed: false).entries.map { tag, value in
                    let id = MetadataAllowlist.TagID(.primary, tag)
                    guard let rule = allowlist.textRules[id] else { return (tag, value) }
                    switch rule {
                    case .exactly(let text): return (tag, .ascii(text))
                    default: return (tag, .ascii(MetadataPlan.unknownDateTime))
                    }
                }))
        let copy = try #require(DNGDetailFreeWriter.copy(of: clean, plan: plan))
        #expect(DetailedTestDNG.violations(of: copy, saved: clean, plan: plan) == [])
        #expect(MetadataFileReader.read(copy, format: .raw).inventory.tags == MetadataFileReader.read(clean, format: .raw).inventory.tags)
    }

    @Test func aValueWithARuleThatIsntTextIsReplacedByTheRulesText() throws {
        let file = DetailedTestDNG.small([(0x0131, .short([5]))])
        let allowlist = DetailedTestDNG.allowlist(
            DetailedTestDNG.strips + [(.primary, 0x0131)], textRules: [.init(.primary, 0x0131): .exactly("")])
        let copy = try DNGDetailFreeWriter.write(file, allowlist: allowlist)
        let tag = try #require(MetadataFileReader.read(copy, format: .raw).inventory.tags.first { $0.tag == 0x0131 })
        #expect(tag.text == "")
    }

    @Test func aRuleThatNamesNoValueRefusesTheCopy() {
        let file = DetailedTestDNG.small([(0x0131, .ascii("Other"))])
        for rule in [MetadataAllowlist.TextRule.prefix("Photivra"), .oneOf(["A", "B"])] {
            let allowlist = DetailedTestDNG.allowlist(DetailedTestDNG.strips + [(.primary, 0x0131)], textRules: [.init(.primary, 0x0131): rule])
            #expect(throws: DNGDetailFreeWriter.Failure.valueNotAllowed) { try DNGDetailFreeWriter.write(file, allowlist: allowlist) }
        }
    }

    @Test func directoriesThatKeepNothingAreDroppedWithTheirPointers() throws {
        let interop = Directory([(0x0001, .ascii("R98"))])
        let exif = Directory([(0x9000, .raw(type: 7, count: 4, bytes: Array("0232".utf8))), (0xA005, .directories([interop], type: 4))])
        let empty = Directory([(0x9999, .short([1]))])
        let following = Directory([(0x00FE, .long([1])), (0x0201, .blobs([[0xFF, 0xD8, 0xFF, 0xD9]], type: 4)), (0x0202, .long([4]))])
        let file = DetailedTestDNG.small(
            [(0x8769, .directories([exif], type: 4)), (0x014A, .directories([empty], type: 13)), (0x8825, .long([0]))],
            next: following)
        let allowlist = DetailedTestDNG.allowlist(
            DetailedTestDNG.strips + [(.primary, 0x8769), (.exif, 0x9000), (.primary, 0x014A), (.primary, 0x8825)])
        let copy = try DNGDetailFreeWriter.write(file, allowlist: allowlist)
        let tags = MetadataFileReader.read(copy, format: .raw).inventory.tags.map { MetadataAllowlist.TagID($0.directory, $0.tag) }
        #expect(Set(tags) == [.init(.primary, 0x0111), .init(.primary, 0x0117), .init(.primary, 0x8769), .init(.exif, 0x9000)])
        #expect(CopyImageData.account(copy, format: .raw)?.unaccountedByteCount == 0)
    }

    @Test func keptChainsAndIFDPointersStayLinked() throws {
        let third = Directory([(0x00FE, .long([3]))])
        let second = Directory([(0x9999, .short([2]))], next: third)
        let child = Directory([(0x00FE, .long([1]))])
        let file = DetailedTestDNG.small([(0x014A, .directories([child], type: 13))], next: second)
        let allowlist = DetailedTestDNG.allowlist(
            DetailedTestDNG.strips + [(.primary, 0x014A), (.subImage, 0x00FE), (.followingImage, 0x00FE)])
        let copy = try DNGDetailFreeWriter.write(file, allowlist: allowlist)
        let inventory = MetadataFileReader.read(copy, format: .raw).inventory
        #expect(inventory.problems == [])
        #expect(inventory.tags.filter { $0.directory == .followingImage }.map(\.values) == [[3]])
        #expect(inventory.tags.filter { $0.directory == .subImage }.map(\.values) == [[1]])
        let pointer = try #require(DNGDetailFreeWriterTests.entryType(of: 0x014A, in: copy))
        #expect(pointer == 13)
    }

    /// The type of an IFD0 entry of a little-endian file.
    static func entryType(of tag: UInt16, in file: Data) -> Int? {
        let bytes = [UInt8](file)
        let start = Int(bytes[4]) | Int(bytes[5]) << 8
        let count = Int(bytes[start]) | Int(bytes[start + 1]) << 8
        for index in 0..<count {
            let at = start + 2 + index * 12
            if Int(bytes[at]) | Int(bytes[at + 1]) << 8 == Int(tag) { return Int(bytes[at + 2]) | Int(bytes[at + 3]) << 8 }
        }
        return nil
    }

    @Test(arguments: [false, true])
    func shortImageDataOffsetsAreWrittenAsShorts(bigEndian: Bool) throws {
        let tiles: [[UInt8]] = [[1, 2, 3], [4, 5, 6, 7]]
        let file = CopyTestTIFF.build(
            Directory([(0x0144, .blobs(tiles, type: 3)), (0x0145, .short([3, 4])), (0x9999, .ascii("dropped value"))]),
            bigEndian: bigEndian)
        let copy = try DNGDetailFreeWriter.write(file, allowlist: DetailedTestDNG.allowlist([(.primary, 0x0144), (.primary, 0x0145)]))
        #expect(MetadataFileReader.rawImageData(ofDNG: copy) == Data([1, 2, 3, 4, 5, 6, 7]))
        #expect(CopyImageData.account(copy, format: .raw)?.unaccountedByteCount == 0)
    }

    @Test func shortOffsetsThatWouldOverflowAreRefused() {
        // By hand: the strip first, then IFD0 with a SHORT offset to it and a large kept value.
        var bytes: [UInt8] = [0x49, 0x49, 42, 0, 24, 0, 0, 0] + [UInt8](repeating: 9, count: 16)
        let valueOffset = 24 + 2 + 3 * 12 + 4
        func entry(_ tag: Int, _ type: Int, _ count: Int, _ value: Int) -> [UInt8] {
            [UInt8(tag & 0xFF), UInt8(tag >> 8), UInt8(type), 0] + (0..<4).map { UInt8(count >> (8 * $0) & 0xFF) }
                + (0..<4).map { UInt8(value >> (8 * $0) & 0xFF) }
        }
        bytes += [3, 0] + entry(0x0111, 3, 1, 8) + entry(0x0117, 4, 1, 16) + entry(0xC612, 7, 70_000, valueOffset) + [0, 0, 0, 0]
        bytes += [UInt8](repeating: 1, count: 70_000)
        let allowlist = DetailedTestDNG.allowlist(DetailedTestDNG.strips + [(.primary, 0xC612)])
        #expect(throws: DNGDetailFreeWriter.Failure.tooLarge) { try DNGDetailFreeWriter.write(Data(bytes), allowlist: allowlist) }
        #expect(throws: DNGDetailFreeWriter.Failure.tooLarge) {
            try DNGDetailFreeWriter.write(DetailedTestDNG.small([]), allowlist: DetailedTestDNG.allowlist(DetailedTestDNG.strips), maximumFileSize: 20)
        }
    }

    @Test func filesThatCantBeWalkedAreRefused() {
        let allowlist = DetailedTestDNG.allowlist(DetailedTestDNG.strips + [(.primary, 0x014A), (.primary, 0x9999)])
        func refused(_ bytes: [UInt8], _ failure: DNGDetailFreeWriter.Failure = .unreadable, sourceLocation: SourceLocation = #_sourceLocation) {
            #expect(throws: failure, sourceLocation: sourceLocation) { try DNGDetailFreeWriter.write(Data(bytes), allowlist: allowlist) }
        }
        let good = [UInt8](DetailedTestDNG.small([]))
        refused(Array(good.prefix(7)))
        refused([0x41, 0x41] + good.dropFirst(2))
        refused(Array(good.prefix(2)) + [43, 0] + good.dropFirst(4))
        refused(Array(good.prefix(4)) + [0, 0, 0, 0] + good.dropFirst(8))
        // IFD0 past the end, and its entries past the end.
        refused(Array(good.prefix(4)) + [0xFF, 0xFF, 0, 0] + good.dropFirst(8))
        refused(Array(good.prefix(4)) + [UInt8(good.count - 1), 0, 0, 0] + good.dropFirst(8))
        var manyEntries = good
        manyEntries[8] = 0xFF
        refused(manyEntries)
        // An unknown field type, a value past the end, a tag given twice.
        refused([UInt8](DetailedTestDNG.small([(0x9999, .raw(type: 99, count: 1, bytes: [0]))])))
        refused([UInt8](DetailedTestDNG.small([(0x9999, .raw(type: 7, count: 4000, bytes: [0, 0, 0, 0]))])))
        refused([UInt8](DetailedTestDNG.small([(0x9999, .short([1])), (0x9999, .short([2]))])))
        // A loop, and too many directories.
        var looped = good
        looped[34] = 8
        refused(looped)
        var chain: Directory?
        for _ in 0..<70 { chain = Directory([(0x9999, .short([1]))], next: chain) }
        refused([UInt8](DetailedTestDNG.small([], next: chain)))
        // Image data without its lengths, lengths of another count, data past the end.
        refused([UInt8](CopyTestTIFF.build(Directory([(0x0111, .blobs([[1]], type: 4))]))))
        refused([UInt8](CopyTestTIFF.build(Directory([(0x0111, .blobs([[1]], type: 4)), (0x0117, .long([1, 1]))]))))
        refused([UInt8](CopyTestTIFF.build(Directory([(0x0111, .blobs([[1]], type: 4)), (0x0117, .long([9999]))]))))
        refused([UInt8](CopyTestTIFF.build(Directory([(0x0111, .ascii("x")), (0x0117, .long([1]))]))))
        // A pointer that isn't a number.
        refused([UInt8](DetailedTestDNG.small([(0x014A, .ascii("not a pointer"))])))
        // Two values in the same bytes.
        var shared = [UInt8](DetailedTestDNG.small([(0x9998, .ascii("first value")), (0x9999, .ascii("other value"))]))
        let start = Int(shared[4])
        let entries = (0..<Int(shared[start])).map { start + 2 + $0 * 12 }
        let offsets = entries.filter { shared[$0] == 0x98 || shared[$0] == 0x99 }
        shared.replaceSubrange(offsets[1] + 8..<offsets[1] + 12, with: shared[offsets[0] + 8..<offsets[0] + 12])
        refused(shared, .overlappingData)
    }

    @Test func imageDataThatTheAllowlistSplitsOrDropsIsRefused() {
        let file = DetailedTestDNG.small([(0x9999, .short([1]))])
        #expect(throws: DNGDetailFreeWriter.Failure.unpairedImageData) {
            try DNGDetailFreeWriter.write(file, allowlist: DetailedTestDNG.allowlist([(.primary, 0x0111)]))
        }
        #expect(throws: DNGDetailFreeWriter.Failure.unpairedImageData) {
            try DNGDetailFreeWriter.write(file, allowlist: DetailedTestDNG.allowlist([(.primary, 0x0117)]))
        }
        #expect(throws: DNGDetailFreeWriter.Failure.noImage) {
            try DNGDetailFreeWriter.write(file, allowlist: DetailedTestDNG.allowlist([(.primary, 0x9999)]))
        }
        #expect(throws: DNGDetailFreeWriter.Failure.noImage) {
            try DNGDetailFreeWriter.write(file, allowlist: DetailedTestDNG.allowlist([]))
        }
        #expect(DNGDetailFreeWriter.copy(of: Data([1, 2, 3]), plan: DetailedTestDNG.copyPlan()) == nil)
    }

    @Test func damagedFilesNeverCrashTheWriter() throws {
        var generator = DNGCopyRandom(seed: 0x6E6F_7065_6463)
        let base = [UInt8](try DetailedTestDNG.saved(preview: true))
        let plan = DetailedTestDNG.copyPlan()
        var copies = 0
        for round in 0..<4000 {
            var bytes = base
            switch round % 4 {
            case 0:
                for _ in 0..<(1 + Int(generator.next() % 4)) {
                    bytes[Int(generator.next() % UInt64(bytes.count))] = UInt8(truncatingIfNeeded: generator.next())
                }
            case 1:
                // Damage the directories, where the offsets and counts are.
                for _ in 0..<(1 + Int(generator.next() % 3)) {
                    bytes[Int(generator.next() % 600)] = UInt8(truncatingIfNeeded: generator.next())
                }
            case 2: bytes = Array(bytes.prefix(Int(generator.next() % UInt64(bytes.count))))
            default:
                let at = Int(generator.next() % UInt64(bytes.count))
                bytes.insert(contentsOf: (0..<Int(generator.next() % 8)).map { _ in UInt8(truncatingIfNeeded: generator.next()) }, at: at)
            }
            guard let copy = DNGDetailFreeWriter.copy(of: Data(bytes), plan: plan) else { continue }
            copies += 1
            // A copy is always fully accounted for, and keeps the damaged file's RAW data.
            #expect(CopyImageData.account(copy, format: .raw)?.unaccountedByteCount == 0)
            #expect(MetadataFileReader.rawImageData(ofDNG: copy) == MetadataFileReader.rawImageData(ofDNG: Data(bytes)))
        }
        #expect(copies > 0)
    }
}

/// A small, seeded random number generator (DNGCopyRandom64), so every fuzz run is reproducible.
struct DNGCopyRandom: RandomNumberGenerator {
    /// The state.
    private var state: UInt64

    /// Creates a generator.
    init(seed: UInt64) {
        state = seed
    }

    /// The next value.
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var value = state
        value = (value ^ (value >> 30)) &* 0xBF58_476D_1CE4_E5B9
        value = (value ^ (value >> 27)) &* 0x94D0_49BB_1331_11EB
        return value ^ (value >> 31)
    }
}
