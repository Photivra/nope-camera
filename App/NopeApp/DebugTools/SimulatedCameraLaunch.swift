#if DEBUG
// Debug-only: the simulated camera scenarios the UI tests launch with. Compiled only in the
// Debug configuration; Release builds always use the device's cameras.

import Foundation
import NopeCapture
import NopeCore
import NopeUI
import SwiftUI

/// Chooses a ``SimulatedCaptureBackend`` scenario from the launch arguments, so the UI tests can
/// drive every camera state on the Simulator, which has no camera.
///
/// Launch with `-NopeSimulatedCamera <scenario>`, where the scenario is a ``Scenario`` raw value.
enum SimulatedCameraLaunch {
    /// The launch argument: `-NopeSimulatedCamera`.
    static let argument = "-NopeSimulatedCamera"

    /// Interrupts the simulated camera while the app is in the background and ends the
    /// interruption when it returns, as AVFoundation does for a real camera
    /// (`videoDeviceNotAvailableInBackground`), so the UI tests can leave and return during a run.
    ///
    /// Only an interruption this started is ended: every change of the scene's phase used to end
    /// any interruption, so the launch's own move to active ended the `interrupted` and
    /// `multitasking` scenarios' interruption, and their message never showed.
    ///
    /// - Parameters:
    ///   - isInBackground: Whether the app is in the background now.
    ///   - backend: The launch's backend; anything but the simulated one is left alone.
    ///
    /// The `slowStart` scenario's held start (``HeldStartBackend``) is released the first time
    /// the app goes to the background.
    @MainActor static func followScenePhase(_ isInBackground: Bool, backend: any CaptureBackend) {
        let held = backend as? HeldStartBackend
        if isInBackground, let held { Task { await held.release() } }
        guard let simulated = (backend as? SimulatedCaptureBackend) ?? held?.simulated,
            let event = backgroundEvent(isInBackground: isInBackground, interruptedForBackground: &interruptedForBackground)
        else { return }
        simulated.emit(event)
    }

    /// Whether ``followScenePhase(_:backend:)`` interrupted the camera for the background and
    /// hasn't ended it yet.
    @MainActor static var interruptedForBackground = false

    /// The event for a change of the scene's phase: an interruption on entering the background,
    /// its end on leaving it, and nothing otherwise (another phase change, or a return the
    /// background interruption wasn't sent for).
    ///
    /// - Parameters:
    ///   - isInBackground: Whether the app is in the background now.
    ///   - interruptedForBackground: Whether the camera is interrupted for the background;
    ///     updated.
    /// - Returns: The event to send, or `nil`.
    static func backgroundEvent(isInBackground: Bool, interruptedForBackground: inout Bool) -> CaptureEvent? {
        guard isInBackground != interruptedForBackground else { return nil }
        interruptedForBackground = isInBackground
        return isInBackground ? .interrupted(.backgrounded) : .interruptionEnded
    }

