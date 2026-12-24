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
        case .appleLog: Text(verbatim: VideoText.shortName(of: .appleLogProRes))
        case .appleLog2: Text(verbatim: VideoText.shortName(of: .appleLog2ProRes))
        case .standard: Text(verbatim: VideoText.name(of: .standard))
        case .hdr: Text(verbatim: VideoText.name(of: .hdrHEVC))
        case .stabilization:
            Text("Stabilization Is Your Choice", tableName: "Honesty", bundle: .module, comment: "Honesty heading: the app steadies a video only when the person turns Stabilization on (issue #22). Honesty wording: a fluent speaker must review every translation before release. Must not claim more, or admit less, than the English. Approved by the maintainer, 2026-12-23.")
        case .noHDR:
            Text("No Video HDR", tableName: "Honesty", bundle: .module, comment: "Honesty heading: the app keeps video HDR off (issue #22). HDR is a common abbreviation. Honesty wording: a fluent speaker must review every translation before release. Must not claim more, or admit less, than the English. Approved by the maintainer, 2026-12-23.")
        case .hdrIsAChoice:
            Text("Video HDR Is Your Choice", tableName: "Honesty", bundle: .module, comment: "Honesty heading, on a device that records HDR video, in place of No Video HDR: the app records HDR only in the format made for it (issue #22, decision V42). HDR is a common abbreviation. Honesty wording: a fluent speaker must review every translation before release. Must not claim more, or admit less, than the English. Draft wording for the Honesty review.")
        case .sound:
            Text("Video Sound", tableName: "Honesty", bundle: .module, comment: "Honesty heading: what happens to the sound of a video (issue #22). Honesty wording: a fluent speaker must review every translation before release. Must not claim more, or admit less, than the English. Approved by the maintainer, 2026-12-23.")
        case .microphone:
            Text("The Microphone Is Used Only in Video", tableName: "Honesty", bundle: .module, comment: "Honesty heading: when the app uses the microphone (issue #22). Video is the camera's mode; use its translation. Honesty wording: a fluent speaker must review every translation before release. Must not claim more, or admit less, than the English. Approved by the maintainer, 2026-12-23.")
        case .temporaryFile:
            Text("A Video Is a Temporary File First", tableName: "Honesty", bundle: .module, comment: "Honesty heading: a recording is a temporary file until it is saved (issue #22). Honesty wording: a fluent speaker must review every translation before release. Must not claim more, or admit less, than the English. Approved by the maintainer, 2026-12-23.")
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
        case .hdr:
            Text(
                "HDR video keeps more light and color than standard video and plays without editing. It is the most processed format: besides noise reduction, sharpening and tone changes, the camera can combine normal and short exposures in each frame, and iOS adds Dolby Vision data that tells a screen how to show it. The app can't turn that off.",
                tableName: "Honesty", bundle: .module,
                comment: "Issue #22, decision V42. Honesty statement under HEVC HDR · Processed, shown only on a device that records it. Dolby Vision and iOS are names. Honesty wording: a fluent speaker must review every translation before release. Must not claim more, or admit less, than the English. Draft wording for the Honesty review.")
        case .stabilization:
            Text(
                "Photivra Nope Camera doesn't ask the camera to steady a video unless you turn on Stabilization. Then the camera crops and warps each frame, and the camera screen says Stabilized.",
                tableName: "Honesty", bundle: .module,
                comment: "Issue #22. Honesty statement under Stabilization Is Your Choice. Stabilization is the name of the app's own switch, and Stabilized is the word on the camera screen; use their translations. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Honesty wording: a fluent speaker must review every translation before release. Must not claim more, or admit less, than the English. Approved by the maintainer, 2026-12-23.")
        case .noHDR:
            Text(
                "Photivra Nope Camera keeps video HDR off and never merges frames itself. The camera's own noise reduction may use more than one frame, and the app can't turn that off.",
                tableName: "Honesty", bundle: .module,
                comment: "Issue #22. Honesty statement under No Video HDR. Keep \"may\": Apple doesn't say how the camera reduces noise in video. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Honesty wording: a fluent speaker must review every translation before release. Must not claim more, or admit less, than the English. Approved by the maintainer, 2026-12-23.")
        case .hdrIsAChoice:
            Text(
                "Photivra Nope Camera keeps video HDR off unless you choose the format HEVC HDR · Processed. The app never merges frames itself. In every format, the camera's own noise reduction may use more than one frame, and the app can't turn that off.",
                tableName: "Honesty", bundle: .module,
                comment: "Issue #22, decision V42. Honesty statement under Video HDR Is Your Choice. HEVC HDR · Processed is the name of a video format; use its translation. Keep \"may\": Apple doesn't say how the camera reduces noise in video. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Honesty wording: a fluent speaker must review every translation before release. Must not claim more, or admit less, than the English. Draft wording for the Honesty review.")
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
        case .drive:
            Text(
                "A video recorded to a drive is written only there. iOS gives the app that one file, and the app sees nothing else on the drive. If the drive is removed too early, the file on it wasn't checked, and it may hold details you turned off.",
                tableName: "Honesty", bundle: .module,
                comment: "Issue #251. Honesty statement under Videos on a Drive, shown only on a device that records to external drives. iOS is Apple's name. Honesty wording: a fluent speaker must review every translation before release. Must not claim more, or admit less, than the English. Approved by the maintainer, 2026-12-23.")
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
