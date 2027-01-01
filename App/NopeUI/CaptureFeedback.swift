import NopeCore
import SwiftUI

/// The words for each capture result. The signature and privacy wording lives in
/// `Honesty.xcstrings`; a missing signature is always stated, never hidden (issue #1).
enum CaptureMessages {
    /// The title of the banner for a failed capture or save (design release-1.1-final.md, 3.4,
    /// strings 400 to 402): what happened, in title case with no period. "No Photo Taken" when
    /// nothing was taken, "No Photos Taken" for a bracket, and "Photo Not Saved" when a photo was
    /// taken but couldn't be saved. The sentence under it says why (``sentence(for:)``).
    ///
    /// - Parameter error: What went wrong.
    /// - Returns: The title.
    static func title(for error: CaptureError) -> String {
        switch error {
        case .notRunning, .configurationFailed, .captureFailed, .blankPicture:
            String(
                localized: "No Photo Taken", table: "Honesty", bundle: .module,
                comment: "Title of the banner shown over the camera when pressing the shutter took no photo (issue #221, design string 400). A sentence under it says why. Honesty wording: says only that no photo was taken.")
        case .bracketNotReady:
            String(
                localized: "No Photos Taken", table: "Honesty", bundle: .module,
                comment: "Title of the banner when an exposure bracket took no photos (issue #221, design string 401). A sentence under it says why. Honesty wording: says only that no photos were taken.")
        case .developmentFailed, .metadataNotAllowed, .photosAccessDenied, .saveFailed, .savingUnavailable:
            String(
                localized: "Photo Not Saved", table: "Honesty", bundle: .module,
                comment: "Title of the banner when a photo was taken but could not be saved (issue #221, design string 402). A sentence under it says why. Honesty wording: says only that it was not saved.")
        }
    }

    /// The title of the banner for a failure reported for several photos that were waiting to be
    /// saved together (issue #129, step 3; release-1.1-final.md, 3.4, string 403): how many of
    /// them were not saved, of how many, such as "2 of 3 Photos Not Saved". The sentence under it
    /// is the first failure's (``sentence(for:)``). One string with placeholders, with plural
    /// forms in the catalog.
    ///
    /// - Parameter count: How many were not saved, of how many.
    /// - Returns: The title.
    static func title(for count: SaveFailureCount) -> String {
        String(
            localized: "\(count.notSaved) of \(count.total) Photos Not Saved", table: "Honesty", bundle: .module,
            comment: "Title of the banner when some of several photos waiting to be saved could not be saved (issue #221, design string 403): how many were not saved, of how many. The sentence under it says why the first one wasn't. Honesty wording: never implies the other photos were lost.")
    }

    /// The sentence under a failure banner's title (release-1.1-final.md, 3.4, strings 404 to
    /// 410): why it happened, and what to do where something can help. The facts are those of the
    /// one-sentence messages of 1.1.0; only the words the title now says are taken out.
    ///
    /// - Parameter error: What went wrong.
    /// - Returns: One or two whole sentences.
    static func sentence(for error: CaptureError) -> String {
        switch error {
        case .notRunning:
            String(localized: "The camera is paused.", table: "Honesty", bundle: .module, comment: "Sentence under \"No Photo Taken\" when the shutter was pressed while the camera was paused (issue #221, design string 404).")
        case .configurationFailed, .captureFailed:
            String(localized: "Try again.", table: "Honesty", bundle: .module, comment: "Sentence under \"No Photo Taken\" when taking the photo failed (issue #221, design string 405).")
        case .blankPicture:
            String(localized: "The camera sent a blank picture.", table: "Honesty", bundle: .module, comment: "Sentence under \"No Photo Taken\": the camera delivered a completely blank picture, so the app discarded it (issue #221, design string 406).")
        case .developmentFailed:
            String(localized: "It couldn't be developed. Try again.", table: "Honesty", bundle: .module, comment: "Sentence under \"Photo Not Saved\": the app couldn't turn the RAW photo into a HEIF or JPEG file, so nothing was saved (issue #221, design string 407). HEIF and JPEG are not mentioned to keep it short.")
        case .metadataNotAllowed:
            String(localized: "Photivra Nope Camera couldn't confirm that the photo holds only the details you chose.", table: "Honesty", bundle: .module, comment: "Sentence under \"Photo Not Saved\": a finished photo file contained a metadata detail that is not on the privacy list, or couldn't be checked, so the app saved nothing (issue #221). Honesty and privacy wording. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name.")
        case .photosAccessDenied:
            String(localized: "Photivra Nope Camera isn't allowed to add photos. You can allow it in the Settings app.", table: "Honesty", bundle: .module, comment: "Sentence under \"Photo Not Saved\": the person hasn't allowed the app to add photos to their photo library (issue #221, design string 409). Keep \"Photivra Nope Camera\" unchanged: it is the app's full name.")
        case .saveFailed:
            String(localized: "The photo library couldn't add it. Try again.", table: "Honesty", bundle: .module, comment: "Sentence under \"Photo Not Saved\": the system photo library reported an error while adding the photo (issue #221, design string 408).")
        case .bracketNotReady:
            String(localized: "The camera wasn't ready for the bracket. Try again.", table: "Honesty", bundle: .module, comment: "Sentence under \"No Photos Taken\": the shutter was pressed with an exposure bracket on, but the camera had not yet measured the exposure the bracket's photos are planned around (for example just after switching lenses), so nothing was taken (issue #221, design string 410).")
        case .savingUnavailable:
            String(localized: "This version of the app can't save photos.", table: "Honesty", bundle: .module, comment: "Sentence under \"Photo Not Saved\": this build of the app has no way to save photos, for example a preview (issue #221).")
        }
    }

    /// The message for saved photos: how many were saved and signed, or, when one isn't signed,
    /// why, as for a single photo. A missing signature is never hidden. Photos that are all on one
    /// external drive say so (issue #251).
    ///
    /// - Parameter photos: The saved photos: one, or a bracket's frames.
    /// - Returns: The message.
    static func message(forSaved photos: [SavedPhoto]) -> String {
        if let recording = photos.last?.video { return VideoFacts.result(recording) }
        let unsigned = photos.first { $0.signature != .signed }
        if let drive = photos.first?.place.drive, photos.allSatisfy({ $0.place.drive?.id == drive.id }) {
            return PhotoDriveText.saved(to: drive, count: photos.count, signature: unsigned?.signature ?? .signed)
        }
        if let unsigned { return message(for: unsigned.signature) }
        guard photos.count > 1 else { return message(for: .signed) }
        return String(
            localized: "\(photos.count) photos saved and signed.", table: "Honesty", bundle: .module,
            comment: "Shown after an exposure bracket: each frame was added to the photo library as its own photo, each with a Content Credentials signature. The number is the count of photos, at least 3. Honesty wording: says only that they were saved and signed.")
    }

