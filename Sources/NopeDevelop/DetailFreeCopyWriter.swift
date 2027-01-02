import Foundation
import ImageIO
@_spi(NopeInternals) import NopeCore

/// Writes the copy without optional details of a saved file (issue #132;
/// docs/design/release-1.1.md, 7.4): the same picture, byte for byte, with only the details of
/// the copy's plan.
///
/// Stability: stable since 1.2.
///
/// - A HEIF or JPEG goes through ImageIO's lossless metadata copy,
///   `CGImageDestinationCopyImageSource`, which writes new metadata around the unchanged coded
///   picture ("CGImageDestinationCopyImageSource(_:_:_:_:)": "without recompressing the image
///   data"). The new metadata is built from the allowlist: the plan's property dictionary
///   (`MetadataPlan.properties(for:from:orientation:)`) from the saved file's own properties,
///   replacing everything else (`kCGImageDestinationMergeMetadata` false), with XMP excluded, and
///   GPS too unless the plan has Location on.
/// - A HEIF then has its XMP item removed (``HEIFXMPRemoval``), because the system copy keeps it.
/// - A DNG is rewritten around its unchanged image data by `DNGDetailFreeWriter`; ImageIO can't
///   write DNG.
///
/// The copy is never trusted: `PhotoSaver` reads it back, checks its image data and accounts
/// for every byte before anything is shared (AGENTS.md, "Fail closed").
///
/// What the system copy keeps and drops, measured on the iOS 27.2 Simulator and macOS 27.2
/// (2026-12-05), with files made by ``PhotoEncoder`` from `MetadataPlan` properties with every
/// detail on (location, dates with sub-seconds and time zone, camera and lens, exposure, the app
/// and system versions, name and copyright), and with Remove All Optional Details:
/// - JPEG: the `APP1` EXIF segment (734 bytes with every detail on) is replaced by one with only
///   the new metadata (100 bytes), and the GPS tags go; the `APP13` (Photoshop/IPTC) segment the
///   encoder writes is dropped; the `JFIF` and `ICC_PROFILE` segments stay; the image segments
///   (tables, frame header, restart interval, scan data) are unchanged, byte for byte.
/// - HEIF: the `Exif` item is replaced by the new metadata and every `hvc1` tile, the `grid`
///   descriptor and the item properties (`ipco`) are unchanged, byte for byte, including a
///   4032 × 3024 tiled picture; the boxes stay `ftyp`, `meta` (`hdlr`, `dinf`, `pitm`, `iinf`,
///   `iref`, `iprp`, `iloc`), `mdat`. But the XMP (`mime`) item the encoder writes for the date,
///   software, name and copyright mirrors is kept whatever the options say
///   (`kCGImageMetadataShouldExcludeXMP`, merge on or off), and on macOS ImageIO then reports
///   its date and software as properties of the copy. Hence ``HEIFXMPRemoval``. The read-back
///   accepts every ImageIO key of both copies once the XMP item is gone.
public struct DetailFreeCopyWriter: DetailFreeCopying {
    /// Creates a writer.
    public init() {}

    /// The copy without optional details of a saved file.
    ///
    /// - Parameters:
    ///   - file: The saved file, as it was added to Photos.
    ///   - plan: The plan of the copy (`ShareWithoutDetails.settings(from:)`).
    /// - Returns: The copy, unsigned and with the saved file's `PhotoFile.isProcessedByDevice`,
    ///   or `nil` when the system can't copy it or the result can't be cleaned safely.
    public func detailFreeCopy(of file: PhotoFile, plan: MetadataPlan) -> PhotoFile? {
        let copied: Data?
        switch file.format {
        case .raw:
            copied = DNGDetailFreeWriter.copy(of: file.data, plan: plan)
        case .heif:
            copied = Self.systemCopy(of: file.data, format: .heif, plan: plan).flatMap {
                HEIFXMPRemoval.removingXMP(from: [UInt8]($0))
            }
        case .jpeg:
            copied = Self.systemCopy(of: file.data, format: .jpeg, plan: plan)
        }
        return copied.map {
            PhotoFile(
                format: file.format, data: $0, isProcessedByDevice: file.isProcessedByDevice,
                isProcessedByChoice: file.isProcessedByChoice, mayMergeFrames: file.mayMergeFrames
            ).inAddedFormat(file.addedFormat)
        }
    }