    /// A simulated camera state.
    enum Scenario: String, CaseIterable {
        /// Permission not asked yet; allowing it gives four lenses, the telephoto without RAW.
        case allow
        /// Access already allowed; the camera then reports another app using it.
        case interrupted
        /// Access already allowed; the device then reports critical heat.
        case hot
        /// Access already allowed; every capture fails.
        case captureFails
        /// Access already allowed; every photo is blank, so the first capture leads to the
        /// "isn't sending a picture" state after one restart.
        case blankPicture
        /// Access already allowed; the camera then reports iPad multitasking (Split View, Slide
        /// Over or Stage Manager).
        case multitasking
        /// Access already allowed; no lens has Bayer RAW, like an iPad without RAW, so every
        /// photo is the labeled fallback.
        case noRAW
        /// Access already allowed; every finished file fails the metadata read-back (a simulated
        /// future system tag), so nothing is saved.
        case metadataRejected
        /// Access already allowed; adding to the photo library is not allowed.
        case photosDenied
        /// Access already allowed; the first photo is saved and every later save fails, for a
        /// failure while the Last Photo viewer is open.
        case firstSaveOnly
        /// As `manual`, and the first photo is saved and every later save fails, for a bracket
        /// that stops part-way as the first capture.
        case manualFirstSaveOnly
        /// Access already allowed; signing fails, so photos are saved unsigned and the status
        /// says so.
        case signingFails
        /// Access already allowed; every signed file fails the read-back, so the unsigned files
        /// are saved and the status says they aren't signed.
        case signedFileRejected
        /// Access already allowed; lenses with manual controls: the wide lens has every control,
        /// including a variable aperture and S and I modes; the ultra wide has a fixed aperture
        /// and only P and M; the front camera has no manual focus. Pair it with
        /// `-NopeSettings.showsManualControls YES` to show the controls.
        case manual
        /// Access already allowed; each save takes half a second, so a photo stays saving long
        /// enough for the UI tests to see it. A burst's frames are taken while earlier ones save,
        /// so to see a burst run, use `burst`.
        case slowSaving
        /// As `slowSaving`, and each photo takes 0.4 seconds to take, so a tap on the shutter in
        /// burst mode ends before a second photo, and holding it takes a burst at a measurable
        /// rate (docs/design/BURST.md).
        case burst
        /// As `burst`, and the fourth photo fails, so a held burst ends by itself under the finger
        /// with "No Photo Taken"; later photos succeed, so one taken after it would show (issue 29b
        /// of the 1.1 device findings).
        case burstFailsLater
        /// As `manual`, and each save takes half a second, so the astro helper's frames run long
        /// enough for the UI tests to see and stop them.
        case astro
        /// As `astro`, and the simulated lens stops 0.05 short of each focus position, so a
        /// focus bracket's end card counts the frames not at their planned focus.
        case focusShort
        /// As `manual`, in light so low (ISO 3200 at 1/4 s) that the brightest frames of a wide
        /// bracket are beyond the wide lens's limits, so Bracket Settings marks them.
        case dimManual
        /// Access already allowed; lenses with the full-auto aids (tap to focus, exposure
        /// compensation, Close-Up) and focal lengths, in bright light.
        case aids
        /// As `aids`, in light too low for a handheld shutter: "Hold it steady or use a tripod".
        case dimLight
        /// As `aids`, with the wide lens stuck at its nearest focus while autofocus searches, a
        /// reading every quarter second for thirty seconds: the ultra wide suggestion.
        case tooClose
        /// As `aids`, the realistic close-up: autofocus searches while the wide lens sweeps in to
        /// its nearest position, then the lens rests there and the search has ended
        /// (docs/design/device-feedback-1.0.md, section 6). The ultra wide suggestion.
        case closeUpSweep
        /// Access already allowed; the four lenses, but the system refuses the light, as on a
        /// device too hot for it.
        case lightUnavailable
        /// Access already allowed; the comparison shot's second photo, with the phone's
        /// processing, always fails (issue #55).
        case comparisonFails
        /// Access already allowed; each photo takes 25 seconds to take, longer than a Siri or
        /// Shortcuts request waits for it (issue #149: its limit is 15 seconds for one photo
        /// with these lenses, which report no exposure range), so the request says it couldn't
        /// confirm the photo while the camera goes on taking and saving it.
        case slowCapture
        /// Access already allowed; the camera stays starting until the app first goes to the
        /// background (``HeldStartBackend``), so the UI tests see the first start's indicator
        /// for as long as they need (docs/design/LAUNCH-SCREEN.md, 6.3). No picture.
        case slowStart
        /// Access already allowed; the camera stops with a runtime error after each of its first
        /// starts (``startsBeforeItRuns``), so it stays stopped with the message that tries again;
        /// that start works (``HeldStartBackend``; issue #402). No picture.
        case keepsStopping
        /// As `manual`, with the Light Meter's readings (issue #184): ISO 400 at 1/250 s on the
        /// wide lens, 1.3 stops over the meter for two seconds, then 0.7 under for two, in turn
        /// for five minutes (``SimulatedMeterReading``).
        case lightMeter
        /// As `manual`, with the wide lens at its highest ISO and longest shutter and the scene
        /// 3 stops darker still: the Light Meter's "Too dark to meter".
        case lightMeterDark
        /// One wide lens that reports flickering light at 1/250 s, four times a second for two minutes, for
        /// the flicker hint in Video; pair it with `-NopeSimulatedVideo`.
        case flicker
        /// The `manual` wide lens at its lowest ISO, 1.5 EV over the meter, for the hint in Video that it
        /// is too bright for a shutter set by hand; pair it with `-NopeSimulatedVideo`.
        case tooBright
        /// As `lightMeter`, and the camera then reports another app using it, so the Light Meter
        /// page shows the camera's message and no reading.
        case lightMeterInterrupted
        /// As `lightMeter`, with a new reading every frame, about 30 a second, each a hundredth of
        /// a stop or so from the last, as a camera's meter reports them on a device; the page's
        /// value still reads EV 8.4 (``SimulatedMeterReading/everyFrame``). For the menus that
        /// must take a choice while the reading changes under them.
        case lightMeterEveryFrame
        /// Access already allowed; two front cameras, as on the iPad Air (5th generation)
        /// (docs/plans/notes-1.1/FL.md): a rear ultra wide and wide with Bayer RAW, and a front
        /// ultra wide (0.5×) and front (1×) camera, neither with Bayer RAW.
        case twoFront
        /// Access already allowed; the cameras of a foldable iPhone: a rear wide lens with Bayer
        /// RAW, and the inner and outer front cameras
        /// ('builtInOuterUltraWideCamera', 'builtInInnerUltraWideCamera') with no name, so no
        /// choice of front lens (docs/plans/notes-1.1/FL.md). The outer one has Bayer RAW and the
        /// inner one doesn't, only so that the UI tests can tell them apart by the format the
        /// viewfinder names: what the Duo's front cameras offer is not known. Pair it with
        /// `-NopeSimulatedDisplay` (``SimulatedDisplay``) on a Simulator with one display.
        case duo
        /// Access declined.
        case denied
        /// Access allowed, but no camera.
        case noCamera
    }

    /// Four lenses like an iPhone Pro's: ultra wide, wide and front with Bayer RAW, and a 5×
    /// telephoto without it, to show the labeled fallback. The wide lens has a flash and a
    /// torch; the others have neither.
    static let lenses: [Lens] = [
        Lens(id: "simulated-ultra-wide", kind: .ultraWide, bayerRAWFormat: "rgg4", magnification: 0.5),
        Lens(
            id: "simulated-wide", kind: .wide, bayerRAWFormat: "bgg4", magnification: 1, flashModes: FlashMode.allCases,
            hasTorch: true),
        Lens(id: "simulated-telephoto", kind: .telephoto, bayerRAWFormat: nil, magnification: 5),
        Lens(id: "simulated-front", kind: .front, bayerRAWFormat: "bgg4"),
    ]