    /// The message for a saved photo: signed, or not signed with the reason.
    ///
    /// - Parameter signature: The photo's signature status.
    /// - Returns: The message.
    static func message(for signature: SignatureStatus) -> String {
        switch signature {
        case .signed:
            String(localized: "Saved and signed.", table: "Honesty", bundle: .module, comment: "Shown after a photo was added to the photo library with a Content Credentials signature in every file. Honesty wording: says only that it was saved and signed.")
        case .unsigned(.turnedOff):
            String(localized: "Saved. Not signed: signing is off in Settings.", table: "Honesty", bundle: .module, comment: "Shown after a photo was saved without a Content Credentials signature because the person turned signing off in the app's settings. Honesty wording: never imply the photo is signed.")
        case .unsigned(.unavailable):
            String(localized: "Saved. Not signed: this version of the app can't sign photos.", table: "Honesty", bundle: .module, comment: "Shown after a photo was saved without a Content Credentials signature because this build of the app has no signer, for example a preview or a different interface built on NopeCore. Honesty wording: never imply the photo is signed.")
        case .unsigned(.failed):
            String(localized: "Saved. Not signed: the signature couldn't be created.", table: "Honesty", bundle: .module, comment: "Shown after a photo was saved without a Content Credentials signature because creating the signature failed. Honesty wording: never imply the photo is signed.")
        case .unsigned(.signedFileFailedCheck):
            String(localized: "Saved. Not signed: the signed file didn't pass the check.", table: "Honesty", bundle: .module, comment: "Shown after a photo was saved without a Content Credentials signature because the signed file failed the app's final check (for example, the system couldn't open it), so the unsigned file, which passed, was saved instead. Honesty wording: never imply the photo is signed.")
        }
    }

    /// The photos a status reports as saved, or `nil` when it reports no save.
    ///
    /// - Parameter status: A capture status.
    static func savedPhotos(in status: CaptureStatus) -> [SavedPhoto]? {
        switch status {
        case .saved(let photo): [photo]
        case .savedBracket(let photos): photos
        case .savedBurst(let photos): photos
        default: nil
        }
    }

    /// The error a status reports, or `nil` when it reports none.
    ///
    /// - Parameter status: A capture status.
    static func error(in status: CaptureStatus) -> CaptureError? {
        if case .failed(let error) = status { error } else { nil }
    }
}

/// What a failure banner's one button does.
enum FailureAction: Equatable {
    /// Takes the photo again.
    case tryAgain

    /// Opens the app's page in the Settings app, where Photos access is allowed.
    case openSettings

    /// The action for an error, or `nil` when pressing a button wouldn't help: the camera is
    /// paused (its own message says why), the picture is blank (the camera says to restart the
    /// device), or this build can't save.
    ///
    /// - Parameter error: What went wrong.
    init?(for error: CaptureError) {
        switch error {
        case .photosAccessDenied: self = .openSettings
        case .configurationFailed, .captureFailed, .bracketNotReady, .developmentFailed, .metadataNotAllowed, .saveFailed:
            self = .tryAgain
        case .notRunning, .blankPicture, .savingUnavailable: return nil
        }
    }
}

/// The banner for a failed capture or save (issue #68, "Feedback tiers"; issue #221, form 2,
/// the camera banner, release-1.1-final.md, 3.3 and 3.4): the failure mark, a title that says
/// what happened ("Photo Not Saved") and a sentence that says why, Dismiss at the top trailing
/// corner, and one action under the words, Try Again or Open Settings, where one can help. It sits
/// on the picture's upper edge on the solid backing inside an outline (``NoticeBanner``), stays
/// until it is dismissed or the next photo is saved, and takes VoiceOver focus when it appears.
/// The haptic is played where the failure is recorded, not here (``NoticeSeverity/haptic``).
struct FailureBanner: View {
    /// What went wrong.
    let error: CaptureError

    /// Whether the shutter can take a photo now, for Try Again.
    let canCapture: Bool

    /// Takes the photo again.
    let tryAgain: @MainActor () -> Void

    /// Hides the banner.
    let dismiss: @MainActor () -> Void

    /// How far a bracket got when one of its frames couldn't be saved, or `nil`: the sentence then
    /// starts with "Bracket stopped: 2 of 3 photos saved." and the banner offers only Dismiss,
    /// since taking the bracket again would save the frames already saved a second time
    /// (docs/design/BRACKETING.md, section 4).
    let failedBracket: BracketProgress?

    /// How many of the photos waiting together were not saved, or `nil` for one photo on its own
    /// (`CameraModel.saveFailures`; issue #129, step 3): the title then says "2 of 3 Photos Not
    /// Saved", with the first failure's reason under it.
    let saveFailures: SaveFailureCount?

    /// Opens Settings, or `nil` when the app can't.
    @Environment(\.openAppSettings) private var openAppSettings

    /// Creates the banner.
    ///
    /// - Parameters:
    ///   - error: What went wrong.
    ///   - canCapture: Whether the shutter can take a photo now.
    ///   - tryAgain: Takes the photo again.
    ///   - dismiss: Hides the banner.
    ///   - failedBracket: How far a bracket got when a frame couldn't be saved, or `nil`.
    ///   - saveFailures: How many of several photos were not saved, or `nil`.
    init(
        error: CaptureError, canCapture: Bool, tryAgain: @escaping @MainActor () -> Void,
        dismiss: @escaping @MainActor () -> Void,
        failedBracket: BracketProgress? = nil, saveFailures: SaveFailureCount? = nil
    ) {
        self.saveFailures = saveFailures
        self.error = error
        self.canCapture = canCapture
        self.tryAgain = tryAgain
        self.dismiss = dismiss
        self.failedBracket = failedBracket
    }

    /// What happened: "2 of 3 Photos Not Saved" for several photos, otherwise the error's title.
    var title: String {
        saveFailures.map(CaptureMessages.title(for:)) ?? CaptureMessages.title(for: error)
    }

    /// Why: the error's sentence, after how far a bracket got.
    var sentence: String {
        let reason = CaptureMessages.sentence(for: error)
        guard let failedBracket else { return reason }
        return "\(BracketText.stopped(failedBracket)) \(reason)"
    }

    /// What the one action does, or `nil` for none: none after a stopped bracket.
    var action: FailureAction? {
        failedBracket == nil ? FailureAction(for: error) : nil
    }

    /// The banner.
    var body: some View {
        NoticeBanner(
            severity: .failure, title: title, sentence: sentence, primary: primary, dismiss: dismiss)
        .accessibilityIdentifier("failureBanner")
    }

    /// Try Again or Open Settings, or `nil`.
    private var primary: NoticeAction? {
        switch action {
        case .tryAgain:
            NoticeAction(
                String(localized: "Try Again", bundle: .module, comment: "Button on the message about a photo that wasn't taken or saved: takes the photo again."),
                isEnabled: canCapture, identifier: "failureBanner.tryAgain", perform: tryAgain)
        case .openSettings:
            openAppSettings.map { open in
                NoticeAction(
                    String(localized: "Open Settings", bundle: .module, comment: "Button that opens the app's page in the system Settings app, where camera or photo library access can be allowed."),
                    identifier: "failureBanner.openSettings"
                ) { open() }
            }
        case nil:
            nil
        }
    }
}

extension EnvironmentValues {
    /// Whether Photos could be opened from Open in Photos and Open Photos (issue #148), which the
    /// app target records from the open call's answer; `nil` where nothing opens Photos, as in
    /// the Lock Screen camera. The viewer and the camera show "Photos couldn't be opened." from it.
    @Entry public var photosOpenStatus: PhotosOpenStatus?

