import NopeCore

// What Settings > LUTs says about video (issue #362). App logic under the coverage gate
// (App/NopeUI/Logic/).

/// The note on Settings > LUTs about video: the page's LUTs go on photos only, because no recording
/// takes one yet (docs/plans/1.3.0.md, group VP), and Log video has its own preview, Viewfinder Look.
enum PictureStyleVideoNote: Equatable, Sendable {
    /// The device records no Log video, so it has no Viewfinder Look: LUTs are for photos.
    case photosOnly
    /// The device records Log video, which Viewfinder Look can show through a LUT.
    case viewfinderLook

    /// The note for a device, or `nil` where the camera offers no video, so there is nothing to say.
    ///
    /// - Parameter capabilities: What the device can record.
    init?(capabilities: VideoCapabilities) {
        guard capabilities.canRecord else { return nil }
        let recordsLog = capabilities.options.values.joined().contains { $0.format.logCurve != nil }
        self = recordsLog ? .viewfinderLook : .photosOnly
    }
}
