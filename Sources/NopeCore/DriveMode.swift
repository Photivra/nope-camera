import Foundation
import Observation

/// What one press of the shutter does: take one photo, start the self-timer, take a burst, or
/// start an interval series (issue #68, "Drive"). Single is the default.
///
/// Stability: stable since 1.2.
public enum DriveMode: Hashable, Sendable {
    /// One photo per press.
    case single

    /// A countdown, then one photo (issue #39).
    case timer(SelfTimerDelay)

    /// A rapid run of single, unprocessed frames, each saved as its own photo (issue #46).
    case burst

    /// An interval series (issue #48): separate photos at a fixed interval, with the interval
    /// and count chosen with ``ManualControlIntent/setInterval(_:)``
    /// (``ManualControlsModel/interval``). It works in full auto and with manual controls on.
    case interval

    /// Every mode, in the order an interface lists them: single, 3 s, 10 s, burst, interval.
    public static let allCases: [DriveMode] = [.single, .timer(.threeSeconds), .timer(.tenSeconds), .burst, .interval]
}

/// How a shutter moved: a hardware shutter button (the volume buttons or the Camera Control,
/// issue #37), or the on-screen shutter in burst mode (docs/design/BURST.md, 3.1).
///
/// Stability: stable since 1.2.
///
/// The app maps the system's capture event phases to these values (AVKit, `AVCaptureEvent`);
/// an interface maps the on-screen shutter's touch to them.
public enum ShutterPhase: Equatable, Sendable {
    /// The shutter went down.
    case pressed

    /// The shutter came up.
    case released

    /// The system cancelled the press, or the finger slid off the on-screen shutter.
    case cancelled
}

/// The earlier name of ``ShutterPhase``, from when only the hardware buttons reported phases.
@available(*, deprecated, renamed: "ShutterPhase")
@_spi(NopeInternals) public typealias HardwareButtonPhase = ShutterPhase

/// How fast a burst takes its photos (docs/design/BURST.md, 3.2). The speed chosen is stored
/// (``NopeSettings/burstSpeed``, issue #265): a new install, and a device that ran 1.0.0, start at
/// ``fast``.
///
/// Stability: stable since 1.2.
///
/// The raw values are stored in the settings, presets and the Lock Screen camera's snapshot:
/// never rename one.
public enum BurstSpeed: String, CaseIterable, Hashable, Sendable {
    /// Each photo is requested as soon as the camera is ready for it. No rate is promised: the
    /// rate is the camera's and the saving's.
    case fast

    /// The same, with at least ``minimumFrameInterval`` between the starts of two photos: at
    /// most ``maximumPhotosPerSecond`` a second, and fewer when the camera needs longer.
    case slow

    /// The least time between the starts of two photos, or `nil` for none.
    public var minimumFrameInterval: Duration? {
        switch self {
        case .fast: nil
        case .slow: .milliseconds(500)
        }
    }

    /// The most photos a second this speed takes, or `nil` when only the camera limits it. Slow
    /// is worded "up to" this figure: it can take fewer.
    public var maximumPhotosPerSecond: Int? {
        switch self {
        case .fast: nil
        case .slow: 2
        }
    }
}

/// Who began a burst, so an interface knows how it ends: "Release to stop" for a held shutter,
/// Stop Burst for the others (docs/design/BURST.md, 4.1).
///
/// Stability: stable since 1.2.
public enum BurstStart: Hashable, Sendable {
    /// A shutter held down: the on-screen shutter or a hardware button. It ends when the
    /// shutter comes up.
    case held

    /// Start Burst, which needs no holding (``DriveIntent/startBurst``). It ends with the
    /// shutter, Stop Burst or at the app's ``DriveOptions/maximumBurstFrames``.
    case started

    /// A set number of photos: a Siri or Shortcuts request (issue #62), or one photo for a press
    /// of the shutter that reports no phases (``CameraIntent/capture``). Always at ``BurstSpeed/fast``.
    case counted
}

/// A request about the drive mode, the self-timer or a burst, sent as ``CameraIntent/drive(_:)``.
///
/// Stability: stable since 1.2.
public enum DriveIntent: Equatable, Sendable {
    /// Choose what the shutter does. Ignored while a countdown or burst runs.
    case setMode(DriveMode)

