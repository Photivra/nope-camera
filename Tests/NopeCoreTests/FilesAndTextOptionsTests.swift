import Foundation
import Testing

@testable import NopeCore

/// The app-supplied generic camera model, DNG preview and viewer limits (decision 211, items A14,
/// A15 and A16): their rules at both ends, and that another app's values reach what reads them.
struct FilesAndTextOptionsTests {
    static let modelTag = MetadataAllowlist.TagID(.primary, MetadataField.uniqueCameraModel.tag)

    // MARK: - Generic camera model (A14)

    /// Printable ASCII text is kept as given; empty text, non-ASCII text and control characters
    /// are refused, because the DNG's `UniqueCameraModel` is ASCII (DNG 1.7, "UniqueCameraModel").
    @Test func theGenericCameraModelMustBePrintableASCII() {
        #expect(MetadataTextOptions(genericCameraModel: "Generic camera")?.genericCameraModel == "Generic camera")
        #expect(MetadataTextOptions(genericCameraModel: " ~")?.genericCameraModel == " ~")
        #expect(MetadataTextOptions(genericCameraModel: "") == nil)
        #expect(MetadataTextOptions(genericCameraModel: "Caméra") == nil)
        #expect(MetadataTextOptions(genericCameraModel: "Camera\u{0}") == nil)
        #expect(MetadataTextOptions(genericCameraModel: "Camera\n") == nil)
        #expect(MetadataTextOptions(genericCameraModel: "Camera\u{7F}") == nil)
        #expect(MetadataTextOptions.printableASCII == 0x20...0x7E)
        #expect(MetadataTextOptions.isWritable(CaptureRequest.unkeptPlan.metadataText.genericCameraModel))
    }

    /// The fixture's text is 1.1.0's, and the unkept plan keeps it whatever the app passes.
    @Test func theFixtureAndTheUnkeptPlanKeep110sText() {
        #expect(TestConfiguration.metadataText.genericCameraModel == "Generic camera")
        #expect(CaptureRequest.unkeptPlan.metadataText.genericCameraModel == "Generic camera")
        #expect(CaptureRequest.unkeptPlan.dngPreview == .none)
    }