    /// Where Last Photo's frame goes for the viewer's Close (issue #143), or `nil` where no viewer
    /// reads it.
    @Entry var lastPhotoFrame: LastPhotoFrameHolder?
}

/// "Photos couldn't be opened.", after iOS answered that Photos did not open (issue #148;
/// docs/design/release-1.1.md, section 21, string 148).
///
/// On the camera it is a camera banner with the warning mark, the title "Photos Couldn't Be
/// Opened" and only Dismiss (issue #221, form 2; release-1.1-final.md, 3.4, string 411), in the
/// failure banner's place. In the viewer it is one line above the actions, the warning mark and
/// the sentence (``text``). It doesn't leave on a timer (`PhotosOpenStatus`). The mark's shape and
/// the words carry it, not the color. Its one announcement is made when iOS answers
/// (``PhotoViewerCover``); after that it is a static text element.
struct PhotosNotOpenedMessage: View {
    /// Where it shows.
    enum Placement {
        /// The camera's banner, on the picture's upper edge, with Dismiss.
        case cameraBanner
        /// The viewer's line above its actions.
        case viewerLine
    }

    /// Where it shows.
    let placement: Placement

    /// Hides the camera's banner; unused in the viewer.
    let dismiss: @MainActor () -> Void

    /// Creates the message.
    ///
    /// - Parameters:
    ///   - placement: Where it shows.
    ///   - dismiss: Hides the camera's banner. Defaults to nothing, for the viewer.
    init(placement: Placement, dismiss: @escaping @MainActor () -> Void = {}) {
        self.placement = placement
        self.dismiss = dismiss
    }

    /// "Photos couldn't be opened." (string 148): the viewer's line and the announcement.
    static var text: String {
        String(
            localized: "Photos couldn't be opened.", table: "Honesty", bundle: .module,
            comment: "Shown in the Last Photo viewer and on the camera, with a warning symbol, when iOS reported that the Photos app did not open after Open in Photos or Open Photos was tapped (design string 148). Photos is the system photo library app. Says only that it did not open. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0.")
    }

    /// "Photos Couldn't Be Opened" (release-1.1-final.md, string 411): the camera banner's title.
    static var title: String {
        String(
            localized: "Photos Couldn't Be Opened", bundle: .module,
            comment: "Title of the banner on the camera when the Photos app did not open after Open Photos or Open in Photos was tapped (issue #221, design string 411). Photos is the name of the iOS app.")
    }

    /// The message.
    var body: some View {
        switch placement {
        case .cameraBanner:
            // iOS's answer is announced where it arrives (PhotoViewerCover), so the banner isn't.
            NoticeBanner(severity: .warning, title: Self.title, announces: false, dismiss: dismiss)
                .accessibilityIdentifier("photosNotOpened")
        case .viewerLine:
            viewerLine
        }
    }

    /// The viewer's line: the mark and the words, one static element, on the solid backing inside
    /// the warning outline. The viewer's own group (VW) decides where it goes.
    private var viewerLine: some View {
        HStack(alignment: .firstTextBaseline, spacing: NopeSpace.xs) {
            NoticeMark(.warning)
            Text(verbatim: Self.text)
                .font(.subheadline.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
                .foregroundStyle(CameraStyle.warningWords)
        }
        .accessibilityElement(children: .combine)
        .padding(.vertical, NopeSpace.xs)
        .padding(.horizontal, NopeSpace.s)
        .nopeBackground(.solid, in: RoundedRectangle(cornerRadius: NopeRadius.large))
        .overlay(RoundedRectangle(cornerRadius: NopeRadius.large).strokeBorder(CameraStyle.warning, lineWidth: NopeSize.warningOutline))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("photosNotOpened")
    }
}

/// The camera's "Photos Couldn't Be Opened" banner, while iOS's last answer to Open Photos or
/// Last Photo's Open in Photos was that Photos did not open (issue #148); nothing otherwise. It
/// sits with the failure banner on the picture's upper edge.
struct CameraPhotosNotOpenedBanner: View {
    /// Whether Photos could be opened, or `nil` where nothing opens it.
    @Environment(\.photosOpenStatus) private var status

    /// Creates the banner. It reads the status from the environment.
    init() {}

    /// The banner, or nothing.
    var body: some View {
        if let status, status.showsMessage(in: .camera) {
            PhotosNotOpenedMessage(placement: .cameraBanner) { status.dismissMessage() }
                .messageClearOfWindowButtons()
        }
    }
}

/// What the Last Photo spot beside the shutter holds (docs/design/device-feedback-1.0.md,
/// section 1; release-1.1.md, 3.2 to 3.4).
///
/// Nothing the spot shows before a confirmed save looks like a saved photo: the saving and
/// not-saved states are dimmed, have no seal, and are not buttons (issue #129).
enum LastPhotoSpot: Equatable {
    /// Nothing: in clean view (Show Controls has the spot), during a countdown or series before
    /// the first photo, or where Photos can't be opened (the Lock Screen camera).
    case nothing

    /// Open Photos, which opens the Photos app: before the first photo since the app opened.
    case openPhotos

    /// The neutral Saving tile, the ring on the spot's own fill, while a photo is taken, or saved
    /// without a preview from the camera (a burst's frames, or a camera that delivered none).
    case saving

    /// The photo's own preview from the camera, dimmed, with the ring, while it is saved.
    case savingPreview

    /// The photo whose save just failed, dimmed with a warning mark in the middle, while the
    /// failure's message shows (decision 9): with its preview, or on the neutral tile when there
    /// is none or the metadata check dropped it.
    case notSaved(hasPreview: Bool)

    /// The last photo, which opens what Last Photo Opens chooses (``tap(opens:canOpenPhotos:canOpenViewer:isSeriesRunning:isCapturing:)``).
    case lastPhoto

    /// What a tap on the last photo does (issue #263; docs/design/release-1.1-final.md, 35.2 and
    /// 35.3).
    enum Tap: Equatable {
        /// Opens the Photos app.
        case photos
        /// Opens the Last Photo viewer.
        case viewer
        /// Nothing: Photos is chosen, and leaving the app now would stop the camera. The spot
        /// shows the photo and is not a button until the camera is done.
        case waitsForCamera
        /// Nothing: there is nothing to open.
        case none
    }

    /// What a tap on the last photo does.
    ///
    /// With Photos chosen, a tap opens Photos, as Open Photos does before the first photo, with
    /// its rule: while a countdown or series runs, or a photo is being taken, the spot is not a
    /// button, because leaving the app would stop the camera. Where the app can't open Photos
    /// (the Lock Screen camera), a tap opens the viewer whatever is chosen. With Viewer chosen, a
    /// tap opens the viewer, as in 1.0.0.
    ///
    /// - Parameters:
    ///   - opens: The Last Photo Opens choice (`NopeSettings.lastPhotoOpens`).
    ///   - canOpenPhotos: Whether the app can open Photos (not in the Lock Screen camera).
    ///   - canOpenViewer: Whether the viewer can be opened.
    ///   - isSeriesRunning: Whether a countdown or series runs or is paused.
    ///   - isCapturing: Whether the camera is taking a photo it hasn't returned yet.
    /// - Returns: What the tap does.
    static func tap(
        opens: LastPhotoOpens, canOpenPhotos: Bool, canOpenViewer: Bool, isSeriesRunning: Bool, isCapturing: Bool
    ) -> Tap {
        if opens == .photos, canOpenPhotos {
            return isSeriesRunning || isCapturing ? .waitsForCamera : .photos
        }
        return canOpenViewer ? .viewer : .none
    }