    /// Count down this many seconds, then take one photo, whatever the drive mode. Ignored while
    /// a photo can't be taken or a countdown or burst runs. A Siri or Shortcuts request with a
    /// delay (issue #62) sends it.
    ///
    /// - Parameter seconds: The delay, at least 1.
    case startTimer(seconds: Int)

    /// Stop the countdown without taking a photo.
    case cancelTimer

    /// Stop a running burst after the frame being taken. Every frame already taken is saved.
    case stopBurst

    /// A hardware shutter button moved. In burst mode, holding it takes a burst until it comes
    /// up; in the other modes, it acts like the on-screen shutter when it comes up, as the
    /// system Camera app does.
    case hardwareButton(ShutterPhase)

    /// The on-screen shutter moved, in burst mode: touching down takes the first photo at once
    /// and starts a burst, which ends when the shutter comes up, the finger slides off or the
    /// touch is cancelled (docs/design/BURST.md, 3.1). Ignored in the other modes, where the
    /// shutter sends ``CameraIntent/capture`` when it comes up.
    case shutter(ShutterPhase)

    /// Start a burst that needs no holding, in burst mode: it ends with the shutter, Stop Burst
    /// or at the app's ``DriveOptions/maximumBurstFrames``. Ignored outside burst mode, with the astro
    /// helper on, while a photo can't be taken, and while a countdown or burst runs.
    case startBurst

    /// Choose the burst speed (``DriveModel/burstSpeed``). Ignored while a countdown or burst
    /// runs. The app stores the choice (``NopeSettings/burstSpeed``, issue #265).
    ///
    /// - Parameter speed: The speed.
    case setBurstSpeed(BurstSpeed)

    /// Choose the self-timer's delay (``DriveModel/timerDelay``): the one Timer uses. In Timer mode,
    /// outside a bracket, the mode takes the new delay at once. Ignored while a countdown or burst
    /// runs. The app stores the choice (``NopeSettings/timerDelay``, issue #265).
    ///
    /// - Parameter delay: The delay.
    case setTimerDelay(SelfTimerDelay)
}

/// The Timer, Burst and Interval choices that are remembered between launches and saved in presets
/// (issue #265; docs/design/release-1.1-final.md, section 37; issue #274, docs/design/release-1.2.md,
/// section 1): the self-timer's delay, the burst speed, whether Timer is the chosen mode, and the
/// interval series. The camera's are ``CameraModel/rememberedDrive``; the stored ones are
/// ``NopeSettings/rememberedDrive``.
///
/// Stability: stable since 1.2.
public struct RememberedDrive: Equatable, Sendable {
    /// The self-timer's delay.
    public var timerDelay: SelfTimerDelay

    /// The burst speed chosen.
    public var burstSpeed: BurstSpeed

    /// Whether Timer is the chosen mode, so the camera opens on it.
    public var startsOnTimer: Bool

    /// The interval series: its interval, its number of photos or time, and its options (issue
    /// #274). `nil` in stored choices where none is stored (a new install, an update from 1.1.0,
    /// Factory Defaults): the camera then keeps the series it has, the app's factory camera's.
    /// The camera's choices always hold one.
    public var interval: IntervalSettings?

    /// Creates the choices. The defaults are those of a new install: 3 seconds, Fast, not on
    /// Timer, and no stored interval series.
    ///
    /// - Parameters:
    ///   - timerDelay: The self-timer's delay.
    ///   - burstSpeed: The burst speed.
    ///   - startsOnTimer: Whether Timer is the chosen mode.
    ///   - interval: The interval series, or `nil` for none stored.
    public init(
        timerDelay: SelfTimerDelay = .threeSeconds, burstSpeed: BurstSpeed = .fast, startsOnTimer: Bool = false,
        interval: IntervalSettings? = nil
    ) {
        self.timerDelay = timerDelay
        self.burstSpeed = burstSpeed
        self.startsOnTimer = startsOnTimer
        self.interval = interval
    }
}

