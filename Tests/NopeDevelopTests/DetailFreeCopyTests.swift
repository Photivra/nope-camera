import CoreGraphics
import Foundation
import ImageIO
@_spi(NopeInternals) @testable import NopeCore
import Testing

@testable import NopeDevelop

/// Builds small HEIF files box by box for the layout, account and XMP removal tests (issue #132).
/// Every item has its data in `mdat` (construction method 0) or `idat` (method 1), split into
/// `extents` pieces; offsets are filled in once the layout is known.
struct HEIFTestFile {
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

/// A small, seeded random number generator (SplitMix64), so every fuzz run is reproducible.
struct CopyFuzzGenerator: RandomNumberGenerator {
    /// The state.
    private var state: UInt64

    /// Creates a generator.
    init(seed: UInt64) {
        state = seed
    }

    /// The next number.
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var value = state
        value = (value ^ (value >> 30)) &* 0xBF58_476D_1CE4_E5B9
        value = (value ^ (value >> 27)) &* 0x94D0_49BB_1331_11EB
        return value ^ (value >> 31)
    }
}

/// The copy without optional details of a HEIF and a JPEG made by the app's own encoder
/// (issue #132): it passes the read-back for "Remove All Optional Details", its image data is the
/// saved file's byte for byte, and every byte of it is accounted for.
extension ImageIOTests {
    struct DetailFreeCopyTests {
        /// Every optional detail on except maker notes (no maker note dictionary to copy), with a
        /// name and copyright.
        static func everyDetail(standardTags: Bool) -> MetadataSettings {
            var settings = MetadataSettings()
            for item in MetadataItem.allCases where item != .makerNotes { settings.set(item, isOn: true) }
            settings.ownerName = "A. Person"
            settings.copyrightNotice = "© A. Person"
            settings.writesStandardFileTags = standardTags
            return settings
        }

        /// The system's metadata, as AVFoundation reports it for a photo.
        nonisolated(unsafe) static let source: [String: Any] = [
            "{Exif}": [
                "ExposureTime": 0.01, "FNumber": 1.78, "ISOSpeedRatings": [250], "DateTimeOriginal": "2026:11:22 14:03:07",
                "DateTimeDigitized": "2026:11:22 14:03:07", "SubsecTimeOriginal": "473", "OffsetTimeOriginal": "-05:00",
                "LensMake": "Apple", "LensModel": "back camera", "LensSpecification": [6.8, 6.8, 1.78, 1.78],
                "FocalLength": 6.8, "ExposureBiasValue": 0, "MeteringMode": 5, "WhiteBalance": 0,
            ] as [String: Any],
            "{TIFF}": ["Make": "Apple", "Model": "iPhone", "Software": "27.2.1", "DateTime": "2026:11:22 14:03:07"],
        ]

        /// A file encoded as the app saves one, which passes its own plan's read-back.
        static func saved(_ format: PhotoFormat, settings: MetadataSettings, image: CGImage? = nil) throws -> Data {
            var plan = MetadataPlan(settings: settings, appVersion: "1.1.0", softwareName: TestBrand.softwareName, policy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview)
            plan.location = PhotoLocation(latitude: -33.5, longitude: -70.25, altitude: 512)
            let encoding = try #require(EncodingSettings(format: format))
            let data = try PhotoEncoder.encode(
                try image ?? testImage(), settings: encoding, properties: plan.properties(for: format, from: source, orientation: 6))
            let readBack = try ImageIOReadBack().readBack(PhotoFile(format: format, data: data))
            let violations = MetadataVerifier.violations(
                in: readBack, allowlist: plan.allowlist(for: format, signed: false), expectedRawImageData: nil)
            #expect(violations.isEmpty, "the saved \(format): \(violations)")
            return data
        }

