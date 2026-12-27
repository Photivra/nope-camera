import Foundation

/// The processing of the HEIF and JPEG copies an app develops from the single-frame Bayer RAW:
/// the RAW decoder's noise reduction, sharpening, lens correction, detail, moiré reduction, local
/// contrast and local tone mapping (decision 210; decision 211, item A12), the decoder's global
/// tone curve (``toneCurveAmount``; decision 211, question 2 (a)), and the app's own ``look``, a
/// tone curve and a color table applied after them (decision 208).
///
/// Stability: stable since 1.2.
///
/// There is no default (decision 209): an app passes its options to ``NopeConfiguration`` and to
/// the package's developer (`RAWDeveloper(options:)` in NopeDevelop). ``neutral`` turns every step
/// off, gives no global tone curve and no look. The RAW file (DNG) is never changed by these values; its lens-correction opcodes stay
/// under the person's Lens Corrections detail.
///
/// Honesty: a copy made with any step on is not "as little processing as the camera allows". Such
/// a statement is the app's own (decision 209, question 2 (a)); the package checks none.
///
/// Each amount is kept in its range: a value below it is read as its lowest, above it as its
/// highest. The names follow `CIRAWFilter`'s properties, which NopeDevelop sets where the decoder
/// supports them for the file.
public struct DevelopmentOptions: Equatable, Sendable {
    /// The highest detail amount accepted. `CIRAWFilter` documents no upper bound for
    /// `detailAmount`; 1 keeps it in the range of the other amounts. An assumption, to be measured
    /// before an app offers more.
    public static let maximumDetail = 1.0

    /// Luminance noise reduction, 0 (none) to 1 (`luminanceNoiseReductionAmount`).
    public var luminanceNoiseReduction: Double {
        didSet { luminanceNoiseReduction = Self.unit(luminanceNoiseReduction) }
    }
    /// Color noise reduction, 0 (none) to 1 (`colorNoiseReductionAmount`).
    public var colorNoiseReduction: Double {
        didSet { colorNoiseReduction = Self.unit(colorNoiseReduction) }
    }
    /// Sharpening, 0 (none) to 1 (`sharpnessAmount`).
    public var sharpness: Double {
        didSet { sharpness = Self.unit(sharpness) }
    }
    /// Whether the decoder applies the file's lens correction to the copy's pixels
    /// (`isLensCorrectionEnabled`).
    public var lensCorrection: Bool
    /// Detail enhancement, 0 (none) to ``maximumDetail`` (`detailAmount`).
    public var detail: Double {
        didSet { detail = Self.clamped(detail, to: 0...Self.maximumDetail) }
    }
    /// Moiré reduction, 0 (none) to 1 (`moireReductionAmount`).
    public var moireReduction: Double {
        didSet { moireReduction = Self.unit(moireReduction) }
    }
    /// Local contrast at the edges, 0 (none) to 1 (`contrastAmount`).
    public var localContrast: Double {
        didSet { localContrast = Self.unit(localContrast) }
    }
    /// Local tone mapping, 0 (none) to 1 (`localToneMapAmount`).
    public var localToneMapping: Double {
        didSet { localToneMapping = Self.unit(localToneMapping) }
    }
    /// The decoder's global tone curve, from 0 (none: a linear response) to 1 (the full curve,
    /// the decoder's default for the camera); `CIRAWFilter`'s `boostAmount`. It applies to every
    /// copy without a picture style of its own (``CopyRendering``). Decision 211, question 2 (a):
    /// the package has no default and no look of its own; an app that wants its copies to look
    /// like a normal photo passes 1, and one that wants the linear development passes 0.
    public var toneCurveAmount: Double {
        didSet { toneCurveAmount = Self.unit(toneCurveAmount) }
    }
    /// The app's own tone curve and color table, applied after the decoder's processing, or
    /// ``CopyLook/none``.
    public var look: CopyLook

    /// Creates the options. Every argument is required: the package chooses none.
    ///
    /// - Parameters:
    ///   - luminanceNoiseReduction: 0 to 1.
    ///   - colorNoiseReduction: 0 to 1.
    ///   - sharpness: 0 to 1.
    ///   - lensCorrection: Whether the copy's pixels are lens-corrected.
    ///   - detail: 0 to ``maximumDetail``.
    ///   - moireReduction: 0 to 1.
    ///   - localContrast: 0 to 1.
    ///   - localToneMapping: 0 to 1.
    ///   - toneCurveAmount: The decoder's global tone curve, 0 (none) to 1 (full).
    ///   - look: The app's tone curve and color table, or ``CopyLook/none``.
    public init(
        luminanceNoiseReduction: Double, colorNoiseReduction: Double, sharpness: Double, lensCorrection: Bool,
        detail: Double, moireReduction: Double, localContrast: Double, localToneMapping: Double,
        toneCurveAmount: Double, look: CopyLook
    ) {
        self.luminanceNoiseReduction = Self.unit(luminanceNoiseReduction)
        self.colorNoiseReduction = Self.unit(colorNoiseReduction)
        self.sharpness = Self.unit(sharpness)
        self.lensCorrection = lensCorrection
        self.detail = Self.clamped(detail, to: 0...Self.maximumDetail)
        self.moireReduction = Self.unit(moireReduction)
        self.localContrast = Self.unit(localContrast)
        self.localToneMapping = Self.unit(localToneMapping)
        self.toneCurveAmount = Self.unit(toneCurveAmount)
        self.look = look
    }

    /// Every step off, no global tone curve and no look: the Neutral development, linear to the
    /// scene (decision 207).
    public static let neutral = DevelopmentOptions(
        luminanceNoiseReduction: 0, colorNoiseReduction: 0, sharpness: 0, lensCorrection: false, detail: 0,
        moireReduction: 0, localContrast: 0, localToneMapping: 0, toneCurveAmount: 0, look: .none)

    /// Whether every step is off, with no tone curve and no look, as in ``neutral``.
    public var isNeutral: Bool {
        self == .neutral
    }

    /// A value kept in 0...1.
    ///
    /// - Parameter value: The value.
    /// - Returns: The value, or the nearer end of the range.
    static func unit(_ value: Double) -> Double {
        clamped(value, to: 0...1)
    }

    /// A value kept in a range; not a number is read as the lowest.
    ///
    /// - Parameters:
    ///   - value: The value.
    ///   - range: The range.
    /// - Returns: The value, or the nearer end of the range.
    static func clamped(_ value: Double, to range: ClosedRange<Double>) -> Double {
        value.isNaN ? range.lowerBound : min(max(value, range.lowerBound), range.upperBound)
    }
}
