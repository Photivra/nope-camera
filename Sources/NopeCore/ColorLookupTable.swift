import Foundation

/// A three-dimensional color lookup table: for each of `size × size × size` evenly spaced input
/// colors, the output color (issue #350, decision 203).
///
/// Stability: stable since 1.2.
///
/// An app gives one to the viewfinder to change how the live picture looks, for example a red
/// view for night use; there it changes only what is drawn on the screen, and captures, RAW files
/// and developed copies are not affected by it. An app may also give one to the developer as
/// part of its ``CopyLook``, which applies it to the HEIF and JPEG copies only (decision 208).
///
/// Make a table in code with ``init(size:entries:domainMinimum:domainMaximum:title:)``, or read
/// one from a `.cube` file with ``init(cubeFile:)``. Either way the table is checked: the size is
/// in ``sizeRange``, the entry count matches it, every number is finite and within the range of
/// a 32-bit float, and each lower bound of the input domain is below its upper bound. A table
/// that exists is always valid.
///
/// ```swift
/// // A 2 × 2 × 2 table that swaps red and blue.
/// var entries: [ColorLookupTable.Color] = []
/// for blue in 0...1 { for green in 0...1 { for red in 0...1 {
///     entries.append(.init(red: Float(blue), green: Float(green), blue: Float(red)))
/// } } }
/// let swap = try ColorLookupTable(size: 2, entries: entries)
/// ```
///
/// The entries are in the `.cube` order: red changes fastest, then green, then blue (Cube LUT
/// Specification 1.0, Adobe, 2013, section 7.2). A color between the samples is found by
/// tetrahedral interpolation, which that specification recommends (section 8).
public struct ColorLookupTable: Sendable, Equatable {
    /// One color of a table: red, green and blue, each a 32-bit float.
    ///
    /// The values are not limited to 0 to 1: the `.cube` format allows any value within the range
    /// of a 32-bit float (Cube LUT Specification 1.0, section 5.7, note). A display shows values
    /// outside 0 to 1 clipped.
    public struct Color: Sendable, Equatable, Hashable {
        /// The red component.
        public var red: Float
        /// The green component.
        public var green: Float
        /// The blue component.
        public var blue: Float

        /// Creates a color.
        ///
        /// - Parameters:
        ///   - red: The red component.
        ///   - green: The green component.
        ///   - blue: The blue component.
        public init(red: Float, green: Float, blue: Float) {
            self.red = red
            self.green = green
            self.blue = blue
        }

        /// Whether all three components are finite and within ``ColorLookupTable/valueLimit``.
        var isAllowed: Bool {
            ColorLookupTable.isAllowed(Double(red)) && ColorLookupTable.isAllowed(Double(green))
                && ColorLookupTable.isAllowed(Double(blue))
        }
    }

    /// The sizes a table may have: 2 to 65 samples along each axis.
    ///
    /// The `.cube` format allows 2 to 256 (Cube LUT Specification 1.0, section 7.1), and notes
    /// that some readers lack the memory for 256: such a table holds 16.7 million entries. The
    /// limit here is set by need and by memory:
    /// - Core Image's color cube filters, which the viewfinder uses, accept at most 128
    ///   (`CIColorCubeWithColorSpace`'s `inputCubeDimension` attribute, `CIAttributeMax`, read
    ///   from macOS 27.3; **assumption:** the same on iOS).
    /// - 65 is the largest of the sizes look-making tools commonly export (17, 33 and 65;
    ///   **assumption**, not a survey), and it keeps one table under 3.3 MB of entries
    ///   (65³ × 12 bytes), and its Core Image copy under 4.4 MB.
    public static let sizeRange = 2...65

    /// The largest magnitude a number may have, 1e37, the range the format allows
    /// (Cube LUT Specification 1.0, section 5.4).
    public static let valueLimit = 1e37

    /// The number of samples along each axis, in ``sizeRange``.
    public let size: Int

    /// The output colors, `size × size × size` of them, red changing fastest.
    public let entries: [Color]

    /// The lower bound of the input domain for each component; 0, 0, 0 unless the table says
    /// otherwise. The first sample of each axis is at this value.
    public let domainMinimum: Color

    /// The upper bound of the input domain for each component; 1, 1, 1 unless the table says
    /// otherwise. The last sample of each axis is at this value.
    public let domainMaximum: Color

    /// The table's title, or `nil` when it has none. From a `.cube` file it is the `TITLE`
    /// keyword's text: well-formed UTF-8 with no control characters, at most 250 bytes.
    public let title: String?

    /// The default input domain's lower bound, 0, 0, 0 (Cube LUT Specification 1.0, section 5.6).
    public static let defaultDomainMinimum = Color(red: 0, green: 0, blue: 0)

    /// The default input domain's upper bound, 1, 1, 1 (Cube LUT Specification 1.0, section 5.6).
    public static let defaultDomainMaximum = Color(red: 1, green: 1, blue: 1)