    /// Two lenses like an iPad's without RAW: a wide and a front camera, neither with Bayer RAW.
    /// The wide lens lets the app turn off distortion correction and the front camera doesn't,
    /// so the UI tests see both processing notes (issue #80).
    static let lensesWithoutRAW: [Lens] = [
        Lens(id: "simulated-wide-no-raw", kind: .wide, bayerRAWFormat: nil, magnification: 1, distortionCorrection: .turnedOff),
        // Two photo sizes, so Settings offers the Photo Size choice (issue #57).
        Lens(
            id: "simulated-front-no-raw", kind: .front, bayerRAWFormat: nil,
            photoDimensions: [PhotoDimensions(width: 4032, height: 3024), PhotoDimensions(width: 8064, height: 6048)]),
    ]
    /// The `twoFront` scenario's lenses: two rear lenses with Bayer RAW, and two front lenses
    /// without it, named by their system zoom multipliers as on the iPad Air (5th generation).
    /// The scenario offers them as the app's capture options do (issue #297).
    static let twoFrontLenses: [Lens] = [
        Lens(id: "simulated-ultra-wide", kind: .ultraWide, bayerRAWFormat: "rgg4", magnification: 0.5),
        Lens(id: "simulated-wide", kind: .wide, bayerRAWFormat: "bgg4", magnification: 1),
        Lens(id: "simulated-front-ultra-wide", kind: .front, bayerRAWFormat: nil, magnification: 0.5),
        Lens(id: "simulated-front", kind: .front, bayerRAWFormat: nil, magnification: 1),
    ]

    /// The `duo` scenario's lenses: a rear wide lens, then the inner and outer front cameras,
    /// each marked with its display. The inner one is first, so that without a display Switch
    /// Camera takes it, and only the display makes it take the outer one.
    static let duoLenses: [Lens] = [
        Lens(id: "simulated-wide", kind: .wide, bayerRAWFormat: "bgg4", magnification: 1),
        Lens(id: "simulated-front-inner", kind: .front, bayerRAWFormat: nil, display: .inner),
        Lens(id: "simulated-front-outer", kind: .front, bayerRAWFormat: "bgg4", display: .outer),
    ]

    /// The `UserDefaults` suite that holds settings during UI tests.
    static let settingsSuiteName = "NopeUITestSettings"

    /// The launch argument that turns signing on in the emptied settings store:
    /// `-NopeSimulatedSigning`. Signing is off by default (issue #80); the UI tests of the
    /// signing messages pass it.
    static let signingArgument = "-NopeSimulatedSigning"

    /// The launch argument that leaves the Quick Start guide's invitation card unanswered in the
    /// emptied settings store, so the camera shows it: `-NopeSimulatedGuideCard`. Without it the
    /// invitation starts answered, so the card doesn't change the camera of the other UI tests
    /// (issue #117).
    static let guideCardArgument = "-NopeSimulatedGuideCard"

    /// The launch argument that leaves the one-time tip about the video format line open in the
    /// emptied settings store: `-NopeSimulatedVideoTip`. Without it the tip starts closed, so it
    /// doesn't change the camera of the other video tests (issue #22).
    static let videoTipArgument = "-NopeSimulatedVideoTip"

    /// The launch argument that lets the app decide Last Photo Opens on the emptied settings store
    /// as at its first launch of 1.1.0 (issue #263): `-NopeSimulatedLastPhotoInstall new` for a
    /// new install, `-NopeSimulatedLastPhotoInstall update` for a store 1.0.0 wrote (its marker,
    /// ``SharedSettingsStore/migrationKey``, is put in first). Without it the store holds Viewer,
    /// so the UI tests that open the viewer from Last Photo keep doing so.
    static let lastPhotoInstallArgument = "-NopeSimulatedLastPhotoInstall"

    /// The launch argument that keeps the UI test settings store as the previous launch left it,
    /// instead of emptying it: `-NopeSimulatedKeepSettings`. A test that relaunches the app to
    /// check what is remembered passes it to the second launch (issue #265).
    static let keepSettingsArgument = "-NopeSimulatedKeepSettings"

    /// An emptied settings store for a UI test launch, or `nil` without a scenario, so UI tests
    /// always start from the default settings and never change the real ones. With
    /// ``keepSettingsArgument``, the store is kept as the previous launch left it. With
    /// ``signingArgument``, signing is turned on in it; with `-NopeSimulatedSaveSettings <base64 json>`
    /// (``SimulatedFileTags/saveSettingsArgument``), the save settings are that JSON. The guide's
    /// invitation is answered unless ``guideCardArgument`` is given. Last Photo Opens is Viewer
    /// unless ``lastPhotoInstallArgument`` is given.
    @MainActor static func settingsStore() -> UserDefaults? {
        let arguments = ProcessInfo.processInfo.arguments
        guard arguments.contains(argument), let store = UserDefaults(suiteName: settingsSuiteName) else { return nil }
        if !arguments.contains(keepSettingsArgument) { store.removePersistentDomain(forName: settingsSuiteName) }
        if let index = arguments.firstIndex(of: SimulatedFileTags.saveSettingsArgument), index + 1 < arguments.count {
            // Base64, so the arguments domain reads it as a plain string: JSON text there made it
            // ignore the other arguments of the launch, such as the text size.
            store.set(Data(base64Encoded: arguments[index + 1]), forKey: SimulatedFileTags.saveSettingsKey)
        }
        if arguments.contains(signingArgument) {
            NopeSettings(store: UserDefaultsSettingsStore(store), configuration: .app).setSignsPhotos(true)
        }
        if !arguments.contains(guideCardArgument) { GuideInvitation(store: UserDefaultsSettingsStore(store)).dismiss() }
        if !arguments.contains(videoTipArgument) { VideoLineTip(store: UserDefaultsSettingsStore(store)).close() }
        if let index = arguments.firstIndex(of: lastPhotoInstallArgument), index + 1 < arguments.count {
            if arguments[index + 1] == "update" { store.set(true, forKey: SharedSettingsStore.migrationKey) }
            SharedSettingsStore.decideLastPhotoOpens(in: store)
        } else {
            NopeSettings(store: UserDefaultsSettingsStore(store), configuration: .app).setLastPhotoOpens(.viewer)
        }
        return store
    }

