import NopeCore
import SwiftUI

/// The words of saving photos to an external drive, on the camera and in Settings (issue #251). What
/// becomes of a photo is a claim, so those words are in `Honesty.xcstrings`.
enum PhotoDriveText {
    // MARK: - The camera

    /// "Saving to Photos", the chip while photos meant for a drive go to Photos.
    static var savingToPhotosTitle: String {
        String(localized: "Saving to Photos", table: "Honesty", bundle: .module, comment: "Warning chip on the camera: the person chose an external drive for photos, but the drive can't take them, so they are saved to the Photos app instead (issue #251). Also the first value on the camera's video format line while the drive chosen for videos isn't connected, so videos are saved to the Photos app. Photos is the system photo library app. A sentence says why. Approved by the maintainer, 2026-12-26, and for videos, 2026-12-29.")
    }

    /// Why photos meant for a drive are in Photos.
    ///
    /// - Parameter problem: What keeps them from the drive.
    /// - Returns: The sentences.
    static func sentence(for problem: PhotoDriveProblem) -> String {
        switch problem {
        case .notConnected:
            String(localized: "The drive chosen for photos isn't connected. Until it is, photos are saved to Photos.", table: "Honesty", bundle: .module, comment: "Under \"Saving to Photos\" on the camera, and under the chosen drive in Save To: the external drive isn't connected (issue #251). Photos, at the end, is the system photo library app. Approved by the maintainer, 2026-12-26.")
        case .accessDenied:
            String(localized: "Photivra Nope Camera isn't allowed to use drives, so photos are saved to Photos. You can change that under Save To in Settings.", table: "Honesty", bundle: .module, comment: "Under \"Saving to Photos\" on the camera: the person chose an external drive, but the app has no access to drives (issue #251). Keep \"Photivra Nope Camera\" unchanged. Photos is the system photo library app; Save To is the name of a page in the app's own Settings. Approved by the maintainer, 2026-12-26, and the setting's new name, 2026-12-28.")
        case .full:
            String(localized: "The last photo didn't fit on the drive. It is in Photos.", table: "Honesty", bundle: .module, comment: "Under \"Saving to Photos\" on the camera: the external drive had no room for the photo, so it was saved to the Photos app (issue #251). Approved by the maintainer, 2026-12-26.")
        case .failed:
            String(localized: "The last photo couldn't be saved to the drive. It is in Photos.", table: "Honesty", bundle: .module, comment: "Under \"Saving to Photos\" on the camera: writing to the external drive failed, so the photo was saved to the Photos app (issue #251). Approved by the maintainer, 2026-12-26.")
        }
    }

    /// The result of photos saved to a drive, "Photo saved to T7. Signed.": the drive, then whether
    /// they are signed, and if not, why.
    ///
    /// - Parameters:
    ///   - drive: The drive every one of the photos is on.
    ///   - count: How many photos were saved.
    ///   - signature: Their signature: when one isn't signed, that one's.
    /// - Returns: Two sentences.
    static func saved(to drive: ExternalDrive, count: Int, signature: SignatureStatus) -> String {
        let name = ExternalDriveText.name(of: drive)
        let place =
            count > 1
            ? String(localized: "\(count) photos saved to \(name).", table: "Honesty", bundle: .module, comment: "Announced by VoiceOver when several photos of one press were saved to an external drive (issue #251). The number is at least 2; the value is the drive's name. A sentence about the signature follows. The plural of \"Photo saved to\", which the maintainer approved on 2026-12-27.")
            : String(localized: "Photo saved to \(name).", table: "Honesty", bundle: .module, comment: "Announced by VoiceOver when a photo was saved to an external drive (issue #251). The value is the drive's name. A sentence about the signature follows. Approved by the maintainer, 2026-12-27.")
        return place + " " + sentence(for: signature)
    }