    /// Creates a table from its entries, and checks it.
    ///
    /// - Parameters:
    ///   - size: The number of samples along each axis, in ``sizeRange``.
    ///   - entries: `size × size × size` output colors, red changing fastest, then green, then
    ///     blue.
    ///   - domainMinimum: The lower bound of the input domain for each component.
    ///   - domainMaximum: The upper bound of the input domain for each component; each must be
    ///     above its lower bound.
    ///   - title: An optional title.
    /// - Throws: ``ColorLookupTableError/sizeOutOfRange(size:)`` for a size outside
    ///   ``sizeRange``; ``ColorLookupTableError/wrongEntryCount(expected:found:)`` when the
    ///   entries don't number `size³`; ``ColorLookupTableError/invalidEntry(index:)`` for the
    ///   first entry with a value that isn't finite or exceeds ``valueLimit``;
    ///   ``ColorLookupTableError/invalidDomain`` for a bound that isn't finite or a lower bound
    ///   that isn't below its upper bound.
    public init(
        size: Int, entries: [Color], domainMinimum: Color = Self.defaultDomainMinimum,
        domainMaximum: Color = Self.defaultDomainMaximum, title: String? = nil
    ) throws(ColorLookupTableError) {
        guard Self.sizeRange.contains(size) else { throw .sizeOutOfRange(size: size) }
        let expected = size * size * size
        guard entries.count == expected else { throw .wrongEntryCount(expected: expected, found: entries.count) }
        if let index = entries.firstIndex(where: { !$0.isAllowed }) { throw .invalidEntry(index: index) }
        guard Self.isValidDomain(minimum: domainMinimum, maximum: domainMaximum) else { throw .invalidDomain }
        self.size = size
        self.entries = entries
        self.domainMinimum = domainMinimum
        self.domainMaximum = domainMaximum
        self.title = title
    }

    /// Reads a three-dimensional table from the bytes of a `.cube` file.
    ///
    /// Use it for a file the person chose: every limit of ``CubeFile/init(data:)`` applies, and
    /// nothing in the file is trusted. A file with a one-dimensional table is valid `.cube`, but
    /// isn't a table of this type; it is refused with
    /// ``ColorLookupTableError/oneDimensionalTable(size:)``. To read either kind, use
    /// ``CubeFile``.
    ///
    /// - Parameter data: The file's bytes.
    /// - Throws: Every error ``CubeFile/init(data:)`` throws, and
    ///   ``ColorLookupTableError/oneDimensionalTable(size:)`` for a valid one-dimensional file.
    public init(cubeFile data: Data) throws(ColorLookupTableError) {
        switch try CubeFile(data: data) {
        case .threeDimensional(let table): self = table
        case .oneDimensional(let table): throw .oneDimensionalTable(size: table.size)
        }
    }

    /// Whether a number may be in a table: finite, and at most ``valueLimit`` in magnitude.
    ///
    /// - Parameter value: The number.
    /// - Returns: Whether it is allowed.
    static func isAllowed(_ value: Double) -> Bool {
        value.isFinite && abs(value) <= valueLimit
    }

    /// Whether an input domain is valid: every bound allowed, and each lower bound below its
    /// upper bound (Cube LUT Specification 1.0, section 5.6).
    ///
    /// - Parameters:
    ///   - minimum: The lower bounds.
    ///   - maximum: The upper bounds.
    /// - Returns: Whether the domain is valid.
    static func isValidDomain(minimum: Color, maximum: Color) -> Bool {
        minimum.isAllowed && maximum.isAllowed && minimum.red < maximum.red && minimum.green < maximum.green
            && minimum.blue < maximum.blue
    }

    /// Whether the input domain is the default, 0 to 1 for every component.
    public var hasDefaultDomain: Bool {
        domainMinimum == Self.defaultDomainMinimum && domainMaximum == Self.defaultDomainMaximum
    }

    /// The entry at a sample.
    ///
    /// - Parameters:
    ///   - red: The red index, 0 to `size - 1`.
    ///   - green: The green index, 0 to `size - 1`.
    ///   - blue: The blue index, 0 to `size - 1`.
    /// - Returns: The output color stored for that sample. An index outside 0 to `size - 1` is
    ///   a programming error and stops the program.
    public func entry(red: Int, green: Int, blue: Int) -> Color {
        precondition((0..<size).contains(red) && (0..<size).contains(green) && (0..<size).contains(blue))
        return entries[red + size * green + size * size * blue]
    }

    /// The output color for an input color, interpolated tetrahedrally between the samples
    /// around it (Cube LUT Specification 1.0, section 8).
    ///
    /// An input outside the domain is first clamped to it; the specification defines only
    /// inputs within the domain.
    ///
    /// - Parameter input: The input color, in the table's input encoding.
    /// - Returns: The output color.
    public func color(for input: Color) -> Color {
        let red = Self.position(input.red, from: domainMinimum.red, to: domainMaximum.red, size: size)
        let green = Self.position(input.green, from: domainMinimum.green, to: domainMaximum.green, size: size)
        let blue = Self.position(input.blue, from: domainMinimum.blue, to: domainMaximum.blue, size: size)
        let corner = { (dr: Int, dg: Int, db: Int) -> SIMD3<Double> in
            let color = self.entry(red: red.index + dr, green: green.index + dg, blue: blue.index + db)
            return SIMD3(Double(color.red), Double(color.green), Double(color.blue))
        }
        let result = Self.tetrahedral(red.fraction, green.fraction, blue.fraction, corner: corner)
        return Color(red: Float(result.x), green: Float(result.y), blue: Float(result.z))
    }

    /// Where an input component falls among the samples of its axis.
    ///
    /// - Parameters:
    ///   - value: The input component.
    ///   - minimum: The domain's lower bound for the component.
    ///   - maximum: The domain's upper bound for the component.
    ///   - size: The number of samples along the axis.
    /// - Returns: The index of the sample at or below the value, at most `size - 2`, and the
    ///   fraction of the way to the next sample, 0 to 1.
    static func position(_ value: Float, from minimum: Float, to maximum: Float, size: Int) -> (index: Int, fraction: Double)
    {
        let unit = (Double(value) - Double(minimum)) / (Double(maximum) - Double(minimum))
        // A NaN input reads as the domain's lower bound.
        let clamped = unit.isNaN ? 0 : min(max(unit, 0), 1)
        let scaled = clamped * Double(size - 1)
        let index = min(Int(scaled), size - 2)
        return (index, scaled - Double(index))
    }