    /// The scenario in the launch arguments, or `nil` without one.
    static var scenario: Scenario? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: argument), index + 1 < arguments.count else { return nil }
        return Scenario(rawValue: arguments[index + 1])
    }

    /// The launch argument that colors the simulated viewfinder: `-NopeSimulatedViewfinder`.
    static let viewfinderArgument = "-NopeSimulatedViewfinder"

    /// The simulated viewfinder's color from the launch arguments (`white`, `yellow` or
    /// `black`) as sRGB components, or `nil` for the default dark gray. White and black are the
    /// two uniform scenes that bound every scene behind a background over the picture
    /// (`OverlayContrastUITests`, issue #250).
    static var viewfinderComponents: (red: Double, green: Double, blue: Double)? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: viewfinderArgument), index + 1 < arguments.count else { return nil }
        switch arguments[index + 1] {
        case "white": return (1, 1, 1)
        case "yellow": return (1, 1, 0)
        case "black": return (0, 0, 0)
        default: return nil
        }
    }

    /// Whether the launch arguments ask for the target viewfinder: `-NopeSimulatedViewfinder target`.
    static var showsTargetViewfinder: Bool {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: viewfinderArgument), index + 1 < arguments.count else { return false }
        return arguments[index + 1] == "target"
    }

    /// The target viewfinder: black, with a white square of a third of each side in the middle.
    /// A point a quarter of the way across is black, and white once the 3× focus magnifier
    /// enlarges the middle.
    ///
    /// - Parameter shown: Draws a color as the viewfinder shows it (as it is, or through Red
    ///   Viewfinder's table).
    /// - Returns: The target.
    static func targetViewfinder(shown: @escaping ((red: Double, green: Double, blue: Double)) -> Color) -> some View {
        GeometryReader { proxy in
            shown((0, 0, 0)).overlay {
                shown((1, 1, 1)).frame(width: proxy.size.width / 3, height: proxy.size.height / 3)
            }
        }
    }

    /// The simulated save pipeline for the scenario in the launch arguments, or `nil` without
    /// one. Nothing touches the Simulator's photo library.
    ///
    /// - Parameter appVersion: The app's version.
    static func saver(appVersion: String) -> PhotoSaver? {
        guard let scenario else { return nil }
        return PhotoSaver(
            developer: SimulatedDeveloper(),
            signer: SimulatedSigner(fails: scenario == .signingFails, breaksFiles: scenario == .signedFileRejected),
            reader: SimulatedReadBack(
                addsUnexpectedTag: scenario == .metadataRejected,
                fullTags: SimulatedFileTags.fromLaunchArguments(appVersion: appVersion)),
            library: SimulatedPhotoLibrary(
                allowsAdding: scenario != .photosDenied, addSeconds: [.slowSaving, .astro, .focusShort, .burst, .burstFailsLater].contains(scenario) ? 0.5 : 0,
                successfulAdds: [.firstSaveOnly, .manualFirstSaveOnly].contains(scenario) ? 1 : nil),
            appVersion: appVersion, softwareName: NopeBrand.app.softwareName, thumbnailer: SimulatedThumbnailer(),
            // The Lock Screen camera's pipeline makes no previews (`NopeCaptureExtension`), and
            // shares nothing (issue #132).
            previewer: isLockScreenCamera ? nil : SimulatedPreviewer(),
            shareStaging: isLockScreenCamera ? nil : ShareStaging(),
            copyImageDataCheck: SimulatedDeveloper.copyImageDataMatches, metadataPolicy: NopeConfiguration.app.metadataPolicy,
            metadataText: NopeConfiguration.app.metadataText, dngPreview: NopeConfiguration.app.dngPreview,
            viewer: NopeConfiguration.app.viewer,
            // The Lock Screen camera applies no style (plan decision PS22).
            pictureStyleOptions: isLockScreenCamera ? nil : PictureStylesConfig.rendering,
            dngLook: isLockScreenCamera ? nil : PictureStylesConfig.dngLook)
    }

    /// Whether this launch simulates the Lock Screen camera: `-NopeSimulatedLockScreenCamera`.
    private static var isLockScreenCamera: Bool {
        ProcessInfo.processInfo.arguments.contains("-NopeSimulatedLockScreenCamera")
    }
    /// Every manual control, as on a recent rear wide camera with iOS 27, including a focus and
    /// an exposure point (`isFocusPointOfInterestSupported`, `isExposurePointOfInterestSupported`),
    /// as the `aids` scenario's rear lenses have, so a tap or a press on the picture shows the
    /// focus square and Lock.
    static let fullManual = ManualCapabilities(
        supportsManualExposure: true, supportsShutterPriority: true, supportsISOPriority: true,
        supportsAperturePriority: true, exposureCompensationRange: -8...8, supportsExposureLock: true,
        supportsAutoFocus: true, supportsFocusLock: true, supportsManualFocus: true, supportsManualWhiteBalance: true,
        meteringModes: [.center, .spot, .wholeFrame], supportsFocusPoint: true, supportsExposurePoint: true)

    /// Manual exposure without priority modes, as before iOS 27, with a focus and an exposure
    /// point, as on a rear camera with autofocus.
    static let basicManual = ManualCapabilities(
        supportsManualExposure: true, supportsShutterPriority: false, supportsISOPriority: false,
        supportsAperturePriority: false, exposureCompensationRange: -8...8, supportsExposureLock: true,
        supportsAutoFocus: true, supportsFocusLock: true, supportsManualFocus: true, supportsManualWhiteBalance: true,
        meteringModes: [.center], supportsFocusPoint: true, supportsExposurePoint: true)

    /// The lenses of the `manual` scenario.
    static let manualLenses: [Lens] = [
        Lens(
            id: "simulated-ultra-wide", kind: .ultraWide, bayerRAWFormat: "rgg4", magnification: 0.5,
            isoRange: 15...3600, exposureDurationRange: 0.000_014...1, aperture: .fixed(2.2), maxBracketedPhotoCount: 3,
            manualControls: basicManual),
        Lens(
            id: "simulated-wide", kind: .wide, bayerRAWFormat: "bgg4", magnification: 1, isoRange: 54...12_096,
            exposureDurationRange: 0.000_014...1,
            aperture: ApertureRange(minimumFNumber: 1.48, maximumFNumber: 4, recommendedStops: [1.48, 1.8, 2.8, 4]),
            maxBracketedPhotoCount: 8, manualControls: fullManual),
        Lens(
            id: "simulated-front", kind: .front, bayerRAWFormat: "bgg4", isoRange: 20...1920,
            exposureDurationRange: 0.000_014...0.5, aperture: .fixed(1.9),
            manualControls: ManualCapabilities(
                supportsManualExposure: true, supportsShutterPriority: false, supportsISOPriority: false,
                supportsAperturePriority: false, exposureCompensationRange: -8...8, supportsExposureLock: true,
                supportsAutoFocus: false, supportsFocusLock: false, supportsManualFocus: false,
                supportsManualWhiteBalance: true, meteringModes: [.center])),
    ]

    /// The lens of the `flicker` scenario: the `manual` wide lens, and it reports flicker.
    static let flickerLenses: [Lens] = [
        Lens(
            id: "simulated-wide", kind: .wide, bayerRAWFormat: "bgg4", magnification: 1, isoRange: 54...12_096,
            exposureDurationRange: 0.000_014...1, aperture: .fixed(1.8), manualControls: fullManual, reportsFlicker: true)
    ]

    /// Flickering light at 1/250 s, which shows bands at 50 and at 60 Hz (`LightFlicker`).
    static let flickerReading = ExposureReading(
        iso: 400, exposureDuration: 1.0 / 250.0, exposureOffset: 0, lensPosition: 0.5, aperture: 1.8,
        whiteBalance: WhiteBalance(temperature: 4000), findsFlicker: true)

    /// The lens of the `tooBright` scenario: the `manual` wide lens.
    static let tooBrightLenses: [Lens] = [
        Lens(
            id: "simulated-wide", kind: .wide, bayerRAWFormat: "bgg4", magnification: 1, isoRange: 54...12_096,
            exposureDurationRange: 0.000_014...1, aperture: .fixed(1.8), manualControls: fullManual)
    ]

    /// A picture that is 1.5 EV over at the lens's lowest ISO (`CameraModel.showsTooBrightHint`).
    static let tooBrightReading = ExposureReading(
        iso: 54, exposureDuration: 1.0 / 60.0, exposureOffset: 1.5, lensPosition: 0.5, aperture: 1.8,
        whiteBalance: WhiteBalance(temperature: 5600))

    /// Every control and every full-auto aid, as on a recent rear camera.
    static let aidCapabilities = ManualCapabilities(
        supportsManualExposure: true, supportsShutterPriority: true, supportsISOPriority: true,
        supportsAperturePriority: false, exposureCompensationRange: -8...8, supportsExposureLock: true,
        supportsAutoFocus: true, supportsFocusLock: true, supportsManualFocus: true, supportsManualWhiteBalance: true,
        meteringModes: [.center], supportsFocusPoint: true, supportsExposurePoint: true, supportsNearFocusLimit: true,
        supportsSmoothFocus: true)

    /// The lenses of the aid scenarios: ultra wide and wide with every aid, and a fixed-focus
    /// front camera that can only meter a tapped point. The wide lens reports stabilization and
    /// the ultra wide doesn't, so the steady hint's two limits are both used
    /// (docs/design/device-feedback-1.0.md, section 4).
    static let aidLenses: [Lens] = [
        Lens(
            id: "simulated-ultra-wide", kind: .ultraWide, bayerRAWFormat: "rgg4", magnification: 0.5,
            isoRange: 32...3200, exposureDurationRange: 0.000_014...1, aperture: .fixed(2.2),
            manualControls: aidCapabilities, equivalentFocalLength: 13),
        Lens(
            id: "simulated-wide", kind: .wide, bayerRAWFormat: "bgg4", magnification: 1, isoRange: 50...6400,
            exposureDurationRange: 0.000_014...1, aperture: .fixed(1.8), manualControls: aidCapabilities,
            equivalentFocalLength: 24, reportsStabilization: true),
        Lens(
            id: "simulated-front", kind: .front, bayerRAWFormat: "bgg4", isoRange: 20...2000,
            exposureDurationRange: 0.000_014...0.5, aperture: .fixed(1.9),
            manualControls: ManualCapabilities(
                supportsManualExposure: false, supportsShutterPriority: false, supportsISOPriority: false,
                supportsAperturePriority: false, exposureCompensationRange: -8...8, supportsExposureLock: true,
                supportsAutoFocus: false, supportsFocusLock: false, supportsManualFocus: false,
                supportsManualWhiteBalance: false, meteringModes: [.center], supportsExposurePoint: true),
            equivalentFocalLength: 23),
    ]

    /// A scene too dark for a handheld shutter on the wide lens: ISO 6400 at 1/48 s, 2 EV under.
    static let dimReading = ExposureReading(
        iso: 6400, exposureDuration: 1.0 / 48.0, exposureOffset: -2, lensPosition: 0.5, aperture: 1.8,
        whiteBalance: WhiteBalance(temperature: 3200))

    /// The same scene once the limit is lifted: auto exposure slows to 1/8 s, slower than the
    /// wide lens's steady limit with Optical Stabilization off or on.
    static let dimSlowReading = ExposureReading(
        iso: 6400, exposureDuration: 1.0 / 8.0, exposureOffset: 0, lensPosition: 0.5, aperture: 1.8,
        whiteBalance: WhiteBalance(temperature: 3200))

    /// A dim scene for the manual lenses: ISO 3200 at 1/4 s.
    static let dimManualReading = ExposureReading(
        iso: 3200, exposureDuration: 0.25, exposureOffset: 0, lensPosition: 0.5, aperture: 1.48,
        whiteBalance: WhiteBalance(temperature: 3200))

    /// Autofocus searching at the lens's nearest position.
    static let tooCloseReading = ExposureReading(
        iso: 100, exposureDuration: 1.0 / 120.0, exposureOffset: 0, lensPosition: 0, aperture: 1.8,
        whiteBalance: WhiteBalance(temperature: 5200), isAdjustingFocus: true)

    /// The close-up sweep: searching from the middle of the range in to its nearest position in
    /// five readings, then resting there, not searching, for thirty seconds (120 readings). The
    /// detector needs two seconds of the rest within four seconds of the last search; the long
    /// rest keeps enough of it when the model drops readings on a slow start. If the start
    /// drops all five searching readings, the hint still doesn't come.
    static let closeUpSweepReadings: [ExposureReading] =
        [0.6, 0.45, 0.3, 0.15, 0.08].map { position in
            ExposureReading(
                iso: 100, exposureDuration: 1.0 / 120.0, exposureOffset: 0, lensPosition: position, aperture: 1.8,
                whiteBalance: WhiteBalance(temperature: 5200), isAdjustingFocus: true)
        }
        + Array(
            repeating: ExposureReading(
                iso: 100, exposureDuration: 1.0 / 120.0, exposureOffset: 0, lensPosition: 0, aperture: 1.8,
                whiteBalance: WhiteBalance(temperature: 5200), isAdjustingFocus: false),
            count: 120)

    /// The time between two simulated readings: a quarter second, the most a device sends.
    static let readingInterval = 0.25

    /// The launch argument that makes the simulated camera's light change:
    /// `-NopeSimulatedLightSteps`. With the `manual`, `astro` and `manualFirstSaveOnly`
    /// scenarios, the camera's automatic ISO, shutter speed, white balance and focus step through
    /// short and long values (``lightStepReadings``), so the UI tests can check that the readout
    /// row holds still while the values change (docs/design/release-1.1-final.md, section 2A). It
    /// simulates a condition, changing light; it is not a feature switch.
    static let lightStepsArgument = "-NopeSimulatedLightSteps"

    /// Whether the launch arguments ask for changing light (``lightStepsArgument``).
    static var stepsLight: Bool {
        ProcessInfo.processInfo.arguments.contains(lightStepsArgument)
    }

    /// The readings of changing light on the `manual` lenses: from the shortest values the wide
    /// lens reports (ISO 54, 1/16000 s from its 0.000 014-second limit, 2,500 K, Near 10) to the
    /// longest (ISO 12,096, 1 s, 10,000 K, Middle 50) and a middle step, repeated for a minute at
    /// ``lightStepInterval``.
    static let lightStepReadings: [ExposureReading] = {
        let short = ExposureReading(
            iso: 54, exposureDuration: 0.000_014, exposureOffset: 0, lensPosition: 0.1, aperture: 1.48,
            whiteBalance: WhiteBalance(temperature: 2500))
        let middle = ExposureReading(
            iso: 400, exposureDuration: 1.0 / 125.0, exposureOffset: 0, lensPosition: 0.9, aperture: 2.8,
            whiteBalance: WhiteBalance(temperature: 5200))
        let long = ExposureReading(
            iso: 12_096, exposureDuration: 1, exposureOffset: 0, lensPosition: 0.5, aperture: 4,
            whiteBalance: WhiteBalance(temperature: 10_000))
        return Array(repeating: [short, middle, long, middle], count: 30).flatMap { $0 }
    }()

    /// How many starts of the `keepsStopping` scenario end with a runtime error: 4, the first start
    /// and the 3 restarts the app makes by itself (`CameraModel.errorRestartLimit`).
    static let startsBeforeItRuns = 4

    /// How many photos the `burstFailsLater` scenario takes before one fails: 3, so the burst runs
    /// for a moment before it ends by itself.
    static let burstFramesBeforeFailure = 3

    /// The time between two light steps: half a second, so a UI test sees each step.
    static let lightStepInterval = 0.5

    /// The simulated backend for the scenario in the launch arguments, or `nil` without one.
    static func backend() -> (any CaptureBackend)? {
        guard let scenario else { return nil }
        let capabilities = DeviceCapabilities(lenses: lenses, allowsSilentCapture: !SimulatedShutterSound.isRequired)
        switch scenario {
        case .allow:
            return SimulatedCaptureBackend(
                permission: .notDetermined, permissionAfterRequest: .authorized, capabilities: capabilities,
                requestLog: SimulatedShutterSound.requestLog, capturePreference: NopeConfiguration.app.capture.preference)
        case .interrupted:
            return SimulatedCaptureBackend(
                permission: .authorized, capabilities: capabilities, eventsAfterStart: [.interrupted(.inUseElsewhere)], capturePreference: NopeConfiguration.app.capture.preference)
        case .hot:
            return SimulatedCaptureBackend(
                permission: .authorized, capabilities: capabilities, eventsAfterStart: [.heat(.critical)], capturePreference: NopeConfiguration.app.capture.preference)
        case .captureFails:
            return SimulatedCaptureBackend(permission: .authorized, capabilities: capabilities, captureError: .captureFailed, capturePreference: NopeConfiguration.app.capture.preference)
        case .blankPicture:
            return SimulatedCaptureBackend(permission: .authorized, capabilities: capabilities, captureError: .blankPicture, capturePreference: NopeConfiguration.app.capture.preference)
        case .multitasking:
            return SimulatedCaptureBackend(
                permission: .authorized, capabilities: capabilities, eventsAfterStart: [.interrupted(.multitasking)], capturePreference: NopeConfiguration.app.capture.preference)
        case .noRAW:
            return SimulatedCaptureBackend(
                permission: .authorized, capabilities: DeviceCapabilities(lenses: lensesWithoutRAW), capturePreference: NopeConfiguration.app.capture.preference)
        case .twoFront:
            // The front lenses the app offers, as `LensCatalog` filters them for the real
            // backend (issue #297): only the uncropped one.
            let offered = Lens.offered(twoFrontLenses, front: NopeConfiguration.app.capture.frontLenses)
            return SimulatedCaptureBackend(
                permission: .authorized, capabilities: DeviceCapabilities(lenses: offered), capturePreference: NopeConfiguration.app.capture.preference)
        case .duo:
            return SimulatedCaptureBackend(permission: .authorized, capabilities: DeviceCapabilities(lenses: duoLenses), capturePreference: NopeConfiguration.app.capture.preference)
        case .lightUnavailable:
            return SimulatedCaptureBackend(permission: .authorized, capabilities: capabilities, torchAvailable: false, capturePreference: NopeConfiguration.app.capture.preference)
        case .comparisonFails:
            return SimulatedCaptureBackend(permission: .authorized, capabilities: capabilities, comparisonError: .captureFailed, capturePreference: NopeConfiguration.app.capture.preference)
        case .metadataRejected, .photosDenied, .firstSaveOnly, .signingFails, .signedFileRejected, .slowSaving:
            return SimulatedCaptureBackend(
                permission: .authorized, capabilities: capabilities, deliversPreview: SimulatedCameraPreview.isDelivered, capturePreference: NopeConfiguration.app.capture.preference)
        case .burst:
            return SimulatedCaptureBackend(permission: .authorized, capabilities: capabilities, captureSeconds: 0.4, capturePreference: NopeConfiguration.app.capture.preference)
        case .burstFailsLater:
            return SimulatedCaptureBackend(
                permission: .authorized, capabilities: capabilities, captureSeconds: 0.4,
                failingCapture: burstFramesBeforeFailure + 1, capturePreference: NopeConfiguration.app.capture.preference)
        case .slowCapture:
            return SimulatedCaptureBackend(permission: .authorized, capabilities: capabilities, captureSeconds: 25, capturePreference: NopeConfiguration.app.capture.preference)
        case .manual, .astro, .manualFirstSaveOnly:
            guard stepsLight else {
                return SimulatedCaptureBackend(
                    permission: .authorized, capabilities: DeviceCapabilities(lenses: manualLenses),
                    recordable: SimulatedVideo.recordable(manualLenses),
                    reservedStorage: SimulatedVideo.reservedStorage, capturePreference: NopeConfiguration.app.capture.preference)
            }
            return SimulatedCaptureBackend(
                permission: .authorized, capabilities: DeviceCapabilities(lenses: manualLenses),
                readingSequence: lightStepReadings, readingInterval: lightStepInterval, capturePreference: NopeConfiguration.app.capture.preference)
        case .focusShort:
            return SimulatedCaptureBackend(
                permission: .authorized, capabilities: DeviceCapabilities(lenses: manualLenses), focusShortfall: 0.05, capturePreference: NopeConfiguration.app.capture.preference)
        case .dimManual:
            return SimulatedCaptureBackend(
                permission: .authorized, capabilities: DeviceCapabilities(lenses: manualLenses), reading: dimManualReading, capturePreference: NopeConfiguration.app.capture.preference)
        case .aids:
            return SimulatedCaptureBackend(permission: .authorized, capabilities: DeviceCapabilities(lenses: aidLenses), capturePreference: NopeConfiguration.app.capture.preference)
        case .dimLight:
            return SimulatedCaptureBackend(
                permission: .authorized, capabilities: DeviceCapabilities(lenses: aidLenses),
                readingSequence: [dimReading, dimSlowReading], capturePreference: NopeConfiguration.app.capture.preference)
        case .tooClose:
            return SimulatedCaptureBackend(
                permission: .authorized, capabilities: DeviceCapabilities(lenses: aidLenses), reading: tooCloseReading,
                // Thirty seconds of readings, longer than the UI tests wait for the hint, though
                // the close-up detector needs only two. The model drops the readings that arrive
                // before the lens is known and those taken before full auto's shutter limit
                // applies, so on a slow start the earlier 12 readings left less than two seconds
                // counted and the hint never came (CI on pull request #89). Once shown, the hint
                // stays while these readings go on; Dismiss keeps it hidden until the lens changes.
                readingCount: 120, readingInterval: readingInterval, capturePreference: NopeConfiguration.app.capture.preference)
        case .closeUpSweep:
            return SimulatedCaptureBackend(
                permission: .authorized, capabilities: DeviceCapabilities(lenses: aidLenses),
                readingSequence: closeUpSweepReadings, readingInterval: readingInterval, capturePreference: NopeConfiguration.app.capture.preference)
        case .flicker:
            return SimulatedCaptureBackend(
                permission: .authorized, capabilities: DeviceCapabilities(lenses: flickerLenses), reading: flickerReading,
                readingCount: 480, readingInterval: readingInterval, recordable: SimulatedVideo.recordable(flickerLenses),
                capturePreference: NopeConfiguration.app.capture.preference)
        case .tooBright:
            return SimulatedCaptureBackend(
                permission: .authorized, capabilities: DeviceCapabilities(lenses: tooBrightLenses), reading: tooBrightReading,
                readingCount: 480, readingInterval: readingInterval, recordable: SimulatedVideo.recordable(tooBrightLenses),
                capturePreference: NopeConfiguration.app.capture.preference)
        case .lightMeter, .lightMeterDark, .lightMeterInterrupted, .lightMeterEveryFrame:
            return SimulatedMeterReading.backend(for: scenario, lenses: manualLenses)
        case .slowStart:
            return HeldStartBackend(simulated: SimulatedCaptureBackend(permission: .authorized, capabilities: capabilities, capturePreference: NopeConfiguration.app.capture.preference))
        case .keepsStopping:
            return HeldStartBackend(
                simulated: SimulatedCaptureBackend(permission: .authorized, capabilities: capabilities, capturePreference: NopeConfiguration.app.capture.preference),
                isReleased: true, failingStarts: startsBeforeItRuns)
        case .denied:
            return SimulatedCaptureBackend(permission: .denied, capturePreference: NopeConfiguration.app.capture.preference)
        case .noCamera:
            return SimulatedCaptureBackend(permission: .authorized, capturePreference: NopeConfiguration.app.capture.preference)
        }
    }
}

