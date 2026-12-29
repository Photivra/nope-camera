import NopeCore
import SwiftUI

/// The words of recording to an external drive, on the camera and in Settings (issue #251;
/// docs/design/release-1.3.md, sections 3 and 8). What became of a recording is a claim, so those
/// words are in `Honesty.xcstrings`.
enum ExternalDriveText {
    // MARK: - The drive

    /// A drive's name, or "External Drive" for one without.
    ///
    /// - Parameter drive: The drive.
    /// - Returns: The name.
    static func name(of drive: ExternalDrive) -> String {
        drive.name.isEmpty
            ? String(localized: "External Drive", bundle: .module, comment: "Stands for the name of a connected external drive that has none (issue #251).")
            : drive.name
    }

    /// "Photos": the choice of both Save To pages that saves to the Photos app.
    static var photosApp: String {
        String(localized: "Save Photos To: Photos", defaultValue: "Photos", bundle: .module, comment: "Choice of Save To of photos and of videos, and the row's value: they are saved to the Photos app, the system photo library (issue #251). Use the name iOS gives Photos in the language.")
    }

    /// The value of both Save To rows in Settings while the chosen drive is missing: files go to
    /// Photos until it is connected again (the maintainer's decision of 2026-12-29).
    static var photosWithoutDrive: String {
        String(localized: "Photos · No drive", bundle: .module, comment: "Value of the Save To rows in Settings, of photos and of videos, while the external drive the person chose isn't connected: files are saved to the Photos app until it is connected again (issue #251). Photos is the name iOS gives its photo library app; use the translation of the choice \"Photos\". Keep it short: it shares a row with the setting's name. Approved by the maintainer, 2026-12-29.")
    }

    /// The value of a Save To row in Settings: where files go now.
    ///
    /// - Parameter place: The place.
    /// - Returns: "Photos", the drive's name, or "Photos · No drive" while the chosen drive is missing.
    static func summary(of place: RecordingPlace) -> String {
        place == .missingDrive ? photosWithoutDrive : name(of: place)
    }

    /// The name of a choice of Save To of videos.
    ///
    /// - Parameter place: The place.
    /// - Returns: "Photos", the drive's name, or "Drive not connected".
    static func name(of place: RecordingPlace) -> String {
        switch place {
        case .device:
            photosApp
        case .drive(let drive): name(of: drive)
        case .missingDrive:
            String(localized: "Drive not connected", bundle: .module, comment: "Name of a choice of Save To in Settings, of photos and of videos: the external drive the person chose isn't connected (issue #251, string VT30). A sentence under it says where files go meanwhile. Approved by the maintainer, 2026-12-29.")
        }
    }

    /// Where something on a drive is: "On T7 Shield".
    ///
    /// - Parameter drive: The drive.
    /// - Returns: The words.
    static func on(_ drive: ExternalDrive) -> String {
        String(localized: "On \(name(of: drive))", table: "Honesty", bundle: .module, comment: "In the Last Photo viewer, on the page of a video or photo that was saved to an external drive: which drive it is on (issue #251, string VT75). The value is the drive's name.")
    }

    // MARK: - The camera

    /// The first value of the format line while recordings go to a drive (strings VT28 to VT30).
    ///
    /// - Parameters:
    ///   - place: Where the recording goes.
    ///   - isRecording: Whether it is being recorded.
    /// - Returns: "Drive", "Recording to" and the drive's name, "Saving to Photos" while the chosen
    ///   drive is missing, or `nil` for the device.
    static func indicator(for place: RecordingPlace, isRecording: Bool) -> String? {
        switch place {
        case .device: nil
        case .drive(let drive) where isRecording: recording(to: drive)
        case .drive:
            String(localized: "Video: Drive", defaultValue: "Drive", bundle: .module, comment: "First value on the camera's video format line: videos are recorded to an external drive. Also after the format at the top of the camera in Photo: photos are saved to one (issue #251, string VT28). Keep it short.")
        // The words photos use for the same thing (the maintainer's decision of 2026-12-29).
        case .missingDrive: PhotoDriveText.savingToPhotosTitle
        }
    }

