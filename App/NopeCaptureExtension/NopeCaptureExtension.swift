import AVKit
import ExtensionKit
import LockedCameraCapture
import NopeCapture
import NopeCore
import NopeDevelop
import NopeSigning
import NopeUI
import NopeViewfinder
import SwiftUI

/// The Lock Screen camera (LockedCameraCapture, iOS 18; issue #42): the app's camera, opened
/// from the "Open nope." control without unlocking the device.
///
/// The system starts it from ``OpenCameraIntent`` while the device is locked. It runs the same
/// `NopeCore` camera model and save pipeline as the app: single-frame Bayer RAW, the metadata
/// allowlist with its fail-closed read-back, a signature with a new key per photo, and add-only
/// saving to Photos (AGENTS.md, "Honesty"). It records video too (issue #22, decision V8), checked and
/// signed as the app's, never to a drive. It makes no network request.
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
    @State private var model = Self.makeModel()

    /// The extension's own settings, in its own container, which the system erases when the
    /// extension closes: the copy from the app once ``hasSettings`` is `true`.
    @State private var settings = NopeSettings(store: UserDefaultsSettingsStore(.standard), configuration: .app)

    /// Whether the settings from the app are applied, so the camera never shows in the wrong mode
    /// (a white screen in night mode) before they arrive.
    @State private var hasSettings = false

    /// The background (black with Standard) until the settings from the app are applied, then the
    /// camera screen.
    var body: some View {
        if hasSettings {
            camera
        } else {
            // The drawn theme's background (issue #138; Standard's black until the copy's theme
            // is drawn), so no black band shows around the camera in another theme.
            Self.background(NopeThemeState.drawn.palette.background)
                .ignoresSafeArea()
                .task {
                    // No copy yet (the app hasn't run since it was installed), or one that
                    // can't be read: the first-launch settings, every optional detail removed and
                    // signing off (issue #134).
                    let copy = try? await OpenCameraIntent.appContext?.snapshot
                    settings.applyLockScreenCopy(copy)
                    settings.keepsTheFlatScreen(ofAnEarlierCopy: copy)
                    hasSettings = true
                }
        }
    }

    /// A theme's background color for the placeholder; the app's interface draws its colors
    /// through `NopeUI`'s tokens, which the extension's own code can't reach.
    ///
    /// - Parameter rgb: The color.
    /// - Returns: The color as SwiftUI draws it.
    private static func background(_ rgb: NopeRGB) -> Color {
        let components = rgb.components
        return Color(.sRGB, red: components.red, green: components.green, blue: components.blue)
    }

    /// The camera screen, with the hardware shutter buttons.
    private var camera: some View {
        CameraScreen(model: model, settings: settings) { source in
            Viewfinder(source: source, background: Color(white: ViewfinderConfig.backgroundWhite))
                // The Lock Screen camera applies no style (PS22):
                // Log video shows as recorded or in Normal Contrast.
                .modifier(
                    RedViewfinder(
                        style: nil,
                        preview: LogPreview(settings: settings, isInVideo: model.video.isOn, plan: model.video.plan)))
        }
        // The Photo or Video mode and the video settings from the copy (issue #22). Nothing is stored
        // here, so the mode isn't either.
        .modifier(
            FollowsVideoSettings(model: model, settings: settings, storesMode: false, backgroundTime: ExpiringActivityTime()))
        .environment(\.cameraGravitySource, MotionGravitySource(updateInterval: ViewfinderConfig.levelUpdateInterval))
        .environment(\.whiteBalanceBoxSide, ViewfinderConfig.whiteBalanceBoxSide)
        .environment(\.safeAreaShare, ViewfinderConfig.safeAreaShare)
        // The scene phase SwiftUI reports here stays background while the camera is on screen
        // (measured on iOS 27.2.1), which kept the privacy cover over the running camera. The
        // extension is suspended when dismissed, so it counts as active while it runs, and it
        // has no picture in the app switcher to cover (issue #136).
        .environment(\.sceneActivitySource, .shownWhileRunning)
        // Popovers on iPad only, as in the app.
        .environment(\.offersPopovers, UIDevice.current.userInterfaceIdiom == .pad)
        // Every screen is dark, as in the app.
        .modifier(SetsWindowAppearance())
        // The volume buttons and the Camera Control are the shutter while the camera runs, as in
        // the app (AVKit, `onCameraCaptureEvent`). The view they put the camera in reaches the
        // screen's lower edge, as in the app (issue #439).
        .reachingLowerEdge { camera in
            camera.onCameraCaptureEvent(isEnabled: model.handlesHardwareButtons) { event in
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
        }
        // A press that is down as the buttons are given back may never report its end (S6).
        .onChange(of: model.handlesHardwareButtons) { _, isOn in
            if !isOn { model.hardwareButtonsTurnedOff() }
        }
        // The copies' compression, bit depth and size are always the app's (`FilesConfig`).
        .onChange(of: settings.save, initial: true) { _, save in
            model.saveSettings = FilesConfig.withCopyQuality(save)
        }
        // Shutter Sound from the settings copy; off without one (issue #128).
        .onChange(of: settings.shutterSound, initial: true) { _, isOn in model.shutterSoundIsOn = isOn }
        // Manual Controls in Settings (issue #441): which controls the row shows.
        .onChange(of: settings.hiddenManualControls, initial: true) { _, hidden in model.manual.hiddenControls = hidden }
        .task(id: settings.showsManualControls) {
            await model.send(.manual(.setEnabled(settings.showsManualControls)))
        }
        .task(id: settings.fastShutter) {
            await model.send(.auto(.setFastShutter(settings.fastShutter)))
        }
        .task(id: settings.followsFaces) {
            await model.send(.auto(.setFollowsFaces(settings.followsFaces)))
        }
        .task(id: settings.stabilizesLens) {
            await model.send(.setLensStabilization(settings.stabilizesLens))
        }
        .task(id: settings.captureControlItems) {
            model.captureControls.labels = CameraControlButton.labels
            await model.send(.setCaptureControlItems(settings.captureControlItems))
        }
        .task { await model.observeCaptureControls() }
        .task { await model.serveCaptureControlPicks() }
        .task(id: settings.photoSizes) {
            await model.send(.setPhotoSizes(settings.photoSizes))
        }
        .task(id: settings.correctsDistortion) {
            await model.send(.setDistortionCorrection(settings.correctsDistortion))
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
        // The app's Timer and Burst choices from the settings copy (issue #265). Nothing is
        // stored here: the extension's container is erased when it closes.
        .task { await model.restoreCamera(from: settings) }
    }

    /// The camera model. A burst keeps one frame waiting to be saved here, as in 1.0.0, not the
    /// app's deeper buffer (`SaveBufferPolicy`): an extension's memory limit is not the app's and
    /// is not measured yet (device check 28), and a frame waiting in memory is lost if the system
    /// ends the extension.
    @MainActor
    private static func makeModel() -> CameraModel {
        let model = CameraModel(driveOptions: DriveConfig.options, timingOptions: TimingConfig.options, backend: AVFoundationCaptureBackend(brand: .app, capture: NopeConfiguration.app.capture), saver: makeSaver())
        model.keepsOneBurstFrameWaiting = true
        // Video, as the app's (`NopeApp.makeModel()`), without drives.
        model.video.runsOverLockScreen = true
        model.video.options = VideoConfig.options
        model.video.metadataOptions = VideoConfig.metadata(appVersion: appVersion)
        model.video.saver = RecordingSaver(
            library: PhotoKitMovieLibrary(brand: .app), rewriter: SystemMovieRewriter(brand: .app), signer: makeSigner(),
            pictures: MoviePictures(
                reader: SystemMovieFrameReader(),
                previewer: ImageIOPreviewer(
                    maximumPixelSize: NopeConfiguration.app.viewer.previewMaximumPixelSize,
                    quality: NopeConfiguration.app.viewer.previewQuality),
                limits: NopeConfiguration.app.viewer),
            freeBytes: SystemFreeSpace.bytes(at:))
        return model
    }

    /// The same save pipeline as the app's: the RAW developer, the ImageIO read-back, add-only
    /// PhotoKit, and a signature with a new Secure Enclave key per file. If signing fails, the
    /// photo is saved unsigned and the status says so.
    private static func makeSaver() -> PhotoSaver {
        PhotoSaver(
            developer: RAWDeveloper(options: NopeConfiguration.app.development),
            signer: makeSigner(),
            reader: ImageIOReadBack(), library: PhotoKitLibrary(brand: .app),
            appVersion: appVersion, softwareName: NopeBrand.app.softwareName,
            thumbnailer: ImageIOThumbnailer(maximumPixelSize: NopeConfiguration.app.viewer.thumbnailPixelSize),
            metadataPolicy: NopeConfiguration.app.metadataPolicy, metadataText: NopeConfiguration.app.metadataText,
            dngPreview: NopeConfiguration.app.dngPreview, viewer: NopeConfiguration.app.viewer)
            // Save, Sign and Read back in Instruments' Points of Interest, beside the capture's
            // signposts (issue #254; docs/TESTING.md, "Capture timing").
            .signposted(by: SystemSaveSignposter(brand: .app))
    }

    /// The signer of photos and videos, with a new key for each file.
    private static func makeSigner() -> ContentCredentialsSigner {
        ContentCredentialsSigner(
            keyProvider: platformKeyProvider(), generator: ClaimGenerator(name: NopeBrand.app.signerName, version: appVersion),
            certificateName: NopeBrand.app.certificateName)
    }

    /// The extension's version, which is the app's.
    private static var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
    }
}
