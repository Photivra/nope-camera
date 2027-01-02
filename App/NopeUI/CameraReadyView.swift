import NopeCore
import SwiftUI

/// The camera when it is ready, in direction B of the 1.0.0 design (docs/design/BUILD-SPEC.md,
/// 3.1, 3.11 and 3.12).
///
/// Full auto shows the format status, the picture, the lens row (Manual Controls, the lenses,
/// Switch Camera), the drive strip (Single, Timer, Burst, Interval, Astro), and the shutter row:
/// the last photo after the first of the session, the shutter, and Q, which opens the quick
/// menu. Everything else appears only when it isn't at its default: state pills
/// (``StatePills``), warning chips (``CameraWarnings``), and on the picture's lower edge the
/// hints, the open dial, the running mode's card and the manual readouts.
///
/// ``CameraLayout`` chooses the arrangement:
/// - **Stacked** (iPhone, the iPhone Duo's outer display, compact iPad windows): the status line
///   (format status leading, pills trailing), the whole picture, the lens row and drive strip,
///   and the shutter row. When the rows don't fit below the picture, as on a 4.7-inch iPhone,
///   they overlay its bottom (``StackedMiddle``). The layout stays put when the iPhone turns;
///   icons and text blocks turn upright as units, the status moves onto the picture's upper
///   edge, Manual Controls shows "A" or "M", and the drive strip shows symbols with the mode
///   named in a pill on the picture. No Settings button: Settings opens from Q.
/// - **Scrolling**: at accessibility text sizes, in every window. The status, a 280-point
///   picture, then every control as a full-width row; the shutter row stays pinned.
/// - **Column** (iPad, the iPhone Duo's inner display, any window wider than tall): the picture
///   beside a trailing column with Settings, the lenses and Manual Controls at the top, Q, the
///   shutter and the last photo centered, and Switch Camera at the bottom. Format status and
///   warnings sit on the picture's top leading corner and pills on its top trailing corner; the
///   bottom stack and the drive strip are centered on its lower edge.
///
/// Clean view leaves only the picture, the shutter, a Show Controls button in the last photo's
/// place, any warning and any running series. Every gesture has a button: swiping the picture
/// down or up is a shortcut for Hide Controls (in the quick menu) and Show Controls. The same
/// swipe works in the empty area below the picture, or beside it in the column layout, on a
/// layer behind the controls (``CleanViewSwipeArea``, issue #166).
///
/// The picture's frame is left clear and reported (``ViewfinderFrame``): ``CameraScreen`` draws
/// the live viewfinder there, behind this view, so it stays the same view in every mode. The view
/// keeps its state (the open dial, the quick menu, the timer delay) when the window changes
/// layout, as when an iPhone Duo folds or unfolds.
struct CameraReadyView: View {
    /// The model to render and send intents to.
    let model: CameraModel

    /// The person's settings.
    let settings: NopeSettings

    /// The lenses, in display order.
    let lenses: [Lens]

    /// Opens Settings.
    let openSettings: () -> Void

    /// Closes Settings, before the Light Meter opens from outside the app (issue #390).
    let closeSettings: () -> Void

    /// The saved settings presets (issue #72), or `nil` for no Presets item.
    let presets: SettingsPresets?

    /// The current text size; accessibility sizes switch to the scrolling layout.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// The text size the camera was last laid out at, or `nil` before the first layout: rows are
    /// measured for this one. In the first layout after a change of size the rows can still have
    /// the height of the size before (117 and 227 points for 36 and 44, back from the largest one;
    /// iPhone, iOS 27.2 Simulator), and that height must not count for the new size.
    @State private var laidOutTextSize: DynamicTypeSize?

    /// The layout's direction: Q's panel is at the picture's trailing side (``pictureInsets(isColumn:)``).
    @Environment(\.layoutDirection) private var layoutDirection

    /// The horizontal size class; regular with a regular vertical class is a full-size iPad
    /// window.
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    /// The vertical size class.
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    /// Which way up the person holds the iPhone.
    @Environment(\.cameraUprightRotation) private var rotation

    /// Whether Reduce Motion is on: the thumbnail and the quick menu fade instead of moving.
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Whether ``CameraScreen`` shows the camera's first start indicator: the scrolling layout
    /// then waits to draw its scrolling content (docs/design/LAUNCH-SCREEN.md, 13.2).
    @Environment(\.showsStartIndicator) private var showsStartIndicator

    /// Tells the app that a sheet opened or closed, so it can rotate.
    @Environment(\.cameraPresentsSheet) private var presentsSheet

    /// Whether the app offers Keep Screen On, for the Battery Low warning's explanation.
    @Environment(\.offersKeepScreenOn) private var offersKeepScreenOn

    /// Keeps the screen awake and dimmed during a series, or `nil` where the app gives none: the
    /// Light Meter opened from outside the app brightens it (issue #390).
    @Environment(\.seriesScreenKeeper) private var seriesScreenKeeper

    /// Whether a sheet, popover or full-screen cover opened here is over the camera.
    private var presentsOwnSheet: Bool {
        showsManualTools || showsFormats || showsPhotoDetails || showsIntervalSettings
            || showsBracketSettings || showsTimerOptions || showsBurstOptions || showsPresets || showsAppearance || showsLightMeter || showsGuide || model.comparison.isPresented
            || model.isViewerOpen
    }

    /// Whether night mode is on, so the sheets opened here are red too.
    private var isNightMode: Bool { settings.isNightModeOn }

    /// The space the screen has.
    @State private var size = CGSize.zero

    /// The height the camera is offered, in points, for the one question whose answer changes how high the
    /// controls are (``spacesColumnAsStrip``). Measured around everything else. While ``size`` was the controls'
    /// own height, the column was offered 517 points in an iPad window of 535 and measured 532, what its
    /// controls need, so it counted as high enough until the controls were hidden once (iPadOS 27.2 Simulator).
    @State private var offeredHeight: CGFloat = 0

    /// The arrangements shown since the camera appeared, for the layout identifier
    /// (``layoutIdentifier``).
    @State private var layoutHistory = LayoutHistory()

    /// The height of the lens row and drive strip, measured with the gap between them: what Q's
    /// panel covers.
    @State private var bandsHeight: CGFloat = 0

    /// The safe area's inset below the camera's space, in points, which the shutter row of a video
    /// as wide as the screen may reach into (``VideoPictureFrame/shutterRowReach(bottomInset:)``).
    @State private var bottomInset: CGFloat = 0

    /// The safe area's inset above the camera's space, in points: the black around the clock.
    private var topInset: CGFloat { keptBarInsets.top }

    /// The insets kept while the status bar is hidden.
    @Environment(\.keptBarInsets) private var keptBarInsets

    /// Whether popovers are offered: on iPad. The column layout on an iPhone Duo places its
    /// picture differently (``columnPictureKeepsLeadingEdge``).
    @Environment(\.offersPopovers) private var offersPopovers

    /// How far a wide video's picture was moved down when the recording under way started, or
    /// `nil` while none is under way: the picture stays where it is when the iPhone is turned
    /// during a recording.
    @State private var widePictureDropWhileRecording: CGFloat?
    /// How far a wide video's shutter row is moved below the foot of the space, kept for the
    /// length of a recording.
    @State private var wideShutterRowDropWhileRecording: CGFloat?
    /// The lens row's rise from the shutter row under a wide video's picture, kept for the
    /// length of a recording.
    @State private var wideLensRowRiseWhileRecording: CGFloat?

    /// The safe area's inset at the trailing side of the camera's space, in points: the strip the
    /// controls stand in where it is wide enough (``CameraLayout/hasSideStrip(trailingInset:)``).
    private var trailingInset: CGFloat { keptBarInsets.trailing }

    /// The height the system's clock takes at the top of the side strip, in points
    /// (``SideStripStatus``).
    @State private var sideStripStatus = SideStripStatus()

    /// The height of the lens row's controls, measured without the row's insets.
    @State private var lensControlsHeight: CGFloat = NopeSize.minTarget

    /// The height of the drive strip, measured.
    @State private var driveStripHeight: CGFloat = NopeSize.driveRow

    /// The height of the stacked layout's status line, measured.
    @State private var statusLineHeight: CGFloat = CameraLayout.topBarHeight

    /// The picture's frame in the camera's space
    /// (``SwiftUICore/NamedCoordinateSpace/camera``), to work out what Q's panel covers of it.
    @State private var pictureFrame = CGRect.zero
    /// The corners iPadOS's window buttons take, in the camera's space; none outside an iPad window.
    @State private var windowButtons = WindowButtons()
    /// Where the list of the accessibility text sizes starts on the camera, in points.
    @State private var listOrigin = CGPoint.zero
    /// The measured width of the format and the sound meter in the row above the column layout's picture,
    /// in points: what is left of the row can hold the app's name (``columnOuterStatus``).
    @State private var columnStatusLeadingWidth: CGFloat = 0

    /// The measured height of the column layout's status, in points (``columnStatus``).
    @State private var columnStatusHeight = HeightAtTextSize()
    /// The measured height of the column layout's status on the picture beside a strip-style
    /// column, in points, as it was while Q's panel was closed: the panel starts under it.
    @State private var columnPictureStatusHeight: CGFloat = 0

    /// How far under the top of the picture's rows the lowest warning or banner reaches, in points,
    /// measured (``PictureOverlay/noticesReachChanged``); zero while there is none.
    @State private var noticesReach: CGFloat = 0
    /// The measured height of the column layout's format line in Video, in points (``columnFormatLine``).
    @State private var columnFormatLineHeight = HeightAtTextSize()
    /// The height of the column layout's picture, in points: its own size, measured where no
    /// move of the picture reaches it. The picture's frame on the screen changes in its last
    /// digits when the picture is moved (781.9999999999998 and 781.9999999999999 on an 11-inch
    /// iPad), and a move worked out from that height then never came to rest: the app hung
    /// (found in the Simulator, 2026-12-30). Whole points, for the same reason.
    @State private var columnPictureHeight: CGFloat = 0
    /// The tallest the status and the format line beside the column layout's picture have been,
    /// in whole points: the room a video keeps for them. At one text size it only grows, so the
    /// room can't go back and forth with the picture's width. Both rows are at least a touch
    /// target tall, so it starts there: the picture has its size at once.
    @State private var columnRoomHeight = HeightAtTextSize(least: NopeSize.minTarget)
    /// The measured space beside the column of controls, in points.
    @State private var columnAreaSize = CGSize.zero
    /// The side strip's height under the system's clock, in points; zero before it is measured
    /// (``sideStripGap``).
    @State private var sideStripHeight: CGFloat = 0
    /// The height of the lenses and Manual Controls in the column, with the space between them, in
    /// points; kept while the controls are hidden (``sideStripGap``, ``columnUpperHeight``).
    @State private var columnLensesHeight: CGFloat = 0
    /// The measured height of the drive strip in the column layout in Photo, in points.
    @State private var columnDriveStripHeight: CGFloat = 0
    /// The measured height of a wide video's status row, in points (``wideVideoStatus``).
    @State private var wideStatusHeight = HeightAtTextSize()
    /// The measured height of a wide video's sound meter row, in points (``wideVideoMeterRow``).
    @State private var wideMeterRowHeight = HeightAtTextSize()
    /// The height of a wide video's sound meter row while no recording is under way, in points.
    @State private var wideMeterRowRestingHeight = HeightAtTextSize()
    /// The room kept for one more line of the sound meter row's format line, in points: the row's
    /// place is decided from its form during a recording, when the line names more and can wrap
    /// (seen at 402 points wide), so the row never changes place or grows toward the clock as a
    /// recording starts. 18 points is the footnote style's line height at the default text size
    /// (Apple's Human Interface Guidelines, Typography); the pill's own line is not measured yet.
    @ScaledMetric(relativeTo: .footnote) private var wideMeterRowWrapAllowance: CGFloat = 18
    /// How many status rows lay above a wide video's picture when the recording under way
    /// started, or `nil` while none is under way: kept, so no row changes place when its text
    /// wraps as a recording starts.
    @State private var wideRowsAboveWhileRecording: Int?

    /// Q's panel's frame in the camera's space while it is open, or `nil`.
    @State private var quickPanelFrame: CGRect?

    /// The free middle of the picture (``PictureOverlay``) in the camera's space, which the Lock
    /// button is kept inside, or `nil` before it is measured.
    @State private var pictureMiddleFrame: CGRect?

    /// The manual control whose dial is open, or `nil`.
    @State private var openControl: ManualControl?

    /// Whether Manual Tools is shown.
    @State private var showsManualTools = false

    /// Whether the format sheet is shown.
    @State private var showsFormats = false

    /// Whether the quick menu (Q) is open.
    @State private var showsQuickMenu = false

    /// Whether VoiceOver focus is on Q, to return it there when the quick menu closes.
    @AccessibilityFocusState private var isQuickButtonFocused: Bool

    /// Whether the last photo's details are shown (issue #53).
    @State private var showsPhotoDetails = false

    /// Whether VoiceOver focus is on Last Photo, to return it there when the viewer closes.
    @AccessibilityFocusState private var isLastPhotoFocused: Bool

    /// Opens Photos, or `nil` when the app can't.
    @Environment(\.openPhotosApp) private var openPhotosApp

    /// When the focus square and Lock fade (docs/design/device-feedback-1.0.md, section 5).
    @State private var focusAidLinger = FocusAidLinger()

    /// The time the focus aids were last judged at: set when their clock starts and when it runs
    /// out, so nothing runs in between.
    @State private var focusAidTime = ContinuousClock.now

    /// Whether Lock is pressed or has the keyboard's focus, which holds the fade.
    @State private var isLockHeld = false

    /// Whether VoiceOver is on: the focus aids don't fade.
    @Environment(\.accessibilityVoiceOverEnabled) private var isVoiceOverOn

    /// Whether Switch Control is on: the focus aids don't fade.
    @Environment(\.accessibilitySwitchControlEnabled) private var isSwitchControlOn

    /// Whether the UI tests simulate VoiceOver or Switch Control, which the Simulator can't run.
    @Environment(\.simulatesAssistiveTechnology) private var simulatesAssistiveTechnology

    /// The photos the last good save added this session, or `nil` before the first.
    @State private var sessionPhotos: [SavedPhoto]?

    /// The note that the last file saved holds an entry the app doesn't recognize, the first time
    /// the entry's name is seen; `nil` otherwise (the maintainer's decisions of 2026-12-30).
    @State private var unrecognizedNote: String?

    /// The failure the banner shows, or `nil`.
    @State private var bannerError: CaptureError?

    /// Counts good saves, for the light haptic.
    @State private var saveCount = 0

    /// Counts failures, for the error haptic.
    @State private var failureCount = 0

    /// The rear lens to return to from the front camera.
    @State private var lastRearLensID: Lens.ID?

    /// The front lens to return to from a rear lens, on a device with two front cameras.
    @State private var lastFrontLensID: Lens.ID?

    /// Whether the full-auto exposure dial is open (the Exposure item).
    @State private var showsExposureDial = false

    /// Whether "Hold it steady or use a tripod." shows now (``SteadyHintPresence``).
    @State private var showsSteadyHint = false

    /// Whether the hint that lights may flicker in the video shows now (``SteadyHintPresence``).
    @State private var showsFlickerHint = false

    /// Whether the hint that the video is too bright for the shutter shows now (``SteadyHintPresence``).
    @State private var showsTooBrightHint = false

    /// The ends the mode cards still show (``EndedRunsPresence``).
    @State private var endedRuns = EndedRuns()

    /// The notices VoiceOver has heard, which outlast a rebuild of the picture's rows.
    @State private var noticeArrivals = NoticeArrivals()

    /// Whether the presets sheet is shown (issue #72).
    @State private var showsPresets = false

    /// Whether the Appearance sheet is shown (issue #138).
    @State private var showsAppearance = false

    /// Whether the Light Meter is shown as a sheet, from Q's tile (issue #245).
    @State private var showsLightMeter = false

    /// Whether the Quick Start guide is shown, from its invitation card (issue #117).
    @State private var showsGuide = false

    /// The invitation to the Quick Start guide, or `nil` where the camera shows none (the Lock
    /// Screen camera).
    @Environment(\.guideInvitation) private var guideInvitation

    /// What assistants did since the app opened, for the hint that takes the guide card's place.
    @Environment(\.assistantSession) private var assistantSession

    /// The person's picture styles, which a sideways swipe steps through, or `nil` where none
    /// are offered (the Lock Screen camera, plan decision PS22).
    @Environment(\.pictureStyles) private var pictureStyles

    /// Whether a swipe with no style turned on shows the hint (the app's configuration, PS19).
    @Environment(\.showsNoPictureStyleHint) private var showsNoPictureStyleHint

    /// Opens Settings at a page, for the picture style hint's button.
    @Environment(\.openSettingsAt) private var openSettingsAt

    /// Opens the app's page in the Settings app, for Q's Sound while microphone access is off.
    @Environment(\.openAppSettings) private var openAppSettings

    /// Whether the picture style hint shows (PS19): until it is closed.
    @State private var showsPictureStyleHint = false

    /// How many times a swipe or action changed the picture style, for the haptic.
    @State private var pictureStyleChanges = 0

    /// Whether the Interval sheet is shown (the selected Interval word, or the interval card).
    @State private var showsIntervalSettings = false

    /// Whether Bracket Settings is shown (the selected Bracket word, or the bracket's card).
    @State private var showsBracketSettings = false

    /// Whether the Self-Timer sheet is shown (the Timer card, or the selected Timer word; issue
    /// #225).
    @State private var showsTimerOptions = false

    /// Whether the Burst sheet is shown (the Burst card, or the selected Burst word, where the
    /// lens offers more than one speed; issue #225).
    @State private var showsBurstOptions = false

    /// The viewfinder's size, to turn a touch into a point in the picture.
    @State private var viewfinderSize = CGSize.zero

    /// Which way a recording lies, for the frame guide: as the device is held, kept while recording.
    @State private var recordedOrientation = RecordedOrientation()

    /// Where the clean-view swipe of the empty area may start (``CleanViewSwipeArea``): read only
    /// when a swipe ends, so measuring it never draws the screen again.
    @State private var swipeEdges = CleanViewSwipeEdges()

    /// A pinch on the viewfinder that switches lenses (issue #95).
    @State private var pinch = ViewfinderPinch()

    /// How long the lens label of a pinch stays after the fingers lift.
    @Environment(\.lensPinchLabelSeconds) private var pinchLabelSeconds

    /// Creates the ready view.
    ///
    /// - Parameters:
    ///   - model: The model to render.
    ///   - settings: The person's settings.
    ///   - lenses: The lenses, in display order.
    ///   - openSettings: Opens Settings.
    ///   - closeSettings: Closes Settings, before the Light Meter opens from outside the app.
    ///   - presets: The saved settings presets, or `nil` for no Presets item.
    init(
        model: CameraModel, settings: NopeSettings, lenses: [Lens], openSettings: @escaping () -> Void,
        closeSettings: @escaping () -> Void, presets: SettingsPresets? = nil
    ) {
        self.model = model
        self.settings = settings
        self.lenses = lenses
        self.openSettings = openSettings
        self.closeSettings = closeSettings
        self.presets = presets
    }

    /// The registries' context.
    private var context: CameraControlContext {
        var context = CameraControlContext(model: model, settings: settings)
        context.offersKeepScreenOn = offersKeepScreenOn
        context.showsExposureDial = $showsExposureDial
        context.presets = presets
        context.showsPresets = $showsPresets
        // Where the app has presets: not in the Lock Screen camera (release-1.1.md, 13.5).
        context.showsAppearance = presets == nil ? nil : $showsAppearance
        context.showsIntervalSettings = $showsIntervalSettings
        // In the Lock Screen camera too: Manual Tools presents the same page there.
        context.showsLightMeter = $showsLightMeter
        context.openAppSettings = openAppSettings
        return context
    }

    /// The arrangement for the current space.
    private var layout: CameraLayout {
        CameraLayout.arrangement(
            for: size, isAccessibilitySize: dynamicTypeSize.isAccessibilitySize,
            isRegularSize: CameraLayout.isRegularSize(horizontal: horizontalSizeClass, vertical: verticalSizeClass),
            hasSideStrip: hasSideStrip)
    }

    /// Whether the controls stand in the strip beside the safe area
    /// (``CameraLayout/hasSideStrip(trailingInset:)``).
    private var hasSideStrip: Bool {
        CameraLayout.hasSideStrip(trailingInset: trailingInset)
    }

    /// The viewfinder's accessibility identifier: the arrangement and how many times it has
    /// changed since the camera appeared, such as `camera.layout.column.0`. A UI test reads it to
    /// see that the camera kept its layout behind Settings on iPad, also for a moment that ended
    /// before the test looked (issue #177). Identifiers aren't read by VoiceOver.
    ///
    /// The count is kept in a reference (``LayoutHistory``) and updated as the identifier is
    /// drawn, not in view state: a state change of its own redrew the camera behind the iPhone
    /// Settings sheet during an audit, and the sheet's list went back to its top (iPhone SE (3rd
    /// generation) Simulator, iOS 27.2, `testProcessedMarkerSwitchHidesOnlyTheMarker`).
    private var layoutIdentifier: String {
        let name =
            switch layout {
            case .stacked: "stacked"
            case .scrolling: "scrolling"
            case .column: "column"
            }
        return "camera.layout.\(name).\(layoutHistory.changes(showing: layout))"
    }

    /// Whether the controls are shown: not in clean view.
    private var showsControls: Bool { !model.isCleanView }

    /// Whether Video's sound meter and format line are shown: with the controls, and in clean view while
    /// the person keeps the scopes and the readout there (issue #447).
    private var showsVideoReadings: Bool {
        model.video.isOn && model.shownTools(keeping: settings.cleanViewTools).contains(.scopes)
    }

    /// Whether a swipe in the empty area toggles clean view (docs/design/release-1.1.md, 30.1):
    /// not in the scrolling layout, where the drag scrolls (as on the picture); not while Q is
    /// open; not while a dial or the exposure control is open, or while a sheet of this screen is
    /// presented.
    private var swipesInEmptyArea: Bool {
        layout != .scrolling && !showsQuickMenu && openControl == nil && !showsExposureDial && !presentsOwnSheet
            && !model.areControlsLocked
    }

    /// The layer that takes the clean-view swipe in the empty area: the same action as the
    /// picture's swipe, so its animation and feedback are the picture's.
    private var cleanViewSwipeArea: some View {
        CleanViewSwipeArea(isEnabled: swipesInEmptyArea, edges: swipeEdges) { height in
            Task { await model.send(.setCleanView(height > 0)) }
        }
    }

    /// Whether a pinch on the viewfinder switches lenses now (docs/design/pinch-lens.md,
    /// section 5): the camera's rule, and nothing of the screen's own open over the picture (Q,
    /// a dial, a sheet), outside the scrolling layout.
    private var pinchSwitchesLenses: Bool {
        model.pinchSwitchesLenses(setting: settings.pinch) && layout != .scrolling && !showsQuickMenu
            && openControl == nil && !showsExposureDial && !presentsOwnSheet && !model.areControlsLocked
    }

    /// The lens the lens buttons show selected: the lens a pinch has reached while it is shown,
    /// otherwise the lens in use.
    private var shownLensID: Lens.ID? {
        pinch.shownLens?.id ?? model.selectedLensID
    }

    /// Whether a countdown, burst, interval series or astro run is going: the shutter stops it,
    /// and the readout row and dials give the picture to the running mode's card.
    private var isSeriesRunning: Bool {
        model.drive.isBusy || model.astro.isRunning || model.manual.intervalProgress != nil || model.bracketing.isRunning
    }

    /// Whether a burst, focus bracket or astro run is taking its frames: they have no preview,
    /// so the Last Photo spot shows the neutral Saving tile for as long as they run.
    private var runsFrames: Bool {
        model.drive.burstProgress != nil || model.astro.isRunning || model.bracketing.isRunning
    }

    /// Whether a countdown or series runs or is paused, so leaving for Photos would interrupt
    /// it and Open Photos isn't offered (docs/design/device-feedback-1.0.md, decision 4).
    private var isSeriesUnderWay: Bool {
        isSeriesRunning || model.drive.countdown.isRunning || model.astro.progress != nil
            || model.bracketing.progress != nil || model.bracketProgress != nil
    }

    /// What the shutter's disc shows: a stop square while a series runs (not a burst the
    /// shutter holds, which ends when it comes up), the self-timer's delay while Timer is
    /// chosen, otherwise the plain disc. In Video, the record button's states.
    private var shutterFace: ShutterButton.Face {
        if model.video.isOn {
            return .recording(
                model.video.state, saveStep: model.video.saveStep, waitsToStart: model.video.waitsToStart,
                isTimeLapse: model.video.plan?.timeLapse != nil)
        }
        if isSeriesRunning, model.drive.burstProgress?.start != .held { return .stop }
        if !model.astro.isOn, case .timer(let delay) = model.drive.mode { return .timer(seconds: delay.seconds) }
        return .photo
    }

