import NopeCore
import SwiftUI

/// The words for each capture result. The signature and privacy wording lives in
/// `Honesty.xcstrings`; a missing signature is always stated, never hidden (issue #1).
enum CaptureMessages {
    /// The message for a failed capture or save.
    ///
    /// - Parameter error: What went wrong.
    /// - Returns: The message, a whole sentence.
    static func message(for error: CaptureError) -> String {
        switch error {
        case .notRunning:
            String(localized: "No photo was taken: the camera is paused.", bundle: .module, comment: "Shown when the shutter is pressed while the camera is paused.")
        case .configurationFailed, .captureFailed:
            String(localized: "The photo wasn't taken. Try again.", bundle: .module, comment: "Shown when taking a photo failed.")
        case .blankPicture:
            String(localized: "No photo was taken: the camera sent a blank picture.", bundle: .module, comment: "Shown when the camera delivered a completely blank picture, so the app discarded it.")
        case .developmentFailed:
            String(localized: "Not saved: the photo couldn't be developed. Try again.", bundle: .module, comment: "Shown when the app couldn't turn the RAW photo into a HEIF or JPEG file, so nothing was saved. HEIF and JPEG are not mentioned to keep it short.")
        case .metadataNotAllowed:
            String(localized: "Not saved: Photivra Nope Camera couldn't confirm that the photo holds only the details you chose.", table: "Honesty", bundle: .module, comment: "Shown when a finished photo file contained a metadata detail that is not on the privacy list, or couldn't be checked, so the app saved nothing. Honesty and privacy wording. Keep the name the app unchanged, lowercase with its period.")
        case .photosAccessDenied:
            String(localized: "Not saved: nope. isn't allowed to add photos. You can allow it in the Settings app.", bundle: .module, comment: "Shown when the person hasn't allowed the app to add photos to their photo library. Keep the name nope. unchanged, lowercase with its period.")
        case .saveFailed:
            String(localized: "Not saved: the photo library couldn't add the photo. Try again.", bundle: .module, comment: "Shown when the system photo library reported an error while adding the photo.")
        case .bracketNotReady:
            String(localized: "No photos were taken: the camera wasn't ready for the bracket. Try again.", bundle: .module, comment: "Shown when the shutter was pressed with an exposure bracket on, but the camera had not yet measured the exposure the bracket's photos are planned around (for example just after switching lenses), so nothing was taken.")
        case .savingUnavailable:
            String(localized: "Not saved: this version of the app can't save photos.", bundle: .module, comment: "Shown when this build of the app has no way to save photos, for example in a preview.")
        }
    }

    /// The message for a failure reported for several photos that were waiting to be saved
    /// together (issue #129, step 3; design release-1.1.md, 3.4, string 12): how many of them
    /// were not saved, then the first failure's reason after the colon, such as "2 of 3 photos
    /// were not saved: the photo library couldn't add the photo.". One sentence with placeholders,
    /// with plural forms in the catalog ("1 of 3 photos was not saved: …").
    ///
    /// - Parameters:
    ///   - count: How many were not saved, of how many.
    ///   - error: The first failure's error.
    /// - Returns: The message.
    static func message(for count: SaveFailureCount, firstError error: CaptureError) -> String {
        String(
            localized: "\(count.notSaved) of \(count.total) photos were not saved: \(reason(for: error))", table: "Honesty",
            bundle: .module,
            comment: "Shown when several photos were waiting to be saved and some of them could not be saved (issue #129, design string 12). The first number is how many were not saved, the second how many were waiting; the placeholder is the reason for the first one, a clause such as \"the photo library couldn't add the photo.\". Honesty wording: never implies the other photos were not saved.")
    }

