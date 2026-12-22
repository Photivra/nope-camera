import Foundation

/// How one developed HEIF or JPEG copy is rendered: the RAW decoder's global tone curve amount and
/// the look applied after it, chosen for each copy rather than once for the app (picture styles,
/// decisions PS23 and PS24).
///
/// Stability: stable since 1.2.
///
/// The save path can develop two copies of one RAW with different values: for example a styled
/// copy with ``toneCurveAmount`` 1 and a table, and an unmodified copy with ``neutral``. The RAW
/// decoder's other processing (noise reduction, sharpening, lens correction and the rest of
/// ``DevelopmentOptions``) stays the app's, the same for every copy. The RAW file is never changed.
///
/// ```swift
/// let styled = CopyRendering(toneCurveAmount: 1, look: CopyLook(
///     toneCurve: nil, colorTable: style, colorTableSpace: .sRGB, profileName: nil, dngLookTableSize: nil))
/// let unmodified = CopyRendering.neutral
/// ```
public struct CopyRendering: Equatable, Sendable {
    /// The decoder's global tone curve, from 0 (none: a linear response) to 1 (the full curve,
    /// the decoder's default). It is `CIRAWFilter`'s `boostAmount`. A value outside 0 to 1 is
    /// read as the nearer end; not a number is read as 0.
    public var toneCurveAmount: Double {
        didSet { toneCurveAmount = DevelopmentOptions.unit(toneCurveAmount) }
    }

    /// The tone curve and color table applied after the decoder, or ``CopyLook/none``.
    public var look: CopyLook

    /// Creates a copy's rendering. Both values are required: the package chooses neither.
    ///
    /// - Parameters:
    ///   - toneCurveAmount: The decoder's global tone curve, 0 to 1.
    ///   - look: The look applied after the decoder.
    public init(toneCurveAmount: Double, look: CopyLook) {
        self.toneCurveAmount = DevelopmentOptions.unit(toneCurveAmount)
        self.look = look
    }

    /// Creates the rendering a ``DevelopedLook`` has always meant: the full global tone curve for
    /// ``DevelopedLook/standard`` and none for ``DevelopedLook/flat``, with a look after it.
    ///
    /// - Parameters:
    ///   - developedLook: The person's Look.
    ///   - look: The look applied after the decoder.
    public init(developedLook: DevelopedLook, look: CopyLook) {
        self.init(toneCurveAmount: developedLook == .flat ? 0 : 1, look: look)
    }

    /// No global tone curve and no look: the Neutral development of an unmodified copy.
    public static let neutral = CopyRendering(toneCurveAmount: 0, look: .none)
}

/// A developer that renders each copy with its own ``CopyRendering``, so one RAW can give a styled
/// and an unmodified copy (decisions PS23 and PS24). The package's `RAWDeveloper` is one.
///
/// Stability: stable since 1.2.
public protocol PerCopyPhotoDeveloping: PhotoDeveloping {
    /// Develops a file from the RAW with the given rendering and encoding options.
    ///
    /// - Parameters:
    ///   - raw: The DNG, with its metadata already built from the allowlist.
    ///   - format: ``PhotoFormat/heif`` or ``PhotoFormat/jpeg``.
    ///   - rendering: This copy's tone curve amount and look.
    ///   - options: The compression, HEIF bit depth and color space.
    ///   - metadata: The plan the new file's metadata is built from.
    /// - Returns: The developed file.
    /// - Throws: ``CaptureError/developmentFailed`` if the RAW can't be developed or encoded.
    func develop(
        _ raw: PhotoFile, to format: PhotoFormat, rendering: CopyRendering, options: DevelopedFileOptions,
        metadata: MetadataPlan
    ) async throws(CaptureError) -> PhotoFile
}
