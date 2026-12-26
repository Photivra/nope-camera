import Foundation

/// How the package's capture backend takes photos: the switches it asks the camera for on a
/// Bayer RAW session and on the processed path, which RAW and processed formats a lens uses, and
/// whether a lens that has Bayer RAW uses it (decision 211, items A1 to A6 and A8 to A11), and
/// which front lenses the camera offers (issue #297).
///
/// Stability: stable since 1.2.
///
/// There is no default (decision 209): an app passes its options to ``NopeConfiguration`` and to
/// the package's backend (`AVFoundationCaptureBackend(brand:capture:)` in NopeCapture).
/// ``leastProcessing`` is the one named value: as little processing as the camera allows.
///
/// What stays fixed whatever an app sets (the package's guarantees): the only RAW is single-frame
/// Bayer RAW, and Apple ProRAW is off and never counts as a lens's RAW; a Bayer RAW photo is taken
/// at `.speed` and at zoom 1.0, as Apple's Bayer RAW rules require (`AVCapturePhotoOutput.h`),
/// whatever ``processed`` says; every photo of a RAW capture is checked to be one unmerged Bayer
/// frame before it is accepted, and a camera whose photo fails has zero shutter lag turned off for
/// as long as the app runs; deferred delivery stays off; and no depth data, Live Photo, embedded
/// thumbnail, preview image or matte is asked for.
///
/// Honesty: with any processing switch on, a processed photo is not "as little processing as the
/// camera allows". Such a statement is the app's own (decision 209, question 2 (a)). The signed
/// claim's sentences stay the package's, chosen from what the capture did (decision 211,
/// question 9).
public struct CaptureOptions: Equatable, Sendable {
    /// The switches of a session on a lens's Bayer RAW (items A2 and A3).
    public var raw: RAWSessionOptions

    /// The switches of the processed path: a lens without Bayer RAW, or every lens with
    /// ``CapturePreference/processedAlways`` (items A1 to A6).
    public var processed: ProcessedCaptureOptions

    /// Whether the lens is stabilized during a manual exposure bracket, where the photo output
    /// supports it (`AVCapturePhotoBracketSettings.isLensStabilizationEnabled`, applied only where
    /// `isLensStabilizationDuringBracketedCaptureSupported`; item A8). Each frame is still its own
    /// photo; nothing is merged.
    public var stabilizesBrackets: Bool

    /// The Bayer RAW pixel formats a lens should use, as four-character codes (such as `bgg4`) in
    /// order of preference (item A9). The first one the lens lists is used; when it lists none of
    /// them, or the list is empty, the lens uses the first Bayer format it lists. Only Bayer
    /// formats are looked at: a code of any other format never matches.
    public var preferredBayerFormats: [String]

    /// The file a processed photo is saved in (item A10).
    public var processedContainer: ProcessedContainerPreference

    /// Whether a lens that has Bayer RAW captures it (item A11).
    public var preference: CapturePreference

    /// Which front lenses the backend reports where the front camera offers more than one view,
    /// such as 0.5× and 1× on the iPad Air (5th generation) (issue #297;
    /// ``Lens/offered(_:front:)``).
    public var frontLenses: FrontLensOffer

    /// Creates the options. Every argument is required: the package chooses none.
    ///
    /// - Parameters:
    ///   - raw: The switches of a Bayer RAW session.
    ///   - processed: The switches of the processed path.
    ///   - stabilizesBrackets: Whether brackets ask for lens stabilization where it is supported.
    ///   - preferredBayerFormats: Four-character codes of the Bayer formats to prefer, in order,
    ///     or none for each lens's first Bayer format.
    ///   - processedContainer: The processed photo's file.
    ///   - preference: Whether a lens with Bayer RAW captures it.
    ///   - frontLenses: Which front lenses are offered where the front camera offers more than
    ///     one view.
    public init(
        raw: RAWSessionOptions, processed: ProcessedCaptureOptions, stabilizesBrackets: Bool,
        preferredBayerFormats: [String], processedContainer: ProcessedContainerPreference,
        preference: CapturePreference, frontLenses: FrontLensOffer
    ) {
        self.raw = raw
        self.processed = processed
        self.stabilizesBrackets = stabilizesBrackets
        self.preferredBayerFormats = preferredBayerFormats
        self.processedContainer = processedContainer
        self.preference = preference
        self.frontLenses = frontLenses
    }

