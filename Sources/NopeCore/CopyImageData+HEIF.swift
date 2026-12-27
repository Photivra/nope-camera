import Foundation

/// The boxes and items of a HEIF file, as far as a copy without optional details needs them
/// (issue #132): the top-level boxes, the boxes inside `meta`, each item's type and where its
/// data is.
///
/// Written from ISO/IEC 14496-12 (ISOBMFF: 4.2 boxes, 8.11.1 `meta`, 8.11.3 `iloc`, 8.11.6
/// `iinf` and `infe`, 8.11.11 `idat`, 8.11.12 `iref`) and ISO/IEC 23008-12 (HEIF: 9.3 `iprp`,
/// `ipco` and `ipma`). Read-only and bounds-checked. ``HEIFCopyAccount`` accounts for every byte
/// with it, and `NopeDevelop`'s copy writer uses it to find the XMP item it removes; the unit
/// tests fuzz it (AGENTS.md, "Prevention first").
@_spi(NopeInternals) public struct HEIFLayout: Equatable, Sendable {
    /// One box: its four-character type and where it is in the file.
    public struct Box: Equatable, Sendable {
        /// The box's type, such as `meta`.
        public let type: String
        /// The offset of its first byte, its size field.
        public let start: Int
        /// The offset of its first byte after the header (size, type and any 64-bit size).
        public let payloadStart: Int
        /// The offset just past its last byte.
        public let end: Int

        /// Creates the value.
        ///
        /// - Parameters:
        ///   - type: The box's type, such as `meta`.
        ///   - start: The offset of its first byte, its size field.
        ///   - payloadStart: The offset of its first byte after the header (size, type and any 64-bit size).
        ///   - end: The offset just past its last byte.
        init(type: String, start: Int, payloadStart: Int, end: Int) {
            self.type = type
            self.start = start
            self.payloadStart = payloadStart
            self.end = end
        }

        /// The box's bytes, header included.
        public var range: Range<Int> { start..<end }
    }

    /// One extent of an item's data, as `iloc` gives it: an offset and a length.
    public struct Extent: Equatable, Sendable {
        /// The offset, from the base the construction method names (the file for method 0,
        /// `idat`'s payload for method 1), the item's base offset included.
        public let offset: Int
        /// The length in bytes; never zero.
        public let length: Int

        /// Creates the value.
        ///
        /// - Parameters:
        ///   - offset: The offset, from the base the construction method names (the file for method 0, `idat`'s payload for method 1), the item's base offset included.
        ///   - length: The length in bytes; never zero.
        init(offset: Int, length: Int) {
            self.offset = offset
            self.length = length
        }
    }

    /// Where one item's data is (`iloc`, ISO/IEC 14496-12, 8.11.3).
    public struct Location: Equatable, Sendable {
        /// The item's ID.
        public let id: Int
        /// 0 for offsets in the file, 1 for offsets in `idat`. Method 2 (offsets in another item)
        /// is refused when the layout is read.
        public let constructionMethod: Int
        /// The item's base offset as written. ``Extent/offset`` already includes it.
        public let baseOffset: Int
        /// The extents, in order.
        public let extents: [Extent]

        /// Creates the value.
        ///
        /// - Parameters:
        ///   - id: The item's ID.
        ///   - constructionMethod: 0 for offsets in the file, 1 for offsets in `idat`. Method 2 (offsets in another item) is refused when the layout is read.
        ///   - baseOffset: The item's base offset as written. ``Extent/offset`` already includes it.
        ///   - extents: The extents, in order.
        init(id: Int, constructionMethod: Int, baseOffset: Int, extents: [Extent]) {
            self.id = id
            self.constructionMethod = constructionMethod
            self.baseOffset = baseOffset
            self.extents = extents
        }
    }

    /// The field sizes of the `iloc` box, which a rewritten box keeps.
    public struct LocationFormat: Equatable, Sendable {
        /// The box's version: 0, 1 or 2.
        public let version: Int
        /// The size of each extent offset in bytes: 0, 4 or 8.
        public let offsetSize: Int
        /// The size of each extent length in bytes: 0, 4 or 8.
        public let lengthSize: Int
        /// The size of each base offset in bytes: 0, 4 or 8.
        public let baseOffsetSize: Int
        /// The size of each extent index in bytes (versions 1 and 2): 0, 4 or 8.
        public let indexSize: Int