    /// Tetrahedral interpolation inside one cell of the table: the cell is cut into six
    /// tetrahedra along its diagonal from (0, 0, 0) to (1, 1, 1), and the point is weighted
    /// between the four corners of the one that holds it.
    ///
    /// - Parameters:
    ///   - red: The red fraction within the cell, 0 to 1.
    ///   - green: The green fraction within the cell, 0 to 1.
    ///   - blue: The blue fraction within the cell, 0 to 1.
    ///   - corner: The output at a corner of the cell, each offset 0 or 1.
    /// - Returns: The interpolated output.
    static func tetrahedral(
        _ red: Double, _ green: Double, _ blue: Double, corner: (Int, Int, Int) -> SIMD3<Double>
    ) -> SIMD3<Double> {
        let origin = corner(0, 0, 0), far = corner(1, 1, 1)
        if red >= green {
            if green >= blue {
                let a = corner(1, 0, 0), b = corner(1, 1, 0)
                return origin + red * (a - origin) + green * (b - a) + blue * (far - b)
            }
            if red >= blue {
                let a = corner(1, 0, 0), b = corner(1, 0, 1)
                return origin + red * (a - origin) + blue * (b - a) + green * (far - b)
            }
            let a = corner(0, 0, 1), b = corner(1, 0, 1)
            return origin + blue * (a - origin) + red * (b - a) + green * (far - b)
        }
        if blue >= green {
            let a = corner(0, 0, 1), b = corner(0, 1, 1)
            return origin + blue * (a - origin) + green * (b - a) + red * (far - b)
        }
        if blue >= red {
            let a = corner(0, 1, 0), b = corner(0, 1, 1)
            return origin + green * (a - origin) + blue * (b - a) + red * (far - b)
        }
        let a = corner(0, 1, 0), b = corner(1, 1, 0)
        return origin + green * (a - origin) + red * (b - a) + blue * (far - b)
    }
}

/// The table in the layout Core Image's color cube filters take, for every module that draws
/// through it (the viewfinder's table mode and the developer's copies).
extension ColorLookupTable {
    /// The table's outputs at its own sample count, over inputs from 0 to 1, red changing
    /// fastest, then green, then blue.
    ///
    /// For a table with the default domain these are its entries. A table with another domain is
    /// sampled over 0 to 1 at its own size (``color(for:)``, which clamps an input outside the
    /// domain to it), because Core Image's cube reads inputs from 0 to 1.
    public var unitDomainEntries: [Color] {
        guard !hasDefaultDomain else { return entries }
        let last = Float(size - 1)
        var colors: [Color] = []
        colors.reserveCapacity(entries.count)
        for blue in 0..<size {
            for green in 0..<size {
                for red in 0..<size {
                    colors.append(color(for: Color(red: Float(red) / last, green: Float(green) / last, blue: Float(blue) / last)))
                }
            }
        }
        return colors
    }

    /// ``unitDomainEntries`` as 32-bit float RGBA texels with alpha 1, red changing fastest:
    /// `size³ × 16` bytes.
    ///
    /// This is the `cubeData` of Core Image's `CIColorCube` and `CIColorCubeWithColorSpace`
    /// ("an array of texel values in 32-bit floating-point RGBA linear premultiplied format",
    /// "the R component varies fastest, followed by G, then B"; `CIFilterBuiltins.h`), which is
    /// the `.cube` order, so the entries are copied in order. The floats are little-endian, the
    /// byte order of every device that runs iOS 26.
    public var cubeData: Data {
        let colors = unitDomainEntries
        // Collected as bytes and copied once: appending four-byte arrays to the data took six times
        // as long for a 65-point table (issue #405).
        var bytes: [UInt8] = []
        bytes.reserveCapacity(colors.count * Self.texelByteCount)
        for color in colors {
            Self.appendLittleEndian(color.red, to: &bytes)
            Self.appendLittleEndian(color.green, to: &bytes)
            Self.appendLittleEndian(color.blue, to: &bytes)
            Self.appendLittleEndian(1, to: &bytes)
        }
        return Data(bytes)
    }

    /// The bytes of one texel of ``cubeData``: four 32-bit floats.
    public static let texelByteCount = 16

    /// Appends the four bytes of a 32-bit float, low byte first.
    ///
    /// - Parameters:
    ///   - value: The value.
    ///   - bytes: The bytes to append to.
    static func appendLittleEndian(_ value: Float, to bytes: inout [UInt8]) {
        let bits = value.bitPattern
        bytes.append(UInt8(truncatingIfNeeded: bits))
        bytes.append(UInt8(truncatingIfNeeded: bits >> 8))
        bytes.append(UInt8(truncatingIfNeeded: bits >> 16))
        bytes.append(UInt8(truncatingIfNeeded: bits >> 24))
    }
}

/// A one-dimensional color lookup table read from a `.cube` file: three curves, one each for
/// red, green and blue, of `size` samples each (Cube LUT Specification 1.0, section 6).
///
/// Stability: stable since 1.2.
///
/// The viewfinder doesn't take this kind; ``ColorLookupTable`` is the one it uses. It is read
/// and checked here so that a later version can convert it, and so that a file of this kind is
/// told apart from a malformed one.
public struct OneDimensionalColorLookupTable: Sendable, Equatable {
    /// The sizes a table may have: 2 to 65,536 samples, the `.cube` format's own range (Cube LUT
    /// Specification 1.0, section 6.1). The largest holds 786 KB of entries (65,536 × 12 bytes),
    /// so the format's limit is kept.
    public static let sizeRange = 2...65_536

    /// The number of samples of each curve, in ``sizeRange``.
    public let size: Int

    /// The samples, first to last: each holds the red, green and blue curves' outputs at that
    /// sample.
    public let entries: [ColorLookupTable.Color]

