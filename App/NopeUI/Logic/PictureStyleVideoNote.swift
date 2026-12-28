import NopeCore

// What Settings > LUTs says about video (issue #362). App logic under the coverage gate
// (App/NopeUI/Logic/).

/// The note on Settings > LUTs about video: standard video, "HEVC · Processed", is recorded through the
/// LUT in use (decision V10, docs/plans/1.3.0.md, group VP). Log and RAW video never
/// do, and Log video has its own preview, Viewfinder Look.
enum PictureStyleVideoNote: Equatable, Sendable {
    /// Standard video gets the LUT, and the device records no Log video, so it has no Viewfinder Look.
    case processedVideo
    /// Standard video gets the LUT, and Viewfinder Look can show the device's Log video through one.
    case processedVideoAndViewfinderLook

    /// The note for a device, or `nil` where no video it records can get a LUT.
    ///
    /// - Parameter capabilities: What the device can record.
    init?(capabilities: VideoCapabilities) {
        let formats = Set(capabilities.options.values.joined().map(\.format))
        guard formats.contains(where: \.takesPictureStyles) else { return nil }
        self = formats.contains { $0.logCurve != nil } ? .processedVideoAndViewfinderLook : .processedVideo
    }

    /// The rows of Photos and Video on Settings > LUTs, in order.
    var uses: [PictureStyleUse] {
        switch self {
        case .processedVideo: [.copies, .rawPhotos, .processedVideo]
        case .processedVideoAndViewfinderLook: [.copies, .rawPhotos, .processedVideo, .logAndRAWVideo]
        }
    }
}

/// A kind of file Settings > LUTs has a row for, with what a LUT does to it.
enum PictureStyleUse: String, Sendable {
    /// The HEIF and JPEG copies, saved with the LUT.
    case copies
    /// RAW photos, whose image data a LUT never changes.
    case rawPhotos
    /// Standard video, "HEVC · Processed", recorded with the LUT.
    case processedVideo
    /// Log and ProRes RAW video, which never get a LUT; Viewfinder Look previews Log video.
    case logAndRAWVideo
}
