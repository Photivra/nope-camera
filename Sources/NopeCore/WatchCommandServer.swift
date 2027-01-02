import Foundation
import Observation

/// The iPhone side's link to the watch app: sends a message to it while it is reachable.
///
/// Stability: stable since 1.2.
///
/// The app implements it with WatchConnectivity (`WCSession.sendMessageData`); tests pass a
/// fake. Only the bytes of ``PhoneUpdate`` values cross it.
@MainActor
public protocol WatchLink: AnyObject {
    /// Whether the watch app can get a message now: it is open on a paired watch
    /// (`WCSession.isReachable`).
    var isWatchReachable: Bool { get }

    /// Sends a message to the watch app.
    ///
    /// - Parameter message: The encoded ``PhoneUpdate``.
    /// - Returns: Whether the message was delivered.
    func send(_ message: Data) async -> Bool
}

/// Answers the Apple Watch app's commands on the iPhone (issue #63), and keeps the watch up to
/// date while its app is open.
///
/// It holds no capture logic of its own: a photo goes through the app's ``ShortcutInbox``, as a
/// Siri request does, so the camera screen takes it with the same intents as its own shutter,
/// and a delay runs the camera's self-timer (``DriveIntent/startTimer(seconds:)``). A photo is
/// asked for only while ``CameraModel/watchStatus`` is ``WatchStatus/ready``; otherwise the
/// watch hears why at once and nothing is taken.
///
/// In Burst, Start Burst from the watch is the phone's own Start Burst
/// (``DriveIntent/startBurst``), after a delay counted down by the camera's self-timer, and the
/// watch's Stop is the phone's Stop (``DriveIntent/stopBurst``) (issue #181). A burst the watch
/// started is guarded by ``burstGuard``, which ends it when the watch stays out of reach.
///
/// ```swift
/// let server = WatchCommandServer(model: model, inbox: inbox, link: session)
/// // When a message arrives: reply with the bytes this returns.
/// let reply = await server.reply(to: message)
/// // While the camera screen is shown:
/// .task { await server.sendStatusChanges() }
/// ```
///
/// Battery rule (AGENTS.md, "Battery"): nothing polls. Status changes are followed with
/// Observation, and a message is sent only while the watch app is reachable. When the watch app
/// becomes reachable, or the phone's session finishes activating, the app calls
/// ``watchReachabilityChanged()`` and the current status is sent at once, so the watch doesn't
/// wait for its next request (issue #170).
@MainActor
@_spi(NopeInternals) public final class WatchCommandServer {
    /// The camera.
    let model: CameraModel

    /// Where photo requests go; the camera screen serves it.
    let inbox: ShortcutInbox

    /// The link to the watch app.
    let link: any WatchLink

    /// Ends a burst the watch started when the watch stays out of reach.
    public let burstGuard: WatchBurstGuard

    /// Whether the self-timer runs before a burst the watch started, so its status is
    /// ``WatchStatus/countingDownToBurst(secondsLeft:)``. Kept by ``burstGuard``, where the
    /// phone's card reads it too.
    var isCountingDownToBurst: Bool {
        burstGuard.isCountingDownToBurst
    }

    /// Whether the phone is in Night Mode, which the watch's recording screen follows. The app sets
    /// it to read the person's setting (``NopeSettings/isNightModeOn``), whose changes are followed.
    public var isNightModeOn: @MainActor () -> Bool = { false }

    /// The recording's state when the watch last heard of one, to tell a change.
    private var lastRecordingState = RecordingState.idle

    /// Whether the watch app was told of the recording in progress, so a result that can't be
    /// delivered is kept for it.
    private var watchKnowsOfRecording = false

    /// The status last sent, so an unchanged status isn't sent again.
    private(set) var lastSentStatus: WatchStatus?

    /// A result that couldn't be delivered because the watch app wasn't reachable. It goes with
    /// the next reply, then is cleared.
    private(set) var undeliveredResult: WatchResult?

    /// Why the undelivered result's photos aren't all signed (``PhoneUpdate/unsignedReason``).
    private(set) var undeliveredUnsignedReason: SignatureStatus.UnsignedReason?

    /// Whether the camera screen serves the watch now: ``sendStatusChanges()`` is running.
    public private(set) var isServing = false

