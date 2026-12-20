import Foundation

/// Sharing a photo from the Last Photo viewer (issue #132; docs/design/release-1.1.md, section 7).
///
/// The model holds each new photo's saved files in ``SessionPhotos`` while the app is in the
/// foreground (decision 36 (a) of docs/plans/1.1.0.md), starts a ``ShareCopy`` for the photo
/// shown, and runs its effects. The interface holds the ``ShareCopy`` while its screens are
/// shown.
extension CameraModel {
    /// Whether this model can share at all: its save pipeline has share staging
    /// (``PhotoSaver/shareStaging``). Without it the viewer offers no Share…, as in the Lock
    /// Screen camera.
    public var canShare: Bool {
        saver?.shareStaging != nil
    }

    /// Holds the files of the newest photo in ``sessionPhotos`` for sharing. Nothing is held in
    /// the background, or by a model that can't share.
    ///
    /// Privacy (AGENTS.md, "Photos never linger"): the files stay in memory only, and go when the
    /// app leaves the foreground or memory runs low (``SessionPhotos/releasePreviews()``).
    ///
    /// - Parameter files: The files exactly as they were added to Photos
    ///   (``PhotoSaver/saveReturningFiles(_:settings:captureDuration:distortionCorrection:makesPreview:previewPixelSize:)``).
    func holdSavedFiles(_ files: [PhotoFile]) {
        guard isInForeground, canShare, let newest = sessionPhotos.photos.last else { return }
        sessionPhotos.hold(files, of: newest.id)
    }

    /// Holds the files of a frame of a series (a burst, an interval or astro run, an exposure or
    /// focus bracket) as ``holdSavedFiles(_:)`` does for a single photo, by the owner's decision of
    /// 2026-12-09 (item 32: "Hold them"), within the same limit
    /// (the saver's ``ViewerLimits/maximumHeldFileBytes``), which releases the oldest held files first.
    /// Nothing is held while the system says memory is low (``SaveQueue/isMemoryLow``): a series
    /// keeps fewer frames waiting then, and holding files would take the memory back.
    ///
    /// - Parameter files: The frame's files exactly as they were added to Photos.
    func holdSeriesFrameFiles(_ files: [PhotoFile]) {
        guard !saveQueue.isMemoryLow else { return }
        holdSavedFiles(files)
    }

    /// Starts a share of a photo, with When Sharing and Neutral File Names as ``saveSettings``
    /// carries them.
    ///
    /// - Parameter id: The photo's ``SessionPhoto/id``.
    /// - Returns: The share and its first effects, or `nil` when the model can't share or no
    ///   longer holds the photo's files (string 106).
    public func beginShare(of id: Int) -> (share: ShareCopy, effects: [ShareCopy.Effect])? {
        guard canShare, let photo = sessionPhotos.photo(id: id) else { return nil }
        return ShareCopy.start(
            files: sessionPhotos.heldFiles(of: id), photo: photo.photo, setting: saveSettings.whenSharing,
            neutralFileNames: saveSettings.neutralFileNames, random: makesShareName)
    }

    /// Whether the photo shown can be shared now: the model can share and holds its files. When
    /// it can share but holds no file, the viewer shows Share… dimmed with string 106.
    ///
    /// - Parameter id: The photo's ``SessionPhoto/id``.
    /// - Returns: `true` when Share… is available.
    public func canShare(_ id: Int) -> Bool {
        canShare && sessionPhotos.photo(id: id)?.holdsFiles == true
    }

    /// Runs one effect of a share.
    ///
    /// The copy is made and the files are written off the main actor, by the pipeline's share
    /// staging: a large RAW takes a moment either way.
    ///
    /// - Parameter effect: The effect.
    /// - Returns: The event to send to the share, or `nil` for none.
    public func perform(_ effect: ShareCopy.Effect) async -> ShareCopy.Event? {
        guard let saver, let staging = saver.shareStaging else { return effect.failureEvent }
        switch effect {
        case .makeCopies(let files):
            let metadata = saveSettings.metadata
            let outcome = await Task.detached(priority: .userInitiated) {
                saver.detailFreeCopies(of: files, metadata: metadata)
            }.value
            return .copiesMade(outcome)
        case .stage(let files, let name):
            let urls = await Task.detached(priority: .userInitiated) {
                try? staging.stage(files, name: name)
            }.value
            return urls.map(ShareCopy.Event.staged) ?? .stagingFailed
        case .remove(let urls):
            staging.remove(urls)
            return nil
        }
    }
}

extension ShareCopy.Effect {
    /// The event that reports an effect a model without share staging can't run: the copy or the
    /// staging failed; a removal needs nothing.
    var failureEvent: ShareCopy.Event? {
        switch self {
        case .makeCopies: .copiesMade(.failed(.couldNotMake))
        case .stage: .stagingFailed
        case .remove: nil
        }
    }
}
