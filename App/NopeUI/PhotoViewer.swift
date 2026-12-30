import NopeCore
import SwiftUI

// The Last Photo viewer (docs/design/BUILD-SPEC.md, 3.14; docs/design/viewer.html;
// docs/design/ACCESSIBILITY.md, "Last Photo viewer"): a tap on Last Photo shows this session's
// photos full screen inside the app, with Photo Details, Share… and Open in Photos
// (docs/design/release-1.1-final.md, section 6).
//
// Privacy (AGENTS.md, "Photos never linger"; docs/PRIVACY.md, "Last photo and its details"): the
// viewer shows only the previews `CameraModel.sessionPhotos` holds in memory. It writes nothing to
// disk, logs nothing, and keeps decoded pictures only for the page shown and its two neighbors.
// Its contents are hidden while the scene isn't active, so the app switcher's snapshot holds no
// photo, and it closes when the app goes to the background (decision V7, in the model).

/// The rules of the Last Photo viewer that don't draw anything: the caption, the status, the
/// position, the zoom limit and the fallback's size. Plain data in and out, so they are tested
/// without a screen (`PhotoViewerTests`).
@MainActor
enum PhotoViewerFacts {
    /// What the status line says about the signature (decision V11).
    enum Signature: Equatable {
        /// Every file is signed: the teal seal and "Signed".
        case signed
        /// Signing was on and a file couldn't be signed: the amber triangle and "Not signed".
        case failed
        /// Signing is off by the person's choice: "Not signed" in secondary text, no symbol.
        case off
    }

    /// The signature status of a saved photo, by the rule of the Last Photo thumbnail's badge
    /// (``ThumbnailSlot/badge(for:)``).
    ///
    /// - Parameter photo: The saved photo.
    /// - Returns: Signed, failed, or off by choice.
    static func signature(of photo: SavedPhoto) -> Signature {
        switch ThumbnailSlot.badge(for: [photo]) {
        case .signed: .signed
        case .notSigned: .failed
        case nil: .off
        }
    }

    /// The saved formats' names, such as "RAW + HEIF". Format names aren't translated.
    ///
    /// - Parameter photo: The saved photo.
    /// - Returns: The names joined with plus signs.
    static func formatNames(of photo: SavedPhoto) -> String {
        if let recording = photo.video { return VideoText.name(of: recording.plan.format) }
        return FormatChip.names(of: photo.formats)
    }

    /// The photo's place among the session's photos, counted from 1, or `nil` when it isn't one
    /// of them.
    ///
    /// - Parameters:
    ///   - id: The photo's `SessionPhoto.id`.
    ///   - photos: The session's photos, oldest first.
    /// - Returns: The place and the count.
    static func position(of id: Int?, in photos: [SessionPhoto]) -> (number: Int, count: Int)? {
        guard let id, let index = photos.firstIndex(where: { $0.id == id }) else { return nil }
        return (index + 1, photos.count)
    }

    /// "3 of 5", shown only when there is more than one photo.
    ///
    /// - Parameters:
    ///   - number: The photo's place, from 1.
    ///   - count: How many photos there are.
    /// - Returns: The text, or `nil` for a single photo.
    static func positionText(number: Int, count: Int) -> String? {
        guard count > 1 else { return nil }
        return String(
            localized: "\(number) of \(count)", bundle: .module,
            comment: "Caption in the Last Photo viewer: the position of the photo shown among the photos taken since the app opened, such as 3 of 5. Shown only when there is more than one photo.")
    }

    /// The lens's visible label, as the lens row shows it: "1×", or its name when it has no
    /// magnification; `nil` when the lens isn't known.
    ///
    /// - Parameter lens: The lens the photo was taken with.
    /// - Returns: The label, or `nil`.
    static func lensLabel(_ lens: Lens?) -> String? {
        guard let lens else { return nil }
        // A front lens is named, not numbered: "1×" alone would read as the rear wide camera.
        if lens.kind != .front, let magnification = lens.magnification {
            return magnification.formatted(.number.precision(.fractionLength(0...1))) + "×"
        }
        return LensName.string(for: lens)
    }

    /// The time the photo was taken, in the system's short time style, such as "2:41 PM".
    ///
    /// - Parameter date: When the shutter took the photo.
    /// - Returns: The time.
    static func time(_ date: Date) -> String {
        date.formatted(date: .omitted, time: .shortened)
    }

    /// The caption: the position (with more than one photo), the lens and the time, such as
    /// "3 of 5 · 1× · 2:41 PM". Each part is a whole, separately localized fact.
    ///
    /// - Parameters:
    ///   - photo: The photo shown.
    ///   - photos: The session's photos, oldest first.
    /// - Returns: The caption.
    static func caption(of photo: SessionPhoto, in photos: [SessionPhoto]) -> String {
        FactLine.joined(columnFactLines(of: photo, in: photos))
    }

    /// The frames of the bracket a photo belongs to, in the order taken, or the photo alone
    /// when it isn't a bracket's frame: the session's records next to it with the same bracket,
    /// the same press of the shutter (`SessionPhoto.takenAt`; for a focus bracket, the same
    /// planned positions) and consecutive frame numbers.
    /// A frame that wasn't saved leaves the frames before it as the bracket.
    ///
    /// - Parameters:
    ///   - photo: The photo shown.
    ///   - photos: The session's photos, oldest first.
    /// - Returns: The frames, at least the photo itself.
    static func bracketFrames(of photo: SessionPhoto, in photos: [SessionPhoto]) -> [SessionPhoto] {
        guard let place = photo.photo.bracket, let index = photos.firstIndex(where: { $0.id == photo.id }) else {
            return [photo]
        }
        /// Whether a record is frame `number` of the same bracket.
        func isFrame(_ record: SessionPhoto, _ number: Int) -> Bool {
            guard let other = record.photo.bracket else { return false }
            guard other.number == number, other.count == place.count, other.type == place.type else { return false }
            // A focus bracket's frames are separate presses of the shutter, each with its own
            // time: they share their planned positions instead.
            guard let focus = place.focus else {
                return other.offsets == place.offsets && other.order == place.order && record.takenAt == photo.takenAt
            }
            return other.focus?.positions == focus.positions && other.focus?.order == focus.order
        }
        var first = index
        while first > photos.startIndex, place.number - (index - first) > 1,
            isFrame(photos[first - 1], place.number - (index - first) - 1)
        {
            first -= 1
        }
        var last = index
        while last + 1 < photos.endIndex, isFrame(photos[last + 1], place.number + (last - index) + 1) {
            last += 1
        }
        return Array(photos[first...last])
    }

    /// The photo's VoiceOver label (``label(of:in:isVideo:)``), followed for a bracket's frame by its
    /// chip's words: "Photo 6 of 7. Exposure bracket, frame 2 of 3, 0 EV." (docs/design/BRACKETING.md,
    /// section 4, "Viewer chip").
    ///
    /// - Parameters:
    ///   - photo: The photo shown, or `nil`.
    ///   - photos: The session's photos, oldest first.
    /// - Returns: The label.
    static func spokenLabel(of photo: SessionPhoto?, in photos: [SessionPhoto]) -> String {
        let label = label(of: photo?.id, in: photos, isVideo: photo?.photo.video != nil)
        guard let place = photo?.photo.bracket else { return label }
        return label + ". " + BracketText.chipSpoken(place)
    }

    /// The photo's VoiceOver label: "Photo", or "Photo 3 of 5" with more than one photo.
    ///
    /// - Parameters:
    ///   - id: The photo shown.
    ///   - photos: The session's photos, oldest first.
    ///   - isVideo: Whether it is a video: "Video", or "Video 3 of 5". Defaults to `false`.
    /// - Returns: The label.
    static func label(of id: Int?, in photos: [SessionPhoto], isVideo: Bool = false) -> String {
        if let position = position(of: id, in: photos), position.count > 1 {
            if isVideo {
                return String(
                    localized: "Viewer: video position", defaultValue: "Video \(position.number) of \(position.count)",
                    bundle: .module,
                    comment: "VoiceOver label of a video's first frame in the Last Photo viewer when there are several photos and videos: its position among them, such as Video 3 of 5 (issue #22).")
            }
            return String(
                localized: "Viewer: photo position", defaultValue: "Photo \(position.number) of \(position.count)",
                bundle: .module,
                comment: "VoiceOver label of the photo in the Last Photo viewer when there are several: its position among the photos taken since the app opened, such as Photo 3 of 5.")
        }
        if isVideo { return VideoText.name(of: CameraMode.video) }
        return String(
            localized: "Viewer: photo", defaultValue: "Photo", bundle: .module,
            comment: "VoiceOver and Voice Control name of the photo in the Last Photo viewer when there is one photo.")
    }

    /// The photo's VoiceOver value: the save sentence, then, while zoomed, that it is zoomed and
    /// is a preview; for a photo without a preview, the fallback's title and sentence
    /// (docs/design/ACCESSIBILITY.md, "Last Photo viewer", VoiceOver). The formats, the lens and
    /// the time are the facts block's value (``factsValue(of:)``), so they are read once
    /// (docs/design/release-1.1-final.md, 6.4).
    ///
    /// - Parameters:
    ///   - photo: The photo shown.
    ///   - isZoomed: Whether it is zoomed in.
    ///   - makesPreviews: Whether this process makes previews (`SessionPhotos.makesPreviews`):
    ///     `false` in the Lock Screen camera, which makes none.
    ///   - sharesFile: Whether Share… works for the photo: the app still holds its files
    ///     (`CameraModel.canShare(_:)`). For the fallback's sentence once the preview was let go.
    /// - Returns: The value, sentences joined with spaces.
    static func spokenValue(of photo: SessionPhoto, isZoomed: Bool, makesPreviews: Bool = true, sharesFile: Bool = false) -> String {
        var sentences = [CaptureMessages.message(forSaved: [photo.photo])]
        if let recording = photo.photo.video {
            if photo.preview != nil, isZoomed { sentences.append(PhotoViewerText.zoomedIn) }
            sentences.append(VideoFacts.place(of: recording).map { $0 + "." } ?? VideoDetailsText.playInPhotos)
        } else if photo.preview == nil, photo.photo.place.drive != nil {
            // The first sentence names the drive.
            sentences.append(PhotoDriveText.noPreview)
        } else if photo.preview == nil {
            let released = photo.previewWasReleased
            sentences.append(PhotoViewerText.noPreviewTitle(makesPreviews: makesPreviews, wasReleased: released) + ".")
            sentences.append(
                PhotoViewerText.noPreviewSentence(makesPreviews: makesPreviews, wasReleased: released, sharesFile: sharesFile))
        } else if isZoomed {
            sentences.append(PhotoViewerText.zoomedIn)
            if photo.previewIsSmallerThanPhoto { sentences.append(PhotoViewerText.previewHint) }
        }
        return sentences.joined(separator: " ")
    }

    /// The facts block's VoiceOver value: the formats (after "Processed: no RAW on this lens" for
    /// a lens without RAW), the signature's word, the lens's name and the time, such as "RAW and
    /// HEIF, Signed, Wide, 11:10 PM" (docs/design/release-1.1-final.md, 6.4). The lens is read by
    /// its name, as the lens row reads it, not as "1×".
    ///
    /// - Parameter photo: The photo shown.
    /// - Returns: The facts, as a narrow list ("a, b, c" in English).
    static func factsValue(of photo: SessionPhoto) -> String {
        if let recording = photo.photo.video {
            return VideoFacts.spokenFacts(recording, lens: photo.lens.map(LensName.string(for:)), time: time(photo.takenAt))
                .formatted(.list(type: .and, width: .narrow))
        }
        let formats = photo.photo.formats.map { FormatChip.names(of: [$0]) }.formatted(.list(type: .and))
        var facts = [photo.photo.isProcessedFallback ? PhotoViewerText.processedSpoken + ", " + formats : formats]
        facts.append(signature(of: photo.photo) == .signed ? PhotoViewerText.signedWord : PhotoViewerText.notSignedWord)
        if let lens = photo.lens { facts.append(LensName.string(for: lens)) }
        facts.append(time(photo.takenAt))
        if let drive = photo.photo.place.drive { facts.append(ExternalDriveText.on(drive)) }
        return facts.formatted(.list(type: .and, width: .narrow))
    }

    /// The facts block's lines in the column, one fact a line: the formats, the signature, the
    /// position (with more than one photo), the lens, the time and the drive it is on, if any
    /// (docs/design/release-1.1-final.md, 6.2; issue #251). The formats and the signature are drawn
    /// with their marks, so only the others are words here.
    ///
    /// - Parameters:
    ///   - photo: The photo shown.
    ///   - photos: The session's photos, oldest first.
    /// - Returns: The position, the lens, the time and the drive, each present.
    static func columnFactLines(of photo: SessionPhoto, in photos: [SessionPhoto]) -> [String] {
        let position = Self.position(of: photo.id, in: photos).flatMap { positionText(number: $0.number, count: $0.count) }
        if let recording = photo.photo.video {
            return VideoFacts.viewerLines(recording, position: position, lens: lensLabel(photo.lens), time: time(photo.takenAt))
        }
        return [position, lensLabel(photo.lens), time(photo.takenAt), photo.photo.place.drive.map(ExternalDriveText.on)].compactMap { $0 }
    }

    /// Whether New Photo shows: a photo newer than any shown since the viewer opened has
    /// arrived, and the newest isn't the one shown (decision V2).
    ///
    /// - Parameters:
    ///   - shownID: The photo shown.
    ///   - newestID: The newest photo.
    ///   - lastSeenNewestID: The newest photo when the viewer opened, or the newest shown since.
    /// - Returns: Whether to offer New Photo.
    static func showsNewPhoto(shownID: Int?, newestID: Int?, lastSeenNewestID: Int?) -> Bool {
        guard let newestID, newestID != shownID else { return false }
        return newestID > (lastSeenNewestID ?? 0)
    }

    /// Whether string 106, "Photivra Nope Camera no longer holds this photo's file. Share it from
    /// Photos; When Sharing does not apply there.", shows as a note on the photo's lower edge
    /// (docs/design/release-1.1-final.md, 6.3 and 35.4): the files went and the preview is kept.
    ///
    /// Not when Share… works (the app holds the files), the app can't share, the photo isn't
    /// saved (Photo Not Saved, where Share… isn't offered), or the preview went too: the
    /// fallback's one sentence then says it (string 525), with no note line (issue #263).
    ///
    /// - Parameters:
    ///   - photo: The photo shown, or `nil`.
    ///   - canShare: Whether the app shares at all (not the Lock Screen camera).
    ///   - holdsFiles: Whether the app still holds the shown photo's files.
    ///   - showsFailure: Whether Photo Not Saved shows.
    /// - Returns: Whether the note shows.
    static func showsShareNote(of photo: SessionPhoto?, canShare: Bool, holdsFiles: Bool, showsFailure: Bool) -> Bool {
        // A video is never shared from the app: its page says where to play it.
        guard canShare, !holdsFiles, !showsFailure, let photo, photo.photo.video == nil else { return false }
        return photo.preview != nil
    }

    /// The photo shown: the one chosen while the session still holds it, otherwise the newest.
    ///
    /// A long series can push the chosen photo past the session's limit of records (the app's
    /// `ViewerLimits.maximumRecords`, in `FilesConfig`; issue #102). The viewer then shows the
    /// newest photo, and the chosen identifier must follow, or that page gets no zoom.
    ///
    /// - Parameters:
    ///   - shownID: The photo chosen, or `nil`.
    ///   - photos: The session's photos, oldest first.
    /// - Returns: The identifier of the photo to show, or `nil` when there is none.
    static func shownID(_ shownID: Int?, in photos: [SessionPhoto]) -> Int? {
        guard let shownID, photos.contains(where: { $0.id == shownID }) else { return photos.last?.id }
        return shownID
    }

    /// Whether a page takes the viewer's zoom: only the page shown does; the others stay at fit.
    ///
    /// - Parameters:
    ///   - page: The page's photo.
    ///   - shownID: The photo shown, after ``shownID(_:in:)``.
    /// - Returns: Whether the page is bound to the zoom.
    static func isZoomable(page: Int, shownID: Int?) -> Bool {
        page == shownID
    }

    /// The photos whose pictures are decoded: the one shown and its two neighbors.
    ///
    /// - Parameters:
    ///   - shownID: The photo shown.
    ///   - photos: The session's photos, oldest first.
    /// - Returns: Their identifiers, the shown one first.
    static func decodedIDs(around shownID: Int?, in photos: [SessionPhoto]) -> [Int] {
        guard let shownID, let index = photos.firstIndex(where: { $0.id == shownID }) else { return [] }
        return [index, index - 1, index + 1].filter { photos.indices.contains($0) }.map { photos[$0].id }
    }