    /// Whether a photo is signed, as a sentence of its own: the second half of
    /// `CaptureMessages.message(for:)`, in the same words.
    ///
    /// - Parameter signature: The photo's signature.
    /// - Returns: The sentence.
    private static func sentence(for signature: SignatureStatus) -> String {
        switch signature {
        case .signed:
            PhotoViewerText.signedWord + "."
        case .unsigned(.turnedOff):
            String(localized: "Not signed: signing is off in Settings.", table: "Honesty", bundle: .module, comment: "Follows \"Photo saved to\" and an external drive's name: the person turned signing off (issue #251). The words of \"Saved. Not signed: signing is off in Settings.\"; use the same translation. Never imply the photo is signed.")
        case .unsigned(.unavailable):
            String(localized: "Not signed: this version of the app can't sign photos.", table: "Honesty", bundle: .module, comment: "Follows \"Photo saved to\" and an external drive's name: this build of the app has no signer (issue #251). The words of \"Saved. Not signed: this version of the app can't sign photos.\"; use the same translation. Never imply the photo is signed.")
        case .unsigned(.failed):
            String(localized: "Not signed: the signature couldn't be created.", table: "Honesty", bundle: .module, comment: "Follows \"Photo saved to\" and an external drive's name: creating the signature failed (issue #251). The words of \"Saved. Not signed: the signature couldn't be created.\"; use the same translation. Never imply the photo is signed.")
        case .unsigned(.signedFileFailedCheck):
            String(localized: "Not signed: the signed file didn't pass the check.", table: "Honesty", bundle: .module, comment: "Follows \"Photo saved to\" and an external drive's name: the signed file failed the app's final check, so the unsigned file was saved (issue #251). The words of \"Saved. Not signed: the signed file didn't pass the check.\"; use the same translation. Never imply the photo is signed.")
        }
    }

    /// "Drive Almost Full", the chip while few photos fit on the drive they are saved to.
    static var almostFullTitle: String {
        String(localized: "Drive Almost Full", bundle: .module, comment: "Warning chip on the camera: the external drive photos are saved to has room for only a few more (issue #251).")
    }

    /// How many photos fit on the drive, and where the others go.
    ///
    /// - Parameter warning: The warning about the drive.
    /// - Returns: The sentences.
    static func almostFull(_ warning: StorageWarning) -> String {
        switch warning {
        case .low(let photosThatFit):
            String(localized: "Photos that still fit on the drive: about \(photosThatFit). One that doesn't fit is saved to Photos.", table: "Honesty", bundle: .module, comment: "Explanation of the Drive Almost Full warning on the camera (issue #251). The number is an estimate of how many more photos, with the chosen formats, fit on the external drive. Photos, at the end, is the system photo library app. Approved by the maintainer, 2026-12-26.")
        case .full:
            String(localized: "The next photo may not fit on the drive. One that doesn't fit is saved to Photos.", table: "Honesty", bundle: .module, comment: "Explanation of the Drive Almost Full warning on the camera when the estimate leaves no room for another photo on the external drive (issue #251). Photos, at the end, is the system photo library app. Approved by the maintainer, 2026-12-26.")
        }
    }

    // MARK: - Last Photo

    /// Under "On T7 Shield", for a photo the app holds no preview of.
    static var noPreview: String {
        String(localized: "There is no preview of this photo here. To see it in full, open it from the drive.", table: "Honesty", bundle: .module, comment: "In the Last Photo viewer, on the page of a photo that was saved to an external drive and whose preview the app doesn't hold (issue #251). The drive's name is above it. Approved by the maintainer, 2026-12-26.")
    }

    /// Why Share… is unavailable for a photo on a drive: `ShareText.unavailableSentence` sends the
    /// person to Photos, where it isn't.
    static var shareUnavailable: String {
        String(localized: "Photivra Nope Camera no longer holds this photo's file. Share it from the drive; When Sharing does not apply there.", table: "Honesty", bundle: .module, comment: "Note line on a photo in the Last Photo viewer while Share… is dimmed, and Share…'s VoiceOver hint, when the photo was saved to an external drive (issue #251). When Sharing is the setting's name. Keep \"Photivra Nope Camera\" unchanged. Approved by the maintainer, 2026-12-26.")
    }

    /// The note in the share step and the summary, for a photo on a drive.
    static var shareNote: Text {
        Text("The app or place you send it to keeps its own copy. The photo on the drive is not changed.", tableName: "Honesty", bundle: .module, comment: "Note in the share step and the summary, when the photo was saved to an external drive (issue #251). Approved by the maintainer, 2026-12-26.")
    }

    /// What Clear does when a photo or video of Last Photo is on a drive, its VoiceOver hint.
    static var clearHint: Text {
        Text(
            verbatim: String(
                localized: "Removes the photos Photivra Nope Camera no longer holds from Last Photo. They stay in Photos and on the drive.",
                table: "Honesty", bundle: .module,
                comment: "VoiceOver hint of Clear in the Last Photo viewer when some of the photos or videos were saved to an external drive (issue #251). Keep \"Photivra Nope Camera\" unchanged. \"Photos\" is the system photo library app. Must not claim more than the English. Approved by the maintainer, 2026-12-26."))
    }

