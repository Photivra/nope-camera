import NopeCore
import SwiftUI

/// The words of recording to an external drive, on the camera and in Settings (issue #251;
/// docs/design/release-1.3.md, sections 3 and 8). What became of a recording is a claim, so those
/// words are in `Honesty.xcstrings`.
enum DriveText {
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

    /// The value of Record To in Settings: where videos are recorded to.
    ///
    /// - Parameter place: The place.
    /// - Returns: "This iPhone", the drive's name, or "Drive not connected".
    static func name(of place: RecordingPlace) -> String {
        switch place {
        case .device:
            String(localized: "This iPhone", bundle: .module, comment: "Choice of Record To in the video settings: videos are recorded on this device and saved to Photos (issue #251). Has an iPad variation: This iPad.")
        case .drive(let drive): name(of: drive)
        case .missingDrive:
            String(localized: "Drive not connected", bundle: .module, comment: "First value on the camera's video format line, and the value of Record To in Settings: the external drive chosen for videos isn't connected, so nothing can be recorded (issue #251, string VT30).")
        }
    }

    // MARK: - The camera

    /// The first value of the format line while recordings go to a drive (strings VT28 to VT30).
    ///
    /// - Parameters:
    ///   - place: Where the recording goes.
    ///   - isRecording: Whether it is being recorded.
    /// - Returns: "Drive", "Recording to" and the drive's name, "Drive not connected", or `nil` for
    ///   the device.
    static func indicator(for place: RecordingPlace, isRecording: Bool) -> String? {
        switch place {
        case .device: nil
        case .drive(let drive) where isRecording: recording(to: drive)
        case .drive:
            String(localized: "Video: Drive", defaultValue: "Drive", bundle: .module, comment: "First value on the camera's video format line: videos are recorded to an external drive (issue #251, string VT28). Keep it short.")
        case .missingDrive: name(of: place)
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
            ? String(localized: "Video saved to \(name(of: drive)) and signed.", table: "Honesty", bundle: .module, comment: "Announced by VoiceOver when a video was saved to an external drive with a Content Credentials signature (issue #251, string VT31). The value is the drive's name. Honesty wording: says only that it was saved and signed. Draft for the Honesty review.")
            : String(localized: "Video saved to \(name(of: drive)).", table: "Honesty", bundle: .module, comment: "Announced by VoiceOver when a video was saved to an external drive (issue #251, string VT31). The value is the drive's name. Draft for the Honesty review.")
    }

    /// The name a video has on the drive, after ``saved(to:isSigned:)``.
    ///
    /// - Parameter name: The file's name.
    /// - Returns: The sentence.
    static func fileName(_ name: String) -> String {
        String(localized: "Its name is \(name).", bundle: .module, comment: "Announced by VoiceOver after \"Video saved to\" a drive, while Clip Names is on: the video's file name, such as Kitchen_T3.mov (issue #251).")
    }

    /// "Video Saved Under Another Name".
    static var otherNameTitle: String {
        String(localized: "Video Saved Under Another Name", table: "Honesty", bundle: .module, comment: "Title of the banner on the camera when a video was saved to an external drive, but the file couldn't get the name chosen under Clip Names (issue #251). A sentence under it gives the name it has. Draft for the Honesty review.")
    }

    /// That a file couldn't get the person's clip name, and the name it has.
    ///
    /// - Parameter place: Where the video was saved.
    /// - Returns: The sentence, or `nil` when it has the name or none was asked for.
    static func otherName(_ place: SavedRecordingPlace) -> String? {
        guard place.isMissingClipName, case .drive(_, let fileName, _) = place else { return nil }
        return String(localized: "The file couldn't get its clip name. On the drive it is \(fileName).", table: "Honesty", bundle: .module, comment: "Shown after a video was saved to an external drive, when iOS refused the name chosen under Clip Names (issue #251). The value is the name the file has, such as IMG_0012.MOV. Draft for the Honesty review.")
    }

    /// That the app may not use drives (string VT69).
    static var accessDenied: String {
        String(localized: "Photivra Nope Camera isn't allowed to use drives. You can allow it in the Settings app.", table: "Honesty", bundle: .module, comment: "In Settings under Record To, and under \"Nothing Recorded\" on the camera: the person hasn't allowed the app to use external drives (issue #251, string VT69). Keep \"Photivra Nope Camera\" unchanged: it is the app's full name.")
    }

    // MARK: - Settings

    /// The button that asks iOS for access to drives.
    static var recordToADrive: Text {
        Text("Record to a Drive…", bundle: .module, comment: "Button under Record To in the video settings: iOS then asks whether the app may use external drives (issue #251).")
    }

    /// That no drive is connected.
    static var noDrive: Text {
        Text("No drive is connected.", bundle: .module, comment: "Under Record To in the video settings: the app may use external drives, but none is connected (issue #251).")
    }

    /// Under a drive the system finds unsuitable.
    static var notRecommended: Text {
        Text("iOS doesn't recommend this drive for recording.", bundle: .module, comment: "Under an external drive's name in the video settings: the system reports that the drive isn't suitable for recording, for example because it is too slow. It can still be chosen (issue #251).")
    }

    /// Where a recording to a drive is kept, and what stays there when a drive is removed.
    static var explanation: Text {
        Text("Videos recorded to a drive are saved only there, not in Photos. Keep the drive connected until the video is saved.", tableName: "Honesty", bundle: .module, comment: "Explains Record To in the video settings (issue #251, decision V7). Photos is the name of the iOS app. Must not claim more than the English. Draft for the Honesty review.")
    }
}

/// Settings › Video › Record To: this device, or one of the connected drives (issue #251, decision
/// V7; docs/design/release-1.3-ux.md, section 5).
///
/// iOS is asked for access to drives only when the person presses the button here. The choice is
/// dimmed while recording: a recording can't change its place.
struct RecordToSettingsView: View {
    /// The settings.
    let settings: NopeSettings

