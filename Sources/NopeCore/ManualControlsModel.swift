import Foundation
import Observation

/// What came of one photo of an interval series (`CameraModel.takeIntervalPhoto()`).
enum IntervalPhotoOutcome: Equatable, Sendable {
    /// The photo was taken and saved. `startedAt` is when it really started, on the monotonic
    /// clock, after any wait for the camera: the next photo is due one interval later.
    case taken(startedAt: ContinuousClock.Instant)

    /// The photo was cut short by a pause and isn't taken again
    /// (``IntervalSettings/retakesInterruptedPhotos`` off, issue #213): it is counted as missed
    /// and keeps its place. `startedAt` is when it started: the next photo is due one interval
    /// later.
    case missed(startedAt: ContinuousClock.Instant)

    /// The series stops after a time, and the time was up while the photo waited for the camera:
    /// the series finished.
    case timeUp

    /// The series stopped before the photo, for the battery or the storage (``SeriesGuard``).
    case stopped(SeriesStop)

    /// The start delay was cancelled: the series stopped before the photo.
    case canceled

    /// The photo couldn't be taken or saved, or the camera stopped for good: the series stopped,
    /// and the camera says why.
    case failed
}

/// The manual and pro controls: the state behind the control grid, the exposure modes, the
/// locks, bracketing and interval shooting.
///
/// Stability: stable since 1.2.
///
/// ``CameraModel`` owns one as ``CameraModel/manual``. An interface reads its properties and
/// sends ``ManualControlIntent`` values through ``CameraModel/send(_:)`` as
/// ``CameraIntent/manual(_:)``. Every rule lives here: which controls a lens offers
/// (``availability(of:)``), the steps of each control (``scale(for:)``), and how the exposure
/// modes combine. Full auto is the default, and manual controls stay hidden until the "Manual
/// controls" option turns them on (``isEnabled``).
@MainActor
@Observable
public final class ManualControlsModel {
    /// ISO to start from when a control is first set before the camera has reported a reading.
    static let fallbackISO = 100.0

    /// Shutter to start from before the first reading, in seconds: 1/60 s.
    static let fallbackShutter = 1.0 / 60.0

    /// Focus to start from before the first reading: the middle of the relative scale.
    static let fallbackFocus = 0.5

    /// Whether manual controls are on (the "Manual controls" option). Off by default.
    public private(set) var isEnabled = false

    /// The controls the person chose not to see (issue #441), empty unless the app sets them: from
    /// ``NopeSettings/hiddenManualControls``, when the camera opens and whenever that changes.
    /// ``isShown(_:)`` and ``shownExposureModes`` follow it, and so do the capture button's pickers
    /// (``CameraModel/captureControlPickers()``). Setting it changes nothing on the camera;
    /// ``CameraModel/leaveHiddenManualControl(_:)`` puts a control on Auto.
    ///
    /// Stability: stable since 1.3.
    public var hiddenControls: Set<ManualControl> = []

    /// The person's settings. ``ManualSettings/automatic`` (full auto) by default.
    ///
    /// With manual controls off they stay automatic, except exposure compensation set with the
    /// Exposure control, and the Light Meter's Metering while its page is open
    /// (``lightMeterMetering``).
    public internal(set) var settings = ManualSettings.automatic

    /// The ISO, shutter speed and aperture of the camera mode that isn't in use, Photo's in Video and
    /// Video's in Photo (``swapExposureOfModes()``). Kept in memory only, as ``settings`` is.
    var exposureOfOtherMode = ManualExposure.automatic

    /// The Metering chosen on the Light Meter page with manual controls off (issue #245; design
    /// 22, owner decision of 2026-12-09). The camera uses it only while the page is open: opening
    /// the page sets ``settings``' Metering to it, where the lens offers it, and closing the page
    /// returns the camera to Center, so full-auto photos are metered as before. The page keeps it
    /// until the app closes; it is not stored, and presets and Factory Defaults don't hold it.
    /// ``MeteringMode/center`` at first.
    public private(set) var lightMeterMetering = MeteringMode.center

    /// What the camera is using now, or `nil` before the first reading, and while manual
    /// controls are off unless the Light Meter page is open: Q's Light Meter tile opens the page
    /// in full auto too, which shows this reading (issue #245; docs/design/release-1.1-final.md,
    /// section 22, decision 133). In full auto it is cleared again when the page closes, so
    /// nothing else on the camera screen starts reading it.
    public private(set) var reading: ExposureReading?

    /// Where a white balance measurement from a neutral surface stands
    /// (``ManualControlIntent/beginWhiteBalanceMeasurement``). ``WhiteBalanceMeasurement/none`` at
    /// first. It goes back to none when the white balance is changed in any other way, when
    /// manual controls are turned off and when the lens changes.
    public private(set) var whiteBalanceMeasurement = WhiteBalanceMeasurement.none

    /// The exposure bracket for the next press of the shutter, or `nil` when bracketing is off.
    /// It works in full auto and with manual controls on (docs/design/BRACKETING.md, decision
    /// 2). An interface shows it as the drive strip's Bracket word.
    public private(set) var bracket: BracketSettings?

    /// The bracket chosen last in this session: the one an interface turns on again when the
    /// person chooses Bracket. ``BracketSettings/standard`` at first. Not stored between launches,
    /// as the drive mode isn't (AGENTS.md, "Cognitive": no surprise modes).
    public private(set) var lastBracket = BracketSettings.standard

    /// The interval, and the number of photos or the time, of the next interval series.
    public private(set) var interval = IntervalSettings.standard

    /// The running interval series, or `nil` when none is running.
    public private(set) var intervalProgress: IntervalProgress?

    /// How the last interval series ended, with its counts, or `nil` before the first one ends.
    /// Cleared when the next starts.
    public private(set) var lastIntervalResult: IntervalResult?

    /// How the last interval series ended, or `nil` before the first one ends. Cleared when the
    /// next starts.
    public var lastIntervalEnd: IntervalEnd? {
        lastIntervalResult?.end
    }

    /// The settings of the running series, or of the last one: the options a series reads
    /// before each photo are the ones it started with, even if ``interval`` changes meanwhile.
    private(set) var runningInterval = IntervalSettings.standard

    /// Whether the running series has taken, or tried to take, its first photo, after its start
    /// delay: the delay before the first photo is counted only once.
    private(set) var intervalHasBegun = false

    /// The selected lens, or `nil` before the camera is ready.
    public private(set) var lens: Lens?

