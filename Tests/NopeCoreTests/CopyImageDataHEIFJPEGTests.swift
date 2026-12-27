import Foundation
import Testing

@_spi(NopeInternals) @testable import NopeCore

/// Builds small HEIF files box by box for the layout, account and XMP removal tests (issue #132).
/// Every item has its data in `mdat` (construction method 0) or `idat` (method 1), split into
/// `extents` pieces; offsets are filled in once the layout is known.
struct HEIFFileBuilder {
    /// One item.
    struct Item {
        var id: Int
        var type: String
        var data: [UInt8]
        var method = 0
        var extents = 1
        var name = ""
    }

    var items: [Item] = [
        Item(id: 1, type: "hvc1", data: Array(repeating: 0xAB, count: 40)),
        Item(id: 2, type: "Exif", data: [0, 0, 0, 0] + Array("MM".utf8) + [0, 42, 0, 0, 0, 8, 0, 0, 0, 0, 0, 0]),
        Item(id: 3, type: "mime", data: Array("<x:xmpmeta xmlns:x=\"adobe:ns:meta/\"></x:xmpmeta>".utf8)),
    ]
    var references: [(type: String, from: Int, to: [Int])] = [("cdsc", 2, [1]), ("cdsc", 3, [1])]
    var associations: [(id: Int, properties: [Int])] = [(1, [1, 2])]
    var properties: [[UInt8]] = [Self.box("hvcC", [1, 2, 3, 4]), Self.box("ispe", [0, 0, 0, 0, 0, 0, 0, 64, 0, 0, 0, 48])]
    var ilocVersion = 1
    var offsetSize = 4
    var lengthSize = 4
    var baseOffsetSize = 0
    var irefVersion = 0
    var ipmaVersion = 0
    var ipmaFlags = 0
    var iinfVersion = 0
    var infeVersion = 2
    var hdlrName = ""
    var extraMeta: [[UInt8]] = []
    var extraTop: [[UInt8]] = []
    var mdatGarbage: [UInt8] = []
    var metaFirst = true
    var iprpExtra: [[UInt8]] = []
    var mdatType = "mdat"

    /// A box with a 32-bit size.
    static func box(_ type: String, _ payload: [UInt8]) -> [UInt8] {
        be(8 + payload.count, 4) + Array(type.utf8) + payload
    }

    /// A big-endian field.
    static func be(_ value: Int, _ size: Int) -> [UInt8] {
        (0..<size).map { UInt8(truncatingIfNeeded: value >> (8 * (size - 1 - $0))) }
    }

    /// The pieces of an item's data.
    static func pieces(_ item: Item) -> [[UInt8]] {
        guard item.extents > 0 else { return [] }
        let size = max(1, (item.data.count + item.extents - 1) / item.extents)
        return stride(from: 0, to: item.data.count, by: size).map { Array(item.data[$0..<min($0 + size, item.data.count)]) }
    }