    /// Whether the spot shows a saving state for a capture status: while a photo saves, and
    /// while a burst, focus bracket or astro run takes its frames, which have no preview (the
    /// neutral tile). From the press until the camera returns a photo, or a bracket's frames,
    /// the spot is unchanged (design release-1.1.md, 3.2 and 3.4): nothing is saving yet.
    ///
    /// While single photos save behind the one the camera is taking, or after an earlier one's
    /// result (issue #129, step 3), the spot shows them saving: `photosSaving` is above 0.
    ///
    /// - Parameters:
    ///   - status: The model's capture status.
    ///   - runsFrames: Whether a burst, focus bracket or astro run is taking its frames.
    ///   - photosSaving: How many single photos are still saving (`SaveQueue.photoCount`).
    /// - Returns: Whether the spot shows saving.
    static func showsSaving(_ status: CaptureStatus, runsFrames: Bool, photosSaving: Int = 0) -> Bool {
        if photosSaving > 0 { return true }
        return switch status {
        case .saving: true
        case .capturing: runsFrames
        case .idle, .saved, .savedBracket, .savedBurst, .failed: false
        }
    }

    /// Whether the spot shows a video being saved: only in Photo, where the shutter is ready for the next
    /// photo and can't show it. In Video the record button has the spinner, and the spot is unchanged.
    ///
    /// - Parameters:
    ///   - state: The recording.
    ///   - isInVideo: Whether the camera is in Video.
    /// - Returns: Whether the spot shows it.
    static func showsVideoSaving(_ state: RecordingState, isInVideo: Bool) -> Bool {
        !isInVideo && state == .saving
    }

    /// The count drawn in the spot's ring, or `nil` for none: from 2 photos saving (design
    /// release-1.1.md, 3.4, panel 3b); with one the spot is the plain saving state.
    ///
    /// - Parameter photosSaving: How many single photos are still saving.
    /// - Returns: The count to show, or `nil`.
    static func savingCount(_ photosSaving: Int) -> Int? {
        photosSaving >= 2 ? photosSaving : nil
    }

    /// What the spot holds.
    ///
    /// - Parameters:
    ///   - hasPhotos: Whether a photo was saved since the app opened.
    ///   - isBusy: Whether a photo is being taken or saved now.
    ///   - isSeriesRunning: Whether a countdown or series runs or is paused: leaving the app for
    ///     Photos would interrupt it.
    ///   - isCleanView: Whether clean view hides the controls.
    ///   - canOpenPhotos: Whether the app can open Photos (not in the Lock Screen camera).
    ///   - pending: The photo the camera returned that isn't saved yet, or whose save just
    ///     failed (`CameraModel.pendingPhoto`), or `nil`.
    ///   - showsFailure: Whether the failure's message is shown now: the not-saved state lasts
    ///     exactly as long as it does, and then the last saved photo, or Open Photos, returns.
    /// - Returns: The content.
    static func content(
        hasPhotos: Bool, isBusy: Bool, isSeriesRunning: Bool, isCleanView: Bool, canOpenPhotos: Bool,
        pending: PendingPhoto? = nil, showsFailure: Bool = false
    ) -> LastPhotoSpot {
        if isCleanView { return .nothing }
        if isBusy { return pending?.phase == .saving && pending?.preview != nil ? .savingPreview : .saving }
        if showsFailure, let pending, pending.phase == .notSaved {
            return .notSaved(hasPreview: pending.preview != nil)
        }
        if hasPhotos { return .lastPhoto }
        return !isSeriesRunning && canOpenPhotos ? .openPhotos : .nothing
    }
}

/// The last-photo slot beside the shutter (issue #68, "Feedback tiers"). Before the first photo
/// since the app opened, it holds Open Photos, which opens the Photos app; where Photos can't be
/// opened, or while a countdown or series runs, it is empty, never an empty square
/// (docs/design/device-feedback-1.0.md, section 1). Then it shows the last photo with
/// a teal seal when every file was signed, or an amber mark when signing was on and a file
/// couldn't be signed. With signing off by choice it has no badge (docs/design/BUILD-SPEC.md, 3.3
/// and 3.7): that isn't a warning, and its value still says "Saved. Not signed: signing is off in
/// Settings."
///
/// With ``image``, it shows the photo itself (issue #36), made in memory from the saved file;
/// without one, a photo symbol. A tap opens what Settings › Screen › Last Photo Opens chooses
/// (issue #263; docs/design/release-1.1-final.md, 35.2 and 35.3; docs/design/BUILD-SPEC.md, 3.14):
///
/// - **Viewer:** a tap opens the Last Photo viewer. VoiceOver and Voice Control also offer Open
///   in Photos and Photo Details as actions, so both are one action away without opening the
///   viewer.
/// - **Photos:** a tap opens the Photos app, as Open Photos does; touch and hold opens the viewer
///   directly, with a light haptic and no menu (decision 148 (a)), and VoiceOver and Voice
///   Control offer Open Viewer and Photo Details as actions. While a countdown or series runs, or
///   a photo is being taken, the spot is not a button (leaving the app would stop the camera),
///   and its VoiceOver value says Photos opens when the camera is done; touch and hold and the
///   two actions, which stay in the app, still work.
///
/// There is no touch-and-hold menu (decision V3).
///
/// Between the capture and the result it shows the photo as saving, and after a failed save as
/// not saved, neither of them a button (``PendingPhotoTile``; release-1.1.md, 3.2 to 3.4).
struct ThumbnailSlot: View {
    /// The photos saved by the last press of the shutter, or `nil` before the first.
    let photos: [SavedPhoto]?

    /// The photo's thumbnail, or `nil` to show a photo symbol.
    let image: Image?

    /// Whether a photo is being taken or saved now.
    let isBusy: Bool

    /// Opens the Last Photo viewer, or `nil` for none.
    let openViewer: (() -> Void)?

    /// Opens Photos, or `nil` when the app can't.
    let openPhoto: (() -> Void)?

    /// Shows the photo's details (issue #53), or `nil` for none.
    let showDetails: (() -> Void)?

    /// Whether a countdown or series runs or is paused, so Open Photos isn't offered.
    let isSeriesRunning: Bool

    /// The photo the camera returned that isn't saved yet, or whose save just failed, or `nil`.
    let pending: PendingPhoto?

    /// Whether the failure's message is shown now, which the not-saved state lasts for.
    let showsFailure: Bool

    /// Whether the camera is taking a photo that it hasn't returned yet: the spot is unchanged,
    /// but Open Photos waits, because leaving the app then would stop the camera mid-capture.
    let isCapturing: Bool

    /// How many single photos are still saving (`SaveQueue.photoCount`): from 2 the spot shows
    /// the count in its ring (issue #129, step 3).
    let photosSaving: Int

    /// What a tap on the last photo opens, when the app can open both (issue #263).
    let opens: LastPhotoOpens

