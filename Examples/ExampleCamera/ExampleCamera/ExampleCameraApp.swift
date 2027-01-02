import NopeCapture
import NopeCore
import NopeDevelop
import NopeSigning
import SwiftUI

/// Example Camera: a small camera app built on the package's stable tier with plain imports
/// only. It wires the package's adapters into one camera model and shows three screens.
@main
struct ExampleCameraApp: App {
    /// The person's settings, from the store the launch arguments choose.
    @State private var settings = NopeSettings(
        store: ExampleConfiguration.settingsStore(arguments: ProcessInfo.processInfo.arguments),
        configuration: ExampleConfiguration.configuration)
    /// The camera.
    @State private var model = Self.makeModel()
    /// Location for photos, used only while the Location switch is on and the camera runs.
    @State private var location = LocationTagging(provider: CoreLocationProvider())
    /// The LUTs: the one the example comes with. It imports none (a capacity of 0).
    @State private var looks = PictureStyles(
        store: PictureStyleFileStore(folder: ExampleConfiguration.looksFolder), capacity: 0,
        builtIn: ExampleConfiguration.builtInLooks(name: String(localized: "Warm")))
    /// The screen shown.
    @State private var tab = Self.startTab

    var body: some Scene {
        WindowGroup {
            TabView(selection: $tab) {
                Tab("Camera", systemImage: "camera", value: ExampleTab.camera) {
                    CameraView(model: model)
                }
                Tab("Settings", systemImage: "gearshape", value: ExampleTab.settings) {
                    SettingsView(settings: settings, model: model, location: location)
                }
                Tab("About", systemImage: "info.circle", value: ExampleTab.about) {
                    AboutView()
                }
            }
            // The person's formats, details and signing apply from the next photo.
            .onChange(of: settings.save, initial: true) { _, save in model.saveSettings = save }
            // The camera applies the chosen LUT from this list.
            .onChange(of: looks.library, initial: true) { _, library in model.pictureStyles = library }
            // Location runs only while its switch is on and the camera is running.
            .task(id: [settings.metadata.isOn(.location), model.sessionStatus == .running]) {
                if model.location !== location { model.location = location }
                await location.update(
                    isOn: settings.metadata.isOn(.location), cameraIsRunning: model.sessionStatus == .running)
            }
        }
    }

    /// The camera model: the device's cameras, or the package's simulated backend in the
    /// Simulator, which has no camera.
    ///
    /// - Returns: The model, in the starting state.
    @MainActor
    static func makeModel() -> CameraModel {
        let configuration = ExampleConfiguration.configuration
        #if targetEnvironment(simulator)
        let backend: any CaptureBackend = SimulatedCaptureBackend(
            permission: .authorized,
            capabilities: DeviceCapabilities(lenses: [
                Lens(id: "wide", kind: .wide, bayerRAWFormat: "bgg4", magnification: 1),
                Lens(id: "front", kind: .front, bayerRAWFormat: nil),
            ]),
            capturePreference: configuration.capture.preference)
        #else
        let backend: any CaptureBackend = AVFoundationCaptureBackend(
            brand: ExampleConfiguration.brand, capture: configuration.capture)
        #endif
        return CameraModel(
            driveOptions: ExampleConfiguration.drive, timingOptions: ExampleConfiguration.timing,
            backend: backend, saver: makeSaver())
    }

    /// The save pipeline: RAW development, signing with a new key per photo when the person
    /// turns it on, the read-back against the metadata policy, and the example's folder.
    ///
    /// - Returns: The saver.
    @MainActor
    static func makeSaver() -> PhotoSaver {
        let brand = ExampleConfiguration.brand
        let configuration = ExampleConfiguration.configuration
        return PhotoSaver(
            developer: RAWDeveloper(options: configuration.development),
            signer: ContentCredentialsSigner(
                keyProvider: platformKeyProvider(),
                generator: ClaimGenerator(name: brand.signerName, version: ExampleConfiguration.version),
                certificateName: brand.certificateName),
            reader: ImageIOReadBack(), library: FolderLibrary.standard,
            appVersion: ExampleConfiguration.version, softwareName: brand.softwareName,
            metadataPolicy: configuration.metadataPolicy, metadataText: configuration.metadataText,
            dngPreview: configuration.dngPreview, viewer: configuration.viewer,
            pictureStyleOptions: ExampleConfiguration.lookRendering)
    }

    /// The screen shown at launch: the camera, or in Debug builds the one named after
    /// `-ExampleCameraStartTab` (`settings` or `about`), for the guide's screenshots.
    static var startTab: ExampleTab {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        if let index = arguments.firstIndex(of: "-ExampleCameraStartTab"), index + 1 < arguments.count {
            return ExampleTab(rawValue: arguments[index + 1]) ?? .camera
        }
        #endif
        return .camera
    }
}

/// The example's three screens.
enum ExampleTab: String, Hashable {
    /// The camera.
    case camera
    /// The settings.
    case settings
    /// The name, version and notices.
    case about
}
