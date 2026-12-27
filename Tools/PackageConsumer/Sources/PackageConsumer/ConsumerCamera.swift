import NopeCapture
import NopeCore
import NopeDevelop
import NopeSigning
import NopeViewfinder
import NopeWatchLink
import SwiftUI

/// The real pipeline, wired with plain imports only: the device's cameras, RAW development,
/// signing with a new key per photo, the read-back and add-only Photos, the location and motion
/// adapters and the phone's end of the Apple Watch link.
@MainActor
enum ConsumerPipeline {
    /// The save pipeline.
    static func makeSaver() -> PhotoSaver {
        let brand = ConsumerConfiguration.brand
        let configuration = ConsumerConfiguration.configuration
        return PhotoSaver(
            developer: RAWDeveloper(options: configuration.development),
            signer: ContentCredentialsSigner(
                keyProvider: platformKeyProvider(), generator: ClaimGenerator(name: brand.signerName, version: "1.0"),
                certificateName: brand.certificateName),
            reader: ImageIOReadBack(), library: PhotoKitLibrary(brand: brand),
            appVersion: "1.0", softwareName: brand.softwareName,
            thumbnailer: ImageIOThumbnailer(maximumPixelSize: configuration.viewer.thumbnailPixelSize),
            previewer: ImageIOPreviewer(
                maximumPixelSize: configuration.viewer.previewMaximumPixelSize,
                quality: configuration.viewer.previewQuality),
            shareStaging: ShareStaging(),
            metadataPolicy: configuration.metadataPolicy, metadataText: configuration.metadataText,
            dngPreview: configuration.dngPreview, viewer: configuration.viewer
        )
        .checkingAddedFormats(with: ConsumerAddedFileCheck())
    }

    /// The camera model on the device's cameras.
    static func makeModel() -> CameraModel {
        CameraModel(
            driveOptions: ConsumerConfiguration.drive, timingOptions: ConsumerConfiguration.timing,
            backend: AVFoundationCaptureBackend(
                brand: ConsumerConfiguration.brand, capture: ConsumerConfiguration.configuration.capture,
                addedFormats: ConsumerAddedCapture()),
            saver: makeSaver())
    }

    /// The person's settings, in memory.
    static func makeSettings() -> NopeSettings {
        NopeSettings(store: InMemorySettingsStore(), configuration: ConsumerConfiguration.configuration)
    }

    /// The device adapters an app passes to the model and the views.
    static func makeAdapters() -> (location: CoreLocationProvider, gravity: MotionGravitySource, watch: PhoneWatchSession) {
        (CoreLocationProvider(), MotionGravitySource(updateInterval: 1.0 / 20.0), PhoneWatchSession())
    }
}

/// A camera screen: the live viewfinder, the format line, a shutter button and the last result.
public struct ConsumerCamera: View {
    /// The camera model.
    @State private var model = ConsumerPipeline.makeModel()
    /// The person's settings.
    @State private var settings = ConsumerPipeline.makeSettings()

    /// Creates the screen.
    public init() {}

    /// The screen's content.
    public var body: some View {
        VStack {
            if let source = model.previewSource {
                Viewfinder(source: source, background: .black)
                    .viewfinderColorTable(nil)
            }
            Text(model.captureFormat?.isBayerRAW == true ? "RAW" : "Processed")
            if let added = model.offeredAddedFormats.first {
                Toggle("The camera's HEIF", isOn: Binding(
                    get: { model.addedFormat != nil },
                    set: { isOn in Task { await model.send(.setAddedFormat(isOn ? AddedFormatChoice(id: added.id) : nil)) } }))
            }
            Button("Take Photo") {
                Task { await model.send(.capture) }
            }
        }
        .task { await model.send(.start) }
    }
}
