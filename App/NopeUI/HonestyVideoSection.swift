import NopeCore
import SwiftUI

/// The words of the Honesty screen's Video section (issue #22; docs/design/release-1.3.md, section
/// 7). What's in This Video says what a format still processes with the same sentences.
enum HonestyVideoText {
    /// The section's heading, and the title of the row in Settings › Video that opens it.
    static let heading = LocalizedStringResource(
        "What Video Formats Still Process", table: "Honesty", bundle: SettingsText.bundle,
        comment: "Honesty section header, on what the camera still does to a video; also the row on the Video page in Settings that opens it (issue #22). Honesty wording: a fluent speaker must review every translation before release. Must not claim more, or admit less, than the English. Approved by the maintainer, 2026-12-23.")

    /// An entry's heading. A format has the name the camera shows.
    ///
    /// - Parameter row: The entry.
    /// - Returns: The heading.
    static func title(of row: HonestyVideoRow) -> Text {
        switch row {
        case .proResRAW: Text(verbatim: VideoText.name(of: VideoFormat.proResRAW))
        case .appleLog: Text(verbatim: VideoText.shortName(of: .appleLogProRes))
        case .appleLog2: Text(verbatim: VideoText.shortName(of: .appleLog2ProRes))
        case .standard: Text(verbatim: VideoText.name(of: VideoFormat.standard))
        case .stabilization:
            Text("Stabilization Is Your Choice", tableName: "Honesty", bundle: .module, comment: "Honesty heading: the app steadies a video only when the person turns Stabilization on (issue #22). Honesty wording: a fluent speaker must review every translation before release. Must not claim more, or admit less, than the English. Approved by the maintainer, 2026-12-23.")
        case .noHDR:
            Text("No Video HDR", tableName: "Honesty", bundle: .module, comment: "Honesty heading: the app keeps video HDR off (issue #22). HDR is a common abbreviation. Honesty wording: a fluent speaker must review every translation before release. Must not claim more, or admit less, than the English. Approved by the maintainer, 2026-12-23.")
        case .sound:
            Text("Video Sound", tableName: "Honesty", bundle: .module, comment: "Honesty heading: what happens to the sound of a video (issue #22). Honesty wording: a fluent speaker must review every translation before release. Must not claim more, or admit less, than the English. Approved by the maintainer, 2026-12-23.")
        case .microphone:
            Text("The Microphone Is Used Only in Video", tableName: "Honesty", bundle: .module, comment: "Honesty heading: when the app uses the microphone (issue #22). Video is the camera's mode; use its translation. Honesty wording: a fluent speaker must review every translation before release. Must not claim more, or admit less, than the English. Approved by the maintainer, 2026-12-23.")
        case .temporaryFile:
            Text("A Video Is a Temporary File First", tableName: "Honesty", bundle: .module, comment: "Honesty heading: a recording is a temporary file until it is saved (issue #22). Honesty wording: a fluent speaker must review every translation before release. Must not claim more, or admit less, than the English. Approved by the maintainer, 2026-12-23.")
        case .lockScreen:
            Text("Videos From the Lock Screen", tableName: "Honesty", bundle: .module, comment: "Honesty heading: how a video recorded with the Lock Screen camera is kept until it is saved (issue #22). Lock Screen is the name of an iOS feature: use its name in the language. Honesty wording: a fluent speaker must review every translation before release. Must not claim more, or admit less, than the English. Approved by the maintainer, 2026-12-26.")
        case .drive:
            Text("Videos on a Drive", tableName: "Honesty", bundle: .module, comment: "Honesty heading: what happens to a video recorded to an external drive (issue #251). Honesty wording: a fluent speaker must review every translation before release. Must not claim more, or admit less, than the English. Approved by the maintainer, 2026-12-23.")
        }
    }