    /// The hardware, or `nil` when the backend has no manual controls.
    let backend: (any ManualCaptureBackend)?

    /// The clock of the camera model: interval photos wait on it, and a timed series' end is a
    /// moment of its monotonic clock.
    let clock: NopeClock

    /// Reads the monotonic clock, for when each camera reading arrived (``CloseUpDetector``).
    let now: @Sendable () -> ContinuousClock.Instant

    /// The running interval series.
    private var intervalTask: Task<Void, Never>?

    /// Whether the camera's controls are held by a focus bracket, which sets focus, exposure and
    /// white balance itself while it runs or while an end of its range is set. Changes to the
    /// settings are kept, and applied when the hold ends.
    var holdsControls = false

    /// Whether a recording in progress holds the exposure and the white balance the camera sets by
    /// itself (``VideoSettings/locksExposureAndWhiteBalance``). ``holdsAutomatic(_:)`` says it for one
    /// control. A value left or put on Auto meanwhile stays as it is until the recording ends.
    public internal(set) var holdsForRecording = false

    // MARK: Automatic aids (ManualControlsModel+Auto.swift)

    /// Where autofocus and auto exposure are aimed after a tap, and whether they are locked
    /// there, or `nil` for continuous auto at the center. Cleared when the scene changes (unless
    /// locked, or while the Light Meter is open), on a lens change and by All Auto. A spot placed
    /// on the Light Meter's picture is one too (``FocusTarget/movesFocus`` off), also cleared when
    /// Metering changes and when the Light Meter closes (issue #243).
    public internal(set) var focusTarget: FocusTarget?

    /// Whether the Light Meter page is open (``CameraIntent/setLightMeterOpen(_:)``): a change of
    /// scene then leaves the tapped point where it is, so a person can place the spot and then
    /// point the phone (issue #243; design 20, decision 131).
    ///
    /// In full auto (issue #245; design 22, decision 133) the page keeps ``reading`` while it is
    /// open: opening it starts from the camera's last full-auto reading, which belongs to this
    /// lens and exposure (``resetReadingAids()`` drops it on a change), because the hardware sends
    /// a reading only when a value changes; closing it clears the reading again.
    var isLightMeterOpen = false {
        didSet {
            guard isLightMeterOpen != oldValue, !isEnabled else { return }
            reading = isLightMeterOpen ? lastReading : nil
        }
    }

    /// Whether autofocus is limited to near subjects (Close-Up). Off by default; reset by All
    /// Auto.
    public internal(set) var nearFocusLimit = false

    /// Whether autofocus is limited to far subjects (Far Focus, issue #57). Off by default; never
    /// on with ``nearFocusLimit``; reset by All Auto.
    public internal(set) var farFocusLimit = false

    /// Whether faces the camera detects steer autofocus and auto exposure. On by default, the
    /// system's behavior; the app sets it from the person's Face Detection setting
    /// (``AutoControlIntent/setFollowsFaces(_:)``). All Auto doesn't change it.
    public internal(set) var followsFaces = true

    /// The shutter speed that is open for half of each frame of the video, 180°, in seconds: 1/48 s at
    /// 24 frames a second. ``ManualControlIntent/matchShutterToFrameRate`` sets it, and it is a step of
    /// the shutter's ``scale(for:)``.
    ///
    /// ``CameraModel`` sets it at each start of the camera. `nil` in Photo, with nothing to record, and
    /// in a time-lapse, whose frames follow the interval; an interface then offers no such choice.
    public internal(set) var matchingShutter: Double?

    /// Whether autofocus moves the lens more slowly now: the person's choice for the mode the camera
    /// is in, which ``CameraModel`` sets (``NopeSettings/smoothsPhotoFocus`` in Photo,
    /// ``VideoSettings/smoothsFocus`` in Video). It has no effect on a lens that can't
    /// (``ManualCapabilities/supportsSmoothFocus``). All Auto doesn't change it.
    public internal(set) var smoothsFocus = false

    /// Whether photos ask the camera to hold the lens steady (``CameraModel/stabilizesLens``),
    /// which ``CameraModel`` sets. Here it only decides whether the steady hint counts the lens's
    /// stabilization (``AutoShutter/steadyLimit(for:stabilizes:)``). All Auto doesn't change it.
    public internal(set) var stabilizesLens = false

    /// How fast a shutter full auto prefers for photos. ``FastShutter/handheld`` by default. It changes
    /// nothing in Video, where the camera chooses the shutter for the frame rate.
    public internal(set) var fastShutter = FastShutter.handheld

    /// Whether the camera should say "Hold it steady or use a tripod": in full auto only, when
    /// the light is too low for the fast shutter limit and the camera's shutter is slower than
    /// the lens's steady limit (``updateSteadyHint()``). Never with manual controls on or in Video. It
    /// follows only readings taken in the current mode and lens. Interfaces show the hint from ``CameraModel/showsSteadyHint``, which leaves it
    /// to the astro helper's own guidance while that is on.
    public internal(set) var showsSteadyHint = false

    /// Whether the subject seems closer than the lens can focus, so an interface may suggest
    /// the ultra wide lens (``CameraModel/closeUpLens``).
    public internal(set) var suggestsCloseUpLens = false

    /// Whether the fast shutter rule limits full auto, and the steady hint can show: in Photo, not in
    /// Video (``setLimitsAutoShutter(_:)``).
    var limitsAutoShutter = true

    /// The longest shutter full auto allows now, in seconds, or `nil` when the limit is lifted
    /// or the lens has none (``AutoShutter``).
    var longestAutoShutter: Double?

    /// The camera's last reading, in full auto too, for the fast shutter rule and the hints.
    var lastReading: ExposureReading?

    /// Watches for a subject that is too close to focus.
    var closeUpDetector = CloseUpDetector()

    /// When the person closed the close-up suggestion
    /// (``AutoControlIntent/dismissCloseUpSuggestion``), on the monotonic clock, or `nil` while no
    /// closing holds (``endCloseUpClosingIfDue()``). Kept in memory only.
    var closeUpClosedAt: ContinuousClock.Instant?

    /// The shortest time that closing holds: the app's ``TimingOptions/closeUpHintQuietTime``, which
    /// ``CameraModel`` sets. Zero in a model made without one: a closing then ends with the next lens.
    var closeUpHintQuietTime = Duration.zero

    /// When the person closed "Hold it steady or use a tripod."
    /// (``AutoControlIntent/dismissSteadyHint``), on the monotonic clock, or `nil` while no closing
    /// holds (``endSteadyHintClosingIfDue()``). Kept in memory only.
    var steadyHintClosedAt: ContinuousClock.Instant?

