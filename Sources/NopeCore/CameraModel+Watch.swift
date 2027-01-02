import Foundation

/// The camera's status for the Apple Watch app (issue #63).
extension CameraModel {
    /// What the camera is doing, as the watch shows it. It reads only observable state, so a
    /// ``WatchCommandServer`` can follow it without polling.
    ///
    /// A camera that is still starting counts as ``WatchCameraProblem/notRunning``: a photo is
    /// taken for the watch only when the camera is already running, so nothing is taken later by
    /// surprise (issue #63, "Done when"). Busy follows the same rule as a Siri request: a photo
    /// being taken or saved, or a countdown, burst, interval series or astro
    /// run. A burst reports its count, running and while its last photos are saved, and a camera
    /// in Burst that can start one is ``WatchStatus/burstReady`` (issue #181).
    @_spi(NopeInternals) public var watchStatus: WatchStatus {
        switch state {
        case .needsPermission: return .unavailable(.needsPermission)
        case .permissionDenied: return .unavailable(.permissionDenied)
        case .unavailable: return .unavailable(.noCamera)
        case .starting: return .unavailable(.notRunning)
        case .ready: break
        }
        if video.isOn { return watchVideoStatus }
        if let seconds = drive.countdown.remainingSeconds { return .countingDown(secondsLeft: seconds) }
        if let burst = drive.burstProgress {
            return burst.isSaving ? .burstSaving(count: burst.taken) : .burstRunning(count: burst.taken)
        }
        if isTakingPhoto || isRunningSeries { return .busy }
        guard canCapture else { return .unavailable(.notRunning) }
        return isWatchBurstMode ? .burstReady : .ready
    }

    /// What the camera is doing in Video, as the watch shows it. The phone's Night Mode isn't known
    /// here; ``WatchCommandServer/status`` adds it.
    private var watchVideoStatus: WatchStatus {
        if let seconds = drive.countdown.remainingSeconds { return .countingDownToRecording(secondsLeft: seconds) }
        switch video.state {
        case .starting: return .startingRecording
        case .recording:
            return .recording(WatchRecording(isOnDrive: video.place.drive != nil, isNightMode: false))
        case .paused:
            return .recording(WatchRecording(isOnDrive: video.place.drive != nil, isNightMode: false, isPaused: true))
        case .stopping, .saving: return .savingVideo
        case .idle, .saved, .failed: break
        }
        guard canStartRecording else { return .unavailable(.notRunning) }
        return .videoReady(WatchVideoReady(recordsSound: video.recordsSound, isTimeLapse: video.settings.isTimeLapse))
    }

    /// Whether a Start Burst from the watch starts a burst: the drive mode is Burst and the astro
    /// helper is off, as the phone's own Start Burst requires (``DriveIntent/startBurst``).
    var isWatchBurstMode: Bool {
        drive.mode == .burst && !astro.isOn
    }

    /// The watch's result for a burst it started, read when the burst has ended (issue #181).
    ///
    /// The photos are the burst's saved photos (``lastPressPhotos``), also when a later photo
    /// failed: those photos are in Photos, so the watch doesn't say "Not saved"; the phone shows
    /// the failure. None saved is ``WatchResult/notSaved``; one is a photo,
    /// ``WatchResult/saved(isSigned:)``; more is ``WatchResult/savedBurst(_:)`` with the summary
    /// of ``DriveModel/lastBurst``.
    ///
    /// - Parameter endedByLostLink: Whether ``WatchBurstGuard`` ended the burst.
    /// - Returns: The result, and why its photos aren't all signed (`nil` when they are).
    func watchBurstResult(endedByLostLink: Bool) -> (result: WatchResult, unsignedReason: SignatureStatus.UnsignedReason?) {
        let photos = lastPressPhotos
        let reason = SignatureStatus.UnsignedReason(photosOf: .savedBurst(photos))
        let allSigned = reason == nil
        switch photos.count {
        case 0: return (.notSaved, nil)
        case 1: return (.saved(isSigned: allSigned), reason)
        default:
            let burst = drive.lastBurst
            let summary = WatchBurstSummary(
                saved: photos.count, allSigned: allSigned, seconds: (burst?.duration ?? .zero) / .seconds(1),
                rate: burst?.rate, endedByLostLink: endedByLostLink)
            return (.savedBurst(summary), reason)
        }
    }
}

extension WatchCameraProblem {
    /// The watch's problem for a Siri and Shortcuts reason.
    ///
    /// - Parameter reason: Why the camera couldn't take a photo for a request.
    init(_ reason: CameraUnavailability) {
        switch reason {
        case .needsPermission: self = .needsPermission
        case .permissionDenied: self = .permissionDenied
        case .noCamera: self = .noCamera
        case .notRunning: self = .notRunning
        }
    }
}

extension SignatureStatus.UnsignedReason {
    /// Why the photos a capture saved aren't all signed, for the watch (``PhoneUpdate``).
    ///
    /// When the photos are unsigned for different reasons, a reason other than
    /// ``turnedOff`` wins: a photo that couldn't be signed must not read as the person's choice.
    ///
    /// - Parameter status: The camera's capture status after the photos were saved.
    /// - Returns: `nil` when every photo is signed or the status holds no saved photo.
    init?(photosOf status: CaptureStatus) {
        let photos: [SavedPhoto]
        switch status {
        case .saved(let photo): photos = [photo]
        case .savedBracket(let saved), .savedBurst(let saved): photos = saved
        case .idle, .capturing, .saving, .failed: return nil
        }
        let reasons = photos.compactMap { photo -> Self? in
            guard case .unsigned(let reason) = photo.signature else { return nil }
            return reason
        }
        guard let reason = reasons.first(where: { $0 != .turnedOff }) ?? reasons.first else { return nil }
        self = reason
    }
}

