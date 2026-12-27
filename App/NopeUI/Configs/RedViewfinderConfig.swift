import Foundation
import NopeCore

// Red Viewfinder's color table for Night Mode (issue #350; decisions 203, 204 (a) and 212; plan
// 1.2.0, 5.11). The app sets it on the viewfinder while Night Mode and Red Viewfinder are both on;
// it changes only what the screen shows, never a photo.
//
// The rules (5.11, written for astrophotographers: deep red keeps night vision, and dim matters as
// much as red):
// 1. Deep red only: every entry's green and blue are 0, so only the display's red subpixels light.
// 2. Black stays black: a black input gives 0, so the sky doesn't glow.
// 3. Dim at the top: the brightest output is capped below full red.
// 4. Stars stay visible: brightness comes from all three channels (luminance), so blue and white
//    stars show, and the darkest tones are lifted gently.
// 5. Smooth: the output rises with every input channel, with no reversal.
//
// PLACEHOLDERS: the cap (rule 3) and the shadow lift and the curve's shape (rule 4) are not set
// yet. The maintainer sets them in device check 8, in a dark place with dark-adapted eyes,
// compared side by side with 1.1.0's red multiply. The values below only let the table be built
// and tested until then.

/// Photivra Nope Camera's brightness-to-red viewfinder table.
///
/// For each input color, the viewfinder shows red only, at a brightness worked out from the
/// color's luminance:
///
/// 1. The input is an sRGB-encoded color, each component from 0 to 1: the encoding the
///    viewfinder's table mode works in (`View.viewfinderColorTable(_:)` in NopeViewfinder).
/// 2. Each component is decoded to linear light, and the relative luminance is
///    `0.2126 R + 0.7152 G + 0.0722 B` (IEC 61966-2-1, the sRGB specification, whose primaries
///    are those of ITU-R BT.709).
/// 3. The luminance is encoded again with the sRGB transfer function, so equal steps of the
///    result look like equal steps of brightness, then lifted with ``shadowLiftExponent`` and
///    scaled to ``brightnessCap``.
///
/// The output is that value in red, with green and blue 0.
enum RedViewfinderConfig {
    /// The table's size along each axis: 33, one of the sizes look-making tools commonly export
    /// (assumption 5 of `docs/plans/notes-1.2/DB-LT.md`, 1.2). The output depends only on
    /// luminance, so a finer table would add little.
    static let size = 33

    /// **Placeholder until device check 8.** The brightest red the viewfinder shows, from 0 to 1
    /// in sRGB encoding: half of full red. Rule 3 needs it below 1; its value is set on the
    /// maintainer's phone in a dark place.
    static let brightnessCap = 0.5

    /// **Placeholder until device check 8.** The exponent that lifts the darkest tones: the
    /// encoded luminance is raised to this power before it is scaled to the cap. Below 1 lifts
    /// the shadows (rule 4) and keeps black at 0 (rule 2); 1 would be no lift. Its value, and
    /// whether this shape of curve is the right one, are set in device check 8.
    static let shadowLiftExponent = 0.8

    /// The weights of linear red, green and blue in relative luminance (IEC 61966-2-1).
    static let luminanceWeights = (red: 0.2126, green: 0.7152, blue: 0.0722)

    /// The table. It is `nil` only if ``ColorLookupTable`` refused the entries, which the unit
    /// tests show it doesn't: every entry is finite and from 0 to 1.
    static let table: ColorLookupTable? = try? ColorLookupTable(size: size, entries: entries())

    /// The table's entries, red changing fastest, then green, then blue (the `.cube` order).
    ///
    /// - Returns: `size³` colors.
    static func entries() -> [ColorLookupTable.Color] {
        let last = Double(size - 1)
        var colors: [ColorLookupTable.Color] = []
        colors.reserveCapacity(size * size * size)
        for blue in 0..<size {
            for green in 0..<size {
                for red in 0..<size {
                    let value = Float(output(red: Double(red) / last, green: Double(green) / last, blue: Double(blue) / last))
                    colors.append(ColorLookupTable.Color(red: value, green: 0, blue: 0))  // not-a-color: a table entry
                }
            }
        }
        return colors
    }

    /// The red the viewfinder shows for an input color.
    ///
    /// - Parameters:
    ///   - red: The input's red, sRGB-encoded, 0 to 1.
    ///   - green: The input's green, sRGB-encoded, 0 to 1.
    ///   - blue: The input's blue, sRGB-encoded, 0 to 1.
    /// - Returns: The output's red, sRGB-encoded, from 0 to ``brightnessCap``.
    static func output(red: Double, green: Double, blue: Double) -> Double {
        let luminance =
            luminanceWeights.red * linear(red) + luminanceWeights.green * linear(green)
            + luminanceWeights.blue * linear(blue)
        return brightnessCap * pow(encoded(luminance), shadowLiftExponent)
    }

    /// The sRGB transfer function from an encoded value to linear light (IEC 61966-2-1).
    ///
    /// - Parameter value: The encoded value, 0 to 1.
    /// - Returns: The linear value, 0 to 1.
    static func linear(_ value: Double) -> Double {
        value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
    }

    /// The sRGB transfer function from linear light to an encoded value (IEC 61966-2-1).
    ///
    /// - Parameter value: The linear value, 0 to 1.
    /// - Returns: The encoded value, 0 to 1.
    static func encoded(_ value: Double) -> Double {
        value <= 0.0031308 ? value * 12.92 : 1.055 * pow(value, 1 / 2.4) - 0.055
    }
}