    /// The shortest time a closing holds: the app's ``TimingOptions/steadyHintQuietTime``, which
    /// ``CameraModel`` sets. Zero in a model made without one.
    var steadyHintQuietTime = Duration.zero

    /// The longest wait before a recording's values are held (``holdForRecording(while:)``): the app's
    /// ``TimingOptions/recordingLockSettleTime``, which ``CameraModel`` sets. Zero in a model made
    /// without one.
    var recordingLockSettleTime = Duration.zero

    /// Whether the person closed the steady hint and the closing still holds (issue #258).
    /// ``CameraModel/showsSteadyHint`` reads it; ``showsSteadyHint`` itself still says what the
    /// camera finds.
    var steadyHintDismissed: Bool { steadyHintClosedAt != nil }

    /// Whether the camera finds flickering light and the shutter in use shows it
    /// (``updateFlicker(_:)``), in Photo too: ``CameraModel/showsFlickerHint`` asks for Video.
    var findsFlicker = false

    /// When the person closed the flicker hint (``AutoControlIntent/dismissFlickerHint``), on the
    /// monotonic clock, or `nil` while no closing holds. Kept in memory only.
    var flickerHintClosedAt: ContinuousClock.Instant?

    /// The shortest time that closing holds: the app's ``TimingOptions/flickerHintQuietTime``, which
    /// ``CameraModel`` sets. Zero in a model made without one.
    var flickerHintQuietTime = Duration.zero

    /// Whether a video has been too bright for the shutter set by hand for a moment
    /// (``updateTooBright(_:)``); ``CameraModel/showsTooBrightHint`` reads it.
    var findsTooBright = false

    /// Since when each reading was too bright, on the monotonic clock, or `nil`.
    var tooBrightSince: ContinuousClock.Instant?

    /// The one wait that ends in ``findsTooBright``, while the picture has just become too bright.
    var tooBrightWait: Task<Void, Never>?

    /// When the person closed the too bright hint (``AutoControlIntent/dismissTooBrightHint``), on the
    /// monotonic clock, or `nil` while no closing holds. Kept in memory only.
    var tooBrightHintClosedAt: ContinuousClock.Instant?

    /// The shortest time that closing holds: the app's ``TimingOptions/tooBrightHintQuietTime``, which
    /// ``CameraModel`` sets. Zero in a model made without one.
    var tooBrightHintQuietTime = Duration.zero

    /// Whether the readings were turned on.
    var readingsStarted = false

    /// The app's lists (decision 211, item A17): the exposure bracket's frame counts and steps
    /// this model offers and accepts.
    public let driveOptions: DriveOptions

    /// Creates the model.
    ///
    /// - Parameters:
    ///   - driveOptions: The app's lists, for the exposure bracket's frame counts and steps
    ///     (decision 211, item A17). Required: the package has no default.
    ///   - backend: The hardware, or `nil` when it has no manual controls.
    ///   - clock: The clock interval photos wait on and a timed series ends by. Its monotonic
    ///     clock also times the camera's readings.
    public convenience init(driveOptions: DriveOptions, backend: (any ManualCaptureBackend)?, clock: NopeClock = .system) {
        self.init(driveOptions: driveOptions, backend: backend, clock: clock, measuredBy: clock.now)
    }

    /// Creates the model with a sleep of a number of seconds, as tests written before
    /// ``NopeClock`` pass (``NopeClock/stepped(by:now:)``).
    ///
    /// - Parameters:
    ///   - driveOptions: The app's lists.
    ///   - backend: The hardware, or `nil` when it has no manual controls.
    ///   - sleep: Waits a number of seconds between interval photos, throwing when cancelled.
    ///   - now: Reads the monotonic clock, for when each reading arrived.
    convenience init(
        driveOptions: DriveOptions, backend: (any ManualCaptureBackend)?,
        sleep: @escaping @Sendable (Double) async throws -> Void,
        now: @escaping @Sendable () -> ContinuousClock.Instant = { .now }
    ) {
        self.init(driveOptions: driveOptions, backend: backend, clock: .stepped(by: sleep), measuredBy: now)
    }

    /// Creates the model.
    ///
    /// - Parameters:
    ///   - driveOptions: The app's lists.
    ///   - backend: The hardware, or `nil` when it has no manual controls.
    ///   - clock: The clock interval photos wait on and a timed series ends by.
    ///   - measure: Reads the monotonic clock that times the camera's readings.
    init(
        driveOptions: DriveOptions, backend: (any ManualCaptureBackend)?, clock: NopeClock,
        measuredBy measure: @escaping @Sendable () -> ContinuousClock.Instant
    ) {
        self.driveOptions = driveOptions
        self.backend = backend
        self.clock = clock
        now = measure
    }

    // MARK: - What an interface reads

    /// Whether the backend offers manual controls at all. When it's `false`, an interface
    /// shouldn't offer the "Manual controls" option.
    public var isSupported: Bool {
        backend != nil
    }

    /// The selected lens's manual capabilities.
    public var capabilities: ManualCapabilities {
        lens?.manualControls ?? .none
    }

    /// Whether a control can be used on the selected lens now, and if not, why.
    ///
    /// - Parameter control: A control.
    /// - Returns: The control's availability.
    public func availability(of control: ManualControl) -> ControlAvailability {
        guard let lens else { return .unavailable }
        let capabilities = lens.manualControls
        switch control {
        case .exposureCompensation:
            guard scale(for: control) != nil else { return .unavailable }
            if settings.iso != nil && settings.shutter != nil { return .blockedByManualExposure }
            // A priority mode held for a recording leaves the camera nothing to adjust either
            // (`AVCaptureDevice.exposureTargetBias`: in the custom mode it changes only the meter).
            if holdsAutomatic(.iso) || holdsAutomatic(.shutter), exposureMode != .program { return .blockedByManualExposure }
            return .adjustable
        case .iso:
            let settable = capabilities.supportsManualExposure || capabilities.supportsISOPriority
            return settable && lens.isoRange != nil ? .adjustable : .unavailable
        case .shutter:
            let settable = capabilities.supportsManualExposure || capabilities.supportsShutterPriority
            return settable && lens.exposureDurationRange != nil ? .adjustable : .unavailable
        case .aperture:
            guard let aperture = lens.aperture else { return .unavailable }
            guard aperture.isVariable else { return .fixed(aperture.minimumFNumber) }
            return capabilities.supportsAperturePriority ? .adjustable : .unavailable
        case .focus:
            return capabilities.supportsManualFocus ? .adjustable : .unavailable
        case .whiteBalance:
            return capabilities.supportsManualWhiteBalance ? .adjustable : .unavailable
        }
    }

