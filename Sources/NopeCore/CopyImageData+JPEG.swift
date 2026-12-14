import Foundation

/// The JPEG part of ``CopyImageData``: what every byte of a JPEG file is (issue #132).
///
/// Written from ITU-T T.81, annex B (markers and segments). A JPEG file is:
///
/// - the start-of-image marker, structure;
/// - its application data segments (`APP0` to `APP15`), metadata: ``JPEGReader`` reads each one
///   and the read-back checks it against the allowlist;
/// - the image data, from the first segment that isn't application data or a comment (the
///   quantization and Huffman tables, the frame header, each scan with its entropy-coded data)
///   to the end-of-image marker, inclusive.
///
/// Everything else is left over: a comment, a fill byte, an application data or comment segment
/// after the image data has started, and any byte after the end-of-image marker (where extra
/// pictures of a multi-picture file live).
///
/// Read-only and bounds-checked; the unit tests fuzz it (AGENTS.md, "Prevention first").
enum JPEGCopyAccount {
    /// The account of a JPEG file, or `nil` when it can't be walked to its end-of-image marker.
    ///
    /// - Parameter bytes: The file's bytes.
    /// - Returns: The account, or `nil` for a file without a start-of-image marker, with a
    ///   segment cut off, with something other than a marker where one must be, with more than
    ///   ``JPEGReader/maximumSegments`` segments, or without image data or an end-of-image marker.
    static func account(_ bytes: [UInt8]) -> CopyImageAccount? {
        guard bytes.count >= 4, bytes[0] == 0xFF, bytes[1] == 0xD8 else { return nil }
        var position = 2
        var unaccounted = 0
        var imageStart: Int?
        var segments = 0
        while position < bytes.count {
            segments += 1
            guard segments <= JPEGReader.maximumSegments, position + 1 < bytes.count, bytes[position] == 0xFF else {
                return nil
            }
            let marker = bytes[position + 1]
            if marker == 0xD9 {
                guard let imageStart else { return nil }
                let end = position + 2
                // Privacy: bytes after the end of the image could hold another picture.
                unaccounted += bytes.count - end
                return CopyImageAccount(imageData: [Data(bytes[imageStart..<end])], unaccountedByteCount: unaccounted)
            }
            if marker == 0xFF {
                // A fill byte (T.81 B.1.1.2): it holds nothing, but it isn't needed either.
                unaccounted += 1
                position += 1
                continue
            }
            guard position + 4 <= bytes.count else { return nil }
            let length = Int(bytes[position + 2]) << 8 | Int(bytes[position + 3])
            let end = position + 2 + length
            guard length >= 2, end <= bytes.count else { return nil }
            let isApplicationData = (0xE0...0xEF).contains(marker)
            if marker == 0xFE || (isApplicationData && imageStart != nil) {
                unaccounted += end - position
            } else if !isApplicationData, imageStart == nil {
                imageStart = position
            }
            position = marker == 0xDA ? JPEGReader.skipEntropyCodedData(bytes, from: end) : end
        }
        return nil
    }
}
