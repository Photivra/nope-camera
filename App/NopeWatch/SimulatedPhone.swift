#if DEBUG
// Debug-only: lets the watch UI tests run without a paired iPhone, which the watch Simulator
// can't provide to a test. Compiled only in the Debug configuration.

import Foundation
import NopeCore

/// A phone that answers the watch's commands with fixed replies, for the UI tests.
///
/// Launch with `-NopeSimulatedPhone <scenario>`; the scenarios are the cases of ``Scenario``. The
/// replies are encoded with ``WatchMessageCoding``, so the watch decodes them as it does the
/// real phone's. The scenarios that lose the link during a burst tell the model of each change
/// in reachability, as WatchConnectivity does (``remote``).
@MainActor
final class SimulatedPhone: PhoneLink {
    /// The launch argument: `-NopeSimulatedPhone`.
    static let argument = "-NopeSimulatedPhone"

    /// What the simulated phone does. Each case is one state of the watch screen in
    /// docs/design/watch.html.
    enum Scenario: String {
        /// The camera is ready; a photo is saved and signed.
        case ready
        /// The camera is ready; a photo is saved but couldn't be signed, with signing on.
        case notSigned
        /// The camera is ready; a photo is saved and isn't signed, because signing is off in
        /// the phone's settings.
        case notSignedByChoice
        /// The camera is ready; a photo is saved and isn't signed, and the phone doesn't say why
        /// (a phone app from before the reason was sent).
        case notSignedNoReason
        /// The camera is ready; a bracket is saved and every photo is signed.
        case severalSigned
        /// The camera is ready; a bracket is saved and some photos couldn't be signed.
        case severalNotSigned
        /// The camera is ready; a bracket is saved and isn't signed, because signing is off.
        case severalNotSignedByChoice
        /// The camera is ready; the photo isn't saved.
        case notSaved
        /// The camera is ready; a bracket saves 3 of its 5 photos and then fails
        /// (docs/design/release-1.1-final.md, section 29).
        case savedSome
        /// The camera is ready; the phone stops waiting for the photo before it is saved (issue
        /// #149).
        case notConfirmed
        /// The camera is ready; the phone is already busy, so nothing is taken.
        case busy
        /// The camera is ready; the phone then takes the photo and doesn't answer with a
        /// result, so the watch keeps waiting.
        case taking
        /// The camera is ready; the phone's reply is in a format this watch can't read.
        case otherVersion
        /// The camera is ready, then stops before the photo, so nothing is taken.
        case becomesUnavailable
        /// The phone never answers, so the watch stays on "Connecting".
        case connecting
        /// The camera isn't running on the phone.
        case notRunning
        /// The phone's app hasn't asked for camera access yet.
        case needsPermission
        /// The phone's camera access is declined.
        case permissionDenied
        /// The phone has no camera the app can use.
        case noCamera
        /// The phone can't be reached.
        case unreachable
        /// The phone's self-timer runs with 10 seconds left; Cancel Timer stops it.
        case countdown
        /// The phone's reply to every message is of another protocol version.
        case differentVersions
        /// The phone is in Burst (issue #181): Start Burst runs a burst of 12 photos, with a
        /// delay after a countdown, and Stop ends it, all signed; Cancel Timer cancels the
        /// countdown.
        case burst
        /// As ``burst``; the burst's photos aren't all signed: signing failed for some.
        case burstNotAllSigned
        /// As ``burst``; the burst's photos aren't signed because signing is off.
        case burstNotSignedByChoice
        /// As ``burst``; Stop leaves the phone saving the burst's photos.
        case burstSaving
        /// As ``burst``; a second after the burst starts, the phone is out of reach and stays so.
        case burstOutOfReach
        /// As ``burstOutOfReach``, and the phone is in reach again two seconds later, within the
        /// grace period: the burst still runs, now at 20 photos.
        case burstBackInReach
        /// As ``burstOutOfReach``, and the phone is in reach again two seconds later, after the
        /// grace period: the phone ended the burst, and says why.
        case burstEndedByLostLink
        /// The phone is in Video (issue #22): Start Recording records, with a delay after a
        /// countdown, and Stop saves a signed video of 12 minutes and 4 seconds.
        case video
        /// As ``video``, without sound; the video isn't signed because signing is off.
        case videoNoSound
        /// As ``video``; signing failed.
        case videoNotSigned
        /// As ``video``; frames are missing from the video.
        case videoFramesMissing
        /// As ``video``, recording to an external drive; the recording stops on an error.
        case videoDrive
        /// As ``video``, with the phone in Night Mode.
        case videoNight
        /// As ``video``; the recording is paused.
        case videoPaused
        /// As ``video``; Stop leaves the phone saving the video.
        case videoSaving
        /// The phone is in Video with Time-lapse on.
        case timeLapse
    }