    /// The steps of a control on the selected lens (``ControlScale/scale(for:on:)``), or `nil`. In Video
    /// the shutter's steps include the 180° speed (``matchingShutter``).
    ///
    /// - Parameter control: A control.
    public func scale(for control: ManualControl) -> ControlScale? {
        let scale = lens.flatMap { ControlScale.scale(for: control, on: $0) }
        return control == .shutter ? scale?.including(speed: matchingShutter) : scale
    }

    /// Whether the person's shutter speed is the 180° speed for the video's frame rate
    /// (``matchingShutter``), however it was set. `false` while the shutter is on Auto, and where the
    /// camera can't give that speed and uses the nearest.
    public var isShutterMatched: Bool {
        guard let matchingShutter, settings.shutter != nil, let shutter = value(of: .shutter) else { return false }
        return ControlScale.isSameSpeed(shutter, as: matchingShutter)
    }

    /// The value a control has now: the person's value when it is Manual, otherwise the
    /// camera's reading. An ISO, shutter or aperture outside the lens's range, set on another lens or
    /// in the other mode, reads as the nearest the lens takes, which is what the camera uses
    /// (``DeviceControls``). In the control's unit (see ``ManualControlIntent/setValue(_:_:)``).
    ///
    /// - Parameter control: A control.
    /// - Returns: The value, or `nil` before the first reading.
    public func value(of control: ManualControl) -> Double? {
        switch control {
        case .exposureCompensation: settings.exposureCompensation
        case .iso: Self.limited(settings.iso, to: lens?.isoRange) ?? reading?.iso
        case .shutter: Self.limited(settings.shutter, to: lens?.exposureDurationRange) ?? reading?.exposureDuration
        case .aperture:
            Self.limited(settings.aperture, to: lens?.aperture.map { $0.minimumFNumber...$0.maximumFNumber })
                ?? reading?.aperture ?? lens?.aperture?.minimumFNumber
        case .focus: settings.focus ?? reading?.lensPosition
        case .whiteBalance: settings.whiteBalance?.temperature ?? reading?.whiteBalance?.temperature
        }
    }

    /// A person's value inside a lens's range.
    ///
    /// - Parameters:
    ///   - value: The value, or `nil` for Auto.
    ///   - range: The lens's range, or `nil` when unknown.
    /// - Returns: The value moved inside the range, unchanged without one, or `nil` for Auto.
    private static func limited(_ value: Double?, to range: ClosedRange<Double>?) -> Double? {
        guard let value, let range else { return value }
        return value.limited(to: range)
    }

    /// The white balance tint in use: the person's when white balance is Manual, otherwise the
    /// camera's reading, otherwise 0.
    public var tint: Double {
        settings.whiteBalance?.tint ?? reading?.whiteBalance?.tint ?? 0
    }

    /// Whether the white balance can be measured from a neutral surface now: manual controls are
    /// on, the lens can hold a set white balance, and no focus bracket holds the camera's
    /// controls. An interface offers Measure only then.
    public var canMeasureWhiteBalance: Bool {
        isEnabled && !holdsControls && backend != nil && availability(of: .whiteBalance).isAdjustable
    }

    /// The exposure modes the selected lens offers, in the order P, A, S, I, M.
    public var exposureModes: [ExposureMode] {
        capabilities.exposureModes
    }

    /// The exposure mode in use on the selected lens. An aperture set on another lens has no effect on
    /// one that can't change its aperture, so it doesn't count there.
    public var exposureMode: ExposureMode {
        var used = settings
        if !capabilities.supportsAperturePriority { used.aperture = nil }
        return used.exposureMode
    }

    /// Whether the camera holds the aperture where it was, though the person left it on automatic: on a
    /// lens that can change its aperture, while ISO and the shutter are both set
    /// (``DeviceControls/Parameter/current``) or a recording holds the exposure
    /// (``holdsForRecording``). Afterwards the camera sets it again.
    public var holdsAutomaticAperture: Bool {
        guard let lens, capabilities.supportsAperturePriority, lens.aperture?.isVariable == true else { return false }
        let controls = DeviceControls(settings: settings, lens: lens, assist: assist)
        if case .custom(_, _, .current, _) = controls.heldExposure { return true }
        return controls.holdsExposure && settings.aperture == nil
    }

    /// Whether the camera holds a control where it was, though the person left it on automatic: the
    /// aperture as ``holdsAutomaticAperture`` says, and ISO, the shutter and the white balance while a
    /// recording holds them (``holdsForRecording``). An interface shows it in place of Auto.
    ///
    /// ProRes RAW holds the white balance too; ``CameraModel/holdsAutomaticWhiteBalance`` counts both.
    ///
    /// - Parameter control: A control.
    /// - Returns: `false` for a value the person set, for focus and for exposure compensation.
    public func holdsAutomatic(_ control: ManualControl) -> Bool {
        guard let lens else { return false }
        let controls = DeviceControls(settings: settings, lens: lens, assist: assist)
        return switch control {
        case .iso: controls.holdsExposure && settings.iso == nil
        case .shutter: controls.holdsExposure && settings.shutter == nil
        case .aperture: holdsAutomaticAperture
        case .whiteBalance: controls.holdsWhiteBalance
        case .focus, .exposureCompensation: false
        }
    }

    /// Whether AE-L can be turned on: the lens supports it and ISO, shutter and aperture are Auto
    /// (``exposureMode`` is Program). An aperture set on another lens doesn't count on a lens that
    /// can't change its aperture, where the camera doesn't use it (``DeviceControls``) and no
    /// control could put it back on Auto.
    public var canLockExposure: Bool {
        capabilities.supportsExposureLock && exposureMode == .program
    }

    /// Whether AF-L can be turned on: the lens supports it and focus is Auto.
    public var canLockFocus: Bool {
        capabilities.supportsFocusLock && settings.focus == nil
    }

    /// The bracket frame counts the selected lens offers; empty when it can't bracket, and while
    /// photos are taken in a format the app added (``takesExposureBrackets``).
    public var bracketFrameCounts: [Int] {
        guard takesExposureBrackets else { return [] }
        return lens.map(driveOptions.exposureBracketFrameCounts(for:)) ?? []
    }