extension WatchResult {
    /// Whether the result reports saved photos that aren't all signed, so a ``PhoneUpdate``
    /// carries the reason.
    var includesUnsignedPhotos: Bool {
        switch self {
        case .saved(let isSigned): !isSigned
        case .savedSeveral(let allSigned): !allSigned
        case .savedBurst(let summary): !summary.allSigned
        case .savedVideo(let summary): !summary.isSigned
        case .notSaved, .savedSome, .notConfirmed, .notInBurst, .cancelled, .busy, .notTaken, .recordingStopped,
            .notRecorded, .recordingCancelled, .notUnderstood:
            false
        }
    }

    /// The watch's result for how a photo request through the ``ShortcutInbox`` ended.
    ///
    /// A bracket that saved some of its photos and then failed is
    /// ``WatchResult/savedSome(saved:total:)`` with both numbers, never "not saved": those photos
    /// are in Photos (docs/design/release-1.1-final.md, section 29).
    ///
    /// The watch asks only for a photo, so the outcomes of other requests (a lens, the light, an
    /// interval series, a bracket, the focus range, a white balance
    /// measurement, a photo size, a preset) can't happen; they would be
    /// reported as not saved. Nor can ``ShortcutOutcome/timerStarted(seconds:)``: the watch's
    /// delays are the self-timer's, at most ``PhotoShortcut/longestDelayAnsweredAfterPhoto``.
    ///
    /// - Parameter outcome: How the request ended.
    init(_ outcome: ShortcutOutcome) {
        switch outcome {
        case .saved(let isSigned): self = .saved(isSigned: isSigned)
        case .savedSeveral(_, let allSigned): self = .savedSeveral(allSigned: allSigned)
        case .savedSome(let saved, let total): self = .savedSome(saved: saved, total: total)
        case .notSaved, .lensUnavailable, .lensSelected, .lightOn, .lightOff, .noLight, .lightUnavailable,
            .intervalStarted, .intervalBlockedByAstro, .intervalNotShorterThanTime, .intervalStopped, .noIntervalRunning,
            .bracketUnavailable, .focusBracketUnavailable, .focusBracketStopped, .focusBracketBlockedByAstro,
            .focusRangeSet, .whiteBalanceMeasured, .whiteBalanceNotMeasured, .whiteBalanceMeasurementUnavailable,
            .focusRangeUnavailable, .photoSizeSet, .noPhotoSizeChoice, .presetApplied, .presetUnavailable, .timerStarted,
            .recordingStarted, .recordingTimerStarted, .recordingNotStarted, .recordingCancelled, .alreadyRecording,
            .noRecording, .videoSaved, .videoNotSaved, .videoStillSaving, .videoUnavailable, .cameraIsInPhoto,
            .cameraIsPhotoOnly, .cameraModeSet, .cameraModeLockedByRecording, .soundSet:
            self = .notSaved
        case .cancelled: self = .cancelled
        // Refused at zero: "The camera was busy", true in each case that refuses the shot
        // (issue #149; docs/plans/1.1.0.md, decision 68).
        case .busy, .busyWithEarlierRequest, .lensBusy, .timerFinishedWithoutPhoto: self = .busy
        case .photoNotConfirmed: self = .notConfirmed
        case .cameraUnavailable(let reason): self = .notTaken(WatchCameraProblem(reason))
        // The camera changed to Video after the watch last heard; the status line says so.
        case .cameraIsInVideo, .cameraIsVideoOnly: self = .notTaken(.notRunning)
        }
    }

    /// The result of asking for a photo while the camera isn't ready, or `nil` when it is. In
    /// Burst a photo is still taken: one, as a Siri request's, whatever the drive mode.
    ///
    /// - Parameter status: The camera's status when the request arrived.
    init?(refusing status: WatchStatus) {
        switch status {
        case .ready, .burstReady: return nil
        case .countingDown, .countingDownToBurst, .burstRunning, .burstSaving, .busy: self = .busy
        case .videoReady, .countingDownToRecording, .startingRecording, .recording, .savingVideo:
            self = .notTaken(.notRunning)
        case .unavailable(let problem): self = .notTaken(problem)
        }
    }

    /// The result of asking for a burst while the camera can't start one, or `nil` when it can
    /// (issue #181). A camera that is no longer in Burst answers ``notInBurst`` ("No photo
    /// taken.", the owner's decision of 2026-11-30); one that is busy answers "busy".
    ///
    /// - Parameter status: The camera's status when the request arrived, or when its delay ended.
    init?(refusingBurst status: WatchStatus) {
        switch status {
        case .burstReady: return nil
        case .ready, .videoReady, .countingDownToRecording, .startingRecording, .recording, .savingVideo:
            self = .notInBurst
        case .unavailable(let problem): self = .notTaken(problem)
        default: self = .busy
        }
    }
}