        /// Makes the copy of a saved file and checks it as the share does: the read-back, the
        /// image data and the account.
        @discardableResult
        static func checkedCopy(of saved: Data, format: PhotoFormat, settings: MetadataSettings) throws -> Data {
            let plan = MetadataPlan(settings: ShareWithoutDetails.settings(from: settings), appVersion: "1.1.0", softwareName: TestBrand.softwareName, policy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview)
            let copy = try #require(DetailFreeCopyWriter().detailFreeCopy(of: PhotoFile(format: format, data: saved), plan: plan))
            #expect(copy.format == format)
            #expect(copy.contentCredentials == nil)
            let readBack = try ImageIOReadBack().readBack(copy)
            let violations = MetadataVerifier.violations(
                in: readBack, allowlist: plan.allowlist(for: format, signed: false), expectedRawImageData: nil)
            #expect(violations.isEmpty, "\(format): \(violations)")
            let held = readBack.file.inventory.tags.filter { $0.text?.isEmpty != true }
            for item in MetadataItem.allCases {
                #expect(!held.contains { PhotoDetails.holds(item, $0, appName: "Photivra Nope Camera", genericCameraModel: TestConfiguration.metadataText.genericCameraModel) }, "\(format) still holds \(item)")
            }
            #expect(readBack.file.inventory.xmpProperties.isEmpty)
            let copyAccount = try #require(CopyImageData.account(copy.data, format: format))
            let savedAccount = try #require(CopyImageData.account(saved, format: format))
            #expect(copyAccount.unaccountedByteCount == 0, "\(format)")
            #expect(copyAccount.imageData == savedAccount.imageData, "\(format)")
            #expect(!copyAccount.imageData.isEmpty)
            let source = try #require(CGImageSourceCreateWithData(copy.data as CFData, nil))
            let properties = try #require(CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [String: Any])
            #expect(properties[kCGImagePropertyOrientation as String] as? Int == 6)
            return copy.data
        }

        @Test(arguments: [PhotoFormat.heif, .jpeg], [true, false])
        func everyDetailIsRemovedAndThePictureIsTheSame(format: PhotoFormat, standardTags: Bool) throws {
            let settings = Self.everyDetail(standardTags: standardTags)
            let saved = try Self.saved(format, settings: settings)
            let savedTags = try ImageIOReadBack().readBack(PhotoFile(format: format, data: saved)).file.inventory.tags
            #expect(savedTags.contains { PhotoDetails.holds(.dateAndTime, $0, appName: "Photivra Nope Camera", genericCameraModel: TestConfiguration.metadataText.genericCameraModel) })
            #expect(savedTags.contains { PhotoDetails.holds(.location, $0, appName: "Photivra Nope Camera", genericCameraModel: TestConfiguration.metadataText.genericCameraModel) })
            try Self.checkedCopy(of: saved, format: format, settings: settings)
            if format == .heif {
                // The system copy alone keeps the XMP item, which HEIFXMPRemoval then removes.
                let plan = MetadataPlan(settings: ShareWithoutDetails.settings(from: settings), appVersion: "1.1.0", softwareName: TestBrand.softwareName, policy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview)
                let system = try #require(DetailFreeCopyWriter.systemCopy(of: saved, format: .heif, plan: plan))
                #expect(try #require(HEIFLayout([UInt8](system))).itemTypes.values.contains("mime"))
            }
        }

        @Test(arguments: [PhotoFormat.heif, .jpeg], [true, false])
        func aFileWithNoOptionalDetailsGivesAPassingCopy(format: PhotoFormat, standardTags: Bool) throws {
            var settings = MetadataSettings()
            settings.writesStandardFileTags = standardTags
            try Self.checkedCopy(of: try Self.saved(format, settings: settings), format: format, settings: settings)
        }

        /// A 12 MP picture: ImageIO writes the HEIF as a grid of tiles. Every tile, the grid and the
        /// item properties stay the same, byte for byte.
        @Test func aTiledTwelveMegapixelHEIFKeepsEveryTile() throws {
            let settings = Self.everyDetail(standardTags: true)
            let saved = try Self.saved(.heif, settings: settings, image: try testImage(width: 4032, height: 3024))
            let layout = try #require(HEIFLayout([UInt8](saved)))
            #expect(layout.itemTypes.values.contains("grid"))
            #expect(layout.itemTypes.values.filter { $0 == "hvc1" }.count > 1)
            let copy = try Self.checkedCopy(of: saved, format: .heif, settings: settings)
            let copied = try #require(HEIFLayout([UInt8](copy)))
            #expect(!copied.itemTypes.values.contains("mime"))
            #expect(copied.itemTypes.values.filter { $0 == "hvc1" }.count == layout.itemTypes.values.filter { $0 == "hvc1" }.count)
        }

        @Test func theCopyKeepsWhetherTheDeviceProcessedIt() throws {
            let settings = MetadataSettings()
            let saved = try Self.saved(.jpeg, settings: settings)
            let plan = MetadataPlan(settings: settings, policy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview)
            let copy = DetailFreeCopyWriter().detailFreeCopy(of: PhotoFile(format: .jpeg, data: saved, isProcessedByDevice: true), plan: plan)
            #expect(copy?.isProcessedByDevice == true)
            #expect(copy?.mayMergeFrames == false)
            let merged = DetailFreeCopyWriter().detailFreeCopy(
                of: PhotoFile(format: .jpeg, data: saved, isProcessedByDevice: true, mayMergeFrames: true), plan: plan)
            #expect(merged?.mayMergeFrames == true)
            #expect(RAWDeveloper(options: .neutral).detailFreeCopy(of: PhotoFile(format: .jpeg, data: saved), plan: plan)?.isProcessedByDevice == false)
        }

