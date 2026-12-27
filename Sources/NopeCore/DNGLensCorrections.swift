import Foundation

/// Puts the camera's lens correction instructions (`OpcodeList3`) into a DNG.
///
/// Stability: stable since 1.2.
///
/// `NopeDevelop`'s `RAWDeveloper` does it (`DNGLensCorrectionLayout`): one entry in IFD0 and the
/// list directly after IFD0; the RAW image data and every other byte's meaning stay as they were.
/// ``PhotoSaver`` asks its developer when the developer conforms, the Lens Correction Instructions
/// switch is on and the list holds only known corrections. The file is read back like any other, and
/// must hold exactly the camera's list; one that fails is dropped and the DNG saved without it.
public protocol DNGLensCorrectionWriting: Sendable {
    /// The DNG with the camera's lens correction instructions.
    ///
    /// - Parameters:
    ///   - instructions: The bytes of the camera's `OpcodeList3`.
    ///   - dng: The DNG as the camera wrote it.
    /// - Returns: The same file with the instructions added, or `nil` when they can't be added safely.
    ///   Never throws: missing instructions never fail a save.
    func addingLensCorrections(_ instructions: Data, to dng: PhotoFile) -> PhotoFile?
}

/// Checks the camera's `OpcodeList3` before it is saved: it may hold only known corrections of
/// vignetting (darker corners), each exactly as long as its kind says, and nothing after them (DNG 1.7, chapter 7).
///
/// An opcode list can also hold other data, or an opcode a future system adds. A list with anything
/// else is refused whole.
///
/// A `GainMap` must hold one map for one color plane, or three maps for three. DNG also allows fewer
/// maps than planes, but the system then gives a black picture of the RAW, or one of leftover memory
/// (measured with macOS 27.3 and the iOS 27.2 Simulator, 2026-12-24).
enum DNGLensCorrections {
    /// The `OpcodeList3` tag (DNG 1.7, chapter 4).
    static let tag: UInt16 = 0xC74E
    /// The longest list allowed, in bytes: 4 MB, far more than the largest one seen from a camera.
    static let maximumByteCount = 4 * 1024 * 1024
    /// The bytes before an opcode's parameters: its ID, version, flags and the parameters' size, four
    /// each.
    private static let headerSize = 16

    /// The corrections allowed, by opcode ID (DNG 1.7, chapter 7).
    private enum Opcode: Int {
        /// Brightens the picture from its center outward, by a formula.
        case fixVignetteRadial = 3
        /// Multiplies the picture by a grid of gains.
        case gainMap = 9
    }

    /// Whether a list holds only known corrections and no other byte.
    ///
    /// - Parameter list: The bytes of an `OpcodeList3`, always big-endian.
    /// - Returns: `false` for an empty, damaged or too long list, and for one with any other opcode.
    static func isAllowed(_ list: Data) -> Bool {
        let bytes = [UInt8](list)
        guard bytes.count <= maximumByteCount, let count = number(in: bytes, at: 0), count > 0 else { return false }
        var position = 4
        for _ in 0..<count {
            guard let identifier = number(in: bytes, at: position), let opcode = Opcode(rawValue: identifier),
                let size = number(in: bytes, at: position + 12)
            else { return false }
            let start = position + headerSize
            guard size <= bytes.count - start, size == expectedSize(of: opcode, in: bytes, at: start) else { return false }
            position = start + size
        }
        return position == bytes.count
    }

    /// How long an opcode's parameters must be.
    ///
    /// - Parameters:
    ///   - opcode: The opcode.
    ///   - bytes: The list.
    ///   - start: Where its parameters start.
    /// - Returns: The size in bytes, or `nil` for a gain map cut short, too large, or without
    ///   exactly one map for each of its one or three color planes.
    private static func expectedSize(of opcode: Opcode, in bytes: [UInt8], at start: Int) -> Int? {
        switch opcode {
        case .fixVignetteRadial:
            // Five coefficients and the center's two coordinates, each a DOUBLE.
            return 7 * 8
        case .gainMap:
            // 76 bytes of area, spacing and size, then a FLOAT for each point and plane.
            // The largest product, of two such sizes and three planes, fits 64 bits.
            guard let planes = number(in: bytes, at: start + 20), let rows = number(in: bytes, at: start + 32),
                let columns = number(in: bytes, at: start + 36), let maps = number(in: bytes, at: start + 72),
                maps == planes, [1, 3].contains(planes), max(rows, columns) <= maximumByteCount
            else { return nil }
            return 76 + rows * columns * planes * 4
        }
    }

    /// A 32-bit number.
    ///
    /// - Parameters:
    ///   - bytes: The list.
    ///   - position: Where it starts.
    /// - Returns: The number, or `nil` past the end.
    private static func number(in bytes: [UInt8], at position: Int) -> Int? {
        guard position + 4 <= bytes.count else { return nil }
        return bytes[position..<position + 4].reduce(0) { $0 << 8 | Int($1) }
    }
}