    /// The lower bound of each curve's input domain.
    public let domainMinimum: ColorLookupTable.Color

    /// The upper bound of each curve's input domain.
    public let domainMaximum: ColorLookupTable.Color

    /// The table's title, or `nil` when it has none.
    public let title: String?

    /// Creates a checked table. Only ``CubeFile/init(data:)`` makes one, after it has checked
    /// every value.
    ///
    /// - Parameters:
    ///   - size: The number of samples.
    ///   - entries: The samples.
    ///   - domainMinimum: The lower bounds.
    ///   - domainMaximum: The upper bounds.
    ///   - title: The title.
    init(
        size: Int, entries: [ColorLookupTable.Color], domainMinimum: ColorLookupTable.Color,
        domainMaximum: ColorLookupTable.Color, title: String?
    ) {
        self.size = size
        self.entries = entries
        self.domainMinimum = domainMinimum
        self.domainMaximum = domainMaximum
        self.title = title
    }
}

/// Why a color lookup table or a `.cube` file was refused.
///
/// Stability: stable since 1.2.
///
/// Each case says what was wrong, and for a file, on which line (counted from 1), for a
/// developer's log. An interface shows one plain message for all of them, such as "This file
/// can't be used as a color table.", without the line or the case: a file is the person's own
/// and its details stay out of the interface (AGENTS.md, "Security checks").
public enum ColorLookupTableError: Error, Equatable, Sendable {
    /// The file is larger than ``CubeFile/maximumFileSize``. Nothing of it was read.
    case fileTooLarge(byteCount: Int)
    /// A line is longer than ``CubeFile/maximumLineLength`` bytes.
    case lineTooLong(line: Int)
    /// A line holds a byte other than printable ASCII (0x20 to 0x7E) or a tab, such as a
    /// carriage return that isn't followed by a newline, a control byte, a non-ASCII character
    /// outside a comment or title, or a title that isn't well-formed UTF-8.
    case invalidCharacter(line: Int)
    /// A line isn't a valid keyword line, comment or line of table data: a wrong number of
    /// values, a number that isn't written as the format allows, or a `TITLE` that isn't quoted.
    case malformedLine(line: Int)
    /// A number is not finite or exceeds ``ColorLookupTable/valueLimit`` in magnitude.
    case numberOutOfRange(line: Int)
    /// A keyword the `.cube` format doesn't define, such as another application's extension, or
    /// DaVinci Resolve's `LUT_3D_INPUT_RANGE` with a range other than 0 to 1.
    case unsupportedKeyword(line: Int)
    /// A keyword appears a second time; each may appear at most once.
    case repeatedKeyword(line: Int)
    /// A keyword appears after table data; all keywords come first.
    case keywordAfterTableData(line: Int)
    /// The file declares both a one-dimensional and a three-dimensional table, which only
    /// ``ShapedCubeFile`` reads, and only with the one-dimensional size first.
    case conflictingTableKinds(line: Int)
    /// Table data appears before the table's size is declared.
    case tableDataBeforeSize(line: Int)
    /// The file has no `LUT_1D_SIZE` or `LUT_3D_SIZE` keyword.
    case missingSize
    /// The size is outside the allowed range: ``ColorLookupTable/sizeRange`` for a
    /// three-dimensional table, ``OneDimensionalColorLookupTable/sizeRange`` for a
    /// one-dimensional one.
    case sizeOutOfRange(size: Int)
    /// A lower bound of the input domain or range is not below its upper bound, a bound isn't
    /// allowed, a range is given for a table the file doesn't have, or both a domain and a range
    /// are given.
    case invalidDomain
    /// The file has more lines of table data than its size declares; the first extra one is at
    /// `line`.
    case tooManyEntries(line: Int)
    /// The number of entries doesn't match the size.
    case wrongEntryCount(expected: Int, found: Int)
    /// An entry given in code has a value that isn't finite or exceeds
    /// ``ColorLookupTable/valueLimit``; `index` is its place in the entries.
    case invalidEntry(index: Int)
    /// The file is a valid one-dimensional table, which ``ColorLookupTable`` doesn't take. Read
    /// it with ``CubeFile`` instead.
    case oneDimensionalTable(size: Int)
}

/// A `.cube` file, read and checked: a three-dimensional or a one-dimensional table.
///
/// Stability: stable since 1.2.
///
/// The reader follows the Cube LUT Specification 1.0 (Adobe, 2013) and fails closed: anything
/// the specification doesn't allow is refused with a ``ColorLookupTableError``, and nothing is
/// guessed. It needs Foundation only and makes no file access of its own: the caller passes the
/// bytes.
///
/// **Limits.** A file the person chose can't use more memory or time than these allow:
/// - the file is at most ``maximumFileSize`` bytes, checked before anything is read;
/// - each line is at most ``maximumLineLength`` bytes;
/// - a three-dimensional size is within ``ColorLookupTable/sizeRange``, and a one-dimensional
///   size within ``OneDimensionalColorLookupTable/sizeRange``; the entries are allocated only
///   after the size is checked, and never beyond it;
/// - every number is finite and at most ``ColorLookupTable/valueLimit`` in magnitude.
///
/// **Format.** As the specification says:
/// - Lines are separated by newlines. A carriage return directly before a newline is accepted,
///   as the specification's own sample reader does (Annex B), though section 5.3 says such files
///   aren't valid; a carriage return anywhere else is refused.
/// - A line is a keyword with its values, a comment, or table data (section 5.3). Lines of only
///   spaces and tabs are read as empty.
/// - A comment starts with `#` in the first column (section 5.8).
/// - The keywords are `TITLE`, `DOMAIN_MIN`, `DOMAIN_MAX`, `LUT_1D_SIZE` and `LUT_3D_SIZE`
///   (sections 5.6, 6.2 and 7.2). Each appears at most once, all before the table data
///   (section 5.5). Any other keyword is refused: the specification defines no others, and its
///   sample reader refuses them (Annex B, `UnknownOrRepeatedKeyword`).
/// - Numbers are decimal, with an optional sign, an integer part, a fractional part or both,
///   and an optional exponent (section 5.4). `nan`, `inf` and hexadecimal are refused.
/// - Only printable ASCII and tabs are allowed (section 4), with three exceptions found in
///   ordinary downloaded files: a comment may hold characters beyond ASCII, as in a `©` sign,
///   because it is never read; a title may hold well-formed UTF-8, as in an accented letter;
///   and a UTF-8 byte order mark at the very start is skipped. Control bytes are refused
///   everywhere.
/// - DaVinci Resolve's `LUT_3D_INPUT_RANGE` is accepted only as `0 1`, the default domain, in
///   a three-dimensional table without `DOMAIN_MIN` or `DOMAIN_MAX`; any other range is
///   refused. ``ShapedCubeFile`` reads the other files Resolve describes.
public enum CubeFile: Sendable, Equatable {
    /// A three-dimensional table.
    case threeDimensional(ColorLookupTable)
    /// A one-dimensional table, three curves.
    case oneDimensional(OneDimensionalColorLookupTable)

