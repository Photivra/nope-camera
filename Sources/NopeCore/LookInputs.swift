import Foundation

// The look inputs of decision 208 (issue #358): an app's tone curve, the name of the DNG camera
// profile it gives, and the size of the DNG look table, each checked when the package receives
// it. These values may come from an app's users (a preset or a look file) and end in Core Image
// filters and the photo's metadata, and the fail-closed read-back checks which tags a file has,
// not whether their values are sane. So they are checked here, in NopeCore, which every interface
// goes through.
//
// Privacy rule: nothing from these values is logged, and no error carries supplied text; the
// errors name only a rule and, where useful, a position or a count.

/// Why a look input was refused. No case carries any of the supplied text or values.
///
/// Stability: stable since 1.2.
///
/// An interface shows one plain message, such as "This look can't be used.", without the case.
public enum LookInputError: Error, Equatable, Sendable {
    /// A tone curve has fewer than ``ToneCurve/pointCountRange``'s lower bound of points.
    case tooFewPoints
    /// A tone curve has more than ``ToneCurve/pointCountRange``'s upper bound of points.
    case tooManyPoints
    /// The point at `index` has a coordinate that isn't finite or is outside 0 to 1.
    case pointOutOfRange(index: Int)
    /// The point at `index` has an input that isn't above the input of the point before it.
    case inputsNotIncreasing(index: Int)
    /// The first point isn't (0, 0) or the last isn't (1, 1), as the DNG's `ProfileToneCurve`
    /// requires.
    case endPointsNotFixed
    /// A profile name is empty.
    case emptyName
    /// A profile name is longer than ``ProfileName/maximumByteCount`` bytes in UTF-8.
    case nameTooLong
    /// A profile name holds a control character (Unicode general category Cc, which includes
    /// NUL), or a line or paragraph separator.
    case controlCharacterInName
    /// A profile name holds a bidirectional formatting character, which can make the name read
    /// differently from what it holds.
    case bidirectionalCharacterInName
    /// A DNG look table's dimensions are outside the allowed ranges.
    case lookTableSizeOutOfRange
}

/// A tone curve an app gives for its look: points from input to output, each coordinate from 0
/// to 1, with inputs strictly increasing, from (0, 0) to (1, 1) (decision 208).
///
/// Stability: stable since 1.2.
///
/// A value of this type is always valid. The package's developer applies it to the HEIF and JPEG
/// copies in linear light when it is part of ``CopyLook``; the RAW file is never changed. Writing
/// it into the DNG as a camera profile is not built (it waits for a device check, spike S6).
///
/// The end points are fixed because the DNG Specification 1.6.0.0 requires them for
/// `ProfileToneCurve` (tag 50940): the first point must be (0, 0) and the last (1, 1). Fixing them
/// here keeps the curve the copies get the same curve a DNG can hold, with nothing added or
/// extrapolated. A look that lifts black or dims white is made with a ``ColorLookupTable``.
///
/// ```swift
/// // A gentle S-curve.
/// let curve = try ToneCurve(points: [
///     .init(input: 0, output: 0), .init(input: 0.25, output: 0.2),
///     .init(input: 0.75, output: 0.8), .init(input: 1, output: 1),
/// ])
/// ```
public struct ToneCurve: Sendable, Equatable {
    /// One point of the curve.
    public struct Point: Sendable, Equatable {
        /// The input, 0 to 1.
        public var input: Double
        /// The output, 0 to 1.
        public var output: Double

        /// Creates a point.
        ///
        /// - Parameters:
        ///   - input: The input, 0 to 1.
        ///   - output: The output, 0 to 1.
        public init(input: Double, output: Double) {
            self.input = input
            self.output = output
        }
    }

    /// How many points a curve may have: 2 to 64.
    ///
    /// Two points make the shortest curve. 64 is a bound chosen to keep the DNG's
    /// `ProfileToneCurve` tag at most 512 bytes (two 32-bit floats a point, DNG Specification
    /// 1.6.0.0, ProfileToneCurve, tag 50940); a smooth curve needs far fewer points
    /// (**assumption**: editors' curves have at most a few dozen).
    public static let pointCountRange = 2...64

    /// The points, in order of increasing input.
    public let points: [Point]

    /// Creates a curve and checks it.
    ///
    /// - Parameter points: The points, in order of strictly increasing input.
    /// - Throws: ``LookInputError/tooFewPoints`` or ``LookInputError/tooManyPoints`` for a count
    ///   outside ``pointCountRange``; ``LookInputError/pointOutOfRange(index:)`` for the first
    ///   point with a coordinate that isn't finite or is outside 0 to 1;
    ///   ``LookInputError/inputsNotIncreasing(index:)`` for the first point whose input isn't
    ///   above the one before; ``LookInputError/endPointsNotFixed`` if the first point isn't
    ///   (0, 0) or the last isn't (1, 1).
    public init(points: [Point]) throws(LookInputError) {
        guard points.count >= Self.pointCountRange.lowerBound else { throw .tooFewPoints }
        guard points.count <= Self.pointCountRange.upperBound else { throw .tooManyPoints }
        for (index, point) in points.enumerated() {
            guard Self.isUnit(point.input), Self.isUnit(point.output) else { throw .pointOutOfRange(index: index) }
            guard index == 0 || point.input > points[index - 1].input else { throw .inputsNotIncreasing(index: index) }
        }
        guard points.first == Self.blackPoint, points.last == Self.whitePoint else { throw .endPointsNotFixed }
        self.points = points
    }

    /// The first point every curve has: (0, 0).
    public static let blackPoint = Point(input: 0, output: 0)

