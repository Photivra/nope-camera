import Foundation
import Observation

/// The Apple Watch side's link to the iPhone app: sends a message and waits for the reply.
///
/// Stability: stable since 1.2.
///
/// The watch app implements it with WatchConnectivity (`WCSession.sendMessageData`); tests and
/// the watch UI tests pass a fake. Only the bytes of ``WatchCommand`` values cross it.
@MainActor
public protocol PhoneLink: AnyObject {
    /// Whether the iPhone app can get a message now (`WCSession.isReachable`).
    var isPhoneReachable: Bool { get }

    /// Sends a message to the iPhone app and waits for its reply.
    ///
    /// - Parameter message: The encoded ``WatchCommand``.
    /// - Returns: The encoded ``PhoneUpdate`` the phone replied with.
    /// - Throws: When the message couldn't be delivered or the phone didn't reply.
    func send(_ message: Data) async throws -> Data
}

/// The Apple Watch app's model (issue #63): the shutter and the delay, and the phone camera's
/// status and the last result.
///
/// Stability: stable since 1.2.
///
/// The watch takes no photos and runs no timer of its own: it sends ``WatchCommand`` values to
/// the iPhone app, whose camera does the capture and whose self-timer counts down. The watch
/// shows what the phone reports. An interface reads ``display``, ``lastResult`` and
/// ``delay``, shows ``mainAction`` as its main button, and calls ``performMainAction()`` (or
/// ``takePhoto()``, ``startBurst()``, ``stopBurst()`` and ``cancelTimer()``) and ``refresh()``.
/// In Burst the main button starts a burst on the phone and then stops it (issue #181). While it shows
/// Connecting or that it can't reach the phone, it asks again on a schedule
/// (``WatchRetrySchedule``) while the interface runs ``keepAsking()`` and the app is active
/// (``isActive``; issue #170), for about 30 seconds; then it stops (``hasStoppedAsking``), and
/// the interface shows "Can't reach your iPhone." with Try Again (``tryAgain()``; decision 144
/// (a)). The asking starts again when the phone becomes reachable, the app becomes active, or
/// the person taps Try Again.
///
/// ```swift
/// let remote = WatchRemote(link: session)
/// await remote.refresh()          // when the app opens
/// remote.delay = .threeSeconds
/// await remote.takePhoto()        // display: .waiting, then .countingDown(3), …
/// remote.lastResult               // .saved(isSigned: true)
/// ```
@MainActor
@Observable
public final class WatchRemote {
    /// The main button: what it does now.
    public enum MainAction: Equatable, Sendable {
        /// Take Photo.
        case takePhoto
        /// Start Burst, in Burst (issue #181).
        case startBurst
        /// Stop, while a burst runs.
        case stopBurst
        /// Start Recording, in Video (issue #22).
        case startRecording
        /// Start Time-lapse, in Video with Time-lapse on.
        case startTimeLapse
        /// Stop, while the phone records.
        case stopRecording
        /// Cancel Timer, while the phone's self-timer runs.
        case cancelTimer
    }

    /// What the watch shows, from the link and the phone's status.
    public enum Display: Equatable, Sendable {
        /// The watch hasn't heard from the phone yet. Show a neutral placeholder.
        case connecting

        /// The iPhone app can't be reached: the phone is away, off or locked, or the app is
        /// closed or in the background. Say to unlock the phone and open the app.
        case phoneNotReachable

        /// The phone can't be reached while a burst the watch started was running (issue #181):
        /// the phone ends it if the watch stays out of reach (``WatchBurstGuard``). Say so, and
        /// show Stop unavailable.
        case phoneNotReachableDuringBurst

        /// The phone's camera is ready. Enable the shutter.
        case ready

        /// The phone's camera is ready in Burst (issue #181). Enable Start Burst.
        case burstReady

        /// The phone's self-timer runs, with the seconds left. Show, announce and offer cancel.
        case countingDown(secondsLeft: Int)

        /// The phone's self-timer runs before a burst the watch started, with the seconds left.
        /// Show, announce and offer cancel.
        case countingDownToBurst(secondsLeft: Int)

        /// A burst runs on the phone, with the phone's count of photos taken. Offer Stop.
        case burstRunning(count: Int)

        /// A burst stopped and its photos are being saved, with the phone's count. Keep Start
        /// Burst disabled.
        case burstSaving(count: Int)