    /// The symbol beside ``indicator(for:isRecording:)``.
    ///
    /// - Parameters:
    ///   - place: Where the recording goes.
    ///   - isRecording: Whether it is being recorded.
    /// - Returns: An SF Symbol's name, or `nil` for the device.
    static func symbol(for place: RecordingPlace, isRecording: Bool) -> String? {
        switch place {
        case .device: nil
        case .drive: isRecording ? "externaldrive.fill" : "externaldrive"
        case .missingDrive: "externaldrive.badge.xmark"
        }
    }

    /// "Recording to" and the drive's name (string VT29).
    ///
    /// - Parameter drive: The drive.
    /// - Returns: The words.
    static func recording(to drive: ExternalDrive) -> String {
        String(localized: "Recording to \(name(of: drive))", bundle: .module, comment: "First value on the camera's video format line while a video is being recorded to an external drive, and announced by VoiceOver when it starts (issue #251, string VT29). The value is the drive's name.")
    }

    /// Announced when a recording starts.
    ///
    /// - Parameter place: Where it is recorded to.
    /// - Returns: That it started, or to which drive.
    static func started(_ place: RecordingPlace) -> String {
        place.drive.map(recording(to:)) ?? VideoText.started
    }

    // MARK: - Results

    /// Announced when a video is saved to a drive (string VT31).
    ///
    /// - Parameters:
    ///   - drive: The drive.
    ///   - isSigned: Whether the video is signed.
    /// - Returns: The sentence.
    static func saved(to drive: ExternalDrive, isSigned: Bool) -> String {
        isSigned
            ? String(localized: "Video saved to \(name(of: drive)) and signed.", table: "Honesty", bundle: .module, comment: "Announced by VoiceOver when a video was saved to an external drive with a Content Credentials signature (issue #251, string VT31). The value is the drive's name. Honesty wording: says only that it was saved and signed. Approved by the maintainer, 2026-12-23.")
            : String(localized: "Video saved to \(name(of: drive)).", table: "Honesty", bundle: .module, comment: "Announced by VoiceOver when a video was saved to an external drive (issue #251, string VT31). The value is the drive's name. Approved by the maintainer, 2026-12-23.")
    }

    /// "Video Saved Under Another Name".
    static var otherNameTitle: String {
        String(localized: "Video Saved Under Another Name", table: "Honesty", bundle: .module, comment: "Title of the banner on the camera when a video was saved to an external drive, but the file couldn't get the name chosen under Clip Names (issue #251). A sentence under it says so. Approved by the maintainer, 2026-12-23.")
    }

    /// That a file couldn't get the person's clip name. The file's name isn't shown: no interface text
    /// holds one (scripts/check-security.sh, check 15).
    ///
    /// - Parameter place: Where the video was saved.
    /// - Returns: The sentence, or `nil` when it has the name or none was asked for.
    static func otherName(_ place: SavedRecordingPlace) -> String? {
        guard place.isMissingClipName else { return nil }
        return String(localized: "The file couldn't get its clip name. It has the name the device gave it.", table: "Honesty", bundle: .module, comment: "Shown after a video was saved to an external drive, when iOS refused the name chosen under Clip Names (issue #251). Never show the file's name. Approved by the maintainer, 2026-12-23.")
    }

    /// "Mark Good Take".
    static var markGoodTake: String {
        String(localized: "Mark Good Take", table: "Honesty", bundle: .module, comment: "Button on the banner after a video was saved to an external drive under a name of Clip Names: adds letters to the file's name on the drive that mark it as a good take (issue #22). A take is one recording of a scene, as in film making. Approved by the maintainer, 2026-12-28.")
    }