    /// Creates a server.
    ///
    /// - Parameters:
    ///   - model: The camera.
    ///   - inbox: The app's Siri and Shortcuts inbox, which the camera screen serves.
    ///   - link: The link to the watch app.
    ///   - burstGuard: The guard of bursts the watch starts, which the app keeps so its burst card
    ///     can say why a burst ended, or `nil` for one of its own on the model's clock.
    public init(model: CameraModel, inbox: ShortcutInbox, link: any WatchLink, burstGuard: WatchBurstGuard? = nil) {
        self.model = model
        self.inbox = inbox
        self.link = link
        self.burstGuard = burstGuard ?? WatchBurstGuard(clock: model.clock)
    }

    /// The camera's status for the watch: ``CameraModel/watchStatus``, with a countdown before a
    /// burst the watch started told apart from one before a photo.
    public var status: WatchStatus {
        let status = model.watchStatus
        if case .recording(let recording) = status {
            return .recording(
                WatchRecording(isOnDrive: recording.isOnDrive, isNightMode: isNightModeOn(), isPaused: recording.isPaused))
        }
        guard isCountingDownToBurst, case .countingDown(let seconds) = status else { return status }
        return .countingDownToBurst(secondsLeft: seconds)
    }

    /// The reply to send when no camera screen serves the watch: the app was started in the
    /// background, or its camera screen isn't shown. It says the camera isn't running.
    public static let notServingReply = WatchMessageCoding.encode(PhoneUpdate(status: .unavailable(.notRunning)))

    /// Handles a message from the watch app and returns the reply.
    ///
    /// Side effects: a ``WatchCommand/takePhoto(delay:)`` may start the self-timer, take a photo
    /// and add it to Photos, through the inbox; its result is sent to the watch when the photo
    /// ends. A ``WatchCommand/startBurst(delay:)`` may start the self-timer, then takes a burst and
    /// adds its photos to Photos; its result is sent when the burst ends. A
    /// ``WatchCommand/cancelTimer`` stops a running countdown, and a ``WatchCommand/stopBurst``
    /// a running burst. A ``WatchCommand/startRecording(delay:)`` may start the self-timer, then a
    /// recording, and a ``WatchCommand/stopRecording`` stops it and saves it.
    ///
    /// - Parameter message: The bytes the watch sent.
    /// - Returns: The encoded ``PhoneUpdate``: the status after the command, with a result when
    ///   there is one (``WatchResult/notUnderstood`` for a message this version can't read).
    public func reply(to message: Data) async -> Data {
        let result: WatchResult?
        do {
            result = await handle(try WatchMessageCoding.decodeCommand(message))
        } catch {
            result = .notUnderstood
        }
        let update =
            if let result {
                update(result: result)
            } else {
                takeUndeliveredUpdate()
            }
        didTell(update.status)
        return WatchMessageCoding.encode(update)
    }

    /// Sends the status to the watch each time it changes, while the watch app is reachable,
    /// until the calling task is cancelled. Run it while the camera screen is shown.
    public func sendStatusChanges() async {
        isServing = true
        // The camera doesn't pause for being idle while the watch app is in use (design 37.3).
        model.isWatchInUse = link.isWatchReachable
        defer {
            isServing = false
            model.isWatchInUse = false
        }
        lastRecordingState = model.video.state
        let waiter = ChangeWaiter()
        await withTaskCancellationHandler {
            // Nothing suspends between the check and the wait, so a cancellation always ends the
            // wait (``ChangeWaiter/expire()``).
            while !waiter.isExpired {
                let status = self.status
                let recording = model.video.state
                if !sendRecordingEvent(to: recording), status != lastSentStatus, link.isWatchReachable { send(update()) }
                await waiter.waitForChange { [weak self] in
                    self?.status == status && self?.model.video.state == recording
                }
            }
        } onCancel: {
            Task { @MainActor in waiter.expire() }
        }
    }

    /// Sends the current status to the watch at once, while the camera screen serves it
    /// (``isServing``) and the watch app is reachable, also when it is the status sent last: the
    /// watch app may have started again since. Call it when WatchConnectivity reports a change in
    /// reachability (`sessionReachabilityDidChange`) and when the session finishes activating
    /// (issue #170; docs/design/release-1.1.md, 26.4).
    public func watchReachabilityChanged() {
        burstGuard.reachabilityChanged(isWatchReachable: link.isWatchReachable)
        model.isWatchInUse = isServing && link.isWatchReachable
        guard isServing, link.isWatchReachable else { return }
        send(update())
    }

