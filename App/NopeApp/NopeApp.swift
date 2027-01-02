import AVKit
import ActivityKit
import AppIntents
import NopeCapture
import NopeCore
import NopeDevelop
import NopeSigning
import NopeUI
import NopeViewfinder
import NopeWatchLink
import SwiftUI
import UIKit
import WidgetKit

/// The Photivra Nope Camera app: wires the capture backend into `NopeCore` and hosts `NopeUI`.
///
/// On a device it uses `AVFoundationCaptureBackend`. Debug builds launched by the UI tests with
/// `-NopeSimulatedCamera <scenario>` use a simulated backend instead (``SimulatedCameraLaunch``).
@main
struct NopeApp: App {
    /// The capture backend for this launch, created once. The camera screen and, in Debug
    /// builds, the tag check share it, so the app never owns more than one capture session.
    private static let backend = makeBackend()

    /// The camera model shared by the app's single scene.
    @State private var model = Self.makeModel()

    /// Keeps the screen awake and dimmed during an interval series and for Keep Screen On.
    @State private var screenKeeper = Self.makeScreenKeeper()

    /// The person's settings, stored on the device only.
    @State private var settings = Self.sharedSettings

    /// The settings object, created once so the App Intents change the same one the camera
    /// screen shows (``SetNightModeIntent``).
    private static let sharedSettings = NopeSettings(store: settingsStore, configuration: .app)

    /// The settings' store, made once: a UI test's store is emptied each time it is made.
    private static let settingsStore = UserDefaultsSettingsStore(makeSettingsStore())

    /// Keeps the settings in step with the Control Center controls (issue #42); `nil` without the
    /// App Group and in UI tests, whose settings are their own.
    private static let settingsSync = makeSettingsSync()

    /// Whether the Lock Screen camera has the current settings copy (issue #134), which Settings
    /// shows while it doesn't.
    private static let lockScreenCopy = makeLockScreenCopyStatus()

    /// Whether the app is in the foreground, to read the shared settings again when it returns,
    /// and for the Live Activity.
    @Environment(\.scenePhase) private var scenePhase

    /// The person's picture styles (issue #362): their own .cube tables, kept in a folder of the
    /// app's own container that the Lock Screen camera never reads (plan decision PS22).
    @State private var pictureStyles = Self.sharedPictureStyles

    /// The picture style library, created once so Choose LUT lists and checks the same
    /// styles Settings shows (``ChoosePictureStyleIntent``).
    private static let sharedPictureStyles = makePictureStyles()

    /// The saved settings presets (issue #72), stored with the settings on the device.
    @State private var presets = Self.sharedPresets

    /// The presets object, created once so the Apply Preset action lists and applies the same
    /// presets the camera screen shows (``ApplyPresetIntent``).
    private static let sharedPresets = makePresets()

    /// Creates the presets, and says which of the app's own settings older ones leave as they are.
    ///
    /// - Returns: The presets.
    private static func makePresets() -> SettingsPresets {
        let presets = SettingsPresets(settings: sharedSettings, pictureStyles: sharedPictureStyles)
        presets.olderPresetsKeepTheSkin()
        return presets
    }

    /// Requests from Siri and Shortcuts (issue #62), which the camera screen serves.
    private static let shortcuts = ShortcutInbox()

    /// What assistants did since the app opened, in memory only, and the Assistant Access check's
    /// runner (issue #82).
    private static let assistantSession = AssistantSession(settings: sharedSettings)

    /// The one helper every gated App Intent calls (issue #82). The device counts as locked while
    /// protected data isn't available (`UIApplication.isProtectedDataAvailable`).
    private static let assistantGate = AssistantGate(
        session: assistantSession, settings: sharedSettings,
        deviceIsLocked: { !UIApplication.shared.isProtectedDataAvailable })

    /// The invitation to the Quick Start guide (issue #117): one Boolean in the settings' store on
    /// the device, outside the settings themselves, so Factory Defaults doesn't bring the card back.
    private static let guideInvitation = GuideInvitation(settings: sharedSettings)

    /// The link to the Apple Watch app (issue #63), whose commands go through ``shortcuts``.
    private static let watchSession = PhoneWatchSession()

    /// Whether Photos could be opened from Open in Photos and Open Photos (issue #148), kept in
    /// memory only.
    private static let photosOpenStatus = PhotosOpenStatus()

    /// Location tagging for photos (issue #43): off until the person turns Location on.
    @State private var location = LocationTagging(provider: Self.makeLocationProvider())

    /// The Live Activity for a series and its saving (issue #64), and the time to finish saving
    /// after the app leaves the foreground.
    @State private var liveActivities = LiveActivityCoordinator(
        presenter: SystemLiveActivities(), backgroundTime: SystemBackgroundTime())

    /// Keeps the iPhone camera in portrait while sheets rotate.
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    /// Which way up the person holds the iPhone, for the camera's upright icons.
    @State private var orientation = DeviceOrientation()