/// The `slowStart` scenario's backend: a ``SimulatedCaptureBackend`` whose camera stays starting
/// until ``release()``, as a slow camera would, for the UI tests of the first start's indicator.
/// It has no preview, so the picture stays black, as a camera's preview is before its first
/// frame, and no manual controls, light or live aids.
///
/// The `keepsStopping` scenario uses it too, released from the start: its first starts work and
/// then stop with a runtime error.
actor HeldStartBackend: CaptureBackend {
    /// The simulated backend's capture preference.
    nonisolated var capturePreference: CapturePreference { simulated.capturePreference }

    /// The simulated backend that answers everything else.
    nonisolated let simulated: SimulatedCaptureBackend

    /// Whether ``release()`` has been called.
    private var isReleased: Bool

    /// How many of the next starts are followed by a runtime error.
    private var failingStarts: Int

    /// The starts waiting for ``release()``.
    private var waiting: [CheckedContinuation<Void, Never>] = []

    /// Creates the backend.
    ///
    /// - Parameters:
    ///   - simulated: The simulated backend that answers everything else.
    ///   - isReleased: Whether starts go on without waiting for ``release()``.
    ///   - failingStarts: How many starts are followed by a runtime error, from the first.
    init(simulated: SimulatedCaptureBackend, isReleased: Bool = false, failingStarts: Int = 0) {
        self.simulated = simulated
        self.isReleased = isReleased
        self.failingStarts = failingStarts
    }

    /// The simulated backend's events.
    nonisolated var events: AsyncStream<CaptureEvent> { simulated.events }

    /// No preview: the picture stays black.
    nonisolated var previewSource: (any CameraPreviewSource)? { nil }

    /// Lets every start waiting, and every later one, go on.
    func release() {
        isReleased = true
        for start in waiting { start.resume() }
        waiting = []
    }

    /// The simulated backend's permission.
    func currentPermission() async -> CameraPermission { await simulated.currentPermission() }

    /// The simulated backend's answer, without a prompt.
    func requestPermission() async -> CameraPermission { await simulated.requestPermission() }

    /// The simulated backend's capabilities.
    func deviceCapabilities() async -> DeviceCapabilities { await simulated.deviceCapabilities() }

    /// Waits for ``release()``, then starts the simulated camera, and reports a runtime error
    /// after each of the failing starts.
    ///
    /// - Parameter request: The lens and format.
    /// - Throws: What the simulated backend throws.
    func startSession(_ request: CaptureRequest) async throws(CaptureError) {
        if !isReleased {
            await withCheckedContinuation { waiting.append($0) }
        }
        try await simulated.startSession(request)
        guard failingStarts > 0 else { return }
        failingStarts -= 1
        simulated.emit(.failed)
    }

    /// Stops the simulated camera.
    func stopSession() async { await simulated.stopSession() }

    /// Takes a simulated photo.
    ///
    /// - Parameter request: The lens and format.
    /// - Returns: The simulated photo.
    /// - Throws: What the simulated backend throws.
    func capturePhoto(_ request: CaptureRequest) async throws(CaptureError) -> CapturedPhoto {
        try await simulated.capturePhoto(request)
    }
}
#endif