    /// Copies a HEIF or JPEG with ImageIO's lossless metadata copy and the plan's metadata in
    /// place of the file's.
    ///
    /// - Parameters:
    ///   - data: The saved file.
    ///   - format: Its format, HEIF or JPEG.
    ///   - plan: The plan of the copy.
    /// - Returns: The copy, or `nil` when ImageIO can't read the file as one picture, the plan's
    ///   metadata can't be expressed, or the copy fails.
    static func systemCopy(of data: Data, format: PhotoFormat, plan: MetadataPlan) -> Data? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil), CGImageSourceGetCount(source) == 1,
            let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [String: Any],
            case let planned = plan.properties(for: format, from: properties),
            let metadata = metadata(from: planned)
        else { return nil }
        let output = NSMutableData()
        let options: [String: Any] = [
            kCGImageDestinationMetadata as String: metadata,
            // Privacy: replace, never merge, so nothing the file held survives unless the plan
            // wrote it again (AGENTS.md, "Build metadata from the allowlist").
            kCGImageDestinationMergeMetadata as String: false,
            // A location is in the plan's properties only with its switch on, which a shared copy
            // never has (`ShareWithoutDetails.settings(from:)`).
            kCGImageMetadataShouldExcludeGPS as String: planned[MetadataField.gps] == nil,
            kCGImageMetadataShouldExcludeXMP as String: true,
        ]
        let type = ImageIOReadBack.expectedType(of: format) as CFString
        guard let destination = CGImageDestinationCreateWithData(output, type, 1, nil),
            CGImageDestinationCopyImageSource(destination, source, options as CFDictionary, nil)
        else { return nil }
        return output as Data
    }

    /// The plan's property dictionary as image metadata, for the system copy.
    ///
    /// - Parameter properties: A dictionary from `MetadataPlan.properties(for:from:orientation:)`:
    ///   the top-level orientation and the `{TIFF}`, `{Exif}`, `{GPS}` and other dictionaries.
    /// - Returns: The metadata, or `nil` when a value can't be expressed as image metadata or a
    ///   top-level key other than the orientation is present (fail closed: a value that can't be
    ///   written as given is never written some other way).
    static func metadata(from properties: [String: Any]) -> CGImageMetadata? {
        let metadata = CGImageMetadataCreateMutable()
        for (name, value) in properties {
            if let dictionary = value as? [String: Any] {
                for (key, value) in dictionary
                where !CGImageMetadataSetValueMatchingImageProperty(metadata, name as CFString, key as CFString, value as CFTypeRef) {
                    return nil
                }
            } else if name != kCGImagePropertyOrientation as String
                || !CGImageMetadataSetValueMatchingImageProperty(
                    metadata, kCGImagePropertyTIFFDictionary, kCGImagePropertyTIFFOrientation, value as CFTypeRef)
            {
                return nil
            }
        }
        return metadata
    }
}

extension RAWDeveloper: DetailFreeCopying {
    /// The copy without optional details, written by ``DetailFreeCopyWriter``.
    ///
    /// - Parameters:
    ///   - file: The saved file.
    ///   - plan: The plan of the copy.
    /// - Returns: The copy, or `nil`.
    public func detailFreeCopy(of file: PhotoFile, plan: MetadataPlan) -> PhotoFile? {
        DetailFreeCopyWriter().detailFreeCopy(of: file, plan: plan)
    }
}