    /// The largest file read: 16 MiB.
    ///
    /// A 65 × 65 × 65 table has 274,625 lines of data. At the usual six decimals a line is
    /// about 26 bytes (**assumption**, from the format's samples), about 7 MB in all; 16 MiB
    /// leaves room for longer numbers while keeping the file's copy in memory bounded.
    public static let maximumFileSize = 16 * 1024 * 1024

    /// The longest line, in bytes, without its newline: 250, the specification's own limit
    /// (section 5.3).
    public static let maximumLineLength = 250

    /// The longest size number read, in digits. Nine digits can't overflow `Int`; any size
    /// that long is out of range anyway.
    static let maximumSizeDigits = 9

    /// Reads and checks a `.cube` file.
    ///
    /// - Parameter data: The file's bytes.
    /// - Throws: A ``ColorLookupTableError`` for the first problem found; nothing of the file is
    ///   kept.
    public init(data: Data) throws(ColorLookupTableError) {
        switch try CubeReader.read(data, grammar: .specification) {
        case .cube(let table, shaper: _): self = .threeDimensional(table)
        case .curves(let table): self = .oneDimensional(table)
        }
    }

    /// The newline byte, 0x0A.
    static let newline = UInt8(ascii: "\n")

    /// The carriage return byte, 0x0D.
    static let carriageReturn = UInt8(ascii: "\r")

    /// The UTF-8 byte order mark, EF BB BF.
    static let byteOrderMark: [UInt8] = [0xEF, 0xBB, 0xBF]
}

/// The state of a `.cube` file being read, one line at a time.
struct CubeReader {
    /// Which files are read.
    enum Grammar {
        /// The Cube LUT Specification 1.0's, one table a file (``CubeFile``).
        case specification
        /// That one's, and DaVinci Resolve's: a one-dimensional table before a three-dimensional
        /// one, and input ranges (``ShapedCubeFile``).
        case shaped
    }

    /// Which files are read.
    private let grammar: Grammar
    /// The keywords read so far.
    private var seen: Set<String> = []
    /// The title, if any.
    private var title: String?
    /// The input domain's lower bounds.
    private var domainMinimum = ColorLookupTable.defaultDomainMinimum
    /// The input domain's upper bounds.
    private var domainMaximum = ColorLookupTable.defaultDomainMaximum
    /// The declared size of the one-dimensional table, if any.
    private var curveSize: Int?
    /// The declared size of the three-dimensional table, if any.
    private var cubeSize: Int?
    /// The entries read so far: the one-dimensional table's, then the three-dimensional one's.
    private var entries: [ColorLookupTable.Color] = []
    /// The number of entries the sizes declare.
    private var expectedCount = 0
    /// The one-dimensional table's input range, if the file gives one.
    private var curveRange: InputRange?
    /// The three-dimensional table's input range, if the file gives one. In a file of the
    /// specification's grammar it is always 0 to 1.
    private var cubeRange: InputRange?

    /// The lower and upper bound of every component of a table's input.
    typealias InputRange = (minimum: ColorLookupTable.Color, maximum: ColorLookupTable.Color)

    /// Creates a reader that has read nothing.
    ///
    /// - Parameter grammar: Which files are read.
    init(grammar: Grammar) {
        self.grammar = grammar
    }

    /// Reads and checks a whole file: its size before anything else, then line by line.
    ///
    /// - Parameters:
    ///   - data: The file's bytes.
    ///   - grammar: Which files are read.
    /// - Returns: The file's tables. With the specification's grammar there is never a shaper.
    /// - Throws: A ``ColorLookupTableError`` for the first problem found.
    static func read(_ data: Data, grammar: Grammar) throws(ColorLookupTableError) -> ShapedCubeFile {
        guard data.count <= CubeFile.maximumFileSize else { throw .fileTooLarge(byteCount: data.count) }
        var reader = CubeReader(grammar: grammar)
        var lineNumber = 0
        var lineStart = data.startIndex
        // A UTF-8 byte order mark, which some editors write at the start, is skipped.
        if data.starts(with: CubeFile.byteOrderMark) {
            lineStart = data.index(lineStart, offsetBy: CubeFile.byteOrderMark.count)
        }
        while lineStart < data.endIndex {
            lineNumber += 1
            let newline = data[lineStart...].firstIndex(of: CubeFile.newline) ?? data.endIndex
            var line = data[lineStart..<newline]
            if line.last == CubeFile.carriageReturn, newline < data.endIndex { line = line.dropLast() }
            try reader.read(Array(line.prefix(CubeFile.maximumLineLength + 1)), number: lineNumber)
            lineStart = newline < data.endIndex ? data.index(after: newline) : data.endIndex
        }
        return try reader.finish()
    }