    /// The `meta` box, with `iloc` offsets from `mdatPayload` (the file offset of `mdat`'s
    /// payload).
    func meta(mdatPayload: Int) -> [UInt8] {
        var children: [[UInt8]] = []
        children.append(Self.box("hdlr", [0, 0, 0, 0, 0, 0, 0, 0] + Array("pict".utf8) + Array(repeating: 0, count: 12) + Array(hdlrName.utf8) + [0]))
        children.append(Self.box("pitm", [0, 0, 0, 0, 0, 1]))
        let idSize = infeVersion == 2 ? 2 : 4
        let entries = items.map { item in
            Self.box("infe", [UInt8(infeVersion), 0, 0, 0] + Self.be(item.id, idSize) + [0, 0] + Array(item.type.utf8) + Array(item.name.utf8) + [0]
                + (item.type == "mime" ? Array("application/rdf+xml".utf8) + [0] : []))
        }
        children.append(Self.box("iinf", [UInt8(iinfVersion), 0, 0, 0] + Self.be(items.count, iinfVersion == 0 ? 2 : 4) + entries.flatMap { $0 }))
        let refID = irefVersion == 0 ? 2 : 4
        let refs = references.map { Self.box($0.type, Self.be($0.from, refID) + Self.be($0.to.count, 2) + $0.to.flatMap { Self.be($0, refID) }) }
        children.append(Self.box("iref", [UInt8(irefVersion), 0, 0, 0] + refs.flatMap { $0 }))
        let assocID = ipmaVersion == 0 ? 2 : 4
        let assocSize = ipmaFlags & 1 == 1 ? 2 : 1
        let ipma = Self.box(
            "ipma",
            [UInt8(ipmaVersion), 0, 0, UInt8(ipmaFlags)] + Self.be(associations.count, 4)
                + associations.flatMap { Self.be($0.id, assocID) + [UInt8($0.properties.count)] + $0.properties.flatMap { Self.be($0, assocSize) } })
        children.append(Self.box("iprp", Self.box("ipco", properties.flatMap { $0 }) + ipma + iprpExtra.flatMap { $0 }))
        var mdatOffset = mdatPayload
        var idatOffset = 0
        let itemIDSize = ilocVersion < 2 ? 2 : 4
        var iloc = [UInt8(ilocVersion), 0, 0, 0, UInt8(offsetSize << 4 | lengthSize), UInt8(baseOffsetSize << 4)] + Self.be(items.count, itemIDSize)
        for item in items {
            let pieces = Self.pieces(item)
            let start = item.method == 0 ? mdatOffset : idatOffset
            let base = baseOffsetSize > 0 ? start : 0
            iloc += Self.be(item.id, itemIDSize) + (ilocVersion == 0 ? [] : [0, UInt8(item.method)]) + [0, 0] + Self.be(base, baseOffsetSize)
                + Self.be(pieces.count, 2)
            var position = start
            for piece in pieces {
                iloc += Self.be(position - base, offsetSize) + Self.be(piece.count, lengthSize)
                position += piece.count
            }
            if item.method == 0 { mdatOffset = position } else { idatOffset = position }
        }
        children.append(Self.box("iloc", iloc))
        let idat = items.filter { $0.method == 1 }.flatMap(\.data)
        if !idat.isEmpty { children.append(Self.box("idat", idat)) }
        children += extraMeta
        return Self.box("meta", [0, 0, 0, 0] + children.flatMap { $0 })
    }

    /// The whole file.
    func build() -> [UInt8] {
        let ftyp = Self.box("ftyp", Array("heic".utf8) + [0, 0, 0, 0] + Array("mif1heic".utf8))
        let mdatPayload = items.filter { $0.method == 0 }.flatMap { Self.pieces($0).flatMap { $0 } } + mdatGarbage
        let metaSize = meta(mdatPayload: 0).count
        let extra = extraTop.flatMap { $0 }
        if metaFirst {
            let payloadStart = ftyp.count + metaSize + extra.count + 8
            return ftyp + meta(mdatPayload: payloadStart) + extra + Self.box(mdatType, mdatPayload)
        }
        let payloadStart = ftyp.count + 8
        return ftyp + Self.box(mdatType, mdatPayload) + meta(mdatPayload: payloadStart) + extra
    }
}

/// A small, valid JPEG structure: start of image, the given application segments, tables, a frame
/// header, one scan with entropy-coded data (with a stuffed byte and a restart marker), and the
/// end of image.
func jpegFile(app: [(UInt8, [UInt8])] = [(0xE0, Array("JFIF".utf8) + [0, 1, 1, 0, 0, 72, 0, 72, 0, 0])], afterImage: [UInt8] = []) -> [UInt8] {
    func segment(_ marker: UInt8, _ payload: [UInt8]) -> [UInt8] {
        [0xFF, marker] + HEIFFileBuilder.be(payload.count + 2, 2) + payload
    }
    let image = segment(0xDB, Array(repeating: 1, count: 65)) + segment(0xC0, [8, 0, 16, 0, 16, 1, 1, 0x11, 0])
        + segment(0xC4, Array(repeating: 2, count: 20)) + segment(0xDA, [1, 1, 0, 0, 63, 0])
        + [0x12, 0xFF, 0x00, 0x34, 0xFF, 0xD0, 0x56] + [0xFF, 0xD9]
    return [0xFF, 0xD8] + app.flatMap { segment($0.0, $0.1) } + image + afterImage
}

