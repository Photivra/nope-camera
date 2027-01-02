import Foundation
import Observation

/// The camera's state machine: the single object an interface talks to.
///
/// Stability: stable since 1.2.
///
/// An interface observes ``state``, ``selectedLens``, ``captureFormat``, ``sessionStatus``,
/// ``captureStatus``, and for the capture feedback ``pendingPhoto`` and ``exposureDimmings``,
/// and sends ``CameraIntent`` values through ``send(_:)``. It also runs ``observeEvents()`` for
/// as long as it is visible. The model asks its ``CaptureBackend`` for
/// facts and decides the next state; the interface holds no rules of its own (AGENTS.md, "One
/// direction of flow").
///
/// The model is isolated to the main actor, so an interface can read its properties directly.
@MainActor
@Observable
public final class CameraModel {
    /// The current camera state. Interfaces render it; only the model changes it.
    public private(set) var state: CameraState = .starting {
        didSet { endFirstStartIfSettled() }
    }

    /// The identifier of the lens in use, once the camera is ready.
    public private(set) var selectedLensID: Lens.ID?

    /// The display the camera screen is shown on, on a device with two displays, as the
    /// interface last said (``CameraIntent/setDisplay(_:)``); `nil` when it isn't known or the
    /// device has one display. Siri, Shortcuts and Switch Camera take the front lens beside it.
    public private(set) var display: Lens.Display?

    /// Whether the camera is running, and if not, why. Meaningful while ``state`` is
    /// ``CameraState/ready(_:)``.
    public internal(set) var sessionStatus: SessionStatus = .stopped {
        didSet { endFirstStartIfSettled() }
    }

    /// Whether the camera is still on its first start since the model was created: `true` from
    /// creation until the first time the state or the camera's status says how the start went,
    /// then `false` for good.
    ///
    /// It ends when ``state`` becomes ``CameraState/needsPermission``,
    /// ``CameraState/permissionDenied`` or ``CameraState/unavailable``, or when ``sessionStatus``
    /// becomes anything other than ``SessionStatus/stopped`` or ``SessionStatus/starting``
    /// (running, failed, interrupted, paused for heat, no picture). A later start (a return from
    /// the background, a lens change, a restart of the camera) never makes it `true` again.
    ///
    /// An interface shows the launch screen's mark for as long as it is `true`, so the first
    /// frames match the launch screen (docs/design/LAUNCH-SCREEN.md, 6.3); after it, the usual
    /// starting indicator. It is in `NopeCore` so the app, the Lock Screen camera and any other
    /// interface read the first start the same way.
    public private(set) var isFirstStart = true

    /// The state of the most recent capture.
    public internal(set) var captureStatus: CaptureStatus = .idle {
        didSet {
            // A new photo, burst or bracket starts afresh.
            if captureStatus == .capturing {
                failedBracket = nil
                saveFailures = nil
            }
            // Earlier photos' results wait while the camera takes the next one (issue #129, step 3).
            saveQueue.isCameraBusy = captureStatus == .capturing
            settlePendingPhoto()
        }
    }

    /// The photo the camera returned that is still being saved, or whose save just failed, or
    /// `nil` (issue #129; design release-1.1.md, 3.2 to 3.4).
    ///
    /// It is set when the camera returns a single photo (a blank picture's retry, a comparison
    /// shot's own photo and each interval photo included) or a bracket, with the newest frame's
    /// preview, and it stays ``PendingPhoto/Phase/saving`` until ``captureStatus`` says how the
    /// save ended: a confirmed save clears it; a failure leaves it ``PendingPhoto/Phase/notSaved``
    /// until the next capture starts, without its preview when the files failed the metadata
    /// check, or until the interface has closed the failure's message
    /// (``dropNotSavedPhoto()``). A press that saved some photos before it failed (a bracket
    /// stopped part-way) clears it, so Last Photo shows the photos saved, as in 1.0.0. A burst's
    /// frames, a focus bracket's and an astro run's set none: the spot shows the neutral Saving
    /// tile while they run, as the design says for a burst.
    ///
    /// While several single photos save (``saveQueue``), it is the newest one the camera
    /// returned: an earlier photo's confirmed save leaves it. A failure reported for several
    /// photos at once (``saveFailures``) shows the newest of them that was not saved.
    ///
    /// It never stands for a saved photo: ``sessionPhotos`` and ``lastPressPhotos`` hold saved
    /// photos only, and ``captureStatus`` keeps its meaning for interfaces that ignore this.
    public internal(set) var pendingPhoto: PendingPhoto?

    /// The single photos the camera has returned whose results aren't reported yet, saved one at
    /// a time in capture order while the next photo can be taken (issue #129, step 3; design
    /// release-1.1.md, 3.4). An interface shows ``SaveQueue/photoCount`` on the Last Photo spot
    /// from 2. Brackets, bursts, series and the comparison shot never wait in it: they start only
    /// when it is empty (``canCapture``).
    public let saveQueue = SaveQueue()

    /// How many photos were not saved of those waiting together, when a failure was reported
    /// while other photos were still saving (issue #129, step 3), or `nil`. It goes with
    /// ``captureStatus`` ``CaptureStatus/failed(_:)``, whose error is the first failure's: an
    /// interface says "2 of 3 photos were not saved: …" with it. `nil` for a failure of one photo
    /// on its own, which is reported as in 1.0.0. Cleared when the next capture starts.
    public internal(set) var saveFailures: SaveFailureCount?

    /// How many captures are under way whose own result something reads from ``captureStatus``
    /// when they end: a photo Siri, Shortcuts or the Apple Watch asked for, and the self-timer's
    /// photo, whose Live Activity reports it. While it is above 0 the shutter's next photo waits
    /// for every save, as in 1.0.0 (``canTakeNextPhoto``), so no other photo's result stands in
    /// ``captureStatus`` when theirs is read: each reports its own photo after its save
    /// (docs/plans/1.1.0.md, 3.5, step 3).
    var ownResultCaptures = 0

    /// The photos the camera has returned since the model was created, for
    /// ``PendingPhoto/number``.
    @ObservationIgnored var returnedPhotoCount = 0

    /// How many exposures have dimmed the picture since the model was created: an interface
    /// dims the picture for a moment each time it grows (design release-1.1.md, 3.2). The rule
    /// is ``CaptureDimming``: at most once in any 0.5 seconds, and never while a burst runs.
    public private(set) var exposureDimmings = 0

    /// The dimming rule's record of the last dimming.
    @ObservationIgnored var dimming = CaptureDimming()

    /// The exposure bracket being taken and saved, or `nil` when none is (docs/design/BRACKETING.md,
    /// section 4, "The card and the shutter").
    public internal(set) var bracketProgress: BracketProgress?

    /// How far the last bracket got when one of its frames couldn't be saved, or `nil`. It goes
    /// with ``captureStatus`` ``CaptureStatus/failed(_:)``: an interface says how many photos were
    /// saved before the error ("Bracket stopped: 2 of 3 photos saved."). Cleared when the next
    /// capture starts.
    public internal(set) var failedBracket: BracketProgress?

    /// The start delay of the bracket, or `nil` for none: the self-timer's delay chosen while a
    /// bracket was on (``bracketDriveMode``). Kept for the session, so choosing Bracket again
    /// keeps it.
    public internal(set) var bracketStartDelay: SelfTimerDelay?

    /// The formats and metadata choices used for the next photo. A Settings screen changes them
    /// through ``SaveSettings`` and ``MetadataSettings``, whose methods hold the rules.
    public var saveSettings = SaveSettings() {
        didSet {
            resolvePictureStyle()
            if saveSettings.formats != oldValue.formats { formatsDidChange() }
            if saveSettings.photoDriveID != oldValue.photoDriveID { lastPhotoDriveProblem = nil }
            // ProRes RAW keeps the lens's correction data only while its detail is on.
            let item = MetadataItem.lensCorrections
            if video.isOn, saveSettings.metadata.isOn(item) != oldValue.metadata.isOn(item) {
                Task { await applyWaitingVideoChanges() }
            }
        }
    }

    /// Why the last photo meant for a drive went to Photos, or `nil`: ``photoDriveProblem``.
    var lastPhotoDriveProblem: PhotoDriveProblem?

    /// The person's picture styles (plan group PS). The interface sets it from its
    /// ``PictureStyles`` whenever the library changes; the chosen style's table then reaches the
    /// next photo through ``SaveSettings/pictureStyle``. Empty, with no room, until it is set.
    public var pictureStyles = PictureStyleLibrary(capacity: 0) {
        didSet { resolvePictureStyle() }
    }

    /// Whether Shutter Sound is on (``NopeSettings/shutterSound``), read when each photo is
    /// requested, so a change applies from the next photo (issue #128). It is for photos taken in
    /// Photo: a photo taken in Video asks for silence whatever this says.
    public var shutterSoundIsOn = false

    /// Location tagging (issue #43), which gives each photo its location while the Location
    /// switch is on, or `nil` when the app has no location service (previews, tests). The app
    /// sets it once.
    public var location: LocationTagging?

    /// Builds, checks and saves each photo, or `nil` when this model can't save (previews).
    let saver: PhotoSaver?

    /// Whether clean view is on: the interface hides every control that isn't essential. Off by
    /// default. Warnings that change what the photo is are never hidden.
    public private(set) var isCleanView = false

    /// Whether the person locked the controls (``CameraIntent/setControlsLocked(_:)``; new in 1.3).
    /// Off by default, never stored, and ended when the app leaves the foreground
    /// (``CameraIntent/setInForeground(_:)``).
    ///
    /// While it is `true` the interface ignores touches, except on the shutter and on the control
    /// that unlocks. The model refuses no intent for it: the shutter, the hardware buttons, the Apple
    /// Watch, Siri and Shortcuts go on working. The one exception is the light press of the capture
    /// button: its pickers are disabled and a pick changes nothing (``captureControlPickers()``), as it
    /// is as easily pressed by accident as the screen. Offer it while ``NopeSettings/offersControlsLock``.
    public internal(set) var areControlsLocked = false

