import NopeCore
import SwiftUI

/// The camera screen: renders a `CameraModel` and sends it intents.
///
/// The screen holds no rules: it shows the model's state and sends `CameraIntent` values
/// (AGENTS.md, "One direction of flow"). Every screen uses the dark appearance, whatever the
/// device's light or dark setting (`ScreenAppearance`): a camera is used in every light, and a dark
/// frame doesn't change how a scene looks. Night mode is red on black on every screen.
///
/// The live viewfinder comes from the app target: `NopeUI` can't show camera video, so the app
/// passes a closure that turns the model's `CameraPreviewSource` into a view (for example one
/// backed by `AVCaptureVideoPreviewLayer`). The screen sets
/// ``SwiftUICore/EnvironmentValues/drawsViewfinderInRed`` on that view while Night Mode and Red
/// Viewfinder are on; the app's viewfinder then draws its picture in red.
///
/// Settings (``SettingsScreen``, a popover in a regular-width window, a sheet otherwise) is
/// reachable in every state, so settings and the Honesty screen are reachable before the camera
/// is allowed: from a Settings button above the screens shown before the camera is ready, from
/// the column layout's Settings button, and from Q in the stacked and scrolling layouts. Before
/// camera access is asked, ``FirstRunView`` says what the app does, then asks.
///
/// The app target can set ``SwiftUICore/EnvironmentValues/openAppSettings`` (Open Settings buttons),
/// ``SwiftUICore/EnvironmentValues/cameraUprightRotation`` (upright icons on a turned iPhone),
/// ``SwiftUICore/EnvironmentValues/cameraPresentsSheet`` (rotation while a sheet is open) and
/// ``SwiftUICore/EnvironmentValues/windowAppearance`` (the window's appearance).
///
/// ```swift
/// CameraScreen(model: model, settings: settings) { source in
///     MyPreviewView(source: source)
/// }
/// ```
public struct CameraScreen<Viewfinder: View>: View {
    /// The model the screen renders.
    private let model: CameraModel

    /// The person's settings, shown and changed in the settings sheet.
    private let settings: NopeSettings

    /// The saved settings presets (issue #72), or `nil` to offer none.
    private let presets: SettingsPresets?

    /// Whether the settings sheet is open.
    @State private var showsSettings = false

    /// Where Settings is, kept outside its presentation so it stays on its page when the
    /// presentation changes (night mode on iPad, a fold on the iPhone Duo).
    @State private var settingsNavigation = SettingsNavigation()

    /// Whether Q's list is open in the scrolling layout, where it takes the place of the
    /// scrolling content under the first start's indicator (``QuickMenuListIsOpen``).
    @State private var quickMenuListIsOpen = false

    /// The text size the camera keeps while Settings is open, or `nil` while it is closed (issue
    /// #177).
    @State private var heldTextSize: DynamicTypeSize?

    /// Whether Increase Contrast is on, which draws the flat screen whatever the skin.
    @Environment(\.colorSchemeContrast) private var contrast

    /// The window's text size.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// The camera screen's size, or zero until it is measured: the iPad Settings panel's size is
    /// worked out from it (``SettingsScreen/panelSize(in:textSize:)``).
    @State private var windowSize: CGSize = .zero

    /// Whether the camera has been starting for long enough to say so (``SlowStart``).
    @State private var slowStart = SlowStart()

    /// Makes the live viewfinder for the model's preview source.
    private let viewfinder: (any CameraPreviewSource) -> Viewfinder

    /// Creates the camera screen.
    ///
    /// - Parameters:
    ///   - model: The model to render. The screen sends `CameraIntent.start` when it appears
    ///     and runs `CameraModel.observeEvents()` while it is visible.
    ///   - settings: The person's settings, opened from the Settings button.
    ///   - presets: The saved settings presets, shown in Settings and the quick menu, or
    ///     `nil` to offer none (the Lock Screen camera, which can't read them).
    ///   - viewfinder: Makes the live viewfinder from the model's preview source.
    public init(
        model: CameraModel, settings: NopeSettings, presets: SettingsPresets? = nil,
        @ViewBuilder viewfinder: @escaping (any CameraPreviewSource) -> Viewfinder
    ) {
        self.model = model
        self.settings = settings
        self.presets = presets
        self.viewfinder = viewfinder
    }

