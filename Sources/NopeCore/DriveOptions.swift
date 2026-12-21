import Foundation

/// The lists and limits the app's controls offer (decision 211, item A17): an exposure bracket's
/// frame counts and steps, a focus bracket's and an astro run's frame counts, the intervals and
/// photo counts Interval Shooting lists, the most frames one burst takes, the torch's brightness
/// levels and the longest preset name.
///
/// Stability: stable since 1.2.
///
/// There is no default (decision 209): an app passes its options to ``NopeConfiguration`` and to
/// ``CameraModel``; ``SettingsPresets`` reads them from the settings' configuration. The model
/// applies them wherever a value reaches it, from an interface, a preset, Siri, Shortcuts or the
/// Apple Watch: a value that isn't offered is moved to the nearest offered one, or refused, as
/// each rule says.
///
/// Every list is checked when the options are made: it is not empty, it rises strictly, and each
/// entry is within the set bounds. What the lens reports at run time still limits what is offered
/// on it: an exposure bracket's frames are at most ``Lens/maxBracketedPhotoCount``, each frame's
/// ISO and shutter stay within the lens's ranges (``BracketSettings``), and the torch's level is
/// at most full. What stays fixed in the package: Interval Shooting's ranges
/// (``IntervalSettings/intervalRange``, ``IntervalSettings/countRange`` and
/// ``IntervalSettings/durationRange``), which every stored series is kept within; the self-timer's
/// longest countdown (``Countdown/longestSeconds``), which keeps the deadline's arithmetic from
/// overflowing; the torch's level range (``LightModel/torchLevelRange``), which is AVFoundation's;
/// and the starting values (``BracketSettings/standard``, ``FocusBracketSettings/standard``, the
/// astro run's ``AstroModel/defaultFrameCount`` and the torch's ``LightModel/defaultTorchLevel``),
/// which an app's factory settings and factory camera set.
///
/// ```swift
/// let drive = DriveOptions(
///     exposureBracketFrameCounts: [3, 5], exposureBracketSteps: [0.5, 1], focusBracketFrameCounts: [5, 10, 20],
///     astroFrameCounts: [10, 20, 40], listedIntervals: [2, 5, 10, 60], listedPhotoCounts: [5, 10, 100],
///     maximumBurstFrames: 20, torchLevels: [0.25, 1], maximumPresetNameLength: 30)!
/// ```
public struct DriveOptions: Equatable, Sendable {
    /// The fewest frames a bracket of either kind may offer: 2. A focus bracket's step between
    /// frames divides by one less than its frame count (``FocusBracketSettings/step``).
    public static let minimumBracketFrameCount = 2

    /// The fewest frames one burst may take: 2. One frame is a single photo.
    public static let minimumBurstFrames = 2

    /// The frame counts an exposure bracket offers, each up to the lens's
    /// ``Lens/maxBracketedPhotoCount`` (``exposureBracketFrameCounts(for:)``).
    public let exposureBracketFrameCounts: [Int]

    /// The steps between an exposure bracket's frames, in EV.
    public let exposureBracketSteps: [Double]

    /// The frame counts a focus bracket offers, each at most ``maximumBurstFrames``.
    public let focusBracketFrameCounts: [Int]

    /// The frame counts an astro run offers.
    public let astroFrameCounts: [Int]

    /// The intervals Interval Shooting lists, in seconds, each within
    /// ``IntervalSettings/intervalRange``.
    public let listedIntervals: [Double]

    /// The photo counts Interval Shooting lists, each within ``IntervalSettings/countRange``.
    public let listedPhotoCounts: [Int]

    /// The most frames one burst takes, held or started, and the most a Siri or Shortcuts request
    /// may ask for.
    public let maximumBurstFrames: Int

    /// The torch's brightness levels an interface offers, from dim to full, each within
    /// ``LightModel/torchLevelRange``.
    public let torchLevels: [Double]

