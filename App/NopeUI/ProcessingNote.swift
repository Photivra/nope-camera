import NopeCore
import SwiftUI

/// The processing note of a lens without Bayer RAW (issue #80; docs/design/BUILD-SPEC.md, 3.2),
/// opened from the "Processed" marker: what the phone does on this lens, then what the app does.
///
/// Two sections, each paragraph its own row, so VoiceOver reads them one at a time and the form
/// scrolls between them at the largest text sizes:
/// - **What the Phone Does on This Lens**: the phone's camera processes the file before the app
///   receives it, and the app can't turn that off (AVFoundation offers no switch for a processed
///   photo's pipeline). Then the lens's distortion correction as the camera reports it
///   (`Lens/distortionCorrection`), with the app's Distortion Correction setting applied. No processing step is named unless it is verified.
/// - **What the App Does**: nothing more to this lens's file (`PhotoSaver` saves the camera's file
///   as it is); HEIF and JPEG copies developed from a RAW get no tone curve (issue #353; the app's
///   `DevelopmentConfig`), and, with a picture style in use, that style (issue #362).
///
/// The wording is a processing claim, so it lives in `Honesty.xcstrings` (AGENTS.md, "Honesty
/// wording is kept apart"); it is a draft for the Honesty review (BUILD-SPEC.md, section 5).
struct ProcessingNote: View {
    /// Whether the lens lets the app turn off distortion correction.
    let distortionCorrection: DistortionCorrection

    /// Whether a picture style is in use for the copies developed from a RAW (issue #362).
    let appliesPictureStyle: Bool

    /// Creates the note.
    ///
    /// - Parameters:
    ///   - distortionCorrection: Whether the lens lets the app turn off distortion correction.
    ///   - appliesPictureStyle: Whether a picture style is in use for the copies developed from a RAW.
    init(distortionCorrection: DistortionCorrection, appliesPictureStyle: Bool = false) {
        self.distortionCorrection = distortionCorrection
        self.appliesPictureStyle = appliesPictureStyle
    }

    /// The note's two sections.
    var body: some View {
        Section {
            Group {
                byThePhone
                Self.distortion(distortionCorrection)
            }
            .lineLimit(nil)
            .fixedSize(horizontal: false, vertical: true)
        } header: {
            Text(
                "What the Phone Does on This Lens", tableName: "Honesty", bundle: .module,
                comment: "Heading in the processing note of a lens that can't save RAW: what the phone's camera does to the file. Honesty wording: a fluent speaker must review every translation before release. On iPad the English names the iPad, and on other devices it says \"device\"; translate each variant. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0.")
        }
        Section {
            Group {
                byTheApp
                if appliesPictureStyle { Self.pictureStyle }
            }
                .lineLimit(nil)
                .fixedSize(horizontal: false, vertical: true)
        } header: {
            Text(
                "What the App Does", tableName: "Honesty", bundle: .module,
                comment: "Heading in the processing note of a lens that can't save RAW: what the app itself does to the file. Honesty wording: a fluent speaker must review every translation before release.")
        }
    }

    /// The phone's processing, in one sentence.
    private var byThePhone: Text {
        Text(
            "The phone's camera processes this file before Photivra Nope Camera receives it. The app can't turn that processing off.",
            tableName: "Honesty", bundle: .module,
            comment: "Processing note of a lens that can't save RAW. Must not name any processing step: it says only that the phone processes the file and that the app can't turn it off. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0. Honesty wording: a fluent speaker must review every translation before release. On iPad the English names the iPad, and on other devices it says \"device\"; translate each variant.")
    }

    /// What the app does to this lens's file and to the copies it develops from a RAW.
    private var byTheApp: Text {
        Text(
            "Nothing more to this lens's file. By default, copies developed from its RAW get no tone curve, noise reduction, sharpening or local tone mapping.",
            tableName: "Honesty", bundle: .module,
            comment: "Processing note of a lens that can't save RAW: the app adds no processing to this lens's file, and what it does to copies developed from a RAW (no tone curve, issue #353). \"By default\": the Tone Curve with LUTs setting can add a tone curve to copies with a LUT. RAW is a file format name. Must not claim more than the English. Approved by the maintainer, 2026-12-21. Honesty wording: a fluent speaker must review every translation before release.")
    }

    /// The sentence shown while a picture style is in use: the lens's own file is never styled.
    static var pictureStyle: Text {
        Text(
            "A LUT is in use, so those copies also get it. A file from this lens never does.",
            tableName: "Honesty", bundle: .module,
            comment: "Processing note of a lens that can't save RAW, while the person has a LUT in use (issue #362): the LUT goes on the HEIF and JPEG copies developed from a RAW, never on this lens's own file. Must not claim more than the English. Draft wording: the maintainer approved it with \"picture style\" in place of \"LUT\" on 2026-12-21. Honesty wording: a fluent speaker must review every translation before release.")
    }

    /// Whether a lens lets the app turn off distortion correction, and whether the app does, in
    /// plain words. Also used in the photo's details.
    ///
    /// - Parameter correction: The lens's distortion correction, with the app's Distortion
    ///   Correction setting applied (`CameraModel.selectedLensDistortionCorrection`).
    /// - Returns: The sentence.
    static func distortion(_ correction: DistortionCorrection) -> Text {
        switch correction {
        case .turnedOff:
            Text(
                "Distortion correction: this lens lets apps turn it off, and Photivra Nope Camera does.",
                tableName: "Honesty", bundle: .module,
                comment: "Processing note and photo details: the lens lets the app turn off the camera's geometric distortion correction, which reshapes the picture. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Must not claim more than the English. Honesty wording: a fluent speaker must review every translation before release.")
        case .leftOn:
            Text(
                "Distortion correction: this lens lets apps turn it off, and Photivra Nope Camera leaves it on because Distortion Correction is on in Settings.",
                tableName: "Honesty", bundle: .module,
                comment: "Processing note and photo details: the lens lets the app turn off the camera's geometric distortion correction, which reshapes the picture, and the person turned on the Distortion Correction setting, so the app asked for the correction. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. \"Distortion Correction\" is the setting's name. Must not claim more than the English: the app asks for the correction, the camera applies it. Honesty wording: a fluent speaker must review every translation before release. Approved by the maintainer, 2026-12-21.")
        case .notSwitchable:
            Text(
                "Distortion correction: this lens doesn't let apps turn it off or report whether it's used, so its photos may be corrected for lens distortion.",
                tableName: "Honesty", bundle: .module,
                comment: "Processing note and photo details: the lens offers no switch for the camera's geometric distortion correction, which reshapes the picture. Keep \"may\": it isn't known whether the correction is applied. Honesty wording: a fluent speaker must review every translation before release.")
        }
    }
}