    /// Plays a haptic on the watch now, for Try on Apple Watch in the Watch Haptics settings.
    /// Does nothing while the watch app isn't reachable.
    ///
    /// - Parameter pattern: The haptic.
    public func tryHaptic(_ pattern: WatchRecordingHaptics.Pattern) {
        guard link.isWatchReachable else { return }
        send(update(haptic: pattern))
    }

    /// An update with the camera's status now, and how long it has recorded while it records.
    ///
    /// - Parameters:
    ///   - result: A new result, or `nil`.
    ///   - unsignedReason: Why the result isn't signed, or `nil`.
    ///   - haptic: The haptic to play, or `nil`.
    /// - Returns: The update.
    private func update(
        result: WatchResult? = nil, unsignedReason: SignatureStatus.UnsignedReason? = nil,
        haptic: WatchRecordingHaptics.Pattern? = nil
    ) -> PhoneUpdate {
        let seconds: Double? =
            switch model.video.state {
            case .recording(let since): (model.clock.now() - since) / .seconds(1)
            case .paused(let elapsed): elapsed / .seconds(1)
            default: nil
            }
        return PhoneUpdate(
            status: status, result: result, unsignedReason: unsignedReason, recordingSeconds: seconds, haptic: haptic)
    }

    /// Records that the watch hears a status.
    ///
    /// - Parameter status: The status.
    private func didTell(_ status: WatchStatus) {
        lastSentStatus = status
        switch status {
        case .startingRecording, .recording, .savingVideo: watchKnowsOfRecording = true
        default: break
        }
    }

    /// Tells the watch that a recording began or ended, with its haptic, whoever started it. When
    /// the watch can't be reached, the end of a recording it was told of goes with the next reply;
    /// the haptic doesn't, because it would come late.
    ///
    /// - Parameter state: The recording's state now.
    /// - Returns: Whether an update with the status was sent.
    private func sendRecordingEvent(to state: RecordingState) -> Bool {
        defer { lastRecordingState = state }
        guard
            let event = WatchRecordingEvent(from: lastRecordingState, to: state, haptics: model.video.settings.watchHaptics)
        else { return false }
        if link.isWatchReachable {
            send(update(result: event.result, unsignedReason: event.unsignedReason, haptic: event.haptic))
            return true
        }
        if let result = event.result { keep(result, unsignedReason: event.unsignedReason) }
        return false
    }

    /// Keeps the end of a recording the watch was told of for the next reply.
    ///
    /// - Parameters:
    ///   - result: How it ended.
    ///   - unsignedReason: Why it isn't signed, or `nil`.
    private func keep(_ result: WatchResult, unsignedReason: SignatureStatus.UnsignedReason?) {
        guard watchKnowsOfRecording else { return }
        watchKnowsOfRecording = false
        undeliveredResult = result
        undeliveredUnsignedReason = unsignedReason
    }

    /// Sends an update to the watch. Its status counts as sent at once, so a change that follows
    /// isn't held back, and is sent again with the next change if delivery fails. A result that
    /// isn't delivered is kept for the next reply.
    ///
    /// - Parameter update: The update.
    private func send(_ update: PhoneUpdate) {
        didTell(update.status)
        Task {
            guard await link.send(WatchMessageCoding.encode(update)) else {
                if lastSentStatus == update.status { lastSentStatus = nil }
                if let result = update.result { keep(result, unsignedReason: update.unsignedReason) }
                return
            }
            if update.result != nil { watchKnowsOfRecording = false }
        }
    }

