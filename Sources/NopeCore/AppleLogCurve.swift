import Foundation

/// Apple's log curve, which Apple Log and Apple Log 2 share: how the light of a scene is written in
/// a recording (Apple Log Profile, September 22, 2023, and Apple Log 2 Profile, 2025).
///
/// Stability: stable since 1.3.
///
/// Apple's document needs a developer sign-in and was not read here: the constants are those
/// colour-science 0.4.7 publishes from it, and the curve was compared with OpenColorIO 2.6.0's.
///
/// ```swift
/// let grayCard = AppleLogCurve.signal(forLight: 0.18)  // about 0.488
/// ```
public enum AppleLogCurve {
    /// The light at the signal 0 (R0 in Apple's document).
    static let lowestLight = -0.05641088
    /// The light where the curve changes from a square to a logarithm (Rt).
    static let joinLight = 0.01
    /// The scale of the square part (c).
    static let squareScale = 47.28711236
    /// Added to the light inside the logarithm (β).
    static let logOffset = 0.00964052
    /// The scale of the logarithm (γ).
    static let logScale = 0.08550479
    /// Added to the logarithm (δ).
    static let logShift = 0.69336945

    /// The signal of a light.
    ///
    /// - Parameter light: The linear light, 0.18 for an 18% gray card and 1 for a white one.
    /// - Returns: The recorded value: 0 for the darkest light the curve holds and less, 1 for the
    ///   brightest, about 12, and above 1 for more.
    public static func signal(forLight light: Double) -> Double {
        guard light > lowestLight else { return 0 }
        guard light >= joinLight else { return squareScale * pow(light - lowestLight, 2) }
        return logScale * log2(light + logOffset) + logShift
    }

    /// The light of a signal: undoes the curve.
    ///
    /// - Parameter signal: The recorded value, 0 to 1.
    /// - Returns: The linear light, 0.18 for an 18% gray card; slightly below 0 for the darkest.
    public static func light(forSignal signal: Double) -> Double {
        let join = squareScale * pow(joinLight - lowestLight, 2)
        guard signal < join else { return exp2((signal - logShift) / logScale) - logOffset }
        return (signal / squareScale).squareRoot() + lowestLight
    }
}
