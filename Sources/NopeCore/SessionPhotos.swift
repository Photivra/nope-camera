import Foundation
import Observation

/// One photo saved in this session: one page of the Last Photo viewer (docs/design/BUILD-SPEC.md,
/// 3.14; each frame of a bracket or burst is its own photo, decision V12).
///
/// Stability: stable since 1.2.
///
/// Privacy: everything here lives in memory only. It is never written to disk, logged or
/// copied, and the app has add-only Photos access, so nothing comes from the library
/// (AGENTS.md, "Photos never linger"; docs/PRIVACY.md, "Last photo and its details").
public struct SessionPhoto: Identifiable, Equatable, Sendable {
    /// The photo's place in this session's saves: 1 for the first, counting up. Never reused,
    /// also after older photos are dropped, so a viewer can keep its page.
    public let id: Int

    /// What was saved: the formats, the signature, the thumbnail and the details.
    public internal(set) var photo: SavedPhoto

    /// The lens the photo was taken with, for the caption, or `nil` if unknown.
    public let lens: Lens?

    /// When the shutter took the photo, by the device's clock, for the caption. For a bracket,
    /// every frame has the time of the press. In memory only; it is not the photo's date tag.
    public let takenAt: Date

    /// The compressed screen-size preview, or `nil` when there is none: the app made none (no
    /// previewer, or the file couldn't be read), or ``SessionPhotos`` released it. A viewer then
    /// shows its fallback with ``SavedPhoto/thumbnail``.
    public internal(set) var preview: PhotoPreview?

    /// Whether a preview was made and then released (by ``SessionPhotos``, or at once because
    /// the app had left the foreground), as opposed to never made. A viewer says which, so it
    /// never says a preview was released when none could be made (third review of 1.0.0, L8).
    public internal(set) var previewWasReleased: Bool

    /// The saved files exactly as they were added to Photos, held so the photo can be shared
    /// (issue #132), or empty when the app no longer holds them, or never did. ``SessionPhotos``
    /// holds the files of the newest photos only, and releases them (decision 36 (a) of
    /// docs/plans/1.1.0.md). Internal: an interface reads ``holdsFiles``.
    var files: [PhotoFile] = []

    /// Whether the app holds this photo's saved files, so Share… can share them. When `false`
    /// an interface shows Share… unavailable, with the reason and a pointer to Photos (string
    /// 106).
    public var holdsFiles: Bool { !files.isEmpty }

    /// Whether the app no longer holds the photo: no preview and no saved files. A viewer shows
    /// it as "Saved in Photos", and clearing drops its record (``CameraIntent/clearReleasedPhotos``;
    /// issue #327).
    public var isReleased: Bool { preview == nil && !holdsFiles }

    /// Creates a record.
    ///
    /// - Parameters:
    ///   - id: The photo's place in this session's saves.
    ///   - photo: What was saved.
    ///   - lens: The lens, or `nil`.
    ///   - takenAt: When the shutter took it.
    ///   - preview: The compressed preview, or `nil`.
    ///   - previewWasReleased: Whether a preview was made and released, so `preview` is `nil`.
    public init(
        id: Int, photo: SavedPhoto, lens: Lens?, takenAt: Date, preview: PhotoPreview?, previewWasReleased: Bool = false
    ) {
        self.id = id
        self.photo = photo
        self.lens = lens
        self.takenAt = takenAt
        self.preview = preview
        self.previewWasReleased = previewWasReleased
    }

    /// Whether the preview has fewer pixels than the saved photo, so a viewer zoomed in says it
    /// shows a preview (BUILD-SPEC.md, 3.14, decision V5). `false` without a preview, and when
    /// the saved size isn't known.
    public var previewIsSmallerThanPhoto: Bool {
        guard let preview, let photoSide = photoLongestSide else { return false }
        return preview.longestSide < photoSide
    }

    /// The longest side of the largest saved file, in pixels, as the read-back reported it, or
    /// `nil` when unknown.
    public var photoLongestSide: Int? {
        photo.details?.files.compactMap { file in
            guard let width = file.pixelWidth, let height = file.pixelHeight else { return nil }
            return max(width, height)
        }.max()
    }
}

