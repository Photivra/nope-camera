import Foundation
import NopeCore

// Viewfinder Look's Normal Contrast (issues #22 and #393; decisions V6 and V25): the tables that
// show Apple Log and Apple Log 2 video with the contrast and colors of Rec. 709 video. The app
// sets one on the viewfinder only while the person has chosen it; it is never recorded.
//
// The app bundles no table made by anyone else. These are built in code from published values:
// - The log curve is Apple's (Apple Log Profile, September 22, 2023). The document needs an Apple
//   developer sign-in and was not read here: the constants are those colour-science 0.4.7
//   publishes from it.
// - Apple Log is in ITU-R BT.2020 primaries, and Apple Log 2 in Apple Gamut with the same curve
//   (Apple Log 2 Profile, 2025, as OpenColorIO-Config-ACES publishes it).
// - An Apple engineer names this way, the papers' curve and primaries, for want of a system
//   conversion: https://developer.apple.com/forums/thread/853370
// Curve and primaries were compared with OpenColorIO 2.6.0 on 2026-12-23: within 0.002%.

/// Photivra Nope Camera's Normal Contrast tables, one for each log curve.
///
/// For each color the camera records:
///
/// 1. Apple's log curve is undone, which gives linear light, where 0.18 is an 18% gray card.
/// 2. The primaries are changed to Rec. 709's. Colors outside them are clipped.
/// 3. The light is encoded with the ITU-R BT.709 curve.
/// 4. Above ``knee``, highlights are rolled off instead of clipped, so the brightest light Log
///    holds, 12 times a white card, is just white. The tones below it, a gray card's among them,
///    keep BT.709's contrast.
///
/// Step 4 is this app's choice, not part of a standard: another app or an editor shows the
/// highlights otherwise. The table is an approximation too, between its steps.
enum NormalContrastConfig {
    /// The table's size along each axis. Measured against the exact conversion for 20,000 random
    /// colors, in steps of 8-bit video: with 65, grays are within 1.4 and the mean is 0.7; with
    /// 33, grays are within 3.8 and the mean is 1.9. The worst, at the edge of the clipped
    /// colors, is 73 and 94.
    static let size = 65

    /// The BT.709 signal above which highlights are rolled off: 0.7, light of about half a white
    /// card. A white card then shows at 0.85.
    static let knee = 0.7

    /// Apple's log curve (Apple Log Profile). Its names there: R0, Rt, c, β, γ and δ.
    enum Curve {
        /// The light at the signal 0.
        static let lowestLight = -0.05641088
        /// The light where the curve changes from a square to a logarithm.
        static let joinLight = 0.01
        /// The scale of the square part.
        static let squareScale = 47.28711236
        /// Added to the light inside the logarithm.
        static let logOffset = 0.00964052
        /// The scale of the logarithm.
        static let logScale = 0.08550479
        /// Added to the logarithm.
        static let logShift = 0.69336945
    }

    /// The matrices from linear light in a log format's primaries to Rec. 709's, one row for each
    /// output. All have the white point D65, so white stays white. Derived from the primaries
    /// (x, y): BT.2020's (0.708, 0.292), (0.170, 0.797), (0.131, 0.046); Apple Gamut's
    /// (0.725, 0.301), (0.221, 0.814), (0.068, -0.076); and BT.709's.
    ///
    /// - Parameter curve: The log format.
    /// - Returns: The rows.
    static func matrix(for curve: VideoFormat.LogCurve) -> [SIMD3<Double>] {
        switch curve {
        case .appleLog:
            [
                SIMD3(1.660491, -0.58764114, -0.07284986),
                SIMD3(-0.12455047, 1.1328999, -0.00834942),
                SIMD3(-0.01815076, -0.1005789, 1.11872966),
            ]
        case .appleLog2:
            [
                SIMD3(1.70728038, -0.51901992, -0.18826046),
                SIMD3(-0.12501075, 1.31466237, -0.18965162),
                SIMD3(-0.04362433, -0.19121437, 1.23483871),
            ]
        }
    }