    /// Registers what the App Intents need: the settings and the Siri and Shortcuts inbox
    /// (App Intents, `AppDependencyManager`).
    /// Activates the link to the Apple Watch app (WatchConnectivity), so a watch command that
    /// launches the app is delivered.
    /// Empties the app's temporary folders (``TemporaryFiles/sweep()``), before the camera starts.
    init() {
        #if DEBUG
        LookSpeedLaunch.prepare(Self.sharedSettings)
        #endif
        let settings = Self.sharedSettings
        let shortcuts = Self.shortcuts
        AppDependencyManager.shared.add(dependency: settings)
        AppDependencyManager.shared.add(dependency: shortcuts)
        let presets = Self.sharedPresets
        AppDependencyManager.shared.add(dependency: presets)
        let pictureStyles = Self.sharedPictureStyles
        AppDependencyManager.shared.add(dependency: pictureStyles)
        let assistantGate = Self.assistantGate
        AppDependencyManager.shared.add(dependency: assistantGate)
        // The Light Meter control opens the page in this app (issue #390).
        LightMeterControlActions.open = { ScreenRequest.shared.requestLightMeter() }
        // The Open in Video control (issue #22).
        VideoControlActions.open = { ScreenRequest.shared.requestVideo() }
        _ = Self.settingsSync
        // The watch's recording screen is red on black in Night Mode (issue #22).
        Self.watchSession.isNightModeOn = { settings.isNightModeOn }
        Self.watchSession.activate()
        // Leave less behind (issue #135): delete what an earlier run left in the temporary
        // folders, before the camera starts. Debug builds read the container scan first
        // (`-NopeContainerScan`) and can leave a file afterwards (`-NopeSimulatedLeftover`). The
        // simulated drive's folder isn't the app's own, so it is emptied before the scan.
        #if DEBUG
        SimulatedVideo.eraseDrives()
        ContainerScan.beforeSweep()
        #endif
        TemporaryFiles.app.sweep()
        ImportedViewfinderTables.delete(in: .applicationSupportDirectory)
        #if DEBUG
        ContainerScan.afterSweep(.app)
        #endif
    }

    /// The app's single window, showing the camera screen. iPad multiple windows are off for 1.0.0
    /// (`UIApplicationSupportsMultipleScenes` is false in `NopeApp-Info.plist`, and the generated
    /// scene manifest, which allows them, is off): one camera screen serves Siri, Shortcuts and the
    /// watch, and reports the scene phase to the one model.
    var body: some Scene {
        WindowGroup {
            #if DEBUG
            // Debug builds only: `-NopeTagCheckRun`, `-NopeCameraProbe` or an armed run replace the
            // camera screen (docs/TESTING.md, "Tag check"). Release builds don't contain them.
            switch DebugRunLaunch.decision {
            case .perform(.tagCheck):
                // Drives the app's own backend: no second capture session.
                TagCheckScreen(backend: Self.backend)
            case .perform(.probe):
                // Apple's sample capture pipeline with its own session; the app's backend never
                // starts in this launch. Run it only on a freshly restarted phone
                // (docs/TESTING.md, "Black frames").
                CameraProbeScreen()
            case .armed(let run):
                Text(verbatim: "Debug run \(run.rawValue) armed. Close nope. and open it from the Home Screen.")
                    .padding()
            case .none where LiveActivityGallery.isRequested:
                // UI tests only: the Live Activity layouts (`-NopeLiveActivityGallery`).
                LiveActivityGallery()
            case .none where ContainerScan.isRequested:
                // UI tests and device checks only: the files the last session left in the
                // container (`-NopeContainerScan`, issue #135).
                ContainerScanScreen(result: ContainerScan.found)
            case .none where ProcessInfo.processInfo.arguments.contains("-NopeButtonGallery"):
                // UI tests only: every custom button type and state (`-NopeButtonGallery`).
                NopeButtonGallery(isNightMode: UserDefaults.standard.bool(forKey: "NopeButtonGallery.night"))
            case .none where NoticeGallery.isRequested:
                // UI tests only: every notice form (`-NopeNoticeGallery`, issue #221).
                NoticeGallery()
            case .none where FrameRateTestScreen.isRequested:
                // One device check only: the cameras' real frame rates (`-NopeFrameRateTest`).
                FrameRateTestScreen()
            case .none where SpeedTestScreen.isRequested:
                // One device check only: drawing and encoding made frames (`-NopeSpeedTest`).
                SpeedTestScreen()
            case .none where TextRuleGallery.isRequested:
                // UI tests only: whole and broken texts (`-NopeTextRuleGallery`).
                TextRuleGallery()
            case .none:
                cameraScreen
                    // Device checks only: the entry sweep (`-NopeDeviceSweep`).
                    .modifier(RunsDeviceSweep(model: model, settings: settings, pictureStyles: pictureStyles))
                    // One device check only: the look's speed (`-NopeLookSpeedTest`).
                    .modifier(RunsLookSpeedTest(model: model, settings: settings, pictureStyles: pictureStyles))
            }
            #else
            cameraScreen
            #endif
        }
        // The Camera menu: Space takes a photo from a hardware keyboard, listed in the iPad
        // menu bar and keyboard shortcuts overlay.
        .commands { CameraCommands(model: model) }
    }

    /// Whether the app offers no way to open Photos, as the Lock Screen camera doesn't: Debug
    /// builds only, with `-NopeSimulatedLockScreenCamera`, for the Last Photo viewer's UI test
    /// (XCTest can't launch the capture extension).
    private static var simulatesLockScreenCamera: Bool {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains("-NopeSimulatedLockScreenCamera")
        #else
        false
        #endif
    }

    /// Whether to behave as with VoiceOver or Switch Control on, which the Simulator can't run,
    /// so the focus square and Lock don't fade: Debug builds only, with
    /// `-NopeSimulatedAssistiveTechnology`, for the UI tests (docs/design/device-feedback-1.0.md,
    /// section 5).
    private static var simulatesAssistiveTechnology: Bool {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains("-NopeSimulatedAssistiveTechnology")
        #else
        false
        #endif
    }

