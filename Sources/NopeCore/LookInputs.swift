import Foundation

// The look input of decision 208 (issue #358): an app's tone curve, checked when the package
// receives it. It may come from an app's users (a preset or a look file) and ends in Core Image
// filters, so it is checked here, in NopeCore, which every interface goes through. The DNG camera
// profile's name and look table size were removed before 1.2.0: the system drops a DNG look
// table (spike S6, docs/plans/notes-1.2/LT-S6.md, section 6).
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