    /// Whether the app is in the foreground, as the interface last said with
    /// ``CameraIntent/setInForeground(_:)``. `true` until it says otherwise.
    public internal(set) var isInForeground = true

    /// The manual and pro controls. Their intents arrive as ``CameraIntent/manual(_:)``.
    public let manual: ManualControlsModel

    /// The drive mode, the self-timer and bursts. Their intents arrive as ``CameraIntent/drive(_:)``.
    public let drive: DriveModel

    /// The device's free storage and battery, for warnings and to stop a burst in time.
    public let deviceStatus: DeviceStatus

    /// The live aids over the viewfinder: histogram, focus peaking and the live camera readout.
    public let live: LiveViewModel

    /// Whether the focus magnifier is shown: an enlarged part of the viewfinder for checking
    /// focus. Off by default. It changes only the preview, never the photo or the camera's zoom.
    public private(set) var isMagnifying = false

    /// The flash and the torch. Their intents arrive as ``CameraIntent/light(_:)``.
    public let light: LightModel

    /// Video: the mode, the settings and the recording (issue #22). Its intents arrive as
    /// ``CameraIntent/video(_:)``.
    public let video: VideoModel

    /// What the camera was last started with in Video, or `nil` in Photo or when it didn't start.
    @ObservationIgnored var runningVideoRequest: VideoRequest?

    /// The refill of ``VideoModel/reservedStorage`` after the last recording, or `nil` before one.
    @ObservationIgnored var reservedStorageFill: Task<Void, Never>?

    /// The wait that applies video changes once the camera is free, or `nil`.
    @ObservationIgnored var videoChangeWait: Task<Void, Never>?

    /// The controls hidden during a recording, which go on Auto when it ends
    /// (``leaveHiddenManualControl(_:)``).
    @ObservationIgnored var manualControlsToLeave: Set<ManualControl> = []

    /// The wait for that recording to end, or `nil`.
    @ObservationIgnored var manualControlsWait: Task<Void, Never>?

    /// The restart for a picture style that changes which files a recording makes, or `nil`.
    @ObservationIgnored var videoLookChange: Task<Void, Never>?

    /// The astro helper (issue #60). Its intents arrive as ``CameraIntent/astro(_:)``.
    public let astro = AstroModel()

    /// What a light press of the capture button offers (the Camera Control; new in 1.3): the
    /// person's choice of items, which arrives as ``CameraIntent/setCaptureControlItems(_:)``,
    /// and the pickers shown for them (``observeCaptureControls()``).
    public let captureControls = CaptureControlsModel()

    /// The bracket type and the focus bracket (``BracketModel``; docs/design/BRACKETING.md,
    /// section 8). The exposure bracket itself is ``ManualControlsModel/bracket``.
    public let bracketing = BracketModel()

    /// The comparison shot (issue #55). Its intents arrive as ``CameraIntent/comparison(_:)``.
    public let comparison: ComparisonModel

    /// This session's saved photos with their compressed previews: the pages of the Last Photo
    /// viewer (docs/design/BUILD-SPEC.md, 3.14). Every save adds to it; leaving the foreground
    /// and ``CameraIntent/releasePhotoPreviews`` release the previews (docs/PRIVACY.md, "Last
    /// photo and its details").
    public let sessionPhotos: SessionPhotos

    /// Counts the person's actions (``CameraIntent/isActivity``) and the photos saved, however
    /// they were taken. An interface watches it to tell ``SeriesScreenKeeper/noteActivity()``,
    /// so Keep Screen On counts from the latest one (issue #97). Only its changes matter.
    public private(set) var activityCount = 0

    /// Counts the person's actions only (``CameraIntent/isActivity``), not the photos saved: a
    /// series' photos are not an action. An interface watches it to close what stays "until the
    /// next action", such as the hint after an assistant's action (docs/design/assistant-access.md,
    /// section 10). Only its changes matter.
    public private(set) var actionCount = 0

    /// The photos the latest press of the shutter saved, in the order saved: one photo, or a
    /// bracket's, burst's or astro run's frames. It also holds the frames saved before a
    /// bracket, burst or run stopped on an error, which ``captureStatus`` then reports only as
    /// ``CaptureStatus/failed(_:)``. Empty from the start of each press until its first save.
    ///
    /// An interface shows Last Photo, its badges and a Not Signed warning from these after a
    /// press ends, so they show the newest saved photo also after a part-way failure.
    public internal(set) var lastPressPhotos: [SavedPhoto] = []

    /// Whether the Last Photo viewer is open, as the interface last said with
    /// ``CameraIntent/setViewerOpen(_:)``. While it is open, a hardware shutter press closes it
    /// and takes no photo (decision V1); the model sets it to `false` then, and when the app
    /// leaves the foreground (decision V7). An interface presents the viewer while it is `true`.
    /// Siri, Shortcuts, the Apple Watch app and a running series still take photos.
    public internal(set) var isViewerOpen = false

    /// Whether the press of a hardware shutter button that is down now closed the viewer, so
    /// its release takes no photo.
    @ObservationIgnored var hardwarePressClosedViewer = false

    /// The app's factory camera, waiting for the camera to be ready, with the settings whose
    /// stored Timer and Burst choices go on top of it (``restoreCamera(from:)``); `nil` once
    /// applied, or when the factory camera is ``CameraSetup/factory``, where the camera already
    /// starts.
    @ObservationIgnored var pendingFactoryCamera: (setup: CameraSetup, settings: NopeSettings)?

    /// The clock the model and everything it owns read: dates from its wall clock, and every
    /// deadline, wait and duration from its monotonic clock (``NopeClock``, issue #107). An
    /// interface reads it to count down to a moment the model publishes, such as
    /// ``IntervalProgress/nextPhotoStart``.
    ///
    /// Replacing it, or a part of it, later changes only what the model itself reads, such as
    /// ``wallClock``; the manual controls and drive modes keep the clock the model was made with.
    @ObservationIgnored public internal(set) var clock: NopeClock

    /// Reads the wall clock of ``clock`` for ``SessionPhoto/takenAt``; setting it replaces that
    /// part of the clock.
    var wallClock: @Sendable () -> Date {
        get { clock.date }
        set { clock.date = newValue }
    }

    /// The person's photo size for each lens (``CameraIntent/setPhotoSizes(_:)``), applied when
    /// the camera starts with a lens. Empty by default: every lens at its default size.
    ///
    /// It is always the sizes the camera was last started with for the selected lens: a change
    /// that would restart the camera while it is busy waits in ``pendingPhotoSizes`` instead
    /// (``photoSizeChangeBlocker``, item 51 of the 1.1.0 release bugs), so a restart for heat or
    /// an error during a series starts the camera as the series' photos ask for.
    public internal(set) var photoSizes: [Lens.ID: PhotoDimensions] = [:]

    /// Photo sizes that arrived while the camera was busy and would have restarted it, applied
    /// when it is free (``setPhotoSizes(_:)``); `nil` when none wait. The newest wins.
    var pendingPhotoSizes: [Lens.ID: PhotoDimensions]?

    /// The wait that applies ``pendingPhotoSizes`` once ``canChangePhotoSize`` is true, or `nil`.
    @ObservationIgnored var pendingPhotoSizeWait: Task<Void, Never>?

    /// Whether a processed photo keeps the camera's geometric distortion correction on, on a lens
    /// that lets apps turn it off (``CameraIntent/setDistortionCorrection(_:)``; decision 211,
    /// item A7). Off until the app sends its value, as the package did before the setting existed.
    ///
    /// It is always the value the camera was last started with: a change that would restart the
    /// camera while it is busy waits in ``pendingDistortionCorrection`` instead, as a photo size
    /// does (``photoSizeChangeBlocker``). So a saved photo's details report what its capture
    /// asked for (``distortionCorrection(of:)``).
    public internal(set) var correctsDistortion = false

    /// The app's choice of a format it added (``CameraIntent/setAddedFormat(_:)``), or `nil` for
    /// the package's own formats, as it is until the app sends one. It applies on a lens that
    /// offers the format (``addedFormat``); on another lens the photo is in the package's format
    /// and the choice is kept for the next lens that offers it.
    ///
    /// It is always the choice the camera was last started with: a change that would restart the
    /// camera while it is busy waits in ``pendingAddedFormatChoice`` instead, as a photo size does
    /// (``photoSizeChangeBlocker``).
    public internal(set) var addedFormatChoice: AddedFormatChoice?

    /// A choice of an added format that arrived while the camera was busy and would have
    /// restarted it, applied when it is free (``setAddedFormat(_:)``); `nil` when none waits. The
    /// outer optional says whether one waits, the inner one is the choice. The newest wins.
    var pendingAddedFormatChoice: AddedFormatChoice??

    /// The wait that applies ``pendingAddedFormatChoice`` once ``canChangePhotoSize`` is true, or
    /// `nil`.
    @ObservationIgnored var pendingAddedFormatWait: Task<Void, Never>?

    /// Whether autofocus moves the lens more slowly in Photo
    /// (``AutoControlIntent/setSmoothsPhotoFocus(_:)``). Off until the app sends its value.
    public internal(set) var smoothsPhotoFocus = false

    /// Whether photos ask the camera to hold the lens steady while they are taken
    /// (``CameraIntent/setLensStabilization(_:)``; ``CaptureRequest/stabilizesLens``). Off until
    /// the app sends its value, as the package took photos before the choice existed.
    public internal(set) var stabilizesLens = false

    /// Whether a processed photo taken with the flash lets the camera reduce red eyes
    /// (``CameraIntent/setRedEyeReduction(_:)``; ``CaptureRequest/reducesRedEye``). Off until the
    /// app sends its value: the package asks every photo for no red-eye reduction unless told
    /// otherwise.
    public internal(set) var reducesRedEye = false

    /// A Distortion Correction value that arrived while the camera was busy and would have
    /// restarted it, applied when it is free (``setDistortionCorrection(_:)``); `nil` when none
    /// waits. The newest wins.
    var pendingDistortionCorrection: Bool?