    /// Performs a command.
    ///
    /// - Parameter command: The command.
    /// - Returns: A result to reply with at once, or `nil` when there is none yet.
    private func handle(_ command: WatchCommand) async -> WatchResult? {
        switch command {
        case .requestStatus:
            return nil
        case .cancelTimer:
            if model.drive.countdown.isRunning { await model.send(.drive(.cancelTimer)) }
            return nil
        case .takePhoto(let delay):
            // A camera paused for being idle starts, then takes the photo (design 37.3).
            await model.resumeFromIdlePause(by: .watchRequest)
            if let refusal = WatchResult(refusing: status) { return refusal }
            undeliveredResult = nil
            undeliveredUnsignedReason = nil
            // The watch's shutter takes what the phone's drive strip says, so an exposure bracket on
            // in the manual controls applies (docs/design/BRACKETING.md, section 6). It waits for
            // the photo's real result, without Siri's whole-wait ceiling.
            let photo = PhotoShortcut(delaySeconds: delay.seconds, appliesBracketInApp: true, waitsForTheResult: true)
            Task {
                let result = WatchResult(await inbox.submit(.takePhoto(photo)))
                // Read from the capture status the request ended with. Should another photo
                // start before this line runs, the status no longer holds saved photos and the
                // reason is left out.
                let reason = result.includesUnsignedPhotos
                    ? SignatureStatus.UnsignedReason(photosOf: model.captureStatus) : nil
                await deliver(result, unsignedReason: reason)
            }
            return nil
        case .startBurst(let delay):
            await model.resumeFromIdlePause(by: .watchRequest)
            if let refusal = WatchResult(refusingBurst: status) { return refusal }
            undeliveredResult = nil
            undeliveredUnsignedReason = nil
            Task {
                let ending = await takeBurst(afterSeconds: delay.seconds)
                await deliver(ending.result, unsignedReason: ending.unsignedReason)
            }
            return nil
        case .stopBurst:
            if model.drive.burstProgress != nil { await model.send(.drive(.stopBurst)) }
            return nil
        case .startRecording(let delay):
            await model.resumeFromIdlePause(by: .watchRequest)
            if let refusal = WatchResult(refusingRecording: status) { return refusal }
            undeliveredResult = nil
            undeliveredUnsignedReason = nil
            Task {
                // A recording that starts, or fails to, is told by its state (``sendStatusChanges()``).
                switch await model.startRecording(afterSeconds: delay.seconds) {
                case .started, .failed: break
                case .cancelled: await deliver(.recordingCancelled, unsignedReason: nil)
                case .refused: await deliver(.notRecorded, unsignedReason: nil)
                }
            }
            return nil
        case .stopRecording:
            await model.send(.video(.stopRecording))
            return nil
        }
    }

    /// Takes a burst for the watch, as the phone's Start Burst does, after a countdown on the
    /// camera's self-timer when there is a delay, and guards it while it runs.
    ///
    /// - Parameter seconds: The delay, in seconds; 0 starts at once.
    /// - Returns: How it ended: ``WatchResult/cancelled`` when the countdown was cancelled, a
    ///   refusal when the camera can't start a burst when the countdown ends, otherwise the
    ///   burst's result.
    private func takeBurst(afterSeconds seconds: Int) async -> (result: WatchResult, unsignedReason: SignatureStatus.UnsignedReason?) {
        if seconds > 0 {
            burstGuard.isCountingDownToBurst = true
            let reachedZero = await model.drive.countdown.run(seconds: seconds)
            burstGuard.isCountingDownToBurst = false
            guard reachedZero else { return (.cancelled, nil) }
        }
        // The camera may have changed during the countdown: the same refusals as at the start.
        if let refusal = WatchResult(refusingBurst: status) { return (refusal, nil) }
        // A shutter press that has asked for a held burst which hasn't begun: Start Burst would
        // be ignored, so it is refused here.
        if model.drive.isBurstPrepared { return (.busy, nil) }
        // A burst that doesn't begin must not report the photos of an earlier press: its result
        // is read from these, which a burst that begins fills.
        model.lastPressPhotos = []
        burstGuard.begin(model: model, isWatchReachable: link.isWatchReachable)
        await model.send(.drive(.startBurst))
        let endedByLostLink = burstGuard.end(model.drive.lastBurst)
        return model.watchBurstResult(endedByLostLink: endedByLostLink)
    }

    /// Sends a photo's result to the watch, or keeps it for the next reply when the watch app
    /// isn't reachable.
    ///
    /// - Parameters:
    ///   - result: How the photo ended.
    ///   - unsignedReason: Why its photos aren't all signed, or `nil`.
    private func deliver(_ result: WatchResult, unsignedReason: SignatureStatus.UnsignedReason?) async {
        let update = update(result: result, unsignedReason: unsignedReason)
        if link.isWatchReachable, await link.send(WatchMessageCoding.encode(update)) {
            didTell(update.status)
        } else {
            undeliveredResult = result
            undeliveredUnsignedReason = unsignedReason
        }
    }

    /// The camera's status with the undelivered result, if any, which is cleared once taken.
    ///
    /// - Returns: The update to reply with.
    private func takeUndeliveredUpdate() -> PhoneUpdate {
        defer {
            undeliveredResult = nil
            undeliveredUnsignedReason = nil
        }
        return update(result: undeliveredResult, unsignedReason: undeliveredUnsignedReason)
    }
}