        /// Creates the value.
        ///
        /// - Parameters:
        ///   - version: The box's version: 0, 1 or 2.
        ///   - offsetSize: The size of each extent offset in bytes: 0, 4 or 8.
        ///   - lengthSize: The size of each extent length in bytes: 0, 4 or 8.
        ///   - baseOffsetSize: The size of each base offset in bytes: 0, 4 or 8.
        ///   - indexSize: The size of each extent index in bytes (versions 1 and 2): 0, 4 or 8.
        init(version: Int, offsetSize: Int, lengthSize: Int, baseOffsetSize: Int, indexSize: Int) {
            self.version = version
            self.offsetSize = offsetSize
            self.lengthSize = lengthSize
            self.baseOffsetSize = baseOffsetSize
            self.indexSize = indexSize
        }
    }

    /// The most boxes read at one level, and the most items, before the file is refused.
    static let maximumEntries = 4096

    /// The top-level boxes, in file order. The first is `ftyp`.
    public let topLevel: [Box]

    /// The one `meta` box.
    public let meta: Box

    /// The boxes inside `meta`, in file order.
    public let metaChildren: [Box]

    /// One `infe` entry of `iinf`: the item's ID and type, and the entry's box.
    public struct ItemEntry: Equatable, Sendable {
        /// The item's ID.
        public let id: Int
        /// The item's type, such as `hvc1`, `grid`, `Exif` or `mime`.
        public let type: String
        /// The `infe` box.
        public let box: Box

        /// Creates the value.
        ///
        /// - Parameters:
        ///   - id: The item's ID.
        ///   - type: The item's type, such as `hvc1`, `grid`, `Exif` or `mime`.
        ///   - box: The `infe` box.
        init(id: Int, type: String, box: Box) {
            self.id = id
            self.type = type
            self.box = box
        }
    }

    /// The entries of `iinf`, in file order.
    public let itemEntries: [ItemEntry]

    /// Each item's type by its ID, from `iinf` (`hvc1`, `grid`, `Exif`, `mime` and so on).
    public var itemTypes: [Int: String] {
        Dictionary(uniqueKeysWithValues: itemEntries.map { ($0.id, $0.type) })
    }

    /// The length of every item name in `iinf`'s entries, without their NULs: text no reader
    /// reads.
    public let itemNameByteCount: Int

    /// The `iloc` box's field sizes.
    public let locationFormat: LocationFormat

    /// Each item's location, in `iloc` order.
    public let locations: [Location]

    /// The `idat` box, or `nil` without one.
    public let itemData: Box?

    /// The bytes of the file.
    private let bytes: [UInt8]

    /// Reads a file's layout.
    ///
    /// - Parameter bytes: The whole file.
    /// - Returns: `nil` when the file can't be read completely: a box that doesn't fit, no
    ///   `ftyp` first, not exactly one `meta`, `iinf` or `iloc`, more than one `idat`, an item
    ///   version, count or field size the standard doesn't define, an item given twice, a data
    ///   reference other than the file itself, construction method 2, an empty extent, or more
    ///   than ``maximumEntries`` boxes or items.
    public init?(_ bytes: [UInt8]) {
        self.bytes = bytes
        guard let topLevel = Self.boxes(in: bytes, range: 0..<bytes.count), topLevel.first?.type == "ftyp" else {
            return nil
        }
        let metas = topLevel.filter { $0.type == "meta" }
        guard metas.count == 1, let meta = metas.first, meta.payloadStart + 4 <= meta.end,
            let children = Self.boxes(in: bytes, range: meta.payloadStart + 4..<meta.end)
        else { return nil }
        let infos = children.filter { $0.type == "iinf" }
        let ilocs = children.filter { $0.type == "iloc" }
        let idats = children.filter { $0.type == "idat" }
        guard infos.count == 1, ilocs.count == 1, idats.count <= 1,
            let (entries, nameBytes) = Self.itemEntries(in: bytes, iinf: infos[0]),
            let (format, locations) = Self.locations(in: bytes, iloc: ilocs[0])
        else { return nil }
        self.topLevel = topLevel
        self.meta = meta
        metaChildren = children
        itemEntries = entries
        itemNameByteCount = nameBytes
        locationFormat = format
        self.locations = locations
        itemData = idats.first
    }