        /// A photo was asked for and the phone is taking or saving one, or is busy with
        /// another. Keep the shutter disabled.
        case waiting

        /// The phone's camera is ready in Video (issue #22). Enable Start Recording.
        case videoReady(WatchVideoReady)

        /// The phone's self-timer runs before a recording, with the seconds left. Show, announce
        /// and offer cancel.
        case countingDownToRecording(secondsLeft: Int)

        /// The phone is starting to record. Keep Start Recording disabled.
        case startingRecording

        /// The phone records. Show the red screen with ``WatchRemote/recordingElapsed(at:)``, and
        /// offer Stop.
        case recording(WatchRecording)

        /// The phone finishes and saves the recording. Keep Start Recording disabled.
        case savingVideo

        /// The phone's camera can't take a photo now. Say why.
        case unavailable(WatchCameraProblem)

        /// The phone and watch apps are different versions (``WatchMessageCoding/version``), so
        /// neither can read the other's messages. Say to update the app on both.
        case otherVersion
    }

    /// How long ago the last result arrived, as the watch shows it beside the result (issue
    /// #171): under a minute, or a number of whole minutes.
    public enum ResultAge: Equatable, Sendable {
        /// Under a minute.
        case justNow

        /// This many whole minutes, from 1 to 29.
        case minutes(Int)
    }

    /// One haptic to play. A new one has a new number, so the same pattern twice plays twice.
    public struct HapticCue: Equatable, Sendable {
        /// The haptic's number.
        public let id: Int

        /// The pattern.
        public let pattern: WatchRecordingHaptics.Pattern

        /// Creates a haptic to play.
        ///
        /// - Parameters:
        ///   - id: The haptic's number.
        ///   - pattern: The pattern.
        init(id: Int, pattern: WatchRecordingHaptics.Pattern) {
            self.id = id
            self.pattern = pattern
        }
    }

    /// Whether the phone has been reached, and how the last attempt went.
    private enum Connection: Equatable {
        /// Not tried yet, or the last message failed or timed out: asked again by the schedule.
        case connecting
        /// The watch's session reports the phone unreachable.
        case notReachable
        /// The last message got a reply.
        case connected
    }

    /// The delay for the next photo. The watch keeps it only while its app runs.
    public var delay = WatchDelay.none

    /// The phone's last reported status, or `nil` before the first reply.
    public private(set) var status: WatchStatus?

    /// How the last photo the watch asked for ended, or `nil` before one ends. Cleared when the
    /// next photo is asked for. ``WatchResult/notUnderstood`` is never kept here: it is shown as
    /// ``Display/otherVersion``.
    public private(set) var lastResult: WatchResult?

    /// When ``lastResult`` arrived, on the clock's monotonic time, or `nil` without one.
    public private(set) var lastResultTime: ContinuousClock.Instant?

    /// How long the last result is shown after it arrived: 30 minutes (docs/design/release-1.1.md,
    /// 26.2). It is also gone when the watch app starts again, because the model starts empty.
    public static let resultShownFor = Duration.seconds(30 * 60)

    /// Whether the last message from the phone couldn't be read, or the phone couldn't read the
    /// watch's: the two apps are different versions. Cleared by the next message that reads.
    public private(set) var isOtherVersion = false

    /// Why the photos of ``lastResult`` aren't all signed (``PhoneUpdate/unsignedReason``), or
    /// `nil` when they are, there is no result, or the phone didn't say. Show
    /// ``SignatureStatus/UnsignedReason/turnedOff`` as plain status: signing is off by choice.
    public private(set) var lastUnsignedReason: SignatureStatus.UnsignedReason?

    /// Whether a photo or burst was asked for and its result hasn't arrived yet.
    public private(set) var isAwaitingResult = false

    /// Whether the watch started the burst it is waiting for (issue #181): from Start Burst until
    /// its result arrives.
    public private(set) var isAwaitingBurst = false

    /// The latest haptic the phone asked for, or `nil` before one (``PhoneUpdate/haptic``). Play
    /// it when it changes. One that arrives while the app isn't active is dropped: watchOS plays
    /// haptics only for an active app.
    public private(set) var hapticCue: HapticCue?

    /// When the recording started, on the clock's monotonic time and later by the time it was paused,
    /// or `nil` while the phone doesn't record or the recording is paused.
    public private(set) var recordingStart: ContinuousClock.Instant?