    /// Drops the photos the app no longer holds from Last Photo (issue #327), an accessibility
    /// action, or `nil` when there is nothing to clear.
    let clear: (() -> Void)?

    /// Counts the touches and holds that opened the viewer, for the light haptic.
    @State private var holds = 0

    /// The haptic of a touch and hold that opens the viewer: light, as for a saved photo
    /// (decision 148 (a)).
    static let holdFeedback: SensoryFeedback = .impact(weight: .light)

    /// Whether a video is being saved in Photo (``LastPhotoSpot/showsVideoSaving(_:isInVideo:)``).
    let isSavingVideo: Bool

    /// How long a touch and hold lasts before it opens the viewer, in seconds: the system's
    /// default for a long press (`LongPressGesture`, 0.5 s).
    static let holdDuration: Double = 0.5

    /// The slot's side, in points: larger than the 44-point minimum, smaller than the shutter
    /// (``NopeSize/thumbnail``).
    static var side: CGFloat { NopeSize.thumbnail }

    /// The mark on the thumbnail's corner.
    enum Badge: Equatable {
        /// A teal seal: every file is signed.
        case signed
        /// An amber triangle: signing was on and a file couldn't be signed.
        case notSigned
    }

    /// The mark for the photos saved by one press of the shutter, or `nil` for none: a teal seal
    /// when every file is signed, an amber triangle when one couldn't be signed while signing
    /// was on, and nothing when signing was off by choice.
    ///
    /// - Parameter photos: The saved photos.
    /// - Returns: The badge, or `nil`.
    static func badge(for photos: [SavedPhoto]) -> Badge? {
        guard !photos.isEmpty else { return nil }
        if photos.allSatisfy({ $0.signature == .signed }) { return .signed }
        let failed = photos.contains { photo in
            if case .unsigned(let reason) = photo.signature { reason != .turnedOff } else { false }
        }
        return failed ? .notSigned : nil
    }

    /// Creates the slot.
    ///
    /// - Parameters:
    ///   - photos: The photos saved by the last press of the shutter, or `nil` before the first.
    ///   - image: The photo's thumbnail, or `nil` to show a photo symbol.
    ///   - isBusy: Whether a photo is being taken or saved now.
    ///   - openViewer: Opens the Last Photo viewer, or `nil` for none.
    ///   - openPhoto: Opens Photos, or `nil` when the app can't.
    ///   - showDetails: Shows the photo's details, or `nil` for none.
    ///   - isSeriesRunning: Whether a countdown or series runs or is paused. Defaults to `false`.
    ///   - pending: The photo that isn't saved yet, or whose save just failed. Defaults to `nil`.
    ///   - showsFailure: Whether the failure's message is shown. Defaults to `false`.
    ///   - isCapturing: Whether a photo is being taken and not returned yet. Defaults to `false`.
    ///   - photosSaving: How many single photos are still saving. Defaults to 0.
    ///   - isSavingVideo: Whether a video is being saved in Photo. Defaults to `false`.
    ///   - opens: What a tap on the last photo opens. Defaults to the viewer.
    ///   - clear: Drops the photos the app no longer holds, or `nil`. Defaults to `nil`.
    init(
        photos: [SavedPhoto]?, image: Image? = nil, isBusy: Bool, openViewer: (() -> Void)? = nil,
        openPhoto: (() -> Void)? = nil, showDetails: (() -> Void)? = nil, isSeriesRunning: Bool = false,
        pending: PendingPhoto? = nil, showsFailure: Bool = false, isCapturing: Bool = false, photosSaving: Int = 0,
        isSavingVideo: Bool = false, opens: LastPhotoOpens = .viewer, clear: (() -> Void)? = nil
    ) {
        self.opens = opens
        self.clear = clear
        self.photosSaving = photosSaving
        self.isSavingVideo = isSavingVideo
        self.isCapturing = isCapturing
        self.pending = pending
        self.showsFailure = showsFailure
        self.photos = photos
        self.image = image
        self.isBusy = isBusy
        self.openViewer = openViewer
        self.openPhoto = openPhoto
        self.showDetails = showDetails
        self.isSeriesRunning = isSeriesRunning
    }

    /// What the slot holds now.
    private var content: LastPhotoSpot {
        LastPhotoSpot.content(
            hasPhotos: photos != nil, isBusy: isBusy || isSavingVideo, isSeriesRunning: isSeriesRunning, isCleanView: false,
            canOpenPhotos: openPhoto != nil, pending: pending, showsFailure: showsFailure)
    }

    /// The recording, when the last thing saved is a video.
    private var recording: SavedRecording? { photos?.last?.video }

    /// Where the slot's frame goes for the viewer's Close (issue #143), or `nil`.
    @Environment(\.lastPhotoFrame) private var lastPhotoFrame

    /// The slot, with its frame for the viewer's Close (issue #143).
    var body: some View {
        slot
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame in
                if lastPhotoFrame?.frame != frame { lastPhotoFrame?.frame = frame }
            }
    }

    /// What the slot shows.
    @ViewBuilder private var slot: some View {
        switch content {
        case .openPhotos:
            if let openPhoto { OpenPhotosButton(action: openPhoto).disabled(isCapturing) }
        case .saving:
            PendingPhotoTile(
                preview: nil, isNotSaved: false, count: LastPhotoSpot.savingCount(photosSaving), isVideo: !isBusy && isSavingVideo)
        case .savingPreview:
            PendingPhotoTile(
                preview: pending?.preview.flatMap(Image.photo), isNotSaved: false, count: LastPhotoSpot.savingCount(photosSaving))
        case .notSaved:
            PendingPhotoTile(preview: pending?.preview.flatMap(Image.photo), isNotSaved: true)
        case .lastPhoto:
            savedPhoto
        case .nothing:
            EmptyView()
        }
    }

    /// What a tap on the last photo does now.
    private var tap: LastPhotoSpot.Tap {
        LastPhotoSpot.tap(
            opens: opens, canOpenPhotos: openPhoto != nil, canOpenViewer: openViewer != nil,
            isSeriesRunning: isSeriesRunning, isCapturing: isCapturing)
    }

