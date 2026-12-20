import Foundation
import NopeCore

/// Turns an app's ``NopeCore/ToneCurve`` points into the table Core Image's Color Curves filter
/// takes (decision 208; `docs/plans/notes-1.2/DB-LT.md`, section 3.1).
///
/// **The curve between the points: a monotone cubic, not the natural cubic spline.** The DNG
/// Specification 1.6.0.0 says readers "should interpolate the curve using a cubic spline" for
/// `ProfileToneCurve`. A natural cubic spline doesn't keep a monotonic curve monotonic: through
/// (0, 0), (0.25, 0.2), (0.3, 0.7), (0.6, 0.75) and (1, 1), whose outputs only rise, it climbs to
/// about 1.19 near 0.42, so even clamped to 1 it falls back to 0.75 at 0.6, and a brighter input
/// would come out darker (worked in `DB-LT.md`, section 3.1). So the curve is the monotone
/// piecewise cubic of Fritsch and Carlson ("Monotone Piecewise Cubic Interpolation", SIAM Journal
/// on Numerical Analysis 17(2), 1980): a cubic through every point, rising wherever the points
/// rise and falling wherever they fall, never overshooting a point. It is still a cubic spline
/// through the same points, so it agrees with a DNG reader's curve wherever the natural spline
/// doesn't overshoot; with two points both are the straight line.
///
/// The output is clamped to 0 to 1. The curve is sampled at ``entryCount`` evenly spaced inputs;
/// the filter interpolates between the samples (measured: linearly, see the tests).
enum ToneCurveTable {
    /// The number of samples: 4,096.
    ///
    /// Dense enough that the filter's interpolation between samples stays well under one 8-bit
    /// step (`DB-LT.md`, section 3.1). Measured on Core Image, the filter's own error with an
    /// identity table was smallest at 4,096 entries (about 1/4,096 of full scale) among the sizes
    /// tried from 2 to 16,384.
    static let entryCount = 4096

    /// The curve's output at `entryCount` evenly spaced inputs from 0 to 1.
    ///
    /// - Parameters:
    ///   - curve: The curve.
    ///   - count: The number of samples, at least 2.
    /// - Returns: `count` outputs, each from 0 to 1.
    static func samples(of curve: ToneCurve, count: Int = entryCount) -> [Double] {
        let inputs = curve.points.map(\.input)
        let outputs = curve.points.map(\.output)
        let slopes = tangents(inputs: inputs, outputs: outputs)
        var segment = 0
        return (0..<count).map { index in
            let input = Double(index) / Double(count - 1)
            while segment < inputs.count - 2 && input > inputs[segment + 1] { segment += 1 }
            let value = hermite(input, segment: segment, inputs: inputs, outputs: outputs, slopes: slopes)
            return min(max(value, 0), 1)
        }
    }

    /// The samples as Core Image's `curvesData`: for each sample, the same value for red, green
    /// and blue, as 32-bit floats ("Data containing a color table of floating-point RGB values",
    /// `CIColorCurves`, `CIFilterBuiltins.h`). The floats are little-endian, the byte order of
    /// every device that runs iOS 26, as in `ColorLookupTable.cubeData`.
    ///
    /// - Parameter curve: The curve.
    /// - Returns: `entryCount × 3` floats, 12 bytes a sample.
    static func curvesData(for curve: ToneCurve) -> Data {
        var data = Data()
        data.reserveCapacity(entryCount * 12)
        for value in samples(of: curve) {
            let bits = Float(value).bitPattern
            let bytes = [
                UInt8(truncatingIfNeeded: bits), UInt8(truncatingIfNeeded: bits >> 8),
                UInt8(truncatingIfNeeded: bits >> 16), UInt8(truncatingIfNeeded: bits >> 24),
            ]
            for _ in 0..<3 { data.append(contentsOf: bytes) }
        }
        return data
    }

    /// The slope of the curve at each point, by Fritsch and Carlson's method.
    ///
    /// 1. Each interval's secant slope `δ`. An inner point's slope starts as the mean of the
    ///    secants on either side, or 0 where they differ in sign or one is 0 (a peak, a dip or a
    ///    flat); an end point's is its one secant.
    /// 2. On an interval with `δ = 0` both slopes are 0, so it stays flat.
    /// 3. Otherwise, with `α` and `β` each end's slope over `δ`, if `α² + β² > 9` both are scaled
    ///    by `3 / √(α² + β²)`. Then the cubic on that interval is monotonic.
    ///
    /// - Parameters:
    ///   - inputs: The points' inputs, strictly increasing.
    ///   - outputs: The points' outputs.
    /// - Returns: One slope per point.
    static func tangents(inputs: [Double], outputs: [Double]) -> [Double] {
        let count = inputs.count
        let secants = (0..<count - 1).map { (outputs[$0 + 1] - outputs[$0]) / (inputs[$0 + 1] - inputs[$0]) }
        var slopes = [Double](repeating: 0, count: count)
        slopes[0] = secants[0]
        slopes[count - 1] = secants[count - 2]
        for index in 1..<count - 1 where secants[index - 1] * secants[index] > 0 {
            slopes[index] = (secants[index - 1] + secants[index]) / 2
        }
        for index in 0..<count - 1 {
            guard secants[index] != 0 else {
                slopes[index] = 0
                slopes[index + 1] = 0
                continue
            }
            let alpha = slopes[index] / secants[index]
            let beta = slopes[index + 1] / secants[index]
            let length = (alpha * alpha + beta * beta).squareRoot()
            if length > 3 {
                slopes[index] = 3 / length * alpha * secants[index]
                slopes[index + 1] = 3 / length * beta * secants[index]
            }
        }
        return slopes
    }

    /// The cubic Hermite polynomial on one interval, from its end points and their slopes.
    ///
    /// - Parameters:
    ///   - input: The input, within the interval.
    ///   - segment: The interval's index: it runs from point `segment` to point `segment + 1`.
    ///   - inputs: The points' inputs.
    ///   - outputs: The points' outputs.
    ///   - slopes: The slope at each point.
    /// - Returns: The curve's output, before clamping.
    static func hermite(_ input: Double, segment: Int, inputs: [Double], outputs: [Double], slopes: [Double]) -> Double {
        let width = inputs[segment + 1] - inputs[segment]
        let t = (input - inputs[segment]) / width
        let t2 = t * t, t3 = t2 * t
        return (2 * t3 - 3 * t2 + 1) * outputs[segment] + (t3 - 2 * t2 + t) * width * slopes[segment]
            + (-2 * t3 + 3 * t2) * outputs[segment + 1] + (t3 - t2) * width * slopes[segment + 1]
    }
}