/// The progress of a running burst, or of an astro run.
///
/// Stability: stable since 1.2.
public struct BurstProgress: Equatable, Sendable {
    /// The frames taken so far.
    public let taken: Int

    /// The frames saved so far. Saving follows taking, so it can be one behind.
    public let saved: Int

    /// Who began the burst. An astro run reports ``BurstStart/started``.
    public let start: BurstStart

    /// The photos a second over the most recent photos of this burst (``DriveModel/rateWindow``),
    /// measured from their times, or `nil` before the third photo (docs/design/BURST.md, 3.3).
    public let rate: Double?

    /// Whether no more photos will be taken and the last ones are being saved. A new burst
    /// can't start until they are.
    public let isSaving: Bool

    /// Creates a progress value.
    ///
    /// - Parameters:
    ///   - taken: The frames taken so far.
    ///   - saved: The frames saved so far.
    ///   - start: Who began the burst.
    ///   - rate: The measured photos a second, or `nil`.
    ///   - isSaving: Whether only saving is left.
    public init(taken: Int, saved: Int, start: BurstStart = .started, rate: Double? = nil, isSaving: Bool = false) {
        self.taken = taken
        self.saved = saved
        self.start = start
        self.rate = rate
        self.isSaving = isSaving
    }

    /// The same progress with some values changed.
    ///
    /// - Parameters:
    ///   - taken: The frames taken so far.
    ///   - saved: The frames saved so far.
    ///   - rate: The measured photos a second.
    ///   - isSaving: Whether only saving is left.
    /// - Returns: The new progress.
    func with(taken: Int? = nil, saved: Int? = nil, rate: Double?? = nil, isSaving: Bool? = nil) -> BurstProgress {
        BurstProgress(
            taken: taken ?? self.taken, saved: saved ?? self.saved, start: start, rate: rate ?? self.rate,
            isSaving: isSaving ?? self.isSaving)
    }
}

/// Why a burst ended.
///
/// Stability: stable since 1.2.
public enum BurstEnd: Equatable, Sendable {
    /// The person let go of the button, or pressed Stop.
    case stopped

    /// The burst reached the app's ``DriveOptions/maximumBurstFrames``, or an astro run took all its frames.
    case limitReached

    /// The burst took the number of frames asked for: a Siri or Shortcuts request's count (issue
    /// #62), fewer than the app's ``DriveOptions/maximumBurstFrames``, which Siri reports, so an interface
    /// needn't announce it.
    case countReached

    /// The next frame wouldn't fit in the device's free storage (issue #44).
    case storageFull

    /// The camera stopped running, for example because of an interruption or a lens change.
    case cameraStopped

    /// The battery is at or below the app's ``TimingOptions/seriesStopBatteryLevel`` and not charging. Only astro
    /// runs stop for it; a burst is too short to need it.
    case batteryLow

    /// A frame couldn't be taken or saved; ``CameraModel/captureStatus`` holds the error.
    case failed
}

/// How the last burst went: why it ended, how many frames were saved, and how fast it ran.
///
/// Stability: stable since 1.2.
public struct BurstResult: Equatable, Sendable {
    /// Why it ended.
    public let end: BurstEnd

    /// The frames saved, each its own photo.
    public let saved: Int

    /// The frames taken. Every frame taken is saved unless one failed.
    public let taken: Int

    /// Who began the burst. An astro run reports ``BurstStart/started``.
    public let start: BurstStart

    /// The time from the first photo to the last; zero for fewer than two photos.
    public let duration: Duration

    /// The photos a second over the whole burst: the photos taken less one, divided by
    /// ``duration``; `nil` under three photos (docs/design/BURST.md, 3.3).
    public let rate: Double?

    /// Creates a result.
    ///
    /// - Parameters:
    ///   - end: Why it ended.
    ///   - saved: The frames saved.
    ///   - taken: The frames taken; `saved` when not given.
    ///   - start: Who began the burst.
    ///   - duration: The time from the first photo to the last, in the clock's units.
    ///   - rate: The photos a second, or `nil`.
    public init(
        end: BurstEnd, saved: Int, taken: Int? = nil, start: BurstStart = .started, duration: Duration = .zero,
        rate: Double? = nil
    ) {
        self.end = end
        self.saved = saved
        self.taken = taken ?? saved
        self.start = start
        self.duration = duration
        self.rate = rate
    }