struct JPEGCopyAccountTests {
    @Test func everyByteOfAPlainFileIsAccountedFor() throws {
        let file = jpegFile()
        let account = try #require(CopyImageData.account(Data(file), format: .jpeg))
        #expect(account.unaccountedByteCount == 0)
        let imageStart = 2 + 2 + 2 + 14
        #expect(account.imageData == [Data(file[imageStart...])])
    }

    @Test func applicationSegmentsAreNotImageData() throws {
        let one = try #require(CopyImageData.account(Data(jpegFile()), format: .jpeg))
        let two = try #require(
            CopyImageData.account(Data(jpegFile(app: [(0xE1, Array("Exif".utf8) + [0, 0, 1, 2]), (0xE2, [9, 9])])), format: .jpeg))
        #expect(one.imageData == two.imageData)
        #expect(two.unaccountedByteCount == 0)
    }

    @Test func commentsFillBytesLateSegmentsAndTrailingDataAreLeftOver() throws {
        let comment = try #require(CopyImageData.account(Data(jpegFile(app: [(0xFE, [1, 2, 3])])), format: .jpeg))
        #expect(comment.unaccountedByteCount == 7)
        var filled = jpegFile()
        filled.insert(0xFF, at: 2)
        #expect(try #require(CopyImageData.account(Data(filled), format: .jpeg)).unaccountedByteCount == 1)
        let trailing = try #require(CopyImageData.account(Data(jpegFile(afterImage: [1, 2, 3, 4, 5])), format: .jpeg))
        #expect(trailing.unaccountedByteCount == 5)
        // An application segment after the image data started is left over, inside the image data.
        var late = jpegFile()
        let sof = late.indices.first { late[$0] == 0xFF && late[$0 + 1] == 0xC0 }!
        late.insert(contentsOf: [0xFF, 0xE1, 0, 4, 7, 7, 0xFF, 0xFE, 0, 3, 1], at: sof)
        #expect(try #require(CopyImageData.account(Data(late), format: .jpeg)).unaccountedByteCount == 11)
    }

    @Test func filesThatCantBeWalkedHaveNoAccount() {
        #expect(CopyImageData.account(Data([0xFF, 0xD8]), format: .jpeg) == nil)
        #expect(CopyImageData.account(Data([0x00, 0xD8, 0xFF, 0xD9]), format: .jpeg) == nil)
        #expect(CopyImageData.account(Data([0xFF, 0x00, 0xFF, 0xD9]), format: .jpeg) == nil)
        // No image data before the end of image.
        #expect(CopyImageData.account(Data([0xFF, 0xD8, 0xFF, 0xD9]), format: .jpeg) == nil)
        // Not a marker where one must be; a cut-off segment header and length; no end of image.
        #expect(CopyImageData.account(Data([0xFF, 0xD8, 0x12, 0x34]), format: .jpeg) == nil)
        #expect(CopyImageData.account(Data([0xFF, 0xD8, 0xFF, 0xDB, 0]), format: .jpeg) == nil)
        #expect(CopyImageData.account(Data([0xFF, 0xD8, 0xFF, 0xDB, 0, 9, 1]), format: .jpeg) == nil)
        #expect(CopyImageData.account(Data([0xFF, 0xD8, 0xFF, 0xDB, 0, 1]), format: .jpeg) == nil)
        #expect(CopyImageData.account(Data(jpegFile().dropLast(2)), format: .jpeg) == nil)
        // Too many segments.
        let many: [UInt8] = [0xFF, 0xD8] + Array(repeating: [UInt8]([0xFF, 0xFE, 0, 2]), count: JPEGReader.maximumSegments + 1).joined()
        #expect(CopyImageData.account(Data(many), format: .jpeg) == nil)
    }

    @Test func damagedFilesNeverCrashAndAnAccountCoversTheFile() {
        var generator = SeededGenerator(seed: 132)
        let seed = jpegFile(app: [(0xE1, Array("Exif".utf8) + [0, 0, 1, 2, 3])])
        for _ in 0..<3000 {
            var bytes = seed
            for _ in 0..<Int.random(in: 1...4, using: &generator) {
                bytes[Int.random(in: 0..<bytes.count, using: &generator)] = UInt8.random(in: 0...255, using: &generator)
            }
            if Bool.random(using: &generator) { bytes = Array(bytes.prefix(Int.random(in: 0...bytes.count, using: &generator))) }
            if let account = CopyImageData.account(Data(bytes), format: .jpeg) {
                #expect(account.unaccountedByteCount >= 0)
                #expect(account.imageData.reduce(0) { $0 + $1.count } <= bytes.count)
            }
        }
    }
}