    /// The wait that applies ``pendingDistortionCorrection`` once ``canChangePhotoSize`` is true,
    /// or `nil`.
    @ObservationIgnored var pendingDistortionCorrectionWait: Task<Void, Never>?

    /// The selected formats the next photo is asked with, for a lens without Bayer RAW
    /// (``Lens/choosing(_:)``): always the ones the camera was last started with where they matter
    /// (``formatsDidChange()``).
    var requestedFormats = SaveSettings().formats

    /// The wait that applies the selected formats once ``canChangePhotoSize`` is true, or `nil`.
    @ObservationIgnored var formatChoiceWait: Task<Void, Never>?

    /// The last heat level the backend reported. Keep Screen On reads it, to dim sooner when the
    /// phone is hot (``KeepScreenOnConditions/heatLevel``, issue #119).
    public private(set) var heatLevel: HeatLevel = .nominal

    /// The hardware the model asks for permission, capabilities and photos.
    let backend: any CaptureBackend

    /// Reads the monotonic clock, to time each capture for the photo's details (issue #53):
    /// ``clock``'s, unless the model was made with the older seconds sleep and its own clock.
    let now: @Sendable () -> ContinuousClock.Instant

    /// Waits ``pauseAfterErrorSeconds`` after a photo of a series fails, for the pause that may
    /// have caused it (`failureWasAPause()`). Tests replace it.
    @ObservationIgnored var pauseAfterErrorSleep: @Sendable () async throws -> Void = {
        try await Task.sleep(for: .seconds(CameraModel.pauseAfterErrorSeconds))
    }

    /// The restarts made after runtime errors (`restartAfterError()`, issue #402).
    @ObservationIgnored var errorRestarts = ErrorRestarts()

    /// The start of the camera in progress and the ones asked for meanwhile (`startSession()`).
    @ObservationIgnored var cameraStarts = CameraStarts()

    /// How many changes of what the camera runs are under way, from the moment one is asked for until the
    /// camera has it. iOS ends a recording whose camera is set up again, so a recording starts only while
    /// this is 0 (``startRecording()``), and a change waits for a recording's end
    /// (``cameraModeChangeBlocker``).
    var cameraChanges = 0

    /// The latest change of the scene phase being applied (``sceneDidChange(isInBackground:)``),
    /// which the next change waits for, so the changes apply in the order they happened.
    @ObservationIgnored var sceneChange: Task<Void, Never>?

    /// The idle pause's rule (issue #179; ``IdlePause``), applied by ``runIdleRules(pauseAfter:)``.
    @ObservationIgnored var idlePause: IdlePause

    /// When the person last did something or a photo was saved (``activityCount``), on the
    /// monotonic clock, as ``runIdleRules(pauseAfter:)`` last saw it: the viewfinder rate counts
    /// its idle time from it (``PreviewRateRule``).
    @ObservationIgnored var lastActivityInstant: ContinuousClock.Instant

    /// The idle pause's stop of the camera while it is under way, or `nil`: a start waits for
    /// it (`startSession()`), so the two reach the camera in order.
    @ObservationIgnored var idlePauseStop: Task<Void, Never>?

    /// Whether something blocked the idle pause, or the camera wasn't running, when the idle
    /// rules last ran: the end of either restarts the idle time (``applyIdleRules()``).
    @ObservationIgnored var idleWasHeld = false

    /// Whether VoiceOver or Switch Control is running, as the interface last said
    /// (``CameraIntent/setAssistiveTechnologyRunning(_:)``). While it is `true` the camera never
    /// pauses for being idle (plan 1.1.0, decision 73).
    public internal(set) var isAssistiveTechnologyRunning = false

    /// What Keep Screen On asks of the idle pause, as the interface last said
    /// (``CameraIntent/setKeepScreenOnHold(_:)``, issue #260): while it holds the camera live
    /// the idle pause waits, and once it releases it the camera pauses with the dimmed screen.
    public internal(set) var keepScreenOnHold = KeepScreenOnIdleHold.none

    /// Whether Keep Screen On released the camera after holding it live and the camera hasn't
    /// paused yet (``applyIdleRules()``): the moment the screen dims. Cleared by the pause, by
    /// any activity and by a new hold, so a release left over from before a resume never pauses
    /// the camera again.
    @ObservationIgnored var pausesForKeepScreenOn = false

    /// Whether the Light Meter page is open, as the interface last said
    /// (``CameraIntent/setLightMeterOpen(_:)``). The camera never pauses for being idle then.
    public internal(set) var isLightMeterOpen = false

    /// Whether the Apple Watch app is in use: a ``WatchCommandServer`` serves it and the watch app
    /// is reachable. The camera never pauses for being idle then (docs/design/release-1.1.md, 37.3).
    public internal(set) var isWatchInUse = false

    /// The viewfinder rate last asked of a ``PreviewRateBackend`` (plan 1.1.0, 3.56, part 6), or
    /// ``PreviewRate/full`` while the camera isn't running, when the backend is at its full rate
    /// by itself.
    public internal(set) var previewRate: PreviewRate = .full

    /// How many times the camera has said an exposure started (``CaptureEvent/exposureStarted``)
    /// since the model was created: a burst at Fast starts its next request once the current
    /// frame's exposure has begun (plan 1.1.0, 3.56, part 1; ``CaptureQueue``).
    @ObservationIgnored var exposureStartCount = 0

    /// The burst's wait for an exposure to start or a request to return, or `nil`.
    @ObservationIgnored var exposureWait: ExposureWait?

    /// The device's memory, in bytes, which bounds how many burst frames may wait to be saved
    /// (``SaveBufferPolicy``). `ProcessInfo.physicalMemory` unless a test sets another.
    @ObservationIgnored var physicalMemory: UInt64 = ProcessInfo.processInfo.physicalMemory

    /// Whether a burst keeps only one frame waiting to be saved, as in 1.0.0
    /// (``SaveBufferPolicy/fewestFrames``), whatever the device's memory. The Lock Screen camera
    /// sets it: it runs as an extension, whose memory limit is not the app's and is not measured
    /// yet (device check 28), and a frame waiting in memory is lost if the system ends the
    /// extension.
    @ObservationIgnored public var keepsOneBurstFrameWaiting = false

    /// The device screen's long side, in pixels (`UIScreen.nativeBounds`), which the app sets: a
    /// burst's frames get previews of this size (``BurstPreviewSize``). `nil` until set: every
    /// frame then gets the full size.
    @ObservationIgnored public var screenPixelSize: Int?

    /// The app's lists and limits for the controls (decision 211, item A17), as the model was
    /// made with: what the brackets, the astro run and Interval Shooting offer, the most frames of
    /// a burst, the torch's levels and the longest preset name. An interface lists its choices
    /// from them.
    public let driveOptions: DriveOptions

    /// The app's timings and warning thresholds (decision 211, item A18), as the model was made
    /// with: the idle pause, the viewfinder's idle delays, the storage and battery warnings, the
    /// level a series stops at, the dimmed screen and the Live Activity's times. An interface
    /// reads them to say what the model does, such as the battery level a series stops at.
    public let timingOptions: TimingOptions

    /// Makes a share's random file name (``ShareCopy/start(files:photo:setting:neutralFileNames:random:)``):
    /// ``NeutralFileName/make()`` unless a test sets another, as the UI tests do to show one name
    /// whole in the share step (`-NopeSimulatedShareName`, Debug only).
    @ObservationIgnored @_spi(NopeInternals) public var makesShareName: () -> String = NeutralFileName.make

    /// Creates a model in the ``CameraState/starting`` state.
    ///
    /// - Parameters:
    ///   - driveOptions: The app's lists and limits for the controls (decision 211, item A17):
    ///     the brackets', the astro run's and Interval Shooting's choices, the most frames of a
    ///     burst, the torch's levels and the longest preset name. Required: the package has no
    ///     default.
    ///   - timingOptions: The app's timings and warning thresholds (decision 211, item A18):
    ///     the idle pause, the viewfinder's idle delays, the storage and battery warnings and the
    ///     level a series stops at. Required: the package has no default.
    ///   - backend: The hardware, or a ``SimulatedCaptureBackend`` in tests and previews.
    ///   - saver: The save pipeline. Without one, every photo ends in
    ///     ``CaptureError/savingUnavailable`` and nothing is saved.
    ///   - clock: The wall and monotonic clocks, and the wait, for everything the model times:
    ///     interval photos, timed series, self-timer ticks, Slow bursts and each capture.
    ///     ``NopeClock/system`` by default; tests pass one they move.
    ///   - deviceStatusReader: Reads the free storage and battery, or `nil` for no warnings.
    ///
    /// A ``ManualCaptureBackend`` also gets manual controls (``manual``), and a
    /// ``LightCaptureBackend`` a torch (``light``).
    public convenience init(
        driveOptions: DriveOptions, timingOptions: TimingOptions, backend: any CaptureBackend, saver: PhotoSaver? = nil, clock: NopeClock = .system,
        deviceStatusReader: (any DeviceStatusReading)? = nil
    ) {
        self.init(
            driveOptions: driveOptions, timingOptions: timingOptions, backend: backend, saver: saver, clock: clock, measuredBy: clock.now,
            deviceStatusReader: deviceStatusReader)
    }

    /// Creates a model whose waits are a sleep of a number of seconds, as tests written before
    /// ``NopeClock`` pass (``NopeClock/stepped(by:now:)``).
    ///
    /// The waits move the clock's own monotonic time by what they asked for, so deadlines are
    /// reached in step with the sleep. Each capture, and the camera's readings, are still timed
    /// with `now`.
    ///
    /// - Parameters:
    ///   - driveOptions: The app's lists and limits for the controls.
    ///   - timingOptions: The app's timings and warning thresholds.
    ///   - backend: The hardware.
    ///   - saver: The save pipeline.
    ///   - sleep: Waits a number of seconds, throwing when cancelled.
    ///   - now: Reads a monotonic clock, or `nil` for the system's. When given, the waits read it
    ///     too, and the sleep must move it.
    ///   - deviceStatusReader: Reads the free storage and battery, or `nil` for no warnings.
    convenience init(
        driveOptions: DriveOptions, timingOptions: TimingOptions, backend: any CaptureBackend, saver: PhotoSaver? = nil,
        sleep: @escaping @Sendable (Double) async throws -> Void,
        now: (@Sendable () -> ContinuousClock.Instant)? = nil,
        deviceStatusReader: (any DeviceStatusReading)? = nil
    ) {
        self.init(
            driveOptions: driveOptions, timingOptions: timingOptions, backend: backend, saver: saver, clock: .stepped(by: sleep, now: now), measuredBy: now ?? { .now },
            deviceStatusReader: deviceStatusReader)
    }