    /// An entry's statement.
    ///
    /// - Parameter row: The entry.
    /// - Returns: The statement.
    static func text(of row: HonestyVideoRow) -> Text {
        switch row {
        case .proResRAW:
            Text(
                "ProRes RAW keeps the sensor's data, one frame at a time, for an editor to develop. As little processing as the camera allows. While Lens Correction Instructions is on, the file keeps the lens's correction data for your editor. The picture in it is not corrected.",
                tableName: "Honesty", bundle: .module,
                comment: "Issue #22, strings VT11 and VT11a. Honesty statement under ProRes RAW, shown only on a device that records it. Lens Correction Instructions is a switch in Details in Each File: use its translation. Honesty wording: a fluent speaker must review every translation before release. Must not claim more, or admit less, than the English. Approved by the maintainer, 2026-12-26.")
        case .appleLog:
            Text(
                "Apple Log keeps more light and color than standard video, for editing later. The camera still reduces noise and develops each frame before the app receives it, and the app can't turn that off.",
                tableName: "Honesty", bundle: .module,
                comment: "Issue #22. Honesty statement under Apple Log, shown only on a device that records it. Honesty wording: a fluent speaker must review every translation before release. Must not claim more, or admit less, than the English. Approved by the maintainer, 2026-12-23.")
        case .appleLog2:
            Text(
                "Apple Log 2 keeps more light and color than standard video, for editing later. The camera still reduces noise and develops each frame before the app receives it, and the app can't turn that off.",
                tableName: "Honesty", bundle: .module,
                comment: "Issue #22. Honesty statement under Apple Log 2, shown only on a device that records it. Honesty wording: a fluent speaker must review every translation before release. Must not claim more, or admit less, than the English. Approved by the maintainer, 2026-12-23.")
        case .standard:
            Text(
                "The camera processes standard video before the app receives it, with noise reduction, sharpening and tone changes. The app can't turn that off.",
                tableName: "Honesty", bundle: .module,
                comment: "Issue #22. Honesty statement under HEVC · Processed, the name of standard video. Honesty wording: a fluent speaker must review every translation before release. Must not claim more, or admit less, than the English. Approved by the maintainer, 2026-12-23.")
        case .stabilization:
            Text(
                "Photivra Nope Camera doesn't ask the camera to steady a video unless you choose a level in Stabilization. Then the camera crops and warps each frame, and the camera screen says Stabilized and names the level. The Cinematic levels crop more than Standard. Every level also uses optical stabilization on a lens that has it.",
                tableName: "Honesty", bundle: .module,
                comment: "Issue #22. Honesty statement under Stabilization Is Your Choice. Stabilization is the name of the app's own setting, Standard and Cinematic are names of its levels, and Stabilized is the word on the camera screen; use their translations. Optical stabilization is the phone's own steadying of the lens or sensor; the last two sentences rest on Apple's documentation. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Honesty wording: a fluent speaker must review every translation before release. Must not claim more, or admit less, than the English. Approved by the maintainer, 2026-12-28.")
        case .noHDR:
            Text(
                "Photivra Nope Camera keeps video HDR off and never merges frames itself. The camera's own noise reduction may use more than one frame, and the app can't turn that off.",
                tableName: "Honesty", bundle: .module,
                comment: "Issue #22. Honesty statement under No Video HDR. Keep \"may\": Apple doesn't say how the camera reduces noise in video. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Honesty wording: a fluent speaker must review every translation before release. Must not claim more, or admit less, than the English. Approved by the maintainer, 2026-12-23.")
        case .sound:
            Text(
                "Photivra Nope Camera adds no effects to the sound, and turns off wind noise removal where iOS allows it. iOS may still process the sound before the app receives it. Input Gain, on microphones that allow it, changes how loud the sound is recorded.",
                tableName: "Honesty", bundle: .module,
                comment: "Issue #22. Honesty statement under Video Sound. Input Gain is the name of the app's own setting; use its translation. iOS is Apple's name. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Honesty wording: a fluent speaker must review every translation before release. Must not claim more, or admit less, than the English. Approved by the maintainer, 2026-12-23.")
        case .microphone:
            Text(
                "Photivra Nope Camera uses the microphone only in Video, while Sound is on. It listens before you record too, so the level meter can show the sound. That sound isn't kept.",
                tableName: "Honesty", bundle: .module,
                comment: "Issue #22. Honesty statement under The Microphone Is Used Only in Video. Video is the camera's mode and Sound is the app's own switch; use their translations. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Honesty wording: a fluent speaker must review every translation before release. Must not claim more, or admit less, than the English. Approved by the maintainer, 2026-12-23.")
        case .temporaryFile:
            Text(
                "A video is too large to keep in memory, so it is written to a temporary file while you record. The file is deleted once the video is saved. If the app closes before that, the video is lost, and the file is deleted the next time the app opens.",
                tableName: "Honesty", bundle: .module,
                comment: "Issue #22. Honesty statement under A Video Is a Temporary File First. Honesty wording: a fluent speaker must review every translation before release. Must not claim more, or admit less, than the English. Approved by the maintainer, 2026-12-23.")
        case .lockScreen:
            Text(
                "The Lock Screen camera records while the device is locked, so the app can read a video's temporary file then, also with Finish Saving While Locked off. Otherwise it couldn't save the video. If you close that camera while it records, it saves what it can in the short time iOS gives, and the video may be lost.",
                tableName: "Honesty", bundle: .module,
                comment: "Issue #22. Honesty statement under Videos From the Lock Screen. Finish Saving While Locked is the name of the app's own switch; use its translation. iOS is Apple's name. Honesty wording: a fluent speaker must review every translation before release. Must not claim more, or admit less, than the English. Approved by the maintainer, 2026-12-26.")
        case .drive:
            Text(
                "A video recorded to a drive is written only there. iOS gives the app that one file. The app doesn't open or list your other files. It sees the drive's name and free space, and checks whether a file name is taken. If the drive is removed too early, the file on it wasn't checked, and it may hold details you turned off. A drive can keep its own date and time for each file, also while Date and Time Taken is off.",
                tableName: "Honesty", bundle: .module,
                comment: "Issue #251. Honesty statement under Videos on a Drive, shown only on a device that records to external drives. iOS is Apple's name. Honesty wording: a fluent speaker must review every translation before release. Date and Time Taken is a switch in Settings: use its translation. Must not claim more, or admit less, than the English. Approved by the maintainer, 2026-12-26; its last sentence, 2026-12-28.")
        }
    }
}

/// The Honesty screen's Video section: what the camera still does to each video format this device
/// records, then what holds for every video.
struct HonestyVideoSection: View {
    /// The entries to show, from ``HonestyVideoRow/rows(capabilities:offersDrives:)``.
    let rows: [HonestyVideoRow]

    /// Creates the section.
    ///
    /// - Parameter rows: The entries to show.
    init(rows: [HonestyVideoRow]) {
        self.rows = rows
    }

    /// The heading and the entries. The heading's row in Settings › Video scrolls here.
    var body: some View {
        HonestySection {
            ForEach(rows) { row in
                HonestyStatement(title: HonestyVideoText.title(of: row), text: HonestyVideoText.text(of: row))
                    .accessibilityIdentifier("honesty.video.\(row.rawValue)")
            }
        } header: {
            Text(HonestyVideoText.heading)
                .settingsRow(.honestyVideo)
        }
    }
}