struct HEIFCopyAccountTests {
    @Test func everyByteOfABuiltFileIsAccountedFor() throws {
        let builder = HEIFFileBuilder()
        let account = try #require(CopyImageData.account(Data(builder.build()), format: .heif))
        #expect(account.unaccountedByteCount == 0)
        #expect(account.imageData == [Data(builder.items[0].data)] + builder.properties.map { Data($0) })
    }

    @Test(arguments: [0, 1, 2])
    func everyLocationVersionAndFieldSizeIsRead(version: Int) throws {
        for (offsetSize, baseOffsetSize) in [(4, 0), (8, 0), (4, 4), (0, 8)] {
            var builder = HEIFFileBuilder()
            builder.ilocVersion = version
            builder.offsetSize = offsetSize
            builder.baseOffsetSize = baseOffsetSize
            builder.lengthSize = 8
            builder.iinfVersion = 1
            builder.infeVersion = 3
            if offsetSize == 0 { builder.items = builder.items.map { var item = $0; item.extents = 1; return item } }
            let account = try #require(CopyImageData.account(Data(builder.build()), format: .heif), "\(version) \(offsetSize)")
            #expect(account.unaccountedByteCount == 0)
            #expect(account.imageData.first == Data(builder.items[0].data))
        }
    }

    @Test func itemsInIdatAndSplitExtentsAreImageDataInItemOrder() throws {
        var builder = HEIFFileBuilder()
        builder.items = [
            .init(id: 5, type: "hvc1", data: [5, 5, 5, 5, 5, 5], extents: 3),
            .init(id: 4, type: "grid", data: [0, 0, 1, 1, 0, 64, 0, 48], method: 1),
            .init(id: 6, type: "hvc1", data: [6, 6]),
            .init(id: 7, type: "hvc1", data: [], extents: 0),
        ]
        builder.references = []
        builder.associations = []
        let account = try #require(CopyImageData.account(Data(builder.build()), format: .heif))
        #expect(account.unaccountedByteCount == 0)
        #expect(account.imageData.prefix(4) == [Data([0, 0, 1, 1, 0, 64, 0, 48]), Data([5, 5, 5, 5, 5, 5]), Data([6, 6]), Data()])
        // The layout reads the same data.
        let layout = try #require(HEIFLayout(builder.build()))
        #expect(layout.itemData != nil)
        #expect(layout.locations.map { layout.data(of: $0) } == [Data([5, 5, 5, 5, 5, 5]), Data([0, 0, 1, 1, 0, 64, 0, 48]), Data([6, 6]), Data()])
        #expect(layout.itemTypes == [5: "hvc1", 4: "grid", 6: "hvc1", 7: "hvc1"])
    }

    @Test func anItemWithoutAnEntryIsImageData() throws {
        var builder = HEIFFileBuilder()
        builder.items.append(.init(id: 9, type: "xxxx", data: [9, 9]))
        var bytes = builder.build()
        // Rename the entry's ID so the location has no entry.
        let entry = bytes.indices.first { bytes[$0..<$0 + 4] == ArraySlice(Array("infe".utf8)) && bytes[$0 + 8...$0 + 9] == [0, 9] }!
        bytes[entry + 9] = 10
        let account = try #require(CopyImageData.account(Data(bytes), format: .heif))
        #expect(account.imageData.contains(Data([9, 9])))
        #expect(account.imageData.contains(Data([10, 10])) == false)
    }

