import Foundation
import NopeCore

/// Reads the color tables the app carries for its own Log preview, `.previewtable` files in
/// `App/NopeUIResources/` (issue #393).
///
/// Such a file holds the same numbers as the 65-point `.cube` file it is made from, in about an
/// eighth of the space. `scripts/build_log_preview_tables.py` makes it and describes the format: whole
/// millionths, as differences within each channel, their bytes sorted by place, compressed with raw
/// DEFLATE (RFC 1951). Only the app's own files are read this way, never one a person picks:
/// `scripts/check-security.sh` checks each against `security/allowed-preview-tables.txt`.
enum PreviewTableFile {
    /// Reads a table from the app's resources.
    ///
    /// - Parameters:
    ///   - name: The file's name, without `.previewtable`.
    ///   - size: The table's size along each axis.
    ///   - bundle: The bundle that holds it.
    /// - Returns: The table, or `nil` when the file is missing or doesn't hold a table of that size.
    static func table(named name: String, size: Int, in bundle: Bundle = .module) -> ColorLookupTable? {
        guard let url = bundle.url(forResource: name, withExtension: "previewtable"),
            let file = try? Data(contentsOf: url)
        else { return nil }
        return table(from: file, size: size)
    }

    /// Reads a table from a file's bytes.
    ///
    /// - Parameters:
    ///   - file: The bytes.
    ///   - size: The table's size along each axis.
    /// - Returns: The table, or `nil` when the bytes don't hold a table of that size.
    static func table(from file: Data, size: Int) -> ColorLookupTable? {
        let count = size * size * size
        // Foundation's `.zlib` is raw DEFLATE (`NSData.CompressionAlgorithm.zlib`).
        guard let planes = try? (file as NSData).decompressed(using: .zlib) as Data,
            planes.count == 3 * count * MemoryLayout<UInt32>.size
        else { return nil }
        let bytes = [UInt8](planes)
        let values = (0..<3).map { channel(at: $0 * count, count: count, bytes: bytes) }
        let entries = (0..<count).map {
            ColorLookupTable.Color(red: values[0][$0], green: values[1][$0], blue: values[2][$0])  // not-a-color: a table entry
        }
        return try? ColorLookupTable(size: size, entries: entries)
    }

    /// One channel's values, from 0 to 1.
    ///
    /// - Parameters:
    ///   - start: The place of the channel's first difference among those of all three.
    ///   - count: The number of values.
    ///   - bytes: The four planes of bytes, lowest first.
    /// - Returns: The values, in the table's order.
    private static func channel(at start: Int, count: Int, bytes: [UInt8]) -> [Float] {
        let plane = bytes.count / 4
        var millionths: UInt32 = 0
        return (start..<start + count).map { index in
            millionths &+= UInt32(bytes[index]) | UInt32(bytes[plane + index]) << 8
                | UInt32(bytes[2 * plane + index]) << 16 | UInt32(bytes[3 * plane + index]) << 24
            return Float(Double(millionths) / 1_000_000)
        }
    }
}