    /// "Video Saved", over the offer to mark a good take.
    static var savedTitle: String {
        String(localized: "Video Saved", table: "Honesty", bundle: .module, comment: "Title of the banner on the camera after a video was saved to an external drive, when it can be marked as a good take (issue #22). Approved by the maintainer, 2026-12-28.")
    }

    /// What the banner says of a good take's mark. No sentence holds the file's name
    /// (scripts/check-security.sh, check 15), only the letters added to it.
    ///
    /// - Parameters:
    ///   - mark: The mark.
    ///   - suffix: What a marked file's name ends with (`ClipNamePattern.goodTakeSuffix`).
    /// - Returns: The title, or `nil` while it is only offered, and the sentence.
    static func words(for mark: GoodTakeMark, suffix: String) -> (title: String?, sentence: String) {
        switch mark {
        case .offered, .marking:
            (nil, String(localized: "Mark Good Take adds \(suffix) to the video's name on the drive.", table: "Honesty", bundle: .module, comment: "Under \"Video Saved\" on the camera (issue #22). Mark Good Take is the button below; use its translation. The placeholder is the letters added, _G. Must not claim more than the English. Approved by the maintainer, 2026-12-28."))
        case .marked:
            (String(localized: "Good Take Marked", table: "Honesty", bundle: .module, comment: "Title of the banner on the camera after a video's file on an external drive was renamed as a good take (issue #22). Approved by the maintainer, 2026-12-28."),
             String(localized: "\(suffix) was added to the video's name on the drive.", table: "Honesty", bundle: .module, comment: "Under \"Good Take Marked\" on the camera (issue #22). The placeholder is the letters added, _G. Never show the file's name. Must not claim more than the English. Approved by the maintainer, 2026-12-28."))
        case .driveNotConnected:
            (goodTakeNotMarked,
             String(localized: "The drive isn't connected, so the video keeps its name. Connect the drive to try again.", table: "Honesty", bundle: .module, comment: "Under \"Good Take Not Marked\" on the camera: the external drive with the video was removed (issue #22). Must not claim more than the English. Approved by the maintainer, 2026-12-28."))
        case .failed:
            (goodTakeNotMarked,
             String(localized: "The video couldn't be renamed, so it keeps its name.", table: "Honesty", bundle: .module, comment: "Under \"Good Take Not Marked\" on the camera: iOS or the drive refused the new name (issue #22). Never show the file's name. Must not claim more than the English. Approved by the maintainer, 2026-12-28."))
        }
    }

    /// "Good Take Not Marked".
    private static var goodTakeNotMarked: String {
        String(localized: "Good Take Not Marked", table: "Honesty", bundle: .module, comment: "Title of the banner on the camera when a video's file on an external drive couldn't be renamed as a good take (issue #22). A sentence under it says why. Approved by the maintainer, 2026-12-28.")
    }

    /// That the app may not use drives (string VT69).
    static var accessDenied: String {
        String(localized: "Photivra Nope Camera isn't allowed to use drives. You can allow it in the Settings app.", table: "Honesty", bundle: .module, comment: "In Settings under Save To, of photos and of videos, and under \"Nothing Recorded\" on the camera: the person hasn't allowed the app to use external drives (issue #251, string VT69). Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Approved by the maintainer, 2026-12-23.")
    }

    // MARK: - Settings

    /// The button that asks iOS for access to drives.
    static var recordToADrive: Text {
        Text("Record to a Drive…", bundle: .module, comment: "Button under Save To of the Video settings: iOS then asks whether the app may use external drives (issue #251).")
    }

    /// That no drive is connected.
    static var noDrive: Text {
        Text("Connect a drive to choose it here.", bundle: .module, comment: "Under Save To, of photos and of videos: the app may use external drives, but none is connected (issue #251).")
    }