    /// The camera, for the drives.
    let camera: CameraModel

    /// Opens the app's page in the Settings app.
    @Environment(\.openAppSettings) private var openAppSettings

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
                    DriveText.explanation
                }
                .font(.footnote)
                .foregroundStyle(CameraStyle.secondaryText)
            }
            if drives.access != .allowed || drives.connected.isEmpty {
                Section { access(drives) }
            }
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
            Text(verbatim: DriveText.name(of: .device))
        } else if let drive = drives.connected.first(where: { $0.id == id }) {
            if drive.isRecommended {
                Text(verbatim: DriveText.name(of: drive))
            } else {
                SettingLabel(title: Text(verbatim: DriveText.name(of: drive)), explanation: DriveText.notRecommended)
            }
        } else {
            SettingLabel(
                title: Text(verbatim: DriveText.name(of: .missingDrive)),
                explanation: Text(verbatim: VideoText.sentence(for: .driveNotConnected)))
        }
    }

    /// The button that asks for access, that it was declined with a way to change that, or that no
    /// drive is connected.
    ///
    /// - Parameter drives: The drives.
    @ViewBuilder private func access(_ drives: ExternalDrivesModel) -> some View {
        switch drives.access {
        case .notDetermined:
            Button {
                let camera = camera
                Task { await camera.send(.video(.findDrives)) }
            } label: {
                DriveText.recordToADrive
            }
            .accessibilityIdentifier("\(SettingsID.videoRecordTo.rawValue).findDrives")
        case .denied:
            Text(verbatim: DriveText.accessDenied)
            if let openAppSettings {
                Button {
                    openAppSettings()
                } label: {
                    Text("Open Settings", bundle: .module, comment: "Button that opens the app's page in the system Settings app, where camera or photo library access can be allowed.")
                }
            }
        case .allowed:
            DriveText.noDrive
                .foregroundStyle(CameraStyle.secondaryText)
        }
    }
}