    /// The reason for a failure, as the clause after the colon of the message for several photos
    /// (``message(for:firstError:)``): the reason of the error's own message, without "Not
    /// saved:" and without its advice.
    ///
    /// - Parameter error: What went wrong.
    /// - Returns: The clause, ending with a period.
    static func reason(for error: CaptureError) -> String {
        switch error {
        case .notRunning:
            String(localized: "Reason: the camera is paused.", defaultValue: "the camera is paused.", bundle: .module, comment: "The reason after the colon in \"2 of 3 photos were not saved: …\": the camera was paused when a photo was to be taken. Lowercase, it continues the sentence.")
        case .configurationFailed, .captureFailed:
            String(localized: "Reason: a photo wasn't taken.", defaultValue: "a photo wasn't taken.", bundle: .module, comment: "The reason after the colon in \"2 of 3 photos were not saved: …\": taking one of the photos failed. Lowercase, it continues the sentence.")
        case .blankPicture:
            String(localized: "Reason: the camera sent a blank picture.", defaultValue: "the camera sent a blank picture.", bundle: .module, comment: "The reason after the colon in \"2 of 3 photos were not saved: …\": the camera delivered a completely blank picture, so the app discarded it. Lowercase, it continues the sentence.")
        case .developmentFailed:
            String(localized: "Reason: the photo couldn't be developed.", defaultValue: "the photo couldn't be developed.", bundle: .module, comment: "The reason after the colon in \"2 of 3 photos were not saved: …\": the app couldn't turn a RAW photo into a HEIF or JPEG file. Lowercase, it continues the sentence.")
        case .metadataNotAllowed:
            String(localized: "Reason: Photivra Nope Camera couldn't confirm the details.", defaultValue: "Photivra Nope Camera couldn't confirm that the photo holds only the details you chose.", table: "Honesty", bundle: .module, comment: "The reason after the colon in \"2 of 3 photos were not saved: …\": a finished photo file contained a metadata detail that is not on the privacy list, or couldn't be checked, so the app saved nothing of it. Honesty and privacy wording. Keep the name the app unchanged, lowercase with its period.")
        case .photosAccessDenied:
            String(localized: "Reason: nope. isn't allowed to add photos.", defaultValue: "nope. isn't allowed to add photos. You can allow it in the Settings app.", bundle: .module, comment: "The reason after the colon in \"2 of 3 photos were not saved: …\": the person hasn't allowed the app to add photos to their photo library. Keep the name nope. unchanged, lowercase with its period.")
        case .saveFailed:
            String(localized: "Reason: the photo library couldn't add the photo.", defaultValue: "the photo library couldn't add the photo.", bundle: .module, comment: "The reason after the colon in \"2 of 3 photos were not saved: …\": the system photo library reported an error while adding a photo. Lowercase, it continues the sentence.")
        case .bracketNotReady:
            String(localized: "Reason: the camera wasn't ready for the bracket.", defaultValue: "the camera wasn't ready for the bracket.", bundle: .module, comment: "The reason after the colon in \"2 of 3 photos were not saved: …\": the camera had not measured the exposure an exposure bracket is planned around. Lowercase, it continues the sentence.")
        case .savingUnavailable:
            String(localized: "Reason: this version of the app can't save photos.", defaultValue: "this version of the app can't save photos.", bundle: .module, comment: "The reason after the colon in \"2 of 3 photos were not saved: …\": this build of the app has no way to save photos, for example a preview. Lowercase, it continues the sentence.")
        }
    }