    /// Under a drive the system finds unsuitable: the system's reason, where it gives one the app
    /// knows (iOS 27 and later), and otherwise only that the drive isn't recommended.
    ///
    /// - Parameter drive: The drive.
    /// - Returns: The line under the drive's name.
    static func notRecommended(_ drive: ExternalDrive) -> Text {
        switch drive.mainConcern {
        case .encrypted?:
            Text("This drive is encrypted. iOS doesn't recommend it for recording.", bundle: .module, comment: "Under an external drive's name in Save To, of photos and of videos: the system reports that the drive isn't suitable for recording, because the drive is encrypted. It can still be chosen (issue #251). Approved by the maintainer, 2026-12-29.")
        case .unsupportedFormat?:
            Text("iOS doesn't recommend this drive's format for recording. Apple asks for exFAT.", bundle: .module, comment: "Under an external drive's name in Save To, of photos and of videos: the system reports that the drive isn't suitable for recording, because of its file system. exFAT is the name of a file system; don't translate it. It can still be chosen (issue #251). Approved by the maintainer, 2026-12-29.")
        case .slow?:
            Text("iOS finds this drive too slow for recording.", bundle: .module, comment: "Under an external drive's name in Save To, of photos and of videos: the system reports that the drive isn't suitable for recording, because it writes too slowly. It can still be chosen (issue #251). Approved by the maintainer, 2026-12-29.")
        case .speedUnknown?:
            Text("iOS can't tell whether this drive is fast enough for recording.", bundle: .module, comment: "Under an external drive's name in Save To, of photos and of videos: the system reports that the drive isn't suitable for recording, because the system couldn't measure how fast it writes. It can still be chosen (issue #251). Approved by the maintainer, 2026-12-29.")
        case nil:
            Text("iOS doesn't recommend this drive for recording.", bundle: .module, comment: "Under an external drive's name in Save To, of photos and of videos: the system reports that the drive isn't suitable for recording, for example because it is too slow. It can still be chosen (issue #251).")
        }
    }

    /// Where a recording to a drive is kept, and what stays there when a drive is removed.
    static var explanation: Text {
        Text("New videos are saved in the Photos app. If you choose a drive, they are saved only there. Keep it connected until the video is saved. If the drive is missing, videos are saved in the Photos app until it is connected again. If it is full, you can't record. The Lock Screen camera always saves to the Photos app.", tableName: "Honesty", bundle: .module, comment: "Explains Save To of the Video settings (issue #251, decision V7; the maintainer's decision of 2026-12-29 for a missing drive). The Photos app is the system photo library app; the Lock Screen camera is the app's own camera, opened from the Lock Screen. Must not claim more than the English. Approved by the maintainer, 2026-12-29.")
    }

    /// Under the chosen drive in Save To of videos while it is missing: where videos go meanwhile.
    static var missingForVideos: String {
        String(localized: "The drive chosen for videos isn't connected. Until it is, videos are saved to Photos.", table: "Honesty", bundle: .module, comment: "Under the chosen drive in Save To of the Video settings: the external drive isn't connected (issue #251; the maintainer's decision of 2026-12-29). Photos, at the end, is the system photo library app. The same sentence as for photos, for videos. Approved by the maintainer, 2026-12-29.")
    }
}

/// Settings › Video › Save To: this device, or one of the connected drives (issue #251, decision
/// V7; docs/design/release-1.3-ux.md, section 5).
///
/// iOS is asked for access to drives only when the person presses the button here. The choice is
/// dimmed while recording: a recording can't change its place.
struct RecordToSettingsView: View {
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

    /// The places offered, by a drive's identifier: this device first (`nil`), then the connected
    /// drives, and the chosen drive also while it isn't connected.
    ///
    /// - Parameters:
    ///   - drives: The drives.
    ///   - chosen: The chosen drive's identifier, or `nil`.
    /// - Returns: The choices.
    static func choices(_ drives: [ExternalDrive], chosen: String?) -> [String?] {
        let connected = drives.map(\.id)
        let missing = chosen.map { connected.contains($0) ? [] : [$0] } ?? []
        return [nil] + connected + missing
    }