    /// Where an extent's bytes are in the file.
    ///
    /// - Parameters:
    ///   - extent: One of the location's extents.
    ///   - location: The item's location.
    /// - Returns: The range, or `nil` when it isn't inside the file (method 0) or inside `idat`'s
    ///   payload (method 1).
    public func range(of extent: Extent, in location: Location) -> Range<Int>? {
        let base: Range<Int>
        if location.constructionMethod == 0 {
            base = 0..<bytes.count
        } else if let itemData {
            base = itemData.payloadStart..<itemData.end
        } else {
            return nil
        }
        guard extent.offset <= base.count, extent.length <= base.count - extent.offset else { return nil }
        let start = base.lowerBound + extent.offset
        return start..<start + extent.length
    }

    /// An item's data, its extents joined.
    ///
    /// - Parameter location: The item's location.
    /// - Returns: The bytes, or `nil` when an extent is out of bounds.
    public func data(of location: Location) -> Data? {
        var data = Data()
        for extent in location.extents {
            guard let range = range(of: extent, in: location) else { return nil }
            data.append(contentsOf: bytes[range])
        }
        return data
    }

    /// Splits a range of a file into boxes.
    ///
    /// - Parameters:
    ///   - bytes: The file.
    ///   - range: The bytes to split.
    /// - Returns: The boxes, or `nil` when one doesn't fit or there are more than
    ///   ``maximumEntries``.
    public static func boxes(in bytes: [UInt8], range: Range<Int>) -> [Box]? {
        var result: [Box] = []
        var position = range.lowerBound
        while position < range.upperBound {
            guard result.count < maximumEntries, let size32 = integer(in: bytes, at: position, size: 4),
                position + 8 <= range.upperBound
            else { return nil }
            let type = String(decoding: bytes[position + 4..<position + 8], as: UTF8.self)
            var headerSize = 8
            var size = size32
            if size32 == 1 {
                guard let large = integer(in: bytes, at: position + 8, size: 8) else { return nil }
                size = large
                headerSize = 16
            } else if size32 == 0 {
                size = range.upperBound - position
            }
            guard size >= headerSize, size <= range.upperBound - position else { return nil }
            result.append(Box(type: type, start: position, payloadStart: position + headerSize, end: position + size))
            position += size
        }
        return result
    }

    /// Reads a big-endian unsigned integer.
    ///
    /// - Parameters:
    ///   - bytes: The buffer.
    ///   - position: The offset of the first byte.
    ///   - size: The number of bytes, 0 to 8; 0 reads as 0.
    /// - Returns: The value, or `nil` when it doesn't fit in the buffer or in an `Int`.
    public static func integer(in bytes: [UInt8], at position: Int, size: Int) -> Int? {
        guard position >= 0, size >= 0, size <= 8, position + size <= bytes.count else { return nil }
        var value: UInt64 = 0
        for byte in bytes[position..<position + size] { value = value << 8 | UInt64(byte) }
        guard value <= UInt64(Int.max) else { return nil }
        return Int(value)
    }

    /// Reads `iinf` (version 0 or 1) and its `infe` entries (versions 2 and 3, the only ones HEIF
    /// uses).
    ///
    /// - Parameters:
    ///   - bytes: The file.
    ///   - iinf: The `iinf` box.
    /// - Returns: The entries and the length of the item names, or `nil` when an entry can't be
    ///   read, its count isn't the number of entries, or an ID is given twice.
    static func itemEntries(in bytes: [UInt8], iinf: Box) -> ([ItemEntry], Int)? {
        guard let version = integer(in: bytes, at: iinf.payloadStart, size: 1), version <= 1 else { return nil }
        let countSize = version == 0 ? 2 : 4
        let entriesStart = iinf.payloadStart + 4 + countSize
        guard let count = integer(in: bytes, at: iinf.payloadStart + 4, size: countSize), entriesStart <= iinf.end,
            let entries = boxes(in: bytes, range: entriesStart..<iinf.end), entries.count == count
        else { return nil }
        var result: [ItemEntry] = []
        var nameBytes = 0
        for entry in entries {
            guard entry.type == "infe", let entryVersion = integer(in: bytes, at: entry.payloadStart, size: 1),
                entryVersion == 2 || entryVersion == 3
            else { return nil }
            let idSize = entryVersion == 2 ? 2 : 4
            let typeStart = entry.payloadStart + 4 + idSize + 2
            guard let id = integer(in: bytes, at: entry.payloadStart + 4, size: idSize), typeStart + 4 <= entry.end,
                !result.contains(where: { $0.id == id })
            else { return nil }
            result.append(
                ItemEntry(id: id, type: String(decoding: bytes[typeStart..<typeStart + 4], as: UTF8.self), box: entry))
            nameBytes += textLength(in: bytes, from: typeStart + 4, to: entry.end)
        }
        return (result, nameBytes)
    }