    /// Whether the next photo's format can take an exposure bracket: `false` while it is a format
    /// the app added (``CameraModel/addedFormat``), which the camera's bracket call doesn't
    /// cover. ``CameraModel`` sets it at each start of the camera; turning it off also turns off a
    /// bracket that is on, as a lens that can't bracket does.
    public internal(set) var takesExposureBrackets = true {
        didSet {
            if !takesExposureBrackets { bracket = nil }
        }
    }

    // MARK: - Calls from CameraModel

    /// Records the lens the camera is about to use. Switching to another lens drops the last
    /// reading, which belonged to the old lens, and a bracket longer than the new lens allows.
    ///
    /// - Parameter lens: The selected lens.
    func lensWillStart(_ lens: Lens) {
        guard lens != self.lens else { return }
        if self.lens != nil { reading = nil }
        self.lens = lens
        // A measurement belongs to the lens it was aimed with; its result line goes with it.
        whiteBalanceMeasurement = .none
        resetAidsForNewLens()
        if let bracket, !driveOptions.exposureBracketFrameCounts(for: lens).contains(bracket.frameCount) {
            self.bracket = nil
        }
    }

    /// Applies the settings again after the camera started, because starting it returns every
    /// control to automatic. Does nothing in full auto.
    func sessionDidStart() async {
        await startReadings()
        guard let lens, DeviceControls(settings: settings, lens: lens, assist: assist) != .automatic else { return }
        await apply(restoringOnFailure: settings)
    }

    /// The frames the next press of the shutter takes, as an interface lists them in Bracket
    /// Settings, or `nil` for a single photo: bracketing is off, the lens reports no ISO or
    /// shutter range, or there is nothing to plan from yet (see ``bracketFrames(once:)``). The
    /// bracket always fits the lens: ``lensWillStart(_:)`` drops one that doesn't. It follows the camera's readings, so it changes as the light
    /// does; the bracket is planned again from the reading when the shutter is pressed.
    public var bracketPlan: [BracketFramePlan]? {
        bracket.flatMap(bracketPlan(once:))
    }

    /// Whether the selected lens can take this bracket: it reports ISO and shutter ranges, the
    /// frame count is one ``bracketFrameCounts`` offers, and the step is one of the app's
    /// ``DriveOptions/exposureBracketSteps``. The same limits as the bracket the drive strip turns on.
    ///
    /// - Parameter bracket: The bracket.
    func canBracket(_ bracket: BracketSettings) -> Bool {
        lens?.isoRange != nil && lens?.exposureDurationRange != nil
            && bracketFrameCounts.contains(bracket.frameCount) && driveOptions.exposureBracketSteps.contains(bracket.step)
    }

    /// The frames of a bracket taken once, for a Siri or Shortcuts request (issue #62), whether
    /// or not manual controls are on. It leaves ``bracket`` and every setting as they are.
    ///
    /// The base exposure is the person's ISO and shutter where set (only while manual controls
    /// are on; otherwise the settings are automatic), otherwise the camera's last reading.
    ///
    /// - Parameter bracket: The bracket.
    /// - Returns: The frames, or `nil` when the lens can't take it (``canBracket(_:)``) or the
    ///   camera hasn't reported an exposure yet.
    func bracketFrames(once bracket: BracketSettings) -> [BracketFrame]? {
        bracketPlan(once: bracket)?.map(\.frame)
    }

    /// Plans a bracket's frames around the base exposure, within the lens's ranges: the
    /// person's ISO and shutter where set (only while manual controls are on), otherwise the
    /// camera's last reading, which already includes exposure compensation. The parameter the
    /// person didn't set changes first, the shutter when neither is set.
    ///
    /// - Parameter bracket: The bracket.
    /// - Returns: One plan per frame, in the order taken, or `nil` when the lens can't take the
    ///   bracket or there is no base exposure yet.
    func bracketPlan(once bracket: BracketSettings) -> [BracketFramePlan]? {
        guard canBracket(bracket), let lens, let isoRange = lens.isoRange,
            let durationRange = lens.exposureDurationRange, let iso = settings.iso ?? lastReading?.iso,
            let duration = settings.shutter ?? lastReading?.exposureDuration
        else { return nil }
        return BracketFramePlan.plan(
            offsets: bracket.offsets, base: BracketFrame(iso: iso, exposureDuration: duration),
            shutterFirst: settings.shutter == nil || settings.iso != nil, isoRange: isoRange,
            durationRange: durationRange)
    }

    /// Whether the person set the shutter but not ISO, so a bracket changes ISO first; an
    /// interface says which value changes from frame to frame.
    public var bracketChangesISOFirst: Bool {
        settings.shutter != nil && settings.iso == nil
    }

    /// Applies the backend's readings until its stream ends. Interfaces
    /// run it in a `.task` while the camera is visible. Returns at once without manual controls.
    ///
    /// ``reading`` shows a reading only while manual controls are on or the Light Meter page is
    /// open (issue #245); in full auto the readings drive the fast shutter rule and the hints
    /// (``record(_:)``). Values of a camera that sends no picture are no reading: ``reading`` is `nil`
    /// until the camera measures again.
    public func observeReadings() async {
        guard let backend else { return }
        for await reading in backend.exposureReadings {
            guard reading.isMeasured else {
                self.reading = nil
                continue
            }
            if isEnabled || isLightMeterOpen { self.reading = reading }
            await record(reading)
        }
    }