    /// One picture to decode: a photo, and the longest side to decode it to.
    struct Decode: Equatable {
        /// The photo's `SessionPhoto.id`.
        let id: Int
        /// The longest side to decode to, in pixels, or `nil` for the preview's own size.
        let maximumPixelSize: Int?

        /// Creates a picture to decode.
        ///
        /// - Parameters:
        ///   - id: The photo's `SessionPhoto.id`.
        ///   - maximumPixelSize: The longest side to decode to, in pixels, or `nil` for the
        ///     preview's own size.
        init(id: Int, maximumPixelSize: Int?) {
            self.id = id
            self.maximumPixelSize = maximumPixelSize
        }
    }

    /// The pictures to decode: the page shown and its two neighbors, each at the size it fills
    /// on the screen, and the page shown at the preview's own size once it is zoomed in
    /// (issue #103). A preview decoded at its full 3072 pixels holds about 28 MB; fitted on an
    /// iPhone page it holds 4 to 8 MB.
    ///
    /// - Parameters:
    ///   - shownID: The photo shown.
    ///   - photos: The session's photos, oldest first.
    ///   - page: The page's size, in points; nothing is decoded before it is laid out.
    ///   - displayScale: The screen's pixels per point.
    ///   - isZoomed: Whether the page shown is zoomed past fit.
    /// - Returns: What to decode, the page shown first.
    static func decodes(
        around shownID: Int?, in photos: [SessionPhoto], page: CGSize, displayScale: CGFloat, isZoomed: Bool
    ) -> [Decode] {
        guard page.width > 0, page.height > 0 else { return [] }
        return decodedIDs(around: shownID, in: photos).compactMap { id in
            guard let photo = photos.first(where: { $0.id == id }) else { return nil }
            guard let preview = photo.preview, !(isZoomed && id == shownID) else {
                return Decode(id: id, maximumPixelSize: nil)
            }
            let side = decodeSide(
                preview: CGSize(width: preview.width, height: preview.height), page: page, displayScale: displayScale)
            return Decode(id: id, maximumPixelSize: side)
        }
    }

    /// The longest side a preview fills on a page, in pixels, rounded up so the picture is
    /// never enlarged; `nil` when that is the preview's own size or more.
    ///
    /// - Parameters:
    ///   - preview: The preview's size, in pixels.
    ///   - page: The page's size, in points.
    ///   - displayScale: The screen's pixels per point.
    /// - Returns: The side, in pixels, or `nil` for the preview's own size.
    static func decodeSide(preview: CGSize, page: CGSize, displayScale: CGFloat) -> Int? {
        let fitted = fittedSize(of: preview, in: page)
        let side = Int((max(fitted.width, fitted.height) * displayScale).rounded(.up))
        return side < Int(max(preview.width, preview.height)) ? side : nil
    }

    /// The identifier of the photo an offset away from the one shown, or `nil` past either end.
    ///
    /// - Parameters:
    ///   - offset: How many photos later (positive) or earlier (negative).
    ///   - shownID: The photo shown.
    ///   - photos: The session's photos, oldest first.
    /// - Returns: The identifier, or `nil`.
    static func id(movingBy offset: Int, from shownID: Int?, in photos: [SessionPhoto]) -> Int? {
        guard let shownID, let index = photos.firstIndex(where: { $0.id == shownID }) else { return nil }
        let target = index + offset
        return photos.indices.contains(target) ? photos[target].id : nil
    }

    /// The size a picture fills when fitted into a space, keeping its shape.
    ///
    /// - Parameters:
    ///   - pixelSize: The picture's size, in pixels (only its shape matters).
    ///   - space: The space, in points.
    /// - Returns: The fitted size, in points.
    static func fittedSize(of pixelSize: CGSize, in space: CGSize) -> CGSize {
        guard pixelSize.width > 0, pixelSize.height > 0, space.width > 0, space.height > 0 else { return .zero }
        let scale = min(space.width / pixelSize.width, space.height / pixelSize.height)
        return CGSize(width: pixelSize.width * scale, height: pixelSize.height * scale)
    }

    /// The most a preview zooms: to its own pixels, and at least 2 × fit (decision V5).
    ///
    /// - Parameters:
    ///   - preview: The preview's size, in pixels.
    ///   - space: The page's size, in points.
    ///   - displayScale: The screen's pixels per point.
    /// - Returns: The limit, as a multiple of fit; at least 2.
    static func maximumZoom(preview: CGSize, in space: CGSize, displayScale: CGFloat) -> CGFloat {
        let fitted = fittedSize(of: preview, in: space)
        guard fitted.width > 0, displayScale > 0 else { return minimumMaximumZoom }
        let ownPixels = preview.width / (fitted.width * displayScale)
        return max(minimumMaximumZoom, ownPixels)
    }

    /// The zoom limit never goes below 2 × fit (decision V5).
    nonisolated static let minimumMaximumZoom: CGFloat = 2

    /// How far a swipe down moves the viewer, in points (issue #196; docs/design/release-1.1.md,
    /// 17.1): the viewer is away from its place only while a release there would close it.
    ///
    /// A pure function of the drag in progress: its downward travel while the photo is at fit and
    /// the drag is more down than sideways; zero in every other case: no drag, a drag that has
    /// turned sideways or upward, a zoomed photo, the scrolling arrangement, and Reduce Motion,
    /// where the viewer never follows the finger. The dimming is worked out from the same value.
    ///
    /// - Parameters:
    ///   - translation: The drag's travel on the screen, in points; zero when no drag is in
    ///     progress, or when it ended or was canceled.
    ///   - isZoomed: Whether the photo is zoomed in.
    ///   - layout: The viewer's arrangement.
    ///   - reduceMotion: Whether Reduce Motion is on.
    /// - Returns: The offset, in points, zero or more.
    static func dismissOffset(translation: CGSize, isZoomed: Bool, layout: CameraLayout, reduceMotion: Bool) -> CGFloat {
        guard !isZoomed, !reduceMotion, layout != .scrolling, isDown(translation) else { return 0 }
        return translation.height
    }

    /// Whether releasing a swipe closes the viewer: a drag down on a photo at fit, released past a
    /// third of the page's height by its travel or by where it was heading (issue #196). A drag
    /// that is canceled is never released, so it never closes the viewer.
    ///
    /// - Parameters:
    ///   - translation: The drag's travel on the screen at release, in points.
    ///   - predictedEnd: Where the drag was heading at release (`DragGesture.Value.predictedEndTranslation`).
    ///   - pageHeight: The page's height, in points.
    ///   - isZoomed: Whether the photo is zoomed in.
    /// - Returns: `true` to close the viewer.
    static func closesOnRelease(translation: CGSize, predictedEnd: CGSize, pageHeight: CGFloat, isZoomed: Bool) -> Bool {
        guard !isZoomed, isDown(translation) else { return false }
        return max(translation.height, predictedEnd.height) > pageHeight / 3
    }

    /// Whether a drag in progress has just turned from down to sideways or upward, so the viewer
    /// returns to its place with the return motion and not in one step (issue #196;
    /// docs/design/release-1.1.md, 17.1, "A drag that turns sideways").
    ///
    /// - Parameters:
    ///   - previous: The drag's travel before this change, in points; zero before the drag.
    ///   - next: The drag's travel now, in points.
    /// - Returns: `true` when the drag was more down than sideways and no longer is.
    static func turnsAwayFromDown(from previous: CGSize, to next: CGSize) -> Bool {
        isDown(previous) && !isDown(next)
    }

    /// Whether a drag is more down than sideways.
    ///
    /// - Parameter translation: The drag's travel, in points.
    private static func isDown(_ translation: CGSize) -> Bool {
        translation.height > abs(translation.width)
    }

    /// The largest side of the fallback's thumbnail, in points: ``NopeSize/viewerFallback``, and
    /// never above twice the thumbnail's own pixel size, so it is never stretched to the screen.
    ///
    /// - Parameter thumbnailLongestSide: The thumbnail's longest side, in pixels.
    /// - Returns: The side, in points.
    static func fallbackSide(thumbnailLongestSide: Int) -> CGFloat {
        min(NopeSize.viewerFallback, 2 * CGFloat(thumbnailLongestSide))
    }
}

/// The zoom of the photo shown: a scale from fit and an offset, kept inside the picture's edges.
struct PhotoViewerZoom: Equatable {
    /// The scale, 1 at fit.
    var scale: CGFloat = 1

    /// How far the scaled picture is moved from the center, in points.
    var offset: CGSize = .zero

    /// Creates a zoom.
    ///
    /// - Parameters:
    ///   - scale: The scale, 1 at fit.
    ///   - offset: How far the scaled picture is moved from the center, in points.
    init(scale: CGFloat = 1, offset: CGSize = .zero) {
        self.scale = scale
        self.offset = offset
    }

    /// The photo at fit.
    static let fit = PhotoViewerZoom()

    /// Whether the photo is zoomed in.
    var isZoomed: Bool { scale > 1.001 }

    /// The zoom at a new scale, keeping the point under a finger or the double tap in place, and
    /// kept inside the picture's edges.
    ///
    /// - Parameters:
    ///   - newScale: The new scale; kept between 1 and `maximum`.
    ///   - point: The point to keep in place, in the page's coordinates.
    ///   - page: The page's size, in points.
    ///   - fitted: The picture's fitted size, in points.
    ///   - maximum: The zoom limit.
    /// - Returns: The new zoom.
    func zoomed(to newScale: CGFloat, around point: CGPoint, page: CGSize, fitted: CGSize, maximum: CGFloat) -> PhotoViewerZoom {
        let scale = min(max(newScale, 1), maximum)
        let center = CGPoint(x: page.width / 2, y: page.height / 2)
        // The picture's point under `point` now, relative to the center at scale 1.
        let contentX = (point.x - center.x - offset.width) / self.scale
        let contentY = (point.y - center.y - offset.height) / self.scale
        let moved = CGSize(width: point.x - center.x - contentX * scale, height: point.y - center.y - contentY * scale)
        return PhotoViewerZoom(scale: scale, offset: moved).clamped(page: page, fitted: fitted)
    }

    /// The zoom moved by a drag, kept inside the picture's edges: at an edge a drag does nothing.
    ///
    /// - Parameters:
    ///   - translation: The drag, in points.
    ///   - start: The offset when the drag began.
    ///   - page: The page's size, in points.
    ///   - fitted: The picture's fitted size, in points.
    /// - Returns: The new zoom.
    func panned(by translation: CGSize, from start: CGSize, page: CGSize, fitted: CGSize) -> PhotoViewerZoom {
        PhotoViewerZoom(
            scale: scale, offset: CGSize(width: start.width + translation.width, height: start.height + translation.height)
        )
        .clamped(page: page, fitted: fitted)
    }

    /// The zoom after the picture moved one step, for the named actions that move a zoomed picture
    /// without a drag (WCAG 2.2, 2.5.7).
    ///
    /// - Parameters:
    ///   - move: The direction.
    ///   - page: The page's size, in points.
    ///   - fitted: The picture's fitted size, in points.
    /// - Returns: The new zoom, kept inside the picture's edges.
    func moved(_ move: PictureMove, page: CGSize, fitted: CGSize) -> PhotoViewerZoom {
        panned(by: move.translation(page: page), from: offset, page: page, fitted: fitted)
    }

    /// Whether a step moves the picture: `false` at fit, and at the edge the step goes toward.
    ///
    /// - Parameters:
    ///   - move: The direction.
    ///   - page: The page's size, in points.
    ///   - fitted: The picture's fitted size, in points.
    /// - Returns: Whether the action is worth offering.
    func moves(_ move: PictureMove, page: CGSize, fitted: CGSize) -> Bool {
        moved(move, page: page, fitted: fitted) != self
    }

    /// The zoom with its offset kept so the scaled picture covers the page where it is larger,
    /// and centered where it is smaller.
    ///
    /// - Parameters:
    ///   - page: The page's size, in points.
    ///   - fitted: The picture's fitted size, in points.
    /// - Returns: The clamped zoom.
    func clamped(page: CGSize, fitted: CGSize) -> PhotoViewerZoom {
        let limitX = max(0, (fitted.width * scale - page.width) / 2)
        let limitY = max(0, (fitted.height * scale - page.height) / 2)
        return PhotoViewerZoom(
            scale: scale,
            offset: CGSize(width: min(max(offset.width, -limitX), limitX), height: min(max(offset.height, -limitY), limitY)))
    }
}

/// The viewer's words. The claims about the preview and the signature are honesty wording, in
/// `Honesty.xcstrings`, and are drafts until reviewed (BUILD-SPEC.md, section 5).
enum PhotoViewerText {
    /// "Close".
    static var close: Text {
        Text("Close", bundle: .module, comment: "Button in the Last Photo viewer that closes the viewer and returns to the camera. Drawn as an X where Last Photo is.")
    }

    /// "Clear", the action that drops the photos the app no longer holds from Last Photo (issue
    /// #327).
    static var clear: Text {
        Text(
            verbatim: String(
                localized: "Viewer: Clear", defaultValue: "Clear", bundle: .module,
                comment: "Button in the Last Photo viewer on a photo shown as \"Saved in Photos\", and an action of Last Photo: removes the photos the app no longer holds from Last Photo, so it is empty until the next photo. Nothing is deleted from Photos. Its spoken and Voice Control name."))
    }

    /// What Clear does, its VoiceOver hint (Honesty wording: it says what stays in Photos).
    static var clearHint: Text {
        Text(
            verbatim: String(
                localized: "Removes the photos Photivra Nope Camera no longer holds from Last Photo. They stay in Photos.",
                table: "Honesty", bundle: .module,
                comment: "VoiceOver hint of Clear in the Last Photo viewer and on Last Photo. Keep \"Photivra Nope Camera\" unchanged. \"Photos\" is the system photo library app. Must not claim more than the English. Approved by the maintainer, 2026-12-21."))
    }

    /// "New Photo".
    static var newPhoto: Text {
        Text("New Photo", bundle: .module, comment: "Button in the Last Photo viewer that goes to a photo taken while the viewer was open, for example from Apple Watch or Siri.")
    }

    /// "Photo Not Saved", the title of the banner on the photo's top edge when a photo taken while
    /// the viewer was open couldn't be saved (docs/design/release-1.1-final.md, 6.3).
    static var photoNotSavedTitle: String {
        String(
            localized: "Photo Not Saved", bundle: .module,
            comment: "Banner on the photo in the Last Photo viewer when a photo taken while the viewer was open couldn't be saved. Tapping it closes the viewer, where the camera says what went wrong.")
    }

    /// "Photo Not Saved", as a text.
    static var photoNotSaved: Text {
        Text(verbatim: photoNotSavedTitle)
    }

    /// "Signed": every file of the photo shown has a signature.
    static var signedWord: String {
        String(
            localized: "Signed", table: "Honesty", bundle: .module,
            comment: "Status in the Last Photo viewer, with a seal: every file of the photo shown has a Content Credentials signature. A short form of \"Saved and signed.\". Must not claim more than the English. Honesty wording: a fluent speaker must review every translation before release.")
    }

    /// "Signed", as a text.
    static var signed: Text {
        Text(verbatim: signedWord)
    }

    /// "Not signed": the photo shown has no signature.
    static var notSignedWord: String {
        String(
            localized: "Viewer status: Not signed", defaultValue: "Not signed", table: "Honesty", bundle: .module,
            comment: "Status in the Last Photo viewer: the photo shown has no Content Credentials signature, either because signing is off in Settings or because it failed (then with a warning triangle). Not the title-case warning chip \"Not Signed\", which has its own key. Honesty wording: never imply the photo is signed.")
    }

    /// "Not signed", as a text.
    static var notSigned: Text {
        Text(verbatim: notSignedWord)
    }

    /// "Details", the word that ends the facts block, before the forward mark (string 430).
    static var details: Text {
        Text(verbatim: detailsWord)
    }

    /// The words of ``details``.
    static var detailsWord: String {
        String(
            localized: "Viewer facts: Details", defaultValue: "Details", bundle: .module,
            comment: "Short word at the end of the facts line in the Last Photo viewer (the formats, the signing status, the lens and the time); with the forward mark it opens Photo Details (design string 430).")
    }

    /// The names Voice Control answers to on the facts block: the visible "Details" (string 430)
    /// first, as AGENTS.md asks, then its accessibility label, "Photo Details".
    ///
    /// - Parameter isVideo: Whether a video is shown.
    /// - Returns: The short word, then the full name.
    static func factsInputLabels(isVideo: Bool) -> [String] {
        [detailsWord, isVideo ? VideoDetailsText.details : String(localized: "Photo Details", bundle: .module, comment: "Button and VoiceOver action on the last-photo thumbnail: shows the facts read back from the photo the app just saved.")]
    }