    /// How long a paused recording is, or `nil` while none is paused.
    private var pausedElapsed: Duration?

    /// Whether the last recording stopped on an error and the person hasn't seen it yet. The
    /// interface says "Recording stopped. Check your iPhone." in place of the ready line until
    /// ``resultSeen()`` or the next recording.
    public private(set) var showsRecordingStopped = false

    /// Whether the phone last reported Time-lapse, for the button while a recording is saved.
    private var isTimeLapse = false

    /// Whether the watch app is active: in the foreground with its screen on. The interface sets
    /// it from the scene's phase. The status is asked for again (``keepAsking()``) only while it
    /// is `true`, so nothing runs with the screen off (AGENTS.md, "Battery"). Becoming active
    /// starts the asking again after it stopped (``hasStoppedAsking``).
    public var isActive = false {
        didSet {
            if isActive, !oldValue { hasStoppedAsking = false }
        }
    }

    /// Whether the asking again ran its whole schedule (``WatchRetrySchedule/askingTime``) without
    /// reaching the phone, and stopped (decision 144 (a)). While it is `true` the interface shows
    /// "Can't reach your iPhone." with Try Again (``tryAgain()``) in place of asking again. It is
    /// cleared when the phone answers or becomes reachable, when the app becomes active, and by
    /// Try Again.
    public private(set) var hasStoppedAsking = false

    /// Whether the phone has been reached.
    private var connection = Connection.connecting

    /// The link to the iPhone app.
    let link: any PhoneLink

    /// The clock the asking waits on and results are dated by (``lastResultTime``). An interface
    /// reads it to work out a result's age.
    public let clock: NopeClock

    /// Creates a model that hasn't reached the phone yet.
    ///
    /// - Parameters:
    ///   - link: The link to the iPhone app.
    ///   - clock: The clock the asking again waits on (``keepAsking()``). ``NopeClock/system`` by
    ///     default; tests pass one they move.
    public init(link: any PhoneLink, clock: NopeClock = .system) {
        self.link = link
        self.clock = clock
    }

    /// What the watch shows now.
    public var display: Display {
        switch connection {
        case .connecting: return .connecting
        case .notReachable:
            if isAwaitingBurst, case .burstRunning = status { return .phoneNotReachableDuringBurst }
            return .phoneNotReachable
        case .connected: break
        }
        if isOtherVersion { return .otherVersion }
        switch status {
        case .countingDown(let seconds): return .countingDown(secondsLeft: seconds)
        case .countingDownToBurst(let seconds): return .countingDownToBurst(secondsLeft: seconds)
        case .burstRunning(let count): return .burstRunning(count: count)
        case .burstSaving(let count): return .burstSaving(count: count)
        case .busy: return .waiting
        case .videoReady(let video): return .videoReady(video)
        case .countingDownToRecording(let seconds): return .countingDownToRecording(secondsLeft: seconds)
        case .startingRecording: return .startingRecording
        case .recording(let recording): return .recording(recording)
        case .savingVideo: return .savingVideo
        case .unavailable(let problem): return .unavailable(problem)
        // Start Burst was sent and the burst hasn't begun yet: Start Burst stays shown, disabled
        // (``isMainActionEnabled``).
        case .burstReady: return isAwaitingResult && !isAwaitingBurst ? .waiting : .burstReady
        case .ready, nil: return isAwaitingResult ? .waiting : .ready
        }
    }

    /// What the main button does now: Cancel Timer during a countdown, Stop while a burst runs
    /// (also unavailable while the phone is out of reach during it), Start Burst in Burst, Start
    /// Recording or Stop in Video, and otherwise Take Photo (docs/design/release-1.1.md, 26.3).
    public var mainAction: MainAction {
        switch display {
        case .countingDown, .countingDownToBurst, .countingDownToRecording: .cancelTimer
        case .burstRunning, .phoneNotReachableDuringBurst: .stopBurst
        case .burstReady, .burstSaving: .startBurst
        case .recording: .stopRecording
        case .videoReady, .startingRecording, .savingVideo: isTimeLapse ? .startTimeLapse : .startRecording
        case .connecting, .phoneNotReachable, .ready, .waiting, .unavailable, .otherVersion: .takePhoto
        }
    }