    /// The longest name a preset may have, in characters.
    public let maximumPresetNameLength: Int

    /// Creates options, or `nil` when a value is outside its bounds. Every argument is required:
    /// the package chooses none.
    ///
    /// - Parameters:
    ///   - exposureBracketFrameCounts: An exposure bracket's frame counts, rising, each at least
    ///     ``minimumBracketFrameCount``.
    ///   - exposureBracketSteps: An exposure bracket's steps in EV, rising, each above 0 and finite.
    ///   - focusBracketFrameCounts: A focus bracket's frame counts, rising, each from
    ///     ``minimumBracketFrameCount`` to `maximumBurstFrames`.
    ///   - astroFrameCounts: An astro run's frame counts, rising, each at least 1.
    ///   - listedIntervals: Interval Shooting's listed intervals in seconds, rising, each within
    ///     ``IntervalSettings/intervalRange``.
    ///   - listedPhotoCounts: Interval Shooting's listed photo counts, rising, each within
    ///     ``IntervalSettings/countRange``.
    ///   - maximumBurstFrames: The most frames one burst takes, at least ``minimumBurstFrames``.
    ///   - torchLevels: The torch's levels, rising, each within ``LightModel/torchLevelRange``.
    ///   - maximumPresetNameLength: The longest preset name in characters, at least 1.
    public init?(
        exposureBracketFrameCounts: [Int], exposureBracketSteps: [Double], focusBracketFrameCounts: [Int],
        astroFrameCounts: [Int], listedIntervals: [Double], listedPhotoCounts: [Int], maximumBurstFrames: Int,
        torchLevels: [Double], maximumPresetNameLength: Int
    ) {
        guard maximumBurstFrames >= Self.minimumBurstFrames, maximumPresetNameLength >= 1,
            Self.isRising(exposureBracketFrameCounts, within: Self.minimumBracketFrameCount...Int.max),
            Self.isRising(exposureBracketSteps, within: Double.leastNonzeroMagnitude...Double.greatestFiniteMagnitude),
            Self.isRising(focusBracketFrameCounts, within: Self.minimumBracketFrameCount...maximumBurstFrames),
            Self.isRising(astroFrameCounts, within: 1...Int.max),
            Self.isRising(listedIntervals, within: IntervalSettings.intervalRange),
            Self.isRising(listedPhotoCounts, within: IntervalSettings.countRange),
            Self.isRising(torchLevels, within: LightModel.torchLevelRange)
        else { return nil }
        self.exposureBracketFrameCounts = exposureBracketFrameCounts
        self.exposureBracketSteps = exposureBracketSteps
        self.focusBracketFrameCounts = focusBracketFrameCounts
        self.astroFrameCounts = astroFrameCounts
        self.listedIntervals = listedIntervals
        self.listedPhotoCounts = listedPhotoCounts
        self.maximumBurstFrames = maximumBurstFrames
        self.torchLevels = torchLevels
        self.maximumPresetNameLength = maximumPresetNameLength
    }

    /// The exposure bracket frame counts a lens can take.
    ///
    /// - Parameter lens: The lens.
    /// - Returns: The members of ``exposureBracketFrameCounts`` up to the lens's
    ///   ``Lens/maxBracketedPhotoCount``; empty when it can't bracket.
    public func exposureBracketFrameCounts(for lens: Lens) -> [Int] {
        exposureBracketFrameCounts.filter { $0 <= lens.maxBracketedPhotoCount }
    }

    /// Whether a list is not empty, rises strictly, and has every entry in a range.
    ///
    /// - Parameters:
    ///   - values: The list.
    ///   - range: The bounds of each entry.
    /// - Returns: `true` when the list may be offered.
    static func isRising<Value: Comparable>(_ values: [Value], within range: ClosedRange<Value>) -> Bool {
        guard let first = values.first, range.contains(first) else { return false }
        return zip(values, values.dropFirst()).allSatisfy { earlier, later in earlier < later && range.contains(later) }
    }
}