    /// The keyword of a title.
    static let titleKeyword = "TITLE"
    /// The keyword of the domain's lower bounds.
    static let domainMinimumKeyword = "DOMAIN_MIN"
    /// The keyword of the domain's upper bounds.
    static let domainMaximumKeyword = "DOMAIN_MAX"
    /// The keyword of a one-dimensional table's size.
    static let oneDimensionalKeyword = "LUT_1D_SIZE"
    /// The keyword of a three-dimensional table's size.
    static let threeDimensionalKeyword = "LUT_3D_SIZE"
    /// DaVinci Resolve's keyword of a three-dimensional table's input range: two numbers, the
    /// lower and upper bound of every component. In the specification's grammar it is accepted
    /// only as 0 to 1, the default domain.
    static let inputRangeKeyword = "LUT_3D_INPUT_RANGE"
    /// DaVinci Resolve's keyword of a one-dimensional table's input range; read only in the
    /// shaped grammar.
    static let curveRangeKeyword = "LUT_1D_INPUT_RANGE"

    /// Reads one line.
    ///
    /// - Parameters:
    ///   - line: The line's bytes without its newline, cut one byte past the longest allowed
    ///     line so a longer one is still refused.
    ///   - number: The line's number, from 1.
    /// - Throws: A ``ColorLookupTableError`` for a line that isn't allowed.
    mutating func read(_ line: [UInt8], number: Int) throws(ColorLookupTableError) {
        guard line.count <= CubeFile.maximumLineLength else { throw .lineTooLong(line: number) }
        // Control bytes are refused on every line. Characters beyond ASCII are allowed only
        // where text is kept as text: a comment, which is never read (as a © sign in UTF-8), and
        // a title, whose UTF-8 is checked when it is read.
        guard line.allSatisfy(Self.isTextOrNonASCII) else { throw .invalidCharacter(line: number) }
        if line.first == UInt8(ascii: "#") { return }
        let fields = line.split(whereSeparator: Self.isSpace)
        guard let first = fields.first?.first else { return }
        let isTitle = fields[0].elementsEqual(Self.titleKeyword.utf8)
        guard isTitle || line.allSatisfy(Self.isTextOrTab) else { throw .invalidCharacter(line: number) }
        if Self.isLetter(first) {
            try readKeyword(line, fields: fields, number: number)
        } else {
            try readEntry(fields, number: number)
        }
    }

    /// Reads a keyword line.
    ///
    /// - Parameters:
    ///   - line: The whole line, for the title's text.
    ///   - fields: The line split at spaces and tabs.
    ///   - number: The line's number.
    /// - Throws: A ``ColorLookupTableError`` for a keyword that isn't allowed here.
    private mutating func readKeyword(_ line: [UInt8], fields: [ArraySlice<UInt8>], number: Int)
        throws(ColorLookupTableError)
    {
        let keyword = String(decoding: fields[0], as: UTF8.self)
        let values = Array(fields.dropFirst())
        guard entries.isEmpty else { throw .keywordAfterTableData(line: number) }
        var known = [
            Self.titleKeyword, Self.domainMinimumKeyword, Self.domainMaximumKeyword, Self.oneDimensionalKeyword,
            Self.threeDimensionalKeyword, Self.inputRangeKeyword,
        ]
        if grammar == .shaped { known.append(Self.curveRangeKeyword) }
        guard known.contains(keyword) else { throw .unsupportedKeyword(line: number) }
        guard seen.insert(keyword).inserted else { throw .repeatedKeyword(line: number) }
        switch keyword {
        case Self.titleKeyword:
            title = try Self.title(line, keywordLength: fields[0].count, number: number)
        case Self.domainMinimumKeyword:
            domainMinimum = try Self.color(values, number: number)
        case Self.domainMaximumKeyword:
            domainMaximum = try Self.color(values, number: number)
        case Self.inputRangeKeyword:
            let range = try Self.numbers(values, number: number)
            // The specification knows no input range; 0 to 1 is its own default domain.
            guard grammar == .shaped || range == [0, 1] else { throw .unsupportedKeyword(line: number) }
            cubeRange = try Self.inputRange(range, number: number)
        case Self.curveRangeKeyword:
            curveRange = try Self.inputRange(try Self.numbers(values, number: number), number: number)
        case Self.oneDimensionalKeyword:
            // The one-dimensional table's entries come first, so its size does too.
            guard cubeSize == nil else { throw .conflictingTableKinds(line: number) }
            let size = try Self.size(values, number: number)
            guard OneDimensionalColorLookupTable.sizeRange.contains(size) else { throw .sizeOutOfRange(size: size) }
            curveSize = size
            expect(size)
        default:
            guard grammar == .shaped || curveSize == nil else { throw .conflictingTableKinds(line: number) }
            let size = try Self.size(values, number: number)
            guard ColorLookupTable.sizeRange.contains(size) else { throw .sizeOutOfRange(size: size) }
            cubeSize = size
            expect(size * size * size)
        }
    }

    /// Makes room for a table's entries, whose size has been checked: at most 65,536 and 65³.
    ///
    /// - Parameter count: The number of entries.
    private mutating func expect(_ count: Int) {
        expectedCount += count
        entries.reserveCapacity(expectedCount)
    }