    /// "Shows what's in this photo.", the facts block's VoiceOver hint (string 431).
    static var factsHint: Text {
        Text(
            "Shows what's in this photo.", bundle: .module,
            comment: "VoiceOver hint of the facts block in the Last Photo viewer, named Photo Details, which opens the \"What's in This Photo\" sheet (design string 431).")
    }

    /// "A screen-size preview, not the full photo."
    static var previewHint: String {
        String(
            localized: "A screen-size preview, not the full photo.", table: "Honesty", bundle: .module,
            comment: "Hint in the Last Photo viewer while the photo is zoomed in: what is shown is a screen-size preview held in memory, not the saved file. Honesty wording: must not claim more than the English. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0.")
    }

    /// "Saved in Photos" (string 524), the title once the photo's preview was let go (issue
    /// #263; docs/design/release-1.1-final.md, 35.4).
    static var savedInPhotosTitle: String {
        String(
            localized: "Saved in Photos", table: "Honesty", bundle: .module,
            comment: "Title of the centered group in the Last Photo viewer when the app no longer holds this photo's screen-size preview. The photo is in the Photos library. Replaces \"Preview Not Kept\". Must not claim more than the English. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0.")
    }

    /// The sentence under ``savedInPhotosTitle`` when Share… is dimmed, the files gone too
    /// (string 525). It replaces string 106 in the group, so no note line is under it.
    static var savedInPhotosShareSentence: String {
        String(
            localized: "Photivra Nope Camera holds only its newest photos, and lets them go when you leave the app. To see this one in full or share it, open the Photos app. The When Sharing setting doesn't apply to photos shared from there.",
            table: "Honesty", bundle: .module,
            comment: "Under \"Saved in Photos\" in the Last Photo viewer when the app holds neither the preview nor the files (string 525, a complete sentence since 1.2, issue #327). Keep \"Photivra Nope Camera\" unchanged. \"When Sharing\" is the setting's name. Says \"open the Photos app\", not \"open it in Photos\": the app can't open Photos at this photo. Must not claim more than the English. Approved by the maintainer, 2026-12-21.")
    }

    /// The sentence under ``savedInPhotosTitle`` when the files are still held and Share… works
    /// (string 526).
    static var savedInPhotosSentence: String {
        String(
            localized: "Photivra Nope Camera holds only its newest photos, and lets them go when you leave the app. To see this one in full, open the Photos app.",
            table: "Honesty", bundle: .module,
            comment: "Under \"Saved in Photos\" in the Last Photo viewer when the preview is gone but Share… still works. Keep \"Photivra Nope Camera\" unchanged. Must not claim more than the English. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0.")
    }

    /// "No Preview", the title in the Lock Screen camera's viewer, which makes no previews, and
    /// in the app's viewer for a photo whose preview couldn't be made.
    static var noPreviewTitle: String {
        String(
            localized: "No Preview", table: "Honesty", bundle: .module,
            comment: "Title in the Last Photo viewer when the photo shown has no preview, so only its small thumbnail is shown: in the camera opened from the Lock Screen, which makes no previews, or when the app couldn't make one. Honesty wording: must not claim more than the English. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0.")
    }

    /// "Photivra Nope Camera couldn't make a preview of this photo. The photo is saved in Photos."
    static var previewNotMadeSentence: String {
        String(
            localized: "Photivra Nope Camera couldn't make a preview of this photo. The photo is saved in Photos.",
            table: "Honesty", bundle: .module,
            comment: "Sentence under No Preview in the Last Photo viewer when the app couldn't make a screen-size preview of the saved photo (the file couldn't be read for one), so only its small thumbnail is shown. Photos is the system photo library app. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Honesty wording: must not claim more than the English. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0.")
    }

    /// "On the Lock Screen, Photivra Nope Camera doesn't make previews. The photo is saved in Photos."
    static var lockScreenNoPreviewSentence: String {
        String(
            localized: "On the Lock Screen, Photivra Nope Camera doesn't make previews. The photo is saved in Photos.",
            table: "Honesty", bundle: .module,
            comment: "Sentence under No Preview in the Last Photo viewer of the camera opened from the Lock Screen, which makes no previews. Lock Screen is the system's name for it; Photos is the system photo library app. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Honesty wording: must not claim more than the English. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0.")
    }

    /// The title for a photo without a preview: ``savedInPhotosTitle`` where previews are made
    /// and this one was let go, ``noPreviewTitle`` where none are made or this one couldn't be.
    ///
    /// - Parameters:
    ///   - makesPreviews: Whether this process makes previews.
    ///   - wasReleased: Whether this photo's preview was made and released
    ///     (`SessionPhoto.previewWasReleased`).
    static func noPreviewTitle(makesPreviews: Bool, wasReleased: Bool) -> String {
        makesPreviews && wasReleased ? savedInPhotosTitle : noPreviewTitle
    }

    /// The one sentence for a photo without a preview: ``lockScreenNoPreviewSentence`` where none
    /// are made, ``previewNotMadeSentence`` where this one couldn't be made, and where it was let
    /// go, ``savedInPhotosSentence`` while Share… works or ``savedInPhotosShareSentence`` once it
    /// is dimmed (docs/design/release-1.1-final.md, 35.4).
    ///
    /// - Parameters:
    ///   - makesPreviews: Whether this process makes previews.
    ///   - wasReleased: Whether this photo's preview was made and released.
    ///   - sharesFile: Whether Share… works for the photo, the app still holding its files.
    static func noPreviewSentence(makesPreviews: Bool, wasReleased: Bool, sharesFile: Bool) -> String {
        guard makesPreviews else { return lockScreenNoPreviewSentence }
        guard wasReleased else { return previewNotMadeSentence }
        return sharesFile ? savedInPhotosSentence : savedInPhotosShareSentence
    }

    /// "Processed", the word of the format status for a lens without RAW (``FormatChip``).
    static var processed: String {
        String(
            localized: "Processed", table: "Honesty", bundle: .module,
            comment: "Format status on the camera, with an amber triangle, before a photo on a lens that can't save RAW: the phone processes that lens's photos. The same word starts \"Processed: no RAW on this lens\"; use the same translation. Must not claim more than the English. Honesty wording: a fluent speaker must review every translation before release.")
    }

    /// "Processed: no RAW on this lens", as the format status says it to VoiceOver.
    static var processedSpoken: String {
        String(
            localized: "Processed marker: spoken value", defaultValue: "Processed: no RAW on this lens", table: "Honesty",
            bundle: .module,
            comment: "VoiceOver value of the Processed marker on the camera, read before the format, for example \"Processed: no RAW on this lens, HEIF\". RAW is a file format name. Not the title-case chip text \"Processed: No RAW on This Lens\", which has its own key. Must not claim more than the English. Honesty wording: a fluent speaker must review every translation before release.")
    }

    /// "Zoomed in."
    static var zoomedIn: String {
        String(localized: "Zoomed in.", bundle: .module, comment: "Part of the VoiceOver value of the photo in the Last Photo viewer while it is zoomed in.")
    }

    /// "Shows the photo."
    static var lastPhotoHint: Text {
        Text("Shows the photo.", bundle: .module, comment: "VoiceOver hint of Last Photo, the small picture beside the shutter: double tap opens the Last Photo viewer.")
    }

    /// "Photo Details".
    static var photoDetails: Text {
        Text("Photo Details", bundle: .module, comment: "Button and VoiceOver action on the last-photo thumbnail: shows the facts read back from the photo the app just saved.")
    }

    /// ``photoDetails``, or "Video Details" for a video.
    ///
    /// - Parameter isVideo: Whether a video is shown.
    /// - Returns: The name.
    static func detailsName(isVideo: Bool) -> Text {
        isVideo ? Text(verbatim: VideoDetailsText.details) : photoDetails
    }

    /// "Open in Photos".
    static var openInPhotos: Text {
        Text("Open in Photos", bundle: .module, comment: "Button that opens the Photos app, where the saved photo is. Photos is the system photo library app.")
    }

    /// "Zoom In".
    static var zoomIn: Text {
        Text("Zoom In", bundle: .module, comment: "Button in the compare view: enlarges both photos together, to see detail, noise and sharpening.")
    }

    /// "Zoom Out".
    static var zoomOut: Text {
        Text("Zoom Out", bundle: .module, comment: "Button in the compare view: shows more of both photos.")
    }

    /// The name of the action that moves a zoomed picture one step, in the viewer and in the
    /// compare view.
    ///
    /// - Parameter move: The direction.
    /// - Returns: Such as "Move Picture Up".
    static func moveName(_ move: PictureMove) -> Text {
        switch move {
        case .up:
            Text("Move Picture Up", bundle: .module, comment: "Accessibility action on a zoomed-in photo, in the photo viewer and the compare view: moves the picture up by a quarter of the screen, to show more of its lower part. For VoiceOver, Voice Control, Switch Control and keyboards.")
        case .down:
            Text("Move Picture Down", bundle: .module, comment: "Accessibility action on a zoomed-in photo, in the photo viewer and the compare view: moves the picture down by a quarter of the screen, to show more of its upper part. For VoiceOver, Voice Control, Switch Control and keyboards.")
        case .left:
            Text("Move Picture Left", bundle: .module, comment: "Accessibility action on a zoomed-in photo, in the photo viewer and the compare view: moves the picture left by a quarter of the screen, to show more of its right part. Left on the screen in every language. For VoiceOver, Voice Control, Switch Control and keyboards.")
        case .right:
            Text("Move Picture Right", bundle: .module, comment: "Accessibility action on a zoomed-in photo, in the photo viewer and the compare view: moves the picture right by a quarter of the screen, to show more of its left part. Right on the screen in every language. For VoiceOver, Voice Control, Switch Control and keyboards.")
        }
    }

    /// "Hide Controls".
    static var hideControls: Text {
        Text("Hide Controls", bundle: .module, comment: "Button that turns on clean view: hides every control except the shutter.")
    }

    /// "Show Controls".
    static var showControls: Text {
        Text("Show Controls", bundle: .module, comment: "Button and VoiceOver action that brings back the controls hidden by clean view.")
    }
}

/// Presents the Last Photo viewer over the camera while `CameraModel.isViewerOpen` is `true`
/// (BUILD-SPEC.md, 3.14), modeled on ``ComparisonCover``: a full-screen cover in every window, red
/// on black in night mode, the photo included (decision V4).
///
/// The cover itself appears without the system's slide; ``PhotoViewerScreen`` draws the opening
/// and closing with the design's fallback motion (``NopeMotion/panel`` for the frame,
/// ``NopeMotion/fade`` with Reduce Motion, opacity only) and its own swipe down. The system zoom
/// transition (`navigationTransition(.zoom)`) was tried first: its swipe down also closed a
/// zoomed photo, which the design rules out, and SwiftUI has no way to stop it while zoomed.
///
/// The model closes the viewer too: a hardware shutter press while it is open (decision V1) and
/// leaving the foreground (V7). Closing posts a screen change, and `didClose` returns focus to
/// Last Photo.
struct PhotoViewerCover: ViewModifier {
    /// The camera model.
    let model: CameraModel

    /// Whether night mode is on, so the viewer is red too, the photo included (decision V4).
    let isNightMode: Bool

    /// Called when the viewer has closed.
    let didClose: () -> Void

    /// Opens Photos, or `nil` where the app can't (the Lock Screen camera).
    @Environment(\.openPhotosApp) private var openPhotosApp

    /// Whether Photos could be opened (issue #148), or `nil` where nothing opens it.
    @Environment(\.photosOpenStatus) private var photosOpenStatus

    /// The drags the UI tests simulate, Debug builds only (issue #196).
    @Environment(\.viewerDragSimulation) private var dragSimulation

    /// Whether the cover is shown.
    @State private var isShown = false

    /// Last Photo's frame on the camera, for the viewer's Close (issue #143; ``LastPhotoFrameHolder``).
    @State private var lastPhotoFrame = LastPhotoFrameHolder()

    /// Creates the modifier.
    ///
    /// - Parameters:
    ///   - model: The camera model.
    ///   - isNightMode: Whether night mode is on.
    ///   - didClose: Called when the viewer has closed.
    init(model: CameraModel, isNightMode: Bool, didClose: @escaping () -> Void) {
        self.model = model
        self.isNightMode = isNightMode
        self.didClose = didClose
    }

    /// The camera with the cover.
    ///
    /// - Parameter content: The camera.
    func body(content: Content) -> some View {
        content
            .environment(\.lastPhotoFrame, lastPhotoFrame)
            .onChange(of: model.isViewerOpen, initial: true) { wasOpen, isOpen in
                setShown(isOpen)
                // The viewer's message goes when it closes, the camera's when it opens (issue #148).
                guard wasOpen != isOpen else { return }
                if isOpen { photosOpenStatus?.viewerOpened() } else { photosOpenStatus?.viewerClosed() }
            }
            // The next photo takes the messages away, and each failure is announced. Watched in a
            // view of its own, so a change to the session's photos redraws only that view, not
            // the camera and the viewer.
            .background {
                if let photosOpenStatus { PhotosOpenWatcher(model: model, status: photosOpenStatus) }
            }
            .fullScreenCover(isPresented: $isShown, onDismiss: {
                // The camera changed under the cover (a new thumbnail); VoiceOver reads it again.
                AccessibilityNotification.ScreenChanged().post()
                didClose()
            }) {
                PhotoViewerScreen(
                    model: model, openPhoto: openPhotosApp.map { open in { open() } }, lastPhotoFrame: lastPhotoFrame,
                    showsPhotosMessage: photosOpenStatus?.showsMessage(in: .viewer) == true, dragSimulation: dragSimulation
                ) { setShown(false) }
                    // Night Mode hides the status bar and draws its own red time and battery, as on
                    // the camera (issue #176; SystemBarsRule). The modifier also hides the system's
                    // home indicator and iPad window controls, which aren't red (the iPad night-mode
                    // test found the gray window corner control in the viewer without it).
                    .systemBars(
                        SystemBarsRule.bars(on: .viewer, isCleanView: false, isNightMode: isNightMode),
                        battery: model.deviceStatus.battery)
                    // The camera shows through while the viewer fades; VoiceOver reads only the
                    // viewer. Set outside the bars, so Night Mode's time and battery are inside
                    // the modal element and VoiceOver reaches them.
                    .accessibilityElement(children: .contain)
                    .accessibilityAddTraits(.isModal)
                    .nightModeStyle(isNightMode)
                    .environment(
                        \.colorScheme,
                        ScreenAppearance.colorScheme(isNightMode: false, theme: NopeThemeState.drawn.theme))
                    // Clear: the viewer draws its own black, which fades in over the camera.
                    .presentationBackground(.clear)
            }
            .onChange(of: isShown) { _, isShown in
                if !isShown && model.isViewerOpen { Task { await model.send(.setViewerOpen(false)) } }
            }
    }

    /// Shows or hides the cover without the system's slide.
    ///
    /// - Parameter isShown: Whether the cover is shown.
    private func setShown(_ isShown: Bool) {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) { self.isShown = isShown }
    }
}

/// Takes "Photos couldn't be opened." away when the next photo is taken, and announces each
/// time iOS answers that Photos did not open (issue #148). It draws nothing.
private struct PhotosOpenWatcher: View {
    /// The camera model, whose next photo takes the messages away.
    let model: CameraModel

    /// Whether Photos could be opened.
    let status: PhotosOpenStatus

    /// Nothing, watching the next photo and the failures.
    var body: some View {
        Color.clear
            .accessibilityHidden(true)
            .onChange(of: model.pendingPhoto?.number) { _, number in
                if number != nil { status.photoTaken() }
            }
            .onChange(of: model.sessionPhotos.newest?.id) { status.photoTaken() }
            // One announcement each time, in the viewer or on the camera; after it the message is
            // a static text element.
            .onChange(of: status.failureCount) {
                guard status.failedPlace != nil else { return }
                AccessibilityNotification.Announcement(PhotosNotOpenedMessage.text).post()
            }
    }
}

extension View {
    /// Presents the Last Photo viewer while the model says it is open (``PhotoViewerCover``).
    ///
    /// - Parameters:
    ///   - model: The camera model.
    ///   - isNightMode: Whether night mode is on.
    ///   - didClose: Called when the viewer has closed, to return focus to Last Photo.
    func photoViewerCover(_ model: CameraModel, isNightMode: Bool, didClose: @escaping () -> Void) -> some View {
        modifier(PhotoViewerCover(model: model, isNightMode: isNightMode, didClose: didClose))
    }
}

/// Close in the Last Photo viewer: the 52-point round close button, the size of Last Photo, in
/// its place (issue #143).
struct ViewerCloseButton: View {
    /// Closes the viewer.
    let close: () -> Void

