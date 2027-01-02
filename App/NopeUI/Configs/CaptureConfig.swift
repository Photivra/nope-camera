import NopeCore

// How Photivra Nope Camera takes its photos (decisions 211, items A1 to A6 and A8 to A11, and
// 212). Honesty rule (AGENTS.md, rule 3): the app captures single-frame Bayer RAW on every lens
// that has it, with as little processing as the camera allows on the others; its statements that
// say so rest on these values. Whatever an app passes, the package keeps its own guarantees: the
// only RAW is one checked Bayer frame at `.speed` and zoom 1.0, and Apple ProRAW stays off.

/// Photivra Nope Camera's capture options.
enum CaptureConfig {
    /// As little processing as the camera allows, written out, as in 1.1.0 (the values of
    /// `CaptureOptions.leastProcessing`), with the processed photo saved at maximum quality.
    ///
    /// - A Bayer RAW session asks for zero shutter lag and responsive capture (decision 58), which
    ///   change when the next photo can start, never what a photo is.
    /// - A lens without Bayer RAW takes its processed photo at `.speed`, with zero shutter lag,
    ///   responsive capture, fast capture prioritization, constant color and content-aware
    ///   distortion correction off.
    /// - That processed photo's HEIF or JPEG is compressed at `CompressionQuality.maximum`
    ///   (`AVVideoQualityKey` 1.0): the maintainer's decision of 2026-12-19, "Yes max everywhere in
    ///   app". `AVVideoSettings.h` says that with HEIC 1.0 "indicates lossless compression", so
    ///   these files are larger than the camera's own default (1.1.0 passed no quality). It changes
    ///   only how the file is compressed, not what the camera does to the picture.
    /// - Brackets leave lens stabilization at its default, off: a bracket is steadied only while the
    ///   person has Optical Stabilization on, which each photo's request carries.
    /// - Each lens uses its first Bayer format, and HEIF where it offers HEVC, otherwise JPEG.
    /// - Every lens with Bayer RAW captures it.
    /// - Where the front camera offers more than one view (0.5× and 1× on the iPad Air (5th
    ///   generation)), only the uncropped one is offered, as the only front camera, with no
    ///   setting (issue #297, the maintainer's decision of 2026-12-15): the app never zooms
    ///   digitally. On the iPad Air (5th generation) that is the 0.5× view, of which 1× is a crop
    ///   (measured 2026-12-11, docs/TESTING.md, "Two front cameras on a device").
    ///
    /// For another app: any other values; with `.processedAlways`, or with any processing switch
    /// on, the processed photos are that app's own processing to describe. Responsive capture
    /// without zero shutter lag is refused, and this app's unit tests would stop at it.
    static let options = CaptureOptions(
        raw: RAWSessionOptions(zeroShutterLag: true, responsiveCapture: true)!,
        processed: ProcessedCaptureOptions(
            qualityPrioritization: .speed, zeroShutterLag: false, responsiveCapture: false,
            fastCapturePrioritization: false, constantColor: false, contentAwareDistortionCorrection: false,
            compressionQuality: .maximum)!,
        stabilizesBrackets: false,
        preferredBayerFormats: [],
        processedContainer: .heifWhereAvailable,
        preference: .bayerRAWWhereAvailable,
        frontLenses: .uncroppedOnly)
}
