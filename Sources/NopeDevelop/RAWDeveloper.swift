import Foundation
import NopeCore

/// Develops HEIF and JPEG files from a RAW photo, with metadata built from the allowlist.
///
/// Stability: stable since 1.2.
///
/// The RAW is rendered with the app's `DevelopmentOptions` (``CoreImageRAWRenderer``; with
/// `DevelopmentOptions/neutral`, noise reduction, sharpening and local tone mapping turned off;
/// issue #1, "Formats"), then given the app's own look, if any (``CopyLookFilter``: a tone curve,
/// then a color table; decision 208), and encoded with the system encoders
/// (``PhotoEncoder``, ``EncodingSettings``). The new file's metadata is built by
/// `MetadataPlan` from the DNG's own properties, which already passed through the allowlist
/// at capture, and its orientation is 1 (up) because the rendered image is upright.
///
/// Each copy can be rendered with its own tone curve amount and look
/// (``develop(_:to:rendering:options:metadata:)``, decisions PS23 and PS24), so one RAW can give a
/// styled and an unmodified copy. The other methods render with the app's own tone curve amount
/// and look (`DevelopmentOptions/toneCurveAmount` and `DevelopmentOptions/look`; decision 211,
/// question 2 (a)).
public struct RAWDeveloper: PerCopyPhotoDeveloping {
    /// Renders the DNG.
    private let renderer: any RAWRendering

    /// The rendering of a copy without its own: the app's tone curve amount and look
    /// (`CopyRendering(_:)`).
    let appRendering: CopyRendering

    /// Creates the app's developer, with Core Image.
    ///
    /// - Parameter options: The app's development options (`NopeConfiguration/development`).
    ///   Required: the package has no default.
    public init(options: DevelopmentOptions) {
        self.init(renderer: CoreImageRAWRenderer(options: options), appRendering: CopyRendering(options))
    }

    /// Creates a developer with another renderer. Tests pass a fake.
    ///
    /// - Parameters:
    ///   - renderer: Renders the DNG.
    ///   - appRendering: The rendering of a copy without its own; `CopyRendering.neutral` unless
    ///     given.
    init(renderer: any RAWRendering, appRendering: CopyRendering = .neutral) {
        self.renderer = renderer
        self.appRendering = appRendering
    }

    /// The orientation of a developed file: up, because the renderer applies the DNG's
    /// orientation to the pixels (EXIF `Orientation` value 1).
    static let uprightOrientation = 1

    /// Develops a HEIF or JPEG from a DNG with the app's rendering.
    ///
    /// - Parameters:
    ///   - raw: The DNG.
    ///   - format: `PhotoFormat.heif` or `PhotoFormat.jpeg`.
    ///   - metadata: The plan the file's metadata is built from.
    /// - Returns: The developed file.
    /// - Throws: `CaptureError.developmentFailed` if `format` is RAW, or rendering or encoding
    ///   fails.
    public func develop(
        _ raw: PhotoFile, to format: PhotoFormat, metadata: MetadataPlan
    ) async throws(CaptureError) -> PhotoFile {
        try await develop(raw, to: format, options: DevelopedFileOptions(), metadata: metadata)
    }

    /// Develops a HEIF or JPEG from a DNG with the app's rendering and the person's encoding
    /// options.
    ///
    /// - Parameters:
    ///   - raw: The DNG.
    ///   - format: `PhotoFormat.heif` or `PhotoFormat.jpeg`.
    ///   - options: The compression, HEIF bit depth and color space (issue #57).
    ///   - metadata: The plan the file's metadata is built from.
    /// - Returns: The developed file.
    /// - Throws: `CaptureError.developmentFailed` if `format` is RAW, or rendering or encoding
    ///   fails.
    public func develop(
        _ raw: PhotoFile, to format: PhotoFormat, options: DevelopedFileOptions, metadata: MetadataPlan
    ) async throws(CaptureError) -> PhotoFile {
        try await develop(raw, to: format, rendering: appRendering, options: options, metadata: metadata)
    }

    /// Develops a HEIF or JPEG from a DNG with this copy's own rendering and the person's
    /// encoding options (decisions PS23 and PS24).
    ///
    /// - Parameters:
    ///   - raw: The DNG. It is only read.
    ///   - format: `PhotoFormat.heif` or `PhotoFormat.jpeg`.
    ///   - rendering: This copy's global tone curve amount and look.
    ///   - options: The compression, HEIF bit depth and color space (issue #57).
    ///   - metadata: The plan the file's metadata is built from.
    /// - Returns: The developed file.
    /// - Throws: `CaptureError.developmentFailed` if `format` is RAW, or rendering or encoding
    ///   fails.
    public func develop(
        _ raw: PhotoFile, to format: PhotoFormat, rendering: CopyRendering, options: DevelopedFileOptions,
        metadata: MetadataPlan
    ) async throws(CaptureError) -> PhotoFile {
        guard let settings = EncodingSettings(format: format, options: options) else { throw .developmentFailed }
        let rendered = try renderer.render(raw.data, rendering: rendering, lensCorrection: options.lensCorrection)
        let source = DNGTimeZone.adding(to: rendered.properties, from: raw.data, metadata: metadata)
        let properties = metadata.properties(for: format, from: source, orientation: Self.uprightOrientation)
        let data = try PhotoEncoder.encode(rendered.image, settings: settings, properties: properties)
        return PhotoFile(format: format, data: data)
    }
}