    /// Handles one intent. ``CameraModel/send(_:)`` calls it.
    ///
    /// Settings intents have no effect while manual controls are off, except Metering on the open
    /// Light Meter page (``lightMeterMetering``). Interval shooting and
    /// bracketing work in full auto too (each photo is then a full-auto photo, and a bracket is
    /// planned around the camera's reading), so they always apply.
    ///
    /// - Parameters:
    ///   - intent: The intent.
    ///   - capture: Takes one photo of an interval series the way the shutter does, waiting
    ///     while the series is paused, and says what came of it.
    func handle(_ intent: ManualControlIntent, capture: @escaping @MainActor () async -> IntervalPhotoOutcome) async {
        var next = settings
        switch intent {
        case .setEnabled(let enabled):
            await setEnabled(enabled)
            return
        case .setBracket(let bracket):
            setBracket(bracket)
            return
        case .setInterval(let interval):
            self.interval = interval
            return
        case .startInterval:
            startInterval(capture: capture)
            return
        case .stopInterval:
            stopInterval()
            return
        case .setValue(let control, let value):
            set(control, to: value, in: &next)
        case .step(let control, let steps):
            step(control, by: steps, in: &next)
        case .matchShutterToFrameRate:
            if let matchingShutter { set(.shutter, to: matchingShutter, in: &next) }
        case .setTint(let tint):
            if availability(of: .whiteBalance).isAdjustable {
                let temperature = value(of: .whiteBalance) ?? WhiteBalancePreset.daylight.whiteBalance.temperature
                next.whiteBalance = WhiteBalance(temperature: temperature, tint: tint).limited
            }
        case .setWhiteBalancePreset(let preset):
            if availability(of: .whiteBalance).isAdjustable { next.whiteBalance = preset.whiteBalance }
        case .beginWhiteBalanceMeasurement:
            if canMeasureWhiteBalance { whiteBalanceMeasurement = .aiming }
            return
        case .takeWhiteBalanceMeasurement:
            await takeWhiteBalanceMeasurement()
            return
        case .cancelWhiteBalanceMeasurement:
            whiteBalanceMeasurement = .none
            return
        case .setAuto(let control):
            setAuto(control, in: &next)
        case .setExposureMode(let mode):
            if exposureModes.contains(mode) { setExposureMode(mode, in: &next) }
        case .setMetering(let mode):
            if !isEnabled {
                await setLightMeterMetering(mode)
                return
            }
            if capabilities.meteringModes.contains(mode) { next.metering = mode }
        case .setExposureLock(let locked):
            if !locked || canLockExposure { next.exposureLocked = locked }
            // The lock is for an exposure the camera sets whole. An aperture left from another lens
            // would otherwise take the exposure over, with the lock still on, back on that lens.
            if next.exposureLocked { next.aperture = nil }
        case .setFocusLock(let locked):
            if !locked || canLockFocus { next.focusLocked = locked }
        case .allAuto:
            next = .automatic
            exposureOfOtherMode = .automatic
            whiteBalanceMeasurement = .none
            if isEnabled, resetAids(), next == settings {
                await applyCurrentControls()
                return
            }
        }
        guard isEnabled, next != settings else { return }
        // The spot goes back to the middle when Metering changes (design 20, decision 131).
        if next.metering != settings.metering { _ = dropMeteringSpot() }
        // A white balance set in any other way ends a measurement and its result line.
        if next.whiteBalance != settings.whiteBalance { whiteBalanceMeasurement = .none }
        let previous = settings
        settings = next
        await apply(restoringOnFailure: previous)
        updateSteadyHint()
    }

    // MARK: - Rules

    /// Sets Metering from the Light Meter page with manual controls off (``lightMeterMetering``).
    /// Ignored while the page is closed and for a mode the lens doesn't offer. A preset never
    /// sends it in full auto, so neither a preset nor a Shortcut can set it. The spot goes back to the middle when Metering changes (design 20,
    /// decision 131). The choice is kept only when the camera takes it.
    ///
    /// - Parameter mode: The mode.
    private func setLightMeterMetering(_ mode: MeteringMode) async {
        guard isLightMeterOpen, capabilities.meteringModes.contains(mode) else { return }
        guard mode != settings.metering else {
            lightMeterMetering = mode
            return
        }
        _ = dropMeteringSpot()
        let previous = settings
        settings.metering = mode
        await apply(restoringOnFailure: previous)
        lightMeterMetering = settings.metering
    }

    /// Measures the white balance from the middle of the picture and holds it
    /// (``ManualControlIntent/takeWhiteBalanceMeasurement``).
    ///
    /// The backend reads the camera's value once (``ManualCaptureBackend/measureWhiteBalance()``).
    /// A usable value becomes the white balance, marked as measured, and is sent to the camera
    /// with the other settings. When the backend gives no usable value, or the camera refuses the
    /// settings, the white balance stays what it was and the measurement reads
    /// ``WhiteBalanceMeasurement/failed``. Ignored where ``canMeasureWhiteBalance`` is `false`.
    private func takeWhiteBalanceMeasurement() async {
        guard canMeasureWhiteBalance, let backend else { return }
        guard let measured = try? await backend.measureWhiteBalance(), measured.isUsable else {
            whiteBalanceMeasurement = .failed
            return
        }
        let previous = settings
        settings.whiteBalance = measured.whiteBalance
        await apply(restoringOnFailure: previous)
        guard settings.whiteBalance == measured.whiteBalance else {
            whiteBalanceMeasurement = .failed
            return
        }
        whiteBalanceMeasurement = measured.isAtCameraLimit ? .heldAtCameraLimit : .held
    }

    /// Ends ``WhiteBalanceMeasurement/aiming`` without a measurement; a result stays. ``CameraModel``
    /// calls it when a recording starts that needs one white balance from start to end.
    func stopAimingWhiteBalance() {
        if whiteBalanceMeasurement == .aiming { whiteBalanceMeasurement = .none }
    }

    /// Turns manual controls on or off. Either way every manual setting starts again from
    /// ``ManualSettings/automatic``: off returns everything to automatic, and on starts with every
    /// control on Auto and Exposure Mode P, also when exposure compensation was set in full auto
    /// with the Exposure control (issue #247; design 24, decision 137): it goes back to 0. A
    /// running interval series continues, with full-auto photos from then on, and a bracket
    /// stays on, planned around the camera's reading from then on. Either way the fast shutter
    /// rule and the steady hint start again from new readings (``resetReadingAids()``), and a
    /// spot placed on the Light Meter goes back to the middle.
    ///
    /// - Parameter enabled: Whether manual controls are on.
    private func setEnabled(_ enabled: Bool) async {
        guard enabled != isEnabled else { return }
        isEnabled = enabled
        whiteBalanceMeasurement = .none
        let wasLimited = longestAutoShutter != nil
        resetReadingAids()
        defer { updateSteadyHint() }
        if !enabled { reading = nil }
        let previous = settings
        settings = .automatic
        exposureOfOtherMode = .automatic
        let droppedSpot = dropMeteringSpot()
        // Full auto's limit doesn't apply to manual controls (P is the camera's own exposure), and
        // comes back without them.
        let limitChanged = enabled ? wasLimited : longestAutoShutter != nil
        if previous != settings || droppedSpot || limitChanged { await apply(restoringOnFailure: previous) }
    }

    /// Turns bracketing on with settings the lens supports, or off. A bracket turned on becomes
    /// the session's ``lastBracket``.
    ///
    /// - Parameter bracket: The bracket, or `nil` to turn it off.
    private func setBracket(_ bracket: BracketSettings?) {
        guard let bracket else {
            self.bracket = nil
            return
        }
        if bracketFrameCounts.contains(bracket.frameCount), driveOptions.exposureBracketSteps.contains(bracket.step) {
            self.bracket = bracket
            lastBracket = bracket
        }
    }

