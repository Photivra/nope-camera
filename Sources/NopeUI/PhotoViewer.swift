import NopeCore
import SwiftUI

// The Last Photo viewer (docs/design/BUILD-SPEC.md, 3.14; docs/design/viewer.html;
// docs/design/ACCESSIBILITY.md, "Last Photo viewer"): a tap on Last Photo shows this session's
// photos full screen inside the app, with Photo Details and Open in Photos.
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
        FormatChip.names(of: photo.formats)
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
        if let magnification = lens.magnification {
            return magnification.formatted(.number.precision(.fractionLength(0...1))) + "×"
        }
        return LensName.string(for: lens.kind)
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
        let position = Self.position(of: photo.id, in: photos).flatMap { positionText(number: $0.number, count: $0.count) }
        return [position, lensLabel(photo.lens), time(photo.takenAt)].compactMap { $0 }.joined(separator: " · ")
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

    /// The photo's VoiceOver label (``label(of:in:)``), followed for a bracket's frame by its
    /// chip's words: "Photo 6 of 7. Exposure bracket, frame 2 of 3, 0 EV." (docs/design/BRACKETING.md,
    /// section 4, "Viewer chip").
    ///
    /// - Parameters:
    ///   - photo: The photo shown, or `nil`.
    ///   - photos: The session's photos, oldest first.
    /// - Returns: The label.
    static func spokenLabel(of photo: SessionPhoto?, in photos: [SessionPhoto]) -> String {
        let label = label(of: photo?.id, in: photos)
        guard let place = photo?.photo.bracket else { return label }
        return label + ". " + BracketText.chipSpoken(place)
    }

    /// The photo's VoiceOver label: "Photo", or "Photo 3 of 5" with more than one photo.
    ///
    /// - Parameters:
    ///   - id: The photo shown.
    ///   - photos: The session's photos, oldest first.
    /// - Returns: The label.
    static func label(of id: Int?, in photos: [SessionPhoto]) -> String {
        if let position = position(of: id, in: photos), position.count > 1 {
            return String(
                localized: "Viewer: photo position", defaultValue: "Photo \(position.number) of \(position.count)",
                bundle: .module,
                comment: "VoiceOver label of the photo in the Last Photo viewer when there are several: its position among the photos taken since the app opened, such as Photo 3 of 5.")
        }
        return String(
            localized: "Viewer: photo", defaultValue: "Photo", bundle: .module,
            comment: "VoiceOver and Voice Control name of the photo in the Last Photo viewer when there is one photo.")
    }

    /// The photo's VoiceOver value: the formats, the save sentence, the lens and the time, then,
    /// while zoomed, that it is zoomed and is a preview; for a photo without a preview, the
    /// fallback's title and sentence (docs/design/ACCESSIBILITY.md, "Last Photo viewer",
    /// VoiceOver).
    ///
    /// - Parameters:
    ///   - photo: The photo shown.
    ///   - isZoomed: Whether it is zoomed in.
    ///   - makesPreviews: Whether this process makes previews (`SessionPhotos.makesPreviews`):
    ///     `false` in the Lock Screen camera, which makes none.
    /// - Returns: The value, sentences joined with spaces.
    static func spokenValue(of photo: SessionPhoto, isZoomed: Bool, makesPreviews: Bool = true) -> String {
        let formats = photo.photo.formats.map { FormatChip.names(of: [$0]) }.formatted(.list(type: .and))
        var sentences = [String]()
        if photo.photo.isProcessedFallback {
            sentences.append(PhotoViewerText.processedSpoken + ", " + formats + ".")
        } else {
            sentences.append(formats + ".")
        }
        sentences.append(CaptureMessages.message(forSaved: [photo.photo]))
        if let lens = photo.lens { sentences.append(LensName.string(for: lens.kind) + ".") }
        sentences.append(time(photo.takenAt) + ".")
        if photo.preview == nil {
            let released = photo.previewWasReleased
            sentences.append(PhotoViewerText.noPreviewTitle(makesPreviews: makesPreviews, wasReleased: released) + ".")
            sentences.append(PhotoViewerText.noPreviewSentence(makesPreviews: makesPreviews, wasReleased: released))
        } else if isZoomed {
            sentences.append(PhotoViewerText.zoomedIn)
            if photo.previewIsSmallerThanPhoto { sentences.append(PhotoViewerText.previewHint) }
        }
        return sentences.joined(separator: " ")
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

    /// The photo shown: the one chosen while the session still holds it, otherwise the newest.
    ///
    /// A long series can push the chosen photo past the session's limit of
    /// `SessionPhotos.maximumCount` records (issue #102). The viewer then shows the newest
    /// photo, and the chosen identifier must follow, or that page gets no zoom.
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

    /// "New Photo".
    static var newPhoto: Text {
        Text("New Photo", bundle: .module, comment: "Button in the Last Photo viewer that goes to a photo taken while the viewer was open, for example from Apple Watch or Siri.")
    }

    /// "Photo Not Saved".
    static var photoNotSaved: Text {
        Text("Photo Not Saved", bundle: .module, comment: "Warning chip in the Last Photo viewer when a photo taken while the viewer was open couldn't be saved. Tapping it closes the viewer, where the camera says what went wrong.")
    }

    /// "Signed".
    static var signed: Text {
        Text("Signed", tableName: "Honesty", bundle: .module, comment: "Status in the Last Photo viewer, with a seal: every file of the photo shown has a Content Credentials signature. A short form of \"Saved and signed.\". Must not claim more than the English. Honesty wording: a fluent speaker must review every translation before release.")
    }

    /// "Not signed".
    static var notSigned: Text {
        Text(
            String(
                localized: "Viewer status: Not signed", defaultValue: "Not signed", table: "Honesty", bundle: .module,
                comment: "Status in the Last Photo viewer: the photo shown has no Content Credentials signature, either because signing is off in Settings or because it failed (then with a warning triangle). Not the title-case warning chip \"Not Signed\", which has its own key. Honesty wording: never imply the photo is signed."))
    }

    /// "A screen-size preview, not the full photo."
    static var previewHint: String {
        String(
            localized: "A screen-size preview, not the full photo.", table: "Honesty", bundle: .module,
            comment: "Hint in the Last Photo viewer while the photo is zoomed in: what is shown is a screen-size preview held in memory, not the saved file. Honesty wording: must not claim more than the English. Draft for the Honesty review.")
    }

    /// "Preview Not Kept".
    static var previewNotKeptTitle: String {
        String(
            localized: "Preview Not Kept", table: "Honesty", bundle: .module,
            comment: "Title in the Last Photo viewer when the preview of the photo shown was released from memory, so only its small thumbnail is left. Honesty wording. Draft for the Honesty review.")
    }

    /// "nope. keeps previews in memory only and has released this one. The photo is saved in
    /// Photos."
    static var previewNotKeptSentence: String {
        String(
            localized: "Photivra Nope Camera keeps previews in memory only and has released this one. The photo is saved in Photos.",
            table: "Honesty", bundle: .module,
            comment: "Sentence under Preview Not Kept in the Last Photo viewer. Photos is the system photo library app. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Honesty wording: must not claim more than the English. Draft for the Honesty review.")
    }

    /// "No Preview", the title in the Lock Screen camera's viewer, which makes no previews, and
    /// in the app's viewer for a photo whose preview couldn't be made.
    static var noPreviewTitle: String {
        String(
            localized: "No Preview", table: "Honesty", bundle: .module,
            comment: "Title in the Last Photo viewer when the photo shown has no preview, so only its small thumbnail is shown: in the camera opened from the Lock Screen, which makes no previews, or when the app couldn't make one. Honesty wording: must not claim more than the English. Draft for the Honesty review.")
    }

    /// "Photivra Nope Camera couldn't make a preview of this photo. The photo is saved in Photos."
    static var previewNotMadeSentence: String {
        String(
            localized: "Photivra Nope Camera couldn't make a preview of this photo. The photo is saved in Photos.",
            table: "Honesty", bundle: .module,
            comment: "Sentence under No Preview in the Last Photo viewer when the app couldn't make a screen-size preview of the saved photo (the file couldn't be read for one), so only its small thumbnail is shown. Photos is the system photo library app. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Honesty wording: must not claim more than the English. Draft for the Honesty review.")
    }

    /// "On the Lock Screen, Photivra Nope Camera doesn't make previews. The photo is saved in Photos."
    static var lockScreenNoPreviewSentence: String {
        String(
            localized: "On the Lock Screen, Photivra Nope Camera doesn't make previews. The photo is saved in Photos.",
            table: "Honesty", bundle: .module,
            comment: "Sentence under No Preview in the Last Photo viewer of the camera opened from the Lock Screen, which makes no previews. Lock Screen is the system's name for it; Photos is the system photo library app. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Honesty wording: must not claim more than the English. Draft for the Honesty review.")
    }

    /// The title for a photo without a preview: ``previewNotKeptTitle`` where previews are made
    /// and this one was released, ``noPreviewTitle`` where none are made or this one couldn't be.
    ///
    /// - Parameters:
    ///   - makesPreviews: Whether this process makes previews.
    ///   - wasReleased: Whether this photo's preview was made and released
    ///     (`SessionPhoto.previewWasReleased`).
    static func noPreviewTitle(makesPreviews: Bool, wasReleased: Bool) -> String {
        makesPreviews && wasReleased ? previewNotKeptTitle : noPreviewTitle
    }

    /// The sentence for a photo without a preview: ``lockScreenNoPreviewSentence`` where none
    /// are made, ``previewNotKeptSentence`` where this one was released, and
    /// ``previewNotMadeSentence`` where it couldn't be made.
    ///
    /// - Parameters:
    ///   - makesPreviews: Whether this process makes previews.
    ///   - wasReleased: Whether this photo's preview was made and released.
    static func noPreviewSentence(makesPreviews: Bool, wasReleased: Bool) -> String {
        guard makesPreviews else { return lockScreenNoPreviewSentence }
        return wasReleased ? previewNotKeptSentence : previewNotMadeSentence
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
                        ScreenAppearance.camera.colorScheme(isNightMode: false, system: nil, theme: NopeThemeState.drawn.theme)
                            ?? .dark)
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

/// The Last Photo viewer: this session's photos, one page each, oldest first, opening on the
/// newest, with the status, the caption, Close, Photo Details and Open in Photos.
///
/// It chooses its arrangement with the camera's rule (``CameraLayout/arrangement(for:isAccessibilitySize:isRegularSize:)``):
/// stacked on an iPhone in portrait, the trailing column in wider windows, and full-width rows at
/// accessibility text sizes. It holds the page shown, whether the controls are hidden, and the
/// newest photo seen, for New Photo.
struct PhotoViewerScreen: View {
    /// The camera model, whose session photos are shown.
    let model: CameraModel

    /// Opens Photos, or `nil` in the Lock Screen camera.
    let openPhoto: (() -> Void)?

    /// Last Photo's frame on the camera, in the window's coordinates, where Close goes (issue
    /// #143); its frame is `nil` before it is known.
    let lastPhotoFrame: LastPhotoFrameHolder

    /// Whether "Photos couldn't be opened." shows above the actions (issue #148).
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

    /// The heights of the facts and the rows in the scrolling arrangement.
    @State private var scrollingRowsHeight: CGFloat = 0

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

    /// Whether VoiceOver focus is on the Photo Not Saved chip.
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
            lastPhoto: lastPhoto, in: frameInWindow, layout: layout, isRightToLeft: layoutDirection == .rightToLeft)
    }

    /// How far a swipe down moves the viewer now (``PhotoViewerFacts/dismissOffset(translation:isZoomed:layout:reduceMotion:)``),
    /// or the offset kept while a release closes it.
    private var dismissOffset: CGFloat {
        closingOffset
            ?? PhotoViewerFacts.dismissOffset(
                translation: dragTranslation, isZoomed: zoom.isZoomed, layout: layout, reduceMotion: reduceMotion)
    }

    /// Share… for the photo shown, or `nil` where the app can't share (the Lock Screen camera).
    private var share: PhotoViewerActions.Share? {
        guard model.canShare else { return nil }
        let id = shown?.id
        return PhotoViewerActions.Share(session: shareSession, isAvailable: id.map(model.canShare) ?? false) {
            if let id { shareSession.begin(id) }
        }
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
                case .stacked: stacked
                case .column: column
                case .scrolling: scrolling
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .sheet(
                isPresented: Binding(get: { shareSession.showsSheet }, set: { _ in }),
                onDismiss: shareSession.sheetDidDismiss
            ) {
                // The step and the summary are sheets of the size Photo Details uses (issue #132).
                ShareFlowSheet(session: shareSession)
                    .nightModeStyle(isNightMode)
                    .persistentSystemOverlays(isNightMode ? .hidden : .automatic)
                    .presentationBackground(NopeColor.pageStyle)
                    .presentationSizing(.page)
                    .presentationDetents([.large])
            }
            .opacity(isVisible ? 1 : 0)
            .scaleEffect(reduceMotion || isVisible ? 1 : Self.openingScale)
            .offset(y: dismissOffset)
        }
        // The window's size, whatever the content does: a zoomed or dragged photo made the
        // stack measure wider than the window, which read as a resize and reset the zoom.
        .containerRelativeFrame([.horizontal, .vertical])
        .accessibilityElement(children: .contain)
        .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frameInWindow = $0 }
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
            if let shown {
                // A bracket's frame opens on that frame, with the Photo row stepping through
                // the bracket's frames (docs/design/BRACKETING.md, section 4, figure
                // `bracket-details`); any other photo is shown alone.
                let frames = PhotoViewerFacts.bracketFrames(of: shown, in: photos)
                PhotoDetailsSheet(
                    photos: frames.map(\.photo), openPhoto: openPhoto, session: frames,
                    selection: frames.firstIndex { $0.id == shown.id } ?? 0)
                    .nightModeStyle(isNightMode)
                    .persistentSystemOverlays(isNightMode ? .hidden : .automatic)
                    .presentationBackground(NopeColor.pageStyle)
                    .presentationSizing(.page)
                    .presentationDetents([.large])
            }
        }
    }

    // MARK: - Arrangements

    /// Status line, photo, caption and actions (iPhone in portrait). The status line and the
    /// caption are inside the photo's accessibility element: their words are its value.
    private var stacked: some View {
        VStack(spacing: 0) {
            photoElement(topInset: topFactsHeight, bottomInset: bottomFactsHeight) {
                VStack(spacing: 0) {
                    PhotoViewerStatus(photo: shown?.photo, isOnPicture: false)
                        .frame(maxWidth: .infinity, minHeight: NopeSize.statusRow)
                        .padding(.horizontal, NopeSpace.m)
                        .controlsVisibility(showsControls)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { topFactsHeight = $0 }
                    pager
                    PhotoViewerCaption(text: shown.map { PhotoViewerFacts.caption(of: $0, in: photos) } ?? "", isOnPicture: false)
                        .frame(maxWidth: .infinity, minHeight: NopeSize.statusRow)
                        .controlsVisibility(showsControls)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { bottomFactsHeight = $0 }
                }
            }
            PhotoViewerActions(
                arrangement: .stacked, openPhoto: openPhoto, share: share, showsPhotosMessage: showsPhotosMessage,
                closePlacement: closePlacement, detailsFocus: $isDetailsFocused, showDetails: { showsDetails = true },
                close: closeAnimated
            )
            .controlsVisibility(showsControls)
        }
    }

    /// The photo beside a trailing column (iPad, the iPhone Duo's inner display, sideways), with
    /// the facts on its top edge on the backing.
    private var column: some View {
        HStack(spacing: 0) {
            photoElement(topInset: topFactsHeight, bottomInset: 0) {
                pager
                    .overlay(alignment: .top) {
                        HStack(alignment: .top, spacing: NopeSpace.xs) {
                            PhotoViewerStatus(photo: shown?.photo, isOnPicture: true)
                            Spacer(minLength: NopeSpace.xs)
                            if let shown {
                                PhotoViewerCaption(text: PhotoViewerFacts.caption(of: shown, in: photos), isOnPicture: true)
                            }
                        }
                        .padding(NopeSpace.xs)
                        .controlsVisibility(showsControls)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { topFactsHeight = $0 }
                    }
            }
            PhotoViewerActions(
                arrangement: .column, openPhoto: openPhoto, share: share, showsPhotosMessage: showsPhotosMessage,
                closePlacement: closePlacement, detailsFocus: $isDetailsFocused, showDetails: { showsDetails = true },
                close: closeAnimated
            )
            .controlsVisibility(showsControls)
        }
    }

    /// Facts as lines, the photo at least 280 points high, and full-width rows (accessibility
    /// text sizes). In a window too short for all of it, the rows scroll under the photo.
    private var scrolling: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: NopeSpace.xs) {
                photoElement(topInset: topFactsHeight, bottomInset: 0) {
                    VStack(alignment: .leading, spacing: NopeSpace.xs) {
                        VStack(alignment: .leading, spacing: NopeSpace.xxs) {
                            PhotoViewerStatus(photo: shown?.photo, isOnPicture: false, isStackedLines: true)
                            if let shown {
                                PhotoViewerCaption(text: PhotoViewerFacts.caption(of: shown, in: photos), isOnPicture: false)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, NopeSpace.m)
                        .controlsVisibility(showsControls)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { topFactsHeight = $0 }
                        pager
                            .frame(height: max(NopeSize.scrollingPicture, size.height - topFactsHeight - scrollingRowsHeight - 2 * NopeSpace.xs))
                    }
                }
                PhotoViewerActions(
                    arrangement: .scrolling, openPhoto: openPhoto, share: share, showsPhotosMessage: showsPhotosMessage,
                    detailsFocus: $isDetailsFocused, showDetails: { showsDetails = true }, close: closeAnimated)
                    .padding(.horizontal, NopeSpace.m)
                    .controlsVisibility(showsControls)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { scrollingRowsHeight = $0 }
            }
        }
        .scrollIndicators(.hidden)
        .scrollDisabled(zoom.isZoomed)
        .hardScrollEdges()
    }

    /// The height of the facts above the photo (the status line, or the facts' lines).
    @State private var topFactsHeight: CGFloat = 0

    /// The height of the caption below the photo (stacked arrangement).
    @State private var bottomFactsHeight: CGFloat = 0

    // MARK: - The photo

    /// The pages.
    private var pager: some View {
        PhotoViewerPager(
            // The scroll view reports no page while a drag it doesn't scroll is under way; that
            // isn't a page change, and mustn't reset the zoom.
            photos: photos, shownID: Binding(get: { shownID }, set: { id in if let id { shownID = id } }), pictures: pictures.mapValues(\.image), zoom: $zoom, maximumZoom: maximumZoom,
            pageSize: pageSize, makesPreviews: model.sessionPhotos.makesPreviews, toggleControls: toggleControls
        )
        .onGeometryChange(for: CGSize.self) { $0.size } action: { pageSize = $0 }
        // Not in the scrolling arrangement, where a vertical drag scrolls the rows. Turning it off
        // (a zoom, or the simulated cancel) ends the drag, and its state returns to zero.
        .simultaneousGesture(dismissDrag, isEnabled: !zoom.isZoomed && layout != .scrolling && !isDragTurnedOff)
        // Debug builds only, for the simulated cancel: the swipe down comes back when the finger
        // lifts, which this drag of its own sees.
        .simultaneousGesture(DragGesture(minimumDistance: 0).onEnded { _ in isDragTurnedOff = false }, isEnabled: isDragTurnedOff)
    }

    /// The photo's accessibility element around the pages and their facts, with the chip on the
    /// photo's top edge and the hint and New Photo on its lower edge.
    ///
    /// - Parameters:
    ///   - topInset: The height of the facts above the photo, or over its top edge.
    ///   - bottomInset: The height of the facts below the photo.
    ///   - content: The pages with their facts.
    private func photoElement(
        topInset: CGFloat, bottomInset: CGFloat, @ViewBuilder content: () -> some View
    ) -> some View {
        content()
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: PhotoViewerFacts.spokenLabel(of: shown, in: photos)))
            .accessibilityValue(
                Text(
                    verbatim: shown.map {
                        PhotoViewerFacts.spokenValue(
                            of: $0, isZoomed: zoom.isZoomed, makesPreviews: model.sessionPhotos.makesPreviews)
                    } ?? ""))
            .accessibilityAddTraits(.isImage)
            .accessibilityRemoveTraits(.isButton)
            .accessibilityInputLabels([Text(verbatim: PhotoViewerFacts.label(of: nil, in: []))])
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
            .accessibilitySortPriority(6)
            .accessibilityIdentifier("ViewerPhoto")
            .overlay(alignment: .top) {
                if showsFailure {
                    failureChip
                        .padding(.top, topInset + NopeSpace.xs)
                        .controlsVisibility(!isBesideDetails)
                }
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
                    if zoom.isZoomed, shown?.previewIsSmallerThanPhoto == true {
                        PhotoViewerHint()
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
                        .buttonStyle(NopeCapsuleStyle(isCompact: true, idleFill: .backing))
                        .accessibilitySortPriority(4)
                        .controlsVisibility(!isBesideDetails)
                    }
                }
                .padding(.bottom, bottomInset + NopeSpace.xs)
                .padding(.horizontal, NopeSpace.m)
            }
    }

    /// The chip that says a photo wasn't saved; it closes the viewer, where the banner waits.
    private var failureChip: some View {
        Button(action: closeAnimated) {
            HStack(spacing: NopeSpace.xxs) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .warningMark()
                    .accessibilityHidden(true)
                PhotoViewerText.photoNotSaved
            }
        }
        .buttonStyle(WarningChipStyle())
        .accessibilityLabel(PhotoViewerText.photoNotSaved)
        .accessibilityShowsLargeContentViewer()
        .accessibilityFocused($isFailureFocused)
        .accessibilitySortPriority(5)
    }

    /// The photo's accessibility actions.
    @ViewBuilder private var photoActions: some View {
        Button { showsDetails = true } label: { PhotoViewerText.photoDetails }
        if let share, share.isAvailable {
            Button(action: share.begin) { ShareText.share }
        }
        if let openPhoto {
            Button(action: openPhoto) { PhotoViewerText.openInPhotos }
        }
        if shown?.preview != nil {
            if zoom.scale < maximumZoom {
                Button { setZoom(maximumZoom) } label: { PhotoViewerText.zoomIn }
            }
            if zoom.isZoomed {
                Button { setZoom(1) } label: { PhotoViewerText.zoomOut }
            }
        }
        Button(action: toggleControls) {
            hidesControls ? PhotoViewerText.showControls : PhotoViewerText.hideControls
        }
    }

    /// Hidden buttons for the keyboard: Escape closes, the arrows page (BUILD-SPEC.md, 3.14).
    /// Key commands without priority yield to Full Keyboard Access (UIKit, `UIKeyCommand`).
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
        guard let preview = shown?.preview else { return }
        let fitted = PhotoViewerFacts.fittedSize(of: CGSize(width: preview.width, height: preview.height), in: pageSize)
        let center = CGPoint(x: pageSize.width / 2, y: pageSize.height / 2)
        withAnimation(reduceMotion ? nil : NopeMotion.panel) {
            zoom = zoom.zoomed(to: scale, around: center, page: pageSize, fitted: fitted, maximum: maximumZoom)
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
    ///   - toggleControls: Hides or shows the controls.
    init(
        photos: [SessionPhoto], shownID: Binding<Int?>, pictures: [Int: Image], zoom: Binding<PhotoViewerZoom>,
        maximumZoom: CGFloat, pageSize: CGSize, makesPreviews: Bool = true, toggleControls: @escaping () -> Void
    ) {
        self.photos = photos
        _shownID = shownID
        self.pictures = pictures
        _zoom = zoom
        self.maximumZoom = maximumZoom
        self.pageSize = pageSize
        self.makesPreviews = makesPreviews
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
                        maximumZoom: maximumZoom,
                        makesPreviews: makesPreviews, toggleControls: toggleControls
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
    ///   - toggleControls: Hides or shows the controls.
    init(
        photo: SessionPhoto, picture: Image?, zoom: Binding<PhotoViewerZoom>, maximumZoom: CGFloat,
        makesPreviews: Bool = true, toggleControls: @escaping () -> Void
    ) {
        self.photo = photo
        self.picture = picture
        _zoom = zoom
        self.maximumZoom = maximumZoom
        self.makesPreviews = makesPreviews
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
                    wasReleased: photo.previewWasReleased)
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
struct PhotoViewerFallback: View {
    /// The saved photo's thumbnail, or `nil` for a photo symbol.
    let thumbnail: PhotoThumbnail?

    /// Whether this process makes previews (`SessionPhotos.makesPreviews`).
    let makesPreviews: Bool

    /// Whether the photo's preview was made and released (`SessionPhoto.previewWasReleased`).
    let wasReleased: Bool

    /// Creates the fallback.
    ///
    /// - Parameters:
    ///   - thumbnail: The saved photo's thumbnail, or `nil`.
    ///   - makesPreviews: Whether this process makes previews: `false` in the Lock Screen
    ///     camera.
    ///   - wasReleased: Whether the photo's preview was made and released, rather than never
    ///     made.
    init(thumbnail: PhotoThumbnail?, makesPreviews: Bool = true, wasReleased: Bool = true) {
        self.thumbnail = thumbnail
        self.makesPreviews = makesPreviews
        self.wasReleased = wasReleased
    }

    /// The fallback.
    var body: some View {
        VStack(spacing: NopeSpace.m) {
            picture
            VStack(spacing: NopeSpace.xs) {
                Text(verbatim: PhotoViewerText.noPreviewTitle(makesPreviews: makesPreviews, wasReleased: wasReleased))
                    .font(.headline)
                    .foregroundStyle(NopeColor.label)
                Text(verbatim: PhotoViewerText.noPreviewSentence(makesPreviews: makesPreviews, wasReleased: wasReleased))
                    .font(.subheadline)
                    .foregroundStyle(CameraColor(NopeColor.labelSecondary))
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, NopeSpace.xl)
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
            Image(systemName: "photo")
                .font(.largeTitle)
                .foregroundStyle(NopeColor.label)
        }
    }
}

/// The status line of the photo shown (decision V11): the saved formats leading, with the amber
/// Processed marker for a lens without RAW; Signed with the teal seal, Not signed with the amber
/// triangle when signing failed, or Not signed in secondary text when signing is off, trailing.
/// Only facts read back from the saved photo. Its words are part of the photo's VoiceOver value,
/// so it isn't a separate element.
struct PhotoViewerStatus: View {
    /// The saved photo, or `nil` for none.
    let photo: SavedPhoto?

    /// Whether it is drawn over the picture, on the backing (column arrangement).
    let isOnPicture: Bool

    /// Whether the formats and the signature are lines one above the other (accessibility text
    /// sizes).
    let isStackedLines: Bool

    /// Whether Increase Contrast is on.
    @Environment(\.colorSchemeContrast) private var contrast

    /// Creates the status line.
    ///
    /// - Parameters:
    ///   - photo: The saved photo, or `nil`.
    ///   - isOnPicture: Whether it is drawn over the picture, on the backing.
    ///   - isStackedLines: Whether the facts are lines one above the other.
    init(photo: SavedPhoto?, isOnPicture: Bool, isStackedLines: Bool = false) {
        self.photo = photo
        self.isOnPicture = isOnPicture
        self.isStackedLines = isStackedLines
    }

    /// The status.
    var body: some View {
        if let photo {
            Group {
                if isStackedLines {
                    // Each line wraps in a narrow window at these sizes (issue #110).
                    VStack(alignment: .leading, spacing: NopeSpace.xxs) {
                        formats(of: photo, wraps: true)
                        signature(of: photo, wraps: true)
                    }
                } else if isOnPicture {
                    HStack(spacing: NopeSpace.s) {
                        formats(of: photo)
                        signature(of: photo)
                    }
                    .padding(.horizontal, NopeSpace.s)
                    .frame(minHeight: NopeSize.minTarget)
                    .nopeBackground(.backing, in: Capsule())
                    .overlay {
                        if contrast == .increased {
                            Capsule().strokeBorder(NopeColor.labelSecondary, lineWidth: NopeSize.outline)
                        }
                    }
                } else {
                    // Formats first; the line wraps onto two lines when both don't fit.
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: NopeSpace.s) {
                            formats(of: photo)
                            Spacer(minLength: NopeSpace.s)
                            signature(of: photo)
                        }
                        VStack(alignment: .leading, spacing: NopeSpace.xxs) {
                            formats(of: photo)
                            signature(of: photo)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            .font(NopeFont.status)
            .accessibilityHidden(true)
        }
    }

    /// "RAW + HEIF", or the triangle and "Processed · HEIF".
    ///
    /// - Parameters:
    ///   - photo: The saved photo.
    ///   - wraps: Whether the words wrap to the width offered (the stacked lines); otherwise
    ///     the line keeps its ideal width, which `ViewThatFits` measures.
    @ViewBuilder private func formats(of photo: SavedPhoto, wraps: Bool = false) -> some View {
        // Left-to-right marks keep "RAW + HEIF" in reading order in right-to-left layouts.
        let names = "\u{200E}" + PhotoViewerFacts.formatNames(of: photo) + "\u{200E}"
        HStack(alignment: .firstTextBaseline, spacing: NopeSpace.xxs) {
            if photo.isProcessedFallback {
                Image(systemName: "exclamationmark.triangle.fill")
                    .warningMark()
                    .accessibilityHidden(true)
                Text(verbatim: PhotoViewerText.processed + " · " + names)
            } else {
                Text(verbatim: names)
            }
        }
        .foregroundStyle(NopeColor.label)
        .fixedSize(horizontal: !wraps, vertical: true)
    }

    /// The signature: Signed, Not signed as a warning, or Not signed plain.
    ///
    /// - Parameters:
    ///   - photo: The saved photo.
    ///   - wraps: Whether the words wrap to the width offered (the stacked lines).
    @ViewBuilder private func signature(of photo: SavedPhoto, wraps: Bool = false) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: NopeSpace.xxs) {
            switch PhotoViewerFacts.signature(of: photo) {
            case .signed:
                Image(systemName: "checkmark.seal")
                    .foregroundStyle(CameraStyle.fact)
                    .accessibilityHidden(true)
                PhotoViewerText.signed
                    .foregroundStyle(NopeColor.label)
            case .failed:
                Image(systemName: "exclamationmark.triangle.fill")
                    .warningMark()
                    .accessibilityHidden(true)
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

/// The caption of the photo shown: the position, the lens and the time.
struct PhotoViewerCaption: View {
    /// The caption.
    let text: String

    /// Whether it is drawn over the picture, on the backing (column arrangement).
    let isOnPicture: Bool

    /// Creates the caption.
    ///
    /// - Parameters:
    ///   - text: The caption.
    ///   - isOnPicture: Whether it is drawn over the picture, on the backing.
    init(text: String, isOnPicture: Bool) {
        self.text = text
        self.isOnPicture = isOnPicture
    }

    /// The caption.
    var body: some View {
        Text(verbatim: text)
            .font(NopeFont.pill.monospacedDigit())
            .foregroundStyle(isOnPicture ? AnyShapeStyle(NopeColor.label) : AnyShapeStyle(CameraColor(NopeColor.labelSecondary)))
            .padding(.horizontal, isOnPicture ? NopeSpace.s : 0)
            .frame(minHeight: isOnPicture ? NopeSize.minTarget : nil)
            .background {
                if isOnPicture { Capsule().fill(.clear).nopeBackground(.backing, in: Capsule()) }
            }
            .accessibilityHidden(true)
    }
}

/// The preview hint on the photo's lower edge while it is zoomed in, in the look of the camera's
/// hints. Its words are part of the photo's VoiceOver value.
struct PhotoViewerHint: View {
    /// Creates the hint. It holds no state.
    init() {}

    /// The hint.
    var body: some View {
        Label {
            Text(verbatim: PhotoViewerText.previewHint)
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: "info.circle")
        }
        .font(NopeFont.status)
        .foregroundStyle(NopeColor.label)
        .padding(.horizontal, NopeSpace.s)
        .padding(.vertical, NopeSpace.xs)
        .nopeBackground(.backing, in: RoundedRectangle(cornerRadius: NopeRadius.small))
        .accessibilityHidden(true)
    }
}

/// Close, Photo Details, Share… and Open in Photos. Open in Photos is left out where the app can't
/// open Photos, and Share… where it can't share (the Lock Screen camera).
///
/// Close has Last Photo's frame on the camera where it is known (issue #143,
/// ``ViewerClosePlacement``): the stacked row is centered on it and the other actions stay
/// trailing, wrapping into two lines centered on Close when they don't fit on one; in the column,
/// Close is at Last Photo's height and the other actions are above it. Close never moves for them.
///
/// The viewer's messages are lines directly above the actions, so no action moves when one
/// appears: "Photos couldn't be opened." (issue #148) and, while the photo shown has no held file,
/// string 106 for Share…, which is dimmed in place (issue #132; docs/design/release-1.1.md, 7.7
/// and 21).
struct PhotoViewerActions: View {
    /// Share… for the photo shown.
    struct Share {
        /// The share session.
        let session: ShareSession
        /// Whether the app holds the photo's files.
        let isAvailable: Bool
        /// Starts the share.
        let begin: () -> Void

        /// Creates the value.
        ///
        /// - Parameters:
        ///   - session: The share session.
        ///   - isAvailable: Whether the app holds the photo's files.
        ///   - begin: Starts the share.
        init(session: ShareSession, isAvailable: Bool, begin: @escaping () -> Void) {
            self.session = session
            self.isAvailable = isAvailable
            self.begin = begin
        }
    }

    /// Where the actions are drawn.
    enum Arrangement {
        /// Close leading where Last Photo is, the other actions trailing (iPhone in portrait).
        case stacked
        /// Symbol buttons with their names below, then Close, in the column.
        case column
        /// Full-width rows (accessibility text sizes).
        case scrolling
    }

    /// Where the actions are drawn.
    let arrangement: Arrangement

    /// Whether night mode is on, for the column buttons' fill.
    @Environment(\.isNightMode) private var isNightMode

    /// Whether Increase Contrast is on: the column buttons get an outline.
    @Environment(\.colorSchemeContrast) private var contrast

    /// Opens Photos, or `nil`.
    let openPhoto: (() -> Void)?

    /// Share… for the photo shown, or `nil` to leave it out.
    let share: Share?

    /// Whether "Photos couldn't be opened." shows above the actions (issue #148).
    let showsPhotosMessage: Bool

    /// Where Close goes, from Last Photo's frame, or `nil` for the viewer's own places.
    let closePlacement: ViewerClosePlacement?

    /// VoiceOver focus on Photo Details, which the viewer sets when Photo Details closes on iPad
    /// (issue #140), or `nil`.
    let detailsFocus: AccessibilityFocusState<Bool>.Binding?

    /// Opens Photo Details for the photo shown.
    let showDetails: () -> Void

    /// Closes the viewer.
    let close: () -> Void

    /// Creates the actions.
    ///
    /// - Parameters:
    ///   - arrangement: Where the actions are drawn.
    ///   - openPhoto: Opens Photos, or `nil` to leave Open in Photos out.
    ///   - share: Share… for the photo shown, or `nil` to leave it out.
    ///   - showsPhotosMessage: Whether "Photos couldn't be opened." shows. Defaults to `false`.
    ///   - closePlacement: Where Close goes, or `nil` for the viewer's own places.
    ///   - detailsFocus: VoiceOver focus on Photo Details, or `nil` when nothing sets it.
    ///   - showDetails: Opens Photo Details for the photo shown.
    ///   - close: Closes the viewer.
    init(
        arrangement: Arrangement, openPhoto: (() -> Void)?, share: Share? = nil, showsPhotosMessage: Bool = false,
        closePlacement: ViewerClosePlacement? = nil, detailsFocus: AccessibilityFocusState<Bool>.Binding? = nil,
        showDetails: @escaping () -> Void, close: @escaping () -> Void
    ) {
        self.detailsFocus = detailsFocus
        self.arrangement = arrangement
        self.openPhoto = openPhoto
        self.share = share
        self.showsPhotosMessage = showsPhotosMessage
        self.closePlacement = closePlacement
        self.showDetails = showDetails
        self.close = close
    }

    /// Whether string 106 shows: Share… is offered and the photo shown has no held file.
    private var showsShareUnavailable: Bool {
        share.map { !$0.isAvailable } ?? false
    }

    /// Whether any message shows.
    private var showsMessages: Bool {
        showsPhotosMessage || showsShareUnavailable
    }

    /// The messages and the actions in their arrangement.
    @ViewBuilder var body: some View {
        switch arrangement {
        case .stacked: stacked
        case .column: column
        case .scrolling:
            VStack(alignment: .leading, spacing: NopeSpace.xs) {
                messages(alignment: .leading)
                rows
            }
        }
    }

    /// The messages, one line each, read before the actions.
    ///
    /// - Parameter alignment: How the lines align: leading with the actions in the row, centered
    ///   in the column.
    @ViewBuilder private func messages(alignment: HorizontalAlignment) -> some View {
        if showsMessages {
            VStack(alignment: alignment, spacing: NopeSpace.xs) {
                if showsPhotosMessage {
                    PhotosNotOpenedMessage(placement: .viewerLine)
                }
                if showsShareUnavailable {
                    ShareUnavailableLine()
                }
            }
            .accessibilitySortPriority(3.5)
        }
    }

    /// The stacked row: Close leading, the other actions trailing, the messages above them.
    private var stacked: some View {
        let leading: CGFloat
        let rowHeight: CGFloat?
        if case .stacked(let inset, let height) = closePlacement {
            leading = inset
            rowHeight = height
        } else {
            leading = NopeSpace.xl
            rowHeight = nil
        }
        return VStack(alignment: .leading, spacing: NopeSpace.xs) {
            messages(alignment: .leading)
                .padding(.leading, leading)
                .padding(.trailing, NopeSpace.xl)
            // Close keeps Last Photo's height above the bottom edge whatever the other actions
            // need: when they take more lines than the row holds (one action a line at the
            // larger text sizes), the row grows upward and Close doesn't move.
            HStack(alignment: rowHeight == nil ? .center : .bottom, spacing: NopeSpace.m) {
                closeButton
                    .frame(height: rowHeight)
                Spacer(minLength: 0)
                // One line; else two lines, centered on Close (two lines fit inside the smallest
                // row); else one action a line.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: NopeSize.targetGap) { capsules }
                    VStack(alignment: .trailing, spacing: NopeSize.targetGap) {
                        HStack(spacing: NopeSize.targetGap) {
                            detailsCapsule
                            shareCapsule
                        }
                        openCapsule
                    }
                    VStack(alignment: .trailing, spacing: NopeSize.targetGap) { capsules }
                }
                .frame(minHeight: rowHeight)
            }
            .padding(.leading, leading)
            .padding(.trailing, NopeSpace.xl)
            // The row centered on Close at Last Photo's height, or the viewer's own smallest row;
            // taller only when the actions need more.
            .frame(minHeight: rowHeight ?? NopeSize.shutterRowMin)
        }
    }

    /// The column: the other actions above Close, Close at Last Photo's height where it is known,
    /// otherwise all of them centered.
    @ViewBuilder private var column: some View {
        if case .column(let width, let closeTop) = closePlacement {
            ZStack(alignment: .top) {
                // Above Close, ending a gap above it; they scroll if the column is too short.
                ViewThatFits(in: .vertical) {
                    columnButtonsAboveClose
                    ScrollView { columnButtonsAboveClose }
                        .scrollBounceBehavior(.basedOnSize)
                        .scrollIndicators(.hidden)
                }
                .frame(height: max(closeTop - NopeSpace.m, 0), alignment: .bottom)
                closeButton
                    .padding(.top, closeTop)
            }
            .frame(width: width)
            .frame(maxHeight: .infinity, alignment: .top)
        } else {
            VStack(spacing: NopeSpace.m) {
                columnButtonsAboveClose
                closeButton
            }
            .frame(width: NopeSize.column)
            .frame(maxHeight: .infinity)
        }
    }

    /// The messages, Photo Details, Share… and Open in Photos of the column.
    private var columnButtonsAboveClose: some View {
        VStack(spacing: NopeSpace.m) {
            messages(alignment: .center)
                .padding(.horizontal, NopeSpace.xs)
            columnButton(PhotoViewerText.photoDetails, systemImage: "info.circle", sortPriority: 2, action: showDetails)
                .detailsFocus(detailsFocus)
            if let share {
                ShareButton(session: share.session, isAvailable: share.isAvailable, begin: share.begin) {
                    columnLabel(ShareText.share, systemImage: "square.and.arrow.up")
                }
                .buttonStyle(.plain)
                .accessibilityLabel(ShareText.share)
                .accessibilitySortPriority(1.5)
            }
            if let openPhoto {
                columnButton(PhotoViewerText.openInPhotos, systemImage: "photo", sortPriority: 1, action: openPhoto)
            }
        }
    }

    /// The full-width rows (accessibility text sizes).
    private var rows: some View {
        VStack(spacing: NopeSize.targetGap) {
            rowButton(PhotoViewerText.photoDetails, sortPriority: 2, action: showDetails)
                .detailsFocus(detailsFocus)
            if let share {
                ShareButton(session: share.session, isAvailable: share.isAvailable, begin: share.begin) {
                    ShareText.share
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .buttonStyle(NopeCapsuleStyle(size: NopeSize.capsuleLarge))
                .accessibilitySortPriority(1.5)
            }
            if let openPhoto {
                rowButton(PhotoViewerText.openInPhotos, sortPriority: 1, action: openPhoto)
            }
            rowButton(PhotoViewerText.close, sortPriority: 3, action: close)
        }
    }

    /// Close: an X the size of Last Photo, in its place.
    private var closeButton: some View {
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
        .accessibilitySortPriority(3)
    }

    /// Photo Details, Share… and Open in Photos as compact capsules.
    @ViewBuilder private var capsules: some View {
        detailsCapsule
        shareCapsule
        openCapsule
    }

    /// Photo Details as a compact capsule.
    private var detailsCapsule: some View {
        Button(action: showDetails) { PhotoViewerText.photoDetails }
            .buttonStyle(NopeCapsuleStyle(isCompact: true))
            .accessibilitySortPriority(2)
            .detailsFocus(detailsFocus)
    }

    /// Share… as a compact capsule, when it is offered.
    @ViewBuilder private var shareCapsule: some View {
        if let share {
            ShareButton(session: share.session, isAvailable: share.isAvailable, begin: share.begin) { ShareText.share }
                .buttonStyle(NopeCapsuleStyle(isCompact: true))
                .accessibilitySortPriority(1.5)
        }
    }

    /// Open in Photos as a compact capsule, when it is offered.
    @ViewBuilder private var openCapsule: some View {
        if let openPhoto {
            Button(action: openPhoto) { PhotoViewerText.openInPhotos }
                .buttonStyle(NopeCapsuleStyle(isCompact: true))
                .accessibilitySortPriority(1)
        }
    }

    /// A 44-point symbol button with its name below, for the column.
    ///
    /// - Parameters:
    ///   - title: The name.
    ///   - systemImage: The symbol.
    ///   - sortPriority: Its place in the VoiceOver order.
    ///   - action: What it does.
    private func columnButton(_ title: Text, systemImage: String, sortPriority: Double, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            columnLabel(title, systemImage: systemImage)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilitySortPriority(Double(sortPriority))
    }

    /// The look of a column button: the 44-point symbol with its name below.
    ///
    /// - Parameters:
    ///   - title: The name.
    ///   - systemImage: The symbol.
    /// - Returns: The label.
    private func columnLabel(_ title: Text, systemImage: String) -> some View {
        VStack(spacing: NopeSpace.xxs) {
            Image(systemName: systemImage)
                .font(.body.weight(.semibold))
                .foregroundStyle(NopeColor.label)
                .frame(width: NopeSize.iconButton, height: NopeSize.iconButton)
                .background(Circle().fill(isNightMode ? NopeColor.controlFillNight : NopeColor.controlFill))
                .overlay {
                    if isNightMode || contrast == .increased {
                        Circle().strokeBorder(
                            isNightMode ? NopeColor.nightOutlineUnderMultiply : NopeColor.labelSecondary,
                            lineWidth: NopeSize.outline)
                    }
                }
            title
                .font(NopeFont.tileName)
                .foregroundStyle(NopeColor.label)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .contentShape(.rect)
    }

    /// A full-width row.
    ///
    /// - Parameters:
    ///   - title: The name.
    ///   - sortPriority: Its place in the VoiceOver order.
    ///   - action: What it does.
    private func rowButton(_ title: Text, sortPriority: Double, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            title
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .buttonStyle(NopeCapsuleStyle(size: NopeSize.capsuleLarge))
        .accessibilitySortPriority(sortPriority)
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
}