/// This session's saved photos, oldest first, with their compressed previews: the pages of the
/// Last Photo viewer (``CameraModel/sessionPhotos``; docs/design/BUILD-SPEC.md, 3.14 and
/// section 6, item 15).
///
/// Stability: stable since 1.2.
///
/// The model adds every photo it saves: a single photo, each frame of a bracket or burst, each
/// astro or interval frame, and the app's photo of a comparison shot.
///
/// The limits are the app's (``ViewerLimits``, decision 211, item A16), from the ``PhotoSaver``
/// the model is given. The rules, which no limit changes (AGENTS.md, "Photos never linger" and
/// "Battery"; docs/PRIVACY.md):
/// - A preview is made in memory from the saved file before its bytes are released, never read
///   back from Photos, and never written to disk, logged or copied. It is pixels only, at most
///   ``ViewerLimits/previewMaximumPixelSize`` on its longest side, JPEG-compressed.
/// - Only the newest ``ViewerLimits/maximumPreviews`` photos keep a preview (decision V6); adding
///   a photo releases the preview of the one that falls out. Older photos keep their record,
///   which shows the fallback.
/// - At most ``ViewerLimits/maximumRecords`` records are kept; adding one drops the oldest.
/// - Every preview is released when the app leaves the foreground (decision V7) and when the
///   system reports low memory (``CameraIntent/releasePhotoPreviews``).
/// - Decoded pixels are not kept here: ``picture(of:maximumPixelSize:)`` decodes on request, and
///   a viewer keeps decoded pictures only for the page shown and its two neighbors.
/// - The records (``SessionPhoto/photo`` with the thumbnail and the details, the lens and the
///   time) of photos whose preview and files the app no longer holds are dropped when the app
///   leaves the foreground and when the person clears them (``CameraIntent/clearReleasedPhotos``;
///   issue #327, decision 214). Before 1.2 they stayed until the app quit.
/// - The saved files of the newest photos are held so they can be shared (issue #132; decision
///   36 (a) of docs/plans/1.1.0.md): in memory only, never on disk, at most
///   ``ViewerLimits/maximumHeldFileBytes`` in all; holding a newer photo's files releases the
///   oldest held files beyond the limit. They are released with the previews when the app leaves
///   the foreground and on a memory warning (``releasePreviews()``).
@MainActor
@Observable
public final class SessionPhotos {
    /// The photos, oldest first. The last one is the newest.
    public private(set) var photos: [SessionPhoto] = []

    /// The ``SessionPhoto/id`` of the next photo added.
    private var nextID = 1

    /// The most records kept: the app's ``ViewerLimits/maximumRecords``.
    @ObservationIgnored let countLimit: Int

    /// How many of the newest photos keep a preview: the app's ``ViewerLimits/maximumPreviews``.
    @ObservationIgnored let previewLimit: Int

    /// Decodes previews, or `nil` when this model makes none.
    @ObservationIgnored let decoder: (any PhotoPreviewing)?

    /// The most bytes of files held: the app's ``ViewerLimits/maximumHeldFileBytes``.
    @ObservationIgnored let heldFileLimit: Int

    /// Creates an empty list.
    ///
    /// - Parameters:
    ///   - decoder: Decodes previews, or `nil`.
    ///   - countLimit: The most records kept; at least 1.
    ///   - previewLimit: How many of the newest photos keep a preview.
    ///   - heldFileLimit: The most bytes of saved files held for sharing.
    init(decoder: (any PhotoPreviewing)?, countLimit: Int, previewLimit: Int, heldFileLimit: Int) {
        self.decoder = decoder
        self.countLimit = max(1, countLimit)
        self.previewLimit = previewLimit
        self.heldFileLimit = heldFileLimit
    }