    /// The last saved photo: a button that opens the viewer or Photos, or the picture alone.
    @ViewBuilder private var savedPhoto: some View {
        if let photos {
            let value = Text(verbatim: CaptureMessages.message(forSaved: photos))
            switch tap {
            case .viewer:
                if let openViewer {
                    Button(action: openViewer) { thumbnail }
                        .buttonStyle(.plain)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Self.label)
                        .accessibilityValue(value)
                        .accessibilityHint(recording == nil ? PhotoViewerText.lastPhotoHint : VideoDetailsText.lastVideoHint)
                        .accessibilityAddTraits([.isButton, .isImage])
                        .accessibilityActions { menuItems }
                        // No Large Content Viewer: the thumbnail is the photo itself, not a label or
                        // symbol the Large Content Viewer would enlarge.
                }
            case .photos:
                if let openPhoto {
                    // Not a `Button`: a button would also send its action when a touch and hold
                    // lifts. The hold has precedence; a tap counts only when it fails, that is,
                    // when the finger lifts sooner. VoiceOver's double tap and Voice Control's
                    // "Tap Last Photo" run the default action, the tap's.
                    thumbnail
                        .contentShape(.rect)
                        .gesture(holdToOpenViewer.exclusively(before: TapGesture().onEnded { openPhoto() }))
                        .sensoryFeedback(Self.holdFeedback, trigger: holds)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Self.label)
                        .accessibilityValue(value)
                        .accessibilityHint(LastPhotoOpensText.photosHint)
                        .accessibilityAddTraits([.isButton, .isImage])
                        .accessibilityAction { openPhoto() }
                        .accessibilityActions { viewerItems }
                }
            case .waitsForCamera:
                thumbnail
                    .contentShape(.rect)
                    .gesture(holdToOpenViewer)
                    .sensoryFeedback(Self.holdFeedback, trigger: holds)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Self.label)
                    .accessibilityValue(
                        Text(verbatim: CaptureMessages.message(forSaved: photos) + " " + LastPhotoOpensText.whenCameraIsDone))
                    .accessibilityAddTraits(.isImage)
                    .accessibilityActions { viewerItems }
            case .none:
                thumbnail
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Self.label)
                    .accessibilityValue(value)
                    .accessibilityAddTraits(.isImage)
            }
        }
    }

    /// Touch and hold, with Photos chosen: opens the viewer directly, with the light haptic and
    /// no menu (decision 148 (a)). Nothing where the viewer can't be opened.
    private var holdToOpenViewer: some Gesture {
        LongPressGesture(minimumDuration: Self.holdDuration).onEnded { _ in
            guard let openViewer else { return }
            holds += 1
            openViewer()
        }
    }

    /// Open Viewer and Photo Details, the accessibility actions with Photos chosen.
    @ViewBuilder private var viewerItems: some View {
        if let openViewer {
            Button(action: openViewer) {
                Label {
                    LastPhotoOpensText.openViewer
                } icon: {
                    Image(systemName: "photo")
                }
            }
        }
        detailsItem
        clearItem
    }

    /// Clear, an accessibility action while there are photos the app no longer holds (issue
    /// #327): Last Photo is then empty until the next photo.
    @ViewBuilder private var clearItem: some View {
        if let clear {
            Button(action: clear) {
                Label {
                    PhotoViewerText.clear
                } icon: {
                    Image(systemName: "xmark.circle")
                }
            }
        }
    }

    /// The slot's name for VoiceOver and Voice Control.
    static var label: Text {
        Text("Last Photo", bundle: .module, comment: "VoiceOver name of the small picture beside the shutter: the last photo taken in this session.")
    }

    /// Open in Photos and Photo Details, the accessibility actions.
    @ViewBuilder private var menuItems: some View {
        if let openPhoto {
            Button(action: openPhoto) {
                Label {
                    Text("Open in Photos", bundle: .module, comment: "Button that opens the Photos app, where the saved photo is. Photos is the system photo library app.")
                } icon: {
                    Image(systemName: "photo.on.rectangle")
                }
            }
        }
        detailsItem
        clearItem
    }

    /// Photo Details, an accessibility action.
    @ViewBuilder private var detailsItem: some View {
        if let showDetails {
            Button(action: showDetails) {
                Label {
                    PhotoViewerText.detailsName(isVideo: recording != nil)
                } icon: {
                    Image(systemName: "info.circle")
                }
            }
        }
    }

    /// The picture with its badge.
    private var thumbnail: some View {
        ZStack(alignment: .bottomTrailing) {
            Group {
                if let image {
                    image.resizable().scaledToFill()
                } else {
                    Image(systemName: recording == nil ? "photo" : "video")
                        .font(.title2)
                        .foregroundStyle(NopeColor.label)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(NopeColor.controlFill)
                }
            }
            .frame(width: Self.side, height: Self.side)
            .clipShape(.rect(cornerRadius: NopeRadius.small))
            // A light ring, so the thumbnail's edge shows against the black row and any scene
            // (issue #68, "Contrast").
            .overlay(RoundedRectangle(cornerRadius: NopeRadius.small).strokeBorder(NopeColor.stripIdle, lineWidth: NopeSize.warningOutline))
            if let recording {
                VideoLengthMark(length: VideoFacts.length(recording.duration))
                    .frame(width: Self.side, height: Self.side, alignment: .bottom)
            }
            if let badge = photos.flatMap(Self.badge(for:)) {
                Image(systemName: badge == .signed ? "checkmark.seal.fill" : "exclamationmark.triangle.fill")
                    .font(.caption2.weight(.bold))
                    // At the accessibility sizes it would cover the picture and a video's length.
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .warningMark(when: badge != .signed, otherwise: AnyShapeStyle(CameraStyle.fact))
                    .padding(NopeSpace.xxs / 2)
                    .background(NopeColor.background, in: .circle)
                    .padding(NopeSpace.xxs / 2)
                    // A video's length is at the bottom, so its badge is at the top.
                    .frame(width: Self.side, height: Self.side, alignment: recording == nil ? .bottomTrailing : .topTrailing)
            }
        }
        .accessibilityIgnoresInvertColors()
    }
}

/// The mark that tells a video from a photo in Last Photo: the length alone, on a backing of its
/// own in the middle of the lower edge, with the signature's badge at the top (the maintainer's
/// decision of 2026-12-30: "just put the time at the bottom in the center. no video icon"; before
/// it a video camera and the length at the top leading corner, issue #22). VoiceOver reads the
/// picture as one element, whose value says that a video was saved.
struct VideoLengthMark: View {
    /// The length, such as "0:12".
    let length: String

    /// Creates the mark.
    ///
    /// - Parameter length: The length.
    init(length: String) {
        self.length = length
    }

    /// The mark. The picture's size is fixed, so the first of these that fits its width is drawn:
    /// the length, the length no larger than at the default text size.
    /// Each has its full size, because the accessibility audit reports a text that may shrink as
    /// clipped at larger text sizes. Only a length too wide for all of them, from ten hours,
    /// shrinks. The text grows to the largest size that leaves room for the signature's badge;
    /// What's in This Video has the length at every size.
    var body: some View {
        ViewThatFits(in: .horizontal) {
            text.fixedSize()
            text.fixedSize().dynamicTypeSize(...DynamicTypeSize.large)
            text.lineLimit(1).minimumScaleFactor(0.5).dynamicTypeSize(...DynamicTypeSize.large)
        }
        .font(.caption2.weight(.semibold))
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .foregroundStyle(NopeColor.label)
        .padding(.horizontal, NopeSpace.xxs / 2)
        .background(NopeColor.background, in: .rect(cornerRadius: NopeRadius.small))
        .padding(NopeSpace.xxs / 2)
        .accessibilityHidden(true)
    }

    /// The length.
    private var text: some View { Text(verbatim: length).monospacedDigit() }
}