    /// The Close button.
    ///
    /// - Parameter close: What a tap does: closes the viewer.
    init(close: @escaping () -> Void) {
        self.close = close
    }

    /// The button.
    var body: some View {
        Button(action: close) {
            Label {
                PhotoViewerText.close
            } icon: {
                Image(systemName: "xmark")
                    .font(.title3.weight(.semibold))
            }
            .labelStyle(.iconOnly)
        }
        .buttonStyle(NopeIconButtonStyle(size: NopeSize.thumbnail))
    }
}

/// The Last Photo viewer: this session's photos, one page each, oldest first, opening on the
/// newest, in three parts (docs/design/release-1.1-final.md, section 6; issues #222 and #217):
/// the photo area with the notes about the photo, the facts block that opens Photo Details
/// (``ViewerFacts``), and the actions, Share…, Open in Photos and Close (``ViewerActions``).
///
/// It chooses its arrangement with the camera's rule (``CameraLayout/arrangement(for:isAccessibilitySize:isRegularSize:hasSideStrip:)``):
/// the row under the photo on an iPhone in portrait, the trailing column in wider windows, and
/// full-width rows at accessibility text sizes. It holds the page shown, whether the controls are hidden, and the
/// newest photo seen, for New Photo.
struct PhotoViewerScreen: View {
    /// The camera model, whose session photos are shown.
    let model: CameraModel

    /// Opens Photos, or `nil` in the Lock Screen camera.
    let openPhoto: (() -> Void)?

    /// Last Photo's frame on the camera, in the window's coordinates, where Close goes (issue
    /// #143); its frame is `nil` before it is known.
    let lastPhotoFrame: LastPhotoFrameHolder

    /// Whether "Photos couldn't be opened." shows on the photo's top edge (issue #148).
    let showsPhotosMessage: Bool

    /// The drags the UI tests simulate, or `nil` (issue #196).
    let dragSimulation: ViewerDragSimulation?

    /// Closes the viewer.
    let close: () -> Void

    /// The text size: accessibility sizes use full-width rows.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// The horizontal size class.
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    /// The vertical size class.
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    /// Whether Reduce Motion is on.
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The screen's pixels per point, for the zoom limit.
    @Environment(\.displayScale) private var displayScale

    /// The layout direction, for the arrow keys.
    @Environment(\.layoutDirection) private var layoutDirection

    /// Whether night mode is on, so Photo Details is red too.
    @Environment(\.isNightMode) private var isNightMode

    /// The window's space.
    @State private var size = CGSize.zero

    /// The viewer's frame inside the safe area, in the window's coordinates, for Close's place.
    @State private var frameInWindow = CGRect.zero

    /// The safe area's inset below the viewer, in points: the Home indicator's, which the row of
    /// actions may reach into, as the camera's rows do.
    @State private var bottomInset: CGFloat = 0

    /// The safe area's inset beside the viewer's trailing edge, in points: on an iPhone Duo's
    /// outer display the strip the camera's controls stand in, where Close takes Last Photo's place.
    @State private var trailingInset: CGFloat = 0

    /// The page's space.
    @State private var pageSize = CGSize.zero

    /// The photo shown.
    @State private var shownID: Int?

    /// The newest photo when the viewer opened, or the newest shown since (New Photo).
    @State private var lastSeenNewestID: Int?

    /// Whether a tap has hidden the controls (decision V8).
    @State private var hidesControls = false

    /// The zoom of the photo shown.
    @State private var zoom = PhotoViewerZoom.fit

    /// Whether Photo Details is shown.
    @State private var showsDetails = false

    /// The share started from Share…, while its screens are shown (issue #132).
    @State private var shareSession: ShareSession

    /// Whether a photo taken while the viewer was open couldn't be saved.
    @State private var showsFailure = false

    /// The decoded pictures of the page shown and its neighbors, with the size each was
    /// decoded at.
    @State private var pictures: [Int: DecodedPicture] = [:]

    /// The height of the rows under the photo in the scrolling arrangement.
    @State private var scrollingRowsHeight: CGFloat = 0

    /// The height the fallbacks of the pages laid out need (``FallbackHeight``), for the
    /// scrolling arrangement's photo area.
    @State private var fallbackHeight: CGFloat = 0

    /// Whether the viewer has faded in (and hasn't begun to fade out).
    @State private var isVisible = false

    /// The swipe down in progress, measured on the screen: zero when there is none. State of the
    /// gesture, so the system sets it back to zero, with the return motion, however the drag
    /// ends: released, canceled by a second finger or by the system, or turned off (issue #196).
    /// Without Reduce Motion the offset follows it; with Reduce Motion it is zero anyway.
    @GestureState(resetTransaction: Transaction(animation: NopeMotion.panel)) private var dragTranslation = CGSize.zero

    /// The offset a release that closes the viewer keeps while the viewer fades out, so it
    /// doesn't jump back as the drag's state returns to zero; `nil` otherwise.
    @State private var closingOffset: CGFloat?

    /// Whether the simulated cancel has turned the swipe down off until the finger lifts
    /// (`-NopeSimulatedDragCancel`, Debug builds only).
    @State private var isDragTurnedOff = false

    /// The scale the viewer grows from as it opens, and shrinks to as it closes, without Reduce
    /// Motion: a short zoom from the camera's place, about the system zoom transition's feel.
    static let openingScale: CGFloat = 0.92

    /// Whether VoiceOver focus is on the photo.
    @AccessibilityFocusState private var isPhotoFocused: Bool

    /// Whether VoiceOver focus is on the Photo Not Saved banner.
    @AccessibilityFocusState private var isFailureFocused: Bool

    /// Whether VoiceOver focus is on Photo Details, to return it there when the sheet closes in a
    /// regular-width window, where the button was hidden under the sheet (issue #140).
    @AccessibilityFocusState private var isDetailsFocused: Bool

    /// Creates the viewer, on the newest photo.
    ///
    /// - Parameters:
    ///   - model: The camera model.
    ///   - openPhoto: Opens Photos, or `nil`.
    ///   - lastPhotoFrame: Last Photo's frame on the camera, in the window's coordinates. Defaults
    ///     to none.
    ///   - showsPhotosMessage: Whether "Photos couldn't be opened." shows. Defaults to `false`.
    ///   - dragSimulation: The drags the UI tests simulate, or `nil`.
    ///   - close: Closes the viewer.
    init(
        model: CameraModel, openPhoto: (() -> Void)?, lastPhotoFrame: LastPhotoFrameHolder = LastPhotoFrameHolder(), showsPhotosMessage: Bool = false,
        dragSimulation: ViewerDragSimulation? = nil, close: @escaping () -> Void
    ) {
        self.model = model
        self.openPhoto = openPhoto
        self.lastPhotoFrame = lastPhotoFrame
        self.showsPhotosMessage = showsPhotosMessage
        self.dragSimulation = dragSimulation
        self.close = close
        _shareSession = State(initialValue: ShareSession(model: model))
        let newest = model.sessionPhotos.newest?.id
        _shownID = State(initialValue: newest)
        _lastSeenNewestID = State(initialValue: newest)
    }

    /// The session's photos, oldest first.
    private var photos: [SessionPhoto] { model.sessionPhotos.photos }

    /// The photo shown: the chosen one, or the newest if it was dropped.
    private var shown: SessionPhoto? {
        let id = PhotoViewerFacts.shownID(shownID, in: photos)
        return photos.first { $0.id == id }
    }

    /// The arrangement for the window.
    private var layout: CameraLayout {
        CameraLayout.arrangement(
            for: size, isAccessibilitySize: dynamicTypeSize.isAccessibilitySize,
            isRegularSize: CameraLayout.isRegularSize(horizontal: horizontalSizeClass, vertical: verticalSizeClass))
    }

    /// Whether the controls are shown: not after a tap hid them, and not while Photo Details is
    /// open in a regular-width window (iPad), where the system sheet leaves the viewer beside it.
    /// There only the photo stays behind the sheet: the facts and the buttons are hidden, so no
    /// text shows beside it that VoiceOver can't reach (iOS ignores accessibility hiding on the
    /// view under a sheet; issue #140, owner's choice B, 2026-12-05).
    private var showsControls: Bool { !hidesControls && !isBesideDetails }

    /// Whether Photo Details is open in a regular-width window (iPad), where the sheet leaves the
    /// viewer showing beside it. New Photo and Photo Not Saved, which a tap doesn't hide, are
    /// hidden then too: they are buttons nobody can reach under the sheet. They show again when
    /// Photo Details closes.
    private var isBesideDetails: Bool { showsDetails && horizontalSizeClass == .regular }

    /// Where Close goes: Last Photo's place on the camera (issue #143), or `nil` for the viewer's
    /// own places (the scrolling arrangement, or before Last Photo's frame is known).
    private var closePlacement: ViewerClosePlacement? {
        guard let lastPhoto = lastPhotoFrame.frame else { return nil }
        return CameraLayout.viewerClosePlacement(
            lastPhoto: lastPhoto, in: frameInWindow, bottomInset: bottomInset, trailingInset: trailingInset, layout: layout,
            isRightToLeft: layoutDirection == .rightToLeft)
    }

    /// How far a swipe down moves the viewer now (``PhotoViewerFacts/dismissOffset(translation:isZoomed:layout:reduceMotion:)``),
    /// or the offset kept while a release closes it.
    private var dismissOffset: CGFloat {
        closingOffset
            ?? PhotoViewerFacts.dismissOffset(
                translation: dragTranslation, isZoomed: zoom.isZoomed, layout: layout, reduceMotion: reduceMotion)
    }

    /// Share… for the photo shown, or `nil` where the app can't share (the Lock Screen camera).
    private var share: ViewerActions.Share? {
        // A video isn't shared from the app, which keeps no copy of it (issue #22).
        guard model.canShare, shown?.photo.video == nil else { return nil }
        let id = shown?.id
        return ViewerActions.Share(session: shareSession, isAvailable: id.map(model.canShare) ?? false, isOnDrive: shown?.photo.place.drive != nil) {
            if let id { shareSession.begin(id) }
        }
    }

    /// Opens Photos for the photo shown, or `nil` where the app can't, and for a photo or video on a
    /// drive, which isn't in Photos (issue #251).
    private var openShown: (() -> Void)? {
        shown?.photo.place.drive == nil ? openPhoto : nil
    }

    /// Whether New Photo shows.
    private var showsNewPhoto: Bool {
        PhotoViewerFacts.showsNewPhoto(shownID: shown?.id, newestID: photos.last?.id, lastSeenNewestID: lastSeenNewestID)
    }

    /// The zoom limit of the photo shown, or 1 without a preview.
    private var maximumZoom: CGFloat {
        guard let preview = shown?.preview else { return 1 }
        return PhotoViewerFacts.maximumZoom(
            preview: CGSize(width: preview.width, height: preview.height), in: pageSize, displayScale: displayScale)
    }