    /// As little processing as the camera allows: the capture the package has always made.
    ///
    /// - A lens with Bayer RAW captures it, on a session that asks for zero shutter lag and
    ///   responsive capture (decision 58), which change when the next photo can start, never what
    ///   a photo is.
    /// - The processed path is at `.speed`, with zero shutter lag, responsive capture, fast
    ///   capture prioritization, constant color and content-aware distortion correction off, and
    ///   the camera's own compression (``CompressionQuality/systemDefault``).
    /// - Brackets keep lens stabilization at the system's default, off.
    /// - Each lens uses its first Bayer format, and HEIF where it offers HEVC, otherwise JPEG.
    /// - Every front lens the system reports is offered (``FrontLensOffer/everyChoice``), as the
    ///   package always did.
    public static let leastProcessing = CaptureOptions(
        raw: RAWSessionOptions(zeroShutterLag: true, responsiveCapture: true)!,
        processed: ProcessedCaptureOptions(
            qualityPrioritization: .speed, zeroShutterLag: false, responsiveCapture: false,
            fastCapturePrioritization: false, constantColor: false, contentAwareDistortionCorrection: false,
            compressionQuality: .systemDefault)!,
        stabilizesBrackets: false, preferredBayerFormats: [], processedContainer: .heifWhereAvailable,
        preference: .bayerRAWWhereAvailable, frontLenses: .everyChoice)
}

/// The switches of a capture session on a lens's Bayer RAW (decision 211, items A2 and A3).
///
/// Stability: stable since 1.2.
///
/// They change when the next photo can start, never what a photo is: every photo still asks for
/// one Bayer RAW frame at `.speed`, and is checked to be one unmerged Bayer frame before it is
/// accepted. Fast capture prioritization, constant color and content-aware distortion correction
/// are not offered here: the single-frame check refuses a photo taken with the first or the last,
/// and RAW requires constant color off.
public struct RAWSessionOptions: Equatable, Sendable {
    /// Whether the session asks for zero shutter lag (`AVCapturePhotoOutput.isZeroShutterLagEnabled`),
    /// applied only where the output reports it supported and turned off for a camera whose photo
    /// was refused by the single-frame check.
    public let zeroShutterLag: Bool

    /// Whether the session asks for responsive capture
    /// (`AVCapturePhotoOutput.isResponsiveCaptureEnabled`), applied only where the output reports
    /// it supported and only with zero shutter lag on.
    public let responsiveCapture: Bool

    /// Creates the options, or `nil` for a combination Apple doesn't allow.
    ///
    /// - Parameters:
    ///   - zeroShutterLag: Whether zero shutter lag is asked for.
    ///   - responsiveCapture: Whether responsive capture is asked for.
    /// - Returns: `nil` when responsive capture is asked for without zero shutter lag:
    ///   "Responsive capture is only supported when zero shutter lag is enabled"
    ///   (`AVCapturePhotoOutput.h`, `responsiveCaptureSupported`).
    public init?(zeroShutterLag: Bool, responsiveCapture: Bool) {
        guard CaptureOptions.allowsResponsiveCapture(responsiveCapture, zeroShutterLag: zeroShutterLag) else {
            return nil
        }
        self.zeroShutterLag = zeroShutterLag
        self.responsiveCapture = responsiveCapture
    }
}

/// The switches of the processed path: the photo of a lens without Bayer RAW, or of every lens
/// with ``CapturePreference/processedAlways`` (decision 211, items A1 to A6).
///
/// Stability: stable since 1.2.
public struct ProcessedCaptureOptions: Equatable, Sendable {
    /// The photo output's maximum and every processed photo's prioritization
    /// (`AVCapturePhotoOutput.maxPhotoQualityPrioritization`,
    /// `AVCapturePhotoSettings.photoQualityPrioritization`; item A1). Each photo asks for the
    /// session's own value, so it never asks for more than the output's maximum allows.
    public let qualityPrioritization: CaptureQuality

    /// Whether the session asks for zero shutter lag (item A2), where the output supports it.
    public let zeroShutterLag: Bool

    /// Whether the session asks for responsive capture (item A3), where the output supports it and
    /// only with zero shutter lag on.
    public let responsiveCapture: Bool

    /// Whether the output may lower a photo's quality during rapid captures
    /// (`AVCapturePhotoOutput.isFastCapturePrioritizationEnabled`, applied only where the output
    /// reports it supported; item A4).
    public let fastCapturePrioritization: Bool

    /// Whether flash-based color correction is on (`isConstantColorEnabled`, applied only where
    /// the output supports it; item A5).
    public let constantColor: Bool

    /// Whether content-aware distortion correction is on
    /// (`isContentAwareDistortionCorrectionEnabled` on the output, where it is supported, and
    /// `isAutoContentAwareDistortionCorrectionEnabled` on each photo; item A6).
    public let contentAwareDistortionCorrection: Bool

    /// How the camera compresses the processed photo's HEIF or JPEG (the maintainer's decision of
    /// 2026-12-19, under decision 211): `AVVideoQualityKey` in the `AVVideoCompressionPropertiesKey`
    /// of the photo's format, which `AVCapturePhotoOutput.h` documents for a compressed photo format
    /// ("the AVVideoCompressionPropertiesKey is also supported, with a payload dictionary containing
    /// a single AVVideoQualityKey", `photoSettingsWithFormat:`). ``CompressionQuality/systemDefault``
    /// passes no quality, so the camera uses its own; any other value passes
    /// ``CompressionQuality/lossyCompressionQuality``. `AVVideoSettings.h` gives the range, 0.0 to
    /// 1.0, and says that with HEIC 1.0 "indicates lossless compression". It never applies to a
    /// Bayer RAW photo, which has no processed format.
    public let compressionQuality: CompressionQuality

