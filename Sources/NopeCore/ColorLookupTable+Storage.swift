import Foundation

/// The form a picture style's table is kept in on the device: a short header and the entries as
/// 32-bit floats, so a launch reads a table by copying, not by parsing text (issue #362).
///
/// The layout, every number little-endian:
/// - the four bytes `NPLT`, then the format's version, 1, as a 32-bit integer;
/// - the size, as a 32-bit integer, in ``ColorLookupTable/sizeRange``;
/// - the domain's lower bounds, then its upper bounds, red, green and blue, as 32-bit floats;
/// - `size³` entries of red, green and blue, as 32-bit floats, red changing fastest.
///
/// The file is the app's own, but nothing in it is trusted: its length must be exactly what the
/// size says, and the table goes through ``ColorLookupTable/init(size:entries:domainMinimum:domainMaximum:title:)``'s
/// checks. The title isn't kept: a style's name is kept in the library's index.
extension ColorLookupTable {
    /// The four bytes a stored table starts with.
    static let storageMagic: [UInt8] = Array("NPLT".utf8)

    /// The stored format's version.
    static let storageVersion: UInt32 = 1

    /// The header's length in bytes: the magic, the version, the size and six floats.
    static let storageHeaderLength = 4 + 4 + 4 + 6 * 4

    /// The length of a stored table of a size, in bytes.
    ///
    /// - Parameter size: The table's size.
    /// - Returns: The header and three floats per entry.
    static func storedLength(size: Int) -> Int {
        storageHeaderLength + size * size * size * 3 * 4
    }

    /// The table in its stored form.
    var storedData: Data {
        var bytes: [UInt8] = []
        bytes.reserveCapacity(Self.storedLength(size: size))
        bytes += Self.storageMagic
        Self.append(Self.storageVersion, to: &bytes)
        Self.append(UInt32(size), to: &bytes)
        for color in [domainMinimum, domainMaximum] + entries {
            Self.append(color.red.bitPattern, to: &bytes)
            Self.append(color.green.bitPattern, to: &bytes)
            Self.append(color.blue.bitPattern, to: &bytes)
        }
        return Data(bytes)
    }

    /// The size a stored table's header gives, when the header is whole, of this format and
    /// version, and of a size the app takes.
    ///
    /// - Parameter header: At least the first ``storageHeaderLength`` bytes of the file.
    /// - Returns: The size, or `nil`.
    static func storedSize(header: Data) -> Int? {
        let bytes = [UInt8](header.prefix(storageHeaderLength))
        guard bytes.count == storageHeaderLength, Array(bytes[0..<4]) == storageMagic,
            integer(bytes, at: 4) == storageVersion
        else { return nil }
        let size = Int(integer(bytes, at: 8))
        return sizeRange.contains(size) ? size : nil
    }

    /// Reads a table in its stored form and checks it.
    ///
    /// - Parameter storedData: The file's bytes.
    /// - Throws: ``ColorLookupTableError/malformedLine(line:)`` with line 0 for a header that
    ///   isn't this format, or a length other than the size gives; the checks of
    ///   ``init(size:entries:domainMinimum:domainMaximum:title:)`` for its values.
    init(storedData: Data) throws(ColorLookupTableError) {
        guard let size = Self.storedSize(header: storedData), storedData.count == Self.storedLength(size: size)
        else { throw .malformedLine(line: 0) }
        let bytes = [UInt8](storedData)
        func color(_ index: Int) -> Color {
            let offset = Self.storageHeaderLength - 6 * 4 + index * 12
            return Color(
                red: Float(bitPattern: Self.integer(bytes, at: offset)),
                green: Float(bitPattern: Self.integer(bytes, at: offset + 4)),
                blue: Float(bitPattern: Self.integer(bytes, at: offset + 8)))
        }
        let count = size * size * size
        var entries: [Color] = []
        entries.reserveCapacity(count)
        for index in 0..<count { entries.append(color(index + 2)) }
        try self.init(size: size, entries: entries, domainMinimum: color(0), domainMaximum: color(1))
    }

    /// Appends a 32-bit integer, little-endian.
    ///
    /// - Parameters:
    ///   - value: The integer.
    ///   - bytes: The bytes to append to.
    private static func append(_ value: UInt32, to bytes: inout [UInt8]) {
        bytes += [UInt8(value & 0xFF), UInt8(value >> 8 & 0xFF), UInt8(value >> 16 & 0xFF), UInt8(value >> 24)]
    }

    /// The little-endian 32-bit integer at an offset.
    ///
    /// - Parameters:
    ///   - bytes: The bytes; the caller has checked their length.
    ///   - offset: Where the integer starts.
    /// - Returns: The integer.
    private static func integer(_ bytes: [UInt8], at offset: Int) -> UInt32 {
        UInt32(bytes[offset]) | UInt32(bytes[offset + 1]) << 8 | UInt32(bytes[offset + 2]) << 16
            | UInt32(bytes[offset + 3]) << 24
    }
}