    /// The viewer.
    var body: some View {
        ZStack {
            NopeColor.background
                .opacity(isVisible ? 1 - min(1, dismissOffset / max(size.height, 1)) : 0)
                .ignoresSafeArea()
                .accessibilityHidden(true)
            Group {
                switch layout {
                case .stacked: row
                case .column: column
                case .scrolling: scrolling
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            // Close in the strip beside the safe area, on Last Photo's frame (issue #143): after
            // the facts and the actions, so it is read last, as in every arrangement.
            .overlay(alignment: .topTrailing) {
                if case .strip(let top, let edgeInset) = closePlacement {
                    ViewerCloseButton(close: closeAnimated)
                        .padding(.top, top)
                        // Out of the safe area, into the strip, and mirrored right to left. Not a
                        // negative inset, which moves a view by its own width at most: Close stood
                        // 16 points beside its place (closed iPhone Duo, iOS 27.2 Simulator).
                        .offset(x: trailingInset - edgeInset)
                        .controlsVisibility(showsControls)
                }
            }
            .sheet(
                isPresented: Binding(get: { shareSession.showsSheet }, set: { _ in }),
                onDismiss: shareSession.sheetDidDismiss
            ) {
                // The step and the summary are sheets of the size Photo Details uses (issue #132).
                ShareFlowSheet(session: shareSession)
                    .nightSheetStyle(isNightMode)
                    .persistentSystemOverlays(isNightMode ? .hidden : .automatic)
                    .presentationBackground(NopeColor.pageStyle)
                    .presentationSizing(.page)
                    .presentationDetents([.large])
            }
            .opacity(isVisible ? 1 : 0)
            .scaleEffect(reduceMotion || isVisible ? 1 : Self.openingScale)
            .offset(y: dismissOffset)
        }
        // The size offered, whatever the content does: a zoomed or dragged photo made the stack
        // measure wider than the window, which read as a resize and reset the zoom. Not
        // `containerRelativeFrame`, which leaves out the inset Night Mode keeps for the hidden
        // status bar (`SystemBarsModifier`): on iPad and on an iPhone with a Home button the viewer
        // was that much too tall, and its upper part, with the time, was off the screen.
        .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
        .accessibilityElement(children: .contain)
        .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frameInWindow = $0 }
        .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.bottom } action: { bottomInset = $0 }
        .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.trailing } action: { trailingInset = $0 }
        .background { keyCommands }
        // Privacy: no photo in the app switcher's snapshot while the scene isn't active (AGENTS.md,
        // "Photos never linger"; issue #136).
        .privacyCover(.viewer, isNightMode: isNightMode)
        .accessibilityAction(.escape, closeAnimated)
        // A share under way ends with the viewer, and its files are removed.
        .onDisappear { shareSession.end() }
        .onAppear {
            isPhotoFocused = true
            withAnimation(reduceMotion ? NopeMotion.fade : NopeMotion.panel) { isVisible = true }
        }
        .onChange(of: shownID) { _, id in
            zoom = .fit
            if let id, id == photos.last?.id { lastSeenNewestID = id }
        }
        // The photo shown left the session (more than 100 photos): follow the fallback, so the
        // page drawn is the one bound to the zoom (issue #102).
        .onChange(of: photos.map(\.id)) {
            let id = PhotoViewerFacts.shownID(shownID, in: photos)
            if id != shownID { shownID = id }
        }
        // Fold, unfold, rotate, resize: zoom returns to fit.
        .onChange(of: size) { zoom = .fit }
        .onChange(of: CaptureMessages.error(in: model.captureStatus) != nil) { _, failed in
            if failed {
                showsFailure = true
                isFailureFocused = true
            }
        }
        .task(id: PictureRequest(decodes: decodes, previews: photos.map { $0.preview != nil })) {
            await decodePictures()
        }
        .sheet(
            isPresented: $showsDetails,
            onDismiss: {
                // The system returns focus to the button that opened a sheet. On iPad that button
                // was hidden while the sheet was open, so the viewer returns focus itself
                // (ACCESSIBILITY.md, "What's in This Photo").
                if horizontalSizeClass == .regular { isDetailsFocused = true }
            }
        ) {
            if let shown, let recording = shown.photo.video {
                VideoDetailsSheet(photo: shown.photo, recording: recording, lens: shown.lens, openPhoto: openPhoto)
                    .nightSheetStyle(isNightMode)
                    .persistentSystemOverlays(isNightMode ? .hidden : .automatic)
                    .presentationBackground(NopeColor.pageStyle)
                    .presentationSizing(.page)
                    .presentationDetents([.large])
            } else if let shown {
                // A bracket's frame opens on that frame, with the Photo row stepping through
                // the bracket's frames (docs/design/BRACKETING.md, section 4, figure
                // `bracket-details`); any other photo is shown alone.
                let frames = PhotoViewerFacts.bracketFrames(of: shown, in: photos)
                PhotoDetailsSheet(
                    photos: frames.map(\.photo), openPhoto: openShown, session: frames,
                    selection: frames.firstIndex { $0.id == shown.id } ?? 0)
                    .nightSheetStyle(isNightMode)
                    .persistentSystemOverlays(isNightMode ? .hidden : .automatic)
                    .presentationBackground(NopeColor.pageStyle)
                    .presentationSizing(.page)
                    .presentationDetents([.large])
            }
        }
    }

    // MARK: - Arrangements

    /// The photo area, then the facts block and the action bar in the shutter row's place (iPhone
    /// upright; docs/design/release-1.1-final.md, 6.2, "Row"). Nothing is drawn above the photo.
    private var row: some View {
        VStack(spacing: 0) {
            photoElement { pager }
            actions(.row)
                .controlsVisibility(showsControls)
        }
    }

    /// The photo area beside the trailing column, which holds the facts block, the actions and
    /// Close as one group (iPad, the iPhone Duo's inner display, sideways; 6.2, "Column").
    private var column: some View {
        HStack(spacing: 0) {
            photoElement { pager }
            actions(.column)
                .controlsVisibility(showsControls)
        }
    }

    /// The photo at least 280 points high, then the facts as a Photo Details row and one
    /// full-width button an action, Close last (accessibility text sizes; 6.2, "Scrolling"). In a
    /// window too short for all of it, the rows scroll under the photo.
    private var scrolling: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: NopeSpace.xs) {
                photoElement {
                    pager
                        .frame(
                            height: max(
                                NopeSize.scrollingPicture, size.height - scrollingRowsHeight - NopeSpace.xs,
                                fallbackHeight))
                        .onPreferenceChange(FallbackHeight.self) { height in fallbackHeight = height }
                }
                VStack(alignment: .leading, spacing: NopeSpace.xs) {
                    // Under the picture, not over it, as the camera's messages at these text sizes:
                    // on it, the note covered nearly all of a video's picture.
                    if showsPlayNote { playNote }
                    actions(.scrolling)
                        .controlsVisibility(showsControls)
                }
                .padding(.horizontal, NopeSpace.m)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { scrollingRowsHeight = $0 }
            }
        }
        .scrollIndicators(.hidden)
        .scrollDisabled(zoom.isZoomed)
        .hardScrollEdges()
        .endsBelowNightStatus()
    }

    /// The facts block and the actions in an arrangement. While a photo taken in the viewer
    /// wasn't saved, only Close is offered and the facts are hidden: the banner on the photo
    /// closes the viewer, where the camera says what went wrong (6.3, "Photo Not Saved").
    ///
    /// - Parameter arrangement: The arrangement.
    private func actions(_ arrangement: ViewerActions.Arrangement) -> some View {
        ViewerActions(
            arrangement: arrangement, photo: showsFailure ? nil : shown, photos: photos,
            openPhoto: showsFailure ? nil : openShown, share: showsFailure ? nil : share,
            closePlacement: arrangement == .scrolling ? nil : closePlacement, detailsFocus: $isDetailsFocused,
            showDetails: { showsDetails = true }, close: closeAnimated)
    }

    // MARK: - The photo

    /// The pages.
    private var pager: some View {
        PhotoViewerPager(
            // The scroll view reports no page while a drag it doesn't scroll is under way; that
            // isn't a page change, and mustn't reset the zoom.
            photos: photos, shownID: Binding(get: { shownID }, set: { id in if let id { shownID = id } }), pictures: pictures.mapValues(\.image), zoom: $zoom, maximumZoom: maximumZoom,
            pageSize: pageSize, makesPreviews: model.sessionPhotos.makesPreviews,
            sharesFile: { [model] id in model.canShare && model.canShare(id) }, toggleControls: toggleControls
        )
        .onGeometryChange(for: CGSize.self) { $0.size } action: { pageSize = $0 }
        // Not in the scrolling arrangement, where a vertical drag scrolls the rows. Turning it off
        // (a zoom, or the simulated cancel) ends the drag, and its state returns to zero.
        .simultaneousGesture(dismissDrag, isEnabled: !zoom.isZoomed && layout != .scrolling && !isDragTurnedOff)
        // Debug builds only, for the simulated cancel: the swipe down comes back when the finger
        // lifts, which this drag of its own sees.
        .simultaneousGesture(DragGesture(minimumDistance: 0).onEnded { _ in isDragTurnedOff = false }, isEnabled: isDragTurnedOff)
        .pagingArrowKeys(isCovered: showsDetails || shareSession.showsSheet) { offset in
            if !zoom.isZoomed { move(by: offset) }
        }
    }

    /// Whether string 106 shows on the photo's lower edge: Share… is offered and dimmed because
    /// the app no longer holds the photo's files while its preview is kept, outside the Photo Not
    /// Saved state, where Share… isn't offered
    /// (``PhotoViewerFacts/showsShareNote(of:canShare:holdsFiles:showsFailure:)``).
    private var showsShareNote: Bool {
        PhotoViewerFacts.showsShareNote(
            of: shown, canShare: model.canShare, holdsFiles: shown.map { model.canShare($0.id) } ?? false, showsFailure: showsFailure)
    }

    /// Whether the video shown says where to play it: while its picture is there. Without one the
    /// page itself says so (``PhotoViewerFallback``).
    private var showsPlayNote: Bool {
        guard !showsFailure, let shown, shown.preview != nil, let recording = shown.photo.video else { return false }
        return recording.place.drive == nil
    }

    /// Where to play the video, as a note line: on the picture's lower edge, or under the picture in
    /// the scrolling arrangement. Its words are part of the page's value.
    private var playNote: some View {
        NoticeLine(severity: .information, sentence: VideoDetailsText.playInPhotos, placement: .photo)
            .accessibilityHidden(true)
            .controlsVisibility(showsControls)
            .reportsViewerFrame("note.video")
    }

    /// String 106 as a note line on the backing (notices, form 6), at most 480 points wide,
    /// one element with the words as its label.
    private var shareUnavailableNote: some View {
        NoticeLine(severity: .information, sentence: shown?.photo.place.drive == nil ? ShareText.unavailableSentence : PhotoDriveText.shareUnavailable, placement: .photo)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("viewer.share.unavailable")
            .accessibilitySortPriority(5.5)
    }

    /// The photo's accessibility element around the pages, with the photo's notices: on its top
    /// edge the Photo Not Saved banner and "Photos couldn't be opened."; on its lower edge the
    /// bracket chip, the zoom hint, string 106 while the preview is kept, and New Photo. A photo
    /// without a preview says it all in the fallback's one sentence (35.4). Notes about the photo
    /// are drawn here, never among the actions (docs/design/release-1.1-final.md, 6.1).
    ///
    /// - Parameter content: The pages.
    private func photoElement(@ViewBuilder content: () -> some View) -> some View {
        content()
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: PhotoViewerFacts.spokenLabel(of: shown, in: photos)))
            .accessibilityValue(
                Text(
                    verbatim: shown.map {
                        PhotoViewerFacts.spokenValue(
                            of: $0, isZoomed: zoom.isZoomed, makesPreviews: model.sessionPhotos.makesPreviews,
                            sharesFile: model.canShare && model.canShare($0.id))
                    } ?? ""))
            .accessibilityAddTraits(.isImage)
            .accessibilityRemoveTraits(.isButton)
            .accessibilityInputLabels([Text(verbatim: PhotoViewerFacts.label(of: nil, in: [], isVideo: shown?.photo.video != nil))])
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: move(by: 1)
                case .decrement: move(by: -1)
                @unknown default: break
                }
            }
            .accessibilityAction { toggleControls() }
            .accessibilityActions { photoActions }
            .accessibilityFocused($isPhotoFocused)
            .accessibilitySortPriority(8)
            .accessibilityIdentifier("ViewerPhoto")
            .reportsViewerFrame("photo")
            .overlay(alignment: .top) {
                VStack(spacing: NopeSpace.xs) {
                    if showsFailure {
                        failureBanner
                            .controlsVisibility(!isBesideDetails)
                    }
                    if showsPhotosMessage && !showsFailure {
                        PhotosNotOpenedMessage(placement: .viewerLine)
                            .accessibilitySortPriority(6.5)
                            .controlsVisibility(showsControls)
                    }
                }
                .padding(.top, NopeSpace.xs)
                .padding(.horizontal, NopeSpace.m)
            }
            .overlay(alignment: .bottom) {
                VStack(spacing: NopeSpace.xs) {
                    // A bracket's frame: the chip names the bracket and the frame
                    // (docs/design/BRACKETING.md, section 4; figure `bracket-viewer`). It hides
                    // with the other controls; its words are part of the photo's label.
                    if let place = shown?.photo.bracket {
                        BracketChip(place: place)
                            .controlsVisibility(showsControls)
                    }
                    if zoom.isZoomed, shown?.previewIsSmallerThanPhoto == true, shown?.photo.video == nil {
                        // Its words are part of the photo's value, so it is neither an element
                        // nor announced (notices, form 3).
                        NoticeHint(systemImage: "info.circle", sentence: PhotoViewerText.previewHint, announces: false)
                            .accessibilityHidden(true)
                    }
                    if showsShareNote {
                        shareUnavailableNote
                            .controlsVisibility(showsControls)
                            .reportsViewerFrame("note.photoEdge")
                    }
                    if showsPlayNote, layout != .scrolling { playNote }
                    if showsClear {
                        Button(action: clearReleasedPhotos) { PhotoViewerText.clear }
                            .buttonStyle(NopeCapsuleStyle(isCompact: true, idleFill: .photoBacking))
                            .accessibilityHint(photos.contains { $0.photo.place.drive != nil } ? PhotoDriveText.clearHint : PhotoViewerText.clearHint)
                            .accessibilitySortPriority(5.5)
                            .controlsVisibility(showsControls)
                            .reportsViewerFrame("clear")
                    }
                    if showsNewPhoto {
                        Button {
                            if let newest = photos.last?.id { show(newest) }
                        } label: {
                            Label {
                                PhotoViewerText.newPhoto
                            } icon: {
                                Image(systemName: "arrow.forward")
                            }
                            .labelStyle(TitleTrailingIconLabelStyle())
                        }
                        .buttonStyle(NopeCapsuleStyle(isCompact: true, idleFill: .photoBacking))
                        .accessibilitySortPriority(5)
                        .controlsVisibility(!isBesideDetails)
                    }
                }
                .padding(.bottom, NopeSpace.xs)
                .padding(.horizontal, NopeSpace.m)
            }
    }

    /// The banner that says a photo taken in the viewer wasn't saved (notices, form 2, without
    /// actions; docs/design/release-1.1-final.md, 3.3 and 6.3). A tap closes the viewer, where the
    /// camera's banner says what went wrong. It takes VoiceOver focus when it appears.
    private var failureBanner: some View {
        Button(action: closeAnimated) {
            NoticeBanner(severity: .failure, title: PhotoViewerText.photoNotSavedTitle, announces: false)
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation {
            Button(action: closeAnimated) { PhotoViewerText.photoNotSaved }
        }
        .accessibilityFocused($isFailureFocused)
        .accessibilitySortPriority(7)
    }

    /// Whether Clear shows: the photo shown is "Saved in Photos", the app holding neither its
    /// preview nor its files, and clearing would drop a record (issue #327, decision 214). Not in
    /// the Photo Not Saved state.
    private var showsClear: Bool {
        !showsFailure && (shown?.isReleased ?? false) && model.canClearReleasedPhotos
    }

    /// Drops the records of the photos the app no longer holds; when none is left, the viewer
    /// closes, and Last Photo is empty until the next photo (issue #327).
    private func clearReleasedPhotos() {
        let model = model
        Task {
            await model.send(.clearReleasedPhotos)
            if model.sessionPhotos.photos.isEmpty { closeAnimated() }
        }
    }

    /// The photo's accessibility actions.
    @ViewBuilder private var photoActions: some View {
        Button { showsDetails = true } label: { PhotoViewerText.detailsName(isVideo: shown?.photo.video != nil) }
        if showsClear {
            Button(action: clearReleasedPhotos) { PhotoViewerText.clear }
        }
        if let share, share.isAvailable {
            Button(action: share.begin) { ShareText.share }
        }
        if let openShown {
            Button(action: openShown) { PhotoViewerText.openInPhotos }
        }
        if shown?.preview != nil {
            if zoom.scale < maximumZoom {
                Button { setZoom(maximumZoom) } label: { PhotoViewerText.zoomIn }
            }
            if zoom.isZoomed {
                Button { setZoom(1) } label: { PhotoViewerText.zoomOut }
            }
            // A zoomed picture moves without a drag too (WCAG 2.2, 2.5.7): one action for each
            // direction it can still move in.
            ForEach(PictureMove.allCases, id: \.self) { step in
                if zoom.moves(step, page: pageSize, fitted: shownFittedSize) {
                    Button { move(step) } label: { PhotoViewerText.moveName(step) }
                }
            }
        }
        Button(action: toggleControls) {
            hidesControls ? PhotoViewerText.showControls : PhotoViewerText.hideControls
        }
    }

    /// Hidden buttons for the keyboard: Escape closes, the arrows page (BUILD-SPEC.md, 3.14).
    /// Key commands without priority yield to Full Keyboard Access (UIKit, `UIKeyCommand`). On iPad
    /// the arrows don't reach these buttons, and the pages handle them (``PagingArrowKeys``); on
    /// iPhone the buttons still page while the pages don't have the keyboard's focus.
    private var keyCommands: some View {
        ZStack {
            Button(action: closeAnimated) { PhotoViewerText.close }
                .keyboardShortcut(.cancelAction)
                .accessibilityHidden(true)
            Button { move(byVisualStep: -1) } label: { Text(verbatim: "←") }
                .keyboardShortcut(.leftArrow, modifiers: [])
                .accessibilityHidden(true)
            Button { move(byVisualStep: 1) } label: { Text(verbatim: "→") }
                .keyboardShortcut(.rightArrow, modifiers: [])
                .accessibilityHidden(true)
        }
        .hidden()
        .accessibilityHidden(true)
    }

    // MARK: - Actions

    /// Fades the viewer out (with a short shrink unless Reduce Motion is on), then closes it.
    private func closeAnimated() {
        withAnimation(reduceMotion ? NopeMotion.fade : NopeMotion.panel, completionCriteria: .logicallyComplete) {
            isVisible = false
        } completion: {
            close()
        }
    }

    /// A swipe down on a photo at fit: the viewer follows the finger and closes on release past a
    /// third of the page's height, otherwise it returns. With Reduce Motion it doesn't follow,
    /// and closes on release past the same distance (ACCESSIBILITY.md, "Last Photo viewer").
    ///
    /// The drag is measured on the screen, not in the pager: the pager moves down with the
    /// viewer, so in its own space the drag measured only about half of the finger's travel, and
    /// the viewer lagged behind the finger.
    ///
    /// The travel is state of the gesture (``dragTranslation``): a drag that iOS cancels (a second
    /// finger's pinch turns the gesture off, Control Center, a call, a rotation) never reaches
    /// `onEnded`, and the viewer returns to its place and its dimming instead of staying shifted
    /// (issue #196). Only a release closes it.
    private var dismissDrag: some Gesture {
        DragGesture(minimumDistance: NopeSpace.m, coordinateSpace: .global)
            .updating($dragTranslation) { value, translation, transaction in
                // A drag that turns sideways returns the viewer with the return motion, as a
                // canceled one does, not in one step.
                if PhotoViewerFacts.turnsAwayFromDown(from: translation, to: value.translation) {
                    transaction.animation = NopeMotion.panel
                }
                translation = value.translation
            }
            .onChanged { value in simulateDuringDrag(travel: value.translation.height) }
            .onEnded { value in
                guard
                    PhotoViewerFacts.closesOnRelease(
                        translation: value.translation, predictedEnd: value.predictedEndTranslation, pageHeight: pageSize.height,
                        isZoomed: zoom.isZoomed)
                else { return }
                // Kept where the finger left it while the viewer fades out.
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    closingOffset = PhotoViewerFacts.dismissOffset(
                        translation: value.translation, isZoomed: zoom.isZoomed, layout: layout, reduceMotion: reduceMotion)
                }
                closeAnimated()
            }
    }

    /// Debug builds only: what a second finger does during a drag, which XCTest can't add to a
    /// drag in progress (``ViewerDragSimulation``). Nothing happens without the launch arguments.
    ///
    /// - Parameter travel: The drag's downward travel, in points.
    private func simulateDuringDrag(travel: CGFloat) {
        guard let dragSimulation else { return }
        if let zoomAt = dragSimulation.zoomAfter, travel >= zoomAt, !zoom.isZoomed {
            setZoom(maximumZoom)
        }
        if let cancelAt = dragSimulation.cancelAfter, travel >= cancelAt, !isDragTurnedOff {
            isDragTurnedOff = true
        }
    }

    /// Hides or shows the controls.
    private func toggleControls() {
        withAnimation(reduceMotion ? nil : NopeMotion.fade) { hidesControls.toggle() }
    }

    /// Goes to a photo.
    ///
    /// - Parameter id: The photo.
    private func show(_ id: Int) {
        // With Reduce Motion the pages crossfade in place (PhotoViewerPager).
        withAnimation(reduceMotion ? NopeMotion.fade : NopeMotion.panel) { shownID = id }
    }

    /// Goes to a later (positive) or earlier (negative) photo.
    ///
    /// - Parameter offset: How many photos to move.
    private func move(by offset: Int) {
        guard let id = PhotoViewerFacts.id(movingBy: offset, from: shown?.id, in: photos) else { return }
        show(id)
    }

    /// Goes one photo to the left (negative) or right (positive) on screen: earlier and later
    /// left to right, the other way right to left.
    ///
    /// - Parameter step: -1 for the left arrow, 1 for the right.
    private func move(byVisualStep step: Int) {
        guard !zoom.isZoomed else { return }
        move(by: layoutDirection == .rightToLeft ? -step : step)
    }

    /// Zooms the photo shown about its center.
    ///
    /// - Parameter scale: The new scale.
    private func setZoom(_ scale: CGFloat) {
        guard shown?.preview != nil else { return }
        let fitted = shownFittedSize
        let center = CGPoint(x: pageSize.width / 2, y: pageSize.height / 2)
        withAnimation(reduceMotion ? nil : NopeMotion.panel) {
            zoom = zoom.zoomed(to: scale, around: center, page: pageSize, fitted: fitted, maximum: maximumZoom)
        }
    }

    /// The fitted size of the picture shown, in points; zero while it has no preview.
    private var shownFittedSize: CGSize {
        guard let preview = shown?.preview else { return .zero }
        return PhotoViewerFacts.fittedSize(of: CGSize(width: preview.width, height: preview.height), in: pageSize)
    }

    /// Moves the zoomed picture one step, for the named actions (WCAG 2.2, 2.5.7).
    ///
    /// - Parameter step: The direction.
    private func move(_ step: PictureMove) {
        withAnimation(reduceMotion ? nil : NopeMotion.panel) {
            zoom = zoom.moved(step, page: pageSize, fitted: shownFittedSize)
        }
    }

    /// The pictures to decode now: the page shown and its neighbors at their fitted size, and
    /// the page shown at full size while it is zoomed in (issue #103).
    private var decodes: [PhotoViewerFacts.Decode] {
        PhotoViewerFacts.decodes(
            around: shown?.id, in: photos, page: pageSize, displayScale: displayScale, isZoomed: zoom.isZoomed)
    }

    /// Decodes the pictures of the page shown and its neighbors at the sizes asked for, and lets
    /// go of the others. A picture at another size stays until its new one is decoded, so the
    /// page doesn't go blank while zooming or after a page change; a page that leaves the zoom
    /// drops its full-size picture for a fitted one.
    private func decodePictures() async {
        let wanted = decodes
        pictures = pictures.filter { entry in wanted.contains { $0.id == entry.key } }
        for decode in wanted where pictures[decode.id]?.maximumPixelSize != .some(decode.maximumPixelSize) {
            guard
                let thumbnail = await model.sessionPhotos.picture(of: decode.id, maximumPixelSize: decode.maximumPixelSize)
            else { continue }
            guard !Task.isCancelled else { return }
            pictures[decode.id] = Image.photo(thumbnail).map { DecodedPicture(image: $0, maximumPixelSize: decode.maximumPixelSize) }
        }
        // A released preview loses its picture too (docs/PRIVACY.md).
        pictures = pictures.filter { entry in photos.first { $0.id == entry.key }?.preview != nil }
    }
}

