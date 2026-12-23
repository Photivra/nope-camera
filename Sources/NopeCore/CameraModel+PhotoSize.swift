import Foundation

/// Why the photo size can't be changed now (item 51 of the 1.1.0 release bugs).
///
/// Stability: stable since 1.2.
///
/// A new size for the selected lens restarts the camera (`CapturePolicy.sessionConfiguration`
/// includes it). A photo or a series asks for the size the camera was started with, and the
/// backend refuses a photo whose request doesn't match the running configuration
/// (``CaptureError/notRunning``), so a restart during a burst, an astro run or a focus bracket
/// failed every frame it had left. Every way of changing the size follows
/// ``CameraModel/photoSizeChangeBlocker``: Settings dims its sizes with the reason during a
/// series, Siri and Shortcuts answer that the camera is busy, and ``CameraIntent/setPhotoSizes(_:)``
/// waits until the camera is free.
public enum PhotoSizeChangeBlocker: Equatable, Sendable {
    /// One photo or one exposure bracket is being taken or saved. Settings stays enabled: the
    /// change is applied once every photo waiting to be saved is saved.
    case takingPhoto

    /// A self-timer countdown, a burst, an interval series, an astro run or a focus bracket is in
    /// progress, including the waits between its photos and the saving of its last one. Settings
    /// dims the sizes and says why.
    case runningSeries
}

extension CameraModel {
    /// Why the photo size can't be changed now, or `nil` when it can (``canChangePhotoSize``).
    ///
    /// A series wins over its own photos, so the reason stays
    /// ``PhotoSizeChangeBlocker/runningSeries`` for the whole series, as
    /// ``lensChangeBlocker`` does.
    public var photoSizeChangeBlocker: PhotoSizeChangeBlocker? {
        if isRunningSeries { return .runningSeries }
        if isTakingPhoto { return .takingPhoto }
        return nil
    }

    /// Whether a photo size change may restart the camera now: no photo is being taken or saved,
    /// and no series is in progress.
    @_spi(NopeInternals) public var canChangePhotoSize: Bool {
        photoSizeChangeBlocker == nil
    }

    /// Keeps the person's photo sizes, and restarts the camera when the selected lens's size
    /// changed while it was started.
    ///
    /// While ``canChangePhotoSize`` is false, a change that would restart the camera is kept in
    /// ``pendingPhotoSizes`` instead, and one wait applies the newest when the camera is free and
    /// the app is in the foreground (``isInForeground``; the camera never starts from the
    /// background). A series that begins before the wait ends keeps it waiting. A change that doesn't touch
    /// the selected lens's size is stored at once, and clears any waiting change, which it
    /// replaces.
    ///
    /// - Parameter sizes: The chosen size for each lens.
    ///
    /// Side effects: may restart the camera, or start the wait (a task on the main actor).
    func setPhotoSizes(_ sizes: [Lens.ID: PhotoDimensions]) async {
        let previous = selectedLens.flatMap { $0.photoSize(for: photoSizes[$0.id]) }
        guard let lens = selectedLens, lens.photoSize(for: sizes[lens.id]) != previous, sessionStatus != .stopped, !video.isOn
        else {
            // Video has sizes of its own (``VideoSettings/resolution``): the next change to Photo
            // starts the camera with these.
            photoSizes = sizes
            pendingPhotoSizes = nil
            return
        }
        guard canChangePhotoSize else {
            pendingPhotoSizes = sizes
            waitToApplyPendingPhotoSizes()
            return
        }
        photoSizes = sizes
        pendingPhotoSizes = nil
        await startSession()
    }

    /// Starts the one wait for the camera to be free with the app in the foreground, unless it is
    /// already waiting. The wait reads only observable state (``ChangeWaiter``); it holds the
    /// model, and lasts as long as the photo or series, or until the app is back.
    private func waitToApplyPendingPhotoSizes() {
        guard pendingPhotoSizeWait == nil else { return }
        pendingPhotoSizeWait = Task { @MainActor in
            _ = await ChangeWaiter.wait(timeoutSeconds: nil, sleep: self.drive.sleep) {
                self.canChangePhotoSize && self.isInForeground
            }
            self.pendingPhotoSizeWait = nil
            if let pending = self.pendingPhotoSizes { await self.setPhotoSizes(pending) }
        }
    }
}