    /// Creates a model whose monotonic clock is `now`, as tests that time captures pass; its
    /// wall clock and waits are the system's.
    ///
    /// - Parameters:
    ///   - driveOptions: The app's lists and limits for the controls.
    ///   - timingOptions: The app's timings and warning thresholds.
    ///   - backend: The hardware.
    ///   - saver: The save pipeline.
    ///   - now: Reads the monotonic clock.
    ///   - deviceStatusReader: Reads the free storage and battery, or `nil` for no warnings.
    convenience init(
        driveOptions: DriveOptions, timingOptions: TimingOptions, backend: any CaptureBackend, saver: PhotoSaver? = nil,
        now: @escaping @Sendable () -> ContinuousClock.Instant, deviceStatusReader: (any DeviceStatusReading)? = nil
    ) {
        self.init(
            driveOptions: driveOptions, timingOptions: timingOptions, backend: backend, saver: saver, clock: NopeClock(now: now),
            deviceStatusReader: deviceStatusReader)
    }

    /// Creates a model in the ``CameraState/starting`` state.
    ///
    /// - Parameters:
    ///   - driveOptions: The app's lists and limits for the controls.
    ///   - timingOptions: The app's timings and warning thresholds.
    ///   - backend: The hardware.
    ///   - saver: The save pipeline.
    ///   - clock: The clock for dates, deadlines and waits.
    ///   - measure: Reads the monotonic clock that times each capture, a burst's rate and the
    ///     camera's readings.
    ///   - deviceStatusReader: Reads the free storage and battery, or `nil` for no warnings.
    init(
        driveOptions: DriveOptions, timingOptions: TimingOptions, backend: any CaptureBackend, saver: PhotoSaver?, clock: NopeClock,
        measuredBy measure: @escaping @Sendable () -> ContinuousClock.Instant,
        deviceStatusReader: (any DeviceStatusReading)?
    ) {
        self.driveOptions = driveOptions
        self.timingOptions = timingOptions
        self.backend = backend
        self.saver = saver
        self.clock = clock
        now = measure
        idlePause = IdlePause(lastActivity: measure(), pauseAfter: timingOptions.idlePause)
        lastActivityInstant = measure()
        manual = ManualControlsModel(
            driveOptions: driveOptions, backend: backend as? any ManualCaptureBackend, clock: clock, measuredBy: measure)
        manual.steadyHintQuietTime = timingOptions.steadyHintQuietTime
        manual.flickerHintQuietTime = timingOptions.flickerHintQuietTime
        manual.tooBrightHintQuietTime = timingOptions.tooBrightHintQuietTime
        manual.closeUpHintQuietTime = timingOptions.closeUpHintQuietTime
        manual.recordingLockSettleTime = timingOptions.recordingLockSettleTime
        drive = DriveModel(clock: clock, measuredBy: measure)
        deviceStatus = DeviceStatus(reader: deviceStatusReader, timing: timingOptions)
        live = LiveViewModel(backend: backend as? any LiveViewBackend)
        light = LightModel(backend: backend as? any LightCaptureBackend)
        video = VideoModel(backend: backend as? any VideoCaptureBackend)
        comparison = ComparisonModel(backend: backend as? any ComparisonCaptureBackend)
        sessionPhotos = SessionPhotos(saver: saver)
        deviceStatus.photoDrive = { [weak self] in self?.photoDrive }
        video.didSave = { [weak self] recording in self?.keepInSession(recording) }
        video.recordingDidEnd = { [weak self] in self?.manual.endHoldForRecording() }
        video.saveDidEnd = { [weak self] in self?.fillReservedStorage() }
    }

    /// The handle the app turns into the live viewfinder, or `nil` when there is no video.
    public var previewSource: (any CameraPreviewSource)? {
        backend.previewSource
    }

    /// The device's capabilities while ``state`` is ``CameraState/ready(_:)``, otherwise `nil`.
    public var capabilities: DeviceCapabilities? {
        guard case .ready(let capabilities) = state else { return nil }
        return capabilities
    }

    /// The distortion correction of the lens a photo was taken with, for its details (issue #80),
    /// or `nil` when the lens isn't known.
    ///
    /// The camera's correction is a setting of the running camera, which a change of
    /// ``correctsDistortion`` restarts only once no photo is being taken or saved, so the value
    /// now is the one the photo was taken with.
    ///
    /// - Parameter photo: A captured photo.
    /// - Returns: The lens's ``Lens/distortionCorrection`` with ``correctsDistortion`` applied
    ///   (``DistortionCorrection/applying(correctsDistortion:)``).
    func distortionCorrection(of photo: CapturedPhoto) -> DistortionCorrection? {
        capabilities?.lens(withID: photo.lensID)?.distortionCorrection.applying(correctsDistortion: correctsDistortion)
    }

    /// The selected lens's distortion correction for its next photo, for the processing note
    /// (issue #80; decision 211, item A7), or `nil` before the camera is ready and while the next
    /// photo is in a format the app added (``addedFormat``), whose own capture code configures
    /// the camera: the package can't say what that photo gets.
    ///
    /// When the next photo is Bayer RAW, the setting doesn't apply ("RAW photo captures never have
    /// GDC applied", `AVCaptureDevice.h`), so the lens's own value is given unchanged, as the
    /// camera is configured the same either way.
    public var selectedLensDistortionCorrection: DistortionCorrection? {
        guard let lens = selectedLens else { return nil }
        switch captureFormat {
        case .processedFallback: return lens.distortionCorrection.applying(correctsDistortion: correctsDistortion)
        case .added: return nil
        default: return lens.distortionCorrection
        }
    }

    /// The lens in use, or `nil` before the camera is ready.
    public var selectedLens: Lens? {
        guard let selectedLensID else { return nil }
        return capabilities?.lens(withID: selectedLensID)
    }

    /// The format the next photo will have: Bayer RAW, the labeled processed fallback, or the
    /// format the app added and chose, on a lens that offers it (``addedFormat``).
    /// `nil` before the camera is ready.
    public var captureFormat: CaptureFormat? {
        selectedLens.map { captureRequest(for: $0).format }
    }

    /// Whether any capture can start now: the camera is running, no photo is being taken or
    /// saved, and the compare view isn't open. Siri, Shortcuts, the Apple Watch, the self-timer,
    /// brackets, bursts and series start only while it is `true`; a single photo from the shutter
    /// may also start while earlier photos save (``canTakeNextPhoto``).
    ///
    /// Also `false` for the moment between the last waiting photo's result and the report of a
    /// failure held for the photos before it (``SaveQueue/holdsFailure``), so no capture starts
    /// under that report.
    ///
    /// Never `true` in Video, where the shutter records (``canStartRecording``).
    public var canCapture: Bool {
        !video.isOn && sessionStatus.canCapture && captureStatus != .capturing && captureStatus != .saving && saveQueue.isEmpty
            && !saveQueue.holdsFailure && !comparison.isPresented
    }

    /// Whether the shutter's next photo can be taken now (issue #129, step 3): whenever a capture
    /// can start (``canCapture``), and also while earlier single photos save, as soon as the
    /// camera has returned the last one, when the next press takes one photo and the photos
    /// waiting are under the limit (``SaveQueue/hasRoom(nextPhotoSize:)``, decision 10). Not after
    /// a failure until the photos behind it have their results, and not while a photo that Siri,
    /// Shortcuts, the Apple Watch or the self-timer took is being taken or saved: those report
    /// their own photo's result, so no other photo joins it.
    ///
    /// An interface enables the shutter while it is `true` (``canPressShutter``). At the limit
    /// the shutter looks and reads as it does during a save in 1.0.0 (design release-1.1.md, 3.4).
    @_spi(NopeInternals) public var canTakeNextPhoto: Bool {
        if saveQueue.isEmpty { return canCapture }
        guard !video.isOn, sessionStatus.canCapture, captureStatus != .capturing, !comparison.isPresented, nextPressTakesOnePhoto,
            ownResultCaptures == 0
        else { return false }
        return saveQueue.hasRoom(nextPhotoSize: selectedLens.flatMap { $0.photoSize(for: photoSizes[$0.id]) })
    }

    /// Whether the shutter's next press takes one plain photo, the only capture that may wait in
    /// ``saveQueue``: the Single drive mode, with no bracket, focus bracket, comparison shot,
    /// astro helper, series or countdown.
    private var nextPressTakesOnePhoto: Bool {
        drive.mode == .single && !drive.isBusy && manual.bracket == nil && manual.intervalProgress == nil
            && !isFocusBracketOn && !bracketing.isRunning && !astro.isOn && !comparisonAppliesToNextPhoto
    }