    @Test func leftOverBytesAreCounted() throws {
        var builder = HEIFFileBuilder()
        builder.mdatGarbage = [1, 2, 3]
        builder.extraTop = [HEIFFileBuilder.box("free", [0, 0])]
        builder.extraMeta = [HEIFFileBuilder.box("xxxx", [1])]
        builder.hdlrName = "name"
        builder.items[0].name = "pic"
        let account = try #require(CopyImageData.account(Data(builder.build()), format: .heif))
        #expect(account.unaccountedByteCount == 3 + 10 + 9 + 4 + 3)
        // A box other than ipco and ipma in iprp, and idat bytes no item uses, are left over too.
        var properties = HEIFFileBuilder()
        properties.iprpExtra = [HEIFFileBuilder.box("zzzz", [1, 2])]
        #expect(try #require(CopyImageData.account(Data(properties.build()), format: .heif)).unaccountedByteCount == 10)
        var twoIpco = HEIFFileBuilder()
        twoIpco.iprpExtra = [HEIFFileBuilder.box("ipco", [])]
        #expect(CopyImageData.account(Data(twoIpco.build()), format: .heif) == nil)
        var brokenIprp = HEIFFileBuilder()
        brokenIprp.iprpExtra = [[0, 0, 0, 1]]
        #expect(CopyImageData.account(Data(brokenIprp.build()), format: .heif) == nil)
        var idat = HEIFFileBuilder()
        idat.items.append(.init(id: 8, type: "grid", data: [1, 2], method: 1))
        var idatBytes = idat.build()
        // Shorten the grid's extent by one byte: its last idat byte is then unused.
        let location = try #require(HEIFLayout(idatBytes))
        let grid = try #require(location.locations.first { $0.id == 8 })
        #expect(grid.extents == [HEIFLayout.Extent(offset: 0, length: 2)])
        let iloc = idatBytes.indices.first { idatBytes[$0..<$0 + 4] == ArraySlice(Array("iloc".utf8)) }!
        let ilocEnd = iloc - 4 + HEIFLayout.integer(in: idatBytes, at: iloc - 4, size: 4)!
        idatBytes[ilocEnd - 1] = 1
        #expect(try #require(CopyImageData.account(Data(idatBytes), format: .heif)).unaccountedByteCount == 1)
    }

    @Test func filesThatCantBeWalkedHaveNoAccountOrLayout() throws {
        #expect(CopyImageData.account(Data([1, 2, 3]), format: .heif) == nil)
        func variant(_ change: (inout HEIFFileBuilder) -> Void) -> [UInt8] {
            var builder = HEIFFileBuilder()
            change(&builder)
            return builder.build()
        }
        // An unknown item or location version, an unsupported field size, construction method 2.
        #expect(HEIFLayout(variant { $0.infeVersion = 1 }) == nil)
        #expect(HEIFLayout(variant { $0.iinfVersion = 2 }) == nil)
        #expect(HEIFLayout(variant { $0.ilocVersion = 3 }) == nil)
        #expect(HEIFLayout(variant { $0.offsetSize = 2 }) == nil)
        #expect(HEIFLayout(variant { $0.items[0].method = 2 }) == nil)
        // An item given twice in iinf or iloc; an empty extent.
        #expect(HEIFLayout(variant { $0.items[1].id = 1 }) == nil)
        // Two metas, no iinf, two idats: built by hand below.
        let file = HEIFFileBuilder().build()
        let layout = try #require(HEIFLayout(file))
        #expect(HEIFLayout(file + Array(file[layout.meta.range])) == nil)
        #expect(HEIFLayout(Array(file[layout.meta.range]) + file) == nil)
        // Every truncation fails cleanly.
        for length in stride(from: 0, to: file.count, by: 7) { _ = HEIFLayout(Array(file.prefix(length))) }
        // Extents outside the file, outside idat, or a file-offset extent outside mdat.
        #expect(CopyImageData.account(Data(variant { $0.items[0].method = 1 }.dropLast(30)), format: .heif) == nil)
        #expect(HEIFLayout(variant { $0.mdatType = "free" }) != nil)
        #expect(CopyImageData.account(Data(variant { $0.mdatType = "free" }), format: .heif) == nil)
    }

