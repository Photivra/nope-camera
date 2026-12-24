import Foundation
@_spi(NopeInternals) import NopeCore

/// Where a Content Credentials box goes in a recording, and what has to move for it.
///
/// Why this exists: the C2PA library's own writer (`Builder.sign`) first writes the whole movie to
/// a temporary file of its own, in the temporary directory and not in the app's protected folder,
/// and then writes it again to the destination (c2pa-rs 0.92.9, `store_io.rs`, `save_to_stream`).
/// A recording would take three times its size, and one of the three would lack the protection
/// AGENTS.md asks for ("Photos never linger"). So the signer makes the copy itself and uses the
/// library's placeholder workflow, as it does for a DNG (``DNGManifestSlot``): one copy, once.
///
/// The box goes right after `ftyp`, where the library puts it (`bmff_io.rs`,
/// `metadata_insertion_offset`). Everything after it moves by the box's length, and so do the
/// places in the file that `stco` and `co64` list for the samples (ISO/IEC 14496-12, 8.7.5). No
/// other box of a recording that passed its allowlist holds a place in the file; a movie with a
/// box that would (`moof`, `mfra`, `sidx`, `meta` at the top, `saio`) is refused, not guessed at.
///
/// Privacy rule: this adds the box and changes nothing else. It is byte-level code, so it is
/// fuzz-tested (`MovieManifestSlotTests`), and `RecordingSaver` reads the signed file back and
/// compares it with the recording.
struct MovieManifestSlot: Equatable {
    /// Why a movie can't take the box.
    enum Failure: Error, Equatable {
        /// The boxes can't be read.
        case unreadable
        /// A box that isn't known to be free of places in the file, by type.
        case unsupportedBox(String)
        /// A sample's place wouldn't fit its 32 bits after the move.
        case tooLarge
    }

    /// The boxes a recording may have at the top (QuickTime File Format, "Movie Atoms"; `wide`
    /// keeps room for a 64-bit size). None but `moov` holds a place in the file.
    static let topLevelTypes: Set<String> = ["ftyp", "wide", "free", "skip", "mdat", "moov"]
    /// The boxes on the way to a sample table.
    static let containers: Set<String> = ["trak", "mdia", "minf", "stbl"]
    /// Boxes inside `moov` that hold places in the file, or say that some are elsewhere.
    static let unsupportedTypes: Set<String> = ["saio", "mvex"]
    /// The largest `moov` read into memory. One hour at 240 frames a second is about 0.9 million
    /// samples, at up to 20 bytes each in the sample tables.
    static let maximumMovieBox = 1 << 28

    /// The deepest the boxes on the way to a sample table may nest: `trak/mdia/minf/stbl` is 4, and
    /// the limit keeps a file of boxes inside boxes from using up the stack.
    static let maximumDepth = 8

    /// The longest `ftyp` taken, in bytes. A real one is a few dozen bytes; the limit keeps the
    /// insertion point inside the first part the signed copy is written in.
    static let maximumFileTypeBox = 1 << 12

    /// Where the box goes: the end of `ftyp`.
    let insertion: Int
    /// Where `moov` is in the recording.
    let movieBox: Range<Int>
    /// `moov` for the signed copy, the same length, with every sample's new place.
    let movedMovieBox: [UInt8]

    /// Works out the slot.
    ///
    /// - Parameters:
    ///   - length: The box's length in bytes: how far everything after `ftyp` moves.
    ///   - source: The recording.
    /// - Throws: ``Failure`` if the movie can't take the box safely.
    init(length: Int, in source: some MovieByteSource) throws(Failure) {
        var position = 0
        var insertion: Int?
        var movieBox: Range<Int>?
        while position < source.count {
            guard let header = source.bytes(in: position..<min(position + 16, source.count)),
                let box = Self.box(header[0...], left: source.count - position)
            else { throw .unreadable }
            guard Self.topLevelTypes.contains(box.type) else { throw .unsupportedBox(box.type) }
            let range = position..<position + box.size
            // `ftyp` comes first, once; so does the one `moov`.
            guard (box.type == "ftyp") == (position == 0), box.type != "moov" || movieBox == nil else { throw .unreadable }
            if box.type == "ftyp" { insertion = range.upperBound }
            if box.type == "moov" { movieBox = range }
            position = range.upperBound
        }
        // A box's length is never negative; one that isn't a length is refused, not added.
        guard length >= 0, let insertion, insertion <= Self.maximumFileTypeBox, let movieBox,
            movieBox.count <= Self.maximumMovieBox,
            var bytes = source.bytes(in: movieBox), let movie = Self.box(bytes[0...], left: bytes.count)
        else { throw .unreadable }
        try Self.move(by: length, in: movie.headerSize..<bytes.count, of: &bytes, depth: 0)
        self.insertion = insertion
        self.movieBox = movieBox
        movedMovieBox = bytes
    }