    /// The length of the text of a NUL-terminated string, without the NUL.
    ///
    /// - Parameters:
    ///   - bytes: The file.
    ///   - start: The string's first byte.
    ///   - end: The end of the box that holds it.
    /// - Returns: The number of bytes before the first NUL, or up to `end` without one; 0 when
    ///   `start` isn't before `end`.
    public static func textLength(in bytes: [UInt8], from start: Int, to end: Int) -> Int {
        guard start < end else { return 0 }
        return (bytes[start..<end].firstIndex(of: 0) ?? end) - start
    }

    /// Reads `iloc` (versions 0, 1 and 2).
    ///
    /// - Parameters:
    ///   - bytes: The file.
    ///   - iloc: The `iloc` box.
    /// - Returns: The field sizes and each item's location, or `nil` when a field doesn't fit, a
    ///   size isn't 0, 4 or 8, an item is given twice, its data reference isn't the file itself,
    ///   its construction method is 2 or more, an extent is empty, or bytes are left in the box.
    static func locations(in bytes: [UInt8], iloc: Box) -> (LocationFormat, [Location])? {
        var reader = FieldReader(bytes: bytes, position: iloc.payloadStart, end: iloc.end)
        guard let version = reader.read(1), version <= 2, reader.read(3) != nil, let sizes = reader.read(1),
            let moreSizes = reader.read(1)
        else { return nil }
        let format = LocationFormat(
            version: version, offsetSize: sizes >> 4, lengthSize: sizes & 0xF, baseOffsetSize: moreSizes >> 4,
            indexSize: version == 0 ? 0 : moreSizes & 0xF)
        let allowed: Set<Int> = [0, 4, 8]
        guard allowed.isSuperset(of: [format.offsetSize, format.lengthSize, format.baseOffsetSize, format.indexSize]),
            let count = reader.read(version < 2 ? 2 : 4), count <= maximumEntries
        else { return nil }
        var locations: [Location] = []
        for _ in 0..<count {
            guard let id = reader.read(version < 2 ? 2 : 4), !locations.contains(where: { $0.id == id }),
                let method = version == 0 ? 0 : reader.read(2).map({ $0 & 0xF }), method <= 1,
                reader.read(2) == 0, let base = reader.read(format.baseOffsetSize), let extentCount = reader.read(2),
                extentCount <= maximumEntries
            else { return nil }
            var extents: [Extent] = []
            for _ in 0..<extentCount {
                guard reader.read(format.indexSize) != nil, let offset = reader.read(format.offsetSize),
                    let length = reader.read(format.lengthSize), length > 0, base <= Int.max - offset
                else { return nil }
                extents.append(Extent(offset: base + offset, length: length))
            }
            locations.append(Location(id: id, constructionMethod: method, baseOffset: base, extents: extents))
        }
        guard reader.position == iloc.end else { return nil }
        return (format, locations)
    }

    /// Reads big-endian fields one after another inside a box.
    public struct FieldReader {
        /// The file.
        let bytes: [UInt8]
        /// The offset of the next field.
        public var position: Int
        /// The end of the box: no field is read past it.
        let end: Int

        /// Creates a reader.
        ///
        /// - Parameters:
        ///   - bytes: The file.
        ///   - position: The offset of the first field.
        ///   - end: The end of the box.
        public init(bytes: [UInt8], position: Int, end: Int) {
            self.bytes = bytes
            self.position = position
            self.end = end
        }

        /// Reads the next field.
        ///
        /// - Parameter size: Its size in bytes, 0 to 8; 0 reads as 0 and moves nothing.
        /// - Returns: The value, or `nil` when it would pass the end of the box.
        public mutating func read(_ size: Int) -> Int? {
            guard position + size <= end, let value = HEIFLayout.integer(in: bytes, at: position, size: size) else {
                return nil
            }
            position += size
            return value
        }
    }
}