    /// The camera screen with the live viewfinder and the hardware shutter.
    ///
    /// The volume buttons and the Camera Control are the shutter through `onCameraCaptureEvent`
    /// (AVKit, iOS 18): its single handler gets both the primary and the secondary button
    /// (`AVCaptureEventInteraction.init(handler:)`). The model takes a photo on release of the
    /// button, as the system Camera app does, or in burst mode, takes a burst while it is held.
    /// The system delivers these events only while a capture session runs; while the camera
    /// isn't running, the interaction is off, so the buttons keep their system behavior.
    ///
    /// The view is built in three parts, ``cameraWithEnvironment``, ``cameraWithControls`` and this
    /// one: one chain with every modifier is too long for the Swift compiler to type-check.
    private var cameraScreen: some View {
        cameraWithControls
            // .cube files another app opens in this app ("Open in", the share sheet; issue #362, the
            // maintainer's decision of 2026-12-22). The one opened-URL handler in the app: it takes
            // only local .cube files (``ScreenRequest/requestPictureStyleImport(_:)``), and LUTs
            // reads and checks them as picked files.
            .onOpenURL { url in ScreenRequest.shared.requestPictureStyleImport(url) }
            // The battery and Low Power Mode warnings follow the system's change notifications;
            // nothing polls (AGENTS.md, "Battery").
            .task { await refreshDeviceStatus(on: UIDevice.batteryLevelDidChangeNotification) }
            .task { await refreshDeviceStatus(on: UIDevice.batteryStateDidChangeNotification) }
            .task { await refreshDeviceStatus(on: .NSProcessInfoPowerStateDidChange) }
            // The Last Photo viewer's previews are the first thing to let go when memory is low;
            // leaving the foreground releases them too (docs/PRIVACY.md, "Last photo and its
            // details").
            .task {
                for await _ in NotificationCenter.default.notifications(named: UIApplication.didReceiveMemoryWarningNotification) {
                    await model.send(.releasePhotoPreviews)
                }
            }
            // The compare view's pictures (issue #55); set once, as for the location below.
            .task { if model.comparison.renderer == nil { model.comparison.renderer = Self.makeComparisonRenderer() } }
            // The person's save settings (formats, metadata, signing) apply from the next photo, with
            // the copies' compression, bit depth and size always the app's (`FilesConfig`).
            .onChange(of: settings.save, initial: true) { _, save in
                model.saveSettings = FilesConfig.withCopyQuality(save)
            }
            // The picture style library the camera steps through and saves with (issue #362): the
            // chosen style applies from the next photo, and only while it is enabled.
            .onChange(of: pictureStyles.library, initial: true) { _, library in model.pictureStyles = library }
            // Shutter Sound applies from the next photo (issue #128).
            .onChange(of: settings.shutterSound, initial: true) { _, isOn in model.shutterSoundIsOn = isOn }
            // Manual Controls in Settings (issue #441): which controls the row shows.
            .onChange(of: settings.hiddenManualControls, initial: true) { _, hidden in model.manual.hiddenControls = hidden }
            // Location runs only while the Location switch is on and the camera is running
            // (AGENTS.md, "Battery"); LocationTagging holds the rule.
            .task(id: [settings.metadata.isOn(.location), model.sessionStatus == .running]) {
                // Set once: assigning an observed property, even the same object, redraws the camera.
                if model.location !== location { model.location = location }
                await location.update(
                    isOn: settings.metadata.isOn(.location), cameraIsRunning: model.sessionStatus == .running)
            }
            // The "Manual controls" option from Settings shows or hides the manual controls. A
            // preset sets them up itself, with the astro helper, so its change isn't sent again.
            .task(id: settings.showsManualControls) {
                guard !presets.handlesManualControlsChange(to: settings.showsManualControls) else { return }
                await model.send(.manual(.setEnabled(settings.showsManualControls)))
            }
            // "Fast Shutter": full auto's shutter rule, applied when the camera opens and whenever the
            // choice changes (in Settings or the quick-controls tray).
            .task(id: settings.fastShutter) {
                await model.send(.auto(.setFastShutter(settings.fastShutter)))
            }
            // Face Detection (issue #57): applied when the camera opens and whenever it changes.
            .task(id: settings.followsFaces) {
                await model.send(.auto(.setFollowsFaces(settings.followsFaces)))
            }
            // A setting the app offers no more: a choice stored by a test build is undone.
            .task(id: settings.smoothsPhotoFocus) { RemovedSettings.reset(in: settings) }
            // Optical Stabilization: applied when the camera opens and whenever it changes. It applies from
            // the next photo and never restarts the camera.
            .task(id: settings.stabilizesLens) {
                await model.send(.setLensStabilization(settings.stabilizesLens))
            }
            // Camera Control: the settings a light press on the button changes, applied when the
            // camera opens and whenever they change; the camera keeps the button's pickers in step
            // with its state, and performs what the person picks there.
            .task(id: settings.captureControlItems) {
                model.captureControls.labels = CameraControlButton.labels
                await model.send(.setCaptureControlItems(settings.captureControlItems))
            }
            .task { await model.observeCaptureControls() }
            .task { await model.serveCaptureControlPicks() }
            // The photo size of each lens that offers a choice (issue #57).
            .task(id: settings.photoSizes) {
                await model.send(.setPhotoSizes(settings.photoSizes))
            }
            // Distortion Correction (decision 211, item A7): applied when the camera opens and
            // whenever it changes; the camera restarts only where it changes the next photo.
            .task(id: settings.correctsDistortion) {
                await model.send(.setDistortionCorrection(settings.correctsDistortion))
            }
            // "Start in clean view": applied when the camera opens and whenever the option changes;
            // the camera's own button still toggles clean view at any time.
            .task(id: settings.startsInCleanView) {
                await model.send(.setCleanView(settings.startsInCleanView))
            }
            // The remembered flash mode and light brightness (issue #38); the light itself always
            // starts off.
            .task(id: settings.flashMode) {
                await model.send(.light(.setFlashMode(settings.flashMode)))
            }
            .task(id: settings.torchLevel) {
                await model.send(.light(.setTorchLevel(settings.torchLevel)))
            }
            // A control's change normally arrives at once (`SharedSettingsSync`); reading the store
            // again on return to the foreground also covers a signal sent while the app was suspended.
            // Without a change, the copy is handed over again: a retry while Settings shows the
            // notice, and the confirmation of a control's own hand-off (issue #134).
            .onChange(of: scenePhase) { _, phase in
                if phase == .background {
                    ScreenRequest.shared.discardOpenedFiles(whileImporting: Self.sharedPictureStyles.isImporting)
                }
                // Picture styles that couldn't be read while the device was locked are read now.
                if phase == .active {
                    Self.sharedPictureStyles.reloadIfNeeded()
                }
                if phase == .active, Self.settingsSync != nil {
                    if settings.reload() { Self.settingsDidChange() } else { Self.lockScreenCopy.returnedToForeground() }
                }
                #if DEBUG
                // UI tests: the simulated camera is interrupted in the background, as AVFoundation's is.
                SimulatedCameraLaunch.followScenePhase(phase == .background, backend: Self.backend)
                #endif
            }
    }