    /// Whether the main button can be used now. When it can't, an interface draws it as
    /// unavailable and keeps its label.
    public var isMainActionEnabled: Bool {
        switch mainAction {
        case .takePhoto: canTakePhoto
        case .startBurst: canStartBurst
        case .stopBurst: canStopBurst
        case .startRecording, .startTimeLapse: canStartRecording
        case .stopRecording: canStopRecording
        case .cancelTimer: canCancelTimer
        }
    }

    /// Whether the shutter is enabled: the phone's camera is ready and no photo is awaited.
    public var canTakePhoto: Bool {
        display == .ready
    }

    /// Whether Start Burst is enabled: the phone's camera is ready in Burst and nothing is
    /// awaited.
    public var canStartBurst: Bool {
        display == .burstReady && !isAwaitingResult
    }

    /// Whether Stop is enabled: a burst runs and the phone is reachable.
    public var canStopBurst: Bool {
        if case .burstRunning = display { return true }
        return false
    }

    /// Whether Start Recording is enabled: the phone's camera is ready in Video and nothing is
    /// awaited.
    public var canStartRecording: Bool {
        guard case .videoReady = display else { return false }
        return !isAwaitingResult
    }

    /// Whether Stop is enabled: the phone records and is reachable.
    public var canStopRecording: Bool {
        if case .recording = display { return true }
        return false
    }

    /// How long the phone has recorded, or `nil` while it doesn't record. The watch counts it from
    /// the phone's last update, so it can differ from the phone's own by the time a message takes.
    ///
    /// - Parameter date: The time to show, on the wall clock: a `TimelineView`'s date, which with
    ///   the wrist down can lie ahead of now.
    /// - Returns: The time to the nearest second, never below zero. A paused recording's stands still.
    public func recordingElapsed(at date: Date) -> Duration? {
        if let pausedElapsed { return .seconds((pausedElapsed / .seconds(1)).rounded()) }
        return recordingStart.map { .seconds(max(date.timeIntervalSince(clock.date(of: $0)).rounded(), 0)) }
    }

    /// Records that the person saw the last result: its sheet opened. The warning after a
    /// recording that stopped (``showsRecordingStopped``) then ends.
    public func resultSeen() {
        showsRecordingStopped = false
    }

    /// How long ago the last result arrived, or `nil` when there is none to show: no result yet,
    /// or it arrived ``resultShownFor`` ago or longer (issue #171).
    ///
    /// - Parameter now: The time now, on the same clock as ``lastResultTime``.
    /// - Returns: The age, or `nil`.
    public func lastResultAge(at now: ContinuousClock.Instant) -> ResultAge? {
        guard lastResult != nil, let lastResultTime else { return nil }
        let age = now - lastResultTime
        guard age < Self.resultShownFor else { return nil }
        let minutes = Int(age / .seconds(60))
        return minutes < 1 ? .justNow : .minutes(minutes)
    }

    /// Whether a countdown runs that the watch can cancel.
    public var canCancelTimer: Bool {
        switch display {
        case .countingDown, .countingDownToBurst, .countingDownToRecording: true
        default: false
        }
    }

    /// Asks the phone for its status. Call it when the watch app opens or becomes active, and
    /// when the phone becomes reachable.
    public func refresh() async {
        await send(.requestStatus)
    }

    /// Whether the status should be asked for again now: the app is active (``isActive``), the
    /// watch shows Connecting or that it can't reach the phone, and the asking hasn't stopped
    /// (``hasStoppedAsking``). An interface runs ``keepAsking()`` while this is `true`, for
    /// example in a task whose identity is this value.
    public var asksAgain: Bool {
        isActive && connection != .connected && !hasStoppedAsking
    }

    /// Asks the phone for its status again after 1, 2 and 4 seconds, then every 5 seconds, for
    /// about 30 seconds in all (``WatchRetrySchedule``), while ``asksAgain`` is `true` (issue
    /// #170). It returns when the phone answers, when the app stops being active, when the
    /// calling task is cancelled, and when the schedule ends without an answer: then
    /// ``hasStoppedAsking`` is set and nothing more is asked until the phone becomes reachable,
    /// the app becomes active or the person taps Try Again (decision 144 (a); AGENTS.md,
    /// "Battery"). The next call starts the schedule from its first delay.
    public func keepAsking() async {
        var schedule = WatchRetrySchedule()
        while asksAgain {
            guard let delay = schedule.nextDelay() else {
                hasStoppedAsking = true
                return
            }
            do {
                try await clock.sleep(clock.now() + delay)
            } catch {
                return
            }
            guard asksAgain else { return }
            await refresh()
        }
    }