    /// The message for saved photos: how many were saved and signed, or, when one isn't signed,
    /// why, as for a single photo. A missing signature is never hidden.
    ///
    /// - Parameter photos: The saved photos: one, or a bracket's frames.
    /// - Returns: The message.
    static func message(forSaved photos: [SavedPhoto]) -> String {
        if let unsigned = photos.first(where: { $0.signature != .signed }) {
            return message(for: unsigned.signature)
        }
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

/// The banner for a failed capture or save (issue #68, "Feedback tiers"; docs/design/BUILD-SPEC.md,
/// 3.7): it stays until it is dismissed or the next photo is saved, takes VoiceOver focus when it
/// appears, and offers one action, Try Again or Open Settings. It sits on the picture's upper
/// edge on solid black inside an amber outline, the sentence leading and the buttons trailing;
/// at accessibility text sizes the buttons go below the sentence, which wraps onto as many lines
/// as it needs.
struct FailureBanner: View {
    /// What went wrong.
    let error: CaptureError

    /// Whether the shutter can take a photo now, for Try Again.
    let canCapture: Bool

    /// Takes the photo again.
    let tryAgain: () -> Void

    /// Hides the banner.
    let dismiss: () -> Void

    /// How far a bracket got when one of its frames couldn't be saved, or `nil`: the banner then
    /// starts with "Bracket stopped: 2 of 3 photos saved." and offers only Dismiss, since taking
    /// the bracket again would save the frames already saved a second time
    /// (docs/design/BRACKETING.md, section 4).
    let failedBracket: BracketProgress?

    /// How many of the photos waiting together were not saved, or `nil` for one photo on its own
    /// (`CameraModel.saveFailures`; issue #129, step 3): the sentence then says "2 of 3 photos
    /// were not saved: …" with the first failure's reason.
    let saveFailures: SaveFailureCount?

    /// Opens Settings, or `nil` when the app can't.
    @Environment(\.openAppSettings) private var openAppSettings

    /// The current text size: at accessibility sizes the buttons go below the sentence.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Whether VoiceOver focus is on the banner.
    @AccessibilityFocusState private var isFocused: Bool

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
        error: CaptureError, canCapture: Bool, tryAgain: @escaping () -> Void, dismiss: @escaping () -> Void,
        failedBracket: BracketProgress? = nil, saveFailures: SaveFailureCount? = nil
    ) {
        self.saveFailures = saveFailures
        self.error = error
        self.canCapture = canCapture
        self.tryAgain = tryAgain
        self.dismiss = dismiss
        self.failedBracket = failedBracket
    }

    /// The banner's sentence: what went wrong, after how far a bracket got.
    private var message: String {
        if let saveFailures { return CaptureMessages.message(for: saveFailures, firstError: error) }
        let reason = CaptureMessages.message(for: error)
        guard let failedBracket else { return reason }
        return "\(BracketText.stopped(failedBracket)) \(reason)"
    }

    /// The banner.
    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: NopeSpace.xs) {
                    sentence
                    HStack(spacing: NopeSpace.xs) {
                        actionButton
                        Spacer(minLength: 0)
                        dismissButton
                    }
                }
            } else {
                HStack(alignment: .center, spacing: NopeSpace.s) {
                    sentence
                    VStack(alignment: .trailing, spacing: NopeSpace.xs) {
                        actionButton
                        dismissButton
                    }
                    .fixedSize()
                }
            }
        }
        .padding(.vertical, NopeSpace.s)
        .padding(.leading, NopeSpace.m)
        .padding(.trailing, NopeSpace.s)
        .nopeBackground(.solid, in: RoundedRectangle(cornerRadius: NopeRadius.large))
        .overlay(RoundedRectangle(cornerRadius: NopeRadius.large).strokeBorder(CameraStyle.warning, lineWidth: NopeSize.warningOutline))
        .accessibilityElement(children: .contain)
        .onAppear { isFocused = true }
        .onChange(of: error) { isFocused = true }
    }

    /// The triangle and what went wrong.
    private var sentence: some View {
        HStack(alignment: .firstTextBaseline, spacing: NopeSpace.s) {
            Image(systemName: "exclamationmark.triangle.fill")
                .warningMark()
                .accessibilityHidden(true)
            Text(verbatim: message)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(NopeColor.label)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityFocused($isFocused)
        }
    }

    /// Hides the banner.
    private var dismissButton: some View {
        BannerDismissButton(action: dismiss)
    }

    /// Try Again or Open Settings, or nothing.
    @ViewBuilder private var actionButton: some View {
        switch failedBracket == nil ? FailureAction(for: error) : nil {
        case .tryAgain:
            Button(action: tryAgain) {
                Text("Try Again", bundle: .module, comment: "Button on the message about a photo that wasn't taken or saved: takes the photo again.")
            }
            .buttonStyle(NopeCapsuleStyle(isCompact: true))
            .disabled(!canCapture)
        case .openSettings:
            if let openAppSettings {
                Button {
                    openAppSettings()
                } label: {
                    Text("Open Settings", bundle: .module, comment: "Button that opens the app's page in the system Settings app, where camera or photo library access can be allowed.")
                }
                .buttonStyle(NopeCapsuleStyle(isCompact: true))
            }
        case nil:
            EmptyView()
        }
    }
}

