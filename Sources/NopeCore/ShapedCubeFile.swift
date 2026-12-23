import Foundation

/// A `.cube` file as DaVinci Resolve writes it: a three-dimensional table, with or without a
/// one-dimensional "shaper" table applied before it, or a one-dimensional table alone, each with
/// its own input range (issue #393).
///
/// Stability: stable since 1.3.
///
/// Tables made for log footage often come this way. Use it for a table that previews log video;
/// ``CubeFile`` reads the files of the Cube LUT Specification only, which picture styles are made
/// from, and refuses these.
///
/// **Format.** Everything ``CubeFile`` says holds, limits included, with these additions. They
/// aren't in the Cube LUT Specification; they are what Blackmagic Design's product manager for
/// DaVinci Resolve, Peter Chamberlain, described on 2015-09-30
/// (https://forum.blackmagicdesign.com/viewtopic.php?p=232952):
/// - `LUT_1D_SIZE` and `LUT_3D_SIZE` may stand in one file. The one-dimensional table's lines
///   come first, then the three-dimensional table's.
/// - The one-dimensional table is applied first, each channel on its own, and its output is the
///   three-dimensional table's input.
/// - `LUT_1D_INPUT_RANGE` and `LUT_3D_INPUT_RANGE` give the lowest and highest input of their
///   table, two numbers for all three channels, 0 to 1 when absent.
///
/// **What is refused.** Where the description leaves a choice open, the reader takes the strict
/// one: `LUT_1D_SIZE` stands before `LUT_3D_SIZE`, as in the description's own list; each range's
/// first number is below its second; a range names a table the file has; and `DOMAIN_MIN` or
/// `DOMAIN_MAX` other than the default can't stand beside a range or two tables.
///
/// An input outside a table's range is clamped to it.
///
/// ```swift
/// let file = try ShapedCubeFile(data: data)
/// let table = try file.viewfinderTable()   // one table, ready for the viewfinder
/// ```
public enum ShapedCubeFile: Sendable, Equatable {
    /// A three-dimensional table, and the one-dimensional table applied before it, if any.
    case cube(ColorLookupTable, shaper: OneDimensionalColorLookupTable?)
    /// A one-dimensional table alone, three curves.
    case curves(OneDimensionalColorLookupTable)

    /// Reads and checks a file.
    ///
    /// - Parameter data: The file's bytes.
    /// - Throws: A ``ColorLookupTableError`` for the first problem found; nothing of the file is
    ///   kept.
    public init(data: Data) throws(ColorLookupTableError) {
        self = try CubeReader.read(data, grammar: .shaped)
    }

    /// The output color for an input color: the curves, linearly interpolated, then the
    /// three-dimensional table, tetrahedrally interpolated (``ColorLookupTable/color(for:)``).
    ///
    /// - Parameter input: The input color, in the file's input encoding.
    /// - Returns: The output color.
    public func color(for input: ColorLookupTable.Color) -> ColorLookupTable.Color {
        switch self {
        case .cube(let table, let shaper): table.color(for: shaper.map { $0.color(for: input) } ?? input)
        case .curves(let table): table.color(for: input)
        }
    }

    /// The size of the table ``viewfinderTable()`` folds a file into: 65, the largest a table may
    /// have (``ColorLookupTable/sizeRange``), because folding is an approximation.
    public static let foldedSize = 65

    /// The file as one three-dimensional table over inputs from 0 to 1, the values a video signal
    /// has, for a viewfinder to draw through.
    ///
    /// A three-dimensional table over 0 to 1 with no shaper is returned as it is. Anything else is
    /// folded: ``color(for:)`` is worked out at ``foldedSize`` evenly spaced inputs along each
    /// axis. The folded table matches the file at those inputs and approximates it between them,
    /// so use it for a preview, not for a file. It costs the viewfinder no more than any other
    /// table.
    ///
    /// This works out 274,625 colors; call it off the main thread.
    ///
    /// - Returns: The table, with the file's title.
    /// - Throws: ``ColorLookupTableError/invalidEntry(index:)`` for an output the table's checks
    ///   refuse.
    public func viewfinderTable() throws(ColorLookupTableError) -> ColorLookupTable {
        let last = Float(Self.foldedSize - 1)
        // Each channel's samples through the curves, once: the curves don't mix channels.
        var samples = (0..<Self.foldedSize).map { index in
            let value = Float(index) / last
            return ColorLookupTable.Color(red: value, green: value, blue: value)
        }
        let title: String?
        let table: ColorLookupTable?
        switch self {
        case .cube(let cube, shaper: nil) where cube.hasDefaultDomain:
            return cube
        case .cube(let cube, let shaper):
            if let shaper { samples = samples.map(shaper.color(for:)) }
            (title, table) = (cube.title, cube)
        case .curves(let curves):
            samples = samples.map(curves.color(for:))
            (title, table) = (curves.title, nil)
        }
        var entries: [ColorLookupTable.Color] = []
        entries.reserveCapacity(samples.count * samples.count * samples.count)
        for blue in samples {
            for green in samples {
                for red in samples {
                    let shaped = ColorLookupTable.Color(red: red.red, green: green.green, blue: blue.blue)
                    entries.append(table?.color(for: shaped) ?? shaped)
                }
            }
        }
        return try ColorLookupTable(size: Self.foldedSize, entries: entries, title: title)
    }
}

extension OneDimensionalColorLookupTable {
    /// The three curves' outputs for an input color, each channel on its own
    /// (``curve(_:at:)``).
    ///
    /// - Parameter input: The input color.
    /// - Returns: The output color.
    func color(for input: ColorLookupTable.Color) -> ColorLookupTable.Color {
        ColorLookupTable.Color(
            red: curve(\.red, at: input.red), green: curve(\.green, at: input.green), blue: curve(\.blue, at: input.blue))
    }
}