    /// Handles one intent from the interface and updates the model's state.
    ///
    /// - Parameter intent: What the interface asks for.
    ///
    /// Side effects: ``CameraIntent/requestPermission`` may show the system camera prompt;
    /// ``CameraIntent/start``, ``CameraIntent/requestPermission`` and
    /// ``CameraIntent/selectLens(_:)`` start or reconfigure the camera (a lens change only while
    /// ``canChangeLens`` is true);
    /// ``CameraIntent/capture`` takes a photo and, once it passes the metadata read-back, adds
    /// it to Photos (which may show the add-only Photos prompt), or applies the drive mode
    /// (``pressShutter()``).
    public func send(_ intent: CameraIntent) async {
        if intent.isActivity { countAction() }
        switch intent {
        case .start:
            await resolve(await backend.currentPermission())
        case .requestPermission:
            await resolve(await backend.requestPermission())
        case .selectLens(let id):
            // A range end set on one lens means nothing on another.
            if bracketing.rangeEditing != nil { await handle(BracketIntent.finishSettingRange(keeps: false)) }
            await selectLens(id)
        case .capture:
            await pressShutter()
        case .manual(let intent):
            if case .startInterval = intent, intervalBlocker != nil || video.isOn { return }
            if intent.measuresWhiteBalance, recordingHoldsWhiteBalance { return }
            await manual.handle(intent, capture: intervalCapture)
            await manualControlsDidChange(after: intent)
            bracketDidChange(after: intent)
        case .setCleanView(let isOn):
            isCleanView = isOn
        case .setControlsLocked(let isLocked):
            areControlsLocked = isLocked
        case .drive(let intent):
            await handle(intent)
        case .auto(let intent):
            await handleAuto(intent)
        case .light(let intent):
            if !astroRefuses(intent) { await light.handle(intent) }
        case .astro(let intent):
            await handle(intent)
        case .bracket(let intent):
            await handle(intent)
        case .comparison(let intent):
            comparison.handle(intent)
        case .video(let intent):
            await handle(intent)
        case .setPhotoSizes(let sizes):
            await setPhotoSizes(sizes)
        case .setDistortionCorrection(let isOn):
            await setDistortionCorrection(isOn)
        case .setLensStabilization(let isOn):
            stabilizesLens = isOn
            manual.setStabilizesLens(isOn)
        case .setRedEyeReduction(let isOn):
            reducesRedEye = isOn
        case .setCaptureControlItems(let items):
            captureControls.items = CaptureControlItem.ordered(items)
        case .setAddedFormat(let choice):
            await setAddedFormat(choice)
        case .setInForeground(let isInForeground):
            setInForeground(isInForeground)
            if isInForeground { await askDeferredMicrophoneQuestion() }
            // Privacy: the previews don't outlast the visit, and the viewer closes
            // (docs/PRIVACY.md; BUILD-SPEC.md, decision V7).
            if !isInForeground {
                // Nothing records in the background (AGENTS.md, "Battery"): what was recorded is
                // finished and saved.
                await video.requestStop(.leftForeground)
                isViewerOpen = false
                sessionPhotos.releasePreviews()
                clearReleasedPhotos()
                pendingPhoto?.preview = nil
                saveQueue.dropPreviews()
                // A shutter held down as the app left may never report coming up (issue #101).
                cancelShutterHolds()
            }
        case .dismissFailure:
            dropNotSavedPhoto()
        case .clearReleasedPhotos:
            clearReleasedPhotos()
        case .releasePhotoPreviews:
            sessionPhotos.releasePreviews()
            // Fewer photos wait to be saved while memory is low (decision 10).
            saveQueue.memoryIsLow()
        case .setViewerOpen(let isOpen):
            isViewerOpen = isOpen
        case .resumeCamera:
            if case .failed = sessionStatus {
                await retryAfterFailure()
            } else {
                await resumeFromIdlePause(by: .touch)
            }
        case .setAssistiveTechnologyRunning(let isRunning):
            isAssistiveTechnologyRunning = isRunning
        case .setKeepScreenOnHold(let hold):
            // Only the change from holding to released is the screen dimming now.
            pausesForKeepScreenOn = keepScreenOnHold == .holdsLive && hold == .released
            keepScreenOnHold = hold
        case .setLightMeterOpen(let isOpen):
            isLightMeterOpen = isOpen
            await manual.setLightMeterOpen(isOpen)
        case .setDisplay(let display):
            self.display = display
            let lenses = capabilities?.lenses ?? []
            if let id = CameraSwitch.lensFollowing(display: display, lenses: lenses, selected: selectedLens) {
                await selectLens(id)
            }
        }
        await endStaleRangeEditing()
    }

    /// Counts one of the person's actions (``CameraIntent/isActivity``): in ``activityCount``
    /// and ``actionCount``.
    func countAction() {
        activityCount += 1
        actionCount += 1
    }

    /// Applies the backend's events until its stream ends. Run it for as long as the camera
    /// screen is visible, for example in a SwiftUI `.task`.
    public func observeEvents() async {
        for await event in backend.events {
            await handle(event)
        }
    }

    /// Applies one event from the backend.
    ///
    /// - Parameter event: What happened to the camera.
    ///
    /// Side effects: may stop the camera when the device is critically hot, and restart it when
    /// it cools down or after a runtime error.
    private func handle(_ event: CaptureEvent) async {
        switch event {
        case .interrupted(let reason):
            await video.requestStop(.interrupted(reason))
            sessionStatus = .interrupted(reason)
            await light.cameraDidPause()
        case .interruptionEnded:
            guard case .interrupted = sessionStatus else { return }
            guard !errorRestarts.isOwed else {
                // A runtime error stopped the camera, so it doesn't come back by itself.
                await startSession()
                return
            }
            sessionStatus = .running
            // The camera runs again without a new start, so the light must learn it here: left
            // out, a light asked for after any interruption (a call, or a return from the
            // background) stayed "pending" and never reached the hardware (issue #75).
            await light.sessionDidStart()
        case .heat(let level):
            await applyHeat(level)
        case .recordingFinished(let movie):
            video.didFinish(movie)
            // The free space the next recording has, once this one is saved.
            Task {
                await video.save?.value
                await video.readDrives()
                deviceStatus.refresh()
            }
        case .recordingFailed(let error):
            // The camera may notice a drive pulled out before the list of drives does.
            if !video.driveFiles.isEmpty { await video.readDrives() }
            video.didFail(error)
        case .failed:
            await video.requestStop(.cameraStopped)
            // Apple's guidance for runtime errors such as a media services reset is to restart
            // the session (AVCaptureSession.runtimeErrorNotification), here a limited number of
            // times (issue #402).
            await restartAfterError()
        case .subjectAreaChanged:
            await manual.subjectAreaDidChange()
        case .torchUnavailable:
            light.systemMadeTorchUnavailable()
        case .exposureStarted:
            exposureStarted()
            if dimming.exposureStarted(at: now(), isBurstRunning: drive.burstProgress != nil) { exposureDimmings += 1 }
        }
    }

    /// The lens to suggest when the subject seems closer than the selected lens can focus: the
    /// ultra wide lens that can autofocus (``DeviceCapabilities/closeUpFocusLens``), from the
    /// wide or a telephoto lens, while ``ManualControlsModel/suggestsCloseUpLens`` is true. `nil`
    /// otherwise. An interface offers a button to switch; the app never switches on its own
    /// (issue #51).
    ///
    /// Always `nil` while the person's setting is off (``SaveSettings/showsCloseUpHint``). Closing
    /// the hint (``AutoControlIntent/dismissCloseUpSuggestion``) hides it for at least
    /// ``TimingOptions/closeUpHintQuietTime``, through lens changes too.
    ///
    /// When both lenses report their closest focus distance (``Lens/minimumFocusDistance``),
    /// the ultra wide lens is offered only if it focuses closer, so the advice can help. When
    /// either doesn't report one, it is still offered: whether the reported distances can be
    /// relied on is device check C2 (docs/TESTING.md).
    public var closeUpLens: Lens? {
        guard saveSettings.showsCloseUpHint, manual.suggestsCloseUpLens, let selected = selectedLens, selected.kind == .wide || selected.kind == .telephoto,
            let ultraWide = capabilities?.closeUpFocusLens
        else { return nil }
        if let closest = ultraWide.minimumFocusDistance, let current = selected.minimumFocusDistance, closest >= current {
            return nil
        }
        return ultraWide
    }

    /// Handles an aid that works in full auto too.
    ///
    /// - Parameter intent: The intent.
    ///
    /// Side effects: may refocus or re-expose the camera.
    private func handleAuto(_ intent: AutoControlIntent) async {
        switch intent {
        case .focusAndExpose(let point) where bracketing.rangeEditing != nil:
            // While an end of a focus bracket's range is set, a tap focuses there once.
            await handle(BracketIntent.focusRange(at: point))
        case .focusAndExpose(let point):
            await focus(at: point, locks: false)
        case .lockFocusAndExposure(let point):
            await focus(at: point ?? manual.focusTarget?.viewfinderPoint ?? .center, locks: true)
        case .unlockFocusAndExposure:
            await manual.unlockFocus()
        case .moveMeteringSpot(let point):
            // The Light Meter's picture shows the viewfinder's frame, so its point converts as a
            // tap on the viewfinder does.
            guard let devicePoint = previewSource.map({ $0.devicePoint(forViewfinderPoint: point) }) ?? point else {
                return
            }
            await manual.moveMeteringSpot(to: point, devicePoint: devicePoint)
        case .setExposureCompensation(let value):
            await manual.setExposureCompensation(value)
        case .stepExposureCompensation(let steps):
            await manual.stepExposureCompensation(by: steps)
        case .setNearFocusLimit(let isOn):
            await manual.setNearFocusLimit(isOn)
        case .setFarFocusLimit(let isOn):
            await manual.setFarFocusLimit(isOn)
        case .setFollowsFaces(let isOn):
            await manual.setFollowsFaces(isOn)
        case .setSmoothsPhotoFocus(let isOn):
            smoothsPhotoFocus = isOn
            if !video.isOn { await manual.setSmoothsFocus(isOn) }
        case .setFastShutter(let choice):
            await manual.setFastShutter(choice)
        case .dismissCloseUpSuggestion:
            manual.dismissCloseUpSuggestion()
        case .dismissSteadyHint:
            manual.dismissSteadyHint()
        case .dismissFlickerHint:
            manual.dismissFlickerHint()
        case .dismissTooBrightHint:
            manual.dismissTooBrightHint()
        case .setMagnifier(let isOn):
            isMagnifying = isOn
        }
    }