    /// Creates an empty list with an app's limits.
    ///
    /// - Parameters:
    ///   - decoder: Decodes previews, or `nil` when this model makes none.
    ///   - limits: The app's limits (``NopeConfiguration/viewer``). Required: the package has no
    ///     default.
    public convenience init(decoder: (any PhotoPreviewing)?, limits: ViewerLimits) {
        self.init(
            decoder: decoder, countLimit: limits.maximumRecords, previewLimit: limits.maximumPreviews,
            heldFileLimit: limits.maximumHeldFileBytes)
    }

    /// Creates the list of a model's save pipeline: its previewer and its limits
    /// (``PhotoSaver/viewer``). A model without a pipeline saves no photo, so its list never
    /// gets one; it holds one record, no preview and no file.
    ///
    /// - Parameter saver: The model's save pipeline, or `nil`.
    convenience init(saver: PhotoSaver?) {
        guard let saver else {
            self.init(decoder: nil, countLimit: 1, previewLimit: 0, heldFileLimit: 0)
            return
        }
        self.init(decoder: saver.previewer, limits: saver.viewer)
    }

    /// Whether this model makes previews: `false` without a decoder, as in the Lock Screen
    /// camera, whose save pipeline makes none. An interface then says that previews aren't made
    /// there, rather than that one was released.
    public var makesPreviews: Bool { decoder != nil }

    /// The newest photo, or `nil` before the first save.
    public var newest: SessionPhoto? { photos.last }

    /// The compressed bytes of the previews held now.
    public var previewBytes: Int {
        photos.reduce(0) { $0 + ($1.preview?.data.count ?? 0) }
    }

    /// The bytes of the saved files held for sharing now.
    public var heldFileBytes: Int {
        photos.reduce(0) { $0 + Self.bytes(of: $1.files) }
    }

    /// The saved files held for a photo, or empty when none are held or the photo was dropped.
    ///
    /// - Parameter id: A ``SessionPhoto/id``.
    /// - Returns: The files, in the order they were built.
    func heldFiles(of id: Int) -> [PhotoFile] {
        photo(id: id)?.files ?? []
    }

    /// Holds a photo's saved files for sharing, then releases the oldest held files until the
    /// total is within ``heldFileLimit`` again. Files larger than the limit on their own aren't
    /// held. Privacy: the files stay in memory only (AGENTS.md, "Photos never linger", as decision
    /// 37 of docs/plans/1.1.0.md amends it).
    ///
    /// - Parameters:
    ///   - files: The files exactly as they were added to Photos.
    ///   - id: The photo's ``SessionPhoto/id``; nothing happens for a photo that was dropped.
    func hold(_ files: [PhotoFile], of id: Int) {
        guard let index = photos.firstIndex(where: { $0.id == id }), Self.bytes(of: files) <= heldFileLimit else { return }
        var kept = photos
        kept[index].files = files
        var total = kept.reduce(0) { $0 + Self.bytes(of: $1.files) }
        for older in kept.indices where total > heldFileLimit && older != index && kept[older].holdsFiles {
            total -= Self.bytes(of: kept[older].files)
            kept[older].files = []
        }
        // One assignment, so an observer sees one change.
        photos = kept
    }

    /// The bytes of some files.
    ///
    /// - Parameter files: The files.
    /// - Returns: The sum of their sizes.
    private static func bytes(of files: [PhotoFile]) -> Int {
        files.reduce(0) { $0 + $1.data.count }
    }

    /// The photo with an identifier, or `nil` if it was dropped.
    ///
    /// - Parameter id: A ``SessionPhoto/id``.
    public func photo(id: Int) -> SessionPhoto? {
        photos.first { $0.id == id }
    }

    /// Decodes a photo's preview, off the main actor. Nothing is kept: the caller holds the
    /// pixels only while it shows them (the page shown and its neighbors).
    ///
    /// - Parameters:
    ///   - id: The photo's ``SessionPhoto/id``.
    ///   - maximumPixelSize: The longest side to decode to, in pixels, or `nil` for the
    ///     preview's own size.
    /// - Returns: The pixels, or `nil` when the photo or its preview is gone, or it can't be
    ///   decoded.
    public func picture(of id: Int, maximumPixelSize: Int? = nil) async -> PhotoThumbnail? {
        guard let decoder, let preview = photo(id: id)?.preview else { return nil }
        return await Task.detached { decoder.decode(preview, maximumPixelSize: maximumPixelSize) }.value
    }

