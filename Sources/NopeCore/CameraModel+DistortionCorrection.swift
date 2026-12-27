import Foundation

extension CameraModel {
    /// Whether a change of ``correctsDistortion`` reconfigures the camera now: only with a
    /// selected lens (the camera is ready) whose next photo is processed and whose camera lets
    /// apps turn the correction off (``DistortionCorrection/isSwitchable``). A Bayer RAW session
    /// keeps the correction off whatever is asked for, and a lens without the switch ignores it,
    /// so neither restarts; the value is kept for the next start. A format the app added is
    /// configured by the app's own code, which the value doesn't reach.
    var distortionCorrectionChangeRestartsCamera: Bool {
        guard let lens = selectedLens else { return false }
        guard case .processedFallback = captureRequest(for: lens).format else { return false }
        return lens.distortionCorrection.isSwitchable
    }

    /// Keeps the app's Distortion Correction value, and restarts the camera when it changes what
    /// the selected lens's next photo asks for (decision 211, item A7).
    ///
    /// While ``canChangePhotoSize`` is false, a change that would restart the camera is kept in
    /// ``pendingDistortionCorrection`` instead, and one wait applies the newest value when the
    /// camera is free and the app is in the foreground, as ``setPhotoSizes(_:)`` does; so a
    /// photo already asked for is taken and saved, and described, with the value it was asked
    /// with. A change that restarts nothing is kept at once, and clears any waiting value.
    ///
    /// - Parameter isOn: Whether a processed photo keeps the camera's geometric distortion
    ///   correction on, on a lens that lets apps turn it off.
    ///
    /// Side effects: may restart the camera, or start the wait (a task on the main actor).
    func setDistortionCorrection(_ isOn: Bool) async {
        guard isOn != correctsDistortion, !video.isOn, distortionCorrectionChangeRestartsCamera else {
            correctsDistortion = isOn
            pendingDistortionCorrection = nil
            // Video restarts when what it records changes, after a recording in progress.
            await applyWaitingVideoChanges()
            return
        }
        guard canChangePhotoSize else {
            pendingDistortionCorrection = isOn
            waitToApplyPendingDistortionCorrection()
            return
        }
        correctsDistortion = isOn
        pendingDistortionCorrection = nil
        await startSession()
    }

    /// Starts the one wait for the camera to be free with the app in the foreground, unless it is
    /// already waiting. The wait reads only observable state (``ChangeWaiter``); it holds the
    /// model, and lasts as long as the photo or series, or until the app is back.
    private func waitToApplyPendingDistortionCorrection() {
        guard pendingDistortionCorrectionWait == nil else { return }
        pendingDistortionCorrectionWait = Task { @MainActor in
            _ = await ChangeWaiter.wait(timeoutSeconds: nil, sleep: self.drive.sleep) {
                self.canChangePhotoSize && self.isInForeground
            }
            self.pendingDistortionCorrectionWait = nil
            if let pending = self.pendingDistortionCorrection { await self.setDistortionCorrection(pending) }
        }
    }
}