    /// Reads a part of the recording as it is in the signed copy.
    ///
    /// - Parameters:
    ///   - range: The part.
    ///   - source: The recording.
    /// - Returns: The part's bytes, with those of `moov` replaced.
    /// - Throws: ``Failure/unreadable`` when the recording no longer gives them.
    func part(_ range: Range<Int>, of source: some MovieByteSource) throws(Failure) -> [UInt8] {
        guard let bytes = source.bytes(in: range) else { throw .unreadable }
        return moved(range, bytes)
    }

    /// The part of the signed copy that a part of the recording becomes.
    ///
    /// - Parameters:
    ///   - range: Where the bytes are in the recording.
    ///   - bytes: The bytes.
    /// - Returns: The same bytes, with those of `moov` replaced.
    func moved(_ range: Range<Int>, _ bytes: [UInt8]) -> [UInt8] {
        let shared = range.clamped(to: movieBox)
        guard !shared.isEmpty else { return bytes }
        var result = bytes
        result.replaceSubrange(
            shared.lowerBound - range.lowerBound..<shared.upperBound - range.lowerBound,
            with: movedMovieBox[shared.lowerBound - movieBox.lowerBound..<shared.upperBound - movieBox.lowerBound])
        return result
    }

    /// Moves the samples' places in every sample table of a range of boxes.
    ///
    /// - Parameters:
    ///   - length: How far.
    ///   - range: The boxes, inside `bytes`.
    ///   - bytes: The `moov` box.
    ///   - depth: How many boxes inside `moov` are around the range.
    /// - Throws: ``Failure``.
    private static func move(
        by length: Int, in range: Range<Int>, of bytes: inout [UInt8], depth: Int
    ) throws(Failure) {
        guard depth <= maximumDepth else { throw .unreadable }
        var position = range.lowerBound
        while position < range.upperBound {
            guard let box = box(bytes[position..<range.upperBound], left: range.upperBound - position) else {
                throw .unreadable
            }
            let payload = position + box.headerSize..<position + box.size
            switch box.type {
            case let type where unsupportedTypes.contains(type): throw .unsupportedBox(type)
            case let type where containers.contains(type): try move(by: length, in: payload, of: &bytes, depth: depth + 1)
            case "stco": try moveOffsets(by: length, width: 4, in: payload, of: &bytes)
            case "co64": try moveOffsets(by: length, width: 8, in: payload, of: &bytes)
            default: break
            }
            position += box.size
        }
    }

    /// Moves the places one `stco` or `co64` box lists: 4 bytes of version and flags, a 32-bit
    /// count, then the places.
    ///
    /// - Parameters:
    ///   - length: How far.
    ///   - width: The size of each place: 4 or 8 bytes.
    ///   - payload: The box's contents, inside `bytes`.
    ///   - bytes: The `moov` box.
    /// - Throws: ``Failure``.
    private static func moveOffsets(
        by length: Int, width: Int, in payload: Range<Int>, of bytes: inout [UInt8]
    ) throws(Failure) {
        guard payload.count >= 8 else { throw .unreadable }
        let first = payload.lowerBound + 8
        let count = number(bytes[first - 4..<first])
        guard count <= UInt64((payload.count - 8) / width) else { throw .unreadable }
        let limit = width == 4 ? UInt64(UInt32.max) : UInt64(Int64.max)
        for start in stride(from: first, to: first + Int(count) * width, by: width) {
            let place = number(bytes[start..<start + width])
            guard UInt64(length) <= limit, place <= limit - UInt64(length) else { throw .tooLarge }
            let moved = place + UInt64(length)
            for index in 0..<width {
                bytes[start + index] = UInt8(truncatingIfNeeded: moved >> UInt64((width - 1 - index) * 8))
            }
        }
    }

    /// Reads a box's header.
    ///
    /// - Parameters:
    ///   - bytes: The bytes from the box's start: its first 16, or all there are.
    ///   - left: How many bytes are left for the box.
    /// - Returns: The type, the header's length and the box's whole length, or `nil` when the box
    ///   doesn't fit.
    private static func box(_ bytes: ArraySlice<UInt8>, left: Int) -> (type: String, headerSize: Int, size: Int)? {
        guard bytes.count >= 8 else { return nil }
        let start = bytes.startIndex
        let type = String(String.UnicodeScalarView(bytes[start + 4..<start + 8].map { Unicode.Scalar($0) }))
        var size = number(bytes[start..<start + 4])
        var headerSize = 8
        if size == 0 {
            size = UInt64(left)  // to the end
        } else if size == 1 {
            guard bytes.count >= 16 else { return nil }
            size = number(bytes[start + 8..<start + 16])
            headerSize = 16
        }
        guard size >= UInt64(headerSize), size <= UInt64(left) else { return nil }
        return (type, headerSize, Int(size))
    }

    /// A big-endian number.
    ///
    /// - Parameter bytes: Up to 8 bytes.
    /// - Returns: The number.
    private static func number(_ bytes: ArraySlice<UInt8>) -> UInt64 {
        bytes.reduce(0) { $0 << 8 | UInt64($1) }
    }
}