/// The words of Last Photo Opens (issue #263; docs/design/release-1.1-final.md, section 35 and
/// strings 518 to 523): the Settings row's choices and explanation, and Last Photo's VoiceOver
/// hint, action and value with Photos chosen. The row's title is ``SettingsText/lastPhotoOpens``.
enum LastPhotoOpensText {
    /// A choice's name, as the menu and the row's value show it: "Photos" (string 518) or
    /// "Viewer" (string 519).
    ///
    /// - Parameter choice: The choice.
    /// - Returns: Its name, localized.
    static func string(_ choice: LastPhotoOpens) -> String {
        switch choice {
        case .photos:
            String(
                localized: LocalizedStringResource(
                    "Last Photo Opens: Photos", defaultValue: "Photos", bundle: SettingsText.bundle,
                    comment: "Choice of Settings › Screen › Last Photo Opens: a tap on Last Photo opens the Photos app, Apple's photo library. Use the name iOS gives Photos in the language."))
        case .viewer:
            String(
                localized: LocalizedStringResource(
                    "Last Photo Opens: Viewer", defaultValue: "Viewer", bundle: SettingsText.bundle,
                    comment: "Choice of Settings › Screen › Last Photo Opens: a tap on Last Photo opens the app's own Last Photo viewer, which shows the photos taken since the app opened."))
        }
    }

    /// The explanation under the row (string 520).
    static let explanation = LocalizedStringResource(
        "Photos: your whole library. Viewer: photos taken since the app opened, with their details and sharing.",
        bundle: SettingsText.bundle,
        comment: "Under the Last Photo Opens row in Settings › Screen. Photos is the system photo library app. Approved by the maintainer, 2026-12-28.")

    /// Last Photo's VoiceOver hint with Photos chosen (string 521).
    static var photosHint: Text {
        Text("Opens the Photos app.", bundle: .module, comment: "VoiceOver hint of the Open Photos button beside the shutter, and of Last Photo when Settings › Last Photo Opens is Photos. Photos is the system photo library app. Approved by the maintainer, 2026-12-31.")
    }

    /// The action that opens the viewer with Photos chosen, also what touch and hold does
    /// (string 522).
    static var openViewer: Text {
        Text("Open Viewer", bundle: .module, comment: "VoiceOver and Voice Control action on Last Photo that opens the app's own viewer when a tap opens Photos (Settings › Last Photo Opens). Also what touch and hold does.")
    }

    /// Added to Last Photo's VoiceOver value with Photos chosen while a countdown, series or
    /// capture is under way (string 523).
    static var whenCameraIsDone: String {
        String(
            localized: "Opens Photos when the camera is done.", bundle: .module,
            comment: "Added to the VoiceOver value of Last Photo while a countdown, series or capture is under way and Settings › Last Photo Opens is Photos: a tap would leave the app and stop the camera, so it isn't a button then.")
    }
}

/// The Last Photo spot while a photo saves, and after its save failed (issue #129;
/// docs/design/release-1.1.md, 3.2 to 3.4, panels 3 and 5 of `capture-status.svg`).
///
/// The photo's own preview from the camera, dimmed 60%, or without one the spot's own fill (the
/// neutral tile). While saving, the system's indeterminate ring sits in the middle; after a
/// failure, the warning triangle does, in the middle of the dimmed picture, so it can't be taken
/// for the corner mark of a saved photo that couldn't be signed. It is one element for VoiceOver,
/// "Last photo, saving" or "Last photo, not saved", with no button trait and no hint: a photo
/// that isn't saved can't be opened. The words carry the state, never the color alone.
struct PendingPhotoTile: View {
    /// The camera's preview of the photo, or `nil` for the neutral tile.
    let preview: Image?

    /// Whether the save failed: the warning mark in place of the ring.
    let isNotSaved: Bool

    /// How many photos are saving, drawn in the ring, or `nil` for one (issue #129, step 3;
    /// design release-1.1.md, 3.4, panel 3b).
    let count: Int?

    /// Whether it is a video that is saving, which VoiceOver says.
    let isVideo: Bool

    /// Creates the tile.
    ///
    /// - Parameters:
    ///   - preview: The camera's preview of the photo, or `nil` for the neutral tile.
    ///   - isNotSaved: Whether the save failed.
    ///   - count: How many photos are saving, from 2, or `nil`.
    ///   - isVideo: Whether it is a video that is saving. Defaults to `false`.
    init(preview: Image?, isNotSaved: Bool, count: Int? = nil, isVideo: Bool = false) {
        self.isVideo = isVideo
        self.preview = preview
        self.isNotSaved = isNotSaved
        self.count = count
    }

    /// How dark the black over the preview is: 60% (design, 3.2), so the white ring keeps at
    /// least 4.5:1 on it (3.3).
    static let previewDimming: Double = 0.6

    /// The not-saved triangle: amber on the dimmed photo, and on the neutral tile the warning's
    /// look for the theme (``WarningMark``). Amber on the tile's own fill was 1.25 to 1.36:1 in
    /// the Hot Pink, Orange and White themes, under the 3:1 a symbol needs; the theme's look puts
    /// it on the warning fill there, and keeps amber with Standard and in Night Mode.
    @ViewBuilder private var notSavedMark: some View {
        let triangle = Image(systemName: "exclamationmark.triangle.fill")
        if preview != nil {
            triangle.foregroundStyle(CameraStyle.warning)
        } else {
            triangle.warningMark()
        }
    }

    /// The tile.
    var body: some View {
        ZStack {
            Group {
                if let preview {
                    preview.resizable().scaledToFill()
                        // Smart Invert leaves the photo alone.
                        .accessibilityIgnoresInvertColors()
                        .overlay { NopeColor.viewfinderPlaceholder.opacity(Self.previewDimming) }
                } else {
                    NopeColor.controlFill
                }
            }
            .frame(width: ThumbnailSlot.side, height: ThumbnailSlot.side)
            .clipShape(.rect(cornerRadius: NopeRadius.small))
            .overlay {
                // The light edge of a photo, as on the saved thumbnail; the neutral tile has none.
                if preview != nil {
                    RoundedRectangle(cornerRadius: NopeRadius.small)
                        .strokeBorder(NopeColor.stripIdle, lineWidth: NopeSize.warningOutline)
                }
            }
            if isNotSaved {
                notSavedMark
                    .font(.title3.weight(.semibold))
                    // The mark stays inside the spot, which can't grow (NopeSize.thumbnail).
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            } else {
                ProgressView()
                    // White on the dimmed photo in every theme (3.3: at least 4.5:1 there); the
                    // theme's text color on the neutral tile's own fill.
                    .tint(ringColor)
                    .overlay {
                        if let count {
                            // The count in the ring, in the system's number format (3.4).
                            Text(count, format: .number)
                                .font(.caption2.weight(.bold).monospacedDigit())
                                .foregroundStyle(ringColor)
                                // The numeral stays inside the ring, which can't grow.
                                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                        }
                    }
            }
        }
        .frame(width: ThumbnailSlot.side, height: ThumbnailSlot.side)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        // The count's words for the Large Content Viewer: the spot can't grow (3.4).
        .accessibilityShowsLargeContentViewer {
            if let count { Label { Self.countLabel(count) } icon: { Image(systemName: "photo.stack") } }
        }
        // The saving tile keeps 1.0.0's spinner identifier, which the UI tests wait on before a
        // test ends (`NopeAppUITests.tearDown`).
        .accessibilityIdentifier(isNotSaved ? "lastPhotoNotSaved" : "Saving…")
    }

    /// The ring's color, and the count's: white on the dimmed photo, the theme's text color on
    /// the neutral tile.
    private var ringColor: Color {
        preview == nil ? NopeColor.label : NopeColor.pictureGuide
    }

