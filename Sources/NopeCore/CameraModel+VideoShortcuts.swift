import Foundation

/// Video's requests from Siri and Shortcuts (issue #22; docs/design/release-1.3.md, section 9),
/// performed with the same rules as the camera screen's own controls. None raises the system's
/// microphone alert.
extension CameraModel {
    /// Why a photo, bracket or series can't be taken for a request because the camera is in Video,
    /// or `nil` in Photo. A request never changes the mode.
    var photoRefusalInVideo: ShortcutOutcome? {
        guard video.isOn else { return nil }
        return video.offer == .videoOnly ? .cameraIsVideoOnly : .cameraIsInVideo
    }

    /// Starts a recording for a request, at once or after the self-timer.
    ///
    /// - Parameters:
    ///   - delaySeconds: The delay, in seconds, kept within ``PhotoShortcut``'s limits.
    ///   - inbox: The inbox, for its waits and timeouts.
    /// - Returns: How it ended. A delay too long for Siri to wait is answered as the timer starts.
    func startRecording(delaySeconds: Int, inbox: ShortcutInbox) async -> ShortcutOutcome {
        if let problem = await cameraProblem(inbox: inbox) { return .cameraUnavailable(problem) }
        guard video.isAvailable else { return .videoUnavailable }
        guard video.isOn else { return video.offer == .photoOnly ? .cameraIsPhotoOnly : .cameraIsInPhoto }
        guard !video.state.isActive else { return .alreadyRecording }
        guard video.state.canStart else { return .videoStillSaving }
        guard canStartRecording, !drive.isBusy else { return .busy }
        let seconds = PhotoShortcut(delaySeconds: delaySeconds).delaySeconds
        if PhotoShortcut.answersWhenTimerStarts(delaySeconds: seconds) {
            Task { await startRecording(afterSeconds: seconds) }
            return .recordingTimerStarted(seconds: seconds)
        }
        switch await startRecording(afterSeconds: seconds) {
        case .started: return .recordingStarted
        case .failed(let error): return .recordingNotStarted(error)
        case .cancelled: return .recordingCancelled
        case .refused: return .recordingNotStarted(.notRunning)
        }
    }

    /// Stops the recording for a request and waits for its save, at most
    /// ``shortcutTotalWaitSeconds``; a save that takes longer goes on. A countdown before a
    /// recording is cancelled.
    ///
    /// - Parameter inbox: The inbox, for its wait.
    /// - Returns: How it ended.
    func stopRecording(inbox: ShortcutInbox) async -> ShortcutOutcome {
        guard video.isOn else { return .noRecording }
        if drive.countdown.isRunning {
            drive.countdown.cancel()
            return .recordingCancelled
        }
        guard video.state.isActive else { return .noRecording }
        let lacksMicrophone =
            video.settings.recordsSound && !video.settings.isTimeLapse && !video.recordsSound
            && video.microphoneAccess != .allowed
        await video.requestStop(.person)
        _ = await inbox.wait(timeoutSeconds: Self.shortcutTotalWaitSeconds) { self.video.state.canStart }
        switch video.state {
        case .saved(let recording):
            return .videoSaved(recording.signature, lacksMicrophone: lacksMicrophone, missesFrames: recording.missesFrames)
        case .failed(let error, _): return .videoNotSaved(error)
        case .idle, .starting, .recording, .paused, .stopping, .saving: return .videoStillSaving
        }
    }

    /// Changes between Photo and Video for a request, as the camera's button does.
    ///
    /// - Parameters:
    ///   - mode: The mode.
    ///   - inbox: The inbox, for its waits and timeouts.
    /// - Returns: How it ended.
    func setCameraMode(_ mode: CameraMode, inbox: ShortcutInbox) async -> ShortcutOutcome {
        if let problem = await cameraProblem(inbox: inbox) { return .cameraUnavailable(problem) }
        guard mode == .photo || video.isAvailable else { return .videoUnavailable }
        guard video.offer.allows(mode) else { return mode == .video ? .cameraIsPhotoOnly : .cameraIsVideoOnly }
        guard mode != video.mode else { return .cameraModeSet(mode) }
        switch cameraModeChangeBlocker {
        case .recording: return .cameraModeLockedByRecording
        case .takingPhoto, .runningSeries, .comparing: return .busy
        case nil: break
        }
        video.defersMicrophoneQuestion = true
        await setCameraMode(mode)
        if let problem = await cameraProblem(inbox: inbox) { return .cameraUnavailable(problem) }
        return .cameraModeSet(mode)
    }

    /// Notes that a request set Sound, before the setting reaches the camera.
    ///
    /// - Parameter isOn: Whether Sound is on.
    /// - Returns: How it ended.
    func setSound(_ isOn: Bool) -> ShortcutOutcome {
        video.defersMicrophoneQuestion = true
        return .soundSet(isOn: isOn)
    }
}