/// The X that closes a banner on the picture's upper edge: the failure banner's, and Photos
/// couldn't be opened (issue #148).
struct BannerDismissButton: View {
    /// Hides the banner.
    let action: () -> Void

    /// Creates the button.
    ///
    /// - Parameter action: Hides the banner.
    init(action: @escaping () -> Void) {
        self.action = action
    }

    /// The button.
    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark")
                .font(.body.weight(.semibold))
        }
        .buttonStyle(NopeIconButtonStyle(size: NopeSize.capsule))
        .accessibilityLabel(Text("Dismiss", bundle: .module, comment: "Button that closes the message about a photo that wasn't taken or saved."))
        .accessibilityShowsLargeContentViewer {
            Label {
                Text("Dismiss", bundle: .module, comment: "Button that closes the message about a photo that wasn't taken or saved.")
            } icon: {
                Image(systemName: "xmark")
            }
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

/// "Photos couldn't be opened." with the warning symbol, after iOS answered that Photos did not
/// open (issue #148; docs/design/release-1.1.md, section 21, string 148).
///
/// On the camera it is the banner of the "Not saved" messages (``FailureBanner``), in its place
/// and style, with only Dismiss; in the viewer it is one line above the actions, in the same
/// warning style. It doesn't leave on a timer (`PhotosOpenStatus`). The symbol and the words
/// carry it, not the color. Its one announcement is made when iOS answers (``PhotoViewerCover``);
/// after that it is a static text element read before the actions.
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
    let dismiss: () -> Void

    /// Creates the message.
    ///
    /// - Parameters:
    ///   - placement: Where it shows.
    ///   - dismiss: Hides the camera's banner. Defaults to nothing, for the viewer.
    init(placement: Placement, dismiss: @escaping () -> Void = {}) {
        self.placement = placement
        self.dismiss = dismiss
    }

    /// "Photos couldn't be opened." (string 148).
    static var text: String {
        String(
            localized: "Photos couldn't be opened.", table: "Honesty", bundle: .module,
            comment: "Shown in the Last Photo viewer and on the camera, with a warning symbol, when iOS reported that the Photos app did not open after Open in Photos or Open Photos was tapped (design string 148). Photos is the system photo library app. Says only that it did not open. Draft for the Honesty review.")
    }

    /// The message.
    var body: some View {
        HStack(alignment: .center, spacing: NopeSpace.s) {
            sentence
            if placement == .cameraBanner {
                BannerDismissButton(action: dismiss)
                    .fixedSize()
            }
        }
        .padding(.vertical, placement == .cameraBanner ? NopeSpace.s : NopeSpace.xs)
        .padding(.leading, placement == .cameraBanner ? NopeSpace.m : NopeSpace.s)
        .padding(.trailing, NopeSpace.s)
        .nopeBackground(.solid, in: RoundedRectangle(cornerRadius: NopeRadius.large))
        .overlay(RoundedRectangle(cornerRadius: NopeRadius.large).strokeBorder(CameraStyle.warning, lineWidth: NopeSize.warningOutline))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("photosNotOpened")
    }

    /// The triangle and the words, one static element.
    private var sentence: some View {
        HStack(alignment: .firstTextBaseline, spacing: NopeSpace.xs) {
            Image(systemName: "exclamationmark.triangle.fill")
                .warningMark()
                .accessibilityHidden(true)
            Text(verbatim: Self.text)
                .font(.subheadline.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: placement == .cameraBanner ? .infinity : nil, alignment: .leading)
                .foregroundStyle(CameraStyle.warningWords)
        }
        .accessibilityElement(children: .combine)
    }
}