    /// Aims focus and exposure at a viewfinder point, converted to the camera's coordinates by
    /// the preview. A backend without a preview has no rotation, so the point is used as it is.
    ///
    /// - Parameters:
    ///   - point: The point in the viewfinder.
    ///   - locks: Whether to lock focus and exposure there.
    private func focus(at point: FramePoint, locks: Bool) async {
        let devicePoint = previewSource.map { $0.devicePoint(forViewfinderPoint: point) } ?? point
        guard let devicePoint else { return }
        await manual.focus(at: point, devicePoint: devicePoint, locks: locks)
    }

    /// Pauses the camera at a critical heat level and resumes it when the device cools down.
    ///
    /// - Parameter level: The new heat level.
    private func applyHeat(_ level: HeatLevel) async {
        heatLevel = level
        if level.requiresPause {
            guard sessionStatus != .pausedForHeat, selectedLensID != nil else { return }
            await video.requestStop(.tooHot)
            sessionStatus = .pausedForHeat
            await light.cameraDidPause()
            video.sound.cameraChanges(recordsSound: false)
            await backend.stopSession()
        } else if sessionStatus == .pausedForHeat {
            await startSession()
        }
    }

    /// Ends the first start (``isFirstStart``) once the state or the camera's status says how
    /// it went. Called after every change of ``state`` and ``sessionStatus``.
    private func endFirstStartIfSettled() {
        guard isFirstStart else { return }
        let stateSettled =
            switch state {
            case .needsPermission, .permissionDenied, .unavailable: true
            case .starting, .ready: false
            }
        let sessionSettled = sessionStatus != .stopped && sessionStatus != .starting
        if stateSettled || sessionSettled { isFirstStart = false }
    }

    /// Moves to the state that matches a permission, discovering capabilities and starting the
    /// camera when allowed.
    ///
    /// - Parameter permission: The permission the backend just reported.
    private func resolve(_ permission: CameraPermission) async {
        switch permission {
        case .notDetermined:
            state = .needsPermission
        case .denied, .restricted:
            state = .permissionDenied
        case .authorized:
            let capabilities = await backend.deviceCapabilities()
            guard let lens = capabilities.defaultLens else {
                state = .unavailable
                return
            }
            await discoverVideo()
            state = .ready(capabilities)
            selectedLensID = lens.id
            deviceStatus.refresh()
            await startSession()
            await applyPendingFactoryCamera()
        }
    }

    /// Switches to another lens, ignoring unknown identifiers, the lens already in use, and any
    /// request while the lens can't be changed (``canChangeLens``, issue #96).
    ///
    /// - Parameter id: The lens to switch to.
    private func selectLens(_ id: Lens.ID) async {
        guard canChangeLens, id != selectedLensID, capabilities?.lens(withID: id) != nil else { return }
        let hadBracket = manual.bracket != nil
        selectedLensID = id
        // Another lens is a new try, with every restart after an error available again.
        errorRestarts.count = 0
        await startSession()
        lensDidChange(hadBracket: hadBracket)
        await astroLensDidChange()
    }

    /// The request for `lens`: the one place the camera's start and every photo build their
    /// request, so a photo always asks for the photo size the camera was started with.
    ///
    /// The size is the person's choice for the lens (``photoSizes``, through
    /// ``Lens/photoSize(for:)``). The backend takes a photo only when its request configures the
    /// camera as the last start did (`AVFoundationCaptureBackend.capturePhoto(_:)` compares
    /// `CapturePolicy.sessionConfiguration(for:)`, which includes the size, and throws
    /// ``CaptureError/notRunning`` otherwise) rather than reconfiguring the camera between the
    /// viewfinder and the photo.
    ///
    /// - Parameters:
    ///   - lens: The lens; the selected one.
    ///   - metadata: The metadata plan. Defaults to ``CaptureRequest/unkeptPlan``, which starting
    ///     the camera uses: the session is not configured by it.
    ///   - flashMode: When the flash fires. Defaults to off.
    /// - Returns: The request, asking for silence while ``shutterSoundIsOn`` is off or the camera
    ///   is in Video, and for lens stabilization while ``stabilizesLens`` is on and the camera is
    ///   in Photo: a photo taken in Video is taken as the recording allows, and always asks for
    ///   silence, so that the shutter sound is not in the recording's sound (the maintainer's
    ///   decision of 2026-12-28). Where the system requires the sound, it still plays
    ///   (``ShutterSoundState``). The session is not configured by the silence, the flash or the
    ///   stabilization either; they apply per photo.
    func captureRequest(for lens: Lens, metadata: MetadataPlan = CaptureRequest.unkeptPlan, flashMode: FlashMode = .off)
        -> CaptureRequest
    {
        CaptureRequest(
            lens: lens.choosing(requestedFormats), metadata: metadata, flashMode: flashMode, photoSize: lens.photoSize(for: photoSizes[lens.id]),
            silent: !shutterSoundIsOn || video.isOn, correctsDistortion: correctsDistortion,
            stabilizesLens: stabilizesLens && !video.isOn, reducesRedEye: reducesRedEye,
            preference: backend.capturePreference,
            // Video takes its photos in the format the camera reports for the recording.
            addedFormat: video.isOn ? nil : addedFormatChoice)
    }

    /// Starts or reconfigures the camera for the selected lens, unless the device is too hot.
    ///
    /// One start runs at a time. Asked for while another runs (the lens, the mode and the format
    /// changed quickly after each other), the camera is started once more when that one ends, with
    /// what is chosen by then, and every caller returns after the last start. Left to overlap, the
    /// older start could configure the camera last, or its error could be shown over a camera that
    /// runs.
    func startSession() async {
        cameraChanges += 1
        defer { cameraChanges -= 1 }
        // This start takes the place of a restart that waits after a runtime error.
        errorRestarts.cameraStarts()
        guard !cameraStarts.isRunning else {
            cameraStarts.isAskedAgain = true
            await withCheckedContinuation { cameraStarts.waiting.append($0) }
            return
        }
        cameraStarts.isRunning = true
        repeat {
            cameraStarts.isAskedAgain = false
            await startSessionOnce()
        } while cameraStarts.isAskedAgain
        let waiting = cameraStarts.waiting
        cameraStarts = CameraStarts()
        for caller in waiting { caller.resume() }
    }

    /// Makes one start of ``startSession()``. When another was asked for meanwhile, this one's result
    /// is dropped: the camera's controls and status follow the last.
    ///
    /// A camera that couldn't be configured is stopped: it could still run as it was before, with its
    /// picture behind the message that it couldn't start.
    private func startSessionOnce() async {
        // An idle pause still stopping the camera ends first; left out, its stop could arrive
        // after this start and leave the camera stopped while the status says it runs.
        if let stop = idlePauseStop { await stop.value }
        guard let lens = selectedLens else { return }
        guard !heatLevel.requiresPause else {
            sessionStatus = .pausedForHeat
            return
        }
        sessionStatus = .starting
        // Every start puts the viewfinder back at its full rate (`SystemCaptureHardware`).
        previewRate = .full
        // In Video the controls offer the video format's ranges.
        let last = video.plan ?? (video.isOn ? video.planOfWaitingShutter : nil)
        video.plan = video.isOn ? video.plan(for: lens) : nil
        if video.isOn { video.planOfWaitingShutter = nil }
        if video.settings.keepsShutterAngle, let last, let plan = video.plan {
            manual.keepShutterAngle(from: last, to: plan)
        }
        manual.matchingShutter = video.plan?.matchingShutter
        // The exposure bracket uses the camera's own bracket call, which an added format has none of.
        manual.takesExposureBrackets = addedFormat == nil
        manual.lensWillStart(video.plan?.lens(lens) ?? lens)
        light.lensWillStart(lens)
        do {
            try await startBackend(for: lens)
            guard !cameraStarts.isAskedAgain else { return }
            // An interruption or heat event may have arrived while starting; it wins.
            if sessionStatus == .starting { sessionStatus = .running }
            // Starting the camera returns its controls to automatic; apply the manual ones again.
            await manual.sessionDidStart()
            await light.sessionDidStart()
            followVideoLook()
        } catch {
            guard !cameraStarts.isAskedAgain else { return }
            // The end of an interruption, such as a return from another app, then starts the camera
            // instead of only saying that it runs.
            errorRestarts.isOwed = true
            sessionStatus = .failed(error)
            // The camera didn't start, so a light waiting for it is turned off rather than left
            // waiting (issue #75).
            await light.cameraDidPause()
            video.sound.cameraChanges(recordsSound: false)
            await backend.stopSession()
        }
    }