    /// Whether an interface shows a summary of this burst ("12 photos saved", the time and the
    /// rate) until the next action: a burst of two photos or more that the person ended, not a
    /// Siri or Shortcuts count and not a failure. A burst of one photo is a photo.
    public var hasSummary: Bool {
        switch start {
        case .counted: false
        case .held, .started: end == .stopped && saved >= 2
        }
    }
}

/// The drive mode and the state of the self-timer and of a burst.
///
/// Stability: stable since 1.2.
///
/// ``CameraModel`` owns one as ``CameraModel/drive``. An interface reads it and sends
/// ``DriveIntent`` values as ``CameraIntent/drive(_:)``; the shutter itself sends
/// ``CameraIntent/capture``, and the model applies the mode. Single is the default. The model
/// stores nothing itself: the app stores the delay, the speed and whether Timer was chosen in
/// ``NopeSettings``, and gives them back at launch (``CameraModel/restoreDrive(from:)``, issue
/// #265). Only Timer is opened again after a relaunch; every other mode starts in single
/// (AGENTS.md, "Cognitive": no surprise modes; decision 149 (a)).
@MainActor
@Observable
public final class DriveModel {
    /// What the shutter does.
    public private(set) var mode = DriveMode.single

    /// The self-timer.
    public let countdown: Countdown

    /// The running burst, or `nil` when none runs.
    public private(set) var burstProgress: BurstProgress?

    /// How the last burst ended, or `nil` before the first one. Cleared when the next starts.
    public private(set) var lastBurst: BurstResult?

    /// The burst speed chosen: ``BurstSpeed/fast`` until one is chosen or restored from the
    /// settings (``CameraModel/restoreDrive(from:)``; issue #265, which replaces
    /// docs/design/BURST.md, decision 13). ``CameraModel/burstSpeed`` is the speed a burst on the
    /// selected lens uses: Slow chosen stays chosen on a lens that offers only Fast.
    public private(set) var burstSpeed = BurstSpeed.fast

    /// The self-timer's delay: the one Timer uses (``DriveIntent/setTimerDelay(_:)``). 3 seconds
    /// until one is chosen or restored from the settings (``CameraModel/restoreDrive(from:)``,
    /// issue #265). A bracket's start delay is the bracket's own and doesn't change it.
    public private(set) var timerDelay = SelfTimerDelay.threeSeconds

    /// The photos a second measured at Fast in this session's bursts, by lens: the last whole
    /// burst of three photos or more on each. Not stored. It decides whether Slow is offered
    /// (``offersSlowBurst(on:)``).
    private(set) var measuredFastRates: [Lens.ID: Double] = [:]

    /// Whether the person asked the running burst to stop.
    private var isStopRequestedByPerson = false

    /// The shutter presses that are down, by source, numbered (issue #100). The model records
    /// each press and release here as it arrives, before any work starts.
    var holds = ShutterHolds()

    /// Whether a shutter that starts a held burst is down now: the on-screen shutter in burst
    /// mode or a hardware button. A held burst stops after its first photo once no shutter is
    /// down, also when it came up before the burst began. Each source has its own hold, so a
    /// press and release of a second button doesn't end the first one's burst.
    var isShutterHeld: Bool {
        holds.isAnyHeld
    }

    /// Who began the burst that is about to start or runs.
    private var start = BurstStart.counted

    /// Whether a press has asked for a burst that hasn't begun yet: the press is handled at once
    /// and the burst starts in a task just after (issue #100), so a second press in between
    /// mustn't start a second burst.
    private(set) var isBurstPrepared = false

    /// The time of the first photo of the running burst.
    private var firstPhotoTime: ContinuousClock.Instant?

    /// The times of the most recent photos of the running burst, up to ``rateWindow`` of them,
    /// oldest first.
    private var recentPhotoTimes: [ContinuousClock.Instant] = []

    /// Waits a number of seconds: between countdown ticks, and between the photos of a Slow
    /// burst.
    let sleep: @Sendable (Double) async throws -> Void

