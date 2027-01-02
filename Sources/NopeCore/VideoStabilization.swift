/// How strongly the camera steadies a recording's picture: iOS's own levels, under Apple's names
/// (`AVCaptureVideoStabilizationMode`).
///
/// Stability: stable since 1.3.
///
/// Every level but ``off`` crops and warps each frame, so it is processing (decision V4), and also
/// uses optical stabilization on a lens that has it. Which levels there are depends on the camera's
/// format and frame rate: ``VideoFormatOption/stabilizationLevels(at:)`` lists them.
///
/// What Apple documents of the levels
/// (<https://developer.apple.com/documentation/avfoundation/avcapturevideostabilizationmode>):
/// ``cinematic`` crops more than ``standard``, adds considerably more delay inside the camera and uses
/// significantly more memory; ``cinematicExtended`` is steadier, with a longer delay and more memory;
/// ``cinematicExtendedEnhanced`` is steadier again and crops more, without a noticeably longer delay.
///
/// Three of iOS's modes aren't levels here: `auto`, which would let iOS choose something the app
/// couldn't name before it records; `previewOptimized`, which is for a picture of the screen's size; and
/// `lowLatency`, whose place among the others Apple doesn't document.
///
/// The cases are in order, the weakest first. The stored names never change; they are short for the
/// Lock Screen camera's copy.
public enum VideoStabilization: String, Codable, CaseIterable, Comparable, Sendable {
    /// The app asks for no stabilization.
    case off
    /// Standard.
    case standard
    /// Cinematic. Not Cinematic video, which blurs the background and is never turned on.
    case cinematic
    /// Cinematic Extended.
    case cinematicExtended = "extended"
    /// Cinematic Extended Enhanced.
    case cinematicExtendedEnhanced = "enhanced"

    /// Whether a level is weaker than another.
    ///
    /// - Parameters:
    ///   - left: A level.
    ///   - right: Another.
    /// - Returns: `true` when `left` comes first.
    public static func < (left: Self, right: Self) -> Bool {
        allCases.firstIndex(of: left)! < allCases.firstIndex(of: right)!
    }

    /// The level to use where only some are offered: this one, else the strongest weaker one, else
    /// ``off``. Never a stronger one, which would process the picture more than was asked for.
    ///
    /// - Parameter levels: The levels offered.
    /// - Returns: The level.
    func nearest(in levels: [VideoStabilization]) -> VideoStabilization {
        levels.filter { $0 <= self }.max() ?? .off
    }
}