    /// Takes one photo with the selected lens, if the camera can capture now, or the exposure
    /// bracket (``ManualControlsModel/bracket``) when one is on. A photo of an interval series is
    /// always a single photo (docs/design/BRACKETING.md, decision 3).
    ///
    /// A blank photo (``CaptureError/blankPicture``) is never kept: the model restarts the
    /// camera once and takes the photo again (`recoverFromBlankPicture(_:settings:)`).
    ///
    /// A bracket's frames are planned around the camera's exposure. When the camera has not
    /// reported one yet (just after a lens change, or after manual controls or the astro helper
    /// turned on or off), the shutter waits up to ``bracketReadingWaitSeconds`` for it, then
    /// takes the bracket; if none arrives, it takes nothing and reports
    /// ``CaptureError/bracketNotReady``. A bracket never becomes a single photo, and with a
    /// bracket on no photo fires the flash (``shutterUsesFlash``).
    ///
    /// - Parameters:
    ///   - onceBracket: A bracket to take this time only, through the same bracket path as the
    ///     shutter's, without changing ``ManualControlsModel/bracket`` (a Siri or Shortcuts
    ///     request, issue #62); `nil` for the shutter's usual photo. The caller checks first that
    ///     ``ManualControlsModel/bracketFrames(once:)`` can plan it.
    ///   - appliesBracketInApp: Whether the exposure bracket on in the manual controls applies
    ///     when `onceBracket` is `nil`: `true` for the shutter and the Apple Watch, `false` for
    ///     Siri and Shortcuts' Take Photo, which always takes one photo
    ///     (``PhotoShortcut/appliesBracketInApp``). The flash stays off while a bracket is on
    ///     either way, as the flash control is hidden then.
    func capture(onceBracket: BracketSettings? = nil, appliesBracketInApp: Bool = true) async {
        let bracket = onceBracket ?? (manual.intervalProgress == nil && appliesBracketInApp ? manual.bracket : nil)
        // Only a single photo may start while earlier ones save (issue #129, step 3); a bracket
        // or comparison shot waits for every save, as in 1.0.0.
        let mayStart = bracket == nil && comparisonBackendForNextPhoto == nil ? canTakeNextPhoto : canCapture
        guard mayStart, let lens = selectedLens else { return }
        deviceStatus.refresh()
        lastPressPhotos = []
        captureStatus = .capturing
        let settings = saveSettings
        let plan = photoMetadataPlan(settings, lens: lens)
        // The flash is hidden while a bracket is on (issue #92), so no photo fires it then.
        let usesFlash = bracket == nil && manual.bracket == nil
        let request = captureRequest(for: lens, metadata: plan, flashMode: usesFlash ? light.flashModeForCapture : .off)
        if let bracket {
            guard let bracketBackend = backend as? any ManualCaptureBackend, let frames = await bracketPlanWhenReady(bracket)
            else {
                captureStatus = .failed(.bracketNotReady)
                return
            }
            await captureBracket(request, bracket: bracket, frames: frames, backend: bracketBackend, settings: settings)
            return
        }
        let comparisonBackend = comparisonBackendForNextPhoto
        do {
            let start = now()
            let takenAt = wallClock()
            let photo = try await backend.capturePhoto(request)
            beginPending(photo)
            if let comparisonBackend {
                await saveComparing(
                    photo, started: start, takenAt: takenAt, request: request, settings: settings,
                    backend: comparisonBackend)
                return
            }
            await save(photo, lens: lens, takenAt: takenAt, settings: settings, captureDuration: now() - start)
        } catch .blankPicture {
            await recoverFromBlankPicture(request, settings: settings)
        } catch {
            await reportCaptureFailure(error)
        }
    }

    /// What a photo's file may say, with a lens and the settings it is taken with.
    ///
    /// - Parameters:
    ///   - settings: The person's saving choices.
    ///   - lens: The lens.
    /// - Returns: The plan.
    private func photoMetadataPlan(_ settings: SaveSettings, lens: Lens) -> MetadataPlan {
        // Without a saver nothing is kept (``CaptureError/savingUnavailable``), so the plan only
        // carries the mirroring and location fields below.
        var plan = saver?.plan(for: settings.metadata)
            ?? MetadataPlan(
                settings: settings.metadata, policy: CaptureRequest.unkeptPlan.policy,
                metadataText: CaptureRequest.unkeptPlan.metadataText, dngPreview: CaptureRequest.unkeptPlan.dngPreview)
        plan.location = location?.location(isOn: settings.metadata.isOn(.location))
        plan.mirrorsHorizontally = lens.kind == .front && settings.mirrorsFrontCamera
        return plan
    }

    /// Takes one photo during a recording and saves it as any other photo: the same details, signing,
    /// copies and place in Last Photo (decision V18). Nothing is done to the camera for it, so a photo
    /// that comes back blank is reported and not taken again: that would restart the camera and end the
    /// recording. No flash fires.
    ///
    /// Side effects: may show the add-only Photos prompt; adds the photo to Photos.
    func takePhotoWhileRecording() async {
        guard canTakePhotoWhileRecording, let lens = selectedLens, let format = video.photoFormat, let videoBackend = video.backend
        else { return }
        deviceStatus.refresh()
        lastPressPhotos = []
        captureStatus = .capturing
        let settings = saveSettings
        let request = CaptureRequest(captureRequest(for: lens, metadata: photoMetadataPlan(settings, lens: lens)), format: format)
        do {
            let start = now()
            let takenAt = wallClock()
            let photo = try await videoBackend.captureVideoPhoto(request)
            beginPending(photo)
            await save(photo, lens: lens, takenAt: takenAt, settings: settings, captureDuration: now() - start)
        } catch {
            await reportCaptureFailure(error)
        }
    }

    /// How long the shutter waits for the camera's first exposure reading before a bracket, in
    /// seconds (docs/design/BRACKETING.md, section 4). An assumption, to be confirmed on a
    /// device: the camera reports readings several times a second once it runs, so a reading
    /// normally arrives well within it.
    @_spi(NopeInternals) public static let bracketReadingWaitSeconds: Double = 1

    /// The bracket's frames, planned around the camera's exposure, waiting up to
    /// ``bracketReadingWaitSeconds`` for the first reading when there is none yet.
    ///
    /// - Parameter bracket: The bracket.
    /// - Returns: The frames, or `nil` when the lens can't take the bracket or no reading
    ///   arrived in time.
    private func bracketPlanWhenReady(_ bracket: BracketSettings) async -> [BracketFramePlan]? {
        guard manual.canBracket(bracket) else { return nil }
        _ = await ChangeWaiter.wait(timeoutSeconds: Self.bracketReadingWaitSeconds, sleep: drive.sleep) { [manual] in
            manual.bracketPlan(once: bracket) != nil
        }
        return manual.bracketPlan(once: bracket)
    }

    /// Saves a captured single photo through the ``PhotoSaver`` and records the result, in turn
    /// with the photos before it (``saveQueue``; issue #129, step 3).
    ///
    /// The photo waits in the queue from the moment the camera returned it, so the next photo can
    /// be taken while it saves. Its save starts when the save before it has finished, and its
    /// result is reported when every earlier result has been and the camera isn't taking a photo:
    /// a confirmed save adds it to ``sessionPhotos`` and ``lastPressPhotos`` and reports
    /// ``CaptureStatus/saved(_:)``; a failure is held until the photos behind it have their
    /// results, then reported once for all of them (`reportFailure(_:error:)`). The call returns
    /// once this photo's own result has been reported, so a caller that reads ``captureStatus``
    /// then reads it.
    ///
    /// Side effects: may show the add-only Photos prompt; adds the photo to Photos.
    ///
    /// - Parameters:
    ///   - photo: The captured photo.
    ///   - lens: The lens it was taken with, for ``sessionPhotos``.
    ///   - takenAt: When the shutter took it, for ``sessionPhotos``.
    ///   - settings: The settings the photo was taken with.
    ///   - captureDuration: How long the camera took to return the photo.
    private func save(
        _ photo: CapturedPhoto, lens: Lens, takenAt: Date, settings: SaveSettings, captureDuration: Duration
    ) async {
        let ticket = saveQueue.enqueue(dimensions: photo.dimensions, pending: pendingPhoto)
        captureStatus = .saving
        await saveQueue.waitForTurnToSave(ticket)
        let result: Result<(saved: SavedPhoto, files: [PhotoFile], preview: PhotoPreview?), CaptureError>
        // No screen-size preview is made while the app is in the background (issue #104): the
        // viewer says the preview wasn't kept, as for one released.
        let makesPreview = isInForeground
        if let saver {
            do {
                result = .success(
                    try await saver.saveReturningFiles(
                        photo, settings: settings, captureDuration: captureDuration,
                        distortionCorrection: distortionCorrection(of: photo), makesPreview: makesPreview))
            } catch {
                result = .failure(error)
            }
        } else {
            result = .failure(.savingUnavailable)
        }
        saveQueue.saveFinished(ticket)
        deviceStatus.refresh()
        await saveQueue.waitForTurnToReport(ticket)
        switch result {
        case .success(let saved):
            saveQueue.reportedSaved(ticket)
            // Each photo is its own press: Last Photo, its badge and the watch read this photo.
            lastPressPhotos = []
            keepInSession((saved.saved, saved.preview), lens: lens, takenAt: takenAt, previewWasSkipped: !makesPreview)
            // The saved files stay in memory so the photo can be shared (issue #132).
            holdSavedFiles(saved.files)
            captureStatus = .saved(saved.saved)
            await reportHeldFailure(afterReporting: true)
        case .failure(let error):
            await reportFailure(ticket, error: error)
        }
    }

    /// Reports a capture that failed before the camera returned a photo: at once when no photo
    /// waits, as in 1.0.0; otherwise in turn after the photos before it, as one of them.
    ///
    /// - Parameter error: What went wrong.
    private func reportCaptureFailure(_ error: CaptureError) async {
        guard !saveQueue.isEmpty else {
            captureStatus = .failed(error)
            return
        }
        let ticket = saveQueue.enqueue(dimensions: nil, pending: nil)
        // The camera is free again; the photos before it are still saving.
        captureStatus = .saving
        await saveQueue.waitForTurnToReport(ticket)
        await reportFailure(ticket, error: error)
    }

    /// Reports a failure in its turn: it is held while photos behind it still wait, then reported
    /// once for all of them, and the call returns once it has been.
    ///
    /// - Parameters:
    ///   - ticket: The failed photo's ticket in ``saveQueue``.
    ///   - error: What went wrong.
    private func reportFailure(_ ticket: Int, error: CaptureError) async {
        var notSaved = saveQueue.entries.first { $0.ticket == ticket }?.pending
        // A file that failed the metadata check leaves nothing of the photo behind (design 3.2).
        notSaved?.fail(dropsPreview: error == .metadataNotAllowed)
        saveQueue.reportedFailure(ticket, error: error, notSavedPhoto: notSaved)
        if saveQueue.isEmpty {
            await reportHeldFailure(afterReporting: false)
        } else {
            await saveQueue.waitForFailureReport()
        }
    }