    /// Makes a video that was just saved the last thing taken.
    private func showSavedVideo() {
        guard let newest = model.sessionPhotos.newest?.photo, newest.video != nil else { return }
        // Noted once for each video: a second call for the same video must not clear the note.
        if sessionPhotos != [newest] {
            unrecognizedNote = UnrecognizedEntryText.note(forSaved: [newest], settings: context.settings)
            if let unrecognizedNote {
                var announcement = AttributedString(unrecognizedNote)
                announcement.accessibilitySpeechAnnouncementPriority = .low
                AccessibilityNotification.Announcement(announcement).post()
            }
        }
        sessionPhotos = [newest]
    }

    /// The details of the last thing taken: What's in This Video, or What's in This Photo.
    @ViewBuilder private var lastDetails: some View {
        let openPhotos = openPhotosApp.map { open in { open() } }
        if let photo = sessionPhotos?.last, let recording = photo.video {
            VideoDetailsSheet(
                photo: photo, recording: recording, lens: model.sessionPhotos.photos.last { $0.photo == photo }?.lens,
                openPhoto: openPhotos)
        } else {
            PhotoDetailsSheet(
                photos: sessionPhotos ?? [], openPhoto: sessionPhotos?.last?.place.drive == nil ? openPhotos : nil, lenses: model.capabilities?.lenses ?? [],
                session: model.sessionPhotos.photos)
        }
    }