    /// Another app's text is what the plan writes, what the read-back asks for exactly, and what
    /// the details and the share copy treat as "camera model hidden".
    @Test func anotherAppsTextFlowsThroughThePlan() {
        let second = TestConfiguration.secondMetadataText
        #expect(second.genericCameraModel == "Example camera 2")
        let plan = MetadataPlan(policy: .documented, metadataText: second, dngPreview: TestConfiguration.dngPreview)
        #expect(plan.metadataText == second)
        let properties = plan.properties(for: .raw, from: [:])
        #expect((properties["{DNG}"] as? [String: Any])?["UniqueCameraModel"] as? String == "Example camera 2")
        #expect(plan.allowlist(for: .raw, signed: false).textRules[Self.modelTag] == .exactly("Example camera 2"))
        // 1.1.0's text is then a camera model like any other: the read-back refuses it.
        #expect(plan.allowlist(for: .raw, signed: false).textRules[Self.modelTag] != .exactly("Generic camera"))
        let hidden = MetadataInventory.Tag(directory: .primary, tag: MetadataField.uniqueCameraModel.tag, text: "Example camera 2")
        let old = MetadataInventory.Tag(directory: .primary, tag: MetadataField.uniqueCameraModel.tag, text: "Generic camera")
        #expect(!PhotoDetails.holds(.exactCameraModel, hidden, appName: "", genericCameraModel: second.genericCameraModel))
        #expect(PhotoDetails.holds(.exactCameraModel, old, appName: "", genericCameraModel: second.genericCameraModel))
        #expect(!PhotoDetails.holds(.exactCameraModel, old, appName: "", genericCameraModel: "Generic camera"))
        #expect(
            !ShareWithoutDetails.holdsAnOptionalDetail(
                MetadataInventory(tags: [hidden]), appName: "", genericCameraModel: second.genericCameraModel))
        #expect(
            ShareWithoutDetails.holdsAnOptionalDetail(
                MetadataInventory(tags: [old]), appName: "", genericCameraModel: second.genericCameraModel))
    }

    /// The read-back refuses a DNG whose camera model isn't the plan's text.
    @Test func theReadBackAsksForThePlansText() {
        let second = MetadataPlan(
            policy: .documented, metadataText: TestConfiguration.secondMetadataText, dngPreview: TestConfiguration.dngPreview
        ).allowlist(for: .raw, signed: false)
        let first = MetadataPlan(
            policy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview
        ).allowlist(for: .raw, signed: false)
        #expect(CleanFiles.text(for: second.textRules[Self.modelTag]) == "Example camera 2")
        let written = CleanFiles.dng(for: second)
        #expect(DNGPreviewTests.ReadBack.violations(written, .raw, second).isEmpty)
        #expect(!DNGPreviewTests.ReadBack.violations(written, .raw, first).isEmpty)
    }

    /// The comparison takes the generic text from the saved photo's details, or none.
    @Test func theComparisonTakesTheTextFromTheDetails() {
        let bare = SavedPhoto(formats: [], isProcessedFallback: false, signature: .signed, metadata: [:])
        #expect(ComparisonModel.genericCameraModel(of: bare).isEmpty)
        let details = PhotoDetails(
            files: [], exposure: nil, items: [], lockedItems: [], signature: .signed, timings: SaveTimings(),
            genericCameraModel: "Example camera 2")
        let saved = SavedPhoto(formats: [], isProcessedFallback: false, signature: .signed, metadata: [:], details: details)
        #expect(ComparisonModel.genericCameraModel(of: saved) == "Example camera 2")
    }

    // MARK: - DNG preview (A15)

    /// Sizes inside the bounds are kept; sizes outside are clamped to the nearest bound, at both
    /// ends of both values; `none` has no JPEG.
    @Test func thePreviewSizesStayInBounds() {
        #expect(DNGPreviewOptions.longestSideRange == 64...4096)
        #expect(DNGPreviewOptions.maximumByteCountRange == 16_384...4_194_304)
        #expect(DNGPreviewOptions.none.jpeg == nil)
        let kept = DNGPreviewOptions.jpeg(longestSide: 512, maximumByteCount: 100_000, qualities: [0.8, 0.6, 0.4]).jpeg
        #expect(kept?.longestSide == 512 && kept?.maximumByteCount == 100_000)
        let low = DNGPreviewOptions.jpeg(longestSide: 0, maximumByteCount: -1, qualities: [0.8, 0.6, 0.4]).jpeg
        #expect(low?.longestSide == 64 && low?.maximumByteCount == 16_384)
        let high = DNGPreviewOptions.jpeg(longestSide: 10_000, maximumByteCount: .max, qualities: [0.8, 0.6, 0.4]).jpeg
        #expect(high?.longestSide == 4096 && high?.maximumByteCount == 4_194_304)
        let edges = DNGPreviewOptions.jpeg(longestSide: 64, maximumByteCount: 4_194_304, qualities: [0.8, 0.6, 0.4]).jpeg
        #expect(edges?.longestSide == 64 && edges?.maximumByteCount == 4_194_304)
        #expect(DNGPreviewOptions.jpeg(longestSide: 1024, maximumByteCount: 300_000, qualities: [0.8, 0.6, 0.4]) == TestConfiguration.dngPreview)
        #expect(DNGPreviewOptions.none != TestConfiguration.dngPreview)
    }

    /// The qualities are the app's, kept in order and within 0 to 1 (a quality that is not a
    /// number reads as 0); with none, no preview can be made, so the options are `none`.
    @Test func thePreviewQualitiesAreTheAppsAndStayInBounds() {
        #expect(DNGPreviewOptions.qualityRange == 0.0...1.0)
        #expect(TestConfiguration.previewJPEG.qualities == [0.8, 0.6, 0.4])
        let maximum = DNGPreviewOptions.jpeg(longestSide: 1024, maximumByteCount: 300_000, qualities: [1.0, 0.8])
        #expect(maximum.jpeg?.qualities == [1.0, 0.8])
        #expect(maximum != TestConfiguration.dngPreview)
        let clamped = DNGPreviewOptions.jpeg(longestSide: 1024, maximumByteCount: 300_000, qualities: [2, -1, .nan, 0.5])
        #expect(clamped.jpeg?.qualities == [1.0, 0.0, 0.0, 0.5])
        #expect(DNGPreviewOptions.jpeg(longestSide: 1024, maximumByteCount: 300_000, qualities: []) == .none)
    }

    /// The fixture's preview is 1.1.0's: 1024 pixels and 300,000 bytes, and the plan carries it
    /// to its allowlist.
    @Test func theFixturesPreviewIs110s() {
        #expect(TestConfiguration.previewJPEG.longestSide == 1024)
        #expect(TestConfiguration.previewJPEG.maximumByteCount == 300_000)
        let plan = MetadataPlan(policy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview)
        #expect(plan.dngPreview == TestConfiguration.dngPreview)
        for format in PhotoFormat.allCases {
            #expect(plan.allowlist(for: format, signed: false).dngPreview == TestConfiguration.dngPreview)
        }
    }

    // MARK: - Viewer limits (A16)

    /// Values inside the bounds are kept; values outside are clamped, at both ends of each.
    @Test func theViewerLimitsStayInBounds() {
        let kept = TestConfiguration.secondViewer
        #expect(kept.maximumRecords == 3 && kept.maximumPreviews == 2 && kept.previewMaximumPixelSize == 1024)
        #expect(kept.maximumHeldFileBytes == 1000 && kept.thumbnailPixelSize == 64 && kept.previewQuality == 0.5)
        let low = ViewerLimits(
            maximumRecords: 0, maximumPreviews: -1, previewMaximumPixelSize: 0, maximumHeldFileBytes: -1,
            thumbnailPixelSize: 0, previewQuality: 0)
        #expect(low.maximumRecords == 1 && low.maximumPreviews == 1 && low.previewMaximumPixelSize == 256)
        #expect(low.maximumHeldFileBytes == 0 && low.thumbnailPixelSize == 32 && low.previewQuality == 0.1)
        let high = ViewerLimits(
            maximumRecords: .max, maximumPreviews: 101, previewMaximumPixelSize: 8193, maximumHeldFileBytes: .max,
            thumbnailPixelSize: 1025, previewQuality: 2)
        #expect(high.maximumRecords == 1000 && high.maximumPreviews == 100 && high.previewMaximumPixelSize == 8192)
        #expect(high.maximumHeldFileBytes == 1_073_741_824 && high.thumbnailPixelSize == 1024 && high.previewQuality == 1)
        let unknown = ViewerLimits(
            maximumRecords: 1, maximumPreviews: 1, previewMaximumPixelSize: 256, maximumHeldFileBytes: 0,
            thumbnailPixelSize: 32, previewQuality: .nan)
        #expect(unknown.previewQuality == 0.1)
        #expect(ViewerLimits.maximumRecordsRange == 1...1000)
        #expect(ViewerLimits.maximumPreviewsRange == 1...100)
        #expect(ViewerLimits.previewMaximumPixelSizeRange == 256...8192)
        #expect(ViewerLimits.maximumHeldFileBytesRange == 0...1_073_741_824)
        #expect(ViewerLimits.thumbnailPixelSizeRange == 32...1024)
        #expect(ViewerLimits.previewQualityRange == 0.1...1.0)
    }

    /// The configuration keeps the three values it is given.
    @Test func theConfigurationKeepsTheValues() {
        let configuration = NopeConfiguration.test
        #expect(configuration.metadataText == TestConfiguration.metadataText)
        #expect(configuration.dngPreview == TestConfiguration.dngPreview)
        #expect(configuration.viewer == TestConfiguration.viewer)
    }
}