    /// Adds a saved photo as the newest, drops the oldest records beyond the count limit, and
    /// releases the previews of photos older than the newest ``previewLimit``.
    ///
    /// - Parameters:
    ///   - photo: What was saved.
    ///   - lens: The lens it was taken with.
    ///   - takenAt: When the shutter took it.
    ///   - preview: Its compressed preview, or `nil`.
    ///   - previewWasReleased: Whether a preview was made and released before it was added
    ///     (the app had left the foreground), so `preview` is `nil`.
    func add(_ photo: SavedPhoto, lens: Lens?, takenAt: Date, preview: PhotoPreview?, previewWasReleased: Bool = false) {
        var kept = photos
        kept.append(
            SessionPhoto(
                id: nextID, photo: photo, lens: lens, takenAt: takenAt, preview: preview,
                previewWasReleased: previewWasReleased))
        nextID += 1
        kept.removeFirst(max(0, kept.count - countLimit))
        for index in kept.indices.dropLast(previewLimit) where kept[index].preview != nil {
            kept[index].preview = nil
            kept[index].previewWasReleased = true
        }
        // One assignment, so an observer sees one change.
        photos = kept
    }

    /// Replaces a photo's preview with a larger one: a burst's last frame, which gets its
    /// full-size preview after the burst (``BurstPreviewSize``). Nothing happens for a photo that
    /// was dropped or whose preview was released or never made, so a released preview never
    /// comes back.
    ///
    /// - Parameters:
    ///   - id: The photo's ``SessionPhoto/id``.
    ///   - preview: The new preview.
    func replacePreview(of id: Int, with preview: PhotoPreview) {
        guard let index = photos.firstIndex(where: { $0.id == id }), photos[index].preview != nil else { return }
        photos[index].preview = preview
    }

    /// Changes what is said of a recording whose files on a drive were renamed. Nothing happens for one
    /// whose record was dropped.
    ///
    /// - Parameters:
    ///   - old: The recording as it was saved.
    ///   - new: The recording with its new names.
    func replaceRecording(_ old: SavedRecording, with new: SavedRecording) {
        guard let index = photos.lastIndex(where: { $0.photo.video == old }) else { return }
        photos[index].photo.video = new
    }

    /// Drops the records of photos the app no longer holds: no preview and no saved files
    /// (issue #327, decision 214). Privacy: what the app no longer needs to show or share leaves
    /// memory (AGENTS.md, "Photos never linger"; docs/PRIVACY.md).
    ///
    /// - Parameter kept: Photos whose records stay whatever they hold: those of a press whose
    ///   photos are still being taken or saved.
    /// - Returns: The photos whose records were dropped, oldest first.
    @discardableResult
    func dropReleasedRecords(keeping kept: [SavedPhoto]) -> [SavedPhoto] {
        let dropped = photos.filter { $0.isReleased && !kept.contains($0.photo) }
        guard !dropped.isEmpty else { return [] }
        // One assignment, so an observer sees one change.
        photos.removeAll { record in dropped.contains { $0.id == record.id } }
        return dropped.map(\.photo)
    }

    /// Releases every preview and every held file, keeping the records. The model calls it when
    /// the app leaves the foreground and on a memory warning (``CameraIntent/releasePhotoPreviews``):
    /// the held files go then too (decision 36 (a) of docs/plans/1.1.0.md).
    func releasePreviews() {
        guard photos.contains(where: { $0.preview != nil || $0.holdsFiles }) else { return }
        photos = photos.map {
            SessionPhoto(
                id: $0.id, photo: $0.photo, lens: $0.lens, takenAt: $0.takenAt, preview: nil,
                previewWasReleased: $0.previewWasReleased || $0.preview != nil)
        }
    }
}