/// The camera's "Photos couldn't be opened." banner, while iOS's last answer to Open Photos or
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

    /// The last photo, which opens the Last Photo viewer.
    case lastPhoto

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
/// without one, a photo symbol. With ``openViewer`` it is a button: a tap opens the Last Photo
/// viewer (docs/design/BUILD-SPEC.md, 3.14). VoiceOver and Voice Control also offer Open in Photos
/// and Photo Details as actions, so both are one action away without opening the viewer; there
/// is no touch-and-hold menu (decision V3).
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
    init(
        photos: [SavedPhoto]?, image: Image? = nil, isBusy: Bool, openViewer: (() -> Void)? = nil,
        openPhoto: (() -> Void)? = nil, showDetails: (() -> Void)? = nil, isSeriesRunning: Bool = false,
        pending: PendingPhoto? = nil, showsFailure: Bool = false, isCapturing: Bool = false, photosSaving: Int = 0
    ) {
        self.photosSaving = photosSaving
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
            hasPhotos: photos != nil, isBusy: isBusy, isSeriesRunning: isSeriesRunning, isCleanView: false,
            canOpenPhotos: openPhoto != nil, pending: pending, showsFailure: showsFailure)
    }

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
            PendingPhotoTile(preview: nil, isNotSaved: false, count: LastPhotoSpot.savingCount(photosSaving))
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

    /// The last saved photo: a button that opens the viewer, or the picture alone.
    @ViewBuilder private var savedPhoto: some View {
        if let photos {
            if let openViewer {
                Button(action: openViewer) { thumbnail }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Self.label)
                    .accessibilityValue(Text(verbatim: CaptureMessages.message(forSaved: photos)))
                    .accessibilityHint(PhotoViewerText.lastPhotoHint)
                    .accessibilityAddTraits([.isButton, .isImage])
                    .accessibilityActions { menuItems }
                    // No Large Content Viewer: the thumbnail is the photo itself, not a label or
                    // symbol the Large Content Viewer would enlarge.
            } else {
                thumbnail
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Self.label)
                    .accessibilityValue(Text(verbatim: CaptureMessages.message(forSaved: photos)))
                    .accessibilityAddTraits(.isImage)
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
        if let showDetails {
            Button(action: showDetails) {
                Label {
                    Text("Photo Details", bundle: .module, comment: "Button and VoiceOver action on the last-photo thumbnail: shows the facts read back from the photo the app just saved.")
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
                    Image(systemName: "photo")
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
            if let badge = photos.flatMap(Self.badge(for:)) {
                Image(systemName: badge == .signed ? "checkmark.seal.fill" : "exclamationmark.triangle.fill")
                    .font(.caption2.weight(.bold))
                    .warningMark(when: badge != .signed, otherwise: AnyShapeStyle(CameraStyle.fact))
                    .padding(NopeSpace.xxs / 2)
                    .background(NopeColor.background, in: .circle)
                    .padding(NopeSpace.xxs / 2)
            }
        }
        .accessibilityIgnoresInvertColors()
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

    /// Creates the tile.
    ///
    /// - Parameters:
    ///   - preview: The camera's preview of the photo, or `nil` for the neutral tile.
    ///   - isNotSaved: Whether the save failed.
    ///   - count: How many photos are saving, from 2, or `nil`.
    init(preview: Image?, isNotSaved: Bool, count: Int? = nil) {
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

    /// The tile's VoiceOver name: not saved, saving several, or saving.
    private var label: Text {
        if isNotSaved { return Self.notSavedLabel }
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
        Text("Open Photos", bundle: .module, comment: "Button in the Last Photo spot beside the shutter, before the first photo since the app opened: opens the Photos app. Photos is the system photo library app. Draft for the Honesty review.")
    }

    /// The button.
    var body: some View {
        Button(action: action) {
            Image(systemName: "photo.on.rectangle")
                .font(.title3.weight(.semibold))
        }
        .buttonStyle(NopeIconButtonStyle(size: ThumbnailSlot.side, cornerRadius: NopeRadius.small))
        .accessibilityLabel(Self.label)
        .accessibilityInputLabels([
            Self.label,
            // Its own key: "Photos" alone is the interval series' picker.
            Text(String(localized: "Open Photos: second name", defaultValue: "Photos", bundle: .module, comment: "Second Voice Control name of the Open Photos button beside the shutter. Photos is the system photo library app.")),
        ])
        .accessibilityHint(
            Text("Opens the Photos app.", bundle: .module, comment: "VoiceOver hint of the Open Photos button beside the shutter. Photos is the system photo library app. Draft for the Honesty review."))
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