/// A decoded picture and the longest side it was decoded to (`nil`: the preview's own size).
private struct DecodedPicture {
    /// The picture.
    let image: Image
    /// The longest side it was decoded to, in pixels, or `nil` for the preview's own size.
    let maximumPixelSize: Int?
}

/// What the viewer decodes: the pages around the one shown at their sizes, and which previews
/// are held.
private struct PictureRequest: Equatable {
    /// The pages to decode and their sizes.
    let decodes: [PhotoViewerFacts.Decode]
    /// Whether each photo of the session holds a preview, oldest first.
    let previews: [Bool]
}

extension View {
    /// Shows the view while the viewer's controls are shown, and keeps its place while they're
    /// hidden, so the photo doesn't move (decision V8). Hidden, it leaves the accessibility tree.
    ///
    /// - Parameter isShown: Whether the controls are shown.
    @ViewBuilder fileprivate func controlsVisibility(_ isShown: Bool) -> some View {
        // `hidden()`, not only `accessibilityHidden`: hidden alone left the elements in the
        // accessibility tree the UI tests and the audit read, as for Q's panel.
        if isShown {
            self
        } else {
            hidden()
        }
    }
}

extension View {
    /// Binds VoiceOver focus on Photo Details to the viewer's state, where it has one.
    ///
    /// - Parameter focus: The viewer's focus state, or `nil`.
    @ViewBuilder fileprivate func detailsFocus(_ focus: AccessibilityFocusState<Bool>.Binding?) -> some View {
        if let focus {
            accessibilityFocused(focus)
        } else {
            self
        }
    }
}

/// The title, then the symbol, as New Photo shows its arrow after the words.
private struct TitleTrailingIconLabelStyle: LabelStyle {
    /// The label.
    ///
    /// - Parameter configuration: The title and icon.
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: NopeSpace.xxs) {
            configuration.title
            configuration.icon
        }
    }
}

/// The pages: one per photo, oldest first, in the layout direction, with ``NopeSpace/m`` between
/// them. A swipe moves one page; the first and last spring back. While the photo is zoomed in the
/// pages don't scroll, so a drag moves the photo instead. With Reduce Motion the pages crossfade
/// in place instead of sliding.
struct PhotoViewerPager: View {
    /// The session's photos, oldest first.
    let photos: [SessionPhoto]

    /// The photo shown.
    @Binding var shownID: Int?

    /// The decoded pictures.
    let pictures: [Int: Image]

    /// The zoom of the photo shown.
    @Binding var zoom: PhotoViewerZoom

    /// The zoom limit of the photo shown.
    let maximumZoom: CGFloat

    /// The page's size.
    let pageSize: CGSize

    /// Whether this process makes previews (`SessionPhotos.makesPreviews`).
    let makesPreviews: Bool

    /// Whether Share… works for a photo, by its identifier: the app still holds its files. For
    /// the fallback's sentence.
    let sharesFile: (Int) -> Bool

    /// Hides or shows the controls.
    let toggleControls: () -> Void

    /// Whether Reduce Motion is on.
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Creates the pages.
    ///
    /// - Parameters:
    ///   - photos: The session's photos, oldest first.
    ///   - shownID: The photo shown.
    ///   - pictures: The decoded pictures.
    ///   - zoom: The zoom of the photo shown.
    ///   - maximumZoom: The zoom limit of the photo shown.
    ///   - pageSize: The page's size, in points.
    ///   - makesPreviews: Whether this process makes previews.
    ///   - sharesFile: Whether Share… works for a photo, by its identifier. Defaults to never.
    ///   - toggleControls: Hides or shows the controls.
    init(
        photos: [SessionPhoto], shownID: Binding<Int?>, pictures: [Int: Image], zoom: Binding<PhotoViewerZoom>,
        maximumZoom: CGFloat, pageSize: CGSize, makesPreviews: Bool = true, sharesFile: @escaping (Int) -> Bool = { _ in false },
        toggleControls: @escaping () -> Void
    ) {
        self.photos = photos
        _shownID = shownID
        self.pictures = pictures
        _zoom = zoom
        self.maximumZoom = maximumZoom
        self.pageSize = pageSize
        self.makesPreviews = makesPreviews
        self.sharesFile = sharesFile
        self.toggleControls = toggleControls
    }