        @Test func aFileThatCantBeCopiedGivesNoCopy() throws {
            let plan = MetadataPlan(policy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview)
            let writer = DetailFreeCopyWriter()
            for format in PhotoFormat.allCases {
                #expect(writer.detailFreeCopy(of: PhotoFile(format: format, data: Data([0x49, 0x49, 1, 2])), plan: plan) == nil)
            }
            // A JPEG given as a HEIF: the system copy writes a JPEG, which has no HEIF layout.
            let jpeg = try Self.saved(.jpeg, settings: MetadataSettings())
            #expect(writer.detailFreeCopy(of: PhotoFile(format: .heif, data: jpeg), plan: plan) == nil)
            // Two pictures in one file.
            let output = NSMutableData()
            let destination = try #require(CGImageDestinationCreateWithData(output, "public.tiff" as CFString, 2, nil))
            CGImageDestinationAddImage(destination, try testImage(), nil)
            CGImageDestinationAddImage(destination, try testImage(), nil)
            #expect(CGImageDestinationFinalize(destination))
            #expect(DetailFreeCopyWriter.systemCopy(of: output as Data, format: .jpeg, plan: plan) == nil)
        }

        @Test func metadataIsWrittenOnlyAsGiven() throws {
            #expect(DetailFreeCopyWriter.metadata(from: [:]) != nil)
            #expect(DetailFreeCopyWriter.metadata(from: ["Orientation": 6, "{Exif}": ["ColorSpace": 1]]) != nil)
            #expect(DetailFreeCopyWriter.metadata(from: ["PixelWidth": 6]) == nil)
            #expect(DetailFreeCopyWriter.metadata(from: ["{Exif}": ["NoSuchKey": 1]]) == nil)
        }
    }
}

/// The byte-level pass that removes a HEIF's XMP item (issue #132), on files built box by box.
struct HEIFXMPRemovalTests {
    @Test func theXMPItemAndItsReferencesGoAndEverythingElseStays() throws {
        let builder = HEIFTestFile()
        let input = builder.build()
        let output = try #require(HEIFXMPRemoval.removingXMP(from: input))
        let layout = try #require(HEIFLayout([UInt8](output)))
        #expect(layout.itemTypes == [1: "hvc1", 2: "Exif"])
        #expect(layout.locations.compactMap { layout.data(of: $0) } == [Data(builder.items[0].data), Data(builder.items[1].data)])
        let account = try #require(CopyImageData.account(output, format: .heif))
        #expect(account.unaccountedByteCount == 0)
        #expect(account.imageData == CopyImageData.account(Data(input), format: .heif)?.imageData)
        let inventory = HEIFReader.read([UInt8](output))
        #expect(inventory.problems.isEmpty)
        #expect(!inventory.blocks.contains { $0.contains("mime") })
        #expect(inventory.blocks.filter { $0 == "heif:reference:cdsc" }.count == 1)
    }

    @Test func aFileWithoutXMPIsReturnedAsItIs() throws {
        var builder = HEIFTestFile()
        builder.items.removeLast()
        builder.references.removeLast()
        let input = builder.build()
        #expect(HEIFXMPRemoval.removingXMP(from: input) == Data(input))
    }

    @Test(arguments: [0, 1, 2])
    func everyLayoutVariantIsRewritten(version: Int) throws {
        for (offsetSize, baseOffsetSize) in [(4, 0), (8, 0), (4, 4), (0, 8)] {
            for metaFirst in [true, false] {
                var builder = HEIFTestFile()
                builder.ilocVersion = version
                builder.offsetSize = offsetSize
                builder.baseOffsetSize = baseOffsetSize
                builder.metaFirst = metaFirst
                builder.irefVersion = 1
                builder.ipmaVersion = 1
                builder.ipmaFlags = 1
                builder.iinfVersion = 1
                builder.infeVersion = 3
                builder.associations = [(1, [1, 2]), (3, [1])]
                builder.references = [("cdsc", 2, [1]), ("cdsc", 3, [1]), ("thmb", 1, [3]), ("dimg", 1, [2, 3])]
                if version > 0 { builder.items.append(.init(id: 4, type: "grid", data: [0, 0, 1, 1], method: 1)) }
                if offsetSize > 0 { builder.items[0].extents = 3 }
                builder.items.append(.init(id: 5, type: "hvc1", data: [], extents: 0))
                let input = builder.build()
                let output = try #require(HEIFXMPRemoval.removingXMP(from: input), "\(version) \(offsetSize) \(baseOffsetSize)")
                let layout = try #require(HEIFLayout([UInt8](output)))
                #expect(!layout.itemTypes.values.contains("mime"))
                let account = try #require(CopyImageData.account(output, format: .heif))
                #expect(account.unaccountedByteCount == 0)
                #expect(account.imageData == CopyImageData.account(Data(input), format: .heif)?.imageData)
                let references = HEIFReader.read([UInt8](output)).blocks.filter { $0.hasPrefix("heif:reference:") }
                #expect(references == ["heif:reference:cdsc", "heif:reference:dimg"])
            }
        }
    }