    /// Sets one control to a value, moved inside the lens's range, and keeps the exposure mode
    /// possible on the lens: before iOS 27 there is no shutter or ISO priority, so setting one
    /// also fixes the other at the value in use (manual mode).
    ///
    /// - Parameters:
    ///   - control: The control.
    ///   - value: The new value, in the control's unit.
    ///   - next: The settings to change.
    private func set(_ control: ManualControl, to value: Double, in next: inout ManualSettings) {
        guard availability(of: control).isAdjustable, let scale = scale(for: control) else { return }
        let value = value.limited(to: scale.range)
        switch control {
        case .exposureCompensation:
            next.exposureCompensation = value
        case .iso:
            next.iso = value
            next.exposureLocked = false
            if next.shutter == nil, !capabilities.supportsISOPriority { next.shutter = held(.shutter) }
        case .shutter:
            next.shutter = value
            next.exposureLocked = false
            if next.iso == nil, !capabilities.supportsShutterPriority { next.iso = held(.iso) }
        case .aperture:
            next.aperture = value
            next.exposureLocked = false
        case .focus:
            next.focus = value
            next.focusLocked = false
        case .whiteBalance:
            next.whiteBalance = WhiteBalance(temperature: value, tint: tint).limited
        }
    }

    /// Moves one control along its scale, or with no steps holds it where it is.
    ///
    /// Holding a control the camera sets keeps the camera's own value (``held(_:)``), so nothing changes
    /// in a recording at that moment; a control set by hand already stays as it is. A step then goes to
    /// the next marked value (``ControlScale/markedValue(from:steppedBy:)``).
    ///
    /// - Parameters:
    ///   - control: The control.
    ///   - steps: How many steps; negative moves down, and 0 holds the value.
    ///   - next: The settings to change.
    private func step(_ control: ManualControl, by steps: Int, in next: inout ManualSettings) {
        guard steps != 0 else {
            if !settings.isManual(control), let held = held(control) { set(control, to: held, in: &next) }
            return
        }
        guard let scale = scale(for: control), let current = startingValue(of: control) else { return }
        // Focus shows its position in whole steps, so it moves from the one shown: from the nearest
        // mark a step always changes the number.
        let value =
            control == .focus
            ? scale.value(from: current, steppedBy: steps) : scale.markedValue(from: current, steppedBy: steps)
        set(control, to: value, in: &next)
    }

    /// Returns one control to Auto, and keeps the exposure mode possible on the lens.
    ///
    /// - Parameters:
    ///   - control: The control.
    ///   - next: The settings to change.
    func setAuto(_ control: ManualControl, in next: inout ManualSettings) {
        switch control {
        case .exposureCompensation:
            next.exposureCompensation = 0
        case .iso:
            next.iso = nil
            if !capabilities.supportsShutterPriority { next.shutter = nil }
        case .shutter:
            next.shutter = nil
            if !capabilities.supportsISOPriority { next.iso = nil }
        case .aperture:
            next.aperture = nil
        case .focus:
            next.focus = nil
        case .whiteBalance:
            next.whiteBalance = nil
        }
    }

    /// Switches to an exposure mode the lens supports. A priority mode and Program put on Auto what the
    /// mode leaves to the camera, the aperture too; Manual keeps the aperture as it is.
    ///
    /// - Parameters:
    ///   - mode: The mode.
    ///   - next: The settings to change.
    private func setExposureMode(_ mode: ExposureMode, in next: inout ManualSettings) {
        switch mode {
        case .program:
            next.iso = nil
            next.shutter = nil
            next.aperture = nil
        case .aperturePriority:
            next.aperture = next.aperture ?? held(.aperture)
            next.iso = nil
            next.shutter = nil
        case .shutterPriority:
            next.shutter = next.shutter ?? held(.shutter)
            next.iso = nil
            next.aperture = nil
        case .isoPriority:
            next.iso = next.iso ?? held(.iso)
            next.shutter = nil
            next.aperture = nil
        case .manual:
            next.iso = next.iso ?? held(.iso)
            next.shutter = next.shutter ?? held(.shutter)
        }
        if mode != .program { next.exposureLocked = false }
    }

    /// The value to hold a control at when the camera hands it over: exactly what it is now, inside the
    /// lens's range, so that neither the picture nor a recording jumps. The aperture is the exception: it
    /// is held at the nearest f-number the system recommends, the ones its picker can show.
    ///
    /// - Parameter control: A control.
    /// - Returns: The value, or `nil` when the lens has no range for it.
    private func held(_ control: ManualControl) -> Double? {
        guard let scale = scale(for: control), let current = startingValue(of: control) else {
            return nil
        }
        return control == .aperture ? scale.values[scale.nearestIndex(to: current)] : current.limited(to: scale.range)
    }

    /// The value a control starts from when it is changed: its current value, or before the
    /// camera has reported one, a common starting point.
    ///
    /// - Parameter control: A control.
    /// - Returns: The value, or `nil` for an aperture the lens doesn't report.
    private func startingValue(of control: ManualControl) -> Double? {
        switch control {
        case .exposureCompensation: settings.exposureCompensation
        case .iso: value(of: .iso) ?? Self.fallbackISO
        case .shutter: value(of: .shutter) ?? Self.fallbackShutter
        case .aperture: value(of: .aperture)
        case .focus: value(of: .focus) ?? Self.fallbackFocus
        case .whiteBalance: value(of: .whiteBalance) ?? WhiteBalancePreset.daylight.whiteBalance.temperature
        }
    }

    /// Sends the settings to the camera. If the camera refuses them, the settings go back to
    /// what they were; if it isn't running, they are applied when it starts.
    ///
    /// - Parameter previous: The settings to restore when the camera refuses.
    func apply(restoringOnFailure previous: ManualSettings) async {
        // A focus bracket sets the camera itself while it runs or its range is set; the settings
        // still change and are applied when it ends (`CameraModel+FocusBracket.swift`).
        guard !holdsControls, let backend, let lens else { return }
        do {
            try await backend.applyControls(DeviceControls(settings: settings, lens: lens, assist: assist))
        } catch .configurationFailed {
            settings = previous
        } catch {
            // Not running: sessionDidStart() applies the settings when the camera starts.
        }
    }

    // MARK: - Interval shooting