    /// The controls in their layout, with what the screen keeps for them. Apart from ``body``, which
    /// the compiler otherwise can't type-check in reasonable time.
    private var arrangedControls: some View {
        OwnBody {
            switch layout {
            case .stacked: stacked
            case .scrolling: scrolling
            case .column: column
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // Where the camera's body has its texture (issue #449); the scrolling layout says so itself.
        .transformPreference(ViewfinderFrame.self) {
            if layout == .column { $0.controls = .beside(touchesPicture: columnPictureKeepsLeadingEdge) }
        }
        // When "Hold it steady or use a tripod." shows, decided here, on a view that is always
        // there (``SteadyHintPresence``).
        .modifier(
            SteadyHintPresence(
                isWanted: model.showsSteadyHint, isShown: $showsSteadyHint, announcement: AttributedString(SteadyHint.text)))
        .modifier(
            SteadyHintPresence(
                isWanted: wantsFlickerHint, isShown: $showsFlickerHint,
                announcement: FlickerHint.announcement(naming: model.evenShutters)))
        .modifier(
            SteadyHintPresence(
                isWanted: wantsTooBrightHint, isShown: $showsTooBrightHint, announcement: TooBrightHint.announcement))
        // The mode cards' end messages and the bracket's feedback, kept here for the same reason.
        .modifier(EndedRunsPresence(model: model, ended: $endedRuns))
        // Keep This Video?: a video that still holds a detail the app normally leaves out.
        .modifier(HeldRecordingAlert(model: model))
        // Heights measured from now on count for this text size (``laidOutTextSize``).
        .onChange(of: dynamicTypeSize, initial: true) { laidOutTextSize = dynamicTypeSize }
        // The places held for a recording are let go here too. Each layout holds and lets go its
        // own, but a recording can end in another layout than it began in (a text size changed, a
        // folding iPhone opened), and that one's handlers aren't on screen then: the places would
        // stay held until the next recording.
        .onChange(of: model.video.state.isActive) { _, isActive in
            guard !isActive else { return }
            wideShutterRowDropWhileRecording = nil
            wideRowsAboveWhileRecording = nil
            widePictureDropWhileRecording = nil
            wideLensRowRiseWhileRecording = nil
        }
        .environment(\.noticeArrivals, noticeArrivals)
        // Lock Controls (issue #22): while locked, only the shutter and the pill take a touch.
        .modifier(
            ControlsLockGate(model: model, isOffered: settings.offersControlsLock, hasShield: layout != .scrolling) {
                showsQuickMenu = false
                openControl = nil
                showsExposureDial = false
            })
        // The records were cleared (issue #327): by Clear, or when the app left the foreground.
        // Last Photo is empty until the next photo.
        .onChange(of: model.sessionPhotos.newest == nil) { _, isEmpty in
            guard isEmpty else { return }
            sessionPhotos = nil
            showsPhotoDetails = false
        }
        // A saved video is the last thing taken (issue #22). Its result is announced, and its
        // warnings said, by the recording's own banner.
        .onChange(of: model.sessionPhotos.newest?.id, showSavedVideo)
    }

    /// The screen.
    ///
    /// The controls come one level later (``OwnBody``): held in this chain, they took 638 KB of the main
    /// thread's stack, which is about 1 MB on an iPhone (measured on the iPhone SE Simulator, iOS 27.2,
    /// 2026-12-29; docs/TESTING.md, "The main thread's stack").
    var body: some View {
        OwnBody { arrangedControls }
        // The width offered, also where the controls are wider than it: ``size`` decides the picture's height,
        // and with it its width. Measured on the controls themselves, a picture still as wide as an iPad
        // window was before it was made smaller kept that width, and the controls ran past the window's
        // sides (450 points in a window of 375; iPad Pro 11-inch Simulator, iOS 27.2, 2026-12-31). The height
        // offered for the same reason: the controls laid out for a window of 885 points were 753 high in the
        // one of 703 it became, measured room enough for themselves and stayed, 25 points past its upper and
        // its lower edge (2027-01-01). Controls that are higher than it start at its upper edge.
        .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .top)
        // The space the picture, Q's panel and the picture's free middle are measured in: not
        // the window's, which moves while a sheet is over the camera, so measuring them never
        // redraws the camera behind Settings (a redraw sent the Settings list back to its top;
        // iPhone 18 Pro Simulator, iOS 27.2, testProcessedMarkerSwitchHidesOnlyTheMarker).
        .coordinateSpace(.camera)
        .onGeometryChange(for: CGSize.self) { $0.size } action: {
            if $0.isRealChange(from: size) { size = $0 }
        }
        .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.bottom } action: { bottomInset = $0 }
        .background {
            // Over the whole screen: the system's areas are listed only for a view they reach into.
            Color.clear
                .onGeometryChange(for: SideStripStatus.Report.self) {
                    SideStripStatus.Report(regions: CameraLayout.reservedRegions(of: $0), size: $0.size)
                } action: {
                    // While the status bar is hidden iOS shortens the clock's area or leaves it out:
                    // the last height is kept, so the controls are where they are with the clock.
                    sideStripStatus.update($0, showsClock: showsControls && !isNightMode)
                }
                // The corners of the window are the same while a sheet is over the camera.
                .onGeometryChange(for: WindowButtons.self) {
                    WindowButtons(
                        leadingCorner: $0.containerCornerInsets.topLeading, trailingCorner: $0.containerCornerInsets.topTrailing)
                } action: { windowButtons = $0 }
                .ignoresSafeArea()
                .allowsHitTesting(false)
        }
        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).maxY + $0.safeAreaInsets.bottom } action: { swipeEdges.bottomEdge = $0 }
        // The lens controls follow the model's one rule for a lens change (issue #96).
        .tracksLensBusy(model.lensChangeBlocker)
        // VoiceOver reads why a lens's photos aren't RAW in Photo only.
        .environment(\.lensesAreInVideo, model.video.isOn)
        // Whether the lens views name a lens by its focal length in millimeters, in Photo and in Video.
        .environment(\.showsLensFocalLengths, settings.showsFocalLengths)
        // How solid the backgrounds over the picture are, and how strong the marks on it (issue #446).
        .environment(\.overlayOpacity, settings.overlayOpacity.fraction)
        // While Manual Tools or the Last Photo viewer covers the screen, the camera controls under
        // it are hidden from assistive technologies, so VoiceOver reads only what covers them.
        .accessibilityHidden(showsManualTools || model.isViewerOpen)
        // Behind every control: a touch that starts on a control is the control's, and one that
        // starts in the empty space between them can toggle clean view (issue #166). After the
        // line above: placed inside it, the layer was reported by the complete accessibility
        // audit as an element without a description although it is hidden. Where the rows
        // overlay the picture (a 4.7-inch iPhone) they are on the picture, not in the empty area
        // outside it (release-1.1.md, 30.1), and their backing keeps its touches as in 1.0.0.
        .background { cleanViewSwipeArea }
        .fullScreenCover(isPresented: $showsManualTools) {
            ManualToolsSheet(model: model, settings: settings)
                .nightCoverStyle(isNightMode)
        }
        .comparisonCover(model, isNightMode: isNightMode)
        .photoViewerCover(model, isNightMode: isNightMode) { isLastPhotoFocused = true }
        .adaptivePresentation(isPresented: $showsFormats, prefersSheet: isNightMode) {
            if let format = model.captureFormat {
                FormatDetailsSheet(
                    settings: settings, format: format,
                    deviceSupportsBayerRAW: model.capabilities?.supportsBayerRAW ?? true,
                    distortionCorrection: model.selectedLensDistortionCorrection ?? .notSwitchable,
                    // The note is about the copies, so not with the RAW alone.
                    appliesPictureStyle: settings.savesDevelopedFormat && model.saveSettings.pictureStyle != nil,
                    savesStyleInRAW: model.savesStyleInRAW)
                    .nightSheetStyle(isNightMode)
                    .frame(idealWidth: 420, idealHeight: 560)
                    // Opaque: a translucent sheet or popover lets the live picture through and
                    // fails the contrast audit.
                    .presentationBackground(NopeColor.pageStyle)
                    // Full height: at half height the explanation is cut off at large text sizes.
                    .presentationDetents([.large])
            }
        }
        // A sheet on iPad too, as the astro settings below: in the iPad popover, translucent
        // glass, the audit reported the list's rows as low contrast and as not following Dynamic
        // Type at the largest size, and a swipe outside the small popover didn't scroll it.
        .sheet(isPresented: $showsPhotoDetails) {
            lastDetails
                // Red on black in night mode, as every other sheet of the camera.
                .nightSheetStyle(isNightMode)
                .presentationBackground(NopeColor.pageStyle)
                // Page sized on iPad: in the shorter form sheet the list's last rows sat at the
                // sheet's lower edge, where the audit measured them against the dimmed camera.
                .presentationSizing(.page)
                // Full height, as for the format sheet: at half height (issue #68 suggests medium
                // and large) the accessibility audit reports the rows at the sheet's lower edge as
                // clipped text.
                .presentationDetents([.large])
        }
        // A sheet on iPad too, not a popover: the iPad popover is translucent glass whatever its
        // presentation background, so the picture showed through the red-on-black settings and
        // their text failed the contrast audit. Page sized on iPad, for the same reason as What's
        // in This Photo: in the shorter form sheet the explanation under Start ("Each photo is
        // separate…") ran to the sheet's lower edge, where the audit measured it against the
        // dimmed camera; it also holds Astro's settings and estimates (issue #214).
        .sheet(isPresented: $showsIntervalSettings) {
            IntervalSheet(model: model, settings: settings)
                .nightSheetStyle(isNightMode)
                .presentationBackground(NopeColor.pageStyle)
                .presentationDetents([.large])
                .presentationSizing(.page)
        }
        // Bracket Settings, as Interval Settings above: full height and page sized, so the audit
        // measures every row against the sheet (docs/design/BRACKETING.md, section 7).
        .sheet(isPresented: $showsBracketSettings) {
            BracketSheet(model: model)
                .nightSheetStyle(isNightMode)
                .presentationBackground(NopeColor.pageStyle)
                .presentationDetents([.large])
                .presentationSizing(.page)
        }
        .onChange(of: model.isBracketOn) { _, isOn in if !isOn { showsBracketSettings = false } }
        // The Self-Timer and Burst sheets close, as Bracket Settings does, when their mode stops
        // being the camera's because it changed from elsewhere: the Apple Watch, a preset, Siri
        // or Shortcuts. Choosing a delay in the Self-Timer sheet keeps Timer, so it stays open.
        .onChange(of: DriveWord.selected(mode: model.drive.mode, isAstroOn: model.astro.isOn, isBracketOn: model.isBracketOn)) { _, word in
            if word != .timer { showsTimerOptions = false }
            if word != .burst { showsBurstOptions = false }
        }
        // The Self-Timer and Burst sheets (issue #225; docs/design/release-1.1-final.md, section
        // 8): half height on iPhone, a form sheet on iPad, full height at accessibility sizes.
        .sheet(isPresented: $showsTimerOptions) {
            SelfTimerSheet(model: model)
                .modeOptionsPresentation(
                    isNightMode: isNightMode,
                    isRegularSize: CameraLayout.isRegularSize(horizontal: horizontalSizeClass, vertical: verticalSizeClass))
        }
        .sheet(isPresented: $showsBurstOptions) {
            BurstSheet(model: model)
                .modeOptionsPresentation(
                    isNightMode: isNightMode,
                    isRegularSize: CameraLayout.isRegularSize(horizontal: horizontalSizeClass, vertical: verticalSizeClass))
        }
        // The same presets list as in Settings (issue #72), a sheet for the reasons above.
        .sheet(isPresented: $showsPresets) {
            if let presets {
                PresetsSheet(presets: presets, settings: settings, camera: model)
                    .nightSheetStyle(isNightMode)
                    .screenAppearance(isNightMode: isNightMode)
                    .presentationBackground(NopeColor.pageStyle)
                    .presentationDetents([.large])
                    .presentationSizing(.page)
            }
        }
        // Appearance (issue #138), as the Presets sheet: a choice redraws the camera behind it.
        .sheet(isPresented: $showsAppearance) {
            AppearanceSheet(settings: settings)
                .nightSheetStyle(isNightMode)
                .screenAppearance(isNightMode: isNightMode)
                .presentationBackground(NopeColor.pageStyle)
                .presentationDetents([.large])
                .presentationSizing(.page)
        }
        // The Light Meter from Q's tile (issue #245; release-1.1-final.md, section 22), as the
        // Appearance sheet: full height and page sized, opaque, red in night mode.
        .sheet(isPresented: $showsLightMeter) {
            LightMeterTileSheet(model: model)
                .nightSheetStyle(isNightMode)
                .presentationBackground(NopeColor.pageStyle)
                .presentationDetents([.large])
                .presentationSizing(.page)
        }
        // Open Light Meter from Siri and Shortcuts, and the Light Meter control (issue #390). Also
        // when the camera first appears, for a request that opened the app.
        .onChange(of: ScreenRequest.shared.wantsLightMeter, initial: true) { openRequestedLightMeter() }
        // The Open nope. in Video control (issue #22), in the same way.
        .modifier(FollowsVideoRequest(video: model.video, settings: settings, showCamera: showCameraForRequest))
        // The Quick Start guide, from its invitation card (issue #117).
        .guideSheet(isPresented: $showsGuide, lenses: lenses)
        .onChange(of: presentsOwnSheet) { _, isPresenting in presentsSheet(isPresenting) }
        // Keep Screen On is used only while no sheet is over the camera (SeriesScreen).
        .preference(key: CameraCoveredPreference.self, value: presentsOwnSheet)
        .modifier(RecordingFeedback(state: model.video.state, place: model.video.place))
        .task { await recordCaptureResults() }
        .task(id: model.pendingPhoto?.number) { await announceSlowSave() }
        // A failed photo goes with its message, whichever way the message closes (decision 9).
        .onChange(of: bannerError == nil) { _, isClosed in
            if isClosed { Task { await model.send(.dismissFailure) } }
        }
        .onChange(of: model.selectedLensID, initial: true) { _, id in
            openControl = nil
            showsExposureDial = false
            if let id, let lens = model.capabilities?.lens(withID: id) {
                if lens.kind == .front { lastFrontLensID = id } else { lastRearLensID = id }
            }
        }
        .onChange(of: model.manual.isEnabled) {
            openControl = nil
            showsExposureDial = false
        }
        // The aperture's dial closes when the lens's aperture is a fixed value: that control is no
        // button, so it couldn't be closed from the row.
        .onChange(of: model.manual.availability(of: .aperture)) { _, availability in
            if case .fixed = availability, openControl == .aperture { openControl = nil }
        }
        // So does the dial of a control the person hides in Settings, beside the camera on iPad.
        .onChange(of: model.manual.hiddenControls) { old, new in
            if ManualControlRow.closesDial(of: openControl, hidden: old, now: new) { openControl = nil }
        }
        // The gray card box goes with the White Balance dial, which holds its Set and Cancel (issue
        // #418): without them the box would stay on the picture with nothing to end it.
        .onChange(of: openControl) { _, control in
            if WhiteBalanceMeasureText.endsAiming(model.manual.whiteBalanceMeasurement, openControl: control) {
                Task { await model.send(.manual(.cancelWhiteBalanceMeasurement)) }
            }
        }
        // VoiceOver focus goes back to Q when the quick menu closes (BUILD-SPEC.md, 3.6).
        .onChange(of: showsQuickMenu) { _, isOpen in
            if !isOpen, showsControls { isQuickButtonFocused = true }
        }
        // Q's frame is forgotten when Q closes, not when one of its three placements (column,
        // stacked, sideways) goes away: turning the device with Q open swaps the placement, and the
        // old one's disappearance could land after the new one had reported its frame.
        .onChange(of: isQuickMenuOpen) { _, isOpen in
            if !isOpen { quickPanelFrame = nil }
        }
        .onChange(of: model.isCleanView) {
            showsQuickMenu = false
            showsExposureDial = false
        }
        .onChange(of: model.manual.focusTarget?.isLocked) { wasLocked, isLocked in
            // Announced only when the lock itself changes, not on every tap.
            guard wasLocked == true || isLocked == true else { return }
            AccessibilityNotification.Announcement(FocusText.announcement(isLocked: isLocked == true)).post()
        }
        .sensoryFeedback(NopeHaptic.saved, trigger: saveCount)
        .sensoryFeedback(NopeHaptic.notSaved, trigger: failureCount)
        .environment(\.choosesThemeColorForRecording, model.video.settings.recordsInThemeColor)
        .driveFeedback(model.drive)
        .astroFeedback(model.astro, isNightModeOn: isNightMode)
        .announcesResourceWarnings(model)
        // Around everything else, so it changes the size of nothing inside.
        .onOfferedHeightChange {
            if $0.isRealChange(from: offeredHeight) { offeredHeight = $0 }
        }
    }

    // MARK: - Arrangements

    /// Status line, picture with the rows, shutter row (iPhone).
    ///
    /// When the picture and the rows fit one above the other, the spare height is shared between
    /// the space above the lens row (``CameraLayout/lensRowTopGap(spareHeight:)``), the gap under
    /// it (``CameraLayout/rowGap(spareHeight:)``) and the shutter row, which takes the rest with
    /// the shutter centered in it (issue #116; docs/design/finish-1.0.md, 1.2 and 1.7: 109 points
    /// on a 440 × 956 point screen). Photo and Video share it the same way, so nothing moves when
    /// the camera changes between them. Otherwise the
    /// shutter row keeps its smallest height and the rows overlay the picture. The picture keeps
    /// its size either way.
    @ViewBuilder private var stacked: some View {
        if fillsWidthWithVideo {
            stackedWithWideVideo
        } else {
            stackedWithPhotoArea
        }
    }

    /// The stacked layout with the picture in the shape of a 4:3 photo: Photo, a video in 4:3, and
    /// Video before its size is known.
    private var stackedWithPhotoArea: some View {
        VStack(spacing: 0) {
            statusLine
                .drawsSkin()
                .frame(minHeight: CameraLayout.topBarHeight)
                .padding(.horizontal, NopeSpace.m)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { statusLineHeight = $0 }
            StackedMiddle(
                width: size.width, bandsOverlayPicture: bandsOverlayPicture, dimsBands: showsControls,
                picture: {
                    pictureArea(isColumn: false)
                },
                bands: {
                    if isQuickMenuOpen || !showsControls {
                        // Covered by Q's panel: their space is kept, and they leave the
                        // accessibility tree, which hiding them alone didn't do for the audit.
                        // In clean view their space is kept too, so the shutter stays in place;
                        // before they were ever shown (Start in Clean View), it is worked out.
                        Color.clear.frame(
                            height: bandsHeight > 0 ? bandsHeight : stackedRowsHeight + stackedRowGap + stackedLensRowTopGap)
                            // Video's format line, where the person keeps it, at its own place at the
                            // foot of that space. The bands aren't dimmed then, so over the picture it
                            // has a backing.
                            .overlay(alignment: .bottom) {
                                if showsVideoReadings, !isQuickMenuOpen, !showsMeterInBottomStack {
                                    VideoFormatLine(model: model, isOnPicture: bandsOverlayPicture)
                                        .frame(maxWidth: .infinity, minHeight: NopeSize.driveRow)
                                        .padding(.horizontal, NopeSpace.m)
                                }
                            }
                    } else {
                        rows
                            .drawsSkin()
                            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { bandsHeight = $0 }
                    }
                })
                // Q's panel covers the lens row and the drive strip, never the shutter row.
                .overlay(alignment: .bottom) { quickMenu(rotation.isSideways ? .sideways : .stacked) }
            shutterRow(quickSize: NopeSize.quick)
                .drawsSkin()
                // Keeps the shutter 8 points below the drive strip's targets where the row is too
                // short to center it with that gap (a 4.7-inch iPhone).
                .padding(.top, CameraLayout.shutterRowTopPadding(shutterRowHeight: stackedShutterRowHeight))
                .frame(minHeight: CameraLayout.shutterRowHeight, maxHeight: bandsOverlayPicture ? nil : .infinity)
                .padding(.horizontal, shutterRowMargin(NopeSpace.xl))
        }
        // The rows reach into the Home indicator's inset (``stackedShutterRowReach``).
        .padding(.bottom, -stackedShutterRowReach)
    }

    /// How far the column layout's picture is moved toward the column of controls, in points:
    /// the controls begin inside their column (22 points on an iPad, measured in the Simulator),
    /// so the picture's area, centered beside the column, had that much more black on the
    /// controls' side. Not beside a side strip, where the picture keeps to the safe area.
    private var columnPictureShift: CGFloat {
        guard !columnPictureKeepsLeadingEdge else { return 0 }
        let controlsInset = (NopeSize.column - CameraLayout.sideStripShutter) / 2
        // `offset(x:)` is mirrored right to left, so the same value moves the picture toward the
        // controls there too (iOS 27.2 Simulator, iPad: a negated one moved it off the screen).
        return VideoPictureFrame.centeringShift(larger: controlsInset, smaller: 0, limit: controlsInset)
    }

    /// How far the column of controls is moved sideways, in points, so that its buttons are
    /// in the middle of the space between the picture's edge and the screen's edge
    /// (``VideoPictureFrame/columnControlsShift(areaWidth:pictureWidth:pictureShift:)``; the
    /// maintainer's decision of 2026-12-30). From the picture's own height, which no move changes.
    /// On an iPhone Duo too (the maintainer's decision of 2026-12-30), where the picture is at the
    /// screen's leading edge and all the black is on the controls' side.
    private var columnControlsOffset: CGFloat {
        guard layout == .column else { return 0 }
        let toward = VideoPictureFrame.columnControlsShift(
            areaWidth: columnAreaSize.width, pictureWidth: columnPictureHeight * columnPictureAspectRatio,
            pictureShift: abs(columnPictureShift), pictureIsLeading: columnPictureKeepsLeadingEdge)
        // `offset(x:)` is mirrored right to left, as for ``columnPictureShift``.
        return -toward
    }

    /// Whether the picture takes the screen's width for a video wider than a photo, as 16:9 is
    /// (``VideoPictureFrame``; issue #439): in the stacked layout only, so on an iPhone upright or
    /// held sideways. An iPhone's open gate (1.397:1) is wider than a photo too. Photo, a video in an
    /// exact 4:3, the scrolling layout and the column layout keep the
    /// 4:3 picture area.
    private var fillsWidthWithVideo: Bool {
        layout == .stacked && VideoPictureFrame.fillsWidth(layoutVideoDimensions)
    }

    /// The video's size for the layout: what is recorded, or between the change to Video and the
    /// camera's start what the lens in use is about to record, so the picture takes its shape in
    /// one step (``VideoPictureFrame/dimensions(recorded:isVideoOn:planned:)``).
    private var layoutVideoDimensions: PhotoDimensions? {
        VideoPictureFrame.dimensions(
            recorded: model.videoDimensions, isVideoOn: model.video.isOn,
            planned: model.selectedLens.flatMap { model.video.plan(for: $0) }?.option.dimensions)
    }

    /// The wide video's picture (``VideoPictureFrame/size(of:in:)``), in points; zero outside
    /// Video.
    private var wideVideoPictureSize: CGSize {
        layoutVideoDimensions.map {
            VideoPictureFrame.size(of: $0, in: size, shutterRowHeight: wideVideoShutterRowHeight, bottomInset: bottomInset)
        } ?? .zero
    }

    /// How far below the foot of the space the shutter row of a wide video is moved: kept for the
    /// length of a recording, so no control moves during one.
    private var wideVideoShutterRowDrop: CGFloat {
        wideShutterRowDropWhileRecording ?? measuredWideVideoShutterRowDrop
    }

    /// The shutter row's move by how the iPhone is held now, so that it lies under the picture,
    /// the shutter is never on it, and the empty space above the shutter is as large as the
    /// space under it, the Home indicator's inset included
    /// (``VideoPictureFrame/shutterRowDrop(least:above:below:shares:reach:)``; the maintainer's
    /// decision of 2026-12-30). It is worked out from the space without a move, so the move never
    /// feeds the values it comes from.
    private var measuredWideVideoShutterRowDrop: CGFloat {
        let lensRowUnderPicture = wideVideoLensRowLiesUnderPicture
        let pictureHeight = wideVideoPictureSize.height
        let least = VideoPictureFrame.shutterRowLeastDrop(
            pictureHeight: pictureHeight, spaceHeight: size.height, shutterRowHeight: wideVideoShutterRowHeight,
            lensRowUnderPicture: lensRowUnderPicture ? wideVideoLensRowHeight : 0, bottomInset: bottomInset)
        // The row may take the whole inset, so the shutter is centered under the picture.
        let reach = VideoPictureFrame.shutterRowCenteringReach(bottomInset: bottomInset)
        let shutterInset = max((wideVideoShutterRowHeight - shutterDiameter) / 2, 0)
        let below = bottomInset + shutterInset
        guard lensRowUnderPicture else {
            // One gap: from the picture's end to the shutter.
            let above = size.height - wideVideoShutterRowHeight - pictureHeight + shutterInset
            return VideoPictureFrame.shutterRowDrop(least: least, above: above, below: below, shares: 1, reach: reach)
        }
        // Three gaps share the move: above the status, above the lens buttons, above the shutter.
        let lensButtonInset = max((wideVideoLensRowHeight - lensControlsHeight) / 2, 0)
        let space = VideoPictureFrame.spaceAbovePicture(
            pictureHeight: pictureHeight, spaceHeight: size.height, lensRowHeight: wideVideoLensRowHeight,
            shutterRowHeight: wideVideoShutterRowHeight, lensRowUnderPicture: true)
        func rows(in space: CGFloat) -> Int {
            VideoPictureFrame.rowsAbovePicture(
                heights: wideVideoRowHeights, space: space, gap: NopeSpace.xs, margin: NopeSpace.xs)
        }
        func drop(rows: Int) -> CGFloat {
            let rise = VideoPictureFrame.lensRowRise(
                space: space,
                rowsHeight: VideoPictureFrame.heightOfRowsAbovePicture(heights: wideVideoRowHeights, count: rows, gap: NopeSpace.xs),
                lensButtonInset: lensButtonInset, shutterGap: lensButtonInset + shutterInset)
            return VideoPictureFrame.shutterRowDrop(
                least: least, above: rise + lensButtonInset + shutterInset, below: below, shares: 3, reach: reach)
        }
        // The rows are counted in the space without the move (``measuredWideVideoRowsAbovePicture``).
        return drop(rows: rows(in: space))
    }

    /// The shutter row's height with the smallest shutter, in points.
    private var smallestShutterRowHeight: CGFloat {
        CameraLayout.shutterRowHeight - ShutterButton.diameter + VideoPictureFrame.smallestShutter
    }

    /// The lens row's height in the wide video's layout, in points, shown or hidden: the shutter's
    /// size and place follow from it, and stay as they are in clean view.
    private var wideVideoLensRowHeight: CGFloat {
        max(lensControlsHeight + 2 * CameraLayout.lensRowInset, NopeSize.lensRow)
    }

    /// A wide video's status row at its height, measured where it is shown: on the picture or
    /// above it.
    private var wideVideoStatusRow: some View {
        wideVideoStatus
            .clearOfWindowButtons(windowButtons, cameraWidth: size.width)
            .frame(minHeight: showsControls || showsVideoReadings ? NopeSize.minTarget : nil)
            // The tallest it has been at this text size: a row that wrapped once, as when a
            // recording starts, keeps the place its wrapped height allows, so it changes place at
            // most once and has its room above it from then on.
            .measuresHeight(at: laidOutTextSize ?? dynamicTypeSize) { wideStatusHeight.raise(to: $0, at: $1) }
    }

    /// A wide video's row of the sound meter with the format line beside it, measured where it
    /// is shown.
    private var wideVideoMeterRow: some View {
        SidewaysVideoBottomRow(isAtTop: true) {
            soundStatus
        } line: {
            VideoFormatLine(model: model, isBesideMeter: true)
                // Only text while a recording is under way: a tap there focuses.
                .allowsHitTesting(!model.video.state.isActive)
        }
        .measuresHeight(at: laidOutTextSize ?? dynamicTypeSize) { height, textSize in
            wideMeterRowHeight.raise(to: height, at: textSize)
            if !model.video.state.isActive { wideMeterRowRestingHeight.set(height, at: textSize) }
        }
    }

    /// The space above a wide video's picture, which is moved down to the lens row
    /// (``VideoPictureFrame/spaceAbovePicture(pictureHeight:spaceHeight:lensRowHeight:shutterRowHeight:lensRowUnderPicture:)``).
    private var wideVideoSpaceAbovePicture: CGFloat {
        guard fillsWidthWithVideo else { return 0 }
        // With what the shutter row's move adds, which the picture, the lens row and the status share.
        return VideoPictureFrame.spaceAbovePicture(
            pictureHeight: wideVideoPictureSize.height, spaceHeight: size.height + wideVideoShutterRowDrop,
            lensRowHeight: wideVideoLensRowHeight,
            shutterRowHeight: wideVideoShutterRowHeight, lensRowUnderPicture: wideVideoLensRowLiesUnderPicture)
    }

    /// How far the wide video's picture is moved down from the top of the camera's space: kept for
    /// the length of a recording.
    private var wideVideoPictureDrop: CGFloat {
        widePictureDropWhileRecording ?? measuredWideVideoPictureDrop
    }

    /// The picture's place (``VideoPictureFrame/pictureDrop(space:rowsHeight:lensButtonInset:)``): the
    /// same upright and held sideways, so it stays where it is when the iPhone is turned (the
    /// maintainer's decision of 2027-01-02).
    private var measuredWideVideoPictureDrop: CGFloat {
        VideoPictureFrame.pictureDrop(
            space: wideVideoSpaceAbovePicture - measuredWideVideoLensRowRise,
            rowsHeight: measuredWideVideoRowsHeightAbovePicture,
            lensButtonInset: max((wideVideoLensRowHeight - lensControlsHeight) / 2, 0))
    }

    /// The height the status's rows above the picture take as measured now
    /// (``VideoPictureFrame/heightOfRowsAbovePicture(heights:count:gap:)``).
    private var measuredWideVideoRowsHeightAbovePicture: CGFloat {
        VideoPictureFrame.heightOfRowsAbovePicture(
            heights: wideVideoRowHeights, count: measuredWideVideoRowsAbovePicture, gap: NopeSpace.xs)
    }

    /// How far the lens row is raised from the shutter row under a wide video's picture: kept
    /// for the length of a recording, so no control moves during one.
    private var wideVideoLensRowRise: CGFloat {
        wideLensRowRiseWhileRecording ?? measuredWideVideoLensRowRise
    }

    /// The lens row's share of the empty space, the same upright and held sideways
    /// (``VideoPictureFrame/lensRowRise(space:rowsHeight:lensButtonInset:shutterGap:)``).
    private var measuredWideVideoLensRowRise: CGFloat {
        let lensButtonInset = max((wideVideoLensRowHeight - lensControlsHeight) / 2, 0)
        return VideoPictureFrame.lensRowRise(
            space: wideVideoSpaceAbovePicture, rowsHeight: measuredWideVideoRowsHeightAbovePicture,
            lensButtonInset: lensButtonInset,
            shutterGap: lensButtonInset + max((wideVideoShutterRowHeight - shutterDiameter) / 2, 0))
    }

    /// How many of a wide video's status rows lie above the picture: the status first, then the
    /// sound meter's row (``VideoPictureFrame/rowsAbovePicture(heights:space:gap:margin:)``). Held
    /// sideways none: what lies on the picture turns upright there, and a row above it would not.
    /// Their space stays, so the picture keeps its place.
    private var wideVideoRowsAbovePicture: Int {
        rotation.isSideways ? 0 : wideRowsAboveWhileRecording ?? measuredWideVideoRowsAbovePicture
    }

    /// The heights of a wide video's status rows, from the top: the status at the tallest it has
    /// been, then the sound meter's row at its height during a recording.
    private var wideVideoRowHeights: [CGFloat] {
        let resting = wideMeterRowRestingHeight.height(at: dynamicTypeSize)
        let meterRowHeight = resting > 0
            ? max(wideMeterRowHeight.height(at: dynamicTypeSize), resting + wideMeterRowWrapAllowance) : 0
        // The meter's row stands closer under the status than the rows' gap, so it counts for less.
        let tightened = max(meterRowHeight - (NopeSpace.xs - wideVideoStatusRowGap), 0)
        return [wideStatusHeight.height(at: dynamicTypeSize), tightened]
    }

    /// The space between a wide video's status and the sound meter's row under it, in points:
    /// none. Each row's backing is 28 points in a 44 point row, so the pills are then 16 points
    /// apart, not 24 (the maintainer's request of 2026-12-30: "when there are 2 levels of these
    /// info pills have the rows be tighter"; 24 read from an iOS 27.2 Simulator picture). The
    /// rows' touch areas meet and don't overlap.
    private var wideVideoStatusRowGap: CGFloat { 0 }

    /// The rows the space above the picture holds: the status at the tallest it has been, the
    /// sound meter's row at its height during a recording, which is the tallest it has been or
    /// its height before one with a line more.
    private var measuredWideVideoRowsAbovePicture: Int {
        // Counted in the space without the shutter row's move, as the move itself counts them
        // (``measuredWideVideoShutterRowDrop``): a row that fits only in the space the move adds
        // stays on the picture, and the spacing stays even. With it above, open gate on a
        // 440 x 956 point iPhone stood 11, 12 and 19 points apart; without, 25 and 25 (iOS 27.2
        // Simulator).
        VideoPictureFrame.rowsAbovePicture(
            heights: wideVideoRowHeights,
            space: VideoPictureFrame.spaceAbovePicture(
                pictureHeight: wideVideoPictureSize.height, spaceHeight: size.height, lensRowHeight: wideVideoLensRowHeight,
                shutterRowHeight: wideVideoShutterRowHeight, lensRowUnderPicture: wideVideoLensRowLiesUnderPicture),
            gap: NopeSpace.xs, margin: NopeSpace.xs)
    }

    /// Whether the lens row lies under the wide video's picture, not on its end
    /// (``VideoPictureFrame/lensRowLiesUnderPicture(_:in:bottomInset:lensRowHeight:smallest:)``).
    private var wideVideoLensRowLiesUnderPicture: Bool {
        guard let dimensions = layoutVideoDimensions else { return false }
        return VideoPictureFrame.lensRowLiesUnderPicture(
            dimensions, in: size, bottomInset: bottomInset, lensRowHeight: wideVideoLensRowHeight, smallest: smallestShutterRowHeight)
    }

    /// The shutter row's height under a wide video's picture: its smallest height in Photo, or
    /// less where a picture as wide as the screen leaves less, down to the row of the smallest
    /// shutter (``VideoPictureFrame/shutterRowHeight(under:in:bottomInset:largest:smallest:)``).
    private var wideVideoShutterRowHeight: CGFloat {
        let largest = CameraLayout.shutterRowHeight
        guard let dimensions = layoutVideoDimensions else { return largest }
        return VideoPictureFrame.shutterRowHeight(
            under: dimensions, in: size, bottomInset: bottomInset, lensRowHeight: wideVideoLensRowHeight, largest: largest,
            smallest: smallestShutterRowHeight)
    }

    /// The shutter's diameter in the layout in use: smaller under a wide video's picture where the
    /// row is lower than in Photo (``VideoPictureFrame/shutterDiameter(rowHeight:largestRowHeight:fullDiameter:)``).
    private var shutterDiameter: CGFloat {
        guard fillsWidthWithVideo else { return ShutterButton.diameter }
        return VideoPictureFrame.shutterDiameter(
            rowHeight: wideVideoShutterRowHeight, largestRowHeight: CameraLayout.shutterRowHeight, fullDiameter: ShutterButton.diameter)
    }

    /// The lens row's height over a wide video's picture, in points: zero in clean view, where it
    /// is hidden.
    private var wideVideoRowsHeight: CGFloat {
        showsControls ? wideVideoLensRowHeight + wideVideoLensRowLift + wideVideoLensRowRise : 0
    }

    /// How far the lens row is lifted on the wide video's picture, in points
    /// (``VideoPictureFrame/lensRowLift(pictureHeight:spaceHeight:shutterRowHeight:shutterRowDrop:sideButton:lensRowInset:)``);
    /// zero where the row lies under the picture.
    private var wideVideoLensRowLift: CGFloat {
        guard !wideVideoLensRowLiesUnderPicture else { return 0 }
        return VideoPictureFrame.lensRowLift(
            pictureHeight: wideVideoPictureSize.height, spaceHeight: size.height, shutterRowHeight: wideVideoShutterRowHeight,
            shutterRowDrop: wideVideoShutterRowDrop, sideButton: NopeSize.quick,
            lensRowInset: (wideVideoLensRowHeight - lensControlsHeight) / 2, smallestGap: NopeSpace.xs)
    }

    /// How much further than its own 8 points the bottom stack, with the manual readouts lowest,
    /// is from the picture's lower edge as held sideways, on a wide video, in points
    /// (``VideoPictureFrame/bottomStackLift(lensButtonGap:overlayMargin:)``).
    private var wideVideoBottomStackLift: CGFloat {
        guard fillsWidthWithVideo else { return 0 }
        let lensRowInset = (wideVideoLensRowHeight - lensControlsHeight) / 2
        return VideoPictureFrame.bottomStackLift(
            lensButtonGap: wideVideoLensRowLiesUnderPicture ? 0 : lensRowInset + wideVideoLensRowLift - wideVideoShutterRowUnderPicture,
            overlayMargin: NopeSpace.xs)
    }

    /// How far under the wide video's picture the shutter row starts, in points.
    private var wideVideoShutterRowUnderPicture: CGFloat {
        max(size.height + wideVideoShutterRowDrop - wideVideoShutterRowHeight - wideVideoPictureSize.height, 0)
    }

    /// The lens row's margin at each side in the wide video's layout, in points: the row's usual one,
    /// or more where the picture is narrower than the screen and the row lies on it, so the row's
    /// end buttons are 8 points inside the picture and not beside it (seen on a 375 x 667 screen).
    private var wideVideoLensRowMargin: CGFloat {
        guard !wideVideoLensRowLiesUnderPicture else { return NopeSpace.m }
        return max(NopeSpace.m, (size.width - wideVideoPictureSize.width) / 2 + NopeSpace.xs)
    }

    /// 2026-12-29): the picture from the top of the space, as wide as the screen, with the lens row
    /// over its end and the shutter row under it, at its smallest height. The shutter is never on
    /// the picture: where the picture leaves the row too little of the space, the row is moved down
    /// into the upper half of the safe area's inset (``wideVideoShutterRowDrop``), and the picture
    /// is a little narrower where that isn't enough. The format, the pills, the sound meter and
    /// the format line are on the picture (``pictureArea(isColumn:)``), so there is no status line
    /// above it and no row for the format line. Each control keeps its own backing; no band is drawn behind the rows, so the
    /// picture shows between them.
    private var stackedWithWideVideo: some View {
        ZStack(alignment: .top) {
            pictureArea(isColumn: false)
                .frame(width: wideVideoPictureSize.width, height: wideVideoPictureSize.height)
                // The status's rows that the space above the picture holds, standing on the
                // picture's upper edge (a frame without height, as in the column layout).
                .overlay(alignment: .topLeading) {
                    if wideVideoRowsAbovePicture > 0 {
                        VStack(alignment: .leading, spacing: wideVideoStatusRowGap) {
                            wideVideoStatusRow
                            if wideVideoRowsAbovePicture > 1, showsVideoReadings { wideVideoMeterRow }
                        }
                        .padding(.horizontal, NopeSpace.xs)
                        .padding(.bottom, NopeSpace.xs)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(height: 0, alignment: .bottom)
                    }
                }
                // Down to the lens row where that lies under the picture, so the empty space is
                // above the picture, for its status, and not between the picture and the controls.
                .padding(.top, wideVideoPictureDrop)
                // A calm move when the iPhone is turned; none with Reduce Motion.
                .animation(reduceMotion ? nil : NopeMotion.panel, value: wideVideoPictureDrop)
                // The rows keep their places for a whole recording: at its start they still have
                // their heights from before, and a row that then wraps grows upwards above the
                // picture rather than going onto it.
                .onChange(of: model.video.state.isActive) { _, isActive in
                    wideShutterRowDropWhileRecording = isActive ? measuredWideVideoShutterRowDrop : nil
                    wideRowsAboveWhileRecording = isActive ? measuredWideVideoRowsAbovePicture : nil
                    widePictureDropWhileRecording = isActive ? measuredWideVideoPictureDrop : nil
                    wideLensRowRiseWhileRecording = isActive ? measuredWideVideoLensRowRise : nil
                }
            VStack(spacing: 0) {
                VStack(spacing: 0) {
                    // A spacer takes no touch, so a tap above the rows still reaches the picture.
                    Spacer(minLength: 0)
                    if isQuickMenuOpen {
                        // Covered by Q's panel, as in the photo area's layout.
                        Color.clear.frame(height: wideVideoRowsHeight)
                    } else if showsControls {
                        lensRow
                            // On the picture the buttons' fill follows Overlay Opacity (issue #446).
                            .environment(\.controlsLieOnPicture, !wideVideoLensRowLiesUnderPicture)
                            .drawsSkin()
                            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { lensControlsHeight = $0 }
                            .padding(.vertical, CameraLayout.lensRowInset)
                            .frame(minHeight: NopeSize.lensRow)
                            .padding(.bottom, wideVideoLensRowLift + wideVideoLensRowRise)
                            .padding(.horizontal, wideVideoLensRowMargin)
                    }
                }
                // Q's panel covers the lens row, never the shutter row.
                .overlay(alignment: .bottom) { quickMenu(rotation.isSideways ? .sideways : .stacked) }
                shutterRow(quickSize: NopeSize.quick)
                    .drawsSkin()
                    .frame(height: wideVideoShutterRowHeight)
                    .padding(.horizontal, shutterRowMargin(NopeSpace.xl))
            }
            // The rows keep their heights and go down together, the shutter row to under the picture.
            // The part below the safe area takes its touches because the camera's own view reaches
            // the screen's lower edge (`reachingLowerEdge(wrap:)`).
            .offset(y: wideVideoShutterRowDrop)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    /// The height of the lens row and the drive strip without the gap between them and the space
    /// the spare height adds above them, in points. The same in clean view, where they are hidden
    /// and their space is kept, so the shutter stays in place (the maintainer's decision of
    /// 2026-12-30): with nothing for them the shutter row took their height, and the shutter went
    /// up 52 points on a 402 point iPhone (filmed in the Simulator).
    /// Worked out from the measured controls and strip rather than from the stack that holds
    /// both, so neither feeds back into the spare height it comes from
    /// (docs/design/finish-1.0.md, 1.5).
    private var stackedRowsHeight: CGFloat {
        let lensRow = max(lensControlsHeight + 2 * CameraLayout.lensRowInset, NopeSize.lensRow)
        return lensRow + max(driveStripHeight, NopeSize.driveRow)
    }

    /// The spare height of the stacked layout (``CameraLayout/spareHeight(in:bandsHeight:)``).
    private var stackedSpareHeight: CGFloat {
        CameraLayout.spareHeight(in: stackedMiddleSpace, bandsHeight: stackedRowsHeight)
    }

    /// The gap between the lens row and the drive strip (``CameraLayout/rowGap(spareHeight:)``),
    /// kept in clean view.
    private var stackedRowGap: CGFloat {
        CameraLayout.rowGap(spareHeight: stackedSpareHeight)
    }

    /// The space the spare height adds between the picture and the lens row
    /// (``CameraLayout/lensRowTopGap(spareHeight:)``), kept in clean view.
    private var stackedLensRowTopGap: CGFloat {
        CameraLayout.lensRowTopGap(spareHeight: stackedSpareHeight)
    }

    /// The shutter row's height in the stacked layout, in points: its smallest height and the
    /// spare height the row gap and the space above the lens row leave.
    private var stackedShutterRowHeight: CGFloat {
        CameraLayout.shutterRowHeight + max(stackedSpareHeight - stackedRowGap - stackedLensRowTopGap, 0)
    }

    /// The space between the status line and the shutter row at its smallest height, in the
    /// stacked layout.
    private var stackedMiddleSpace: CGSize {
        CGSize(
            width: size.width,
            height: max(size.height + stackedShutterRowReach - statusLineHeight - CameraLayout.shutterRowHeight, 0))
    }

    /// How far the stacked layout's rows reach below the safe area, in points: the Home
    /// indicator's inset (``VideoPictureFrame/shutterRowCenteringReach(bottomInset:)``), as under a
    /// wide video. The inset is empty space under the shutter, so the rows share it: the lens row
    /// is further from the picture and the shutter lower (the maintainer's decision of 2026-12-30:
    /// "since there is dead space under the record button and the row with the lenses is tight
    /// against the frame, even out the space above and below the controls"). The part below the
    /// safe area takes its touches because the camera's own view reaches the screen's lower edge
    /// (`reachingLowerEdge(wrap:)`).
    private var stackedShutterRowReach: CGFloat {
        // The whole inset, as a wide video's row, so the shutter is as far from the screen's edge
        // as from the drive strip (the maintainer's decisions of 2026-12-30).
        VideoPictureFrame.shutterRowCenteringReach(bottomInset: bottomInset)
    }

    /// Whether the lens row and drive strip overlay the bottom of the picture in the stacked
    /// layout (``CameraLayout/bandsOverlayPicture(in:bandsHeight:)``).
    private var bandsOverlayPicture: Bool {
        CameraLayout.bandsOverlayPicture(in: stackedMiddleSpace, bandsHeight: stackedRowsHeight)
    }

    /// How far the lens row and drive strip reach up over the picture in the stacked layout, in
    /// points: zero when they are below it. While the iPhone is sideways, the turned status and
    /// bottom stack run along the picture's side edges and stop this far above its lower edge, so
    /// they never run under the rows (a 4.7-inch iPhone).
    private var rowsOverPicture: CGFloat {
        guard layout == .stacked else { return 0 }
        if fillsWidthWithVideo {
            return VideoPictureFrame.rowsOverPicture(
                pictureHeight: wideVideoPictureSize.height, spaceHeight: size.height + wideVideoShutterRowDrop,
                rowsHeight: wideVideoRowsHeight,
                shutterRowHeight: wideVideoShutterRowHeight)
        }
        return CameraLayout.rowsOverPicture(in: stackedMiddleSpace, bandsHeight: stackedRowsHeight)
    }

    /// The rows in a scroll view, with a shorter picture (accessibility text sizes).
    private var scrolling: some View {
        // The shutter row stays pinned below the scroll view, so the shutter is always in reach.
        VStack(spacing: 0) {
            // Q's list takes the scrolling content's place while it is open (BUILD-SPEC.md, 3.6).
            if showsControls, showsQuickMenu {
                QuickMenuList(context: context, isPresented: $showsQuickMenu, openSettings: openSettings)
                    // Q opened during a slow first start: the indicator shows the mark alone, so
                    // its words and plate never lie over Q's rows (LAUNCH-SCREEN.md, 13.2, part 3).
                    .preference(key: QuickMenuListIsOpen.self, value: true)
            } else {
                scrollingContent
                    // During the camera's first start everything that scrolls waits: laid out,
                    // not drawn, no touches, hidden from VoiceOver, so nothing is under the
                    // start indicator's plate. It fades in with the indicator's fade
                    // (docs/design/LAUNCH-SCREEN.md, 13.2, decision 9).
                    .opacity(showsStartIndicator ? 0 : 1)
                    .allowsHitTesting(!showsStartIndicator)
                    .accessibilityHidden(showsStartIndicator)
            }
            // The pinned row is drawn from the start, so the shutter and Q are in reach during a
            // slow start; its top edge tells the indicator how much room it has (13.2, decision 10).
            shutterRow(quickSize: NopeSize.scrollingRowButton)
                .drawsSkin()
                .padding(.horizontal, shutterRowMargin(NopeSpace.m))
                .padding(.vertical, NopeSpace.xs)
                .background {
                    GeometryReader { proxy in
                        Color.clear.preference(key: PinnedRowTop.self, value: proxy.frame(in: .global).minY)
                    }
                }
                .anchorPreference(key: ViewfinderFrame.self, value: .bounds) { ViewfinderAnchors(controls: .pinned($0)) }
        }
    }

    /// The mode card's place in the scrolling layout, for bringing it into view.
    private static let modeCardRow = "modeCardRow"

    /// Everything but the shutter row, scrolling.
    private var scrollingContent: some View {
        ScrollViewReader { proxy in
            ScrollView {
                scrollingStack
                    .coordinateSpace(NamedCoordinateSpace.cameraList)
                    .environment(\.cameraListOrigin, listOrigin)
                    .disabled(model.areControlsLocked)
                    // Hidden here too, inside the scroll view: hidden only outside it, the rows were
                    // still found by UI tests during the first start (LAUNCH-SCREEN.md, 13.2).
                    .accessibilityHidden(showsStartIndicator)
            }
            // A mode's row is far below its card, which came in out of view, above what the person
            // saw (issue #423). The shutter is outside the scroll view and stays where it is.
            .onChange(of: DriveWord.selected(mode: model.drive.mode, isAstroOn: model.astro.isOn, isBracketOn: model.isBracketOn)) {
                guard ModeCardState.comesIntoView(model, showsControls: showsControls, isVoiceOverOn: isVoiceOverOn) else { return }
                withAnimation(reduceMotion ? nil : NopeMotion.panel) { proxy.scrollTo(Self.modeCardRow) }
            }
        }
        .onGeometryChange(for: CGPoint.self) { $0.frame(in: NamedCoordinateSpace.camera).origin } action: {
            if $0.x.isRealChange(from: listOrigin.x) || $0.y.isRealChange(from: listOrigin.y) { listOrigin = $0 }
        }
        // While the controls are locked (``ControlsLockGate``) the rows inside are disabled, not the scroll
        // view: a disabled one passes no touch on to the Controls Locked pill inside it, so holding the
        // pill didn't unlock (measured on the iOS 27.2 Simulators, 2026-12-28; issue #22).
        .transformEnvironment(\.isEnabled) { if model.areControlsLocked { $0 = true } }
        .hardScrollEdges()
        .endsBelowNightStatus()
        // The viewfinder is drawn outside the scroll view (CameraScreen); this keeps it inside.
        .transformAnchorPreference(key: ViewfinderFrame.self, value: .bounds) { $0.clip = $1 }
    }

    /// The scrolling layout's parts, top to bottom (BUILD-SPEC.md, 3.12): format status, pills,
    /// warnings, the picture, the mode card, then Manual Controls, one row per lens, one row per
    /// drive mode, and the manual controls list when manual controls are on.
    private var scrollingStack: some View {
        VStack(alignment: .leading, spacing: NopeSpace.s) {
            // Each of the lines above the picture can be the first, under iPadOS's window buttons.
            formatChip
                .drawsSkin()
                .clearOfWindowButtons(windowButtons, cameraWidth: size.width)
            StatePillRow(pills: showsControls ? StatePills.current(context) : StatePills.cleanView(context))
                .drawsSkin()
                .clearOfWindowButtons(windowButtons, cameraWidth: size.width)
            // Above the picture, not over it, so the banner takes the height it needs and its
            // actions stay in the scrolling content (release-1.1-final.md, 3.5).
            warningsAndBanner
            // The session's message goes above the short picture here, not over it: at these
            // text sizes it is taller than the picture and overlapped the banner and the lens
            // buttons.
            SessionStatusView(status: model.sessionStatus)
                .environment(\.windowButtonsPlace, windowButtonsPlace)
            // Landscape in a wide window, where the preview turns with the interface.
            picture(isScrolling: true)
                .aspectRatio(CameraLayout.pictureAspectRatio(in: size), contentMode: .fit)
                .frame(height: CameraLayout.scrollingPictureHeight)
                .frame(maxWidth: .infinity)
            if LiveAidsPanel.isShown(model, settings) {
                LiveAidsPanel(model: model, settings: settings)
            }
            if !model.video.isOn { modeCards.id(Self.modeCardRow) }
            CameraHints(
                model: model, showsSteadyHint: $showsSteadyHint, showsFlickerHint: $showsFlickerHint,
                showsTooBrightHint: $showsTooBrightHint)
            if showsControls, showsExposureDial {
                AutoExposureDial(model: model) { showsExposureDial = false }
            }
            guideCard
            if showsControls {
                Group {
                    manualControlsButton(.row)
                    LensRows(lenses: lenses, selectedID: model.selectedLensID) { select($0) }
                    if model.video.offersModeButton {
                        CameraModeButton(model: model, presentation: .row)
                    }
                    if model.video.isOn {
                        // Its lines are centered, so it is too, in this leading stack.
                        VideoFormatLine(model: model)
                            .frame(maxWidth: .infinity)
                    } else {
                        driveStrip(.rows)
                    }
                    if model.manual.isEnabled {
                        ManualControlsList(model: model)
                        ManualToolsButton(openControl: $openControl, showsManualTools: $showsManualTools, showsName: true)
                    }
                }
                .drawsSkin()
            } else if showsVideoReadings {
                VideoFormatLine(model: model)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(NopeSpace.m)
    }

    /// The picture beside a trailing control column (iPad, the iPhone Duo's inner display,
    /// wide windows).
    private var column: some View {
        HStack(spacing: 0) {
            // One view in both of its sizes: as two branches, the picture that went away reported
            // its height last, and the rows were placed by a height that was no longer there (on
            // the turned open iPhone Duo they lay on the picture; seen in the Simulator).
            columnPicture
                // The frame fills the width it is given, so a picture narrower than that needs the
                // leading place in here too (seen on the closed iPhone Duo in the Simulator: a wide
                // video started 10 points from the screen's edge).
                .frame(
                    maxWidth: columnPictureLimit.width, maxHeight: columnPictureLimit.height,
                    alignment: columnPictureKeepsLeadingEdge ? .leading : .center)
            // As much black on the picture's far side as up to the controls, and above it as
            // under it.
            .offset(x: columnPictureShift, y: columnPictureDrop)
            // On an iPhone Duo (closed, open like a book, open and turned) the picture starts
            // at the screen's leading edge in Photo and in every video shape, so the black is
            // all on the controls' side (the maintainer's decisions of 2026-12-30: "move the
            // left edge of the frame to the very left side of the screen. keep this column
            // consistent", then the same for the other two).
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: columnPictureKeepsLeadingEdge ? .leading : .center)
            .onGeometryChange(for: CGSize.self) { $0.size } action: {
                if $0.isRealChange(from: columnAreaSize) { columnAreaSize = $0 }
            }
            // The picture keeps the safe area's height where the row reaches under it.
            .padding(.bottom, hasSideStrip ? bottomInset - columnPictureInsetReach : 0)
            // Q's panel opens beside the column, its bottom level with Q's while it fits above
            // Q's line; a taller one starts 8 points under the area's top and reaches down,
            // over the space the mode switch and the stack leave while Q is open, to 8 points
            // above the area's lower edge before it scrolls (design 23).
            // It moves with the column's buttons where they stand midway between the picture and
            // the screen's edge, or it lay on them (on the turned open iPhone Duo over 27 points
            // of the lens buttons and of Q; iOS 27.2 Simulator).
            .overlay { quickMenu(.column).offset(x: columnControlsOffset) }
            if hasSideStrip {
                // In the strip beside the safe area, under the system's clock: as wide as the
                // strip, so the picture keeps the whole safe area.
                controlColumn
                    .drawsSkin()
                    .frame(width: trailingInset)
                    .padding(.top, sideStripStatus.height)
                    // The buttons stand midway between the picture and the screen's edge.
                    .offset(x: columnControlsOffset)
            } else {
                controlColumn
                    .drawsSkin()
                    .offset(x: columnControlsOffset)
            }
        }
        // With a side strip the row reaches over it, to the screen's trailing edge, and the
        // column to the screen's lower edge: the Home indicator is in the middle of the screen's
        // width, not under the strip.
        .ignoresSafeArea(.container, edges: hasSideStrip ? [.trailing, .bottom] : [])
    }

    /// The column layout's picture with what lies beside it: in Video, where the space above
    /// and under the picture holds them, the status and the format line.
    private var columnPicture: some View {
        pictureArea(isColumn: true)
            .aspectRatio(columnPictureAspectRatio, contentMode: .fit)
            // Its own height, which a move of the picture doesn't change (``columnPictureHeight``).
            .onGeometryChange(for: CGFloat.self) { $0.size.height.rounded() } action: { columnPictureHeight = $0 }
            // In Video, where the space above and below the picture holds them, the status
            // with the sound meter is above the picture and the format line under it, 8
            // points from its edge, and nothing of them lies on it (the maintainer's
            // decision of 2026-12-29: an iPad held upright has the room).
            .overlay(alignment: .topLeading) {
                if columnStatusLiesOutside {
                    // A frame without height at the picture's edge, with the row standing
                    // on it: an alignment guide had no effect here (seen in the Simulator).
                    columnOuterStatus
                        .padding(.horizontal, NopeSpace.xs)
                        .padding(.bottom, columnOutsideGap)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(height: 0, alignment: .bottom)
                }
            }
            .overlay(alignment: .topTrailing) {
                // Nothing stands above this picture (an iPhone Duo open and turned, or closed
                // and held sideways): the app's name can.
                if !columnStatusLiesOutside {
                    bandMark(
                        margin: NopeSkinLayout.bandMarkMargin(
                            height: NopeSkinLayout.bandHeight(
                                space: columnSpaceBesidePicture + columnPictureDrop, inset: topInset, holdsStatusBar: offersPopovers)))
                        // Clear of the strip, which starts at the picture's edge on an iPhone Duo: the
                        // name's period touched it (closed, held sideways; iOS 27.2 Simulator). And clear
                        // of the system's time, which is wider than the column of the open one, turned.
                        .padding(
                            .trailing,
                            NopeSkinLayout.bandMarkInset(
                                touchesGrip: columnPictureKeepsLeadingEdge, spaceBesideClock: spaceBesideTurnedDuoClock))
                        .frame(height: 0, alignment: .bottom)
                }
            }
            .overlay(alignment: .bottomLeading) {
                // Beside Video's format line, which is centered under a picture much wider than it (iPad).
                bandMark(margin: markMarginUnderPicture)
                    .frame(height: 0, alignment: .top)
            }
            .overlay(alignment: .bottom) {
                if columnFormatLineLiesOutside, showsVideoReadings, !isQuickMenuOpen {
                    // The same at the lower edge, with the line hanging from it.
                    columnFormatLine
                        .padding(.top, columnOutsideGap)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(height: 0, alignment: .top)
                } else if columnDriveStripLiesOutside, showsControls, !isQuickMenuOpen, !isSeriesUnderWay {
                    // In Photo the drive strip hangs there the same way.
                    columnDriveStrip
                        .drawsSkin()
                        .padding(.top, columnOutsideGap)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(height: 0, alignment: .top)
                }
            }
    }

    /// The space between the picture and the screen's edge on the open iPhone Duo, turned, in points, whose
    /// clock stands beside the band above the picture; `nil` in every other layout. Worked out from the
    /// picture's own height, as its place is (``columnPictureHeight``).
    private var spaceBesideTurnedDuoClock: CGFloat? {
        isTurnedDuoColumn ? size.width - columnPictureHeight * columnPictureAspectRatio : nil
    }

    /// The space above and under the app's name beside Video's format line, in points, or `nil` where the
    /// name isn't there: only under a picture much wider than the line, which is centered (iPad).
    private var markMarginUnderPicture: CGFloat? {
        guard columnFormatLineLiesOutside, offersPopovers, showsControls else { return nil }
        return NopeSkinLayout.bandMarkMargin(height: columnSpaceBesidePicture - columnPictureDrop)
    }

    /// The app's name etched in the middle of a band of the camera's body above or under the picture, or
    /// nothing where the band is too low for it (issue #449).
    ///
    /// - Parameter margin: The space above and under it, in points, or `nil` where it has no room.
    @ViewBuilder private func bandMark(margin: CGFloat?) -> some View {
        if let margin {
            SkinMarkSlot(width: NopeSkinLayout.bandMarkWidth)
                .frame(width: NopeSkinLayout.bandMarkWidth + NopeSpace.l)
                .padding(.vertical, margin)
                .fixedSize()
                .drawsSkin()
        }
    }

    /// The column layout's status on the picture: the format with the pills, and in Video the
    /// sound meter under it.
    private var columnStatus: some View {
        VStack(alignment: .leading, spacing: NopeSpace.xs) {
            // The format is a button until a recording starts, with a target of 44
            // points; its row keeps that height, so nothing moves then.
            Group {
                // Beside a side strip the picture is narrow: the status line's own row, which
                // wraps, as on a wide video. Side by side, the format ran 10 points past the
                // video while recording (iPhone Duo Simulator, closed).
                if hasStripColumn, model.video.isOn { wideVideoStatus } else { pictureStatus }
            }
            .clearOfWindowButtons(windowButtons, cameraWidth: size.width)
            .frame(minHeight: showsVideoReadings ? NopeSize.minTarget : nil)
            if showsVideoReadings { soundStatus.clearOfWindowButtons(windowButtons, cameraWidth: size.width) }
        }
        // Kept from before Q's panel opened: what the panel covers may change the status.
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
            if !isQuickMenuOpen, height.isRealChange(from: columnPictureStatusHeight) { columnPictureStatusHeight = height }
        }
    }

    /// Video's status above the picture in the column layout: one row, the format with the sound
    /// meter beside it and the pills at the other end, so it needs little height. Its height is
    /// measured here and kept while it is on the picture, for this text size only: at another
    /// one the row is tried above the picture again.
    private var columnOuterStatus: some View {
        LeadingTrailingRowLayout(spacing: NopeSpace.xs) {
            HStack(spacing: NopeSpace.xs) {
                formatChip
                // Beside a side strip in a narrow window the row is only as wide as the picture:
                // with REC, the format and the meter it ran past it, under the front camera
                // (closed iPhone Duo, open gate). There the meter is on the picture in every
                // state, so it never changes place (``columnMeterOnPicture``).
                if showsVideoReadings, !columnRowLacksRoomForMeter { soundStatus }
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { columnStatusLeadingWidth = $0 }
            pillsAndDriveMode
        }
        .background {
            // The app's name etched in the free end of the row (issue #449); behind it, so nothing moves.
            // One name a screen: none here where it stands under the picture.
            if shownPills.isEmpty, markMarginUnderPicture == nil {
                SkinMarkSlot(width: NopeSkinLayout.columnMarkWidth)
                    .padding(.leading, columnStatusLeadingWidth)
            }
        }
        .drawsSkin()
        .clearOfWindowButtons(windowButtons, cameraWidth: size.width)
        .frame(minHeight: showsControls || showsVideoReadings ? NopeSize.minTarget : nil)
        .measuresHeight(at: laidOutTextSize ?? dynamicTypeSize) { height, textSize in
            columnStatusHeight.set(height, at: textSize)
            if model.video.isOn { columnRoomHeight.raise(to: height.rounded(.up), at: textSize) }
        }
    }

    /// Whether the sound meter is on the picture while the rest of Video's status lies above it:
    /// beside a side strip in a window of compact width, where the row above the picture has no
    /// room for it with REC and the format (the closed iPhone Duo, 362 points). The open one has
    /// a side strip too, and a row more than twice as wide, so its meter stays in the row.
    private var columnMeterOnPicture: Bool {
        columnRowLacksRoomForMeter && showsVideoReadings
    }

    /// Whether the column layout's picture starts at the screen's leading edge and is not
    /// centered beside the controls: on an iPhone Duo, closed, open like a book and open and
    /// turned (the maintainer's decisions of 2026-12-30). An iPad's picture stays centered in the
    /// space beside its column.
    private var columnPictureKeepsLeadingEdge: Bool { hasSideStrip || !offersPopovers }

    /// Whether the column is arranged as a side strip's: one run of evenly spaced controls, the
    /// picture with all the space beside it and its status and rows on it. In a side strip (the
    /// iPhone Duo closed, and open like a book), and on the open iPhone Duo, turned, which has
    /// no strip beside its safe area but nearly the closed display's shape (the maintainer's
    /// decision of 2026-12-30, of the turned pose's pictures under the closed one's: "can this
    /// bottom row just match the top row?"). There the column is as wide as a strip
    /// (``CameraLayout/sideStripWidth``) and stands inside the safe area, under the clock's band.
    private var hasStripColumn: Bool { hasSideStrip || isTurnedDuoColumn }

    /// Whether the column's controls are spaced and sized as a side strip's: in one
    /// (``hasStripColumn``), and in a low iPad window, whose column has too little height for the
    /// controls at their usual sizes (``CameraLayout/columnHoldsControls(columnHeight:lensCount:hasPause:)``).
    /// The picture and its rows stay as in any iPad window.
    private var spacesColumnAsStrip: Bool {
        hasStripColumn
            || !CameraLayout.columnHoldsControls(
                columnHeight: offeredHeight, lensCount: LensButtons.isShown(shownLenses) ? shownLenses.count : 0,
                hasPause: showsPauseButton)
    }

    /// Whether this is the column of the open iPhone Duo, turned: no side strip, and no popovers.
    private var isTurnedDuoColumn: Bool { layout == .column && !hasSideStrip && !offersPopovers }

    /// Whether Q's panel in the column layout starts under the warnings and banners on the picture:
    /// while there are any on the closed iPhone Duo held upright, whose panel is nearly as wide as
    /// the picture and lay on them ("Battery Low"; iOS 27.2 Simulator). Elsewhere they have room
    /// beside the panel.
    private var keepsNoticesOverPanel: Bool {
        layout == .column && hasSideStrip && horizontalSizeClass == .compact && !rotation.isSideways && noticesReach > 0
    }

    /// Whether the row above the column layout's picture is too narrow for the sound meter.
    private var columnRowLacksRoomForMeter: Bool {
        hasSideStrip && horizontalSizeClass == .compact
    }

    /// The column layout's format line in Video: size, frame rate and time left. Its height is
    /// measured where it is shown, on the picture or under it; it is the same in both.
    private var columnFormatLine: some View {
        VideoFormatLine(model: model, isOnPicture: true)
            .measuresHeight(at: laidOutTextSize ?? dynamicTypeSize) { height, textSize in
                columnFormatLineHeight.set(height, at: textSize)
                columnRoomHeight.raise(to: height.rounded(.up), at: textSize)
            }
    }

    /// The space above the picture in the column layout, and the same under it, in points: the
    /// picture is centered in the camera's height. Zero before the picture is measured.
    private var columnSpaceBesidePicture: CGFloat {
        // In Photo as in Video, on every device with this layout (the maintainer's requests of
        // 2026-12-30: the iPhone Duo closed and open, then "similar opportunities in other layouts").
        guard layout == .column, columnPictureHeight > 0 else { return 0 }
        return max((size.height - columnPictureHeight) / 2, 0)
    }

    /// The room kept above and under a video's picture in the column layout for its status and
    /// its format line, in points: the taller of the two, with 8 points to the picture and 4 to
    /// the edge of the space. Zero before they are measured, and where the iPhone is held
    /// sideways on a screen that doesn't turn, where they are on the picture.
    private var columnStatusRoom: CGFloat {
        let room = columnRoomHeight.height(at: dynamicTypeSize)
        guard room > 0, !rotation.isSideways else { return 0 }
        return room + NopeSpace.xs + NopeSpace.xxs
    }

    /// The largest size the picture may have beside the column: all the space beside a side
    /// strip, and else what ``VideoPictureFrame/columnPictureLimit(area:photoRatio:room:takesWholeSpace:)``
    /// gives it. A video with all the space has its own shape in it, less the room its status
    /// needs above it and its format line under it, so both stay off the picture (the
    /// maintainer's request of 2026-12-30: "there is room for the frame to be bigger", of a 16:9
    /// video upright on the open iPhone Duo). Where that room would make
    /// the picture smaller it has none, and both lie on the picture (``columnVideoRoom``).
    private var columnPictureLimit: CGSize {
        guard !hasStripColumn else { return CGSize(width: CGFloat.infinity, height: .infinity) }
        return VideoPictureFrame.columnPictureLimit(
            area: columnAreaSize, photoRatio: CameraLayout.pictureAspectRatio(in: size), room: columnVideoRoom,
            takesWholeSpace: columnVideoTakesWholeSpace)
    }

    /// The room a video's picture keeps above and under itself for its status and its format line
    /// (``columnStatusRoom``), or none where that would make the picture smaller: a video as tall
    /// as the space has the whole height, and they lie on it
    /// (``VideoPictureFrame/columnVideoRoom(area:videoRatio:room:)``; the maintainer's decision of
    /// 2027-01-02, of a 16:9 video on an iPad held upright).
    private var columnVideoRoom: CGFloat {
        VideoPictureFrame.columnVideoRoom(area: columnAreaSize, videoRatio: columnPictureAspectRatio, room: columnStatusRoom)
    }

    /// Whether a video has all the space beside the column, with room above and under it for
    /// its status and format line: in Video without a side strip, where the picture is then no
    /// smaller than fitted in a photo's area
    /// (``VideoPictureFrame/columnVideoTakesWholeSpace(area:photoRatio:videoRatio:room:)``).
    private var columnVideoTakesWholeSpace: Bool {
        model.video.isOn && VideoPictureFrame.columnVideoTakesWholeSpace(
            area: columnAreaSize, photoRatio: CameraLayout.pictureAspectRatio(in: size), videoRatio: columnPictureAspectRatio,
            room: columnVideoRoom)
    }

    /// How far the column layout's picture is moved down (or, negative, up), in points, toward
    /// the middle of the screen's height: the safe area's insets are black the eye adds above
    /// and under the picture, and they differ (the Home indicator under a side strip's picture;
    /// the clock's band above the open iPhone Duo's, turned: 138 points above and 90 under,
    /// measured in the Simulator). The maintainer's decisions of 2026-12-30: "the frame should
    /// be vertically centered in the dead space around it", and "don't do it at the cost of a
    /// smaller frame". The picture keeps its size, so it moves only as far as the space on that
    /// side reaches, less what stands there (the status above; the format line or the drive
    /// strip under): a picture as tall as the space stays where it is.
    ///
    /// Whole points, from the picture's own height and the insets, so the move never feeds the
    /// values it is worked out from.
    private var columnPictureDrop: CGFloat {
        guard layout == .column, columnPictureHeight > 0 else { return 0 }
        // A video with the screen's whole height has no space to move in.
        guard columnPictureInsetReach == 0 else { return 0 }
        let outside = columnOutsideHeight + columnOutsideGap
        if bottomInset >= topInset {
            // Beside a side strip the picture may go down into the Home indicator's inset, so a
            // picture as tall as the safe area is centered in the screen's height too (the
            // maintainer's decision of 2026-12-30, of the closed iPhone Duo: "vertically center
            // the frame"). Half the difference of the insets ends above the indicator.
            let reach = hasSideStrip ? bottomInset : 0
            return VideoPictureFrame.centeringShift(
                larger: bottomInset, smaller: topInset, limit: columnSpaceBesidePicture + reach - (columnHasRoomOutside ? outside : 0)
            ).rounded(.down)
        }
        // The status above the picture stays inside the safe area: in the clock's band its
        // button took no touches above the safe area's edge (the open iPhone Duo, turned; iOS
        // 27.2 Simulator, 2026-12-30), so there the picture is as near the middle of the
        // screen's height as its status allows (the maintainer, 2026-12-30: "do the best you
        // can but don't force it").
        return -VideoPictureFrame.centeringShift(
            larger: topInset, smaller: bottomInset, limit: columnSpaceBesidePicture - (columnHasRoomOutside ? outside : 0)
        ).rounded(.down)
    }

    /// How far a video's picture reaches into the Home indicator's inset, in points: beside a side
    /// strip in a window of compact width (the closed iPhone Duo), where the video is as tall as
    /// the safe area (``VideoPictureFrame/stripVideoReach(areaWidth:safeHeight:videoRatio:bottomInset:)``;
    /// the maintainer's decision of 2027-01-02). From the space's width and the camera's height,
    /// which the reach doesn't change. What stands at the picture's lower edge stays above the inset.
    private var columnPictureInsetReach: CGFloat {
        guard layout == .column, hasSideStrip, horizontalSizeClass == .compact, model.video.isOn else { return 0 }
        return VideoPictureFrame.stripVideoReach(
            areaWidth: columnAreaSize.width, safeHeight: size.height, videoRatio: columnPictureAspectRatio, bottomInset: bottomInset)
    }

    /// The gap between the picture and Video's status beside it
    /// (``VideoPictureFrame/gapOutsidePicture(height:space:largest:)``): 8 points, or in a
    /// tighter space half of what is left, at least 4, the same toward the picture and the edge.
    private var columnOutsideGap: CGFloat {
        VideoPictureFrame.gapOutsidePicture(
            height: columnOutsideHeight, space: columnSpaceBesidePicture, largest: NopeSpace.xs)
    }

    /// The column layout's picture, width to height: a photo's shape as the space lies
    /// (``CameraLayout/pictureAspectRatio(in:)``), or in Video the video's own shape, lying the
    /// same way. With the controls in a side strip the video then fills the space beside the
    /// strip; otherwise it is fitted in the photo's area.
    private var columnPictureAspectRatio: CGFloat {
        let photo = CameraLayout.pictureAspectRatio(in: size)
        guard model.video.isOn, let ratio = VideoPictureFrame.longToShortRatio(layoutVideoDimensions) else { return photo }
        return photo > 1 ? ratio : 1 / ratio
    }

    /// Whether Video's status lies above the picture and its format line under it in the column
    /// layout (``VideoPictureFrame/liesOutsidePicture(height:space:margin:)``): both or neither,
    /// by the taller of the two.
    private var columnStatusLiesOutside: Bool { columnHasRoomOutside && !rotation.isSideways }

    /// Whether the space beside the column layout's picture holds its status and the row under it,
    /// however the iPhone is held: the picture's place follows from this, so it stays where it is
    /// when a closed iPhone Duo is turned (the maintainer's decision of 2027-01-02).
    private var columnHasRoomOutside: Bool {
        // On the open iPhone Duo, turned, the status and the rows are on the picture, as on the
        // closed one (``hasStripColumn``).
        !isTurnedDuoColumn && VideoPictureFrame.liesOutsidePicture(
            // The rows' visible backing is 28 points in a 44 point target (measured), so with 2
            // points beside the target it has 10 on each side. 51.7 points hold it on the open
            // iPhone Duo, turned.
            height: columnOutsideHeight, space: columnSpaceBesidePicture, margin: NopeSpace.xxs)
    }

    /// Whether Video's format line lies under the picture in the column layout: where the status
    /// lies above it.
    private var columnFormatLineLiesOutside: Bool { model.video.isOn && columnStatusLiesOutside }

    /// Whether Photo's drive strip lies under the picture in the column layout: where the status
    /// lies above the picture.
    private var columnDriveStripLiesOutside: Bool { !model.video.isOn && columnStatusLiesOutside }

    /// The taller of the status above the picture and what lies under it: Video's format line, or
    /// Photo's drive strip (``VideoPictureFrame/outsideRowHeight(above:under:)``).
    private var columnOutsideHeight: CGFloat {
        VideoPictureFrame.outsideRowHeight(
            above: columnStatusHeight.height(at: dynamicTypeSize),
            under: model.video.isOn ? columnFormatLineHeight.height(at: dynamicTypeSize) : columnDriveStripHeight)
    }

    /// The column layout's drive strip in Photo, measured where it is shown: on the picture or
    /// under it.
    private var columnDriveStrip: some View {
        driveStrip(.backedWords)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: {
                if $0.isRealChange(from: columnDriveStripHeight) { columnDriveStripHeight = $0 }
            }
    }

    /// The trailing column (BUILD-SPEC.md, 3.11): Settings, the lenses and Manual Controls at the
    /// top; Q, the shutter and the last photo centered on the shutter; Switch Camera at the
    /// bottom. The top part scrolls if the text is too large to fit, and stops above Q: the two
    /// halves around the shutter share the height equally, so the shutter stays centered and
    /// nothing scrolls under it, even in a short window such as the unfolded inner display of an
    /// iPhone Duo held like a book.
    ///
    /// Q and Last Photo are 16 points from the shutter in a column at least 644 points tall, 8 in
    /// a shorter one (``CameraLayout/columnShutterGap(columnHeight:)``, issue #116). On the iPhone
    /// Duo's inner display held like a book (635 points inside the safe area) the lenses and Manual
    /// Controls then have 143.5 points and need 140, so all of them show without scrolling at the
    /// default text size. In a lower window, as an iPad's can be, the shutter stands lower than the
    /// middle by what they lack, as far as the controls under it leave room (``columnUpperHeight``).
    private var controlColumn: some View {
        VStack(spacing: spacesColumnAsStrip ? sideStripGap : CameraLayout.columnShutterGap(columnHeight: size.height)) {
            VStack(spacing: columnGap) {
                if showsControls {
                    SettingsButton(isHiddenForQuickMenu: isQuickMenuOpen, action: openSettings)
                        .excludedFromCleanViewSwipe(in: swipeEdges)
                    ScrollView {
                        columnLenses
                        // What a side strip's even spacing, and a low column, count above the shutter.
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: {
                            if $0 > 0, $0.isRealChange(from: columnLensesHeight) { columnLensesHeight = $0 }
                        }
                    }
                    .scrollBounceBehavior(.basedOnSize)
                    // The scroll view takes the free height itself: a spacer here would only take
                    // 8 points more from it.
                    // In a side strip Q is 44 points, for the strip's height.
                    quickButton(size: spacesColumnAsStrip ? NopeSize.minTarget : NopeSize.quick)
                }
            }
            // In a low window the part above the shutter is the taller one, so that Manual Controls
            // isn't cut off.
            .frame(minHeight: columnUpperHeight, maxHeight: .infinity, alignment: .top)
            shutter
                // Smaller in a side strip, drawn to scale in a frame of that size, as under a
                // wide video's picture.
                .scaleEffect(columnShutterDiameter / ShutterButton.diameter)
                .frame(width: columnShutterDiameter, height: columnShutterDiameter)
            VStack(spacing: columnGap) {
                if showsPauseButton, !spacesColumnAsStrip {
                    // As far from Pause to Last Photo as from the shutter to Pause (16 and 8
                    // points on an 11-inch iPad before; the maintainer's request of 2026-12-30:
                    // the spacing "proportional").
                    VStack(spacing: CameraLayout.columnShutterGap(columnHeight: size.height)) {
                        pauseButton
                        thumbnailOrShowControls
                    }
                } else {
                    pauseButton
                    thumbnailOrShowControls
                }
                // In a side strip the lower part takes only its own height, so the upper part has
                // the rest and the shutter is low, within the thumb's reach.
                if !spacesColumnAsStrip { Spacer(minLength: 0) }
                if showsControls, model.video.offersModeButton, showsColumnModeButtons {
                    CameraModeButton(model: model)
                        .excludedFromCleanViewSwipe(in: swipeEdges)
                }
                if showsControls, showsColumnModeButtons, let flip = flipTarget {
                    CameraFlipButton(isFrontInUse: isFrontInUse) { select(flip) }
                        .excludedFromCleanViewSwipe(in: swipeEdges)
                }
            }
            // In a side strip this part keeps one height in every state of a mode, so the shutter
            // stays where it is when a recording starts and when the controls hide. Video with a
            // pause has one button more than Photo, so the shutter is higher there.
            .frame(
                maxHeight: spacesColumnAsStrip ? sideStripLowerHeight : .infinity,
                alignment: spacesColumnAsStrip ? .top : .bottom)
            .frame(height: spacesColumnAsStrip ? sideStripLowerHeight : nil, alignment: .top)
        }
        // In a side strip the column is as wide as the strip, with no margin of its own, and
        // starts right under the clock's 8 points: at 16 points above and below, the lenses and
        // Manual Controls had 60 points of the 140 they need (iPhone Duo Simulator, closed).
        .frame(minWidth: hasStripColumn ? nil : NopeSize.column)
        // On the open iPhone Duo, turned, the column is as wide as the closed one's strip, and the
        // picture has the 36 points more (``CameraLayout/sideStripWidth``).
        .frame(width: isTurnedDuoColumn ? CameraLayout.sideStripWidth : nil)
        .padding(.top, spacesColumnAsStrip ? 0 : NopeSpace.m)
        .padding(.bottom, spacesColumnAsStrip ? sideStripGap : NopeSpace.m)
        .padding(.horizontal, hasStripColumn ? 0 : NopeSpace.xs)
        // At a start in clean view the lenses and Manual Controls were never shown. Laid out once, not
        // drawn, they give the strip its spaces, so the shutter is where it is with the controls: on the
        // open iPhone Duo, turned, it was 200 points lower, and moved when they came.
        .background {
            if !showsControls, columnLensesHeight == 0 {
                columnLenses
                    .fixedSize()
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: {
                        if $0.isRealChange(from: columnLensesHeight) { columnLensesHeight = $0 }
                    }
                    .hidden()
                    .accessibilityHidden(true)
            }
        }
        // A side strip shares its free height between its controls (``sideStripGap``).
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: {
            if $0.isRealChange(from: sideStripHeight) { sideStripHeight = $0 }
        }
        // The column takes the width its controls need at the current text size, at least
        // NopeSize.column; the picture gets the rest.
        .fixedSize(horizontal: true, vertical: false)
    }

    /// The lenses above Manual Controls in the column.
    private var columnLenses: some View {
        VStack(spacing: spacesColumnAsStrip ? sideStripLensesGap : columnGap) {
            // No place on a device with one rear lens: Manual Controls then follows Settings
            // (docs/design/one-rear-lens.md).
            if LensButtons.isShown(shownLenses) {
                LensButtons(lenses: shownLenses, selectedID: shownLensID, isVertical: true) { select($0) }
                    .excludedFromCleanViewSwipe(in: swipeEdges)
            }
            // The letter in every column, as on an iPhone held sideways (the maintainer's decision of
            // 2026-12-31): the word was wider than every other button and nearly touched the picture and
            // the screen's edge, and it didn't fit a side strip at all.
            manualControlsButton(.letter)
        }
    }

    // MARK: - Rows

    /// The status line of the stacked layout: format status leading, pills trailing. While the
    /// iPhone is on its side its content moves onto the picture's upper edge, and the line
    /// stays as a margin of the same height, hidden, so the picture doesn't move. (An empty
    /// `Color.clear` there took a share of the free height: the picture moved down 41 points on
    /// a 440 × 956 point iPhone, leaving the shutter 6 points below the drive strip, and on a
    /// 4.7-inch iPhone the picture shrank to 210 × 279 points.)
    @ViewBuilder private var statusLine: some View {
        if rotation.isSideways {
            statusLineContent
                .hidden()
                .accessibilityHidden(true)
                .overlay {
                    // The app's name stays in the camera's body where it is with the iPhone upright
                    // (issue #449). The pills are on the picture now, so the whole row is free.
                    if !model.video.isOn {
                        SkinMarkSlot(width: NopeSkinLayout.lineMarkWidth)
                            .padding(.trailing, NopeSkinLayout.lineMarkInset)
                    }
                }
        } else {
            statusLineContent
                .clearOfWindowButtons(windowButtons, cameraWidth: size.width)
        }
    }

    /// The status line's content: format status leading, pills trailing.
    @ViewBuilder private var statusLineContent: some View {
        let pills = showsControls ? StatePills.current(context) : StatePills.cleanView(context)
        if model.video.isOn {
            VideoStatusRow(
                format: showsControls ? model.video.plan?.format : nil, styleName: shownStyleName,
                isRecording: model.video.state.isActive, pills: pills
            ) {
                recordingStatus
            }
        } else {
            HStack(spacing: NopeSpace.xs) {
                formatChip
                if pills.isEmpty {
                    // The free space, as the spacer; on the camera's body with the app's name in it.
                    SkinMarkSlot(width: NopeSkinLayout.lineMarkWidth)
                        .layoutPriority(-1)
                } else {
                    Spacer(minLength: 0)
                }
                StatePillRow(pills: pills)
            }
        }
    }

    /// The format status; in clean view only its warning, the "Processed" marker, stays. When the
    /// person turns the marker off in Settings (issue #80) it names the processed file instead,
    /// and VoiceOver still says it is processed (``FormatChip``).
    ///
    /// In Video its place shows the recording's clock
    /// (``RecordingStatusView``), then the format's name and the LUT's (``VideoFormatStatus``), which hide
    /// with the controls. At accessibility text sizes the two are under each other.
    @ViewBuilder private var formatChip: some View {
        if model.video.isOn {
            let layout =
                dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: NopeSpace.xs)) : AnyLayout(HStackLayout(spacing: NopeSpace.xs))
            layout {
                recordingStatus
                    .fixedSize(horizontal: !dynamicTypeSize.isAccessibilitySize, vertical: false)
                if showsControls, model.video.isOn, let plan = model.video.plan {
                    VideoFormatStatus(format: plan.format, styleName: shownStyleName, isRecording: model.video.state.isActive)
                }
            }
        } else if let format = model.captureFormat,
            FormatChip.isShown(for: format, showsControls: showsControls, showsProcessedMarker: settings.showsProcessedMarker)
        {
            FormatChip(
                format: format, savedFormats: settings.selectedFormats(deviceSupportsBayerRAW: format.isBayerRAW),
                showsProcessedMarker: settings.showsProcessedMarker, styleName: shownStyleName,
                // In clean view only the Processed marker stays. While a warning says that photos go
                // to Photos instead, there is no drive here (`storageWarningDrive`).
                drive: showsControls ? model.storageWarningDrive : nil, isSaving: model.pendingPhoto?.phase == .saving
            ) {
                showsFormats = true
            }
        }
    }

    /// The recording's clock.
    private var recordingStatus: some View {
        RecordingStatusView(
            state: model.video.state,
            // A time-lapse's timecode counts the file's frames, not the time that passes.
            timecode: model.video.settings.showsTimecode && model.video.plan?.timeLapse == nil
                ? model.video.details?.timecode : nil)
    }

    /// The lens row and the drive strip of the stacked layout, with the space the spare height
    /// gives above the lens row (``CameraLayout/lensRowTopGap(spareHeight:)``) and the gap it
    /// gives between the two (``CameraLayout/rowGap(spareHeight:)``); nothing in clean view.
    ///
    /// The lens controls are always at least 8 points from the drive strip's targets
    /// (``NopeSize/targetGap``): where the spare height gives less than 2 points, as where the
    /// rows overlay the picture, the controls move up by what is missing
    /// (``CameraLayout/lensRowLift(rowGap:)``) and the rows keep their height.
    @ViewBuilder private var rows: some View {
        if showsControls {
            let lift = CameraLayout.lensRowLift(rowGap: stackedRowGap)
            // Only a screen with 24 spare points or more has this space, and such a screen has no lift.
            let topGap = stackedLensRowTopGap
            VStack(spacing: 0) {
                lensRow
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { lensControlsHeight = $0 }
                    // The lens row's controls keep the design's gap from the picture above and the
                    // drive strip below (CameraLayout.lensRowInset) even when they grow taller
                    // than the row, rather than reaching its edges.
                    .padding(.top, CameraLayout.lensRowInset - lift + topGap)
                    .padding(.bottom, CameraLayout.lensRowInset)
                    .frame(minHeight: NopeSize.lensRow - lift + topGap)
                    .padding(.horizontal, NopeSpace.m)
                    // The gap from the spare height, and the 2 points the lift took from above.
                    .padding(.bottom, stackedRowGap + lift)
                driveStripOrFormatLine
                    .frame(maxWidth: .infinity, minHeight: NopeSize.driveRow)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { driveStripHeight = $0 }
                    .padding(.horizontal, NopeSpace.m)
            }
        }
    }

    /// The drive strip, or in Video the format line in its place. While the iPhone is on its side
    /// the line is on the picture, beside the sound meter (``SidewaysVideoBottomRow``; issue #425). Its
    /// row stays empty then and keeps its height, so nothing moves when the iPhone is turned.
    @ViewBuilder private var driveStripOrFormatLine: some View {
        if !model.video.isOn {
            driveStrip(rotation.isSideways ? .symbols : .words)
        } else if showsMeterInBottomStack {
            Color.clear.frame(height: 1)
        } else {
            VideoFormatLine(model: model)
        }
    }

    /// Manual Controls at the leading end, the lens group centered over the shutter, Switch
    /// Camera at the trailing end. When the words don't fit, as with larger text, Manual Controls
    /// shows its letter instead (A or M), as it does sideways.
    ///
    /// While the camera offers Photo and Video, the Photo and Video button ends the row (decision
    /// V27), and Manual Controls shows its word only where the row stays uncrowded with it, as on
    /// the widest iPhones (``VideoLensRow/widthForWord(manual:lenses:flip:mode:)``; the
    /// maintainer's decision of 2026-12-29, which replaces V28's letter on every screen).
    @ViewBuilder private var lensRow: some View {
        if model.video.offersModeButton {
            ViewThatFits(in: .horizontal) {
                if !rotation.isSideways {
                    videoLensRow(manualPresentation: .capsule)
                }
                videoLensRow(manualPresentation: .letter)
            }
        } else {
            ViewThatFits(in: .horizontal) {
                if !rotation.isSideways {
                    lensRow(manualPresentation: .capsule)
                }
                lensRow(manualPresentation: .letter)
            }
        }
    }

    /// The lens buttons of the lens row, or a view with no size on a device with one rear lens
    /// (``LensGroupContent``), so the row's layout always has the same number of parts: the row
    /// keeps its height, and Manual Controls and Switch Camera their ends
    /// (docs/design/one-rear-lens.md).
    @ViewBuilder private var lensButtons: some View {
        if LensButtons.isShown(shownLenses) {
            LensButtons(lenses: shownLenses, selectedID: shownLensID) { select($0) }
                .excludedFromCleanViewSwipe(in: swipeEdges)
        } else {
            Color.clear.frame(width: 0, height: 0)
        }
    }

    /// The lenses the lens group shows (``LensButtons/shown(_:selected:)``).
    private var shownLenses: [Lens] {
        LensButtons.shown(lenses, selected: model.selectedLens)
    }

    /// Switch Camera in the lens row, or a view with no size on a device without it, so the row's
    /// layout always has the same number of parts.
    @ViewBuilder private var flipButtonOrNothing: some View {
        if let flip = flipTarget {
            CameraFlipButton(isFrontInUse: isFrontInUse) { select(flip) }
                .uprightUnit()
                .excludedFromCleanViewSwipe(in: swipeEdges)
        } else {
            Color.clear.frame(width: 0, height: 0)
        }
    }

    /// The lens row with the Photo and Video button, with Manual Controls drawn one way.
    ///
    /// - Parameter manualPresentation: How Manual Controls is drawn.
    private func videoLensRow(manualPresentation: ManualControlsButton.Presentation) -> some View {
        VideoLensRowLayout {
            manualControlsButton(manualPresentation)
            lensButtons
            flipButtonOrNothing
            CameraModeButton(model: model)
                .uprightUnit()
                .excludedFromCleanViewSwipe(in: swipeEdges)
            if manualPresentation == .capsule {
                ManualControlsButton.wordRoom
            }
        }
    }

    /// The lens row with Manual Controls drawn one way.
    ///
    /// - Parameter manualPresentation: How Manual Controls is drawn.
    private func lensRow(manualPresentation: ManualControlsButton.Presentation) -> some View {
        CenteredRowLayout(spacing: NopeSpace.xs) {
            manualControlsButton(manualPresentation)
            lensButtons
            flipButtonOrNothing
        }
    }

    /// The Manual Controls button (issue #77): one tap turns manual controls on or off through
    /// `CameraModel.setManualControls(_:settings:)`.
    ///
    /// - Parameter presentation: How it is drawn for its place.
    private func manualControlsButton(_ presentation: ManualControlsButton.Presentation) -> some View {
        ManualControlsButton(isOn: model.manual.isEnabled, presentation: presentation) {
            let model = model
            let settings = settings
            let isOn = !model.manual.isEnabled
            Task { await model.setManualControls(isOn, settings: settings) }
        }
        .excludedFromCleanViewSwipe(in: swipeEdges)
    }

    /// The drive strip.
    ///
    /// - Parameter presentation: How it is drawn for its place.
    private func driveStrip(_ presentation: DriveStrip.Presentation) -> some View {
        DriveStrip(
            model: model, settings: settings, presentation: presentation,
            openIntervalSettings: { showsIntervalSettings = true },
            openBracketSettings: { showsBracketSettings = true }, openTimerOptions: { showsTimerOptions = true },
            openBurstOptions: { showsBurstOptions = true })
            .excludedFromCleanViewSwipe(in: swipeEdges)
    }

    /// The shutter row: the last photo (or Show Controls) on the leading side, the shutter in
    /// the middle, Q on the trailing side, each side the same width so the shutter is centered
    /// and the two are the same distance from it.
    ///
    /// VoiceOver reads Take Photo first, then the last photo and Q (the owner, 2026-12-07), as
    /// the control column already does; only the reading order changes, not the layout.
    ///
    /// The shutter is declared first, under a row that keeps its place with a clear space of its
    /// width: on the iPhone 17 Pro Simulator (iOS 26.5) the sort priority didn't hold in this row,
    /// and the order of declaration did (`testVoiceOverReadsTakePhotoBeforeThePhotosButton`;
    /// docs/TESTING.md, "The iOS 26.5 run of 1.1.0"). The priority stays for iOS 27.
    ///
    /// - Parameter quickSize: Q's diameter.
    private func shutterRow(quickSize: CGFloat) -> some View {
        ZStack {
            shutter
                // Under a wide video's picture the shutter is smaller where the row is lower (issue
                // #439): drawn to scale, in a frame of the smaller size, so its target is that size.
                .scaleEffect(shutterDiameter / ShutterButton.diameter)
                .frame(width: shutterDiameter, height: shutterDiameter)
                .accessibilitySortPriority(1)
            HStack(spacing: 0) {
                ZStack {
                    Color.clear.frame(width: 1, height: 1)
                    if showsPauseButton {
                        // Pause stands between Last Photo and the shutter with the same space on
                        // both sides of it, and as much again from Last Photo to the screen's edge:
                        // the row has no margin of its own then (``shutterRowMargin(_:)``). The
                        // maintainer's requests of 2026-12-30: the spacing "proportional", and of
                        // the row with a 32 point margin and 10 point spaces, "tight and
                        // inconsistent".
                        HStack(spacing: 0) {
                            Spacer(minLength: 0)
                            // One width for Last Photo and Show Controls, so Pause doesn't move
                            // when one takes the other's place. Each stands at the place's end
                            // toward Pause, so the space to Pause is the same for both; the round
                            // C is as wide as Last Photo.
                            thumbnailOrShowControls
                                .frame(width: NopeSize.thumbnail, alignment: .trailing)
                            Spacer(minLength: 0)
                            pauseButton
                            Spacer(minLength: 0)
                        }
                    } else {
                        thumbnailOrShowControls
                    }
                }
                .frame(maxWidth: .infinity)
                // The shutter's place: it is drawn by the layer below, centered as in this row.
                Color.clear
                    .frame(width: shutterDiameter, height: 1)
                    .accessibilityHidden(true)
                ZStack {
                    Color.clear.frame(width: 1, height: 1)
                    if showsPauseButton {
                        // Q as far from the shutter as Last Photo is on the other side: the same
                        // three spaces, around the empty place that mirrors Pause.
                        HStack(spacing: 0) {
                            Spacer(minLength: 0)
                            Color.clear.frame(width: NopeSize.minTarget, height: 1).accessibilityHidden(true)
                            Spacer(minLength: 0)
                            if showsControls {
                                quickButton(size: quickSize)
                            } else {
                                Color.clear.frame(width: quickSize, height: 1).accessibilityHidden(true)
                            }
                            Spacer(minLength: 0)
                        }
                    } else if showsControls {
                        quickButton(size: quickSize)
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
        // The row is one container, so the shutter's priority orders it within the row only.
        .accessibilityElement(children: .contain)
    }

    /// The shutter row's margin at each end: none where Pause stands in it, so that the space
    /// from the screen's edge to Last Photo is the same as beside Pause; else the layout's own.
    ///
    /// - Parameter margin: The layout's margin, in points.
    /// - Returns: The margin to use, in points.
    private func shutterRowMargin(_ margin: CGFloat) -> CGFloat {
        showsPauseButton ? 0 : margin
    }

    /// Q: opens and closes the quick menu.
    ///
    /// - Parameter size: Its diameter.
    private func quickButton(size: CGFloat) -> some View {
        QuickButton(isOpen: showsQuickMenu, size: size) { showsQuickMenu.toggle() }
            // Escape (or Command-Period) on a hardware keyboard closes the open menu.
            .keyboardShortcut(showsQuickMenu ? .cancelAction : nil)
            .accessibilityFocused($isQuickButtonFocused)
            .excludedFromCleanViewSwipe(in: swipeEdges)
    }

    /// Whether Q's panel is open over the camera (not the scrolling layout's list).
    private var isQuickMenuOpen: Bool {
        showsControls && showsQuickMenu && layout != .scrolling
    }

    /// Whether holding the shutter takes a burst (docs/design/BURST.md, 3.1): not while a
    /// series runs, which the shutter stops in every drive mode (`CameraModel.isBurstShutter`).
    private var isBurstShutter: Bool {
        model.isBurstShutter
    }

    /// The shutter. Pressing it closes the quick menu and takes a photo (or stops a series). In
    /// burst mode it reports going down and coming up, so holding it takes a burst, and it has
    /// the action Start Burst while nothing runs.
    private var shutter: some View {
        ShutterButton(
            isEnabled: model.canPressShutter, face: shutterFace,
            // Straight to the model, with no task in between, so a press and its release are
            // handled in order (issue #100). The end of a touch is still sent after the camera
            // leaves burst-shutter mode (issue #101).
            reportsPhases: isBurstShutter,
            onPhase: { phase, press in
                if phase == .pressed { showsQuickMenu = false }
                model.shutter(phase, from: .onScreen, press: press)
            }
        ) {
            showsQuickMenu = false
            Task { await model.send(.capture) }
        }
        // The clean-view swipe of the empty area never starts on the shutter, also while the
        // shutter is unavailable and takes no touch of its own (issue #166).
        .excludedFromCleanViewSwipe(in: swipeEdges)
        .worksWhileControlsAreLocked(model.areControlsLocked)
        .shutterDriveValue(model)
        .accessibilityActions {
            if isBurstShutter, !isSeriesRunning {
                Button {
                    Task { await model.send(.drive(.startBurst)) }
                } label: {
                    ModeCardText.startBurst
                }
            }
            // While a burst that needs no holding runs (Start Burst, or the Apple Watch), VoiceOver,
            // Switch Control and Voice Control can stop it from the shutter (issue #121).
            if let burst = model.drive.burstProgress, burst.start != .held, !burst.isSaving {
                Button {
                    Task { await model.send(.drive(.stopBurst)) }
                } label: {
                    ModeCardText.stopBurst
                }
            }
            if model.isCleanView, !model.areControlsLocked {
                Button {
                    Task { await model.send(.setCleanView(false)) }
                } label: {
                    Text("Show Controls", bundle: .module, comment: "Button and VoiceOver action that brings back the controls hidden by clean view.")
                }
            }
        }
    }

    /// Pause or Resume beside the shutter, wherever Video has a pause: dimmed until a recording can
    /// be paused, so it keeps its place (the maintainer's decision of 2026-12-30: "it should
    /// always show and just be disabled when it can't be clicked"); in clean view too, as the
    /// shutter that stops a recording. In a side strip too, where the controls then stand 4 points
    /// apart (``sideStripGap``).
    @ViewBuilder private var pauseButton: some View {
        if showsPauseButton {
            RecordingPauseButton(model: model)
                .uprightUnit()
                .worksWhileControlsAreLocked(model.areControlsLocked)
                .excludedFromCleanViewSwipe(in: swipeEdges)
        }
    }

    /// Whether Pause is beside the shutter (``pauseButton``).
    private var showsPauseButton: Bool {
        model.hasRecordingPause
    }

    /// The space between a side strip's controls: its free height shared evenly
    /// (``CameraLayout/sideStripGap(hasPause:stripHeight:upperHeight:upperCount:lensesGap:leastLensesGap:most:)``), from the
    /// ready camera's controls, so it is the same while recording and with the controls hidden.
    private var sideStripGap: CGFloat {
        let hasLenses = LensButtons.isShown(shownLenses)
        // The measured height holds one space where the lenses stand above Manual Controls.
        let lenses = columnLensesHeight - (hasLenses ? sideStripLensesGap : 0)
        return CameraLayout.sideStripGap(
            hasPause: showsPauseButton, stripHeight: sideStripHeight,
            upperHeight: columnLensesHeight > 0 ? lenses + 2 * NopeSize.minTarget : 0,
            upperCount: hasLenses ? 4 : 3,
            // The open iPhone Duo, turned, has more height than a strip: its controls stand
            // further apart, still evenly.
            lensesGap: isTurnedDuoColumn && hasLenses ? sideStripLensesGap : 0,
            leastLensesGap: !isTurnedDuoColumn && hasLenses ? sideStripLensesGap : 0,
            most: isTurnedDuoColumn ? CameraLayout.tallStripMostGap : CameraLayout.sideStripMostGap)
    }

    /// The space between the lenses and Manual Controls in a side strip, in points: fixed at 8,
    /// 4 with Pause, so that their measured height doesn't depend on the space it decides.
    private var sideStripLensesGap: CGFloat {
        showsPauseButton ? CameraLayout.sideStripLeastGap : NopeSpace.xs
    }

    /// The space between the column's controls: 8 points, or a side strip's own.
    private var columnGap: CGFloat {
        spacesColumnAsStrip ? sideStripGap : NopeSpace.xs
    }

    /// The least height of the column's part above the shutter, or `nil` where half the column holds
    /// its controls (``CameraLayout/columnUpperHeight(columnHeight:lensesHeight:hasPause:)``) and in a
    /// side strip, which spaces its controls itself.
    private var columnUpperHeight: CGFloat? {
        spacesColumnAsStrip
            ? nil
            : CameraLayout.columnUpperHeight(
                columnHeight: size.height, lensesHeight: columnLensesHeight, hasPause: showsPauseButton)
    }

    /// The height of a side strip's part under the shutter
    /// (``CameraLayout/sideStripLowerHeight(hasPause:gap:)``).
    private var sideStripLowerHeight: CGFloat {
        CameraLayout.sideStripLowerHeight(hasPause: showsPauseButton, gap: sideStripGap)
    }

    /// The shutter's diameter in the column: its own, or the smaller one of a side strip.
    private var columnShutterDiameter: CGFloat {
        guard spacesColumnAsStrip else { return ShutterButton.diameter }
        let hasLenses = LensButtons.isShown(shownLenses)
        let lenses = columnLensesHeight - (hasLenses ? sideStripLensesGap : 0)
        // Smaller where the strip's controls lack height, so none is cut off.
        return CameraLayout.sideStripShutter(
            hasPause: showsPauseButton, stripHeight: sideStripHeight,
            upperHeight: columnLensesHeight > 0 ? lenses + 2 * NopeSize.minTarget : 0,
            upperCount: hasLenses ? 4 : 3, lensesGap: hasLenses ? sideStripLensesGap : 0)
    }

    /// Whether the column shows the Photo and Video button and Switch Camera: in a side strip not
    /// during a recording, when neither can be used.
    private var showsColumnModeButtons: Bool {
        !(hasStripColumn && model.video.state.isActive)
    }

    /// The thumbnail slot; in clean view the Show Controls button in its place. During a recording a tap
    /// doesn't open Photos: leaving the app would end the recording.
    @ViewBuilder private var thumbnailOrShowControls: some View {
        if model.isCleanView {
            ShowControlsButton { Task { await model.send(.setCleanView(false)) } }
                .uprightUnit()
                .excludedFromCleanViewSwipe(in: swipeEdges)
        } else {
            ThumbnailSlot(
                photos: sessionPhotos,
                image: sessionPhotos?.last?.thumbnail.flatMap(Image.photo),
                // Unchanged from the press until the camera returns the photo (design 3.2), and
                // saving while earlier photos save behind the next one (step 3).
                isBusy: LastPhotoSpot.showsSaving(
                    model.captureStatus, runsFrames: runsFrames, photosSaving: model.saveQueue.photoCount),
                openViewer: { Task { await model.send(.setViewerOpen(true)) } },
                // A photo or video on a drive isn't in Photos: a tap opens the viewer (issue #251).
                openPhoto: sessionPhotos?.last?.place.drive == nil ? openPhotosApp.map { open in { open() } } : nil,
                showDetails: { showsPhotoDetails = true },
                isSeriesRunning: isSeriesUnderWay || model.video.state.isActive,
                // The photo not saved yet, or not saved: dimmed, and never a button (issue #129).
                pending: model.pendingPhoto,
                showsFailure: bannerError != nil,
                isCapturing: model.captureStatus == .capturing && !runsFrames,
                photosSaving: model.saveQueue.photoCount,
                // A video still saving after a change to Photo, where the shutter doesn't show it.
                isSavingVideo: LastPhotoSpot.showsVideoSaving(model.video.state, isInVideo: model.video.isOn),
                // What a tap opens: Photos or the viewer (issue #263).
                opens: settings.lastPhotoOpens,
                clear: model.canClearReleasedPhotos ? { Task { await model.send(.clearReleasedPhotos) } } : nil
            )
            .accessibilityFocused($isLastPhotoFocused)
            .uprightUnit()
            .excludedFromCleanViewSwipe(in: swipeEdges)
            .transition(reduceMotion ? .opacity : .move(edge: .leading).combined(with: .opacity))
            .animation(reduceMotion ? nil : NopeMotion.panel, value: sessionPhotos)
        }
    }

    // MARK: - Quick menu

    /// Where Q's panel opens.
    private enum QuickMenuPlacement {
        /// Over the lens row and drive strip, the width of the screen less a margin.
        case stacked

        /// Upright, over the picture's part beside the controls, while the iPhone is sideways.
        case sideways

        /// Over the picture beside the control column, near Q.
        case column
    }

    /// Q's panel in its place, while it is open.
    ///
    /// The panel (``QuickPanel``) closes itself through the binding; what it covers is taken out
    /// of the layout while it is open.
    ///
    /// - Parameter placement: Where it opens.
    @ViewBuilder private func quickMenu(_ placement: QuickMenuPlacement) -> some View {
        if case .column = placement {
            // The shutter is centered in the column with Q just above it, so Q's bottom is half
            // the height less half the shutter and the gap above it, up from the lower edge.
            QuickPanelColumnLayout(
                quickLineInset: max(
                    size.height / 2 + NopeSize.shutter / 2 + CameraLayout.columnShutterGap(columnHeight: size.height),
                    QuickPanelMetrics.columnInset),
                // Under the status where it lies above the picture: the picture's top in the area.
                // On the picture of the open iPhone Duo, turned, under the status there.
                // On the closed one, under the warnings and banners while there are any.
                statusHeight: QuickPanelMetrics.columnStatusReach(
                    pictureTop: (columnAreaSize.height - columnPictureHeight) / 2 + columnPictureDrop,
                    statusHeight: keepsNoticesOverPanel ? noticesReach : isTurnedDuoColumn ? columnPictureStatusHeight : 0,
                    isOnPicture: keepsNoticesOverPanel || !columnStatusLiesOutside),
                holdsNotices: keepsNoticesOverPanel
            ) {
                if isQuickMenuOpen {
                    QuickPanel(context: context, isPresented: $showsQuickMenu, openSettings: openSettings)
                        // Moved with the column's buttons, it is as much narrower as it would
                        // pass the area's leading edge (8 points off the closed iPhone Duo's
                        // screen in 16:9; iOS 27.2 Simulator).
                        .frame(
                            maxWidth: columnAreaSize.width > 0
                                ? min(
                                    NopeSize.panelMaxWidth,
                                    max(columnAreaSize.width + columnControlsOffset - 2 * QuickPanelMetrics.columnInset, NopeSize.minTarget))
                                : NopeSize.panelMaxWidth
                        )
                        .modifier(QuickPanelFrameReader(frame: $quickPanelFrame))
                        .padding(.trailing, QuickPanelMetrics.columnInset)
                        .transition(NopeMotion.panelTransition(reduceMotion: reduceMotion))
                }
            }
        } else if isQuickMenuOpen {
            let panel = QuickPanel(context: context, isPresented: $showsQuickMenu, openSettings: openSettings)
            switch placement {
            case .stacked:
                panel
                    // At least as tall as the lens row and drive strip, which it covers.
                    .frame(minHeight: bandsHeight, alignment: .bottom)
                    .modifier(QuickPanelFrameReader(frame: $quickPanelFrame))
                    .padding(.horizontal, NopeSpace.xs)
                    .padding(.bottom, NopeSpace.xs)
                    .transition(NopeMotion.panelTransition(reduceMotion: reduceMotion))
            case .sideways:
                // Turned, the panel's height runs across the window, so the foot goes beside the
                // tiles, as symbols, and the panel fits without scrolling; its width runs along
                // the picture and the rows, which it covers, and leaves the turned status its
                // room (docs/design/release-1.1-final.md, section 23).
                let beside = QuickPanelMetrics.beside(
                    underWidth: min(NopeSize.panelMaxWidth, sidewaysBannerWidth ?? NopeSize.panelMaxWidth),
                    maxLength: sidewaysQuickPanelMaxLength)
                QuickPanel(context: context, isPresented: $showsQuickMenu, openSettings: openSettings, footForm: beside.form)
                    .hostsTurnedPopups(true)
                    // Within the window's width, less the padding on both sides; the tiles
                    // scroll where they are taller than that.
                    .uprightUnit(
                        sidewaysWidth: beside.width,
                        sidewaysMaxHeight: max(size.width - 2 * NopeSpace.xs, NopeSize.minTarget))
                    .modifier(QuickPanelFrameReader(frame: $quickPanelFrame))
                    .padding(NopeSpace.xs)
            case .column:
                // Placed above, with ``QuickPanelColumnLayout``.
                EmptyView()
            }
        }
    }

    /// The longest Q's panel may be along the picture while the iPhone is sideways, in points:
    /// the picture and the rows under it (or the space they share where the rows overlay the
    /// picture), less the panel's padding at its lower end and the room the turned status keeps
    /// at the picture's far end, inside the overlay's padding
    /// (``QuickPanelMetrics/sidewaysStatusRoom``).
    private var sidewaysQuickPanelMaxLength: CGFloat {
        let middle =
            fillsWidthWithVideo
            ? max(size.height + wideVideoShutterRowDrop - wideVideoShutterRowHeight, 0)
            : min(CameraLayout.pictureHeight(forWidth: size.width) + stackedRowsHeight, stackedMiddleSpace.height)
        return max(middle - 3 * NopeSpace.xs - QuickPanelMetrics.sidewaysStatusRoom, 0)
    }

    /// Whether the state pills show on the picture: not while Q's panel, sideways, leaves the
    /// turned status less than ``QuickPanelMetrics/sidewaysStatusRoom``, where they would run
    /// under it. They come back when Q closes. The format status and the warning chips are never
    /// removed.
    private var showsStatePillsBesideQ: Bool {
        guard isQuickMenuOpen, rotation.isSideways, layout == .stacked else { return true }
        let statusLength = pictureFrame.height - pictureInsets(isColumn: false).bottom - 2 * NopeSpace.xs
        return statusLength >= QuickPanelMetrics.sidewaysStatusRoom - 0.5
    }

    // MARK: - Picture

    /// The picture with everything drawn over it, laid out by one owner of its space
    /// (``PictureOverlay``; docs/design/BUILD-SPEC.md, 3.1): the status and notices on the upper
    /// edge, the aids under them, the session's message, the countdown and the pinch label in the
    /// free middle, and the bottom stack on the lower edge. Sideways on an iPhone the whole flow
    /// turns upright as one unit.
    ///
    /// - Parameter isColumn: Whether this is the column layout, where the format status and the
    ///   pills are on the picture and the mode strip is at the foot of the bottom stack.
    private func pictureArea(isColumn: Bool) -> some View {
        picture
            .onGeometryChange(for: CGRect.self) { $0.frame(in: NamedCoordinateSpace.camera) } action: { frame in
                // The frame decides how far the picture is moved, so a rounding error in it must
                // not count as a change (``VideoPictureFrame/isNewFrame(_:after:)``).
                if VideoPictureFrame.isNewFrame(frame, after: pictureFrame) { pictureFrame = frame }
            }
            .overlay {
                PictureOverlay(
                    model: model, settings: settings, isColumn: isColumn, insets: pictureInsets(isColumn: isColumn),
                    middleFrameChanged: { pictureMiddleFrame = $0 }, noticesReachChanged: { noticesReach = $0 }
                ) {
                    if isColumn {
                        // Above the picture where the space there holds it (``columnStatusLiesOutside``).
                        if !columnStatusLiesOutside { columnStatus } else if columnMeterOnPicture { soundStatus }
                    } else if fillsWidthWithVideo {
                        // A wide video's picture starts at the top of the space, so the status is on
                        // it, with the sound meter and the format line under it as one row, upright
                        // and held sideways (the maintainer's decision of 2027-01-02: "Move the sound
                        // meter row to top", which replaces the row at the lower edge of 2026-12-29;
                        // issue #439). The lens row has the picture's other end.
                        VStack(alignment: .leading, spacing: wideVideoStatusRowGap) {
                            // Each row is here only where the space above the picture doesn't
                            // hold it (``wideVideoRowsAbovePicture``).
                            if wideVideoRowsAbovePicture < 1 { wideVideoStatusRow }
                            if showsVideoReadings, !showsMeterInBottomStack, wideVideoRowsAbovePicture < 2 { wideVideoMeterRow }
                        }
                    } else if rotation.isSideways {
                        pictureStatus
                    } else if showsVideoReadings {
                        // The status is above the picture here, so the sound meter has the upper
                        // corner, and the notices go under it.
                        soundStatus
                    }
                } notices: {
                    warningsAndBanner
                } middle: {
                    ZStack {
                        // Lock's height while it shows, so the aids and the bottom stack leave it
                        // room in the free middle as they do for the countdown. With every overlay,
                        // the readout row and the Timer card on the manual camera and the iPhone on
                        // its side, the middle was less than Lock's 44 points high in the rows'
                        // upright space, so Lock was centered on it and lay on the card and the
                        // false-color legend (`OverlapUITests.testMatrixLandscapeLeft`, iPhone 18
                        // Pro Simulator, iOS 27.2). An aid that no longer fits steps aside while
                        // Lock shows and comes back when it fades or the lock is released.
                        Color.clear.frame(height: showsLock ? NopeSize.minTarget : 0)
                        SessionStatusView(status: model.sessionStatus)
                        CountdownNumber(drive: model.drive)
                        pinchLabel
                    }
                } bottom: {
                    // Q's panel may cover them; they return when it closes.
                    if !isQuickMenuOpen {
                        if isColumn {
                            pictureBottomStack(isColumn: true)
                                .animation(reduceMotion ? nil : .default, value: isSeriesUnderWay)
                                // The manual controls may be wider than the rest.
                                .modifier(ManualControlsWidth())
                        } else {
                            pictureBottomStack(isColumn: false)
                        }
                    }
                }
            }
    }

    /// What covers the picture's edges, which ``PictureOverlay`` keeps clear of, in the layout's
    /// direction: in the stacked layout the part of the picture under the lens row and drive
    /// strip (``rowsOverPicture``); in the column layout the Home indicator's inset where a video
    /// reaches into it; while Q's panel is open, the part it covers, measured: from
    /// its leading edge on beside the column (``VideoPictureFrame/panelInset(picture:panel:isRightToLeft:)``),
    /// or its height over the lower edge (stacked, sideways). Aids and
    /// pills move clear of the panel or are removed, so nothing is left under it.
    ///
    /// - Parameter isColumn: Whether this is the column layout.
    private func pictureInsets(isColumn: Bool) -> EdgeInsets {
        // Beside a side strip a video may reach under the Home indicator (``columnPictureInsetReach``):
        // that edge of the screen is kept clear however the iPhone is held. As padding on the bottom
        // stack it was at the text's lower edge as held, 42 points from it with the closed iPhone Duo
        // on its side (iOS 27.2 Simulator).
        var insets = EdgeInsets(top: 0, leading: 0, bottom: isColumn ? columnPictureInsetReach : rowsOverPicture, trailing: 0)
        guard isQuickMenuOpen, let panel = quickPanelFrame else { return insets }
        let covered = pictureFrame.intersection(panel)
        guard !covered.isNull, covered.width > 0, covered.height > 0 else { return insets }
        if isColumn, keepsNoticesOverPanel {
            // The rows keep their width over the panel, so the warnings stay as they were.
            insets.bottom = max(insets.bottom, pictureFrame.maxY - max(panel.minY, pictureFrame.minY))
        } else if isColumn {
            insets.trailing = VideoPictureFrame.panelInset(
                picture: pictureFrame, panel: panel, isRightToLeft: layoutDirection == .rightToLeft)
        } else {
            insets.bottom = max(insets.bottom, pictureFrame.maxY - panel.minY)
        }
        return insets
    }

    /// The lens a pinch has reached, while it is shown.
    private var pinchLabel: some View {
        LensPinchLabel(lens: pinch.shownLens)
            // The lens row ticks for each step; in clean view, where it is hidden, the label
            // does (docs/design/pinch-lens.md, section 4).
            .sensoryFeedback(NopeHaptic.lensChanged, trigger: pinch.shownLens?.id) { _, new in
                new != nil && model.isCleanView
            }
    }

    /// The status on the picture (the column layout, and the iPhone on its side): the format
    /// status leading; the pills and, sideways, the drive mode's name trailing. When they don't
    /// fit on one line, the pills go under the format status, at the trailing edge.
    ///
    /// In Video sideways, where the picture leaves a bar above it, the recording's clock, the format
    /// with the LUT's name and the pills are one line in that bar (``SidewaysVideoBars``). It takes at
    /// most two lines, without the LUT's name where both don't fit, and the pills that don't fit fold
    /// into +n (``SidewaysVideoStatusRow``). The size, the frame rate, the time left and the line's
    /// other values are beside the sound meter (``SidewaysVideoBottomRow``; issue #425).
    @ViewBuilder private var pictureStatus: some View {
        if usesSidewaysBars {
            SidewaysVideoStatusRow(showsLine: showsControls, pills: showsStatePillsBesideQ ? shownPills : []) {
                recordingStatus
            } line: {
                VideoFormatLine(model: model, isFormatStatus: true, styleName: shownStyleName, isOnPicture: true)
            }
        } else {
            LeadingTrailingRowLayout(spacing: NopeSpace.xs) {
                // Each in a stack of its own, so the layout always has the two parts, empty or not.
                HStack(spacing: 0) { formatChip }
                pillsAndDriveMode
            }
        }
    }

    /// The status on a video as wide as the screen: the status line's own row
    /// (``VideoStatusRow``), so the clock and the format are never cut when a recording starts on a
    /// narrow iPhone. Side by side as in ``pictureStatus``, "REC" and "Apple Log · ProRes 422 HQ"
    /// ran past the screen's edge at 375 points (seen in the Simulator; issue #439).
    private var wideVideoStatus: some View {
        VideoStatusRow(
            format: showsControls ? model.video.plan?.format : nil, styleName: shownStyleName,
            isRecording: model.video.state.isActive, pills: showsStatePillsBesideQ ? shownPills : []
        ) {
            recordingStatus
        }
    }

    /// Whether Video's status lies in the bar above the picture as the iPhone is held.
    private var usesSidewaysBars: Bool {
        // Never with a video as wide as the screen: the picture's measured frame is a frame behind
        // a change of shape, and would put the status in a bar that is gone for that frame.
        rotation.isSideways && layout == .stacked && !fillsWidthWithVideo
            && SidewaysVideoBars.holdStatus(for: model.videoDimensions, in: pictureFrame.size)
    }

    /// Whether the sound meter, with the format line beside it, is at the end of the picture's bottom
    /// stack: on an iPhone held sideways with a video in an exact 4:3, at the picture's lower edge. In
    /// its upright corner the meter lay on the status, which is on the picture then. A video as wide
    /// as the screen has the meter's row under the status at the picture's top, upright and held
    /// sideways (the maintainer's decision of 2027-01-02: "Move the sound meter row to top"; issue
    /// #439), so the manual readouts alone have the lower edge.
    private var showsMeterInBottomStack: Bool {
        rotation.isSideways && layout == .stacked && !fillsWidthWithVideo
    }

    /// The sound meter, or "No sound". On the picture's lower edge a clipped meter's target grows
    /// upwards, so the meter stays level with the format line beside it.
    private var soundStatus: some View {
        SoundStatusView(video: model.video, isAtLowerEdge: showsMeterInBottomStack) { Task { await model.send(.video(.clearClipping)) } }
    }

    /// As many state pills as fit the width the status row offers (StatePillRow folds the rest into
    /// +n), so none runs past the picture or under Q's panel.
    @ViewBuilder private var statePills: some View {
        if showsStatePillsBesideQ {
            StatePillRow(pills: shownPills)
        }
    }

    /// The state pills to show: in clean view only those that stay.
    private var shownPills: [StatePill] {
        showsControls ? StatePills.current(context) : StatePills.cleanView(context)
    }

    /// The pills and, while the iPhone is on its side in Photo, the drive mode's name. Video's line
    /// is beside the sound meter then (``SidewaysVideoBottomRow``).
    private var pillsAndDriveMode: some View {
        HStack(spacing: NopeSpace.xs) {
            statePills
            if showsControls, rotation.isSideways, !model.video.isOn {
                DriveModePill(
                    word: DriveWord.selected(mode: model.drive.mode, isAstroOn: model.astro.isOn, isBracketOn: model.isBracketOn),
                    isAstroOn: model.astro.isOn)
            }
        }
    }

    /// The bottom stack on the picture's lower edge, from the top: hints, the
    /// running mode's card, Video's sound meter and format line where they are on the picture, the
    /// open dial, the manual readouts, and Photo's drive strip where it is on the picture
    /// (BUILD-SPEC.md, 3.1, `PictureBottomStack`). The readouts, with their dial, are under
    /// everything but the drive strip (the maintainer's decisions of 2027-01-02: "Always keep manual
    /// settings at the bottom position of the overlay stack", then "Always have the drive mode
    /// below the manual controls"). While a series runs, the readouts and dials are hidden.
    ///
    /// It sits in ``PictureOverlay``, 8 points inside the picture; in the column layout with the
    /// drive strip, whose edges the mode card shares (docs/design/release-1.1-final.md, section
    /// 7).
    ///
    /// - Parameter isColumn: Whether this is the column layout, in which everything but the manual
    ///   controls is at most ``NopeSize/pictureStackMaxWidth`` wide.
    private func pictureBottomStack(isColumn: Bool) -> some View {
        let otherWidth: CGFloat? = isColumn ? NopeSize.pictureStackMaxWidth : nil
        return VStack(spacing: NopeSpace.xs) {
            CameraHints(
                model: model, showsSteadyHint: $showsSteadyHint, showsFlickerHint: $showsFlickerHint,
                showsTooBrightHint: $showsTooBrightHint)
                .frame(maxWidth: otherWidth)
            Group {
                if !model.video.isOn { modeCards }
                pictureStyleHint
                guideCard
            }
            .frame(maxWidth: otherWidth)
            if showsVideoReadings, showsMeterInBottomStack {
                SidewaysVideoBottomRow {
                    soundStatus
                } line: {
                    VideoFormatLine(model: model, isBesideMeter: true)
                        // Only text while a recording is under way: a tap there focuses, as beside it.
                        .allowsHitTesting(!model.video.state.isActive)
                }
            }
            if isColumn { columnFormatLineOnPicture }
            // Right above the row of its control, whatever else is on the picture.
            if showsControls, !hidesReadouts, !dynamicTypeSize.isAccessibilitySize {
                if let openControl, model.manual.isEnabled {
                    ControlDial(model: model, control: openControl)
                } else if showsExposureDial {
                    AutoExposureDial(model: model) { showsExposureDial = false }
                        .frame(maxWidth: otherWidth)
                }
            }
            if showsManualReadouts {
                // Each control has its own backing (docs/design/manual-controls-1.3.md).
                ManualReadoutRow(model: model, openControl: $openControl, showsManualTools: $showsManualTools)
            }
            // Under the readouts, as the drive strip is where it has a row of its own.
            if isColumn { columnDriveStripOnPicture }
        }
        // On a wide video held sideways as far from the picture's edge as the lens buttons are from
        // its end, so both keep the same room from the red frame of a recording.
        .padding(.bottom, rotation.isSideways ? wideVideoBottomStackLift : 0)
    }

    /// Whether the row of manual readouts is on the picture.
    private var showsManualReadouts: Bool { showsControls && model.manual.isEnabled && !hidesReadouts }

    /// Video's format line in the column layout's bottom stack, where the space under the picture
    /// doesn't hold it. It is 12 points from the card above it and from the readouts under it
    /// (docs/design/release-1.2.md, section 8).
    @ViewBuilder private var columnFormatLineOnPicture: some View {
        Group {
            if showsVideoReadings, !columnFormatLineLiesOutside { columnFormatLine }
        }
        .frame(maxWidth: NopeSize.pictureStackMaxWidth)
        .padding(.top, NopeSpace.s - NopeSpace.xs)
        .padding(.bottom, showsManualReadouts || showsExposureDial ? NopeSpace.s - NopeSpace.xs : 0)
    }

    /// Photo's drive strip in the column layout's bottom stack, where the space under the picture
    /// doesn't hold it: the lowest thing on the picture, under the manual readouts (the
    /// maintainer's decision of 2027-01-02: "Always have the drive mode below the manual
    /// controls"), 12 points from what is above it (docs/design/release-1.2.md, section 8).
    ///
    /// While a series runs the switch can't change the mode, so it is set aside and the running card
    /// is above the picture's lower edge without it (decision 107 (a)).
    @ViewBuilder private var columnDriveStripOnPicture: some View {
        Group {
            if !showsVideoReadings, !model.video.isOn, showsControls, !isSeriesUnderWay, !columnDriveStripLiesOutside {
                columnDriveStrip.transition(.opacity)
            }
        }
        .frame(maxWidth: NopeSize.pictureStackMaxWidth)
        .padding(.top, NopeSpace.s - NopeSpace.xs)
    }

    /// The invitation to the Quick Start guide (issue #117), while `GuideInvitation.showsCard(_:)`
    /// says so. It never covers a control: it is one more card of the picture's lower edge.
    @ViewBuilder private var guideCard: some View {
        if let guideInvitation,
            guideInvitation.showsCard(GuideCardContext(camera: model, showsOtherCard: showsOtherBottomCard))
        {
            GuideCard {
                showsGuide = true
            } dismiss: {
                guideInvitation.dismiss()
            }
        }
    }

    /// Whether a card, dial or hint shows on the picture's lower edge, which takes the guide
    /// card's place while it shows (docs/design/finish-1.0.md, 2.1): a drive mode's card, an open
    /// dial, or a hint (hold steady, close-up, flicker, too bright, comparison, an assistant's action). Photo's
    /// shooting modes keep their choice in Video but have no card there (``ModeCardState/isShown(_:showsControls:)``).
    private var showsOtherBottomCard: Bool {
        ModeCardState.isShown(model, showsControls: showsControls)
            || openControl != nil || showsExposureDial || model.showsSteadyHint || model.closeUpLens != nil
            || model.comparisonAppliesToNextPhoto || assistantSession?.notice != nil || showsPictureStyleHint
            || showsFlickerHint || showsTooBrightHint
    }

    /// Whether the hint that lights may flicker in the video has its place now.
    private var wantsFlickerHint: Bool {
        FlickerHint.hasPlace(
            isWanted: model.showsFlickerHint, hasAssistantNotice: assistantSession?.notice != nil,
            suggestsCloseUp: model.closeUpLens != nil, isCleanView: model.isCleanView)
    }

    /// Whether the hint that the video is too bright for the shutter has its place now.
    private var wantsTooBrightHint: Bool {
        TooBrightHint.hasPlace(
            isWanted: model.showsTooBrightHint, showsFlickerHint: wantsFlickerHint || showsFlickerHint,
            hasAssistantNotice: assistantSession?.notice != nil, suggestsCloseUp: model.closeUpLens != nil,
            isCleanView: model.isCleanView)
    }

    /// The hint a sideways swipe shows while no picture style is turned on (PS19).
    @ViewBuilder private var pictureStyleHint: some View {
        if showsPictureStyleHint, pictureStyles != nil {
            PictureStyleHintCard {
                showsPictureStyleHint = false
                openSettingsAt?(.pictureStyles)
            } close: {
                showsPictureStyleHint = false
            }
        }
    }

    /// Whether a picture style has an effect on the next recording: only a format that takes one, never
    /// Log or RAW video (decision V9). Or on the next photo: a HEIF or JPEG copy is saved, or
    /// the RAW file holds the style as settings, which LUT in RAW Files turns on
    /// (`CameraModel.savesStyleInRAW`).
    private var stylesApply: Bool {
        if model.video.isOn { return model.video.plan?.format.takesPictureStyles ?? false }
        return settings.savesDevelopedFormat || model.savesStyleInRAW
    }

    /// The name of the style the next photo or recording gets, where the camera shows it.
    private var shownStyleName: String? {
        PictureStyleText.statusName(
            .of(applied: model.appliedPictureStyle?.name, showsName: settings.save.showsPictureStyleName))
    }

    /// Steps to the next or previous picture style (plan decisions PS6 and PS7), from a swipe
    /// or a VoiceOver action, or shows the hint when none is turned on. The choice is saved, and
    /// applies from the next photo or recording; VoiceOver announces the new style and a haptic confirms it.
    ///
    /// - Parameter step: The direction.
    private func stepPictureStyle(_ step: PictureStyleStep) {
        // A recording keeps the style it started with, so none is chosen meanwhile.
        guard !model.video.state.isActive, let pictureStyles else { return }
        let library = pictureStyles.library
        switch PictureStyleSwipe.outcome(
            of: step, library: library, current: settings.save.chosenPictureStyle, stylesApply: stylesApply, showsHint: showsNoPictureStyleHint && settings.save.showsPictureStyleSwipeHint)
        {
        case .choose(let id):
            settings.setChosenPictureStyle(id)
            pictureStyleChanges += 1
            let name = id.flatMap { library.style($0)?.name }
            AccessibilityNotification.Announcement(PictureStyleText.announcement(name: name)).post()
        case .showHint:
            // Announced here, once: the card's view is rebuilt when the picture's bottom stack
            // starts or stops scrolling (``ScrollingWhenTaller``).
            if !showsPictureStyleHint {
                AccessibilityNotification.Announcement(String(localized: PictureStyleHintCard.message)).post()
            }
            showsPictureStyleHint = true
        case .none:
            break
        }
    }

    /// The running or chosen mode's card (BUILD-SPEC.md, 3.5, ``ModeCards``).
    private var modeCards: some View {
        ModeCards(
            model: model, showsControls: showsControls, ended: endedRuns, openIntervalSettings: { showsIntervalSettings = true },
            openBracketSettings: { showsBracketSettings = true }, openTimerOptions: { showsTimerOptions = true },
            openBurstOptions: { showsBurstOptions = true })
    }

    /// Whether the readouts and dials step back for a running mode's card: a series, or a
    /// bracket being taken and saved (docs/design/BRACKETING.md, section 4).
    private var hidesReadouts: Bool {
        isSeriesRunning || model.bracketProgress != nil
    }

    /// The width text blocks wrap at while the iPhone is on its side: the picture's height,
    /// less margins, so a turned block fits across the picture.
    private var sidewaysBannerWidth: CGFloat? {
        guard rotation.isSideways else { return nil }
        let wholeHeight = fillsWidthWithVideo ? wideVideoPictureSize.height : CameraLayout.pictureHeight(forWidth: size.width)
        let pictureHeight = min(wholeHeight, size.height) - sidewaysRowsInset
        return max(pictureHeight - 4 * NopeSpace.xs, NopeSize.minTarget * 4)
    }

    /// While the iPhone is sideways, how far above the picture's lower edge the turned status and
    /// bottom stack stop: the part of the picture under the rows (``rowsOverPicture``).
    private var sidewaysRowsInset: CGFloat {
        rotation.isSideways ? rowsOverPicture : 0
    }

    /// Where the messages in the camera's status keep clear of iPadOS's window buttons.
    private var windowButtonsPlace: WindowButtonsPlace { WindowButtonsPlace(buttons: windowButtons, cameraWidth: size.width) }

    /// Warning chips and the failure banner. The chips wrap onto lines of their own when they
    /// don't fit on one. With the controls hidden they stand where the format was, and like it beside
    /// iPadOS's window buttons where those would cover them.
    @ViewBuilder private var warningsAndBanner: some View {
        let warnings =
            CameraWarnings.current(context, lastSignature: sessionPhotos?.first(where: { $0.video == nil && $0.signature != .signed })?.signature)
            + [CameraWarnings.unrecognizedEntries(note: unrecognizedNote)].compactMap(\.self)
        if !warnings.isEmpty {
            WrappingRowLayout(spacing: NopeSpace.xs) {
                ForEach(warnings) { WarningChip(warning: $0) }
            }
            .clearOfWindowButtons(windowButtons, cameraWidth: size.width)
        }
        if let bannerError {
            FailureBanner(
                error: bannerError, canCapture: model.canCapture,
                tryAgain: { Task { await model.send(.capture) } },
                dismiss: { self.bannerError = nil }, failedBracket: model.failedBracket, saveFailures: model.saveFailures
            )
            .clearOfWindowButtons(windowButtons, cameraWidth: size.width, isPill: false)
        }
        RecordingBanner(model: model).environment(\.windowButtonsPlace, windowButtonsPlace)
        // Photos couldn't be opened (issue #148).
        CameraPhotosNotOpenedBanner().environment(\.windowButtonsPlace, windowButtonsPlace)
    }

    /// The viewfinder with the focus square and the session's pause message over it.
    ///
    /// VoiceOver reads it as one element that names the lens and the format (AGENTS.md,
    /// "VoiceOver"), with the actions Focus on Center and Lock (or Unlock) Focus and Exposure.
    /// Smart Invert leaves it alone. A tap focuses and exposes there (or closes the quick menu
    /// when it is open), a press and hold locks, and a vertical swipe is a shortcut for clean
    /// view.
    private var picture: some View {
        picture(isScrolling: false)
    }

    /// The viewfinder with its guides (see ``picture``).
    ///
    /// - Parameter isScrolling: Whether this is the scrolling layout's short picture, which draws
    ///   the countdown and the pinch label in its middle itself and shows the session's message
    ///   above it. Elsewhere ``PictureOverlay`` places all three in the free middle.
    private func picture(isScrolling: Bool) -> some View {
        ZStack {
            viewfinderLayer
            ViewfinderOverlays(model: model, settings: settings, recordedOrientation: recordedOrientation)
                .transformEnvironment(\.cameraIsCovered) { $0 = $0 || presentsOwnSheet }
            // Elsewhere the meter is one of ``PictureOverlay``'s rows, so no notice lies on it.
            if isScrolling, showsVideoReadings {
                soundStatus
                    .padding(NopeSpace.xs)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
            if isScrolling {
                CountdownNumber(drive: model.drive)
                    .uprightUnit()
                pinchLabel
            }
        }
        .clipped()
        .contentShape(.rect)
        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { swipeEdges.pictureTop = $0 }
        .onChange(of: viewfinderSize, initial: true) { followRecordedOrientation() }
        .onChange(of: rotation) { followRecordedOrientation() }
        .onChange(of: model.video.state.isActive) { followRecordedOrientation() }
    }

    /// Follows the way the device is held, for the frame guide, except while recording.
    private func followRecordedOrientation() {
        recordedOrientation.update(
            areaIsLandscape: viewfinderSize.aspectRatio > 1, isHeldAcross: rotation.isSideways,
            isRecording: model.video.state.isActive)
    }

    /// The live picture, magnified when the focus magnifier is on, with the focus square. It
    /// is laid out left to right in every language: it is a picture, and a tapped point must
    /// mean the same place in the camera.
    private var viewfinderLayer: some View {
        // Clear: CameraScreen draws the live viewfinder behind it.
        Color.clear
            // Focus peaking is drawn on the picture itself, so the magnifier enlarges it too.
            .overlay { FocusPeakingLayer(model: model) }
            .focusMagnified(model)
            // The capture's mark: the camera's own exposure start dims the picture only (#129).
            // Inside the viewfinder's one element, so assistive technologies never meet it.
            .overlay { PictureDimming(count: model.exposureDimmings) }
            // Reported outside the enlargement, so CameraScreen gets the picture's own frame and
            // enlarges the viewfinder the same way (FocusMagnifier).
            .background { Color.clear.anchorPreference(key: ViewfinderFrame.self, value: .bounds) { ViewfinderAnchors(frame: $0) } }
            .overlay { FocusSquareLayer(model: model, part: .square, isShown: showsFocusAids) }
            // Inside the viewfinder's one element too: over the whole picture it was an element
            // without a name of its own.
            .overlay {
                if case .recording = model.video.state, model.video.settings.showsRedFrame {
                    RecordingFrame(
                        isRegularSize: CameraLayout.isRegularSize(horizontal: horizontalSizeClass, vertical: verticalSizeClass))
                }
            }
            .accessibilityIgnoresInvertColors()
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Viewfinder", bundle: .module, comment: "VoiceOver name of the live camera view."))
            .accessibilityIdentifier(layoutIdentifier)
            .accessibilityValue(viewfinderDescription)
            .accessibilityActions { if !model.areControlsLocked { viewfinderActions } }
            .overlay {
                FocusSquareLayer(
                    model: model, part: .lockButton, isShown: showsFocusAids,
                    keptInside: layout == .scrolling ? nil : pictureMiddleFrame
                ) { isLockHeld = $0 }
            }
            // The fade of the focus square and Lock: the clock starts at each tap and each new
            // target, and again when what held them ends; one wait until it runs out.
            .onChange(of: model.manual.focusTarget) { restartFocusAidClock() }
            .onChange(of: holdsFocusAids) { _, holds in
                if !holds { restartFocusAidClock() }
            }
            .task(id: focusAidLinger) {
                guard let remaining = focusAidLinger.remaining(at: .now) else { return }
                try? await Task.sleep(for: remaining)
                guard !Task.isCancelled else { return }
                focusAidTime = .now
            }
            .onGeometryChange(for: CGSize.self) { $0.size } action: {
                if $0.isRealChange(from: viewfinderSize) { viewfinderSize = $0 }
            }
            .contentShape(.rect)
            .modifier(
                ViewfinderTouches(
                    allowsDrags: layout != .scrolling,
                    tap: { location in
                        guard !model.areControlsLocked else { return }
                        guard !showsQuickMenu else {
                            showsQuickMenu = false
                            return
                        }
                        sendFocus(at: location, locks: false)
                    },
                    hold: { sendFocus(at: $0, locks: true) },
                    swipe: { height in Task { await model.send(.setCleanView(height > 0)) } },
                    allowsPinch: pinchSwitchesLenses,
                    pinchChanged: { pinch.change(scale: $0, model: model, isAvailable: pinchSwitchesLenses) },
                    pinchEnded: { pinch.end(model: model, labelSeconds: pinchLabelSeconds) },
                    styleSwipe: { stepPictureStyle($0) }))
            // A pinch that can no longer switch lenses (a photo started, Q opened) stops at once.
            .onChange(of: pinchSwitchesLenses) { _, isAvailable in
                if !isAvailable { pinch.cancel() }
            }
            .sensoryFeedback(NopeHaptic.lensChanged, trigger: pictureStyleChanges)
            .environment(\.layoutDirection, .leftToRight)
    }

    /// The viewfinder's VoiceOver, Voice Control and Switch Control actions: the same as a tap
    /// in the middle and the lock button (issue #68, "VoiceOver viewfinder actions").
    @ViewBuilder private var viewfinderActions: some View {
        // The swipe's equal path (plan 4.4): Next LUT and Previous LUT, while a style is on
        // and a style has an effect on a saved file.
        if !model.video.state.isActive, let pictureStyles, !pictureStyles.library.enabledStyles.isEmpty, stylesApply {
            Button { stepPictureStyle(.next) } label: { PictureStyleText.nextStyle }
            Button { stepPictureStyle(.previous) } label: { PictureStyleText.previousStyle }
        }
        if model.manual.capabilities.supportsTapToFocus {
            Button {
                Task { await model.send(.auto(.focusAndExpose(at: .center))) }
            } label: {
                FocusText.focusOnCenter
            }
            if model.manual.focusTarget?.isLocked == true {
                Button {
                    Task { await model.send(.auto(.unlockFocusAndExposure)) }
                } label: {
                    FocusText.unlock
                }
            } else {
                Button {
                    Task { await model.send(.auto(.lockFocusAndExposure(at: nil))) }
                } label: {
                    FocusText.lock
                }
            }
        }
    }

    /// Whether something holds the focus square and Lock on screen: VoiceOver or Switch Control,
    /// a finger or the keyboard's focus on Lock, or the scrolling layout, where touch and hold
    /// isn't available on the picture.
    private var holdsFocusAids: Bool {
        isVoiceOverOn || isSwitchControlOn || simulatesAssistiveTechnology || isLockHeld || layout == .scrolling
    }

    /// Whether the focus square and Lock show now.
    private var showsFocusAids: Bool {
        focusAidLinger.isShown(target: model.manual.focusTarget, at: focusAidTime, isHeld: holdsFocusAids)
    }

    /// Whether Lock shows now over the picture's free middle (``FocusSquareLayer``).
    private var showsLock: Bool {
        model.manual.focusTarget != nil && !model.isMagnifying && showsFocusAids && layout != .scrolling
    }

    /// Starts the focus aids' clock again: they show for ``NopeMotion/focusAidLinger`` from now.
    private func restartFocusAidClock() {
        let now = ContinuousClock.now
        focusAidLinger.restart(at: now)
        focusAidTime = now
    }

    /// Focuses and exposes at a touched location, through the magnifier when it is on.
    ///
    /// - Parameters:
    ///   - location: Where the viewfinder was touched, in its points.
    ///   - locks: Whether to lock there.
    private func sendFocus(at location: CGPoint, locks: Bool) {
        guard
            var point = FramePoint.normalized(
                locationX: location.x, locationY: location.y, width: viewfinderSize.width, height: viewfinderSize.height)
        else { return }
        if model.isMagnifying {
            point = point.unmagnified(scale: FocusMagnifier.scale, anchor: FocusMagnifier.anchor(for: model.manual.focusTarget))
        }
        let target = point
        // A tap at the same point sets the same target; the square and Lock show again anyway.
        restartFocusAidClock()
        Task { await model.send(.auto(locks ? .lockFocusAndExposure(at: target) : .focusAndExpose(at: target))) }
    }

    /// "Lens: Wide. Format: HEIF from one RAW frame." for VoiceOver: the files of the next photo
    /// and how they are made (``FormatChip/spokenName(for:savedFormats:)``).
    private var viewfinderDescription: Text {
        guard let lens = model.selectedLens, let format = model.captureFormat else { return Text(verbatim: "") }
        if model.video.isOn {
            guard let plan = model.video.plan else { return Text(verbatim: "") }
            return Text(
                verbatim: Self.viewfinderSentence(
                    lensName: LensName.string(for: lens), formatName: (VideoText.formatValues(plan) + [shownStyleName].compactMap { $0 }).joined(separator: ", ")))
        }
        let formatName = FormatChip.spokenName(
            for: format, savedFormats: settings.selectedFormats(deviceSupportsBayerRAW: format.isBayerRAW))
        return Text(verbatim: Self.viewfinderSentence(lensName: LensName.string(for: lens), formatName: formatName))
    }

    /// The viewfinder's VoiceOver value (issue #273 moved its check from a UI test to
    /// `StatusLineTests`).
    ///
    /// - Parameters:
    ///   - lensName: The lens's name, such as "Wide".
    ///   - formatName: The format name of the next photo, such as "HEIF from one RAW frame".
    /// - Returns: "Lens: Wide. Format: HEIF from one RAW frame."
    static func viewfinderSentence(lensName: String, formatName: String) -> String {
        String(
            localized: "Lens: \(lensName). Format: \(formatName).", bundle: .module,
            comment: "VoiceOver value of the viewfinder. The first value is a lens name such as Wide; the second is the format name of the next photo, from the Honesty table, such as single-frame RAW or HEIF from one RAW frame.")
    }

    // MARK: - Lenses

    /// The lens Switch Camera switches to: the front lens last used (the default front lens at
    /// first; on an iPhone Duo, the one beside the display the camera is shown on) from a rear
    /// lens, or the rear lens last used from a front lens. `nil` when the device has no front or
    /// no rear camera.
    private var flipTarget: Lens.ID? {
        CameraSwitch.target(
            lenses: lenses, selected: model.selectedLens, lastRearID: lastRearLensID, lastFrontID: lastFrontLensID,
            display: model.display)
    }

    /// Whether a front camera is in use: Switch Camera has the selected look (issue #295).
    private var isFrontInUse: Bool {
        model.selectedLens?.kind == .front
    }

    /// Switches to a lens and closes the quick menu.
    ///
    /// - Parameter id: The lens.
    private func select(_ id: Lens.ID) {
        showsQuickMenu = false
        Task { await model.send(.selectLens(id)) }
    }

    /// Opens the Light Meter over the camera when it was asked for from outside the app (issue
    /// #390), as Q's tile does: what else is open over the camera closes first, a camera paused
    /// for being idle starts again, and a dimmed screen brightens. A countdown, series or burst
    /// goes on, as it does when the page is opened from Q.
    private func openRequestedLightMeter() {
        guard ScreenRequest.shared.takeLightMeterRequest(hasReadings: model.manual.isSupported) else { return }
        showCameraForRequest()
        showsLightMeter = true
    }

    /// Shows the camera for a request from outside the app: what else is open over it closes, a
    /// camera paused for being idle starts again, and a dimmed screen brightens.
    private func showCameraForRequest() {
        closeSettings()
        closeOwnSheets()
        showsLightMeter = false
        seriesScreenKeeper?.brighten()
        Task {
            await model.send(.resumeCamera)
            if model.comparison.isPresented { await model.send(.comparison(.close)) }
            if model.isViewerOpen { await model.send(.setViewerOpen(false)) }
        }
    }

    /// Closes Q, the open dial and every sheet this screen presents from its own state
    /// (``presentsOwnSheet``), except the Light Meter.
    private func closeOwnSheets() {
        showsQuickMenu = false
        openControl = nil
        showsExposureDial = false
        showsManualTools = false
        showsFormats = false
        showsPhotoDetails = false
        showsIntervalSettings = false
        showsBracketSettings = false
        showsTimerOptions = false
        showsBurstOptions = false
        showsPresets = false
        showsAppearance = false
        showsGuide = false
    }

    // MARK: - Feedback

    /// Records each new capture status for as long as the view is shown (``record(_:)``).
    ///
    /// It waits for the model's status to change and then reads it, instead of using
    /// `onChange(of:)` or `task(id:)`: when a photo is taken and fails (or is saved) within one
    /// frame, the status changes several times in that frame, and SwiftUI then runs those
    /// actions once and drops the rest ("onChange(of: CaptureStatus) action tried to update
    /// multiple times per frame"), so the failure banner never came, although the view was
    /// drawn again. Read after each change, the last status of a burst of changes is never
    /// missed; statuses in between may be, as before.
    private func recordCaptureResults() async {
        var last = model.captureStatus
        while !Task.isCancelled {
            await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                withObservationTracking {
                    _ = model.captureStatus
                } onChange: {
                    continuation.resume()
                }
            }
            let status = model.captureStatus
            guard !Task.isCancelled, status != last else { continue }
            last = status
            record(status)
        }
    }

    /// Says "Photo taken. Saving." once, at low priority, when the photo the camera returned is
    /// still saving a second later (decision 11; release-1.1.md, 3.3), so a slow save isn't
    /// silent. A quicker save gets only its result, as in 1.0.0. Run for each pending photo.
    private func announceSlowSave() async {
        guard let pending = model.pendingPhoto, pending.phase == .saving else { return }
        let start = ContinuousClock.now
        try? await Task.sleep(for: PendingPhoto.savingAnnouncementDelay)
        guard !Task.isCancelled, let current = model.pendingPhoto, current.number == pending.number,
            current.announcesSaving(after: .now - start)
        else { return }
        var announcement = AttributedString(PendingPhotoTile.savingAnnouncement(for: current))
        announcement.accessibilitySpeechAnnouncementPriority = .low
        AccessibilityNotification.Announcement(announcement).post()
    }

    /// Records a capture result: a good save updates the thumbnail quietly, with a light haptic
    /// and a low-priority VoiceOver announcement, and clears the banner; a failure shows the
    /// banner until it is dismissed or the next good save. A bracket, burst or astro run that
    /// stopped on an error after saving some frames shows the newest of them as Last Photo,
    /// with their badges and Not Signed warning (`CameraModel.lastPressPhotos`).
    ///
    /// - Parameter status: The new capture status.
    private func record(_ status: CaptureStatus) {
        if let photos = CaptureMessages.savedPhotos(in: status) {
            sessionPhotos = photos
            bannerError = nil
            saveCount += 1
            unrecognizedNote = UnrecognizedEntryText.note(forSaved: photos, settings: context.settings)
            var announcement = AttributedString(
                [CaptureMessages.message(forSaved: photos), unrecognizedNote].compactMap(\.self).joined(separator: " "))
            announcement.accessibilitySpeechAnnouncementPriority = .low
            AccessibilityNotification.Announcement(announcement).post()
        } else if let error = CaptureMessages.error(in: status) {
            if !model.lastPressPhotos.isEmpty { sessionPhotos = model.lastPressPhotos }
            bannerError = error
            failureCount += 1
        }
    }
}

/// The clean-view swipe in the empty area of the camera screen (issue #166;
/// docs/design/release-1.1.md, 30.1): a clear layer behind the controls, so a touch that starts on
/// a control, or on its 44-point target, is the control's, and one that starts in the space around
/// and between them is this layer's. A vertical swipe by the picture's rule
/// (``ViewfinderTouches/cleanViewSwipe(_:)``) sends the picture's action: down hides the controls,
/// up shows them.
///
/// It takes nothing that starts above the picture's top edge (the status line, and the system's
/// swipes from the top edge) or in the bottom ``bottomMargin`` of the window (the system's Home
/// gesture), and nothing that starts on a control's frame (`View.excludedFromCleanViewSwipe(in:)`),
/// enabled or not: an unavailable control (the shutter while the camera is paused, a lens while
/// the lens can't change, Q or a drive word while disabled) takes no touch of its own, so the
/// layer behind it would get the swipe. It is a shortcut only: hidden from assistive
/// technologies, which keep Hide Controls and Show Controls.
struct CleanViewSwipeArea: View {
    /// The margin at the window's bottom edge left to the system's Home gesture, in points
    /// (release-1.1.md, 30.1).
    static var bottomMargin: CGFloat { 24 }

    /// Whether the layer takes touches now; off, a touch here does nothing, as in 1.0.0.
    let isEnabled: Bool

    /// The picture's top edge, the window's bottom edge and the controls' frames, read when a
    /// swipe ends.
    let edges: CleanViewSwipeEdges

    /// Called with the swipe's vertical distance: positive downward.
    let swipe: (CGFloat) -> Void

    /// Creates the layer.
    ///
    /// - Parameters:
    ///   - isEnabled: Whether the layer takes touches now.
    ///   - edges: The picture's top edge and the window's bottom edge, as measured.
    ///   - swipe: Called with the swipe's vertical distance, positive downward.
    init(isEnabled: Bool, edges: CleanViewSwipeEdges, swipe: @escaping (CGFloat) -> Void) {
        self.isEnabled = isEnabled
        self.edges = edges
        self.swipe = swipe
    }

    /// Whether a swipe that starts at a point may toggle clean view: at or below the picture's
    /// top edge, above the bottom margin, and on no control.
    ///
    /// - Parameters:
    ///   - start: Where the finger landed, in the window's points.
    ///   - pictureTop: The picture's top edge, in points from the window's top.
    ///   - bottomEdge: The window's bottom edge, in the same points.
    ///   - controls: The frames of the controls shown, in the window, enabled or not.
    /// - Returns: Whether the start is in the area.
    static func accepts(start: CGPoint, pictureTop: CGFloat, bottomEdge: CGFloat, controls: some Collection<CGRect>) -> Bool {
        start.y >= pictureTop && start.y < bottomEdge - bottomMargin && !controls.contains { $0.contains(start) }
    }

    /// The clear layer and its swipe.
    var body: some View {
        Color.clear
            .accessibilityHidden(true)
            .contentShape(.rect)
            .gesture(
                DragGesture(coordinateSpace: .global)
                    .onEnded { value in
                        guard
                            Self.accepts(
                                start: value.startLocation, pictureTop: edges.pictureTop, bottomEdge: edges.bottomEdge,
                                controls: edges.controls.values),
                            let height = ViewfinderTouches.cleanViewSwipe(value.translation)
                        else { return }
                        swipe(height)
                    },
                including: isEnabled ? .all : .none
            )
            .allowsHitTesting(isEnabled)
            .accessibilityHidden(true)
    }
}

/// The edges of the area where the clean-view swipe may start, in points in the window
/// (``CleanViewSwipeArea``). A plain reference, not observed: the camera measures them on every
/// layout and the swipe reads them when it ends, so a measurement never draws the camera again
/// (as during the accessibility audit's text-size sweep behind the iPad's Settings popover).
@MainActor
final class CleanViewSwipeEdges {
    /// The picture's top edge; 0 until it is measured.
    var pictureTop: CGFloat = 0

    /// The window's bottom edge: the camera's lower edge plus its bottom safe area; no limit until
    /// it is measured.
    var bottomEdge: CGFloat = .greatestFiniteMagnitude

    /// The frames of the controls shown, each under its own view's key
    /// (``CleanViewSwipeExclusion``); a control leaves when it is no longer shown.
    var controls: [ObjectIdentifier: CGRect] = [:]

    /// Creates the edges, not yet measured.
    init() {}
}

extension View {
    /// Leaves this control's frame out of the clean-view swipe's area (``CleanViewSwipeArea``),
    /// whether the control is enabled or not, for as long as it is shown.
    ///
    /// - Parameter edges: Where the frame is kept.
    func excludedFromCleanViewSwipe(in edges: CleanViewSwipeEdges) -> some View {
        modifier(CleanViewSwipeExclusion(edges: edges))
    }
}

/// Keeps one control's frame in ``CleanViewSwipeEdges/controls`` while the control is shown
/// (`View.excludedFromCleanViewSwipe(in:)`).
///
/// The frame is kept under a key of this view's own, not under a name for its place: when the
/// layout changes (an iPad window resized between the stacked and the column layout), the new
/// layout's shutter is measured while the old layout's shutter is still leaving, and a shared
/// name would let the one that leaves take the new one's frame with it.
struct CleanViewSwipeExclusion: ViewModifier {
    /// This view's key, and the frame last measured.
    @MainActor
    final class Measured {
        /// The control's frame in the window; `nil` until it is measured.
        var frame: CGRect?

        /// Creates the key, with nothing measured.
        init() {}
    }

    /// Where the frame is kept.
    let edges: CleanViewSwipeEdges

    /// This view's key and last frame: a plain reference, so a measurement draws nothing again.
    @State private var measured = Measured()

    /// Creates the modifier.
    ///
    /// - Parameter edges: Where the frame is kept.
    init(edges: CleanViewSwipeEdges) {
        self.edges = edges
    }

    /// The control, measured. A control that comes back with the frame it had (it disappeared
    /// without being removed) is kept again from the frame last measured.
    func body(content: Content) -> some View {
        content
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame in
                measured.frame = frame
                edges.controls[ObjectIdentifier(measured)] = frame
            }
            .onAppear {
                if let frame = measured.frame { edges.controls[ObjectIdentifier(measured)] = frame }
            }
            .onDisappear { edges.controls[ObjectIdentifier(measured)] = nil }
    }
}

/// The middle of the stacked layout: the whole picture with the rows below it when they fit,
/// otherwise the rows over the bottom of the picture on ``NopeMaterial/rowOverlay`` (4.7-inch
/// iPhones, the iPhone Duo's outer display). The bottom stack is part of the picture's overlay
/// (``PictureOverlay``), which keeps clear of the rows where they overlay the picture, so this
/// stack never grows past the space it is given.
struct StackedMiddle<Picture: View, Bands: View>: View {
    /// The width of the picture, in points: the screen's.
    let width: CGFloat

    /// Whether the bands overlay the bottom of the picture
    /// (``CameraLayout/bandsOverlayPicture(in:bandsHeight:)``).
    let bandsOverlayPicture: Bool

    /// Whether the bands have their backing where they overlay the picture: not in clean view,
    /// where their space is kept empty and nothing lies on the picture's end (85 points of it
    /// stayed dimmed on a 375 x 667 screen).
    let dimsBands: Bool

    /// The picture with its overlays.
    let picture: Picture

    /// The lens row and the drive strip.
    let bands: Bands

    /// Creates the middle.
    ///
    /// - Parameters:
    ///   - width: The width of the picture, in points.
    ///   - bandsOverlayPicture: Whether the bands overlay the bottom of the picture.
    ///   - dimsBands: Whether the bands have their backing there. `true` by default.
    ///   - picture: The picture with its overlays.
    ///   - bands: The lens row and the drive strip.
    init(
        width: CGFloat, bandsOverlayPicture: Bool, dimsBands: Bool = true, @ViewBuilder picture: () -> Picture,
        @ViewBuilder bands: () -> Bands
    ) {
        self.width = width
        self.bandsOverlayPicture = bandsOverlayPicture
        self.dimsBands = dimsBands
        self.picture = picture()
        self.bands = bands()
    }

    /// The picture and the rows: over the picture, taking the height the shutter row leaves;
    /// or below it, at their own height, so the shutter row takes the rest.
    var body: some View {
        if bandsOverlayPicture {
            ZStack(alignment: .bottom) {
                picture
                    .aspectRatio(1 / CameraLayout.photoAspectRatio, contentMode: .fit)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                if dimsBands {
                    bands
                        .nopeBackground(.rowOverlay, in: Rectangle())
                } else {
                    bands
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            VStack(spacing: 0) {
                picture
                    .frame(width: width, height: CameraLayout.pictureHeight(forWidth: width))
                bands
            }
            .frame(maxWidth: .infinity)
        }
    }
}

/// Opens Settings: at the top of the column layout, and above the screens shown before the camera
/// is ready. In the stacked and scrolling layouts Settings opens from Q instead. Its name,
/// "Settings", is what VoiceOver reads and what Voice Control users say; the Large Content Viewer
/// shows it at accessibility text sizes.
///
/// While Q's panel is open beside it (the column layout on iPad), Q's Settings row is also named
/// "Settings", and Voice Control would number the two. The button is then hidden from assistive
/// technologies, so VoiceOver, Voice Control, Switch Control and Full Keyboard Access reach
/// Settings through Q's row alone: one control named Settings, and nothing renamed. It stays
/// on screen and still opens Settings with a tap.
struct SettingsButton: View {
    /// Whether Q's Settings row is shown beside it, so the button is hidden from assistive
    /// technologies.
    let isHiddenForQuickMenu: Bool

    /// Opens Settings.
    let action: () -> Void

    /// Creates the button.
    ///
    /// - Parameters:
    ///   - isHiddenForQuickMenu: Whether Q's Settings row is shown beside it, so the button is
    ///     hidden from assistive technologies.
    ///   - action: Opens Settings.
    init(isHiddenForQuickMenu: Bool = false, action: @escaping () -> Void) {
        self.isHiddenForQuickMenu = isHiddenForQuickMenu
        self.action = action
    }

    /// The button, or while Q is open the same drawing as a plain view, from which a tap still opens
    /// Settings. The view isn't marked `accessibilityHidden(_:)`: that mark is what leaves an element
    /// with no description at its place, which the accessibility audit reports, for a `Button` as for
    /// a plain view (iPad Air 11-inch (M4) Simulator, iOS 27.2). ``SettingsGear`` has nothing to read.
    var body: some View {
        if isHiddenForQuickMenu {
            SettingsGear()
                .gesture(TapGesture().onEnded { action() })
        } else {
            button
        }
    }

    /// The button, offered to assistive technologies.
    private var button: some View {
        Button(action: action) {
            Label {
                Text("Settings", bundle: .module, comment: "Title of the settings screen, and the camera button that opens it.")
            } icon: {
                Image(systemName: "gearshape")
            }
            .labelStyle(.iconOnly)
            .font(.title3)
            .iconButtonSymbolSize()
        }
        .buttonStyle(NopeIconButtonStyle())
        .accessibilityLabel(Text("Settings", bundle: .module, comment: "Title of the settings screen, and the camera button that opens it."))
    }
}

/// The Settings button's drawing without its button, for ``SettingsButton`` while Q is open. It
/// has no press or pointer effect and no Large Content Viewer: Q's Settings row has those.
struct SettingsGear: View {
    /// Whether night mode is on.
    @Environment(\.isNightMode) private var isNightMode

    /// Whether Increase Contrast is on.
    @Environment(\.colorSchemeContrast) private var contrast

    /// Whether it is drawn with the enabled look (``NopeDrawnEnabled``).
    @NopeDrawnEnabled private var isDrawnEnabled

    /// Creates the drawing.
    init() {}

    /// The gear on the control fill, as ``NopeIconButtonStyle`` draws it.
    var body: some View {
        let appearance = NopeControlAppearance.resolve(
            isSelected: false, idleFill: .control, isDestructive: false, prominence: .standard,
            isEnabled: isDrawnEnabled, isNightMode: isNightMode, increaseContrast: contrast == .increased)
        // The symbol is only a mask: an `Image` would be an element of its own, read "Gear Shape".
        Rectangle()
            .fill(appearance.label)
            .mask { Image(systemName: "gearshape").font(.title3).iconButtonSymbolSize() }
            .frame(width: NopeSize.iconButton, height: NopeSize.iconButton)
            .modifier(NopeControlBackground(appearance: appearance, shape: RoundedRectangle(cornerRadius: NopeSize.iconButton / 2)))
            .nopeHitTarget()
    }
}

/// Brings back the controls hidden by clean view. It sits in the thumbnail's place, so Show
/// Controls is always a visible button, not only a gesture.
///
/// It is the round "C", the first letter of "Controls", as large as Last Photo, whose place it
/// takes (``NopeSize/thumbnail``, 52 points), in every layout (the maintainer's decision of
/// 2026-12-30: "get rid of the control button version with the word written and replace it with
/// the other version everywhere in the app"; before, a capsule with the word, issue #231). It is
/// drawn filled (``NopeControlProminence/filled``,
/// ``NopeControlAppearance/prominent(isNightMode:increaseContrast:drawing:)``): a `#959595` gray
/// with black text with Standard (7.01:1 each way), white with black text with Increase
/// Contrast, the night red with black text in night mode, and the theme's own filled pair in
/// another theme; no ring, and not selected for VoiceOver. The Large Content Viewer shows its
/// name at the larger text sizes.
///
/// VoiceOver reads it as Show Controls; Voice Control answers to "Controls" and "Show
/// Controls". Its spot is on the solid row: below the picture in the stacked layout and the
/// scrolling layout's pinned row, in the trailing column of the column layout, and so in the
/// Lock Screen camera and on the iPhone Duo's displays, which use the same layouts.
struct ShowControlsButton: View {
    /// Turns clean view off.
    let action: () -> Void

    /// Creates the button.
    ///
    /// - Parameter action: Turns clean view off.
    init(action: @escaping () -> Void) {
        self.action = action
    }

    /// The button.
    var body: some View {
        Button(action: action) {
            // The first letter of "Controls", as Q and the A and M of Manual Controls are
            // letters, in their size and weight; the same in every language.
            Text(verbatim: "C").font(NopeFont.q)
        }
        // As large as Last Photo, whose place it takes, so what stands beside it (Pause, the
        // shutter) is as far from it as from Last Photo (the maintainer's decision of
        // 2026-12-30: "the controls button is a different size than the last saved button...
        // the pause button spacing looks off").
        .buttonStyle(NopeIconButtonStyle(size: NopeSize.thumbnail, prominence: .filled))
        .accessibilityShowsLargeContentViewer {
            Text("Show Controls", bundle: .module, comment: "Button and VoiceOver action that brings back the controls hidden by clean view.")
        }
        .accessibilityLabel(
            Text("Show Controls", bundle: .module, comment: "Button and VoiceOver action that brings back the controls hidden by clean view."))
        .accessibilityInputLabels([
            Text("Controls", bundle: .module, comment: "Voice Control name of the round C button that brings back the controls hidden by clean view. VoiceOver reads the button as Show Controls."),
            Text("Show Controls", bundle: .module, comment: "Button and VoiceOver action that brings back the controls hidden by clean view."),
        ])
    }
}

/// Where the ready camera reserves room for the live viewfinder, for ``CameraScreen`` to draw it
/// behind the interface: so night mode's red stays off the picture (issue #61), and so switching
/// night mode or Red Viewfinder never replaces the viewfinder (on a device, its preview layer).
/// Empty outside the ready camera.
struct ViewfinderFrame: PreferenceKey {
    /// Creates the key. It holds no state.
    init() {}

    /// No frame: there is no picture to fill.
    static var defaultValue: ViewfinderAnchors { ViewfinderAnchors() }

    /// Keeps the first frame, the first clip and the first place of the controls reported.
    ///
    /// - Parameters:
    ///   - value: The anchors so far.
    ///   - nextValue: The next anchors reported.
    static func reduce(value: inout ViewfinderAnchors, nextValue: () -> ViewfinderAnchors) {
        let next = nextValue()
        value.frame = value.frame ?? next.frame
        value.clip = value.clip ?? next.clip
        value.controls = value.controls ?? next.controls
    }
}

/// The picture's frame and, when the picture scrolls, the scroll view's frame, which the
/// viewfinder must stay inside: ``CameraScreen`` draws it behind the interface, outside the
/// scroll view, so without the clip it would run past the scroll view's edges into the pinned
/// shutter row or the top of the screen (the scrolling layout at accessibility text sizes).
struct ViewfinderAnchors {
    /// The picture's frame, or `nil` when there is no picture.
    var frame: Anchor<CGRect>?

    /// The frame the picture is seen through, or `nil` when it isn't clipped.
    var clip: Anchor<CGRect>?

    /// Where the main controls are, for the camera's body (issue #449).
    /// `nil` where the layout has them in rows under the picture.
    var controls: SkinControlsPlace?

    /// Creates the anchors.
    ///
    /// - Parameters:
    ///   - frame: The picture's frame.
    ///   - clip: The frame the picture is seen through.
    ///   - controls: Where the main controls are, or `nil` for rows under the picture.
    init(frame: Anchor<CGRect>? = nil, clip: Anchor<CGRect>? = nil, controls: SkinControlsPlace? = nil) {
        self.frame = frame
        self.clip = clip
        self.controls = controls
    }

    /// The part of the picture to show: all of it, or the part inside the clip; empty when the
    /// picture has scrolled out of view.
    ///
    /// - Parameters:
    ///   - frame: The picture's frame.
    ///   - clip: The frame the picture is seen through, or `nil`.
    /// - Returns: The visible frame, in the same coordinates.
    static func visibleFrame(of frame: CGRect, in clip: CGRect?) -> CGRect {
        guard let clip else { return frame }
        let visible = frame.intersection(clip)
        return visible.isNull ? .zero : visible
    }
}

/// The arrangements ``CameraReadyView`` has shown, counted for its layout identifier. A reference,
/// so counting draws nothing again by itself.
@MainActor
private final class LayoutHistory {
    /// The arrangement drawn last, or `nil` before the first.
    private var last: CameraLayout?

    /// How many times the arrangement has changed.
    private var count = 0

    /// Records the arrangement being drawn.
    ///
    /// - Parameter layout: The arrangement being drawn.
    /// - Returns: How many times the arrangement has changed since the first one drawn.
    func changes(showing layout: CameraLayout) -> Int {
        if let last, last != layout { count += 1 }
        last = layout
        return count
    }
}

/// Reports Q's panel's frame in the camera's space
/// (``SwiftUICore/NamedCoordinateSpace/camera``) while it is shown, so the picture's overlay
/// keeps clear of the part it covers (``PictureOverlay``).
///
/// It never clears the frame itself: Q has three placements, and when the device turns with Q
/// open the old placement's reader goes away after the new one has reported. The camera clears
/// the frame when Q closes, and ignores it while Q is closed. A frame the leaving panel reports
/// during its closing transition can be written after that; the panel that opens next reports
/// its own frame as it appears.
struct QuickPanelFrameReader: ViewModifier {
    /// Set to the panel's frame.
    @Binding var frame: CGRect?

    /// Creates the reader.
    ///
    /// - Parameter frame: Set to the panel's frame.
    init(frame: Binding<CGRect?>) {
        _frame = frame
    }

    /// The panel, measured.
    ///
    /// - Parameter content: The panel.
    func body(content: Content) -> some View {
        content
            .onGeometryChange(for: CGRect.self) { $0.frame(in: NamedCoordinateSpace.camera) } action: {
                frame = $0
            }
    }
}

extension View {
    /// Measures the view's height, and measures it again when the text size changes, also if the
    /// height is the same at both sizes: `onGeometryChange` alone tells of a new height only.
    ///
    /// - Parameters:
    ///   - textSize: The text size the view is shown at.
    ///   - action: Takes the height, in points, and the text size it was measured at.
    fileprivate func measuresHeight(
        at textSize: DynamicTypeSize, perform action: @escaping (CGFloat, DynamicTypeSize) -> Void
    ) -> some View {
        background {
            Color.clear
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { action($0, textSize) }
                // A new view for each text size, which tells its first height.
                .id(textSize)
        }
    }
}