    /// Try Again, shown with "Can't reach your iPhone." once the asking stopped
    /// (``hasStoppedAsking``): asks the phone for its status now, and starts the asking again
    /// (``asksAgain``) if it doesn't answer.
    public func tryAgain() async {
        hasStoppedAsking = false
        await refresh()
    }

    /// Asks the phone to take a photo after ``delay``. Does nothing unless ``canTakePhoto``.
    ///
    /// Side effects on the phone: its self-timer may start, and a photo is taken and added to
    /// Photos with the phone's current settings. The result arrives in ``lastResult``.
    public func takePhoto() async {
        guard canTakePhoto else { return }
        lastResult = nil
        lastUnsignedReason = nil
        isAwaitingResult = true
        await send(.takePhoto(delay: delay))
    }

    /// Asks the phone to start a burst after ``delay``, as its own Start Burst does (issue
    /// #181). Does nothing unless ``canStartBurst``.
    ///
    /// Side effects on the phone: its self-timer may start, and photos are taken and added to
    /// Photos until ``stopBurst()``, the phone's own Stop or a limit ends the burst. The result
    /// arrives in ``lastResult`` when it ends.
    public func startBurst() async {
        guard canStartBurst else { return }
        lastResult = nil
        lastUnsignedReason = nil
        isAwaitingResult = true
        isAwaitingBurst = true
        await send(.startBurst(delay: delay))
    }

    /// Asks the phone to stop the running burst after the photo being taken. Does nothing
    /// unless ``canStopBurst``.
    public func stopBurst() async {
        guard canStopBurst else { return }
        await send(.stopBurst)
    }

    /// Asks the phone to start recording after ``delay``, as its record button does. Does nothing
    /// unless ``canStartRecording``.
    ///
    /// Side effects on the phone: its self-timer may start, and a video is recorded with the
    /// phone's current settings until ``stopRecording()``, the phone's own Stop or a limit ends
    /// it. The result arrives in ``lastResult`` when it is saved.
    public func startRecording() async {
        guard canStartRecording else { return }
        lastResult = nil
        lastUnsignedReason = nil
        showsRecordingStopped = false
        isAwaitingResult = true
        await send(.startRecording(delay: delay))
    }

    /// Asks the phone to stop recording and save the video. Does nothing unless
    /// ``canStopRecording``.
    public func stopRecording() async {
        guard canStopRecording else { return }
        await send(.stopRecording)
    }

    /// Asks the phone to stop its countdown, so no photo is taken. Does nothing unless
    /// ``canCancelTimer``.
    public func cancelTimer() async {
        guard canCancelTimer else { return }
        await send(.cancelTimer)
    }

    /// Does what the main button does now (``mainAction``), when it is enabled.
    public func performMainAction() async {
        switch mainAction {
        case .takePhoto: await takePhoto()
        case .startBurst: await startBurst()
        case .stopBurst: await stopBurst()
        case .startRecording, .startTimeLapse: await startRecording()
        case .stopRecording: await stopRecording()
        case .cancelTimer: await cancelTimer()
        }
    }

    /// Applies a message the phone sent without being asked: a status change or a result.
    ///
    /// - Parameter message: The bytes received.
    public func receive(_ message: Data) {
        apply(message)
    }

    /// Follows a change in whether the phone can be reached (`WCSession` reachability).
    ///
    /// - Parameter isReachable: Whether the phone is reachable now.
    public func reachabilityChanged(isReachable: Bool) async {
        if isReachable {
            hasStoppedAsking = false
            await refresh()
        } else {
            markNotReachable()
        }
    }

    /// Sends a command and applies the reply. Only the session reporting the phone unreachable
    /// shows that it can't be reached; a message that fails or times out
    /// (`WCError.messageReplyTimedOut`) shows Connecting, and the status is asked for again
    /// (design, 26.4).
    ///
    /// - Parameter command: The command.
    private func send(_ command: WatchCommand) async {
        guard link.isPhoneReachable else { return markNotReachable() }
        do {
            apply(try await link.send(WatchMessageCoding.encode(command)))
        } catch {
            endWait(showing: .connecting)
        }
    }

