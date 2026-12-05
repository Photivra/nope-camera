import AVKit
import ExtensionKit
import LockedCameraCapture
import NopeCapture
import NopeCore
import NopeDevelop
import NopeSigning
import NopeUI
import SwiftUI

/// The Lock Screen camera (LockedCameraCapture, iOS 18; issue #42): the app's camera, opened
/// from the "Open nope." control without unlocking the device.
///
/// The system starts it from ``OpenCameraIntent`` while the device is locked. It runs the same
/// `NopeCore` camera model and save pipeline as the app: single-frame Bayer RAW, the metadata
/// allowlist with its fail-closed read-back, a signature with a new key per photo, and add-only
/// saving to Photos (AGENTS.md, "Honesty"). It makes no network request.
///
/// While locked, the extension sees only what Apple allows it: its own container, not the app's or
/// the App Group's. It starts with a copy of the person's settings that the app hands it through
/// ``OpenCameraIntent``'s app context (``NopeSettingsSnapshot``), so photos use their formats,
/// metadata and signing choices, and night mode stays on if it was on. Changes made here last until
/// the extension closes. It shows no button that would open another app.
@main
struct NopeCaptureExtension: LockedCameraCaptureExtension {
    /// Empties the extension's temporary folders before the camera starts (issue #135): what an
    /// earlier run left, for example when the Lock Screen camera closed during a save.
    init() {
        TemporaryFiles.app.sweep()
    }

    /// The extension's one scene: the camera screen.
    var body: some LockedCameraCaptureExtensionScene {
        LockedCameraCaptureUIScene { _ in
            LockedCameraView()
        }
    }
}

/// The camera screen inside the Lock Screen capture extension.
///
/// It wires the same pieces as the app's camera screen (`NopeApp.cameraScreen`), less what a
/// locked device can't offer: opening the Settings or Photos app, Location (off by default),
/// and the storage and battery warnings, whose system reader uses app-only UIKit API.
struct LockedCameraView: View {
    /// The camera model, with the device's cameras and the full save pipeline.
    @State private var model = CameraModel(backend: AVFoundationCaptureBackend(), saver: Self.makeSaver())

    /// The extension's own settings, in its own container, which the system erases when the
    /// extension closes: the copy from the app once ``hasSettings`` is `true`.
    @State private var settings = NopeSettings(defaults: .standard)

    /// Whether the settings from the app are applied, so the camera never shows in the wrong mode
    /// (a white screen in night mode) before they arrive.
    @State private var hasSettings = false

    /// Black until the settings from the app are applied, then the camera screen.
    var body: some View {
        if hasSettings {
            camera
        } else {
            Color.black
                .ignoresSafeArea()
                .task {
                    // No copy yet (the app hasn't run since it was installed): the defaults.
                    if let snapshot = try? await OpenCameraIntent.appContext {
                        settings.apply(snapshot)
                    }
                    hasSettings = true
                }
        }
    }

    /// The camera screen, with the hardware shutter buttons.
    private var camera: some View {
        CameraScreen(model: model, settings: settings) { source in
            Viewfinder(source: source)
        }
        .environment(\.cameraGravitySource, MotionGravitySource())
        // Settings follows the system's light or dark setting, as in the app.
        .modifier(ProvidesSystemAppearance())
        // The volume buttons and the Camera Control are the shutter while the camera runs, as in
        // the app (AVKit, `onCameraCaptureEvent`).
        .onCameraCaptureEvent(isEnabled: model.handlesHardwareButtons) { event in
            let phase: ShutterPhase =
                switch event.phase {
                case .began: .pressed
                case .ended: .released
                default: .cancelled
                }
            // Straight to the model, with no task in between: the events arrive on the main
            // actor in the order the system made them (issue #100).
            model.shutter(phase, from: .hardware)
        }
        // A press that is down as the buttons are given back may never report its end (S6).
        .onChange(of: model.handlesHardwareButtons) { _, isOn in
            if !isOn { model.hardwareButtonsTurnedOff() }
        }
        // Half-Press (issue #130) isn't used here in 1.1.0: no light press reaches the model, so
        // the buttons work as in 1.0.0 (docs/design/release-1.1.md, section 40). Settings still
        // shows the row as in the app, or "Not Available" where the device has no Camera Control
        // (`AVCaptureSession.supportsControls`).
        .task { model.halfPress.deviceHasCameraControl = AVCaptureSession().supportsControls }
        .onChange(of: settings.save, initial: true) { _, save in
            model.saveSettings = save
        }
        .task(id: settings.showsManualControls) {
            await model.send(.manual(.setEnabled(settings.showsManualControls)))
        }
        .task(id: settings.fastShutter) {
            await model.send(.auto(.setFastShutter(settings.fastShutter)))
        }
        .task(id: settings.followsFaces) {
            await model.send(.auto(.setFollowsFaces(settings.followsFaces)))
        }
        .task(id: settings.photoSizes) {
            await model.send(.setPhotoSizes(settings.photoSizes))
        }
        .task(id: settings.startsInCleanView) {
            await model.send(.setCleanView(settings.startsInCleanView))
        }
        .task(id: settings.flashMode) {
            await model.send(.light(.setFlashMode(settings.flashMode)))
        }
        .task(id: settings.torchLevel) {
            await model.send(.light(.setTorchLevel(settings.torchLevel)))
        }
        // Burst Limit (issue #121): how many photos a press takes in Burst, applied when the
        // camera opens and whenever the setting changes (in Settings or by a preset).
        .task(id: settings.burstLimit) {
            await model.send(.drive(.setBurstLimit(settings.burstLimit)))
        }
    }

    /// The same save pipeline as the app's: the RAW developer, the ImageIO read-back, add-only
    /// PhotoKit, and a signature with a new Secure Enclave key per file. If signing fails, the
    /// photo is saved unsigned and the status says so.
    private static func makeSaver() -> PhotoSaver {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        return PhotoSaver(
            developer: RAWDeveloper(),
            signer: ContentCredentialsSigner(
                keyProvider: platformKeyProvider(), generator: ClaimGenerator(version: version)),
            reader: ImageIOReadBack(), library: PhotoKitLibrary(),
            appVersion: version, thumbnailer: ImageIOThumbnailer())
    }
}
