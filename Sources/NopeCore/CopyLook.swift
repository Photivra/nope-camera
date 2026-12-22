import Foundation

/// An app's own look for the HEIF and JPEG copies it develops from the single-frame Bayer RAW: a
/// tone curve, a color table, both, or neither (decision 208, issue #358).
///
/// Stability: stable since 1.2.
///
/// There is no default (decision 209): an app passes its look in its ``DevelopmentOptions``, and
/// ``none`` is the look of an app that gives neither. The package's developer (`RAWDeveloper` in
/// NopeDevelop) applies the look after the RAW decoder's own processing, at full resolution, in
/// this order: first the ``toneCurve``, then the ``colorTable``. The RAW file (DNG) is never
/// changed by it.
///
/// Every value is checked when it is made (``ToneCurve``, ``ColorLookupTable``, ``ProfileName``,
/// ``DNGLookTableSize``), so a look that exists is within the package's limits.
///
/// Honesty: a copy made with a curve or a table is not "as little processing as the camera
/// allows". Such a statement is the app's own (decision 209, question 2 (a)); the package checks
/// none.
///
/// ```swift
/// let look = CopyLook(
///     toneCurve: try ToneCurve(points: [
///         .init(input: 0, output: 0), .init(input: 0.5, output: 0.6), .init(input: 1, output: 1),
///     ]),
///     colorTable: nil, profileName: nil, dngLookTableSize: nil)
/// ```
public struct CopyLook: Equatable, Sendable {
    /// The tone curve applied to the copies in linear light, or `nil` for none.
    public var toneCurve: ToneCurve?

    /// The color table applied to the copies after the curve, or `nil` for none. Its input and
    /// output are colors in ``colorTableSpace``, each component from 0 to 1.
    public var colorTable: ColorLookupTable?

    /// The color space ``colorTable`` is applied in. A color outside it is clipped in the copy
    /// (``ColorTableSpace``).
    public var colorTableSpace: ColorTableSpace

    /// The name of the DNG camera profile the look would be written as, or `nil`.
    ///
    /// Not written into any file. Spike S6 measured on an iPhone that the system drops a DNG
    /// look table, so a DNG can't carry a color table's look, and the maintainer dropped the DNG
    /// look from 1.2.0 (2026-12-22, `docs/plans/notes-1.2/LT-S6.md`, section 6).
    public var profileName: ProfileName?

    /// The size of the DNG look table the color table would be converted to, or `nil`.
    ///
    /// Not written into any file, for the same reason as ``profileName``: the system drops a
    /// DNG look table.
    public var dngLookTableSize: DNGLookTableSize?

    /// Creates a look. Every argument is required: the package chooses none.
    ///
    /// - Parameters:
    ///   - toneCurve: The tone curve, or `nil`.
    ///   - colorTable: The color table, or `nil`.
    ///   - colorTableSpace: The color space the table is applied in.
    ///   - profileName: The DNG camera profile's name, or `nil`; not written into any file.
    ///   - dngLookTableSize: The DNG look table's size, or `nil`; not written into any file.
    public init(
        toneCurve: ToneCurve?, colorTable: ColorLookupTable?, colorTableSpace: ColorTableSpace,
        profileName: ProfileName?, dngLookTableSize: DNGLookTableSize?
    ) {
        self.toneCurve = toneCurve
        self.colorTable = colorTable
        self.colorTableSpace = colorTableSpace
        self.profileName = profileName
        self.dngLookTableSize = dngLookTableSize
    }

    /// No curve, no table and no profile: the copies are developed as the RAW decoder leaves
    /// them. Its table space, Display P3, is the copies' own and is never used.
    public static let none = CopyLook(
        toneCurve: nil, colorTable: nil, colorTableSpace: .displayP3, profileName: nil, dngLookTableSize: nil)

    /// Whether the look changes a copy's pixels: it has a curve that isn't the identity
    /// (``ToneCurve/isIdentity``), or a table.
    public var changesCopies: Bool {
        colorTable != nil || toneCurve.map { !$0.isIdentity } == true
    }
}