    /// The pages.
    var body: some View {
        let fades = reduceMotion
        let stride = pageSize.width + NopeSpace.m
        ScrollView(.horizontal) {
            LazyHStack(spacing: NopeSpace.m) {
                ForEach(photos) { photo in
                    PhotoViewerPage(
                        photo: photo, picture: pictures[photo.id],
                        zoom: PhotoViewerFacts.isZoomable(page: photo.id, shownID: shownID) ? $zoom : .constant(.fit),
                        maximumZoom: maximumZoom, makesPreviews: makesPreviews, sharesFile: sharesFile(photo.id),
                        toggleControls: toggleControls
                    )
                    .containerRelativeFrame([.horizontal, .vertical])
                    .scrollTransition(.interactive, axis: .horizontal) { content, phase in
                        // Reduce Motion: the page stays in place and fades (ACCESSIBILITY.md).
                        content
                            .opacity(fades ? 1 - abs(phase.value) : 1)
                            .offset(x: fades ? -phase.value * stride : 0)
                    }
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.viewAligned(limitBehavior: .alwaysByOne))
        .scrollPosition(id: $shownID)
        .scrollIndicators(.hidden)
        .scrollDisabled(zoom.isZoomed)
    }
}

/// One photo: its preview fitted and centered, with double tap, pinch and drag; or the fallback
/// once the preview is released. The picture isn't mirrored right to left and is excluded from
/// Smart Invert.
struct PhotoViewerPage: View {
    /// The photo.
    let photo: SessionPhoto

    /// Its decoded picture, or `nil` while it is decoded or after its preview is released.
    let picture: Image?

    /// The zoom; a constant fit for pages not shown.
    @Binding var zoom: PhotoViewerZoom

    /// The zoom limit.
    let maximumZoom: CGFloat

    /// Whether this process makes previews (`SessionPhotos.makesPreviews`), for the
    /// fallback's words.
    let makesPreviews: Bool

    /// Whether Share… works for the photo, for the fallback's sentence.
    let sharesFile: Bool

    /// Hides or shows the controls.
    let toggleControls: () -> Void

    /// Whether Reduce Motion is on: zoom changes without animation.
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The page's size.
    @State private var size = CGSize.zero

    /// The zoom when a pinch began.
    @State private var pinchStart: PhotoViewerZoom?

    /// The offset when a drag began.
    @State private var dragStart: CGSize?

    /// Creates a page.
    ///
    /// - Parameters:
    ///   - photo: The photo.
    ///   - picture: Its decoded picture, or `nil`.
    ///   - zoom: The zoom; a constant fit for pages not shown.
    ///   - maximumZoom: The zoom limit.
    ///   - makesPreviews: Whether this process makes previews, for the fallback's words.
    ///   - sharesFile: Whether Share… works for the photo, for the fallback's sentence. Defaults
    ///     to `false`.
    ///   - toggleControls: Hides or shows the controls.
    init(
        photo: SessionPhoto, picture: Image?, zoom: Binding<PhotoViewerZoom>, maximumZoom: CGFloat,
        makesPreviews: Bool = true, sharesFile: Bool = false, toggleControls: @escaping () -> Void
    ) {
        self.photo = photo
        self.picture = picture
        _zoom = zoom
        self.maximumZoom = maximumZoom
        self.makesPreviews = makesPreviews
        self.sharesFile = sharesFile
        self.toggleControls = toggleControls
    }

    /// The page.
    var body: some View {
        Group {
            if let preview = photo.preview {
                if let picture {
                    picture
                        .resizable()
                        .scaledToFit()
                        .scaleEffect(zoom.scale)
                        .offset(zoom.offset)
                        .accessibilityIgnoresInvertColors()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .contentShape(.rect)
                        .clipped()
                        .onTapGesture(count: 2, coordinateSpace: .local) { point in doubleTap(at: point, preview: preview) }
                        .onTapGesture(perform: toggleControls)
                        .simultaneousGesture(pinch(preview: preview))
                        .simultaneousGesture(pan(preview: preview), isEnabled: zoom.isZoomed)
                } else {
                    NopeColor.background
                        .contentShape(.rect)
                        .onTapGesture(perform: toggleControls)
                }
            } else {
                PhotoViewerFallback(
                    thumbnail: photo.photo.thumbnail, makesPreviews: makesPreviews,
                    wasReleased: photo.previewWasReleased, sharesFile: sharesFile, recording: photo.photo.video, drive: photo.photo.place.drive)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .contentShape(.rect)
                    .onTapGesture(perform: toggleControls)
            }
        }
        .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
    }

    /// The picture's fitted size on this page.
    ///
    /// - Parameter preview: The preview.
    private func fitted(_ preview: PhotoPreview) -> CGSize {
        PhotoViewerFacts.fittedSize(of: CGSize(width: preview.width, height: preview.height), in: size)
    }

    /// Zooms to the limit at the point, or back to fit.
    ///
    /// - Parameters:
    ///   - point: Where the double tap was.
    ///   - preview: The preview.
    private func doubleTap(at point: CGPoint, preview: PhotoPreview) {
        let target: CGFloat = zoom.isZoomed ? 1 : maximumZoom
        withAnimation(reduceMotion ? nil : NopeMotion.panel) {
            zoom = zoom.zoomed(to: target, around: point, page: size, fitted: fitted(preview), maximum: maximumZoom)
        }
    }

    /// Zooms between fit and the limit about the pinch.
    ///
    /// - Parameter preview: The preview.
    private func pinch(preview: PhotoPreview) -> some Gesture {
        MagnifyGesture()
            .onChanged { value in
                let start = pinchStart ?? zoom
                pinchStart = start
                let point = CGPoint(x: value.startAnchor.x * size.width, y: value.startAnchor.y * size.height)
                zoom = start.zoomed(
                    to: start.scale * value.magnification, around: point, page: size, fitted: fitted(preview),
                    maximum: maximumZoom)
            }
            .onEnded { _ in pinchStart = nil }
    }

    /// Moves a zoomed photo; at its edge a drag does nothing.
    ///
    /// - Parameter preview: The preview.
    private func pan(preview: PhotoPreview) -> some Gesture {
        DragGesture(minimumDistance: NopeSpace.xs)
            .onChanged { value in
                let start = dragStart ?? zoom.offset
                dragStart = start
                zoom = zoom.panned(by: value.translation, from: start, page: size, fitted: fitted(preview))
            }
            .onEnded { _ in dragStart = nil }
    }
}

/// A photo without a preview: the small thumbnail, never stretched to the screen, and why
/// (BUILD-SPEC.md, 3.14; the wording is an Honesty draft): its preview was released, or, in the
/// Lock Screen camera, which makes none, that previews aren't made there. No zoom.
///
/// One centered group at most 480 points wide (docs/design/release-1.1-final.md, 6.3 and 35.4):
/// thumbnail or symbol, title, and one sentence. Once the preview was let go the title is "Saved
/// in Photos" and the sentence says why and what to do, also when Share… is dimmed, so no note
/// line repeats it (issue #263).
struct PhotoViewerFallback: View {
    /// The saved photo's thumbnail, or `nil` for a photo symbol.
    let thumbnail: PhotoThumbnail?

    /// Whether this process makes previews (`SessionPhotos.makesPreviews`).
    let makesPreviews: Bool

    /// Whether the photo's preview was made and released (`SessionPhoto.previewWasReleased`).
    let wasReleased: Bool

    /// Whether Share… works for the photo, the app still holding its files: the sentence then
    /// leaves out sharing.
    let sharesFile: Bool

    /// The recording, for a video, or `nil`: its words say where it is and where to play it.
    let recording: SavedRecording?

    /// The drive the photo or video is on, or `nil` for Photos: its words then say so.
    let drive: ExternalDrive?

    /// Creates the fallback.
    ///
    /// - Parameters:
    ///   - thumbnail: The saved photo's thumbnail, or `nil`.
    ///   - makesPreviews: Whether this process makes previews: `false` in the Lock Screen
    ///     camera.
    ///   - wasReleased: Whether the photo's preview was made and released, rather than never
    ///     made.
    ///   - sharesFile: Whether Share… works for the photo. Defaults to `false`.
    ///   - recording: The recording, for a video. Defaults to `nil`.
    ///   - drive: The drive it is on. Defaults to `nil`, for Photos.
    init(
        thumbnail: PhotoThumbnail?, makesPreviews: Bool = true, wasReleased: Bool = true, sharesFile: Bool = false,
        recording: SavedRecording? = nil, drive: ExternalDrive? = nil
    ) {
        self.drive = drive
        self.recording = recording
        self.thumbnail = thumbnail
        self.makesPreviews = makesPreviews
        self.wasReleased = wasReleased
        self.sharesFile = sharesFile
    }

    /// The fallback.
    var body: some View {
        VStack(spacing: NopeSpace.m) {
            picture
            VStack(spacing: NopeSpace.xs) {
                Text(verbatim: words.title)
                    .font(.headline)
                    .foregroundStyle(NopeColor.label)
                if let sentence = words.sentence {
                    Text(verbatim: sentence)
                        .font(.subheadline)
                        .foregroundStyle(CameraColor(NopeColor.labelSecondary))
                }
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: NopeSize.noticeLineMaxWidth)
        .padding(.horizontal, NopeSpace.xl)
        // Its whole height, even where the page is shorter, so the scrolling arrangement can
        // make the page tall enough (``FallbackHeight``).
        .fixedSize(horizontal: false, vertical: true)
        .padding(.vertical, NopeSpace.m)
        .background {
            GeometryReader { proxy in
                Color.clear.preference(key: FallbackHeight.self, value: proxy.size.height)
            }
        }
    }

    /// The title and the sentence. A video on a drive has only the drive's name.
    private var words: (title: String, sentence: String?) {
        if recording == nil, let drive { return (ExternalDriveText.on(drive), PhotoDriveText.noPreview) }
        if let recording {
            if let place = VideoFacts.place(of: recording) { return (place, nil) }
            return (PhotoViewerText.savedInPhotosTitle, VideoDetailsText.playInPhotos)
        }
        return (
            PhotoViewerText.noPreviewTitle(makesPreviews: makesPreviews, wasReleased: wasReleased),
            PhotoViewerText.noPreviewSentence(makesPreviews: makesPreviews, wasReleased: wasReleased, sharesFile: sharesFile)
        )
    }

    /// The thumbnail at most ``NopeSize/viewerFallback`` on its longest side, with the ring of
    /// Last Photo.
    @ViewBuilder private var picture: some View {
        if let thumbnail, let image = Image.photo(thumbnail) {
            let side = PhotoViewerFacts.fallbackSide(thumbnailLongestSide: max(thumbnail.width, thumbnail.height))
            image
                .resizable()
                .scaledToFit()
                .frame(maxWidth: side, maxHeight: side)
                .clipShape(.rect(cornerRadius: NopeRadius.small))
                .overlay(RoundedRectangle(cornerRadius: NopeRadius.small).strokeBorder(NopeColor.stripIdle, lineWidth: NopeSize.warningOutline))
                .accessibilityIgnoresInvertColors()
        } else {
            Image(systemName: recording == nil ? "photo" : "video")
                .font(.largeTitle)
                .foregroundStyle(NopeColor.label)
        }
    }
}

/// The tallest height a fallback of the pages laid out needs, in points (``PhotoViewerFallback``):
/// at accessibility text sizes its words can be taller than the photo's 280 points, and the
/// scrolling arrangement makes the photo area that tall, so the fallback stays in the photo area
/// and scrolls with the rows.
struct FallbackHeight: PreferenceKey {
    /// No fallback.
    static let defaultValue: CGFloat = 0

    /// Creates the key; SwiftUI reads it by type.
    init() {}

    /// The tallest of the fallbacks.
    ///
    /// - Parameters:
    ///   - value: The height so far.
    ///   - nextValue: The next fallback's height.
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

/// The facts block (docs/design/release-1.1-final.md, 6.1): what was saved, in one place, and the
/// way to read more. It is the Photo Details button, and opens "What's in This Photo".
///
/// - Row (iPhone upright): one full-width row at least 44 points high with 16 points of side
///   padding; line one the formats and the signing status in ``NopeFont/status``, line two the
///   position, lens and time in ``NopeFont/pill``, secondary, monospaced digits; "Details" and the
///   forward mark trailing.
/// - Column: one fact a line, centered, then "Details" and the forward mark.
/// - Scrolling (accessibility text sizes): a Photo Details row, with the facts as its detail
///   lines, on the control fill.
///
/// The signing status keeps its mark: the seal for Signed, the warning mark when signing failed,
/// none when signing is off (decision V11); "Processed" keeps its warning mark. VoiceOver reads
/// one element: "Photo Details", the facts as its value (``PhotoViewerFacts/factsValue(of:)``),
/// and the hint "Shows what's in this photo." (6.4).
struct ViewerFacts: View {
    /// The photo shown.
    let photo: SessionPhoto

    /// The session's photos, oldest first, for the position.
    let photos: [SessionPhoto]

    /// The arrangement it is drawn in.
    let arrangement: ViewerActions.Arrangement

    /// Whether the column's lines are drawn compact, for a column too short for the full group:
    /// every line in ``NopeFont/pill``, the position, lens and time on one line, no space between
    /// lines (the iPhone sideways figure of design 6.2).
    let isCompact: Bool

    /// VoiceOver focus on the block, which the viewer sets when Photo Details closes on iPad
    /// (issue #140), or `nil`.
    let detailsFocus: AccessibilityFocusState<Bool>.Binding?

    /// Opens Photo Details for the photo shown.
    let showDetails: () -> Void

    /// Creates the facts block.
    ///
    /// - Parameters:
    ///   - photo: The photo shown.
    ///   - photos: The session's photos, oldest first.
    ///   - arrangement: The arrangement it is drawn in.
    ///   - isCompact: Whether the column's lines are compact. Defaults to `false`.
    ///   - detailsFocus: VoiceOver focus on the block, or `nil`. Defaults to none.
    ///   - showDetails: Opens Photo Details.
    init(
        photo: SessionPhoto, photos: [SessionPhoto], arrangement: ViewerActions.Arrangement, isCompact: Bool = false,
        detailsFocus: AccessibilityFocusState<Bool>.Binding? = nil, showDetails: @escaping () -> Void
    ) {
        self.photo = photo
        self.photos = photos
        self.arrangement = arrangement
        self.isCompact = isCompact
        self.detailsFocus = detailsFocus
        self.showDetails = showDetails
    }

    /// The block, as one button.
    var body: some View {
        Button(action: showDetails) { label }
            .buttonStyle(ViewerFactsButtonStyle(isFilled: arrangement == .scrolling))
            .accessibilityLabel(PhotoViewerText.detailsName(isVideo: isVideo))
            // Voice Control answers to the visible word first (string 430), then the full name.
            .accessibilityInputLabels(PhotoViewerText.factsInputLabels(isVideo: isVideo).map { Text(verbatim: $0) })
            .accessibilityValue(Text(verbatim: PhotoViewerFacts.factsValue(of: photo)))
            .accessibilityHint(isVideo ? VideoDetailsText.detailsHint : PhotoViewerText.factsHint)
            .accessibilityIdentifier("viewer.facts")
            .detailsFocus(detailsFocus)
    }

    /// Whether a video is shown.
    private var isVideo: Bool { photo.photo.video != nil }

    /// The look in the arrangement.
    @ViewBuilder private var label: some View {
        switch arrangement {
        case .row: rowLabel
        case .column: columnLabel
        case .scrolling: scrollingLabel
        }
    }

    /// Two lines leading, "Details" trailing.
    private var rowLabel: some View {
        HStack(spacing: NopeSpace.s) {
            VStack(alignment: .leading, spacing: NopeSpace.xxs) {
                // One line; the signature goes under the formats when both don't fit.
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: NopeSpace.xxs) {
                        formats(wraps: false)
                        Text(verbatim: "·")
                            .foregroundStyle(CameraColor(NopeColor.labelSecondary))
                        signature(wraps: false)
                    }
                    VStack(alignment: .leading, spacing: NopeSpace.xxs) {
                        formats(wraps: true)
                        signature(wraps: true)
                    }
                }
                .font(NopeFont.status)
                secondaryLine(PhotoViewerFacts.caption(of: photo, in: photos))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            detailsMark
                .layoutPriority(1)
        }
        .padding(.horizontal, NopeSpace.m)
        .padding(.vertical, NopeSpace.xxs)
        .frame(maxWidth: .infinity, minHeight: NopeSize.minTarget)
    }

    /// One fact a line, centered, then "Details"; compact, the position, lens and time share a
    /// line.
    private var columnLabel: some View {
        VStack(spacing: isCompact ? 0 : NopeSpace.xxs) {
            Group {
                formats(wraps: true)
                signature(wraps: true)
            }
            .font(isCompact ? NopeFont.pill : NopeFont.status)
            if isCompact {
                secondaryLine(PhotoViewerFacts.caption(of: photo, in: photos))
            } else {
                ForEach(Array(PhotoViewerFacts.columnFactLines(of: photo, in: photos).enumerated()), id: \.offset) { _, line in
                    secondaryLine(line)
                }
            }
            detailsMark
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity, minHeight: NopeSize.minTarget)
    }

    /// The Photo Details row: its title and the forward mark, then the facts as detail lines.
    private var scrollingLabel: some View {
        VStack(alignment: .leading, spacing: NopeSpace.xxs) {
            HStack(alignment: .firstTextBaseline, spacing: NopeSpace.xs) {
                PhotoViewerText.detailsName(isVideo: isVideo)
                    .font(NopeFont.status)
                    .foregroundStyle(NopeColor.label)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.forward")
                    .font(NopeFont.pill)
                    .foregroundStyle(CameraColor(NopeColor.labelSecondary))
            }
            Group {
                formats(wraps: true)
                signature(wraps: true)
            }
            .font(.subheadline)
            secondaryLine(PhotoViewerFacts.caption(of: photo, in: photos))
        }
        .padding(NopeSpace.m)
        .frame(maxWidth: .infinity, minHeight: NopeSize.minTarget, alignment: .leading)
    }

    /// A line of the position, lens and time: ``NopeFont/pill``, secondary, monospaced digits.
    ///
    /// - Parameter text: The line.
    private func secondaryLine(_ text: String) -> some View {
        Text(verbatim: text)
            .font(NopeFont.pill.monospacedDigit())
            .foregroundStyle(CameraColor(NopeColor.labelSecondary))
            .fixedSize(horizontal: false, vertical: true)
    }

    /// "Details" and the forward mark, at the end of the block (string 430).
    ///
    /// The word wraps inside the width offered (a long translation, or double-length text in
    /// the 88-point column), and the mark stays beside its last line.
    private var detailsMark: some View {
        HStack(alignment: .lastTextBaseline, spacing: NopeSpace.xxs) {
            PhotoViewerText.details
                .fixedSize(horizontal: false, vertical: true)
            Image(systemName: "chevron.forward")
                .fixedSize()
        }
        .font(NopeFont.pill)
        .foregroundStyle(CameraColor(NopeColor.labelSecondary))
    }

    /// "RAW + HEIF", or the warning mark and "Processed · HEIF".
    ///
    /// - Parameter wraps: Whether the words wrap to the width offered; otherwise the line keeps
    ///   its ideal width, which `ViewThatFits` measures.
    private func formats(wraps: Bool) -> some View {
        // Left-to-right marks keep "RAW + HEIF" in reading order in right-to-left layouts.
        let names = "\u{200E}" + PhotoViewerFacts.formatNames(of: photo.photo) + "\u{200E}"
        return HStack(alignment: .firstTextBaseline, spacing: NopeSpace.xxs) {
            if photo.photo.isProcessedFallback {
                Image(systemName: "exclamationmark.triangle.fill")
                    .warningMark()
                Text(verbatim: PhotoViewerText.processed + " · " + names)
            } else {
                Text(verbatim: names)
            }
        }
        .foregroundStyle(NopeColor.label)
        .fixedSize(horizontal: !wraps, vertical: true)
    }

    /// The signature: Signed with the seal, Not signed with the warning mark, or Not signed in
    /// secondary text when signing is off (decision V11).
    ///
    /// - Parameter wraps: Whether the words wrap to the width offered.
    private func signature(wraps: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: NopeSpace.xxs) {
            switch PhotoViewerFacts.signature(of: photo.photo) {
            case .signed:
                Image(systemName: "checkmark.seal")
                    .foregroundStyle(CameraStyle.fact)
                PhotoViewerText.signed
                    .foregroundStyle(NopeColor.label)
            case .failed:
                Image(systemName: "exclamationmark.triangle.fill")
                    .warningMark()
                PhotoViewerText.notSigned
                    .foregroundStyle(NopeColor.label)
            case .off:
                PhotoViewerText.notSigned
                    .foregroundStyle(CameraColor(NopeColor.labelSecondary))
            }
        }
        .fixedSize(horizontal: !wraps, vertical: true)
    }
}

/// The facts block's button look: no fill in the row and the column, where it sits on the
/// viewer's own black (6.4); the control fill in a rounded row at accessibility text sizes. The
/// whole block is the target, and it dims while pressed as the other buttons do.
private struct ViewerFactsButtonStyle: ButtonStyle {
    /// Whether it is drawn as a filled row (the scrolling arrangement).
    let isFilled: Bool

    /// Whether night mode is on, for the fill and outline.
    @Environment(\.isNightMode) private var isNightMode

    /// Whether Increase Contrast is on, for the outline.
    @Environment(\.colorSchemeContrast) private var contrast

    /// The styled block.
    ///
    /// - Parameter configuration: The block's look and press state.
    func makeBody(configuration: Configuration) -> some View {
        let appearance = NopeControlAppearance.resolve(
            isSelected: false, idleFill: isFilled ? .control : .none, isNightMode: isNightMode,
            increaseContrast: contrast == .increased)
        configuration.label
            .modifier(NopeControlBackground(appearance: appearance, shape: RoundedRectangle(cornerRadius: NopeRadius.small)))
            .contentShape(.rect)
            .modifier(NopePressEffect(isPressed: configuration.isPressed))
    }
}

/// One of the viewer's actions, Share… or Open in Photos (`ViewerActionButton`,
/// docs/design/release-1.1-final.md, 6.1): a 44-point round button with its name under it in
/// ``NopeFont/tileName``, wrapping onto more lines rather than clipping. The whole cell is the
/// target. The round button takes the controls' look in every state (``NopeControlAppearance``):
/// the outline in Night Mode and with Increase Contrast (6.4), and the disabled look when Share…
/// is dimmed in place.
struct ViewerActionButtonStyle: ButtonStyle {
    /// The symbol in the round button.
    let systemImage: String

    /// Whether night mode is on.
    @Environment(\.isNightMode) private var isNightMode

    /// Whether Increase Contrast is on.
    @Environment(\.colorSchemeContrast) private var contrast

    /// Whether the button is drawn with the enabled look (``NopeDrawnEnabled``).
    @NopeDrawnEnabled private var isDrawnEnabled

    /// Creates the style.
    ///
    /// - Parameter systemImage: The symbol in the round button.
    init(systemImage: String) {
        self.systemImage = systemImage
    }

    /// The round button and the name under it.
    ///
    /// - Parameter configuration: The button's name and press state.
    func makeBody(configuration: Configuration) -> some View {
        let appearance = NopeControlAppearance.resolve(
            isSelected: false, idleFill: .control, isEnabled: isDrawnEnabled, isNightMode: isNightMode,
            increaseContrast: contrast == .increased)
        VStack(spacing: NopeSpace.xxs) {
            Image(systemName: systemImage)
                .font(.body.weight(.semibold))
                .foregroundStyle(appearance.label)
                .frame(width: NopeSize.iconButton, height: NopeSize.iconButton)
                .modifier(NopeControlBackground(appearance: appearance, shape: Circle()))
                .accessibilityHidden(true)
            configuration.label
                .font(NopeFont.tileName)
                .foregroundStyle(appearance.label)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, minHeight: NopeSize.minTarget)
        .contentShape(.rect)
        .modifier(NopePressEffect(isPressed: configuration.isPressed))
    }
}

/// Lays out the action bar's cells side by side at one width: the widest cell's one-line width,
/// at least ``minimumCellWidth`` (96 points at the default size), and no wider than an equal
/// share of the width offered, where a name wraps onto a second line instead
/// (docs/design/release-1.1-final.md, 6.2, "Row"). The cells widen with the text, so every name
/// shows in full.
struct ViewerActionCells: Layout {
    /// The narrowest a cell is, in points.
    let minimumCellWidth: CGFloat

    /// The space between cells, in points.
    let spacing: CGFloat

    /// Creates the layout.
    ///
    /// - Parameters:
    ///   - minimumCellWidth: The narrowest a cell is, in points.
    ///   - spacing: The space between cells, in points.
    init(minimumCellWidth: CGFloat, spacing: CGFloat) {
        self.minimumCellWidth = minimumCellWidth
        self.spacing = spacing
    }

    /// The width of each cell for a width offered.
    ///
    /// - Parameters:
    ///   - idealWidths: Each cell's one-line width, in points.
    ///   - offered: The width offered, in points, or `nil` for any.
    ///   - minimum: The narrowest a cell is, in points.
    ///   - spacing: The space between cells, in points.
    /// - Returns: The cells' width, in points; zero without cells.
    static func cellWidth(idealWidths: [CGFloat], offered: CGFloat?, minimum: CGFloat, spacing: CGFloat) -> CGFloat {
        guard !idealWidths.isEmpty else { return 0 }
        let wanted = max(minimum, idealWidths.max() ?? 0)
        guard let offered, offered.isFinite else { return wanted }
        let count = CGFloat(idealWidths.count)
        let share = max(0, (offered - spacing * (count - 1)) / count)
        return min(wanted, share)
    }

    /// The cells' width for a proposal.
    ///
    /// - Parameters:
    ///   - offered: The width offered, or `nil`.
    ///   - subviews: The cells.
    private func cellWidth(offered: CGFloat?, subviews: Subviews) -> CGFloat {
        Self.cellWidth(
            idealWidths: subviews.map { $0.sizeThatFits(.unspecified).width }, offered: offered, minimum: minimumCellWidth,
            spacing: spacing)
    }

    /// The row's size: the cells at their width and the tallest cell's height.
    ///
    /// - Parameters:
    ///   - proposal: The proposed size.
    ///   - subviews: The cells.
    ///   - cache: Unused.
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard !subviews.isEmpty else { return .zero }
        let width = cellWidth(offered: proposal.width, subviews: subviews)
        let height = subviews.map { $0.sizeThatFits(ProposedViewSize(width: width, height: nil)).height }.max() ?? 0
        let count = CGFloat(subviews.count)
        return CGSize(width: width * count + spacing * (count - 1), height: height)
    }

    /// Places the cells from the leading edge, their tops on one line, so the round buttons line
    /// up when one name takes more lines than the other. VoiceOver reads cells of one row by
    /// their position: centered, a taller cell started higher and was read first.
    ///
    /// - Parameters:
    ///   - bounds: The row's frame.
    ///   - proposal: The proposed size.
    ///   - subviews: The cells.
    ///   - cache: Unused.
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let width = cellWidth(offered: bounds.width, subviews: subviews)
        for (index, subview) in subviews.enumerated() {
            let x = bounds.minX + CGFloat(index) * (width + spacing) + width / 2
            subview.place(
                at: CGPoint(x: x, y: bounds.minY), anchor: .top, proposal: ProposedViewSize(width: width, height: nil))
        }
    }
}