    /// Applies an update from the phone. One this version can't read, or a phone that couldn't
    /// read the watch's message (``WatchResult/notUnderstood``), shows ``Display/otherVersion``
    /// and ends the wait for a result.
    ///
    /// - Parameter message: The bytes received.
    private func apply(_ message: Data) {
        connection = .connected
        hasStoppedAsking = false
        guard let update = try? WatchMessageCoding.decodeUpdate(message), update.result != .notUnderstood else {
            // One status at a time (issue #171): different versions are the status, not a result.
            isOtherVersion = true
            isAwaitingResult = false
            isAwaitingBurst = false
            return
        }
        isOtherVersion = false
        status = update.status
        followRecording(update)
        if let result = update.result {
            finish(with: result, unsignedReason: update.unsignedReason)
        } else if case .unavailable = update.status {
            // The camera became unavailable with no result for the photo asked for (the phone's
            // app left the camera, for example): nothing is coming, so the wait ends here, and
            // the shutter is enabled once the camera is ready again instead of staying on
            // Waiting. A result that still arrives later is shown as any result is.
            isAwaitingResult = false
        }
        // A burst of the watch's whose result was lost (it came while the watch was out of
        // reach and the phone's app restarted): once the phone shows no burst and nothing is
        // awaited, it is no longer the watch's burst.
        if isAwaitingBurst, !isAwaitingResult, !update.status.isBurstUnderWay { isAwaitingBurst = false }
    }

    /// Follows the phone's recording: when it started, whether it is a time-lapse, and its haptic.
    /// A recording that runs or is being saved has answered Start Recording, so nothing is awaited.
    ///
    /// - Parameter update: The phone's update.
    private func followRecording(_ update: PhoneUpdate) {
        // The number comes from the other device: it is limited before it becomes a time.
        let elapsed = update.recordingSeconds.map { Duration.seconds(RecordingLength.limited($0)) }
        let isPaused = if case .recording(let recording) = update.status { recording.isPaused } else { false }
        pausedElapsed = isPaused ? elapsed : nil
        recordingStart = isPaused ? nil : elapsed.map { clock.now() - $0 }
        if let pattern = update.haptic, isActive { hapticCue = HapticCue(id: (hapticCue?.id ?? 0) + 1, pattern: pattern) }
        switch update.status {
        case .videoReady(let video):
            isTimeLapse = video.isTimeLapse
        case .recording, .savingVideo:
            isAwaitingResult = false
            showsRecordingStopped = false
        default:
            break
        }
    }

    /// Ends the wait for a result.
    ///
    /// - Parameters:
    ///   - result: How the photo ended.
    ///   - unsignedReason: Why its photos aren't all signed, or `nil`.
    private func finish(with result: WatchResult, unsignedReason: SignatureStatus.UnsignedReason? = nil) {
        lastResult = result
        lastUnsignedReason = unsignedReason
        lastResultTime = clock.now()
        showsRecordingStopped = result == .recordingStopped
        isAwaitingResult = false
        isAwaitingBurst = false
    }

    /// Marks the phone as unreachable. A photo already asked for may still be taken; its result
    /// comes with the next reply once the phone is reachable again. A burst the watch started is
    /// still awaited (``isAwaitingBurst``): the phone ends it if the watch stays out of reach,
    /// and its result comes the same way.
    private func markNotReachable() {
        endWait(showing: .notReachable)
    }

    /// Ends the wait for a result without one, because the phone wasn't reached.
    ///
    /// - Parameter connection: What the watch shows now: Connecting or can't reach.
    private func endWait(showing connection: Connection) {
        self.connection = connection
        isAwaitingResult = false
    }
}

/// How the watch presents a result (issue #171; docs/design/release-1.1.md, 26.2 and 26.7): its
/// mark, which sets the symbol and the color, and the lines its Last Photo sheet shows after the
/// result's words. The words themselves are the watch app's strings.
///
/// Stability: stable since 1.2.
///
/// Signing is the person's choice and off by default (issue #80), so photos unsigned because it
/// is off are marked as plain information, and photos that couldn't be signed as a warning. Teal
/// is only for photos that are all signed; the color is never the only sign.
public struct WatchResultPresentation: Equatable, Sendable {
    /// The symbol and color of a result.
    public enum Mark: Equatable, Sendable {
        /// The seal, in teal: every photo is saved and signed.
        case seal
        /// The information mark, plain: saved without a signature because signing is off.
        case info
        /// The timer symbol, plain: the person canceled the timer.
        case timer
        /// The warning symbol, in amber: anything else.
        case warning
    }