    /// Reads the monotonic clock, to time a burst's photos for its rate.
    let now: @Sendable () -> ContinuousClock.Instant

    /// How many of the most recent photos the running rate is measured over (docs/design/BURST.md,
    /// 3.3): enough to smooth one slow save, few enough to follow a change.
    nonisolated public static let rateWindow = 5

    /// The fewest photos a rate is shown for: with two, one gap would be shown as a rate.
    nonisolated public static let minimumPhotosForRate = 3

    /// The rate at Fast, in photos a second, below which Slow isn't offered on a lens: about 3 a
    /// second (owner decision 3, docs/design/BURST.md, 2026-11-18). Below it, Slow at up to 2 a
    /// second would barely differ from Fast. Measured in this session; no figure is assumed for
    /// a device.
    nonisolated public static let slowBurstMinimumFastRate = 3.0

    /// Creates the model in single mode, at the Fast burst speed.
    ///
    /// - Parameters:
    ///   - clock: The camera model's clock: the countdown counts to a moment of it, and Slow
    ///     photos wait on it.
    ///   - measure: Reads the monotonic clock that times a burst's photos: `clock`'s, unless the
    ///     camera model was made with the older seconds sleep.
    init(clock: NopeClock, measuredBy measure: @escaping @Sendable () -> ContinuousClock.Instant) {
        countdown = Countdown(clock: clock)
        sleep = { try await clock.sleep(seconds: $0) }
        now = measure
    }

    /// Creates the model with a sleep of a number of seconds, as tests written before
    /// ``NopeClock`` pass: Slow photos wait on it directly, and the countdown on a clock stepped by
    /// it (``NopeClock/stepped(by:now:)``).
    ///
    /// - Parameters:
    ///   - sleep: Waits a number of seconds between countdown ticks and between Slow photos.
    ///   - now: Reads the clock that times a burst's photos.
    init(
        sleep: @escaping @Sendable (Double) async throws -> Void,
        now: @escaping @Sendable () -> ContinuousClock.Instant = { .now }
    ) {
        countdown = Countdown(clock: .stepped(by: sleep))
        self.sleep = sleep
        self.now = now
    }

    /// Whether the running burst should stop before its next photo: the person asked, or the
    /// shutter that holds it came up after its first photo.
    var isBurstStopRequested: Bool {
        guard let progress = burstProgress else { return false }
        if isStopRequestedByPerson { return true }
        return start == .held && !isShutterHeld && progress.taken >= 1
    }

    /// Whether the running burst stops after the frame in flight, before that frame has
    /// returned: the person asked it to stop, or it is held and no shutter is down any more. A
    /// held burst whose shutter came up before its first photo still takes that one photo
    /// (``isBurstStopRequested``), and starts no second request beside it (``CaptureQueue``).
    var stopsAfterFrameInFlight: Bool {
        isStopRequestedByPerson || (start == .held && !isShutterHeld)
    }

    /// Whether the running burst is held (``BurstStart/held``): it overlaps its requests only
    /// after its first photo, so a tap still takes one photo (``CaptureQueue``).
    var isHeldBurst: Bool {
        start == .held
    }

    /// Whether a countdown or a burst runs, so the shutter stops it instead of taking a photo.
    public var isBusy: Bool {
        countdown.isRunning || burstProgress != nil
    }

    /// Changes the mode, unless a countdown or burst runs.
    ///
    /// - Parameter mode: The new mode.
    func setMode(_ mode: DriveMode) {
        guard !isBusy else { return }
        self.mode = mode
    }

    /// Chooses the burst speed, unless a countdown or burst runs.
    ///
    /// - Parameter speed: The speed.
    func setBurstSpeed(_ speed: BurstSpeed) {
        guard !isBusy else { return }
        burstSpeed = speed
    }

    /// Chooses the self-timer's delay, unless a countdown or burst runs. The mode is left as it is;
    /// ``CameraModel`` moves a Timer mode to the new delay.
    ///
    /// - Parameter delay: The delay.
    func setTimerDelay(_ delay: SelfTimerDelay) {
        guard !isBusy else { return }
        timerDelay = delay
    }