/// The HEIF part of ``CopyImageData``: what every byte of a HEIF file is (issue #132).
///
/// - Structure: every box header, `ftyp`, `meta` and the boxes inside it that only describe
///   the items (`hdlr`, `dinf`, `pitm`, `iinf`, `iref`, `iprp` with `ipma`, `iloc`).
/// - Image data: the data of every item that isn't an `Exif` or XMP (`mime`) item, joined in
///   item-ID order (each `hvc1` tile and the `grid` descriptor), then each property box in
///   `ipco` (`hvcC`, `ispe`, `colr`, `irot` and the others), byte for byte.
/// - Metadata: the data of the `Exif` and `mime` items, which ``HEIFReader`` reads and the
///   read-back checks.
///
/// Left over: any other top-level box, an unknown box inside `meta`, a name in `hdlr` or an
/// `infe` (text the reader doesn't read), and every byte of `mdat` or `idat` that no item's
/// extent covers.
enum HEIFCopyAccount {
    /// The boxes inside `meta` that only describe the items. `iprp` is accounted for apart:
    /// its `ipco` children are image data.
    static let structuralMetaBoxes: Set<String> = ["hdlr", "dinf", "pitm", "iinf", "iref", "iloc", "idat", "iprp"]

    /// The item types that are metadata, read by ``HEIFReader``.
    static let metadataItemTypes: Set<String> = ["Exif", "mime"]

    /// The account of a HEIF file, or `nil` when its layout can't be read
    /// (``HEIFLayout/init(_:)``), an item's extent is out of bounds, a file-offset extent isn't
    /// inside an `mdat`, or `iprp` has no single `ipco`.
    ///
    /// - Parameter bytes: The file's bytes.
    /// - Returns: The account, or `nil`.
    static func account(_ bytes: [UInt8]) -> CopyImageAccount? {
        guard let layout = HEIFLayout(bytes) else { return nil }
        var unaccounted = layout.itemNameByteCount + layout.topLevel.filter { !["ftyp", "meta", "mdat"].contains($0.type) }
            .reduce(0) { $0 + $1.end - $1.start }
        var properties: [Data] = []
        for child in layout.metaChildren {
            guard structuralMetaBoxes.contains(child.type) else {
                unaccounted += child.end - child.start
                continue
            }
            if child.type == "hdlr" {
                unaccounted += HEIFLayout.textLength(in: bytes, from: child.payloadStart + 24, to: child.end)
            }
            if child.type == "iprp" {
                guard let boxes = HEIFLayout.boxes(in: bytes, range: child.payloadStart..<child.end),
                    let ipco = boxes.first(where: { $0.type == "ipco" }), boxes.filter({ $0.type == "ipco" }).count == 1,
                    let items = HEIFLayout.boxes(in: bytes, range: ipco.payloadStart..<ipco.end)
                else { return nil }
                unaccounted += boxes.filter { !["ipco", "ipma"].contains($0.type) }.reduce(0) { $0 + $1.end - $1.start }
                properties += items.map { Data(bytes[$0.range]) }
            }
        }
        let types = layout.itemTypes
        var imageData: [Data] = []
        var covered: [Range<Int>] = []
        for location in layout.locations.sorted(by: { $0.id < $1.id }) {
            var data = Data()
            for extent in location.extents {
                guard let range = layout.range(of: extent, in: location) else { return nil }
                if location.constructionMethod == 0 {
                    guard layout.topLevel.contains(where: { $0.type == "mdat" && $0.payloadStart <= range.lowerBound && range.upperBound <= $0.end })
                    else { return nil }
                }
                covered.append(range)
                data.append(contentsOf: bytes[range])
            }
            if !metadataItemTypes.contains(types[location.id] ?? "") { imageData.append(data) }
        }
        let payloads = layout.topLevel.filter { $0.type == "mdat" }.map { $0.payloadStart..<$0.end }
            + (layout.itemData.map { [$0.payloadStart..<$0.end] } ?? [])
        unaccounted += payloads.reduce(0) { $0 + $1.count } - coveredCount(of: covered)
        return CopyImageAccount(imageData: imageData + properties, unaccountedByteCount: unaccounted)
    }

    /// How many bytes a set of ranges covers, each byte counted once.
    ///
    /// - Parameter ranges: The ranges.
    /// - Returns: The number of bytes in their union.
    static func coveredCount(of ranges: [Range<Int>]) -> Int {
        var count = 0
        var reached = Int.min
        for range in ranges.sorted(by: { $0.lowerBound < $1.lowerBound }) where range.upperBound > reached {
            count += range.upperBound - max(range.lowerBound, reached)
            reached = range.upperBound
        }
        return count
    }
}
