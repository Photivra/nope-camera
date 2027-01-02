import Foundation

extension CameraModel {
    /// The format the app added that the next photo is taken in, or `nil` when it is in one of the
    /// package's own formats: no format is chosen (``addedFormatChoice``), the selected lens
    /// doesn't offer the chosen one, the camera is in Video, or the camera isn't ready.
    ///
    /// While it isn't `nil`, the exposure bracket is not offered
    /// (``ManualControlsModel/bracketFrameCounts`` is empty) and the comparison shot doesn't apply
    /// (``comparisonAppliesToNextPhoto``); every other way of taking photos works as with the
    /// package's formats. An interface shows the format's own label for it, and says what the
    /// camera does to such a photo in the app's own words.
    public var addedFormat: AddedPhotoFormat? {
        captureFormat?.addedFormat
    }

    /// The formats the app added that the selected lens offers, in the app's order; empty before
    /// the camera is ready and for an app that adds none.
    public var offeredAddedFormats: [AddedPhotoFormat] {
        selectedLens?.addedFormats ?? []
    }

    /// Whether a new choice changes what the selected lens's next photo asks the camera for, so
    /// that the camera must be reconfigured: the format, or its size.
    ///
    /// - Parameter choice: The new choice.
    /// - Returns: `false` without a selected lens, and for a choice the lens answers as it does
    ///   the current one.
    func addedFormatChangeRestartsCamera(_ choice: AddedFormatChoice?) -> Bool {
        guard let lens = selectedLens else { return false }
        let next = CaptureRequest(
            lens: lens.choosing(requestedFormats), photoSize: lens.photoSize(for: photoSizes[lens.id]), preference: backend.capturePreference,
            addedFormat: choice)
        let current = captureRequest(for: lens)
        return next.format != current.format || next.photoSize != current.photoSize
    }

    /// Keeps the app's choice of an added format, and restarts the camera when it changes what
    /// the selected lens's next photo asks for.
    ///
    /// While ``canChangePhotoSize`` is false, a change that would restart the camera is kept in
    /// ``pendingAddedFormatChoice`` instead, and one wait applies the newest when the camera is
    /// free and the app is in the foreground, as ``setPhotoSizes(_:)`` does; so a photo already
    /// asked for is taken in the format it was asked in. A change that restarts nothing (the
    /// camera is stopped or in Video, or the lens doesn't offer the format) is kept at once, and
    /// clears any waiting choice.
    ///
    /// - Parameter choice: The format and its size, or `nil` for the package's own formats.
    ///
    /// Side effects: may restart the camera, or start the wait (a task on the main actor).
    func setAddedFormat(_ choice: AddedFormatChoice?) async {
        guard sessionStatus != .stopped, !video.isOn, addedFormatChangeRestartsCamera(choice) else {
            addedFormatChoice = choice
            pendingAddedFormatChoice = nil
            return
        }
        guard canChangePhotoSize else {
            pendingAddedFormatChoice = .some(choice)
            waitToApplyPendingAddedFormat()
            return
        }
        addedFormatChoice = choice
        pendingAddedFormatChoice = nil
        await startSession()
    }

    /// Starts the one wait for the camera to be free with the app in the foreground, unless it is
    /// already waiting. The wait reads only observable state (``ChangeWaiter``); it holds the
    /// model, and lasts as long as the photo or series, or until the app is back.
    private func waitToApplyPendingAddedFormat() {
        guard pendingAddedFormatWait == nil else { return }
        pendingAddedFormatWait = Task { @MainActor in
            _ = await ChangeWaiter.wait(timeoutSeconds: nil, sleep: self.drive.sleep) {
                self.canChangePhotoSize && self.isInForeground
            }
            self.pendingAddedFormatWait = nil
            if let pending = self.pendingAddedFormatChoice { await self.setAddedFormat(pending) }
        }
    }
}