    /// The app's marketing version, such as 1.3.0.
    private static var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
    }

    /// How the viewfinder shows Log video, or `nil` for as recorded (issue #393).
    private var viewfinderPreview: LogPreview? {
        LogPreview(settings: settings, isInVideo: model.video.isOn, plan: model.video.plan)
    }

    /// What a connected monitor shows: the camera's picture alone in Video while Clean Picture on
    /// Monitor is on, else the iPhone's mirrored screen.
    private var monitorLook: CleanMonitorRule.Look {
        CleanMonitorRule.look(
            isOn: settings.video.showsCleanMonitorPicture, isInVideo: model.video.isOn,
            recordsLog: model.video.plan?.format.logCurve != nil, style: model.appliedPictureStyle,
            preview: viewfinderPreview)
    }

    /// The device's external drives, for videos and photos (issue #251), or `nil` for none: in the
    /// simulated Lock Screen camera, which saves to Photos only, as the real one does, and in a
    /// simulated camera without a simulated drive.
    private static let driveStorage: (any ExternalStorage)? = {
        guard !simulatesLockScreenCamera else { return nil }
        #if DEBUG
        if SimulatedCameraLaunch.scenario != nil { return SimulatedVideo.storage }
        #endif
        return SystemExternalStorage(brand: .app)
    }()

    /// The camera model, with the app's video choices and the saver of its recordings.
    private static func makeModel() -> CameraModel {
        let model = CameraModel(
            driveOptions: DriveConfig.options, timingOptions: TimingConfig.options, backend: backend,
            saver: makeSaver().savingToDrives(of: driveStorage), deviceStatusReader: makeDeviceStatusReader())
        model.video.runsOverLockScreen = simulatesLockScreenCamera
        model.video.options = VideoConfig.options
        model.video.metadataOptions = VideoConfig.metadata(appVersion: appVersion)
        model.video.pictureStyleOptions = PictureStylesConfig.rendering
        #if DEBUG
        if SimulatedCameraLaunch.scenario != nil {
            model.video.storage = driveStorage
            model.video.saver = SimulatedRecordingSaver(storage: SimulatedVideo.storage)
            return model
        }
        #endif
        model.video.storage = driveStorage
        model.video.saver = RecordingSaver(
            library: movieLibrary, rewriter: SystemMovieRewriter(brand: .app), signer: makeSigner(),
            storage: driveStorage,
            pictures: MoviePictures(
                reader: SystemMovieFrameReader(), previewer: makePreviewer(), limits: NopeConfiguration.app.viewer),
            freeBytes: SystemFreeSpace.bytes(at:))
        return model
    }

    /// Where recordings go: Photos. In Debug builds a device sweep keeps none (``DeviceSweep``).
    private static var movieLibrary: any MovieLibrary {
        #if DEBUG
        if DeviceSweepLaunch.isRequested { return DiscardingMovieLibrary() }
        #endif
        return PhotoKitMovieLibrary(brand: .app)
    }

    /// Where photos go: Photos. In Debug builds a device sweep keeps none (``DeviceSweep``).
    private static var photoLibrary: any PhotoLibrary {
        #if DEBUG
        if DeviceSweepLaunch.isRequested { return DiscardingPhotoLibrary() }
        #endif
        return PhotoKitLibrary(brand: .app)
    }

    /// The first part of ``cameraScreen``: the camera with its viewfinder and the values the app
    /// puts in its environment.
    private var cameraWithEnvironment: some View {
        CameraScreen(model: model, settings: settings, presets: presets) { source in
            #if DEBUG
            // The UI tests' simulated pictures (``SimulatedViewfinderPlaceholder``).
            Viewfinder(source: source) { SimulatedViewfinderPlaceholder() }
                .modifier(RedViewfinder(style: model.appliedPictureStyle, preview: viewfinderPreview, monitor: monitorLook))
            #else
            Viewfinder(source: source, background: Color(white: ViewfinderConfig.backgroundWhite))
                .modifier(RedViewfinder(style: model.appliedPictureStyle, preview: viewfinderPreview, monitor: monitorLook))
            #endif
        }
        .environment(\.cameraUprightRotation, orientation.rotation)
        // On a foldable iPhone, the front camera beside the display the camera is shown on.
        .modifier(FollowsDisplay(model: model))
        // The Photo or Video mode and the video settings (issue #22).
        .modifier(FollowsVideoSettings(model: model, settings: settings, storesMode: !Self.simulatesLockScreenCamera, backgroundTime: SystemBackgroundTime()))
        .environment(\.simulatesAssistiveTechnology, Self.simulatesAssistiveTechnology)
        // The Assistant Access hints, cards and session list (issue #82). The simulated Lock Screen
        // camera has none, as the capture extension has none.
        .environment(\.assistantSession, Self.simulatesLockScreenCamera ? nil : Self.assistantSession)
        // The Quick Start guide's invitation card (issue #117). The Lock Screen camera shows none.
        .environment(\.guideInvitation, Self.simulatesLockScreenCamera ? nil : Self.guideInvitation)
        // Quick Start's page about video: beside Photo, or first where the camera is in Video only
        // (issue #22).
        .environment(\.guideVideo, GuideVideo(isAvailable: model.video.isAvailable, offer: model.video.offer))
        // The notice in Settings while the Lock Screen camera hasn't received a change (issue
        // #134). The Lock Screen camera shows none: it can't know a newer copy exists.
        .environment(\.lockScreenCopyStatus, Self.simulatesLockScreenCamera ? nil : Self.lockScreenCopy)
        // Help's "?" and Learn More (docs/design/manual-1.1.md, 20.4). The Lock Screen camera has
        // no Help, as the capture extension leaves this off.
        .environment(\.offersHelp, !Self.simulatesLockScreenCamera)
        // The Lock Screen camera counts as active while it runs, so it is never covered (issue
        // #136), as the capture extension sets.
        .environment(\.sceneActivitySource, Self.simulatesLockScreenCamera ? .shownWhileRunning : .system)
        // Help's pictures, decoded here: NopeUI can only find their files (item 43 of the 1.1
        // bug list).
        .environment(\.manualImages, .app)
        .modifier(FollowsWindowSizeClasses())
        // Every screen is dark, whatever the device's light or dark setting.
        .modifier(SetsWindowAppearance())
        .environment(\.cameraGravitySource, Self.gravitySource)
        .environment(\.whiteBalanceBoxSide, ViewfinderConfig.whiteBalanceBoxSide)
        .environment(\.safeAreaShare, ViewfinderConfig.safeAreaShare)
        .environment(\.cameraPresentsSheet, SheetPresentationAction { [orientation] in AppDelegate.setSheetPresented($0, held: orientation.rotation) })
        // A tap anywhere on a Custom Colors row opens UIKit's color picker (release-1.2.md, 9.2).
        // The Lock Screen camera has no Appearance sheet.
        .environment(\.colorPickerPresenter, Self.simulatesLockScreenCamera ? nil : SystemColorPicker.presenter)
        // Open Settings goes to nope.'s own page in the Settings app (UIKit,
        // `openSettingsURLString`), opened only when the person taps the button.
        .environment(
            \.openAppSettings,
            CameraAction {
                guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
                UIApplication.shared.open(url)
            })
        // Open in Photos in the Last Photo viewer, and Open Photos in the Last Photo spot before
        // the first photo (issue #36; docs/design/device-feedback-1.0.md, section 1), open the
        // Photos app only when the person taps. Add-only access can't read the library, and iOS
        // has no documented way to open Photos at one asset, so this opens Photos with its
        // `photos-redirect:` URL, which isn't documented by Apple either (an owner decision;
        // docs/TESTING.md, "On-device checks"). When iOS answers that it did not open (the
        // completion of `UIApplication.open(_:options:completionHandler:)` with `false`), the
        // viewer or the camera says so (issue #148). The Lock Screen camera has neither.
        .environment(
            \.openPhotosApp,
            Self.simulatesLockScreenCamera
                ? nil
                : CameraAction { [model] in
                    #if DEBUG
                    // UI tests only: `-NopeSimulatedPhotosOpen fail` answers without opening Photos.
                    if let answers = SimulatedPhotosOpen.answers {
                        Self.photosOpenStatus.recordOpen(
                            answers.next(), from: PhotosOpenStatus.Place.current(isViewerOpen: model.isViewerOpen))
                        return
                    }
                    #endif
                    guard let url = URL(string: "photos-redirect://") else { return }
                    UIApplication.shared.open(url) { didOpen in
                        // The place is read when iOS answers: if the viewer closed in between, the
                        // message shows on the camera, where the person is, and not in the viewer
                        // the next time it opens.
                        Task { @MainActor in
                            Self.photosOpenStatus.recordOpen(
                                didOpen, from: PhotosOpenStatus.Place.current(isViewerOpen: model.isViewerOpen))
                        }
                    }
                })
        .environment(\.photosOpenStatus, Self.simulatesLockScreenCamera ? nil : Self.photosOpenStatus)
        // Picture styles (issue #362): none in the Lock Screen camera (plan decision PS22). The
        // backup ZIP is made in the share folder, which the launch sweep empties
        // (`TemporaryFiles.sweep()`), so an export the app was closed during leaves nothing.
        .environment(\.pictureStyles, Self.simulatesLockScreenCamera ? nil : pictureStyles)
        .environment(\.showsNoPictureStyleHint, PictureStylesConfig.showsNoStyleHint)
        .environment(
            \.pictureStyleStaging,
            TemporaryFiles.app.url(of: .share).appending(path: "PictureStyleBackup", directoryHint: .isDirectory))
    }

    /// The second part of ``cameraScreen``: ``cameraWithEnvironment`` with the hardware shutter, the
    /// screen keeper, the Live Activity, Siri, the Apple Watch and, in Debug builds, the UI tests'
    /// simulated events.
    private var cameraWithControls: some View {
        cameraWithEnvironment
            // The view the capture events put the camera in reaches the screen's lower edge, so the
            // record button under a wide video's picture takes its touches there (issue #439).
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
            // After a relaunch during Astro (off at every launch), night mode stays as it was, so the
            // screen opens red in the dark; it becomes the person's (owner decision, 2026-11-18). Only
            // the app does this, never the Lock Screen camera, whose camera screen must leave the
            // app's record alone (issue #108); the simulated Lock Screen camera skips it too.
            .task { if !Self.simulatesLockScreenCamera { model.forgetNightModeFromAstroAtLaunch(settings: settings) } }
            // The Timer and Burst choices (issue #265): the stored delay and burst speed, and Timer
            // when the camera was on it when last closed; each change on the camera is stored. Only the
            // app stores them, never the Lock Screen camera, as for night mode above.
            .task {
                // A Timer the person hid since is not where the camera opens, now or once it is
                // shown again (issue #265).
                if !Self.simulatesLockScreenCamera { settings.forgetTimerStartIfHidden() }
                await model.restoreCamera(from: settings)
            }
            .onChange(of: model.rememberedDrive) { old, choices in
                if !Self.simulatesLockScreenCamera { settings.storeRememberedDrive(choices, changedFrom: old) }
            }
            .environment(\.seriesScreenKeeper, screenKeeper)
            // Keep Screen On (issue #97): offered here, where the app has a keeper, and told about
            // touches and VoiceOver focus changes.
            .environment(\.offersKeepScreenOn, true)
            // Settings and the format details are popovers on iPad only: an unfolded iPhone has a
            // regular width too, but not the room for them.
            .environment(\.offersPopovers, UIDevice.current.userInterfaceIdiom == .pad)
            .reportsScreenActivity(to: screenKeeper)
            // The Live Activity follows the camera model while the camera screen is shown; its Stop
            // button stops the interval series here (StopSeriesIntent runs in the app).
            .environment(\.offersLiveActivity, ActivityAuthorizationInfo().areActivitiesEnabled)
            .task {
                SeriesActivityActions.stop = { [liveActivities, model] in await liveActivities.stopSeries(model) }
                // The delay before a burst the watch started is the burst's countdown (issue #181).
                liveActivities.watchBurstGuard = Self.watchSession.burstGuard
                await liveActivities.observe(model)
            }
            // Inactive (Control Center, a system alert) is still the foreground: the camera keeps
            // shooting. An activity starts only while the app is active.
            .onChange(of: scenePhase, initial: true) { _, phase in
                liveActivities.isInForeground = phase != .background
                liveActivities.isActive = phase == .active
            }
            .onChange(of: settings.showsLiveActivity, initial: true) { _, isOn in liveActivities.isEnabled = isOn }
            .onChange(of: settings.isNightModeOn, initial: true) { _, isOn in liveActivities.isNightMode = isOn }
            // A burst's frames get previews the size of the screen (BurstPreviewSize).
            .task { model.screenPixelSize = ScreenPixelSize.longSide() }
            // Siri and Shortcuts requests are performed while the camera screen is shown.
            .task { await model.serveShortcuts(from: Self.shortcuts, settings: settings, presets: presets) }
            // The Apple Watch app's shutter and status (issue #63), while the camera screen is shown.
            .task { await Self.watchSession.serve(model: model, inbox: Self.shortcuts) }
            // The burst card says when the phone ended a watch burst for a lost link (string 168).
            .environment(\.watchBurstGuard, Self.watchSession.burstGuard)
            .environment(\.watchHapticTrial, Self.watchSession.isSupported ? Self.watchSession.hapticTrial : nil)
            #if DEBUG
            // UI tests only: `-NopeSimulatedShortcut <seconds>` sends a Take Photo request.
            .task { await SimulatedShortcut.run(with: Self.shortcuts, gate: Self.assistantGate) }
            // UI tests only: `-NopeSimulatedNightModeSwitch <seconds>` switches Night Mode from outside
            // the screens, as Siri or Control Center do.
            .task { await SimulatedNightModeSwitch.run(settings: settings) }
            // UI tests only: `-NopeSimulatedHardwareButton` takes a hardware shutter press from the
            // test, which the Simulator can't make (issue #109).
            .task { await SimulatedHardwareButton.run(model: model) }
            // UI tests only: a simulated low-memory warning (issue #327).
            .task { await SimulatedMemoryWarning.run() }
            // UI tests only: `-NopeSimulatedWatchBurst <seconds>` sends the watch's Start Burst.
            .task { await SimulatedWatchBurst.run(model: model, inbox: Self.shortcuts, burstGuard: Self.watchSession.burstGuard) }
            // UI tests only: `-NopeSimulatedTextSizes` changes the text size when a test asks.
            .task { await SimulatedTextSize.run() }
            // UI tests only: `-NopeSimulatedDriveChange` sets Single from outside the camera screen.
            .task { await SimulatedDriveChange.run(model: model) }
            // UI tests only: `-NopeSimulatedShareName <name>` gives every share that random name.
            .task { SimulatedShare.applyName(to: model) }
            .overlay(alignment: .center) { SimulatedShortcut.ResultView() }
            // UI tests only: `-NopeSimulatedSilenceLog` shows what each photo asked for (issue #128).
            .overlay(alignment: .top) { SimulatedShutterSound.LogView(model: model) }
            // UI tests only: `-NopeSimulatedPinchLabelSeconds <seconds>` keeps a pinch's lens label up.
            .environment(\.lensPinchLabelSeconds, SimulatedPinch.labelSeconds)
            // UI tests only: `-NopeSimulatedAppStoreID <digits>` shows the Rate or Review row on About.
            .modifier(SimulatedAppStore.Override())
            // UI tests only: `-NopeSimulatedClock <HH:mm>` fixes the time Night Mode's indicator shows.
            .modifier(SimulatedClock.Override())
            // UI tests only: `-NopeSimulatedZoomDuringDrag` and `-NopeSimulatedDragCancel` do what a
            // second finger or the system does during a swipe down in the viewer (issue #196).
            .modifier(SimulatedViewerDrag.Override())
            // UI tests only: `-NopeSimulatedSceneInactive` draws the privacy cover on the test's
            // request, as if the scene weren't active (issue #136).
            .modifier(SimulatedSceneInactive.Override())
            .modifier(SimulatedHelp(settings: settings, model: model, presets: presets))  // UI tests: `-NopeSimulatedHelp <place>`
            .environment(\.settingsAtLaunch, SimulatedSettingsPage.place)  // UI tests: `-NopeSimulatedSettingsPage <page>`
            #endif
    }

    /// Reads the storage and battery again each time the notification is posted, for as long as
    /// the camera screen is shown.
    ///
    /// - Parameter name: A battery or power state notification.
    private func refreshDeviceStatus(on name: Notification.Name) async {
        for await _ in NotificationCenter.default.notifications(named: name) {
            model.deviceStatus.refresh()
        }
    }

    /// The screen keeper: the system's screen and Keep Screen On's standard times, or in Debug
    /// builds launched by the UI tests, a starting brightness and shorter times
    /// (``SimulatedScreen``).
    @MainActor private static func makeScreenKeeper() -> SeriesScreenKeeper {
        #if DEBUG
        return SeriesScreenKeeper(
            screen: SimulatedScreen.screen() ?? SystemScreen(), dimmedBrightness: TimingConfig.options.dimmedBrightness,
            rule: SimulatedScreen.rule() ?? .standard)
        #else
        return SeriesScreenKeeper(screen: SystemScreen(), dimmedBrightness: TimingConfig.options.dimmedBrightness)
        #endif
    }

    /// The storage and battery reader: fixed values for a UI test in Debug builds, otherwise
    /// the system's.
    @MainActor private static func makeDeviceStatusReader() -> any DeviceStatusReading {
        #if DEBUG
        if let reader = SimulatedDeviceStatus.reader() { return reader }
        #endif
        return SystemDeviceStatusReader()
    }

    /// The level's motion readings: Core Motion, or in Debug builds launched by the UI tests, a
    /// fixed reading (``SimulatedGravity``), because the Simulator has no motion sensors.
    private static var gravitySource: any GravitySource {
        #if DEBUG
        if let simulated = SimulatedGravity.fromLaunchArguments() { return simulated }
        #endif
        return MotionGravitySource(updateInterval: ViewfinderConfig.levelUpdateInterval)
    }

    /// Where settings are stored: the App Group's `UserDefaults`, shared with the controls (with
    /// the settings of earlier versions moved in once), or in Debug builds launched by the UI
    /// tests, an empty store of their own, so every test starts from the defaults.
    private static func makeSettingsStore() -> UserDefaults {
        #if DEBUG
        if let store = SimulatedCameraLaunch.settingsStore() { return store }
        #endif
        // Before the store is prepared, which makes a new install look like an update (issue #449).
        if let shared = SharedSettings.store() { NopeStoredDataUpdates.run(in: UserDefaultsSettingsStore(shared)) }
        return SharedSettings.appStore()
    }

    /// Follows the shared settings, and hands the current ones to the Lock Screen camera.
    ///
    /// - Returns: The sync, or `nil` without the App Group or in a UI test.
    private static func makeSettingsSync() -> SharedSettingsSync? {
        #if DEBUG
        // UI tests with `-NopeSimulatedHandOff`: their own changes to a setting run the simulated
        // hand-off (not the app's own launch writes, so a test starts without a notice), and
        // nothing reaches the controls.
        if SimulatedHandOff.behavior != nil {
            let changed = SimulatedHandOff.settingsChangeFilter(settings: sharedSettings)
            return SharedSettingsSync(settings: sharedSettings, signal: LocalSettingsChangeSignal()) {
                if changed() { lockScreenCopy.settingsDidChange() }
            }
        }
        if SimulatedCameraLaunch.scenario != nil { return nil }
        #endif
        guard let signal = SharedSettings.changeSignal else { return nil }
        let sync = SharedSettingsSync(settings: sharedSettings, signal: signal) { settingsDidChange() }
        settingsDidChange()
        return sync
    }

    /// After a settings change here or in a control: refreshes the Night Mode control and hands the
    /// settings to the Lock Screen camera, confirming they arrived (``lockScreenCopy``). Never
    /// called in UI tests, so they can't change either.
    private static func settingsDidChange() {
        ControlCenter.shared.reloadControls(ofKind: NopeControlKind.nightMode)
        lockScreenCopy.settingsDidChange()
    }

    /// The Lock Screen camera's copy status: the system's hand-off, or in Debug builds launched
    /// with `-NopeSimulatedHandOff`, a simulated one (``SimulatedHandOff``).
    ///
    /// - Returns: The status.
    private static func makeLockScreenCopyStatus() -> LockScreenCopyStatus {
        #if DEBUG
        if let simulated = SimulatedHandOff.status(settings: sharedSettings) { return simulated }
        #endif
        return LockScreenCopyStatus(
            settings: sharedSettings, handOff: SystemLockScreenCopyHandOff(),
            automaticRetryDelays: TimingConfig.lockScreenCopyRetryDelays)
    }

    /// The location service for this launch: a simulated one for a UI test scenario in Debug
    /// builds, otherwise Core Location.
    private static func makeLocationProvider() -> any LocationProviding {
        #if DEBUG
        if let provider = SimulatedLocationLaunch.provider() { return provider }
        #endif
        return CoreLocationProvider()
    }

    /// The save pipeline for this launch: simulated steps for a UI test scenario in Debug builds,
    /// otherwise the RAW developer, the ImageIO read-back and add-only PhotoKit.
    ///
    /// Every file is signed with Content Credentials when the signature switch is on: a new
    /// Secure Enclave key per file on a device (`platformKeyProvider()`), fully offline. If
    /// signing fails, the photo is saved unsigned and the status says so.
    private static func makeSaver() -> PhotoSaver {
        let version = appVersion
        #if DEBUG
        if let saver = SimulatedCameraLaunch.saver(appVersion: version) { return saver }
        #endif
        #if DEBUG
        // Debug builds time each preview with a signpost, and can make none, to measure what
        // previews cost a burst on a device (issue #104; docs/TESTING.md, "Burst rate").
        let previewer: any PhotoPreviewing = SignpostedPreviewer(Self.makePreviewer())
        let makesPreviews = PreviewCostLaunch.makesPreviews
        #else
        let previewer: any PhotoPreviewing = Self.makePreviewer()
        let makesPreviews = true
        #endif
        return PhotoSaver(
            developer: RAWDeveloper(options: NopeConfiguration.app.development),
            signer: makeSigner(),
            reader: ImageIOReadBack(), library: photoLibrary,
            appVersion: version, softwareName: NopeBrand.app.softwareName,
            thumbnailer: ImageIOThumbnailer(maximumPixelSize: NopeConfiguration.app.viewer.thumbnailPixelSize),
            previewer: previewer, makesPreviews: makesPreviews, shareStaging: ShareStaging(),
            metadataPolicy: NopeConfiguration.app.metadataPolicy, metadataText: NopeConfiguration.app.metadataText,
            dngPreview: NopeConfiguration.app.dngPreview, viewer: NopeConfiguration.app.viewer,
            pictureStyleOptions: PictureStylesConfig.rendering, dngLook: PictureStylesConfig.dngLook)
            // Save, Sign and Read back in Instruments' Points of Interest, beside the capture's
            // signposts (issue #254; docs/TESTING.md, "Capture timing").
            .signposted(by: SystemSaveSignposter(brand: .app))
    }

    /// The signer of photos and recordings, with a new key for each file.
    private static func makeSigner() -> ContentCredentialsSigner {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        return ContentCredentialsSigner(
            keyProvider: platformKeyProvider(), generator: ClaimGenerator(name: NopeBrand.app.signerName, version: version),
            certificateName: NopeBrand.app.certificateName)
    }

    /// The picture style library for this launch, in Application Support's
    /// `PictureStylesConfig.folderName` folder; in Debug builds launched by the UI tests, one
    /// folder in the temporary directory that each launch empties first, so each test starts
    /// with no styles, or with those it asks for (`SimulatedPictureStyles`), and no test leaves
    /// a file behind for the next launch's container scan to find.
    private static func makePictureStyles() -> PictureStyles {
        var folder = URL.applicationSupportDirectory.appending(
            path: PictureStylesConfig.folderName, directoryHint: .isDirectory)
        #if DEBUG
        if SimulatedCameraLaunch.scenario != nil {
            folder = FileManager.default.temporaryDirectory.appending(
                path: "NopeUITestStyles", directoryHint: .isDirectory)
            try? FileManager.default.removeItem(at: folder)
        }
        #endif
        let styles = PictureStyles(
            store: PictureStyleFileStore(folder: folder, recoveredName: PictureStyleRecovery.name),
            capacity: PictureStylesConfig.capacity)
        #if DEBUG
        if SimulatedCameraLaunch.scenario != nil { SimulatedPictureStyles.add(to: styles) }
        #endif
        return styles
    }

    /// The Last Photo viewer's previewer, at the app's preview size and quality
    /// (`NopeConfiguration.app.viewer`, `FilesConfig`).
    private static func makePreviewer() -> ImageIOPreviewer {
        ImageIOPreviewer(
            maximumPixelSize: NopeConfiguration.app.viewer.previewMaximumPixelSize,
            quality: NopeConfiguration.app.viewer.previewQuality)
    }

    /// Decodes both photos of the comparison shot for the compare view (issue #55): ImageIO, in
    /// memory, up to 4032 pixels on the long side, the size of the 12 MP photos the app takes
    /// (`CapturePolicy` picks the lens's smallest photo size), so zooming in shows the photos'
    /// own pixels. In Debug builds launched by the UI tests, two plain colored pictures.
    private static func makeComparisonRenderer() -> any PhotoThumbnailing {
        #if DEBUG
        if SimulatedCameraLaunch.scenario != nil { return SimulatedComparisonRenderer() }
        #endif
        return ImageIOThumbnailer(maximumPixelSize: 4032)
    }

    /// The backend for this launch: the simulated one for a UI test scenario in Debug builds,
    /// otherwise the device's cameras.
    private static func makeBackend() -> any CaptureBackend {
        #if DEBUG
        if let backend = SimulatedCameraLaunch.backend() { return backend }
        #endif
        return AVFoundationCaptureBackend(brand: .app, capture: NopeConfiguration.app.capture) { look in
            let renderer = MovieLookRenderer(look: look)
            return { try renderer.render($0, into: $1) }
        }
    }
}

extension ManualImageProvider {
    /// The manual's bundled pictures, decoded with UIKit, which reads the HEIC files that
    /// `Image(_:bundle:)` couldn't find (``ManualImageProvider/bundled(decode:)``). Each file is
    /// 780 pixels wide and drawn at two pixels a point, its natural size of 390 points
    /// (`ManualFigure.naturalWidth`).
    static let app = ManualImageProvider.bundled { url in
        UIImage(contentsOfFile: url.path)?.cgImage.map { Image(decorative: $0, scale: 2) }
    }
}