/// Removes the XMP item from a HEIF file that ImageIO's metadata copy wrote (issue #132).
///
/// Privacy rule (AGENTS.md, "Prevention first"): metadata is removed through system APIs, never
/// by editing bytes, and byte-level code that can't be avoided is fuzzed. This is that case:
/// `CGImageDestinationCopyImageSource` keeps a HEIF's XMP (`mime`) item whatever its options say
/// (measured; see ``DetailFreeCopyWriter``), and no other system API changes a HEIF's metadata
/// without encoding the picture again. So this pass removes the item: its `infe` entry, its
/// `iloc` entry, every `iref` reference from or to it, its `ipma` entry and its bytes. Every
/// other box is copied as it is; `mdat` is rebuilt from the remaining items' extents in `iloc`
/// order, and `iloc` is written again with the same field sizes and the new offsets. Nothing in
/// the picture's items or properties changes.
///
/// It refuses (`nil`) anything it isn't sure about: a layout `HEIFLayout` can't read, a top-level
/// box other than `ftyp`, `meta` and one `mdat`, an XMP item stored in `idat`, an extent outside
/// `mdat`, extent indexes, a reference or association table that doesn't fill its box exactly,
/// and an offset or size that doesn't fit its field. The copy is then not shared, and the share
/// step says why. Whatever it returns is read back and accounted for before it is shared.
enum HEIFXMPRemoval {
    /// The file without its XMP items.
    ///
    /// - Parameter bytes: A HEIF file.
    /// - Returns: The file without any `mime` item, the same bytes when it has none, or `nil`
    ///   when it can't be rewritten safely.
    static func removingXMP(from bytes: [UInt8]) -> Data? {
        guard let layout = HEIFLayout(bytes) else { return nil }
        let removed = Set(layout.itemEntries.filter { $0.type == "mime" }.map(\.id))
        guard !removed.isEmpty else { return Data(bytes) }
        let mdats = layout.topLevel.filter { $0.type == "mdat" }
        guard layout.topLevel.allSatisfy({ ["ftyp", "meta", "mdat"].contains($0.type) }), mdats.count == 1,
            layout.locationFormat.indexSize == 0,
            layout.locations.allSatisfy({ !removed.contains($0.id) || $0.constructionMethod == 0 })
        else { return nil }
        let kept = layout.locations.filter { !removed.contains($0.id) }
        guard let (payload, payloadOffsets) = mediaData(bytes, layout: layout, mdat: mdats[0], kept: kept) else { return nil }
        var children: [[UInt8]] = []
        var ilocBox = layout.meta
        var ilocIndex = 0
        for child in layout.metaChildren {
            switch child.type {
            case "iinf":
                children.append(itemInfo(bytes, child, layout: layout, removing: removed))
            case "iref":
                guard let iref = references(bytes, child, removing: removed) else { return nil }
                children.append(iref)
            case "iprp":
                guard let iprp = properties(bytes, child, removing: removed) else { return nil }
                children.append(iprp)
            case "iloc":
                ilocBox = child
                ilocIndex = children.count
                children.append([])
            default:
                children.append(Array(bytes[child.range]))
            }
        }
        let metaSize = 12 + children.reduce(locationsSize(layout.locationFormat, kept)) { $0 + $1.count }
        var position = 0
        var payloadStart = 0
        for box in layout.topLevel {
            switch box.type {
            case "meta": position += metaSize
            case "mdat":
                payloadStart = position + 8
                position += 8 + payload.count
            default: position += box.end - box.start
            }
        }
        // Every box written below is at most the whole file, so each 32-bit size fits once the
        // file's does.
        guard position <= Int(UInt32.max),
            let iloc = locations(
                layout, kept, header: Array(bytes[ilocBox.payloadStart..<ilocBox.payloadStart + 4]),
                newOffsets: payloadOffsets.mapValues { $0.map { $0 + payloadStart } })
        else { return nil }
        children[ilocIndex] = iloc
        var output: [UInt8] = []
        for box in layout.topLevel {
            switch box.type {
            case "meta": output += Self.box("meta", Array(bytes[box.payloadStart..<box.payloadStart + 4]) + children.flatMap { $0 })
            case "mdat": output += Self.box("mdat", payload)
            default: output += bytes[box.range]
            }
        }
        return Data(output)
    }

    /// The new `mdat` payload: the extents of the remaining items stored in the file, in `iloc`
    /// order, and where each extent starts in it.
    ///
    /// - Parameters:
    ///   - bytes: The file.
    ///   - layout: Its layout.
    ///   - mdat: The file's one `mdat` box.
    ///   - kept: The remaining items' locations.
    /// - Returns: The payload and, for each item stored in the file, the offset of each of its
    ///   extents in the payload; or `nil` when an extent isn't inside `mdat`'s payload.
    static func mediaData(
        _ bytes: [UInt8], layout: HEIFLayout, mdat: HEIFLayout.Box, kept: [HEIFLayout.Location]
    ) -> ([UInt8], [Int: [Int]])? {
        var payload: [UInt8] = []
        var offsets: [Int: [Int]] = [:]
        for location in kept where location.constructionMethod == 0 {
            var starts: [Int] = []
            for extent in location.extents {
                guard let range = layout.range(of: extent, in: location), mdat.payloadStart <= range.lowerBound,
                    range.upperBound <= mdat.end
                else { return nil }
                starts.append(payload.count)
                payload += bytes[range]
            }
            offsets[location.id] = starts
        }
        return (payload, offsets)
    }