    /// Creates the options, or `nil` for a combination Apple doesn't allow.
    ///
    /// - Parameters:
    ///   - qualityPrioritization: The prioritization of the processed path.
    ///   - zeroShutterLag: Whether zero shutter lag is asked for.
    ///   - responsiveCapture: Whether responsive capture is asked for.
    ///   - fastCapturePrioritization: Whether fast capture prioritization is on.
    ///   - constantColor: Whether constant color is on.
    ///   - contentAwareDistortionCorrection: Whether content-aware distortion correction is on.
    ///   - compressionQuality: How the camera compresses the processed photo.
    /// - Returns: `nil` when responsive capture is asked for without zero shutter lag
    ///   (`AVCapturePhotoOutput.h`, `responsiveCaptureSupported`).
    public init?(
        qualityPrioritization: CaptureQuality, zeroShutterLag: Bool, responsiveCapture: Bool,
        fastCapturePrioritization: Bool, constantColor: Bool, contentAwareDistortionCorrection: Bool,
        compressionQuality: CompressionQuality
    ) {
        guard CaptureOptions.allowsResponsiveCapture(responsiveCapture, zeroShutterLag: zeroShutterLag) else {
            return nil
        }
        self.qualityPrioritization = qualityPrioritization
        self.zeroShutterLag = zeroShutterLag
        self.responsiveCapture = responsiveCapture
        self.fastCapturePrioritization = fastCapturePrioritization
        self.constantColor = constantColor
        self.contentAwareDistortionCorrection = contentAwareDistortionCorrection
        self.compressionQuality = compressionQuality
    }
}

extension CaptureOptions {
    /// Whether a session may ask for responsive capture: only with zero shutter lag, which Apple
    /// requires ("Responsive capture is only supported when zero shutter lag is enabled",
    /// `AVCapturePhotoOutput.h`).
    ///
    /// - Parameters:
    ///   - responsiveCapture: Whether responsive capture is asked for.
    ///   - zeroShutterLag: Whether zero shutter lag is asked for.
    /// - Returns: `false` only for responsive capture without zero shutter lag.
    static func allowsResponsiveCapture(_ responsiveCapture: Bool, zeroShutterLag: Bool) -> Bool {
        !responsiveCapture || zeroShutterLag
    }
}

/// How much processing time the camera may spend on a processed photo
/// (`AVCapturePhotoOutput.QualityPrioritization`; decision 211, item A1).
///
/// Stability: stable since 1.2.
///
/// The package maps it to AVFoundation in NopeCapture. Which system processing each level lets
/// the camera use is Apple's to decide; `.speed` asks for the least.
public enum CaptureQuality: Equatable, Sendable, CaseIterable {
    /// The least processing time: `.speed`.
    case speed
    /// `.balanced`.
    case balanced
    /// The most processing time: `.quality`. The system may combine several frames into one
    /// photo where the device does that.
    case quality
}

/// The file a processed photo is saved in (decision 211, item A10).
///
/// Stability: stable since 1.2.
public enum ProcessedContainerPreference: Equatable, Sendable, CaseIterable {
    /// HEIF where the lens offers HEVC, otherwise JPEG.
    case heifWhereAvailable
    /// JPEG on every lens.
    case jpeg
}

/// Whether a lens that has Bayer RAW captures it (decision 211, item A11).
///
/// Stability: stable since 1.2.
public enum CapturePreference: Equatable, Sendable, CaseIterable {
    /// A lens with Bayer RAW captures single-frame Bayer RAW; a lens without it captures its
    /// processed photo.
    case bayerRAWWhereAvailable
    /// Every lens captures its processed photo, as a lens without Bayer RAW does. The signed
    /// claim of a photo from a lens that has Bayer RAW then says it was processed by the device's
    /// camera, without saying the lens can't save RAW.
    case processedAlways
}

/// Which front lenses the camera offers where the front camera offers more than one view, such as
/// 0.5× and 1× on the iPad Air (5th generation) (issue #297).
///
/// Stability: stable since 1.2.
public enum FrontLensOffer: Equatable, Sendable, CaseIterable {
    /// Every front lens the system reports.
    case everyChoice
    /// One front lens where the front lenses are views of one front camera
    /// (``Lens/frontChoices(in:)``): the widest, which is not a crop of another
    /// (``Lens/offered(_:front:)``), offered as the device's only front camera. Front cameras beside different displays, such as the iPhone
    /// Duo's, are separate cameras, and each is kept.
    case uncroppedOnly
}
