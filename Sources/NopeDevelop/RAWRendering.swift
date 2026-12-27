import CoreGraphics
import Foundation
import NopeCore

/// A RAW photo rendered to pixels, with the metadata it was read with.
struct RenderedRAW: @unchecked Sendable {
    /// The developed image, upright, 16 bits per channel, in Display P3.
    let image: CGImage
    /// The DNG's ImageIO properties, which `MetadataPlan` copies allowlisted values from.
    /// `@unchecked Sendable`: the dictionary is created once and never mutated.
    let properties: [String: Any]

    /// Pairs an image with its properties.
    ///
    /// - Parameters:
    ///   - image: The developed image.
    ///   - properties: The DNG's ImageIO properties.
    init(image: CGImage, properties: [String: Any]) {
        self.image = image
        self.properties = properties
    }
}

/// Renders a DNG to pixels, behind a protocol so ``RAWDeveloper`` can be tested with a fake.
///
/// `CoreImageRAWRenderer` implements it with Core Image's RAW filter; it needs a real Bayer DNG,
/// which can't be made in a unit test, so it is verified on a device (docs/TESTING.md).
protocol RAWRendering: Sendable {
    /// Renders a DNG for one copy.
    ///
    /// - Parameters:
    ///   - dng: The DNG's bytes.
    ///   - rendering: This copy's global tone curve amount and the look applied after it.
    /// - Returns: The upright image and the DNG's properties.
    /// - Throws: `CaptureError.developmentFailed` if the DNG can't be decoded or rendered.
    func render(_ dng: Data, rendering: CopyRendering) throws(CaptureError) -> RenderedRAW

    /// Renders a DNG for one copy, with the person's choice for lens correction.
    ///
    /// - Parameters:
    ///   - dng: The DNG's bytes.
    ///   - rendering: This copy's global tone curve amount and the look applied after it.
    ///   - lensCorrection: Whether the decoder corrects the pixels with the file's lens
    ///     correction, or `nil` for the app's own value (`DevelopedFileOptions.lensCorrection`).
    /// - Returns: The upright image and the DNG's properties.
    /// - Throws: `CaptureError.developmentFailed` if the DNG can't be decoded or rendered.
    func render(_ dng: Data, rendering: CopyRendering, lensCorrection: Bool?) throws(CaptureError) -> RenderedRAW
}

extension RAWRendering {
    /// Renders without a choice for lens correction: calls ``render(_:rendering:)``, for a
    /// renderer that has no lens correction, such as a test's.
    ///
    /// - Parameters:
    ///   - dng: The DNG's bytes.
    ///   - rendering: This copy's rendering.
    ///   - lensCorrection: Ignored.
    /// - Returns: The upright image and the DNG's properties.
    /// - Throws: `CaptureError.developmentFailed` if the DNG can't be decoded or rendered.
    func render(_ dng: Data, rendering: CopyRendering, lensCorrection: Bool?) throws(CaptureError) -> RenderedRAW {
        try render(dng, rendering: rendering)
    }
}