    /// A box with a 32-bit size. The caller has checked that the size fits.
    ///
    /// - Parameters:
    ///   - type: The four-character type.
    ///   - payload: Everything after the header.
    /// - Returns: The box.
    static func box(_ type: String, _ payload: [UInt8]) -> [UInt8] {
        bigEndian(8 + payload.count, size: 4) + Array(type.utf8) + payload
    }

    /// A big-endian field holding a value known to fit.
    ///
    /// - Parameters:
    ///   - value: The value.
    ///   - size: The field's size in bytes, 0 to 8.
    /// - Returns: The bytes: the value's lowest `size` bytes.
    static func bigEndian(_ value: Int, size: Int) -> [UInt8] {
        (0..<size).map { UInt8(truncatingIfNeeded: value >> (8 * (size - 1 - $0))) }
    }

    /// A big-endian field, or `nil` when the value doesn't fit.
    ///
    /// - Parameters:
    ///   - value: The value, not negative.
    ///   - size: The field's size in bytes, 0 to 8. A field of size 0 holds only 0.
    /// - Returns: The bytes, or `nil`.
    static func field(_ value: Int, size: Int) -> [UInt8]? {
        guard size == 8 || value >> (8 * size) == 0 else { return nil }
        return bigEndian(value, size: size)
    }

    /// `iinf` without the removed items' entries, with its count lowered.
    ///
    /// - Parameters:
    ///   - bytes: The file.
    ///   - iinf: The `iinf` box, already read by `HEIFLayout`.
    ///   - layout: The file's layout, with the entries.
    ///   - removed: The IDs of the items to remove.
    /// - Returns: The new box.
    static func itemInfo(
        _ bytes: [UInt8], _ iinf: HEIFLayout.Box, layout: HEIFLayout, removing removed: Set<Int>
    ) -> [UInt8] {
        let entries = layout.itemEntries.filter { !removed.contains($0.id) }
        let count = bigEndian(entries.count, size: bytes[iinf.payloadStart] == 0 ? 2 : 4)
        return box("iinf", Array(bytes[iinf.payloadStart..<iinf.payloadStart + 4]) + count + entries.flatMap { bytes[$0.box.range] })
    }

    /// `iref` without references from or to the removed items: a reference box whose source is
    /// removed goes, and so does one left with no target.
    ///
    /// - Parameters:
    ///   - bytes: The file.
    ///   - iref: The `iref` box.
    ///   - removed: The IDs of the items to remove.
    /// - Returns: The new box, or `nil` when its version isn't 0 or 1, or a reference box
    ///   doesn't hold exactly its source, count and targets.
    static func references(_ bytes: [UInt8], _ iref: HEIFLayout.Box, removing removed: Set<Int>) -> [UInt8]? {
        guard let version = HEIFLayout.integer(in: bytes, at: iref.payloadStart, size: 1), version <= 1,
            iref.payloadStart + 4 <= iref.end,
            let references = HEIFLayout.boxes(in: bytes, range: iref.payloadStart + 4..<iref.end)
        else { return nil }
        let idSize = version == 0 ? 2 : 4
        var payload = Array(bytes[iref.payloadStart..<iref.payloadStart + 4])
        for reference in references {
            var reader = HEIFLayout.FieldReader(bytes: bytes, position: reference.payloadStart, end: reference.end)
            guard let source = reader.read(idSize), let count = reader.read(2),
                reference.end - reader.position == count * idSize
            else { return nil }
            let targets = (0..<count).compactMap { _ in reader.read(idSize) }.filter { !removed.contains($0) }
            guard !removed.contains(source), !targets.isEmpty else { continue }
            let entry = bigEndian(source, size: idSize) + bigEndian(targets.count, size: 2)
                + targets.flatMap { bigEndian($0, size: idSize) }
            payload += box(reference.type, entry)
        }
        return box("iref", payload)
    }

    /// `iprp` with its `ipma` entries for the removed items left out. `ipco` and any other box
    /// are copied as they are.
    ///
    /// - Parameters:
    ///   - bytes: The file.
    ///   - iprp: The `iprp` box.
    ///   - removed: The IDs of the items to remove.
    /// - Returns: The new box, or `nil` when an `ipma` doesn't hold exactly its entries.
    static func properties(_ bytes: [UInt8], _ iprp: HEIFLayout.Box, removing removed: Set<Int>) -> [UInt8]? {
        guard let boxes = HEIFLayout.boxes(in: bytes, range: iprp.payloadStart..<iprp.end) else { return nil }
        var payload: [UInt8] = []
        for child in boxes {
            guard child.type == "ipma" else {
                payload += bytes[child.range]
                continue
            }
            guard let entries = associations(bytes, child, removing: removed) else { return nil }
            payload += box("ipma", Array(bytes[child.payloadStart..<child.payloadStart + 4]) + bigEndian(entries.count, size: 4) + entries.flatMap { $0 })
        }
        return box("iprp", payload)
    }