    /// The table for a log format, built the first time it is asked for. It is `nil` only if
    /// ``ColorLookupTable`` refused the entries, which the unit tests show it doesn't.
    ///
    /// - Parameter curve: The log format.
    /// - Returns: The table.
    static func table(for curve: VideoFormat.LogCurve) -> ColorLookupTable? {
        switch curve {
        case .appleLog: appleLog
        case .appleLog2: appleLog2
        }
    }

    /// The table for Apple Log.
    private static let appleLog = try? ColorLookupTable(size: size, entries: entries(for: .appleLog))

    /// The table for Apple Log 2.
    private static let appleLog2 = try? ColorLookupTable(size: size, entries: entries(for: .appleLog2))

    /// A table's entries, red changing fastest, then green, then blue (the `.cube` order).
    ///
    /// - Parameter curve: The log format.
    /// - Returns: `size³` colors.
    static func entries(for curve: VideoFormat.LogCurve) -> [ColorLookupTable.Color] {
        let light = (0..<size).map { linear(Double($0) / Double(size - 1)) }
        let rows = matrix(for: curve)
        var colors: [ColorLookupTable.Color] = []
        colors.reserveCapacity(size * size * size)
        for blue in light {
            for green in light {
                for red in light {
                    colors.append(color(of: SIMD3(red, green, blue), rows: rows))
                }
            }
        }
        return colors
    }

    /// Steps 2 to 4 for one color.
    ///
    /// - Parameters:
    ///   - light: The linear light, in the log format's primaries.
    ///   - rows: The matrix to Rec. 709's primaries (``matrix(for:)``).
    /// - Returns: The Rec. 709 signal, each component from 0 to 1.
    static func color(of light: SIMD3<Double>, rows: [SIMD3<Double>]) -> ColorLookupTable.Color {
        let output = rows.map { Float(rolledOff(signal((light * $0).sum()))) }
        return ColorLookupTable.Color(red: output[0], green: output[1], blue: output[2])  // not-a-color: a table entry
    }

    /// Undoes Apple's log curve.
    ///
    /// - Parameter value: The recorded value, 0 to 1.
    /// - Returns: The linear light, 0.18 for an 18% gray card; slightly below 0 for the darkest.
    static func linear(_ value: Double) -> Double {
        let join = Curve.squareScale * pow(Curve.joinLight - Curve.lowestLight, 2)
        if value >= join { return exp2((value - Curve.logShift) / Curve.logScale) - Curve.logOffset }
        return (value / Curve.squareScale).squareRoot() + Curve.lowestLight
    }

    /// The BT.709 curve from linear light to signal (ITU-R BT.709-6, item 1.2), which goes on above
    /// 1 here, for ``rolledOff(_:)``.
    ///
    /// - Parameter light: The linear light.
    /// - Returns: The signal, 0 or below for light of 0 or below.
    static func signal(_ light: Double) -> Double {
        light < 0.018 ? 4.5 * light : 1.099 * pow(light, 0.45) - 0.099
    }

    /// The signal of the brightest light Log holds.
    static let brightestSignal = signal(linear(1))

    /// Rolls off a signal above ``knee``, with the curve of Reinhard et al., "Photographic Tone
    /// Reproduction for Digital Images" (2002), equation 4: as steep as the signal at the knee, and
    /// 1 at ``brightestSignal``.
    ///
    /// - Parameter signal: The BT.709 signal.
    /// - Returns: The signal, from 0 to 1.
    static func rolledOff(_ signal: Double) -> Double {
        if signal <= knee { return max(signal, 0) }
        let over = (signal - knee) / (1 - knee)
        let white = (brightestSignal - knee) / (1 - knee)
        return min(knee + (1 - knee) * over * (1 + over / (white * white)) / (1 + over), 1)
    }
}