    /// Reads a line of table data.
    ///
    /// - Parameters:
    ///   - fields: The line split at spaces and tabs.
    ///   - number: The line's number.
    /// - Throws: A ``ColorLookupTableError`` for data before the size, an extra entry or a bad
    ///   value.
    private mutating func readEntry(_ fields: [ArraySlice<UInt8>], number: Int) throws(ColorLookupTableError) {
        guard expectedCount > 0 else { throw .tableDataBeforeSize(line: number) }
        guard entries.count < expectedCount else { throw .tooManyEntries(line: number) }
        entries.append(try Self.color(fields, number: number))
    }

    /// Ends the file and returns its tables.
    ///
    /// - Returns: The tables.
    /// - Throws: ``ColorLookupTableError/missingSize``,
    ///   ``ColorLookupTableError/wrongEntryCount(expected:found:)`` or
    ///   ``ColorLookupTableError/invalidDomain``.
    private func finish() throws(ColorLookupTableError) -> ShapedCubeFile {
        guard expectedCount > 0 else { throw .missingSize }
        guard entries.count == expectedCount else { throw .wrongEntryCount(expected: expectedCount, found: entries.count) }
        guard ColorLookupTable.isValidDomain(minimum: domainMinimum, maximum: domainMaximum) else { throw .invalidDomain }
        // An input range belongs to a table the file has.
        guard curveRange == nil || curveSize != nil, cubeRange == nil || cubeSize != nil else { throw .invalidDomain }
        // The specification's domain can't stand beside Resolve's ranges or two tables: nothing
        // says which table it would belong to.
        let isResolves = curveRange != nil || cubeRange != nil || (curveSize != nil && cubeSize != nil)
        let hasDefaultDomain =
            domainMinimum == ColorLookupTable.defaultDomainMinimum
            && domainMaximum == ColorLookupTable.defaultDomainMaximum
        guard !isResolves || hasDefaultDomain else { throw .invalidDomain }
        func curves(_ size: Int) -> OneDimensionalColorLookupTable {
            OneDimensionalColorLookupTable(
                size: size, entries: Array(entries.prefix(size)), domainMinimum: curveRange?.minimum ?? domainMinimum,
                domainMaximum: curveRange?.maximum ?? domainMaximum, title: title)
        }
        // Without a three-dimensional table, every entry is a curve's.
        guard let cubeSize else { return .curves(curves(expectedCount)) }
        let table = try ColorLookupTable(
            size: cubeSize, entries: Array(entries.dropFirst(curveSize ?? 0)),
            domainMinimum: cubeRange?.minimum ?? domainMinimum, domainMaximum: cubeRange?.maximum ?? domainMaximum,
            title: title)
        return .cube(table, shaper: curveSize.map(curves))
    }

    /// The bounds an input range line gives, the same for every component.
    ///
    /// - Parameters:
    ///   - values: The line's numbers.
    ///   - number: The line's number.
    /// - Returns: The bounds.
    /// - Throws: ``ColorLookupTableError/malformedLine(line:)`` for a count other than two,
    ///   ``ColorLookupTableError/invalidDomain`` when the lower bound isn't below the upper one,
    ///   as 32-bit floats.
    private static func inputRange(_ values: [Double], number: Int) throws(ColorLookupTableError) -> InputRange {
        guard values.count == 2 else { throw .malformedLine(line: number) }
        let bounds = values.map { ColorLookupTable.Color(red: Float($0), green: Float($0), blue: Float($0)) }
        guard ColorLookupTable.isValidDomain(minimum: bounds[0], maximum: bounds[1]) else { throw .invalidDomain }
        return (bounds[0], bounds[1])
    }

    /// The text of a `TITLE` line: `TITLE`, spaces, then the text in double quotes, with no
    /// double quote inside (Cube LUT Specification 1.0, section 5.6).
    ///
    /// - Parameters:
    ///   - line: The whole line.
    ///   - keywordLength: The length of the keyword and any spaces before it.
    ///   - number: The line's number.
    /// - Returns: The text between the quotes.
    /// - Throws: ``ColorLookupTableError/malformedLine(line:)`` for a title that isn't quoted,
    ///   ``ColorLookupTableError/invalidCharacter(line:)`` for text that isn't well-formed UTF-8,
    ///   or holds a character ``isRefusedInTitle(_:)`` refuses.
    private static func title(_ line: [UInt8], keywordLength: Int, number: Int) throws(ColorLookupTableError) -> String {
        let quote = UInt8(ascii: "\"")
        let afterKeyword = line.drop(while: isSpace).dropFirst(keywordLength)
        let text = afterKeyword.drop(while: isSpace).reversed().drop(while: isSpace).reversed()
        // The keyword's field ends at a space or tab, so the text is always separated from it.
        guard text.count >= 2, text.first == quote, text.last == quote else { throw .malformedLine(line: number) }
        let inner = text.dropFirst().dropLast()
        guard !inner.contains(quote) else { throw .malformedLine(line: number) }
        // Text beyond ASCII must be well-formed UTF-8; nothing is guessed or replaced.
        guard let text = String(validating: inner, as: UTF8.self),
            !text.unicodeScalars.contains(where: isRefusedInTitle)
        else { throw .invalidCharacter(line: number) }
        return text
    }

    /// Whether a character is refused in a title: a C1 control character (C0 controls other
    /// than tab are refused for the whole line), the line and paragraph separators U+2028 and
    /// U+2029, or a bidirectional formatting character, which
    /// could make a name read differently from what it holds (Unicode Standard Annex #9,
    /// "Explicit Directional Formatting Characters", and U+061C).
    ///
    /// - Parameter scalar: The character.
    /// - Returns: Whether it is refused.
    static func isRefusedInTitle(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.value {
        case 0x80...0x9F, 0x061C, 0x200E, 0x200F, 0x2028...0x202E, 0x2066...0x2069: true
        default: false
        }
    }