    /// The choices, then what is missing for a drive to be one of them.
    var body: some View {
        let drives = camera.video.drives
        let isRecording = camera.video.state.isActive
        NopeForm {
            Section {
                SettingsChoiceGroup(
                    title: Text(SettingsText.videoRecordTo), selection: settings.videoBinding(\.driveID),
                    choices: Self.choices(drives.connected, chosen: settings.video.driveID)
                ) { id in
                    row(id, in: drives)
                }
                .disabled(isRecording)
                Group {
                    if isRecording { SoundText.stopRecording }
                    ExternalDriveText.explanation
                }
                .font(.footnote)
                .foregroundStyle(CameraStyle.secondaryText)
            }
            DriveAccessSection(
                camera: camera, button: ExternalDriveText.recordToADrive,
                identifier: "\(SettingsID.videoRecordTo.rawValue).findDrives")
        }
        .navigationTitle(Text(SettingsText.videoRecordTo))
        .navigationBarTitleDisplayMode(.inline)
    }

    /// A choice's row.
    ///
    /// - Parameters:
    ///   - id: The drive's identifier, or `nil` for this device.
    ///   - drives: The drives.
    @ViewBuilder private func row(_ id: String?, in drives: ExternalDrivesModel) -> some View {
        if id == nil {
            Text(verbatim: ExternalDriveText.name(of: .device))
        } else if let drive = drives.connected.first(where: { $0.id == id }) {
            if drive.isRecommended {
                Text(verbatim: ExternalDriveText.name(of: drive))
            } else {
                SettingLabel(title: Text(verbatim: ExternalDriveText.name(of: drive)), explanation: ExternalDriveText.notRecommended(drive))
            }
        } else {
            SettingLabel(
                title: Text(verbatim: ExternalDriveText.name(of: .missingDrive)),
                explanation: Text(verbatim: ExternalDriveText.missingForVideos))
        }
    }
}

/// What is missing for a drive to be chosen, under the choices of both Save To pages: the
/// button that asks for access, that access was declined with a way to change that, or that no
/// drive is connected. Nothing once there is a drive.
///
/// iOS is asked for access to drives only when the person presses this button.
struct DriveAccessSection: View {
    /// The camera, for the drives.
    let camera: CameraModel

    /// The button's words.
    let button: Text

    /// The button's accessibility identifier.
    let identifier: String

    /// Opens the app's page in the Settings app.
    @Environment(\.openAppSettings) private var openAppSettings

    /// Creates the section.
    ///
    /// - Parameters:
    ///   - camera: The camera.
    ///   - button: The words of the button that asks for access.
    ///   - identifier: The button's accessibility identifier.
    init(camera: CameraModel, button: Text, identifier: String) {
        self.camera = camera
        self.button = button
        self.identifier = identifier
    }

    /// The section, or nothing.
    var body: some View {
        let drives = camera.video.drives
        if drives.access != .allowed || drives.connected.isEmpty {
            Section { content(drives.access) }
        }
    }

    /// What is missing.
    ///
    /// - Parameter access: The access.
    @ViewBuilder private func content(_ access: DriveAccess) -> some View {
        switch access {
        case .notDetermined:
            Button {
                let camera = camera
                Task { await camera.send(.video(.findDrives)) }
            } label: {
                button
            }
            .accessibilityIdentifier(identifier)
        case .denied:
            Text(verbatim: ExternalDriveText.accessDenied)
            if let openAppSettings {
                Button {
                    openAppSettings()
                } label: {
                    Text("Open Settings", bundle: .module, comment: "Button that opens the app's page in the system Settings app, where camera or photo library access can be allowed.")
                }
            }
        case .allowed:
            ExternalDriveText.noDrive
                .foregroundStyle(CameraStyle.secondaryText)
        }
    }
}
