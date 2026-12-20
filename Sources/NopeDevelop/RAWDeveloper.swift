import Foundation
import NopeCore

/// Develops HEIF and JPEG files from a RAW photo, with metadata built from the allowlist.
///
/// The RAW is rendered with the app's `DevelopmentOptions` (``CoreImageRAWRenderer``; with
/// `DevelopmentOptions/neutral`, noise reduction, sharpening and local tone mapping turned off;
/// issue #1, "Formats"), then given the app's own look, if any (``CopyLookFilter``: a tone curve,
/// then a color table; decision 208), and encoded with the system encoders
/// (``PhotoEncoder``, ``EncodingSettings``). The new file's metadata is built by
/// `MetadataPlan` from the DNG's own properties, which already passed through the allowlist
/// at capture, and its orientation is 1 (up) because the rendered image is upright.
public struct RAWDeveloper: PhotoDeveloping {
    /// Renders the DNG.
    private let renderer: any RAWRendering

    /// Creates the app's developer, with Core Image.
    ///
    /// - Parameter options: The app's development options (`NopeConfiguration/development`).
    ///   Required: the package has no default.
    public init(options: DevelopmentOptions) {
        self.init(renderer: CoreImageRAWRenderer(options: options))
    }

    /// Creates a developer with another renderer. Tests pass a fake.
    ///
    /// - Parameter renderer: Renders the DNG.
    init(renderer: any RAWRendering) {
        self.renderer = renderer
    }

    /// The orientation of a developed file: up, because the renderer applies the DNG's
    /// orientation to the pixels (EXIF `Orientation` value 1).
    static let uprightOrientation = 1

    /// Develops a HEIF or JPEG from a DNG.
    ///
    /// - Parameters:
    ///   - raw: The DNG.
    ///   - format: `PhotoFormat.heif` or `PhotoFormat.jpeg`.
    ///   - look: The tone of the developed file.
    ///   - metadata: The plan the file's metadata is built from.
    /// - Returns: The developed file.
    /// - Throws: `CaptureError.developmentFailed` if `format` is RAW, or rendering or encoding
    ///   fails.
    public func develop(
        _ raw: PhotoFile, to format: PhotoFormat, look: DevelopedLook, metadata: MetadataPlan
    ) async throws(CaptureError) -> PhotoFile {
        try await develop(raw, to: format, look: look, options: DevelopedFileOptions(), metadata: metadata)
    }

    /// Develops a HEIF or JPEG from a DNG with the person's encoding options.
    ///
    /// - Parameters:
    ///   - raw: The DNG.
    ///   - format: `PhotoFormat.heif` or `PhotoFormat.jpeg`.
    ///   - look: The tone of the developed file.
    ///   - options: The compression, HEIF bit depth and color space (issue #57).
    ///   - metadata: The plan the file's metadata is built from.
    /// - Returns: The developed file.
    /// - Throws: `CaptureError.developmentFailed` if `format` is RAW, or rendering or encoding
    ///   fails.
    public func develop(
        _ raw: PhotoFile, to format: PhotoFormat, look: DevelopedLook, options: DevelopedFileOptions,
        metadata: MetadataPlan
    ) async throws(CaptureError) -> PhotoFile {
        guard let settings = EncodingSettings(format: format, options: options) else { throw .developmentFailed }
        let rendered = try renderer.render(raw.data, look: look)
        let properties = metadata.properties(
            for: format, from: rendered.properties, orientation: Self.uprightOrientation)
        let data = try PhotoEncoder.encode(rendered.image, settings: settings, properties: properties)
        return PhotoFile(format: format, data: data)
    }
}