    /// Numbers of a keyword line, each checked as in ``color(_:number:)``.
    ///
    /// - Parameters:
    ///   - fields: The number fields.
    ///   - number: The line's number.
    /// - Returns: The numbers.
    /// - Throws: ``ColorLookupTableError/malformedLine(line:)`` for a field that isn't a number,
    ///   ``ColorLookupTableError/numberOutOfRange(line:)`` for a number that isn't allowed.
    private static func numbers(_ fields: [ArraySlice<UInt8>], number: Int) throws(ColorLookupTableError) -> [Double] {
        var values: [Double] = []
        for field in fields {
            guard isNumber(field) else { throw .malformedLine(line: number) }
            guard let value = Double(String(decoding: field, as: UTF8.self)), ColorLookupTable.isAllowed(value) else {
                throw .numberOutOfRange(line: number)
            }
            values.append(value)
        }
        return values
    }

    /// Three numbers: red, green and blue.
    ///
    /// - Parameters:
    ///   - fields: Exactly three number fields.
    ///   - number: The line's number.
    /// - Returns: The color.
    /// - Throws: ``ColorLookupTableError/malformedLine(line:)`` for a field count other than
    ///   three or a field that isn't a number, ``ColorLookupTableError/numberOutOfRange(line:)``
    ///   for a number that isn't allowed.
    private static func color(_ fields: [ArraySlice<UInt8>], number: Int) throws(ColorLookupTableError)
        -> ColorLookupTable.Color
    {
        guard fields.count == 3 else { throw .malformedLine(line: number) }
        // The grammar check leaves only decimal numbers; one too large reads as an infinity,
        // which the range check refuses.
        let values = try numbers(fields, number: number).map(Float.init)
        return ColorLookupTable.Color(red: values[0], green: values[1], blue: values[2])
    }

    /// The table size: one field of decimal digits.
    ///
    /// - Parameters:
    ///   - fields: Exactly one field.
    ///   - number: The line's number.
    /// - Returns: The size.
    /// - Throws: ``ColorLookupTableError/malformedLine(line:)`` for anything but one field of 1
    ///   to ``CubeFile/maximumSizeDigits`` digits.
    private static func size(_ fields: [ArraySlice<UInt8>], number: Int) throws(ColorLookupTableError) -> Int {
        guard fields.count == 1, (1...CubeFile.maximumSizeDigits).contains(fields[0].count), fields[0].allSatisfy(isDigit)
        else { throw .malformedLine(line: number) }
        return fields[0].reduce(0) { $0 * 10 + Int($1 - UInt8(ascii: "0")) }
    }

    /// Whether a field is a number as section 5.4 of the specification allows: an optional sign,
    /// digits with an optional decimal point (at least one digit in all), and an optional
    /// exponent of `e` or `E`, an optional sign and at least one digit.
    ///
    /// - Parameter field: The field.
    /// - Returns: Whether it is a number.
    static func isNumber(_ field: ArraySlice<UInt8>) -> Bool {
        var rest = field
        if let sign = rest.first, sign == UInt8(ascii: "+") || sign == UInt8(ascii: "-") { rest = rest.dropFirst() }
        let integerDigits = rest.prefix(while: isDigit).count
        rest = rest.dropFirst(integerDigits)
        var fractionDigits = 0
        if rest.first == UInt8(ascii: ".") {
            rest = rest.dropFirst()
            fractionDigits = rest.prefix(while: isDigit).count
            rest = rest.dropFirst(fractionDigits)
        }
        guard integerDigits + fractionDigits > 0 else { return false }
        if let marker = rest.first, marker == UInt8(ascii: "e") || marker == UInt8(ascii: "E") {
            rest = rest.dropFirst()
            if let sign = rest.first, sign == UInt8(ascii: "+") || sign == UInt8(ascii: "-") { rest = rest.dropFirst() }
            let exponentDigits = rest.prefix(while: isDigit).count
            guard exponentDigits > 0 else { return false }
            rest = rest.dropFirst(exponentDigits)
        }
        return rest.isEmpty
    }

    /// Whether a byte is a text character (0x20 to 0x7E) or a tab (section 4).
    ///
    /// - Parameter byte: The byte.
    /// - Returns: Whether it is allowed in a line.
    static func isTextOrTab(_ byte: UInt8) -> Bool {
        (0x20...0x7E).contains(byte) || byte == 0x09
    }

    /// Whether a byte is allowed in a comment or a title: a text character, a tab, or a byte of
    /// a character beyond ASCII (0x80 to 0xFF), as in a UTF-8 © sign or accented letter.
    ///
    /// - Parameter byte: The byte.
    /// - Returns: Whether it is allowed in a comment or a title.
    static func isTextOrNonASCII(_ byte: UInt8) -> Bool {
        isTextOrTab(byte) || byte >= 0x80
    }

    /// Whether a byte is a space or a tab, the separators of section 4 (`<sp>`).
    ///
    /// - Parameter byte: The byte.
    /// - Returns: Whether it separates fields.
    static func isSpace(_ byte: UInt8) -> Bool {
        byte == 0x20 || byte == 0x09
    }

    /// Whether a byte is a decimal digit.
    ///
    /// - Parameter byte: The byte.
    /// - Returns: Whether it is 0 to 9.
    static func isDigit(_ byte: UInt8) -> Bool {
        (UInt8(ascii: "0")...UInt8(ascii: "9")).contains(byte)
    }

    /// Whether a byte starts a keyword: an ASCII letter. Table data starts with a digit, a
    /// sign or a decimal point.
    ///
    /// - Parameter byte: The byte.
    /// - Returns: Whether it is a letter.
    static func isLetter(_ byte: UInt8) -> Bool {
        (UInt8(ascii: "A")...UInt8(ascii: "Z")).contains(byte) || (UInt8(ascii: "a")...UInt8(ascii: "z")).contains(byte)
    }
}