/// The facts block and the actions: Share…, Open in Photos and Close (`ViewerActions`,
/// docs/design/release-1.1-final.md, 6.1 and 6.2). Open in Photos is left out where the app can't
/// open Photos, and Share… where it can't share (the Lock Screen camera). Notes about the photo
/// are drawn in the photo area, never here.
///
/// Close has Last Photo's frame on the camera where it is known (issue #143, decision 93 (a);
/// ``ViewerClosePlacement``): leading in the action bar of the row, at Last Photo's height under
/// the column's group. Close never moves for the other actions.
///
/// VoiceOver reads the facts, Share…, Open in Photos, then Close (6.4).
struct ViewerActions: View {
    /// Share… for the photo shown.
    struct Share {
        /// The share session.
        let session: ShareSession
        /// Whether the app holds the photo's files.
        let isAvailable: Bool
        /// Whether the photo is on an external drive.
        let isOnDrive: Bool
        /// Starts the share.
        let begin: () -> Void

        /// Creates the value.
        ///
        /// - Parameters:
        ///   - session: The share session.
        ///   - isAvailable: Whether the app holds the photo's files.
        ///   - isOnDrive: Whether the photo is on an external drive.
        ///   - begin: Starts the share.
        init(session: ShareSession, isAvailable: Bool, isOnDrive: Bool, begin: @escaping () -> Void) {
            self.session = session
            self.isAvailable = isAvailable
            self.isOnDrive = isOnDrive
            self.begin = begin
        }
    }

    /// The viewer's arrangements (6.2).
    enum Arrangement {
        /// The facts row and the action bar under the photo (iPhone upright).
        case row
        /// The facts, the actions and Close as one group in the trailing column.
        case column
        /// Full-width rows under the photo (accessibility text sizes).
        case scrolling
    }

    /// The space between the column's facts, actions and Close, in points (6.2, "Column": "20
    /// points apart"; no token holds 20).
    static let columnSpacing: CGFloat = 20

    /// The space above Close, in points, in a column too short for the full group (iPhone
    /// sideways), where the facts and the actions are ``NopeSize/targetGap`` (8) apart, the least
    /// the design allows between targets (6.4).
    static let compactColumnSpacing: CGFloat = NopeSpace.s

    /// The narrowest cell of the action bar, in points, at every size (6.2, "Row": "96 points at
    /// the default size; the cells widen with the text").
    static let rowCellMinimumWidth: CGFloat = 96

    /// Where the actions are drawn.
    let arrangement: Arrangement

    /// The photo shown, for the facts block, or `nil` to leave the block out.
    let photo: SessionPhoto?

    /// The session's photos, oldest first, for the facts' position.
    let photos: [SessionPhoto]

    /// Opens Photos, or `nil`.
    let openPhoto: (() -> Void)?

    /// Share… for the photo shown, or `nil` to leave it out.
    let share: Share?

    /// Where Close goes, from Last Photo's frame, or `nil` for the viewer's own places.
    let closePlacement: ViewerClosePlacement?

    /// VoiceOver focus on the facts block, which the viewer sets when Photo Details closes on
    /// iPad (issue #140), or `nil`.
    let detailsFocus: AccessibilityFocusState<Bool>.Binding?

    /// Opens Photo Details for the photo shown.
    let showDetails: () -> Void

    /// Closes the viewer.
    let close: () -> Void

    /// Creates the actions.
    ///
    /// - Parameters:
    ///   - arrangement: Where the actions are drawn.
    ///   - photo: The photo shown, or `nil` to leave the facts block out.
    ///   - photos: The session's photos, oldest first. Defaults to none.
    ///   - openPhoto: Opens Photos, or `nil` to leave Open in Photos out.
    ///   - share: Share… for the photo shown, or `nil` to leave it out.
    ///   - closePlacement: Where Close goes, or `nil` for the viewer's own places.
    ///   - detailsFocus: VoiceOver focus on the facts block, or `nil` when nothing sets it.
    ///   - showDetails: Opens Photo Details for the photo shown.
    ///   - close: Closes the viewer.
    init(
        arrangement: Arrangement, photo: SessionPhoto?, photos: [SessionPhoto] = [], openPhoto: (() -> Void)?,
        share: Share? = nil, closePlacement: ViewerClosePlacement? = nil,
        detailsFocus: AccessibilityFocusState<Bool>.Binding? = nil, showDetails: @escaping () -> Void,
        close: @escaping () -> Void
    ) {
        self.arrangement = arrangement
        self.photo = photo
        self.photos = photos
        self.openPhoto = openPhoto
        self.share = share
        self.closePlacement = closePlacement
        self.detailsFocus = detailsFocus
        self.showDetails = showDetails
        self.close = close
    }

    /// The facts and the actions in their arrangement.
    ///
    /// One accessibility container, read in the order drawn except where the layout draws Close
    /// before the actions: there the facts (3), then Share… and Open in Photos in a container of
    /// their own (2), then Close (1). Inside that container Share… (2) comes before Open in
    /// Photos (1.5); on iOS 26.5, where the priorities don't hold in the iPhone row, the row's
    /// order of declaration gives the same order (``ViewerActionCells`` keeps their tops on one
    /// line).
    var body: some View {
        Group {
            switch arrangement {
            case .row: row
            case .column: column
            case .scrolling: scrolling
            }
        }
        .accessibilityElement(children: .contain)
    }

    /// The facts block in the arrangement, when there is a photo.
    ///
    /// - Parameter isCompact: Whether the column's lines are compact.
    @ViewBuilder private func facts(isCompact: Bool = false) -> some View {
        if let photo {
            ViewerFacts(
                photo: photo, photos: photos, arrangement: arrangement, isCompact: isCompact, detailsFocus: detailsFocus,
                showDetails: showDetails)
                .accessibilitySortPriority(3)
        }
    }

    /// The facts row, then the action bar in the shutter row's place: Close leading where Last
    /// Photo is, Share… and Open in Photos trailing in cells of one width, always one row.
    private var row: some View {
        let leading: CGFloat
        let rowHeight: CGFloat?
        let reach: CGFloat
        if case .stacked(let inset, let height, let below) = closePlacement {
            leading = inset
            rowHeight = height
            reach = below
        } else {
            leading = NopeSpace.xl
            rowHeight = nil
            reach = 0
        }
        return VStack(spacing: 0) {
            facts()
            // Close keeps Last Photo's height above the bottom edge whatever the cells need: when
            // their names take more lines than the bar holds, the bar grows upward and Close
            // doesn't move.
            //
            // The cells are declared before Close and drawn in two layers, so VoiceOver reads
            // Share… and Open in Photos before Close (design 6.4) by the order of the views: on
            // iOS 26.5 the sort priorities alone left Close first in the tree (iPhone 17 Pro
            // Simulator), as they never did on iOS 27.2. The cells' layer keeps Close's width and
            // the gap clear at its leading edge, so the two lay out as a row of Close, the gap
            // and the cells did.
            ZStack(alignment: rowHeight == nil ? .center : .bottom) {
                HStack(spacing: 0) {
                    Spacer(minLength: 0)
                    ViewerActionCells(minimumCellWidth: Self.rowCellMinimumWidth, spacing: NopeSize.targetGap) {
                        shareButton
                            .accessibilitySortPriority(2)
                        openButton
                            .accessibilitySortPriority(1.5)
                    }
                    .frame(minHeight: rowHeight)
                    .accessibilityElement(children: .contain)
                    .accessibilitySortPriority(2)
                }
                .padding(.leading, placesClose ? NopeSize.thumbnail + NopeSpace.m : 0)
                if placesClose {
                    HStack(spacing: 0) {
                        closeButton
                            .frame(height: rowHeight)
                        Spacer(minLength: 0)
                    }
                }
            }
            .accessibilityElement(children: .contain)
            .padding(.leading, leading)
            .padding(.trailing, NopeSpace.xl)
            .frame(minHeight: rowHeight ?? NopeSize.shutterRowMin)
        }
        // Into the Home indicator's inset, as far as the camera's shutter row needs it.
        .padding(.bottom, -reach)
    }

    /// The column: the facts and the actions above Close, Close at Last Photo's height where it
    /// is known, otherwise the group centered. Nothing is placed above the group.
    @ViewBuilder private var column: some View {
        if case .column(let width, let closeTop) = closePlacement {
            // The group above Close, ending a gap above it; compact in a short column (iPhone
            // sideways), and if even that doesn't fit (a large text size, a long translation) the
            // compact group scrolls in the space above Close (design 6.2: "the facts and actions
            // scroll and Close stays"). The block ends at Close's lower edge, so Close keeps Last
            // Photo's frame in every arrangement and never scrolls. The scroll view opens at its
            // top, so the facts (the Processed mark, the formats, the signing status) are in view
            // first; Close is last in each arrangement, so it is read last.
            ViewThatFits(in: .vertical) {
                VStack(spacing: Self.columnSpacing) {
                    columnGroup(isCompact: false)
                    closeButton
                }
                VStack(spacing: Self.compactColumnSpacing) {
                    columnGroup(isCompact: true)
                    closeButton
                }
                VStack(spacing: Self.compactColumnSpacing) {
                    // The tree lists the scroll view after Close unless the scroll view is in a
                    // container of its own and Close's priority is below it (measured with
                    // testViewerColumnLayout: a priority on the scroll view alone left Close first).
                    VStack(spacing: 0) {
                        ScrollView {
                            columnGroup(isCompact: true)
                        }
                        .scrollBounceBehavior(.basedOnSize)
                        .scrollIndicators(.hidden)
                        .accessibilityIdentifier("viewer.column.scroll")
                    }
                    .accessibilityElement(children: .contain)
                    // Read before Close, which is outside the scroll view.
                    .accessibilitySortPriority(2)
                    closeButton
                        .accessibilitySortPriority(-1)
                }
                .accessibilityElement(children: .contain)
            }
            .frame(height: closeTop + NopeSize.thumbnail, alignment: .bottom)
            .frame(width: width)
            .frame(maxHeight: .infinity, alignment: .top)
        } else {
            VStack(spacing: Self.columnSpacing) {
                columnGroup(isCompact: false)
                if placesClose { closeButton }
            }
            .frame(width: NopeSize.column)
            .frame(maxHeight: .infinity)
        }
    }

    /// The facts, Share… and Open in Photos of the column, 20 points apart; compact, 8 apart
    /// with the facts' compact lines.
    ///
    /// - Parameter isCompact: Whether the group is compact.
    private func columnGroup(isCompact: Bool) -> some View {
        VStack(spacing: isCompact ? NopeSize.targetGap : Self.columnSpacing) {
            facts(isCompact: isCompact)
            shareButton
            openButton
        }
        .padding(.horizontal, NopeSpace.xs)
        // Read before Close, also where the group scrolls.
        .accessibilityElement(children: .contain)
        .accessibilitySortPriority(2)
    }

    /// The scrolling rows: the facts as a Photo Details row, one full-width button for Share…
    /// and one for Open in Photos, then Close.
    private var scrolling: some View {
        VStack(spacing: NopeSize.targetGap) {
            facts()
            if let share {
                ShareButton(session: share.session, isAvailable: share.isAvailable, isOnDrive: share.isOnDrive, begin: share.begin) {
                    ShareText.share
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .buttonStyle(NopeCapsuleStyle(size: NopeSize.capsuleLarge))
            }
            if let openPhoto {
                rowButton(PhotoViewerText.openInPhotos, action: openPhoto)
            }
            rowButton(PhotoViewerText.close, action: close)
        }
    }

    /// Share… as a round button with its name, when it is offered.
    @ViewBuilder private var shareButton: some View {
        if let share {
            ShareButton(session: share.session, isAvailable: share.isAvailable, isOnDrive: share.isOnDrive, begin: share.begin) { ShareText.share }
                .buttonStyle(ViewerActionButtonStyle(systemImage: "square.and.arrow.up"))
        }
    }

    /// Open in Photos as a round button with its name, when it is offered.
    @ViewBuilder private var openButton: some View {
        if let openPhoto {
            Button(action: openPhoto) { PhotoViewerText.openInPhotos }
                .buttonStyle(ViewerActionButtonStyle(systemImage: "photo"))
        }
    }

    /// Whether the arrangement holds Close: not where it stands alone in the strip beside the safe
    /// area (``ViewerClosePlacement/strip(top:edgeInset:)``), where the viewer draws it.
    private var placesClose: Bool {
        if case .strip = closePlacement { return false }
        return true
    }

    /// Close (``ViewerCloseButton``), read after the facts and the actions.
    private var closeButton: some View {
        ViewerCloseButton(close: close)
            .accessibilitySortPriority(1)
    }

    /// A full-width row, read in the order drawn.
    ///
    /// - Parameters:
    ///   - title: The name.
    ///   - action: What it does.
    private func rowButton(_ title: Text, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            title
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .buttonStyle(NopeCapsuleStyle(size: NopeSize.capsuleLarge))
    }
}

/// The drags the UI tests simulate in the Last Photo viewer, set only by the app's Debug builds
/// (`-NopeSimulatedZoomDuringDrag`, `-NopeSimulatedDragCancel`; issue #196). XCTest can't put a
/// second finger down during a drag, nor make the system take a touch away, so these do what
/// those do once a swipe down has traveled far enough. They simulate a condition; they turn no
/// feature on or off.
public struct ViewerDragSimulation: Equatable, Sendable {
    /// The downward travel, in points, at which the photo zooms to its limit, as a pinch with a
    /// second finger does; `nil` for none.
    public let zoomAfter: CGFloat?

    /// The downward travel, in points, at which the swipe down is turned off until the finger
    /// lifts, as when the system takes the touch; `nil` for none.
    public let cancelAfter: CGFloat?

    /// Creates a simulation.
    ///
    /// - Parameters:
    ///   - zoomAfter: The travel, in points, at which the photo zooms in, or `nil`.
    ///   - cancelAfter: The travel, in points, at which the swipe down is turned off, or `nil`.
    public init(zoomAfter: CGFloat?, cancelAfter: CGFloat?) {
        self.zoomAfter = zoomAfter
        self.cancelAfter = cancelAfter
    }
}

extension EnvironmentValues {
    /// The drags the UI tests simulate in the Last Photo viewer, or `nil` (the default, and
    /// always in release builds).
    @Entry public var viewerDragSimulation: ViewerDragSimulation?

    /// Where the unit tests record the frames of the viewer's parts, or `nil` (the default, and
    /// always in the app).
    @Entry var viewerFrameProbe: ViewerFrameProbe?
}

/// The frames of some of the viewer's parts, in the window's coordinates, for the unit tests,
/// which can't read the accessibility tree of a hosted view (`PhotoViewerTests`).
@MainActor
final class ViewerFrameProbe {
    /// The last frame of each part shown, by name: `photo` and `note.photoEdge`.
    private(set) var frames: [String: CGRect] = [:]

    /// Creates a probe with no frames recorded.
    init() {}

    /// Records a part's frame.
    ///
    /// - Parameters:
    ///   - name: The part's name.
    ///   - frame: Its frame.
    func record(_ name: String, _ frame: CGRect) {
        frames[name] = frame
    }
}

/// Reports a view's frame to ``EnvironmentValues/viewerFrameProbe`` when a test sets one.
private struct ViewerFrameReport: ViewModifier {
    /// The part's name.
    let name: String

    /// The probe, or `nil`.
    @Environment(\.viewerFrameProbe) private var probe

    func body(content: Content) -> some View {
        if let probe {
            content.onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { probe.record(name, $0) }
        } else {
            content
        }
    }
}

extension View {
    /// Reports the view's frame to ``EnvironmentValues/viewerFrameProbe`` when a test sets one.
    ///
    /// - Parameter name: The part's name.
    fileprivate func reportsViewerFrame(_ name: String) -> some View {
        modifier(ViewerFrameReport(name: name))
    }
}