    /// Reports the held failure once nothing waits any more (design release-1.1.md, 3.4): the
    /// first failure's error, with how many of the photos waiting together were not saved when
    /// there were several (``saveFailures``), and the newest photo not saved in the spot.
    ///
    /// - Parameter afterReporting: Whether a saved photo was reported just before, so an
    ///   interface gets a turn to read that result first: an interface that reads the status
    ///   after it changes would otherwise see only the failure.
    private func reportHeldFailure(afterReporting: Bool) async {
        // Nothing can be added while a failure is held (``SaveQueue/hasRoom(nextPhotoSize:)``), so
        // the failure read here is still the one reported after the yield.
        guard saveQueue.isEmpty, let failure = saveQueue.heldFailure else { return }
        if afterReporting { await Task.yield() }
        saveFailures = failure.total > 1 ? SaveFailureCount(notSaved: failure.notSaved, total: failure.total) : nil
        lastPressPhotos = []
        pendingPhoto = failure.newestNotSaved
        captureStatus = .failed(failure.firstError)
        saveQueue.failureReported()
    }

    /// Handles a blank photo: stops the camera, starts it again, and retries the photo once.
    ///
    /// On a device, a camera that runs and sends frames whose buffers are all zero stayed that
    /// way until the device was restarted (docs/TESTING.md, "Black frames"). One restart of the
    /// session is the cheap fix to try first; if the retry is blank too, the model moves to
    /// ``SessionStatus/noPicture`` and stops retrying, so the person is told to restart the
    /// device instead of pressing the shutter again and again.
    ///
    /// Side effects: stops and restarts the camera, and takes a second photo if it comes back.
    ///
    /// - Parameters:
    ///   - request: The request whose photo was blank.
    ///   - settings: The settings the photo is taken with.
    private func recoverFromBlankPicture(_ request: CaptureRequest, settings: SaveSettings) async {
        video.sound.cameraChanges(recordsSound: false)
        await backend.stopSession()
        await startSession()
        guard sessionStatus == .running else {
            await reportCaptureFailure(.blankPicture)
            return
        }
        do {
            let start = now()
            let takenAt = wallClock()
            let photo = try await backend.capturePhoto(request)
            beginPending(photo)
            await save(photo, lens: request.lens, takenAt: takenAt, settings: settings, captureDuration: now() - start)
        } catch .blankPicture {
            sessionStatus = .noPicture
            await reportCaptureFailure(.blankPicture)
        } catch {
            await reportCaptureFailure(error)
        }
    }

    /// Takes an exposure bracket and saves each frame as its own photo: separate single-frame
    /// photos, nothing merged, in the bracket's order. Saving stops at the first frame that
    /// fails, and ``failedBracket`` then says how many were saved; a failed or blank bracket
    /// isn't retried, and the person can press the shutter again. ``bracketProgress`` follows the
    /// request and each save. Each saved photo carries its ``BracketPlace``, kept in memory only.
    ///
    /// Side effects: may show the add-only Photos prompt; adds each photo to Photos.
    ///
    /// - Parameters:
    ///   - request: The lens, format and metadata plan.
    ///   - bracket: The bracket.
    ///   - frames: Each frame's plan, in the order taken.
    ///   - backend: The backend, which supports brackets.
    ///   - settings: The settings the photos are taken with.
    private func captureBracket(
        _ request: CaptureRequest, bracket: BracketSettings, frames: [BracketFramePlan],
        backend: any ManualCaptureBackend, settings: SaveSettings
    ) async {
        let total = frames.count
        bracketProgress = BracketProgress(taken: 0, saved: 0, total: total)
        defer { bracketProgress = nil }
        let photos: [CapturedPhoto]
        let takenAt = wallClock()
        do {
            photos = try await backend.captureBracket(request, frames: frames.map(\.frame))
        } catch {
            captureStatus = .failed(error)
            return
        }
        // The newest frame the camera returned stands for the bracket until every frame is saved.
        if let newest = photos.last { beginPending(newest, isBracket: true) }
        guard let saver else {
            captureStatus = .failed(.savingUnavailable)
            return
        }
        captureStatus = .saving
        bracketProgress = BracketProgress(taken: photos.count, saved: 0, total: total)
        var saved: [SavedPhoto] = []
        for (photo, frame) in zip(photos, frames) {
            do {
                let result = try await saver.saveReturningFiles(
                    photo, settings: settings, captureDuration: nil, distortionCorrection: distortionCorrection(of: photo))
                // Privacy: the place is a session value; it is never written to the files.
                let placed = result.saved.placed(
                    in: BracketPlace(
                        type: .exposure, frame: frame, count: total, offsets: bracket.offsets, order: bracket.order))
                keepInSession((saved: placed, preview: result.preview), lens: request.lens, takenAt: takenAt)
                // Each frame's files stay in memory so it can be shared, as a single photo's
                // (decision of 2026-12-09, item 32).
                holdSeriesFrameFiles(result.files)
                saved.append(placed)
                bracketProgress = BracketProgress(taken: photos.count, saved: saved.count, total: total)
            } catch {
                failedBracket = BracketProgress(taken: photos.count, saved: saved.count, total: total)
                captureStatus = .failed(error)
                return
            }
        }
        captureStatus = .savedBracket(saved)
    }

    /// Shows a photo the camera just returned as saving (``pendingPhoto``), with its preview while
    /// the app is in the foreground. A photo of an interval series or an astro run isn't
    /// announced when its save is slow: series have no per-photo speech.
    ///
    /// - Parameters:
    ///   - photo: The photo the camera returned: one, or a bracket's newest frame.
    ///   - isBracket: Whether it stands for a bracket's frames.
    func beginPending(_ photo: CapturedPhoto, isBracket: Bool = false) {
        returnedPhotoCount += 1
        // Privacy: a preview that arrives in the background isn't kept, as for `sessionPhotos`.
        pendingPhoto = PendingPhoto(
            number: returnedPhotoCount, preview: isInForeground ? photo.preview : nil,
            announcesSlowSave: manual.intervalProgress == nil && !astro.isRunning, isBracket: isBracket)
    }

    /// Drops a photo whose save failed (``PendingPhoto/Phase/notSaved``) once the interface has
    /// closed the failure's message, by Dismiss or any other way, so nothing of it is left once
    /// the message is gone (design release-1.1.md, 3.4; decision 9). A photo still saving is
    /// kept. Call it when the message closes.
    @_spi(NopeInternals) public func dropNotSavedPhoto() {
        guard pendingPhoto?.phase == .notSaved else { return }
        pendingPhoto = nil
    }

    /// Settles ``pendingPhoto`` after a change of ``captureStatus``: a new capture, a confirmed
    /// save or nothing taken clears it; a failure marks it not saved, and drops its preview when
    /// the files failed the metadata check (design release-1.1.md, 3.2), unless the press saved
    /// some photos first, which then show as Last Photo; saving leaves it.
    private func settlePendingPhoto() {
        switch captureStatus {
        case .saving:
            return
        case .capturing:
            // Photos saving while the next is taken stay shown until the camera returns it.
            if saveQueue.isEmpty { pendingPhoto = nil }
        case .failed(let error) where lastPressPhotos.isEmpty:
            // A failure held for the photos behind it arrives already marked (`reportFailure`).
            if pendingPhoto?.phase == .saving { pendingPhoto?.fail(dropsPreview: error == .metadataNotAllowed) }
        case .failed:
            // A bracket that stopped part-way shows the frames it saved, as in 1.0.0
            // (docs/design/BRACKETING.md, section 4): nothing of the press stands as not saved.
            pendingPhoto = nil
        case .idle, .saved, .savedBracket, .savedBurst:
            // A newer photo still saving stays shown (issue #129, step 3).
            if let number = pendingPhoto?.number, saveQueue.contains(number: number) { return }
            pendingPhoto = nil
        }
    }

    /// Drops the records of photos the app no longer holds (``CameraIntent/clearReleasedPhotos``;
    /// issue #327, decision 214), and those photos from ``lastPressPhotos``, so Last Photo is
    /// empty until the next photo. While a photo or a series is being taken or saved
    /// (``photoSizeChangeBlocker``), the press's photos keep their records and
    /// ``lastPressPhotos`` is left as it is: the press's result (Last Photo, Shortcuts, the Apple
    /// Watch) is read from it when the press ends.
    func clearReleasedPhotos() {
        let dropped = sessionPhotos.dropReleasedRecords(keeping: photosKeptByClearing)
        guard photoSizeChangeBlocker == nil, !dropped.isEmpty else { return }
        lastPressPhotos.removeAll { dropped.contains($0) }
    }

    /// The photos whose records ``clearReleasedPhotos()`` keeps whatever they hold: the press's
    /// photos while a photo or a series is being taken or saved, otherwise none.
    private var photosKeptByClearing: [SavedPhoto] {
        photoSizeChangeBlocker != nil ? lastPressPhotos : []
    }

    /// Whether ``CameraIntent/clearReleasedPhotos`` would drop a record now: a photo the app no
    /// longer holds (``SessionPhoto/isReleased``) that isn't part of a press still being taken or
    /// saved. An interface offers its Clear action only then (issue #327).
    public var canClearReleasedPhotos: Bool {
        let kept = photosKeptByClearing
        return sessionPhotos.photos.contains { $0.isReleased && !kept.contains($0.photo) }
    }

    /// Adds a saved photo and its preview to ``sessionPhotos``, and the photo to
    /// ``lastPressPhotos``. A preview made after the app left the foreground is released at
    /// once, so none outlasts the visit.
    ///
    /// - Parameters:
    ///   - result: The saved photo and its preview.
    ///   - lens: The lens it was taken with.
    ///   - takenAt: When the shutter took it.
    ///   - previewWasSkipped: Whether no preview was made because the save started while the
    ///     app was in the background (issue #104): where previews are made at all, the viewer then
    ///     says the preview wasn't kept.
    func keepInSession(
        _ result: (saved: SavedPhoto, preview: PhotoPreview?), lens: Lens, takenAt: Date, previewWasSkipped: Bool = false
    ) {
        lastPressPhotos.append(result.saved)
        notePlace(of: result.saved)
        activityCount += 1
        sessionPhotos.add(
            result.saved, lens: lens, takenAt: takenAt, preview: isInForeground ? result.preview : nil,
            previewWasReleased: (previewWasSkipped && saver?.makesPreviews == true && sessionPhotos.makesPreviews)
                || (!isInForeground && result.preview != nil))
    }
}