    @Test func whatCantBeRewrittenSafelyIsRefused() throws {
        func refused(_ change: (inout HEIFTestFile) -> Void, _ comment: Comment) {
            var builder = HEIFTestFile()
            change(&builder)
            #expect(HEIFXMPRemoval.removingXMP(from: builder.build()) == nil, comment)
        }
        #expect(HEIFXMPRemoval.removingXMP(from: [1, 2, 3]) == nil)
        refused({ $0.extraTop = [HEIFTestFile.box("free", [])] }, "another top-level box")
        refused({ $0.mdatType = "free" }, "no mdat")
        refused({ $0.items[2].method = 1 }, "XMP in idat")
        refused({ $0.irefVersion = 2 }, "an iref version")
        refused({ $0.offsetSize = 0; $0.items[0].extents = 1 }, "an offset that doesn't fit")
        // An extent index; an iref entry or an ipma that doesn't fill its box; an extent outside mdat.
        var indexed = HEIFTestFile().build()
        let iloc = indexed.indices.first { indexed[$0..<$0 + 4] == ArraySlice(Array("iloc".utf8)) }!
        indexed[iloc + 9] = 0x04
        _ = HEIFXMPRemoval.removingXMP(from: indexed)
        var builder = HEIFTestFile()
        builder.ilocVersion = 1
        var file = builder.build()
        file[iloc + 9] = 0x04
        #expect(HEIFLayout(file) == nil || HEIFXMPRemoval.removingXMP(from: file) == nil)
        var shortReference = HEIFTestFile()
        shortReference.references = [("cdsc", 2, [1])]
        var bytes = shortReference.build()
        let cdsc = bytes.indices.first { bytes[$0..<$0 + 4] == ArraySlice(Array("cdsc".utf8)) }!
        bytes[cdsc + 7] = 2
        #expect(HEIFXMPRemoval.removingXMP(from: bytes) == nil)
        var shortIpma = HEIFTestFile().build()
        let ipma = shortIpma.indices.first { shortIpma[$0..<$0 + 4] == ArraySlice(Array("ipma".utf8)) }!
        shortIpma[ipma + 11] = 2
        #expect(HEIFXMPRemoval.removingXMP(from: shortIpma) == nil)
        shortIpma[ipma + 11] = 1
        shortIpma[ipma + 14] = 9
        #expect(HEIFXMPRemoval.removingXMP(from: shortIpma) == nil)
        // An ipma without its count, and one with bytes after its entries.
        let ipmaBytes: [UInt8] = [0, 0, 0, 0] + Array("ipma".utf8) + [0, 0, 0, 0, 0, 0, 0, 1, 0, 1, 1, 0x81, 7]
        #expect(HEIFXMPRemoval.associations(ipmaBytes, HEIFLayout.Box(type: "ipma", start: 0, payloadStart: 8, end: 12), removing: []) == nil)
        #expect(HEIFXMPRemoval.associations(ipmaBytes, HEIFLayout.Box(type: "ipma", start: 0, payloadStart: 8, end: 20), removing: []) == [[0, 1, 1, 0x81]])
        #expect(HEIFXMPRemoval.associations(ipmaBytes, HEIFLayout.Box(type: "ipma", start: 0, payloadStart: 8, end: 21), removing: []) == nil)
        // Two extents with no offset field: once the item's bytes are joined in mdat, the second
        // extent's offset needs a field.
        var noOffsets = HEIFTestFile()
        noOffsets.offsetSize = 0
        noOffsets.baseOffsetSize = 4
        noOffsets.items[0].extents = 2
        let noOffsetsFile = noOffsets.build()
        #expect(HEIFLayout(noOffsetsFile) != nil)
        #expect(HEIFXMPRemoval.removingXMP(from: noOffsetsFile) == nil)
        var brokenIprp = HEIFTestFile()
        brokenIprp.iprpExtra = [[0, 0, 0, 1]]
        #expect(HEIFXMPRemoval.removingXMP(from: brokenIprp.build()) == nil)
        var brokenIref = HEIFTestFile()
        brokenIref.references = []
        var irefBytes = brokenIref.build()
        let iref = irefBytes.indices.first { irefBytes[$0..<$0 + 4] == ArraySlice(Array("iref".utf8)) }!
        irefBytes.replaceSubrange(iref - 4..<iref + 8, with: HEIFTestFile.box("free", []) + [0, 0, 0, 0])
        _ = HEIFXMPRemoval.removingXMP(from: irefBytes)
        var garbageReference = HEIFTestFile()
        garbageReference.references = []
        var garbage = garbageReference.build()
        let irefStart = garbage.indices.first { garbage[$0..<$0 + 4] == ArraySlice(Array("iref".utf8)) }!
        garbage.replaceSubrange(irefStart + 8..<irefStart + 8, with: [0, 0, 0, 1])
        garbage = fixedSizes(garbage, growing: irefStart, by: 4)
        #expect(HEIFXMPRemoval.removingXMP(from: garbage) == nil)
        // An extent that leaves mdat: the XMP item points into meta.
        var outside = HEIFTestFile()
        outside.items[0].method = 0
        var outsideBytes = outside.build()
        let layout = try #require(HEIFLayout(outsideBytes))
        let firstOffset = try #require(layout.locations.first?.extents.first?.offset)
        let position = outsideBytes.indices.first { $0 > iloc && HEIFLayout.integer(in: outsideBytes, at: $0, size: 4) == firstOffset }!
        outsideBytes.replaceSubrange(position..<position + 4, with: HEIFTestFile.be(0, 4))
        #expect(HEIFXMPRemoval.removingXMP(from: outsideBytes) == nil)
    }

