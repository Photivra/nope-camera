// The guide's quick start, compiled (docs/PACKAGE.md, "The checks"): the lines between the two
// markers are the code block of docs/BUILDING-YOUR-OWN-CAMERA.md, "Quick start", and
// scripts/check-package-adoption.sh fails when they differ. Plain imports only, like the
// rest of this project.

// quick-start:begin
import NopeCapture
import NopeCore
import NopeDevelop
import NopeViewfinder
import SwiftUI

/// The camera on the device's cameras, saving to Photos. Every value is the app's own: the
/// package has no default name or configuration.
@MainActor func makeCamera() -> CameraModel {
    let brand = NopeBrand(
        fullName: "My Camera", signerName: "My Camera", certificateName: "My Camera signer",
        softwareName: "My Camera", logSubsystem: "com.example.mycamera")
    let saver = PhotoSaver(
        developer: RAWDeveloper(options: .neutral), signer: nil, reader: ImageIOReadBack(),
        library: PhotoKitLibrary(brand: brand), appVersion: "1.0", softwareName: brand.softwareName,
        metadataPolicy: .documented, metadataText: MetadataTextOptions(genericCameraModel: "Camera")!,
        dngPreview: .none,
        viewer: ViewerLimits(
            maximumRecords: 20, maximumPreviews: 5, previewMaximumPixelSize: 2048,
            maximumHeldFileBytes: 67_108_864, thumbnailPixelSize: 128, previewQuality: 0.8))
    return CameraModel(
        driveOptions: DriveOptions(
            exposureBracketFrameCounts: [3], exposureBracketSteps: [1], focusBracketFrameCounts: [3],
            astroFrameCounts: [5], listedIntervals: [5], listedPhotoCounts: [10], maximumBurstFrames: 10,
            torchLevels: [1], maximumPresetNameLength: 30)!,
        timingOptions: TimingOptions(
            idlePause: .seconds(120), previewIdleDelay: .seconds(10), constrainedPreviewIdleDelay: .seconds(3),
            lowStoragePhotoCount: 10, lowBatteryLevel: 0.05, seriesStopBatteryLevel: 0.1, dimmedBrightness: 0.2,
            liveActivityStaleMarginSeconds: 30, liveActivitySavingStaleSeconds: 60,
            liveActivityUnattendedStaleSeconds: 600, liveActivityMinimumUpdateInterval: 30,
            liveActivityEndedDuration: 120),
        backend: AVFoundationCaptureBackend(brand: brand, capture: .leastProcessing), saver: saver)
}

/// A camera screen: the live viewfinder and a button that takes a photo.
struct QuickStartCamera: View {
    @State private var model = makeCamera()

    var body: some View {
        VStack {
            if let source = model.previewSource { Viewfinder(source: source, background: .black) }
            if model.state == .needsPermission {
                Button("Allow Camera Access") { Task { await model.send(.requestPermission) } }
            } else {
                Button("Take Photo") { Task { await model.send(.capture) } }.disabled(!model.canPressShutter)
            }
        }
        .task { await model.send(.start) }
        .task { await model.observeEvents() }
    }
}
// quick-start:end