    @Test func anExtentOutsideItsDataHasNoData() throws {
        let layout = try #require(HEIFLayout(HEIFFileBuilder().build()))
        let outside = HEIFLayout.Location(id: 9, constructionMethod: 0, baseOffset: 0, extents: [.init(offset: 1 << 40, length: 1)])
        #expect(layout.data(of: outside) == nil)
        let tooLong = HEIFLayout.Location(id: 9, constructionMethod: 0, baseOffset: 0, extents: [.init(offset: 0, length: Int.max)])
        #expect(layout.data(of: tooLong) == nil)
    }

    @Test func boxesAndIntegersAreBoundsChecked() {
        #expect(HEIFLayout.boxes(in: [0, 0, 0, 1, 0x6D, 0x64, 0x61, 0x74, 0, 0, 0, 0, 0, 0, 0, 16], range: 0..<16)?.first?.payloadStart == 16)
        #expect(HEIFLayout.boxes(in: [0, 0, 0, 1, 0x6D, 0x64, 0x61, 0x74, 0, 0, 0], range: 0..<11) == nil)
        #expect(HEIFLayout.boxes(in: [0, 0, 0, 0, 0x6D, 0x64, 0x61, 0x74, 1, 2], range: 0..<10)?.first?.end == 10)
        #expect(HEIFLayout.boxes(in: [0, 0, 0, 4, 0x6D, 0x64, 0x61, 0x74], range: 0..<8) == nil)
        #expect(HEIFLayout.boxes(in: [0, 0, 0, 9, 0x6D, 0x64, 0x61, 0x74], range: 0..<8) == nil)
        let many = Array(repeating: [UInt8]([0, 0, 0, 8, 0x66, 0x72, 0x65, 0x65]), count: HEIFLayout.maximumEntries + 1).flatMap { $0 }
        #expect(HEIFLayout.boxes(in: many, range: 0..<many.count) == nil)
        #expect(HEIFLayout.integer(in: [0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF], at: 0, size: 8) == nil)
        #expect(HEIFLayout.integer(in: [1], at: 0, size: 0) == 0)
        #expect(HEIFLayout.integer(in: [1], at: 0, size: 9) == nil)
        #expect(HEIFLayout.integer(in: [1], at: -1, size: 1) == nil)
        #expect(HEIFLayout.textLength(in: [1, 2, 0, 3], from: 0, to: 4) == 2)
        #expect(HEIFLayout.textLength(in: [1, 2, 3], from: 0, to: 3) == 3)
        #expect(HEIFLayout.textLength(in: [1], from: 1, to: 1) == 0)
        #expect(HEIFCopyAccount.coveredCount(of: [0..<4, 2..<6, 1..<3, 10..<12]) == 8)
        var reader = HEIFLayout.FieldReader(bytes: [1, 2, 3], position: 0, end: 2)
        #expect(reader.read(2) == 0x0102)
        #expect(reader.read(1) == nil)
    }

    @Test func damagedFilesNeverCrashAndAnAccountNeverCountsBytesThatArentThere() {
        var generator = SeededGenerator(seed: 2132)
        var builder = HEIFFileBuilder()
        builder.items.append(.init(id: 4, type: "grid", data: [0, 0, 1, 1], method: 1))
        let seed = builder.build()
        for _ in 0..<4000 {
            var bytes = seed
            for _ in 0..<Int.random(in: 1...4, using: &generator) {
                bytes[Int.random(in: 0..<bytes.count, using: &generator)] = UInt8.random(in: 0...255, using: &generator)
            }
            if Bool.random(using: &generator) { bytes = Array(bytes.prefix(Int.random(in: 0...bytes.count, using: &generator))) }
            if let account = CopyImageData.account(Data(bytes), format: .heif) {
                #expect(account.unaccountedByteCount >= 0)
                #expect(account.unaccountedByteCount <= bytes.count)
            }
        }
    }
}