    /// The tile's VoiceOver name: not saved, saving a video, saving several, or saving.
    var label: Text {
        if isNotSaved { return Self.notSavedLabel }
        if isVideo { return Text(verbatim: VideoText.saving) }
        return count.map(Self.countLabel) ?? Self.savingLabel
    }

    /// The spot's VoiceOver name, and its Large Content Viewer's words, while several photos save
    /// (design string 10).
    ///
    /// - Parameter count: How many photos are saving, at least 2.
    /// - Returns: The name.
    static func countLabel(_ count: Int) -> Text {
        Text(
            "Saving \(count) photos", tableName: "Honesty", bundle: .module,
            comment: "VoiceOver name and Large Content Viewer words of the small picture beside the shutter while several photos just taken are still being checked and added to the photo library; the number, at least 2, is how many. None of them can be opened yet. Honesty wording: never says they are saved (issue #129, design string 10).")
    }

    /// The spot's VoiceOver name while the photo saves (design string 8).
    static var savingLabel: Text {
        Text(
            "Last photo, saving", tableName: "Honesty", bundle: .module,
            comment: "VoiceOver name of the small picture beside the shutter while the photo just taken is still being checked and added to the photo library. It can't be opened yet. Honesty wording: never says the photo is saved (issue #129, design string 8).")
    }

    /// The spot's VoiceOver name after the photo's save failed (design string 11).
    static var notSavedLabel: Text {
        Text(
            "Last photo, not saved", tableName: "Honesty", bundle: .module,
            comment: "VoiceOver name of the small picture beside the shutter after the photo just taken could not be saved; the message above the picture says why. It can't be opened. Honesty wording (issue #129, design string 11).")
    }

    /// The low-priority VoiceOver announcement when a bracket's save takes longer than a second,
    /// the plural of ``savingAnnouncement`` (the owner, 2026-11-29).
    static var bracketSavingAnnouncement: String {
        String(
            localized: "Photos taken. Saving.", table: "Honesty", bundle: .module,
            comment: "VoiceOver announcement when an exposure bracket's photos were taken and are still being checked and added to the photo library a second later. The result is announced after it. Honesty wording: says only that the photos were taken, never that they are saved (issue #129).")
    }

    /// The announcement for a pending photo whose save is slow: the plural for a bracket.
    ///
    /// - Parameter pending: The pending photo.
    /// - Returns: The announcement.
    static func savingAnnouncement(for pending: PendingPhoto) -> String {
        pending.isBracket ? bracketSavingAnnouncement : savingAnnouncement
    }

    /// The low-priority VoiceOver announcement when a save takes longer than a second (design
    /// string 9; decision 11). It is not shown as text: the ring is its visible form.
    static var savingAnnouncement: String {
        String(
            localized: "Photo taken. Saving.", table: "Honesty", bundle: .module,
            comment: "VoiceOver announcement when a photo was taken and is still being checked and added to the photo library a second later. The result is announced after it. Honesty wording: says only that the photo was taken, never that it is saved (issue #129, design string 9).")
    }
}

/// The brief dimming of the picture when the camera starts an exposure (issue #129;
/// docs/design/release-1.1.md, 3.2): black over the picture only, never the bars or the
/// controls, from clear to ``darkness`` and back in ``length``. With Reduce Motion it is the
/// same dimming as one hold, without animation steps: a change of brightness, not movement.
///
/// When to dim is the model's rule (`CameraModel.exposureDimmings`, `CaptureDimming`): never
/// twice within 0.5 seconds, and never during a burst.
struct PictureDimming: View {
    /// The model's count of dimmings: the picture dims each time it grows.
    let count: Int

    /// Creates the dimming.
    ///
    /// - Parameter count: The model's count of dimmings.
    init(count: Int) {
        self.count = count
    }

    /// How dark the picture gets: 75% black (design, 3.2).
    static let darkness: Double = 0.75

    /// How long one dimming lasts, from clear to dark and back: 0.1 seconds (design, 3.2).
    static let length: Duration = .milliseconds(100)

    /// Whether Reduce Motion is on.
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The black's opacity now.
    @State private var opacity: Double = 0

    /// The dimming under way, cancelled by the next one.
    @State private var dimming: Task<Void, Never>?

    /// The black over the picture.
    var body: some View {
        NopeColor.viewfinderPlaceholder
            .opacity(opacity)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .onChange(of: count) { old, new in
                guard new > old else { return }
                dimming?.cancel()
                dimming = Task { await dim() }
            }
    }

    /// Dims the picture once: up and back down over ``length``, or one hold with Reduce Motion.
    private func dim() async {
        if reduceMotion {
            opacity = Self.darkness
            try? await Task.sleep(for: Self.length)
            opacity = 0
            return
        }
        let half = Self.length / 2
        withAnimation(.linear(duration: half / .seconds(1))) { opacity = Self.darkness }
        try? await Task.sleep(for: half)
        withAnimation(.linear(duration: half / .seconds(1))) { opacity = 0 }
    }
}

/// Open Photos, in the Last Photo spot before the first photo since the app opened
/// (docs/design/device-feedback-1.0.md, section 1): the thumbnail's size and corner, the fill of
/// a control, and the symbol Open in Photos uses. No ring: the ring belongs to a photo. It opens
/// the Photos app where the person left it; the app can't read the library or name a photo, so
/// nothing here says it shows the last photo.
struct OpenPhotosButton: View {
    /// Opens the Photos app.
    let action: () -> Void

    /// Creates the button.
    ///
    /// - Parameter action: Opens the Photos app.
    init(action: @escaping () -> Void) {
        self.action = action
    }

    /// The button's name for VoiceOver, Voice Control and the Large Content Viewer.
    static var label: Text {
        Text("Open Photos", bundle: .module, comment: "Button in the Last Photo spot beside the shutter, before the first photo since the app opened: opens the Photos app. Photos is the system photo library app. Approved by the maintainer, 2026-12-31.")
    }

    /// The button.
    var body: some View {
        Button(action: action) {
            Image(systemName: "photo.on.rectangle")
                .font(.title3.weight(.semibold))
                // The symbol stays inside the spot, which can't grow (NopeSize.thumbnail).
                .iconButtonSymbolSize()
        }
        .buttonStyle(NopeIconButtonStyle(size: ThumbnailSlot.side, cornerRadius: NopeRadius.small))
        .accessibilityLabel(Self.label)
        .accessibilityInputLabels([
            Self.label,
            // Its own key: "Photos" alone is the interval series' picker.
            Text(String(localized: "Open Photos: second name", defaultValue: "Photos", bundle: .module, comment: "Second Voice Control name of the Open Photos button beside the shutter. Photos is the system photo library app.")),
        ])
        .accessibilityHint(
            Text("Opens the Photos app.", bundle: .module, comment: "VoiceOver hint of the Open Photos button beside the shutter, and of Last Photo when Settings › Last Photo Opens is Photos. Photos is the system photo library app. Approved by the maintainer, 2026-12-31."))
        .accessibilityShowsLargeContentViewer {
            Label {
                Self.label
            } icon: {
                Image(systemName: "photo.on.rectangle")
            }
        }
        .accessibilityIdentifier("openPhotos")
    }
}