    /// "Writing to the Drive", a timing in What's in This Photo.
    static var savingTiming: Text {
        Text("Writing to the Drive", bundle: .module, comment: "Timing in the photo details: writing the files to the external drive (issue #251).")
    }

    // MARK: - Settings

    /// The name of a choice of Save To.
    ///
    /// - Parameters:
    ///   - id: The drive's identifier, or `nil` for Photos.
    ///   - connected: The connected drives.
    /// - Returns: "Photos", the drive's name, or "Drive not connected".
    static func name(ofChoice id: String?, connected: [ExternalDrive]) -> String {
        guard let id else {
            return ExternalDriveText.photosApp
        }
        return ExternalDriveText.name(of: connected.first { $0.id == id }.map(RecordingPlace.drive) ?? .missingDrive)
    }

    /// The value of Save To of photos in Settings: where photos go now.
    ///
    /// - Parameters:
    ///   - id: The chosen drive's identifier, or `nil` for Photos.
    ///   - connected: The connected drives.
    /// - Returns: "Photos", the drive's name, or "Photos · No drive" while the chosen drive is missing.
    static func summary(ofChoice id: String?, connected: [ExternalDrive]) -> String {
        guard let id else { return ExternalDriveText.photosApp }
        return ExternalDriveText.summary(of: connected.first { $0.id == id }.map(RecordingPlace.drive) ?? .missingDrive)
    }

    /// The button that asks iOS for access to drives.
    static var saveToADrive: Text {
        Text("Save to a Drive…", bundle: .module, comment: "Button under Save To of photos in Settings: iOS then asks whether the app may use external drives (issue #251).")
    }

    /// Where photos for a drive are kept, and when they go to Photos after all.
    static var explanation: Text {
        Text("New photos are saved in the Photos app. If you choose a drive, they are saved only there. If the drive is missing or full, or you use the Lock Screen camera, they still go to the Photos app.", tableName: "Honesty", bundle: .module, comment: "Explains Save To of photos in Settings (issue #251; the maintainer's decisions of 2026-12-26). The Photos app is the system photo library app. Must not claim more than the English. Approved by the maintainer, 2026-12-28.")
    }
}

/// Settings › Photos › Save To: Photos, or one of the connected drives (issue #251; the maintainer's
/// decisions of 2026-12-26).
///
/// iOS is asked for access to drives only when the person presses the button here.
struct SavePhotosToSettingsView: View {
    /// The settings.
    let settings: NopeSettings

    /// The camera, for the drives.
    let camera: CameraModel

    /// Creates the page.
    ///
    /// - Parameters:
    ///   - settings: The settings.
    ///   - camera: The camera.
    init(settings: NopeSettings, camera: CameraModel) {
        self.settings = settings
        self.camera = camera
    }

    /// The choices, then what is missing for a drive to be one of them.
    var body: some View {
        let connected = camera.video.drives.connected
        let chosen = settings.save.photoDriveID
        NopeForm {
            Section {
                SettingsChoiceGroup(
                    title: Text(SettingsText.savePhotosTo),
                    selection: Binding(get: { settings.save.photoDriveID }, set: { settings.setPhotoDrive($0) }),
                    choices: RecordToSettingsView.choices(connected, chosen: chosen)
                ) { id in
                    row(id, connected: connected)
                }
                PhotoDriveText.explanation
                    .font(.footnote)
                    .foregroundStyle(CameraStyle.secondaryText)
            }
            DriveAccessSection(
                camera: camera, button: PhotoDriveText.saveToADrive,
                identifier: "\(SettingsID.savePhotosTo.rawValue).findDrives")
        }
        .navigationTitle(Text(SettingsText.savePhotosTo))
        .navigationBarTitleDisplayMode(.inline)
    }

    /// A choice's row, with what to know about its drive.
    ///
    /// - Parameters:
    ///   - id: The drive's identifier, or `nil` for Photos.
    ///   - connected: The connected drives.
    @ViewBuilder private func row(_ id: String?, connected: [ExternalDrive]) -> some View {
        let name = Text(verbatim: PhotoDriveText.name(ofChoice: id, connected: connected))
        let drive = connected.first { $0.id == id }
        if id != nil, drive == nil {
            SettingLabel(title: name, explanation: Text(verbatim: PhotoDriveText.sentence(for: .notConnected)))
        } else if let drive, !drive.isRecommended {
            SettingLabel(title: name, explanation: ExternalDriveText.notRecommended(drive))
        } else {
            name
        }
    }
}