    /// Grows the sizes of `meta` and of the box at `start` (an `iref`) by `extra` bytes, and moves
    /// every `iloc` offset of the file after them.
    func fixedSizes(_ bytes: [UInt8], growing start: Int, by extra: Int) -> [UInt8] {
        var bytes = bytes
        for type in ["meta"] {
            let box = bytes.indices.first { bytes[$0..<$0 + 4] == ArraySlice(Array(type.utf8)) }!
            let size = HEIFLayout.integer(in: bytes, at: box - 4, size: 4)!
            bytes.replaceSubrange(box - 4..<box, with: HEIFTestFile.be(size + extra, 4))
        }
        let size = HEIFLayout.integer(in: bytes, at: start - 4, size: 4)!
        bytes.replaceSubrange(start - 4..<start, with: HEIFTestFile.be(size + extra, 4))
        return bytes
    }

    @Test func fieldsAndBoxesAreWrittenBigEndian() {
        #expect(HEIFXMPRemoval.field(0x0102, size: 2) == [1, 2])
        #expect(HEIFXMPRemoval.field(0x10000, size: 2) == nil)
        #expect(HEIFXMPRemoval.field(0, size: 0) == [])
        #expect(HEIFXMPRemoval.field(1, size: 0) == nil)
        #expect(HEIFXMPRemoval.field(Int.max, size: 8)?.count == 8)
        #expect(HEIFXMPRemoval.box("free", [7]) == [0, 0, 0, 9] + Array("free".utf8) + [7])
    }

    @Test func damagedFilesNeverCrashAndAnOutputAlwaysAccountsForEveryByte() {
        var generator = CopyFuzzGenerator(seed: 1320)
        var builder = HEIFTestFile()
        builder.items.append(.init(id: 4, type: "grid", data: [0, 0, 1, 1], method: 1))
        builder.items[0].extents = 2
        let seed = builder.build()
        var rewritten = 0
        for _ in 0..<5000 {
            var bytes = seed
            for _ in 0..<Int.random(in: 1...3, using: &generator) {
                bytes[Int.random(in: 0..<bytes.count, using: &generator)] = UInt8.random(in: 0...255, using: &generator)
            }
            if Int.random(in: 0..<8, using: &generator) == 0 {
                bytes = Array(bytes.prefix(Int.random(in: 0...bytes.count, using: &generator)))
            }
            guard let output = HEIFXMPRemoval.removingXMP(from: bytes), output != Data(bytes) else { continue }
            rewritten += 1
            let layout = HEIFLayout([UInt8](output))
            #expect(layout != nil)
            #expect(layout?.itemTypes.values.contains("mime") == false)
            if let account = CopyImageData.account(output, format: .heif) {
                #expect(account.unaccountedByteCount <= CopyImageData.account(Data(bytes), format: .heif)?.unaccountedByteCount ?? Int.max)
            }
        }
        #expect(rewritten > 100)
    }
}