    /// One line of the Last Photo sheet after the result's words.
    public enum Line: Equatable, Sendable {
        /// The burst's summary: the photos saved, the time and the rate (string 165).
        case summary(WatchBurstSummary)
        /// Why the photos aren't all signed (string 166).
        case unsignedReason(SignatureStatus.UnsignedReason)
        /// The phone ended the burst because the watch lost its connection (string 168).
        case lostLink
        /// The phone shows why the photos of a part-saved bracket that aren't saved weren't
        /// (string 516; docs/design/release-1.1-final.md, section 29). It never says why.
        case othersShownOnPhone
        /// The recording's length, in seconds.
        case videoLength(Double)
        /// Signing was on and failed, so the video was saved without a signature.
        case videoNotSigned
    }

    /// The result's mark.
    public let mark: Mark

    /// The sheet's lines after the result's words, in order.
    public let lines: [Line]

    /// The burst's summary when the result is a burst's, which titles the sheet "Last Burst" and
    /// puts the count in the chip.
    public let burst: WatchBurstSummary?

    /// A presentation from its parts.
    ///
    /// - Parameters:
    ///   - mark: The result's mark.
    ///   - lines: The sheet's lines after the result's words.
    ///   - burst: The burst's summary, or `nil`.
    init(mark: Mark, lines: [Line], burst: WatchBurstSummary?) {
        self.mark = mark
        self.lines = lines
        self.burst = burst
    }

    /// The presentation of a result.
    ///
    /// - Parameters:
    ///   - result: The result.
    ///   - unsignedReason: Why its photos aren't all signed, or `nil` when they are or the phone
    ///     didn't say (a phone app from before the reason was sent): then it is a warning with no
    ///     reason line.
    public init(_ result: WatchResult, unsignedReason: SignatureStatus.UnsignedReason?) {
        let reasonLines = unsignedReason.map { [Line.unsignedReason($0)] } ?? []
        let unsignedMark: Mark = unsignedReason == .turnedOff ? .info : .warning
        switch result {
        case .saved(let isSigned), .savedSeveral(let isSigned):
            mark = isSigned ? .seal : unsignedMark
            lines = isSigned ? [] : reasonLines
            burst = nil
        case .savedBurst(let summary):
            mark = summary.allSigned ? .seal : unsignedMark
            lines = [.summary(summary.withLimitedTime)] + (summary.allSigned ? [] : reasonLines) + (summary.endedByLostLink ? [.lostLink] : [])
            burst = summary
        case .savedSome:
            // The warning mark, never the seal: something went wrong. No signing line, because
            // the phone's outcome carries no signing fact for a part-saved series (design 29).
            mark = .warning
            lines = [.othersShownOnPhone]
            burst = nil
        case .savedVideo(let summary):
            let signingFailed = !summary.isSigned && unsignedMark == .warning
            mark = summary.missesFrames ? .warning : summary.isSigned ? .seal : unsignedMark
            // The words then say that frames are missing, so a line says that signing is off.
            let unsignedLines = summary.missesFrames && !summary.isSigned ? reasonLines : []
            lines = [.videoLength(RecordingLength.limited(summary.seconds))] + (signingFailed ? [.videoNotSigned] : unsignedLines)
            burst = nil
        case .cancelled, .recordingCancelled:
            mark = .timer
            lines = []
            burst = nil
        case .notSaved, .notConfirmed, .notInBurst, .busy, .notTaken, .recordingStopped, .notRecorded, .notUnderstood:
            mark = .warning
            lines = []
            burst = nil
        }
    }
}

extension WatchStatus {
    /// Whether a burst is counting down, running or saving.
    var isBurstUnderWay: Bool {
        switch self {
        case .countingDownToBurst, .burstRunning, .burstSaving: true
        case .ready, .burstReady, .countingDown, .busy, .videoReady, .countingDownToRecording, .startingRecording, .recording,
            .savingVideo, .unavailable:
            false
        }
    }
}