    /// The last point every curve has: (1, 1).
    public static let whitePoint = Point(input: 1, output: 1)

    /// Whether the curve leaves every value as it is: every point's output equals its input.
    ///
    /// Such a curve is the straight line from (0, 0) to (1, 1), and the developer doesn't run it,
    /// so the copy is the same, byte for byte, as with no curve.
    public var isIdentity: Bool {
        points.allSatisfy { $0.input == $0.output }
    }

    /// Whether a coordinate is finite and from 0 to 1. NaN is outside every range.
    ///
    /// - Parameter value: The coordinate.
    /// - Returns: Whether it is allowed.
    static func isUnit(_ value: Double) -> Bool {
        (0...1).contains(value)
    }
}

/// The name an app gives to the camera profile it writes into a DNG (decision 208).
///
/// Stability: stable since 1.2.
///
/// The DNG specification makes `ProfileName` (tag 50936) "A UTF-8 encoded string", of type
/// ASCII or BYTE, stored as a "Null-terminated string" (DNG Specification 1.6.0.0, ProfileName).
/// So the name is written as its UTF-8 bytes and a terminating NUL, and a NUL inside it would
/// end it early: it is refused with the other control characters.
public struct ProfileName: Sendable, Equatable {
    /// The longest name, in UTF-8 bytes without the terminating NUL: 255.
    ///
    /// A bound chosen for the size of the tag, not taken from the specification, which sets
    /// none; a name editors show in a menu is far shorter (**assumption**).
    public static let maximumByteCount = 255

    /// The name.
    public let text: String

    /// Creates a name and checks it.
    ///
    /// - Parameter text: The name.
    /// - Throws: ``LookInputError/emptyName``, ``LookInputError/nameTooLong``,
    ///   ``LookInputError/controlCharacterInName`` or
    ///   ``LookInputError/bidirectionalCharacterInName``.
    public init(_ text: String) throws(LookInputError) {
        guard !text.isEmpty else { throw .emptyName }
        guard text.utf8.count <= Self.maximumByteCount else { throw .nameTooLong }
        for scalar in text.unicodeScalars {
            guard !Self.isControl(scalar) else { throw .controlCharacterInName }
            guard !Self.bidirectionalCharacters.contains(scalar.value) else { throw .bidirectionalCharacterInName }
        }
        self.text = text
    }

    /// The bytes of the DNG tag's value: the name in UTF-8, then a NUL.
    public var dngBytes: [UInt8] {
        Array(text.utf8) + [0]
    }

    /// Whether a character is a control character (general category Cc), a line separator or a
    /// paragraph separator.
    ///
    /// - Parameter scalar: The character.
    /// - Returns: Whether it is refused as a control character.
    static func isControl(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.properties.generalCategory {
        case .control, .lineSeparator, .paragraphSeparator: true
        default: false
        }
    }

    /// The bidirectional formatting characters (Unicode Standard Annex #9, "Unicode
    /// Bidirectional Algorithm", section 2, "Directional Formatting Characters"): the Arabic
    /// letter mark U+061C, the left-to-right and right-to-left marks U+200E and U+200F, the
    /// embeddings and overrides U+202A to U+202E, and the isolates U+2066 to U+2069.
    static let bidirectionalCharacters: Set<UInt32> = [
        0x061C, 0x200E, 0x200F, 0x202A, 0x202B, 0x202C, 0x202D, 0x202E, 0x2066, 0x2067, 0x2068, 0x2069,
    ]
}

/// The dimensions of the look table written into a DNG camera profile, checked before any
/// conversion (decision 208, issue #358).
///
/// Stability: stable since 1.2.
///
/// The table is `ProfileLookTableDims` and `ProfileLookTableData` (DNG Specification 1.6.0.0,
/// tags 50981 and 50982): hue, saturation and value divisions, with "HueDivisions >= 1",
/// "SaturationDivisions >= 2" and "ValueDivisions >= 1", and three 32-bit floats per entry.
public struct DNGLookTableSize: Sendable, Equatable {
    /// The allowed hue divisions: 1 to 90.
    public static let hueRange = 1...90
    /// The allowed saturation divisions: 2 to 30.
    public static let saturationRange = 2...30
    /// The allowed value divisions: 1 to 32.
    public static let valueRange = 1...32

    /// The upper bounds are the fine grid of spike S6 (`docs/plans/notes-1.2/LT-S6.md`, 90 × 30
    /// × 32), whose mean conversion error stayed under 0.4 ΔE 2000. They keep the table's data at
    /// most 1,036,800 bytes (90 × 30 × 32 entries × 12 bytes).
    public static let maximumDataByteCount = 90 * 30 * 32 * 12

    /// The hue divisions.
    public let hue: Int
    /// The saturation divisions.
    public let saturation: Int
    /// The value divisions.
    public let value: Int

    /// Creates a size and checks it.
    ///
    /// - Parameters:
    ///   - hue: The hue divisions, in ``hueRange``.
    ///   - saturation: The saturation divisions, in ``saturationRange``.
    ///   - value: The value divisions, in ``valueRange``.
    /// - Throws: ``LookInputError/lookTableSizeOutOfRange`` for any division outside its range.
    public init(hue: Int, saturation: Int, value: Int) throws(LookInputError) {
        guard Self.hueRange.contains(hue), Self.saturationRange.contains(saturation), Self.valueRange.contains(value)
        else { throw .lookTableSizeOutOfRange }
        self.hue = hue
        self.saturation = saturation
        self.value = value
    }

    /// The size of the table's data in the DNG, in bytes: three 32-bit floats per entry.
    public var dataByteCount: Int {
        hue * saturation * value * 12
    }
}