    /// The entries of an `ipma` box, except the removed items'.
    ///
    /// - Parameters:
    ///   - bytes: The file.
    ///   - ipma: The `ipma` box.
    ///   - removed: The IDs of the items to remove.
    /// - Returns: Each remaining entry's bytes, or `nil` when the entries don't fill the box
    ///   exactly.
    static func associations(_ bytes: [UInt8], _ ipma: HEIFLayout.Box, removing removed: Set<Int>) -> [[UInt8]]? {
        var reader = HEIFLayout.FieldReader(bytes: bytes, position: ipma.payloadStart, end: ipma.end)
        guard let version = reader.read(1), let flags = reader.read(3), let count = reader.read(4) else { return nil }
        let idSize = version < 1 ? 2 : 4
        let associationSize = flags & 1 == 1 ? 2 : 1
        var entries: [[UInt8]] = []
        var read = 0
        while read < count {
            let start = reader.position
            guard let id = reader.read(idSize), let associations = reader.read(1),
                associations * associationSize <= ipma.end - reader.position
            else { return nil }
            reader.position += associations * associationSize
            if !removed.contains(id) { entries.append(Array(bytes[start..<reader.position])) }
            read += 1
        }
        guard reader.position == ipma.end else { return nil }
        return entries
    }

    /// The size of the rewritten `iloc` box, which depends only on its field sizes and the
    /// remaining items, not on the offsets.
    ///
    /// - Parameters:
    ///   - format: The field sizes.
    ///   - kept: The remaining items' locations.
    /// - Returns: The size in bytes.
    static func locationsSize(_ format: HEIFLayout.LocationFormat, _ kept: [HEIFLayout.Location]) -> Int {
        let idSize = format.version < 2 ? 2 : 4
        let entryHeader = idSize + (format.version == 0 ? 0 : 2) + 2 + format.baseOffsetSize + 2
        let extentSize = format.offsetSize + format.lengthSize
        return 8 + 4 + 2 + idSize + kept.reduce(0) { $0 + entryHeader + $1.extents.count * extentSize }
    }

    /// The rewritten `iloc` box: the same field sizes, the remaining items in order, the new
    /// offsets of the items in `mdat`, and the `idat` items' offsets unchanged.
    ///
    /// - Parameters:
    ///   - layout: The file's layout.
    ///   - kept: The remaining items' locations.
    ///   - header: The original box's version and flags.
    ///   - newOffsets: For each item in `mdat`, the new file offset of each extent.
    /// - Returns: The box, or `nil` when an offset doesn't fit its field.
    static func locations(
        _ layout: HEIFLayout, _ kept: [HEIFLayout.Location], header: [UInt8], newOffsets: [Int: [Int]]
    ) -> [UInt8]? {
        let format = layout.locationFormat
        let idSize = format.version < 2 ? 2 : 4
        var payload = header + [UInt8(format.offsetSize << 4 | format.lengthSize), UInt8(format.baseOffsetSize << 4)]
            + bigEndian(kept.count, size: idSize)
        for location in kept {
            let offsets = newOffsets[location.id] ?? location.extents.map(\.offset)
            // An item in `idat` keeps its base; an item in the file gets its first extent's
            // offset as its base where the box has base offsets, and offsets from the file's
            // start where it hasn't.
            let itemBase =
                location.constructionMethod == 1 ? location.baseOffset : format.baseOffsetSize > 0 ? offsets.first ?? 0 : 0
            // The base always fits: an `idat` item's is the one read from this field, a file
            // item's is 0 without base offsets and otherwise an offset in a file whose size fits
            // 32 bits.
            payload += bigEndian(location.id, size: idSize) + (format.version == 0 ? [] : [0, UInt8(location.constructionMethod)])
                + [0, 0] + bigEndian(itemBase, size: format.baseOffsetSize) + bigEndian(location.extents.count, size: 2)
            for (extent, offset) in zip(location.extents, offsets) {
                guard let offsetField = field(offset - itemBase, size: format.offsetSize) else { return nil }
                payload += offsetField + bigEndian(extent.length, size: format.lengthSize)
            }
        }
        return box("iloc", payload)
    }
}
