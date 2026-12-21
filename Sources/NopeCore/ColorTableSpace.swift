import Foundation

/// The color space a color table is applied in: the space its input and output colors are
/// encoded in, each component from 0 to 1 with that space's transfer function.
///
/// The developer converts a copy's pixels into this space before the lookup and back to the
/// copy's own space after it (Core Image's `CIColorCubeWithColorSpace`, its `inputColorSpace`).
/// A color outside the space is clipped to it by that conversion, so a table applied in
/// ``sRGB`` clips the Display P3 colors that sRGB can't hold, in that copy only. Which space an
/// app uses is its own configuration (decision 211); the repository's app applies picture styles in
/// ``sRGB``, the space most `.cube` files are made for (plan decision PS25).
public enum ColorTableSpace: String, Codable, Sendable, CaseIterable {
    /// sRGB (IEC 61966-2-1). Colors more saturated than sRGB can hold are clipped.
    case sRGB
    /// Display P3 with the sRGB transfer function, the encoding of the copies' own pixels. Nothing
    /// is clipped.
    case displayP3
}