    /// Opens the app's page in the Settings app, or `nil` when the app can't.
    @Environment(\.openAppSettings) private var openAppSettings

    /// Tells the app that a sheet opened or closed, so it can rotate.
    @Environment(\.cameraPresentsSheet) private var presentsSheet

    /// Whether the app is in the foreground, to turn the light off when it leaves
    /// (``SwiftUICore/EnvironmentValues/sceneActivity``).
    @Environment(\.sceneActivity) private var sceneActivity

    /// What assistants did since the app opened; its Open Assistant Access request opens
    /// Settings at that page (issue #82).
    @Environment(\.assistantSession) private var assistantSession

    /// Whether Live Activities are offered, for Help's availability.
    @Environment(\.offersLiveActivity) private var offersLiveActivity

    /// Plays haptics on the Apple Watch, or `nil` where none can be paired, for Help's availability.
    @Environment(\.watchHapticTrial) private var watchHapticTrial

    /// Whether Keep Screen On is offered, for Help's availability.
    @Environment(\.offersKeepScreenOn) private var offersKeepScreenOn

    /// Whether Help is offered: not in the Lock Screen camera (``SwiftUICore/EnvironmentValues/offersHelp``).
    @Environment(\.offersHelp) private var offersHelp

    /// The screen's content for the current state.
    public var body: some View {
        // Outside the ready camera, the Settings button sits above the content, not over it, so
        // scrolling content at large text sizes never passes under it. The ready camera opens
        // Settings from Q, or from its control column.
        //
        // The keyboard never moves the camera: the camera has no text field, and a keyboard
        // raised in a sheet over it (for a preset's name, for example) left the camera behind
        // the sheet only the height above the keyboard. Taller than that, the camera was centered
        // in it, 144 points higher on a 402 × 874 point iPhone, so its picture showed above the
        // sheet in place of the black band, and moved back when the keyboard closed. The
        // geometry reader takes the space it is offered, and ignoring the keyboard keeps the
        // camera's own size, so nothing behind the sheet is laid out again.
        // `ignoresSafeArea(.keyboard)` on the stack alone didn't stop the move. The stack is
        // framed to the reader's size, so content larger than a small window (Split View, Stage
        // Manager) stays centered, as it was before the reader.
        GeometryReader { proxy in
            VStack(spacing: 0) {
                if showsSettingsButton {
                    HStack {
                        Spacer()
                        SettingsButton { showsSettings = true }
                    }
                    .padding(.horizontal, NopeSpace.m)
                    .padding(.top, Self.settingsButtonTopRoom(topInset: proxy.safeAreaInsets.top))
                }
                content
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .ignoresSafeArea(.keyboard)
        // Clean view and Night Mode hide the status bar and ask the Home indicator to hide, the
        // picture keeps its place, and Night Mode draws its own time and battery in the band the
        // bar leaves (issues #175, #176; ``SystemBarsModifier``). Inside night mode's style
        // below, so the indicator is the night red and nothing else.
        .systemBars(bars, battery: model.deviceStatus.battery)
        // The camera's first start: the launch screen's mark at the same point until the picture
        // arrives, then a fade (docs/design/LAUNCH-SCREEN.md, 6.3). Inside night mode's style, so
        // it is red from the first frame. In the scrolling layout it is told where the pinned row
        // starts, so its words never come near the shutter (13.2).
        // While Q's list is open there, the mark is shown alone (13.2, part 3).
        .onPreferenceChange(QuickMenuListIsOpen.self) { quickMenuListIsOpen = $0 }
        .overlayPreferenceValue(PinnedRowTop.self) { pinnedRowTop in
            if model.isFirstStart {
                StartIndicator(showsWords: isReady && !quickMenuListIsOpen, pinnedRowTop: pinnedRowTop)
                    .transition(.opacity)
            }
        }
        .animation(NopeMotion.fade, value: model.isFirstStart)
        .environment(\.showsStartIndicator, model.isFirstStart)
        // A later start says "Starting the camera…" only once it has lasted a moment.
        .onChange(of: model.sessionStatus == .starting, initial: true) { _, isStarting in
            slowStart.follow(isStarting: isStarting)
        }
        .environment(\.isCameraStartSlow, slowStart.isSlow)
        .nightModeStyle(settings.isNightModeOn)
        // Nothing turns upright in a window that rotates with the device (iPad, or the inner
        // display of a foldable iPhone).
        .modifier(WindowUprightRotation())
        // The Light Meter page shows the same live picture (issue #184); the app's viewfinder
        // shares its one preview layer, so the page adds nothing to the capture session.
        .environment(\.livePicture, LivePicture { AnyView(viewfinder($0)) })
        // Calibration (issue #391), which the Light Meter page adds to its reading.
        .environment(\.meterMatch, settings.meterMatch)
        // The live viewfinder is always drawn here, behind the interface, in the frame the ready
        // camera reserves for it (``ViewfinderFrame``), so night mode's red multiply reaches only
        // nope.'s own interface. It is the same view in every mode: on a device a new viewfinder
        // is a new preview layer, which attaches to the running capture session on the main
        // thread and made switching night mode freeze the camera. Red Viewfinder is set here: the
        // app's viewfinder draws its picture through the brightness-to-red table while
        // ``SwiftUICore/EnvironmentValues/drawsViewfinderInRed`` is on (decision 204 (a)), so a
        // green or blue light stays visible, where 1.1.0's red multiply showed it black.
        // The focus magnifier enlarges it here, as it enlarges the picture and focus peaking there.
        // In the scrolling layout it is clipped to the scroll view, so it never runs into the
        // pinned shutter row or past the top of the screen.
        .backgroundPreferenceValue(ViewfinderFrame.self) { anchors in
            if let anchor = anchors.frame, let source = model.previewSource {
                GeometryReader { proxy in
                    let frame = proxy[anchor]
                    let visible = ViewfinderAnchors.visibleFrame(of: frame, in: anchors.clip.map { proxy[$0] })
                    viewfinder(source)
                        .environment(\.drawsViewfinderInRed, tintsViewfinder)
                        .frame(width: frame.width, height: frame.height)
                        .focusMagnified(model)
                        .clipped()
                        .offset(x: frame.minX, y: frame.minY)
                        .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
                        .mask(alignment: .topLeading) {
                            Rectangle()
                                .frame(width: visible.width, height: visible.height)
                                .offset(x: visible.minX, y: visible.minY)
                        }
                }
                // Left to right in every language, placement included: the picture is laid out
                // left to right (CameraReadyView), and its frame is read here from the left
                // edge. With only the viewfinder left to right, a right-to-left layout offset it
                // from the right edge instead, so beside a control column (iPad, wide windows)
                // it was drawn a column's width from the picture's frame, under the column.
                .environment(\.layoutDirection, .leftToRight)
                .accessibilityIgnoresInvertColors()
                .accessibilityHidden(true)
            }
        }
        // The camera's body, where a skin is chosen (issue #449): behind the picture and the controls.
        .backgroundPreferenceValue(ViewfinderFrame.self) { picture in
            if let skin { SkinBody(palette: skin, picture: picture) }
        }
        .environment(\.cameraSkin, skin)
        .environment(\.showsSkinMark, settings.value(of: .showsSkinMark))
        // Before the background, which stays while the window lies on its side for a sheet.
        .modifier(HidesCameraInSidewaysWindow())
        // Black in every state, without waiting for the window's dark style, so the first frame
        // is the launch screen's black with the device's light setting too
        // (docs/design/LAUNCH-SCREEN.md, 6.1); in another theme, the theme's background.
        .background(NopeColor.cameraBackground)
        .onGeometryChange(for: CGSize.self) { $0.size } action: { windowSize = $0 }
        // A popover on iPad (a sheet in night mode, see AdaptivePresentation); a sheet on iPhone.
        // Night mode turned on in the popover moves Settings to the sheet at once, on the same page.
        .adaptivePresentation(isPresented: $showsSettings, prefersSheet: settings.isNightModeOn, switchesToSheet: true) {
            SettingsScreen(
                settings: settings, deviceSupportsBayerRAW: model.capabilities?.supportsBayerRAW ?? true,
                deviceHasFrontCamera: model.capabilities?.hasFrontCamera ?? true, location: model.location,
                lenses: model.capabilities?.lenses ?? [], presets: presets, camera: model, navigation: settingsNavigation)
                .nightSheetStyle(settings.isNightModeOn)
                .screenAppearance(isNightMode: settings.isNightModeOn)
                // 480 × 720, or at the accessibility text sizes the window less 64 points on
                // each side (issue #220, finding 3.7).
                .frame(
                    idealWidth: SettingsScreen.panelSize(in: windowSize, textSize: dynamicTypeSize).width,
                    idealHeight: SettingsScreen.panelSize(in: windowSize, textSize: dynamicTypeSize).height)
                // Opaque: a translucent popover lets the camera through and fails the contrast
                // audit. The iPad popover stays glass whatever its presentation background, so
                // the system's grouped background also sits under the content itself, and in
                // the dark appearance its rows are drawn opaque (`NightModeRowBackground`): the
                // rows then stand on the grounds the disabled row names are worked out on
                // (`NopeThemePalette.systemRowDisabledLabel(isDark:increaseContrast:)`, issue #142).
                .environment(\.drawsOpaqueSystemRows, true)
                .background(NopeColor.systemGroupedPage, ignoresSafeAreaEdges: .all)
                .presentationBackground(NopeColor.pageStyle)
        }
        .onChange(of: showsSettings) { _, isPresenting in
            presentsSheet(isPresenting)
            heldTextSize = isPresenting ? dynamicTypeSize : nil
            // Settings opens at its list again next time.
            if !isPresenting { settingsNavigation.reset() }
        }
        // The Help topics the camera's sheets open ("?" and Learn More) are drawn with this
        // device's capabilities, as Settings computes them: the default availability offers no
        // Astro, so Astro's own topic said the device lacked it. Settings sets its own below.
        .environment(
            \.manualAvailability,
            SettingsSearch.Availability.device(
                model, presets: presets, offersLiveActivity: offersLiveActivity,
                offersKeepScreenOn: offersKeepScreenOn, offersAssistantAccessPage: assistantSession != nil,
                canPairAppleWatch: watchHapticTrial != nil))
        // Opens Settings at a page or row (the Photo Format sheet's All Photo Settings and Look).
        .environment(
            \.openSettingsAt,
            OpenSettingsAction { id in
                settingsNavigation.open(id)
                showsSettings = true
            })
        // The Help menu's command (``CameraCommands``) and Open Help from Siri and Shortcuts
        // (issue #195): open Settings at Help's home page, where Help is offered (not in the
        // Lock Screen camera). Also at first appearance, for a request that opened the app.
        .onChange(of: ScreenRequest.shared.helpCount, initial: true) {
            guard ScreenRequest.shared.helpCount > 0, offersHelp, ManualLibrary.bundled != nil else { return }
            settingsNavigation.open(.help)
            showsSettings = true
        }
        // Open Quick Start from Siri and Shortcuts (issue #195): Settings at More, with the guide
        // open over it, as its Quick Start row opens it. The actions run in the app only. Also
        // at first appearance, for a request that opened the app.
        .onChange(of: ScreenRequest.shared.quickStartCount, initial: true) {
            guard ScreenRequest.shared.quickStartCount > 0 else { return }
            settingsNavigation.openQuickStart()
            showsSettings = true
        }
        // .cube files another app opened in this one (issue #362): Settings opens at LUTs,
        // which imports them. Also at first appearance, for files that opened the app;
        // only while files wait, so the page opens once for them.
        .onChange(of: ScreenRequest.shared.pictureStylesCount, initial: true) {
            guard !ScreenRequest.shared.pictureStyleFiles.isEmpty else { return }
            settingsNavigation.open(.pictureStyles)
            showsSettings = true
        }
        #if DEBUG
        .modifier(AnswersLookSpeedTaps { if $0 == .closeSettings { showsSettings = false } })
        #endif
        .modifier(OpensSettingsAtLaunch(navigation: settingsNavigation, isShown: $showsSettings))  // UI tests: `-NopeSimulatedSettingsPage` (issue #157)
        // Open Assistant Access, from Shortcuts or the off answer, opens Settings at the page.
        .onChange(of: assistantSession?.opensSettingsPage, initial: true) { _, opens in
            guard opens == true, let assistantSession else { return }
            assistantSession.settingsPageOpened()
            settingsNavigation.open(.assistantAccess)
            showsSettings = true
        }
        // The light turns off when nope. leaves the foreground (AGENTS.md, "Battery"). The model
        // hears of leaving and coming back: the self-timer is cancelled, and astro frames pause
        // and continue (issue #64).
        .onChange(of: sceneActivity) { _, phase in
            // A shutter held down as the app stops being active (Control Center, a call, the
            // background) may never report coming up, so its burst ends here (issue #101).
            if phase != .active { model.cancelShutterHolds() }
            // Applied in order: a quick return can't be overtaken by the older change (S4).
            Task { await model.sceneDidChange(isInBackground: phase == .background) }
        }
        // Dark in every state, or the theme's appearance.
        .windowAppearance(isNightMode: settings.isNightModeOn)
        // The theme every screen draws (issue #138): the chosen one, or Standard in night mode.
        // The Lock Screen camera shows this screen, so its settings copy's theme applies there.
        .onChange(of: NopeTheme.resolved(chosen: settings.theme, isNightMode: settings.isNightModeOn), initial: true) {
            NopeThemeState.draw(settings.theme, isNightMode: settings.isNightModeOn)
        }
        // After a relaunch during Astro, night mode stays as it was and becomes the person's
        // (owner decision, 2026-11-18). The app does that at its own launch
        // (`CameraModel.forgetNightModeFromAstroAtLaunch`), not this screen, which the Lock Screen
        // camera shows too and which must leave the app's record alone (issue #108).
        .task { await model.send(.start) }
        .task { await model.observeEvents() }
        .task { await model.observeSound() }
        .task { await model.observeDrives() }
        .task { await model.manual.observeReadings() }
        .task { await model.live.observeAnalyses() }
        .task { await model.live.observeStats() }
        // An interval series runs only while the camera screen is shown (AGENTS.md, "Battery").
        .onDisappear { Task { await model.send(.manual(.stopInterval)) } }
        // The screen stays awake and dimmed during a series and for Keep Screen On; a countdown
        // or burst stops here.
        .seriesScreen(model, settings: settings, showsSettings: showsSettings)
        // After 3 minutes unused, the camera pauses to save battery; a touch resumes it (#179).
        .cameraIdlePause(model)
        // Privacy: while the scene isn't active, the app switcher's snapshot shows the cover, not
        // the picture, the Last Photo spot or anything over them (issue #136). Last, so it is
        // above everything the camera draws, the series screen's dimming included; the camera
        // behind Settings and the camera's other sheets is covered here too. The Lock Screen
        // camera shows this screen but is never covered: it counts as active while it runs
        // (`SceneActivitySource.shownWhileRunning`). Only in the camera's own states
        // (starting and ready): first run, camera access declined and no camera show no photo
        // and are not covered.
        .privacyCover(PrivacyCoverRule.screen(for: model.state), isNightMode: settings.isNightModeOn)
    }

    /// What the screen does with the status bar and the Home indicator (``SystemBarsRule``).
    private var bars: SystemBarsRule.Bars {
        SystemBarsRule.bars(
            on: SystemBarsRule.screen(for: model.state), isCleanView: model.isCleanView, isNightMode: settings.isNightModeOn)
    }

    /// The skin the screen is drawn with in the theme drawn now, or `nil` while it is flat.
    private var skin: NopeSkinPalette? {
        NopeSkinState.palette(
            of: settings.value(of: .skin), theme: NopeTheme.resolved(chosen: settings.theme, isNightMode: settings.isNightModeOn),
            isNightMode: settings.isNightModeOn, increaseContrast: contrast == .increased)
    }

    /// Whether the viewfinder is drawn in night mode's red, through the app's red table: night mode
    /// with Red Viewfinder on.
    private var tintsViewfinder: Bool {
        settings.isNightModeOn && settings.tintsViewfinderInNightMode
    }

    /// Whether the camera is ready, so Settings opens from the camera layout.
    private var isReady: Bool {
        if case .ready = model.state { true } else { false }
    }

    /// The room to leave above the Settings button outside the ready camera, in points: what the
    /// window's top safe area lacks of the margin the button has beside it. An upright iPhone and
    /// an iPad have more than that under their status bar, so nothing moves there. The iPhone
    /// Duo closed, or open and held sideways, has none: the button touched the screen's edge, and
    /// at the largest text size its symbol was cut there.
    ///
    /// - Parameter topInset: The window's top safe area, in points.
    /// - Returns: The room to add, 0 or more.
    static func settingsButtonTopRoom(topInset: CGFloat) -> CGFloat {
        max(0, NopeSpace.m - topInset)
    }

    /// Whether the Settings button sits above the content: on first run, camera access declined
    /// and no camera. Not while the camera state isn't known yet, a frame or two that is the
    /// launch screen again (docs/design/LAUNCH-SCREEN.md, 6.1), nor on the ready camera, which
    /// opens Settings from its own layout.
    private var showsSettingsButton: Bool {
        switch model.state {
        case .starting, .ready: false
        case .needsPermission, .permissionDenied, .unavailable: true
        }
    }

    /// The view for the model's current state.
    @ViewBuilder private var content: some View {
        switch model.state {
        case .starting:
            // Only the background: the state lasts as long as reading the camera permission, and
            // a spinner would be drawn and gone within a frame or two. ``StartIndicator`` is shown
            // over it, with the one VoiceOver element, "Starting the camera…".
            Color.clear
                .accessibilityHidden(true)
        case .needsPermission:
            FirstRunView { Task { await model.send(.requestPermission) } }
        case .permissionDenied:
            StatusMessageView(
                title: Text("Camera Access Is Off", bundle: .module, comment: "Title when camera access was declined."),
                systemImage: "camera.badge.ellipsis",
                message: Text(
                    "To take photos, turn on camera access for nope. in the Settings app.",
                    bundle: .module,
                    comment: "Explains how to allow camera access after it was declined. Keep \"nope.\" unchanged: it is the app's name."
                ),
                learnMore: .cameraAccess
            ) {
                if let openAppSettings {
                    Button {
                        openAppSettings()
                    } label: {
                        Text("Open Settings", bundle: .module, comment: "Button that opens the app's page in the system Settings app, where camera or photo library access can be allowed.")
                    }
                }
            }
        case .unavailable:
            StatusMessageView(
                title: Text("No Camera Available", bundle: .module, comment: "Title when the device has no usable camera."),
                systemImage: "camera",
                message: Text(
                    "This device has no camera that Photivra Nope Camera can use.",
                    bundle: .module,
                    comment: "Explains that the device has no usable camera. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name."
                )
            )
        case .ready(let capabilities):
            // The ready camera leaves the picture's frame clear; the viewfinder is drawn behind
            // it (see body).
            CameraReadyView(
                model: model, settings: settings, lenses: capabilities.lenses, openSettings: { showsSettings = true },
                closeSettings: { showsSettings = false }, presets: presets)
            // A warning chip's Learn More opens its topic from here (docs/design/manual-1.1.md, 20.4).
            .helpTopicHost(as: \.cameraHelpTopicHost)
            // Settings over the camera holds the level's tap back.
            .environment(\.cameraIsCovered, showsSettings)
            // While Settings is open the camera keeps the text size it had when Settings opened,
            // so its layout rule's input doesn't change behind Settings (issue #177): an
            // accessibility audit of Settings steps the text size through every size, and at the
            // accessibility sizes the camera behind the iPad popover switched to its scrolling
            // layout and back (docs/TESTING.md). A text size changed while Settings is open
            // applies when it closes.
            .environment(\.dynamicTypeSize, heldTextSize ?? dynamicTypeSize)
        }
    }
}

extension CameraScreen where Viewfinder == Color {
    /// Creates the camera screen with a plain black viewfinder, for tests and previews.
    ///
    /// - Parameters:
    ///   - model: The model to render.
    ///   - settings: The person's settings.
    public init(model: CameraModel, settings: NopeSettings) {
        self.init(model: model, settings: settings) { _ in NopeColor.viewfinderPlaceholder }
    }
}