    /// The model, told of each change in reachability in the scenarios that lose the link.
    weak var remote: WatchRemote?

    /// Whether the phone is out of reach now, in the scenarios that lose the link.
    private var isOutOfReach = false

    /// Whether a burst runs, in the burst scenarios.
    private var isBurstRunning = false

    /// Whether the phone records, in the video scenarios.
    private var isRecording = false

    /// The scenario of this launch.
    let scenario: Scenario

    /// Whether the countdown was cancelled, in the countdown scenario.
    private var isCancelled = false

    /// Whether the camera stopped, in the becomesUnavailable scenario: later status requests
    /// (a scene that becomes active again) then answer that it isn't running, not ready.
    private var hasStopped = false

    /// Creates a simulated phone.
    ///
    /// - Parameter scenario: What it does.
    init(scenario: Scenario) {
        self.scenario = scenario
    }

    /// The simulated phone for the launch arguments, or `nil` when the argument isn't there.
    static func fromLaunchArguments() -> SimulatedPhone? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: argument), index + 1 < arguments.count,
            let scenario = Scenario(rawValue: arguments[index + 1])
        else { return nil }
        return SimulatedPhone(scenario: scenario)
    }

    /// Reachable unless the scenario is ``Scenario/unreachable``, or a burst scenario lost the
    /// link.
    var isPhoneReachable: Bool {
        scenario != .unreachable && !isOutOfReach
    }

    /// Answers a command as the scenario says.
    ///
    /// - Parameter message: The encoded command.
    /// - Returns: The encoded reply.
    /// - Throws: When the command doesn't decode.
    func send(_ message: Data) async throws -> Data {
        let command = try WatchMessageCoding.decodeCommand(message)
        if scenario == .connecting {
            // The phone never answers: the watch stays on its first status until the test ends.
            try await Task.sleep(for: .seconds(Self.neverAnswers))
        }
        if scenario == .otherVersion, command != .requestStatus {
            return Data(Self.unreadableReply.utf8)
        }
        if scenario == .differentVersions { return Data(Self.unreadableReply.utf8) }
        if Self.burstScenarios.contains(scenario) { return WatchMessageCoding.encode(burstReply(to: command)) }
        if Self.videoScenarios.contains(scenario) { return WatchMessageCoding.encode(videoReply(to: command)) }
        return WatchMessageCoding.encode(reply(to: command))
    }

    /// The scenarios in which the phone is in Video.
    private static let videoScenarios: Set<Scenario> = [
        .video, .videoNoSound, .videoNotSigned, .videoFramesMissing, .videoDrive, .videoNight, .videoPaused, .videoSaving, .timeLapse,
    ]

    /// The length of the simulated recording, in seconds: 12 minutes and 4 seconds.
    private static let recordedSeconds: Double = 724

    /// The reply to a command in Video.
    ///
    /// - Parameter command: The command.
    /// - Returns: The update.
    private func videoReply(to command: WatchCommand) -> PhoneUpdate {
        let ready = WatchStatus.videoReady(
            WatchVideoReady(recordsSound: scenario != .videoNoSound, isTimeLapse: scenario == .timeLapse))
        switch command {
        case .startRecording(let delay) where delay != .none:
            return PhoneUpdate(status: .countingDownToRecording(secondsLeft: delay.seconds))
        case .startRecording:
            isRecording = true
            return recordingUpdate(haptic: .start)
        case .stopRecording:
            isRecording = false
            return switch scenario {
            case .videoSaving: PhoneUpdate(status: .savingVideo)
            case .videoDrive: PhoneUpdate(status: ready, result: .recordingStopped, haptic: .error)
            default: videoResult(status: ready)
            }
        case .cancelTimer:
            return PhoneUpdate(status: ready, result: .recordingCancelled)
        case .requestStatus, .takePhoto, .startBurst, .stopBurst:
            return isRecording ? recordingUpdate(haptic: nil) : PhoneUpdate(status: ready)
        }
    }

    /// The phone records, 12 minutes and 4 seconds in.
    ///
    /// - Parameter haptic: The haptic to play, or `nil`.
    /// - Returns: The update.
    private func recordingUpdate(haptic: WatchRecordingHaptics.Pattern?) -> PhoneUpdate {
        let recording = WatchRecording(
            isOnDrive: scenario == .videoDrive, isNightMode: scenario == .videoNight, isPaused: scenario == .videoPaused)
        return PhoneUpdate(status: .recording(recording), recordingSeconds: Self.recordedSeconds, haptic: haptic)
    }

    /// The simulated recording, saved.
    ///
    /// - Parameter status: The camera's status after it.
    /// - Returns: The update with the result.
    private func videoResult(status: WatchStatus) -> PhoneUpdate {
        let reason: SignatureStatus.UnsignedReason? =
            switch scenario {
            case .videoNotSigned: .failed
            case .videoNoSound: .turnedOff
            default: nil
            }
        let summary = WatchVideoSummary(seconds: Self.recordedSeconds, isSigned: reason == nil, missesFrames: scenario == .videoFramesMissing)
        return PhoneUpdate(status: status, result: .savedVideo(summary), unsignedReason: reason, haptic: .stop)
    }

    /// The scenarios in which the phone is in Burst.
    private static let burstScenarios: Set<Scenario> = [
        .burst, .burstNotAllSigned, .burstNotSignedByChoice, .burstSaving, .burstOutOfReach, .burstBackInReach,
        .burstEndedByLostLink,
    ]

    /// The count the phone reports while the simulated burst runs, and saves when it stops.
    private static let burstCount = 12

    /// The count after the phone is in reach again, in ``Scenario/burstBackInReach``.
    private static let laterBurstCount = 20

    /// The reply to a command in Burst.
    ///
    /// - Parameter command: The command.
    /// - Returns: The update.
    private func burstReply(to command: WatchCommand) -> PhoneUpdate {
        switch command {
        case .startBurst(let delay) where delay != .none:
            return PhoneUpdate(status: .countingDownToBurst(secondsLeft: delay.seconds))
        case .startBurst:
            isBurstRunning = true
            loseTheLinkIfTheScenarioDoes()
            return PhoneUpdate(status: .burstRunning(count: Self.burstCount))
        case .cancelTimer:
            return PhoneUpdate(status: .burstReady, result: .cancelled)
        case .stopBurst:
            isBurstRunning = false
            if scenario == .burstSaving { return PhoneUpdate(status: .burstSaving(count: Self.burstCount)) }
            return burstResult(endedByLostLink: false)
        case .requestStatus where isBurstRunning && scenario == .burstBackInReach:
            return PhoneUpdate(status: .burstRunning(count: Self.laterBurstCount))
        case .requestStatus where isBurstRunning && scenario == .burstEndedByLostLink:
            isBurstRunning = false
            return burstResult(endedByLostLink: true)
        case .requestStatus where isBurstRunning:
            return PhoneUpdate(status: .burstRunning(count: Self.burstCount))
        case .requestStatus, .takePhoto, .startRecording, .stopRecording:
            return PhoneUpdate(status: .burstReady)
        }
    }

    /// The result of the simulated burst: 12 photos over 4.9 seconds, 2.2 a second.
    ///
    /// - Parameter endedByLostLink: Whether the phone ended it because the watch was out of reach.
    /// - Returns: The update with the result.
    private func burstResult(endedByLostLink: Bool) -> PhoneUpdate {
        let allSigned = scenario != .burstNotAllSigned && scenario != .burstNotSignedByChoice
        let summary = WatchBurstSummary(
            saved: Self.burstCount, allSigned: allSigned, seconds: 4.9, rate: 2.2, endedByLostLink: endedByLostLink)
        let reason: SignatureStatus.UnsignedReason? =
            switch scenario {
            case .burstNotAllSigned: .failed
            case .burstNotSignedByChoice: .turnedOff
            default: nil
            }
        return PhoneUpdate(status: .burstReady, result: .savedBurst(summary), unsignedReason: reason)
    }

    /// In the scenarios that lose the link: a second after the burst starts the phone is out of
    /// reach, and in two of them in reach again two seconds later. The model is told of each
    /// change, as WatchConnectivity tells it.
    private func loseTheLinkIfTheScenarioDoes() {
        guard [.burstOutOfReach, .burstBackInReach, .burstEndedByLostLink].contains(scenario) else { return }
        Task {
            try? await Task.sleep(for: .seconds(1))
            isOutOfReach = true
            await remote?.reachabilityChanged(isReachable: false)
            guard scenario != .burstOutOfReach else { return }
            try? await Task.sleep(for: .seconds(2))
            isOutOfReach = false
            await remote?.reachabilityChanged(isReachable: true)
        }
    }

    /// Longer than any UI test, in seconds: the time the ``Scenario/connecting`` phone takes to
    /// answer.
    private static let neverAnswers: Double = 3600

    /// A reply no version of the watch app reads, for ``Scenario/otherVersion``.
    private static let unreadableReply = "not a watch message"

    /// The reply to a command.
    ///
    /// - Parameter command: The command.
    /// - Returns: The update.
    private func reply(to command: WatchCommand) -> PhoneUpdate {
        switch (scenario, command) {
        case (.notRunning, .takePhoto): PhoneUpdate(status: .unavailable(.notRunning), result: .notTaken(.notRunning))
        case (.notRunning, _): PhoneUpdate(status: .unavailable(.notRunning))
        case (.needsPermission, _): PhoneUpdate(status: .unavailable(.needsPermission))
        case (.permissionDenied, _): PhoneUpdate(status: .unavailable(.permissionDenied))
        case (.noCamera, _): PhoneUpdate(status: .unavailable(.noCamera))
        case (.countdown, .cancelTimer):
            cancel()
        case (.countdown, _):
            PhoneUpdate(status: isCancelled ? .ready : .countingDown(secondsLeft: 10))
        case (.becomesUnavailable, _) where hasStopped: PhoneUpdate(status: .unavailable(.notRunning))
        case (_, .takePhoto): photoResult()
        default: PhoneUpdate(status: .ready)
        }
    }

    /// The reply to Take Photo while the camera is ready.
    ///
    /// - Returns: The update with the scenario's result.
    private func photoResult() -> PhoneUpdate {
        // The camera stops with this photo: later status requests say so (``hasStopped``).
        if scenario == .becomesUnavailable { hasStopped = true }
        return switch scenario {
        case .notSigned: PhoneUpdate(status: .ready, result: .saved(isSigned: false), unsignedReason: .failed)
        case .notSignedByChoice: PhoneUpdate(status: .ready, result: .saved(isSigned: false), unsignedReason: .turnedOff)
        case .notSignedNoReason: PhoneUpdate(status: .ready, result: .saved(isSigned: false))
        case .severalSigned: PhoneUpdate(status: .ready, result: .savedSeveral(allSigned: true))
        case .severalNotSigned: PhoneUpdate(status: .ready, result: .savedSeveral(allSigned: false), unsignedReason: .failed)
        case .severalNotSignedByChoice:
            PhoneUpdate(status: .ready, result: .savedSeveral(allSigned: false), unsignedReason: .turnedOff)
        case .notSaved: PhoneUpdate(status: .ready, result: .notSaved)
        case .savedSome: PhoneUpdate(status: .ready, result: .savedSome(saved: 3, total: 5))
        case .notConfirmed: PhoneUpdate(status: .ready, result: .notConfirmed)
        case .busy: PhoneUpdate(status: .ready, result: .busy)
        case .taking: PhoneUpdate(status: .busy)
        case .becomesUnavailable: PhoneUpdate(status: .unavailable(.notRunning), result: .notTaken(.notRunning))
        default: PhoneUpdate(status: .ready, result: .saved(isSigned: true))
        }
    }
    /// Cancels the simulated countdown.
    ///
    /// - Returns: The update after cancelling.
    private func cancel() -> PhoneUpdate {
        isCancelled = true
        return PhoneUpdate(status: .ready, result: .cancelled)
    }
}
#endif