    /// Starts an interval series: takes a photo, and starts the next one ``interval`` after the
    /// last one started, until ``IntervalSettings/count`` photos are taken, the time is up
    /// (``IntervalSettings/StopAfter/time``), or the series is stopped. Only photos taken and
    /// saved are counted: `capture` waits while the series is paused (``setIntervalPaused(_:)``)
    /// instead of skipping a photo. A photo that can't be taken for another reason (the camera
    /// stopped for good, or the photo failed) ends the series, and the camera says why.
    ///
    /// Photos are spaced start to start on the monotonic clock (issue #123, owner decision):
    /// - The next photo starts one interval after the moment the last one really started
    ///   (``IntervalPhotoOutcome/taken(startedAt:)``), so the time a photo takes to be exposed and
    ///   saved doesn't stretch the series.
    /// - A photo that takes longer than the interval makes the next one start as soon as it is
    ///   saved, and the series is marked behind schedule (``IntervalProgress/isBehindSchedule``)
    ///   until a photo fits its interval again. No photo is taken twice to catch up: the schedule
    ///   continues from each photo's own start.
    /// - A series paused past a start takes that photo when it resumes, and continues from it.
    ///
    /// A series that stops after a time ends at a fixed moment of the monotonic clock
    /// (``IntervalProgress/deadline``), set when it starts, so a change of the device's time
    /// doesn't move it: it takes another photo while the next start is before that moment, and
    /// when the time is up while it waits for the camera, `capture` says so and the series ends
    /// as finished. A photo that fails ends any series as stopped, also one that fails at or
    /// after the end (issue #105).
    ///
    /// - Parameter capture: Takes one photo and says whether it was taken and saved (and when it
    ///   started), the time was up while it waited, or it failed.
    private func startInterval(capture: @escaping @MainActor () async -> IntervalPhotoOutcome) {
        guard intervalProgress == nil else { return }
        let series = interval
        let duration: Duration? = series.stopAfter == .time ? .seconds(series.duration) : nil
        // With a start delay, the time starts at the first photo, after the delay (issue #213;
        // `beginIntervalTime()`).
        let deadline = series.startDelay == nil ? duration.map { clock.now() + $0 } : nil
        lastIntervalResult = nil
        runningInterval = series
        intervalHasBegun = false
        intervalProgress = IntervalProgress(
            taken: 0, total: series.stopAfter == .numberOfPhotos ? series.count : nil, deadline: deadline,
            duration: duration)
        intervalTask = Task {
            var taken = 0
            var missed = 0
            var end = IntervalEnd.stopped
            series: while true {
                let outcome = await capture()
                guard !Task.isCancelled else { return }
                let started: ContinuousClock.Instant
                switch outcome {
                case .taken(let startedAt):
                    taken += 1
                    started = startedAt
                case .missed(let startedAt):
                    // A missed photo keeps its place in the series (issue #213).
                    missed += 1
                    started = startedAt
                case .timeUp:
                    // Only a time that was up while the series waited finishes it; a photo that
                    // failed stops it, also when it failed at or after the end (issue #105).
                    end = .finished
                    break series
                case .stopped(let stop):
                    end = stop.intervalEnd
                    break series
                case .canceled, .failed:
                    break series
                }
                let nextStart = started + .seconds(series.interval)
                let isBehind = clock.now() >= nextStart
                intervalProgress = intervalProgress?.with(
                    taken: taken, missed: missed, nextPhotoStart: nextStart, isBehindSchedule: isBehind)
                guard hasTimeForAnotherPhoto(series, done: taken + missed, nextStart: nextStart) else {
                    end = .finished
                    break
                }
                // Behind schedule, the next photo starts at once.
                guard !isBehind else { continue }
                do {
                    try await clock.sleep(nextStart)
                } catch {
                    return
                }
            }
            endInterval(IntervalResult(end: end, taken: taken, missed: missed))
        }
    }

    /// Records how the running series ended, and clears it.
    ///
    /// - Parameter result: How it ended, with its counts.
    private func endInterval(_ result: IntervalResult) {
        lastIntervalResult = result
        intervalProgress = nil
        intervalTask = nil
        intervalHasBegun = false
    }

    /// Whether a series takes another photo after this one: fewer than its count are taken or
    /// missed, or, for a series that stops after a time, the next photo's start is before the end.
    ///
    /// - Parameters:
    ///   - series: The series' settings.
    ///   - done: The photos taken and missed so far.
    ///   - nextStart: When the next photo is due to start, on the monotonic clock.
    /// - Returns: Whether to take another photo.
    private func hasTimeForAnotherPhoto(_ series: IntervalSettings, done: Int, nextStart: ContinuousClock.Instant) -> Bool {
        guard let deadline = intervalProgress?.deadline else { return done < series.count }
        return nextStart < deadline
    }

    /// Marks the running series' first photo as begun, after its start delay, and starts the time
    /// of a series that stops after a time and has a start delay (issue #213): its time starts at
    /// the first photo. Does nothing after the first call for the series.
    func beginIntervalTime() {
        guard !intervalHasBegun, let progress = intervalProgress else { return }
        intervalHasBegun = true
        guard progress.deadline == nil, let duration = progress.duration else { return }
        intervalProgress = progress.with(deadline: clock.now() + duration)
    }

    /// Whether the manual shutter time is longer than the series' interval, so its photos follow
    /// one another rather than keep to the interval (decision 10 of the 1.0.0 plan): an interface
    /// says so in Interval Shooting before the series starts. Only a shutter set by hand is known
    /// in advance; in full auto, or with an automatic shutter, it is `false`.
    public var isShutterLongerThanInterval: Bool {
        guard isEnabled, let shutter = settings.shutter else { return false }
        return shutter > interval.interval
    }

    /// Whether the running series stops after a time and that time is up, on the monotonic clock.
    var isIntervalTimeUp: Bool {
        guard let deadline = intervalProgress?.deadline else { return false }
        return clock.now() >= deadline
    }

    /// Marks the running series as paused or running again, for the camera screen and the Live
    /// Activity. Does nothing while no series runs.
    ///
    /// - Parameter isPaused: Whether the series is paused.
    func setIntervalPaused(_ isPaused: Bool) {
        guard let progress = intervalProgress, progress.isPaused != isPaused else { return }
        intervalProgress = progress.with(isPaused: isPaused)
    }

    /// Stops the running interval series, if any.
    private func stopInterval() {
        guard let progress = intervalProgress else { return }
        intervalTask?.cancel()
        endInterval(IntervalResult(end: .stopped, taken: progress.taken, missed: progress.missed))
    }
}