    /// Whether Slow is offered on a lens: unless a burst at Fast on it measured under
    /// ``slowBurstMinimumFastRate`` in this session.
    ///
    /// - Parameter lensID: The lens, or `nil` before the camera is ready.
    /// - Returns: `false` only when Fast on that lens is known to be slower than the threshold.
    public func offersSlowBurst(on lensID: Lens.ID?) -> Bool {
        guard let lensID, let rate = measuredFastRates[lensID] else { return true }
        return rate >= Self.slowBurstMinimumFastRate
    }

    /// Keeps the rate a burst at Fast measured on a lens, for ``offersSlowBurst(on:)``.
    ///
    /// - Parameters:
    ///   - rate: The whole burst's photos a second.
    ///   - lensID: The lens it was taken with.
    func recordFastRate(_ rate: Double, on lensID: Lens.ID) {
        measuredFastRates[lensID] = rate
    }

    /// Sets who begins the next burst, which ``beginBurst()`` uses, and marks it as asked for
    /// until it begins or ``abandonPreparedBurst()`` says it won't. A stop asked for in between
    /// (``requestBurstStop()``) applies to it.
    ///
    /// - Parameter start: Who begins it.
    func prepareBurst(start: BurstStart) {
        self.start = start
        isStopRequestedByPerson = false
        isBurstPrepared = true
    }

    /// Forgets a burst that was asked for and could not begin.
    func abandonPreparedBurst() {
        isBurstPrepared = false
        isStopRequestedByPerson = false
    }

    /// Marks a burst as started.
    func beginBurst() {
        isBurstPrepared = false
        lastBurst = nil
        firstPhotoTime = nil
        recentPhotoTimes = []
        burstProgress = BurstProgress(taken: 0, saved: 0, start: start)
    }

    /// Asks the running burst to stop after the frame being taken.
    func requestBurstStop() {
        guard burstProgress != nil || isBurstPrepared else { return }
        isStopRequestedByPerson = true
    }

    /// Counts a frame taken, at the clock's time now, and updates the running rate.
    func recordTaken() {
        guard let progress = burstProgress else { return }
        let time = now()
        if firstPhotoTime == nil { firstPhotoTime = time }
        recentPhotoTimes.append(time)
        if recentPhotoTimes.count > Self.rateWindow { recentPhotoTimes.removeFirst() }
        burstProgress = progress.with(
            taken: progress.taken + 1,
            rate: .some(Self.rate(photos: recentPhotoTimes.count, first: recentPhotoTimes.first, last: recentPhotoTimes.last)))
    }

    /// Counts a frame saved.
    func recordSaved() {
        burstProgress = burstProgress.map { $0.with(saved: $0.saved + 1) }
    }

    /// Marks the burst as taking no more photos: only the last ones are being saved.
    func beginSaving() {
        burstProgress = burstProgress.map { $0.with(isSaving: true) }
    }

    /// Marks the burst as ended.
    ///
    /// - Parameter end: Why it ended.
    func endBurst(_ end: BurstEnd) {
        let taken = burstProgress?.taken ?? 0
        let last = recentPhotoTimes.last
        let duration = firstPhotoTime.flatMap { first in last.map { $0 - first } } ?? .zero
        lastBurst = BurstResult(
            end: end, saved: burstProgress?.saved ?? 0, taken: taken, start: burstProgress?.start ?? start,
            duration: duration, rate: Self.rate(photos: taken, first: firstPhotoTime, last: last))
        burstProgress = nil
        isStopRequestedByPerson = false
    }

    /// Photos a second: the photos less one over the time from the first to the last, or `nil`
    /// under ``minimumPhotosForRate`` photos or without time between them.
    ///
    /// - Parameters:
    ///   - photos: The photos counted.
    ///   - first: The first one's time.
    ///   - last: The last one's time.
    /// - Returns: The rate, or `nil`.
    static func rate(photos: Int, first: ContinuousClock.Instant?, last: ContinuousClock.Instant?) -> Double? {
        guard photos >= minimumPhotosForRate, let first, let last else { return nil }
        let seconds = (last - first) / .seconds(1)
        guard seconds > 0 else { return nil }
        return Double(photos - 1) / seconds
    }
}
