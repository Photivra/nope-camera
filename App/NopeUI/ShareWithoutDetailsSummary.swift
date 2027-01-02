import NopeCore
import SwiftUI

/// The words of the share step and the summary (issue #132; docs/design/release-1.1.md, 7.3,
/// 7.4 and 7.7; strings 31 to 34, 51, 104 to 109, 238 to 240 and 242).
enum ShareText {
    /// "Share…", the viewer's button (string 104).
    static var share: Text {
        Text("Share…", bundle: .module, comment: "Button in the Last Photo viewer that shares the photo shown, as the When Sharing setting says (issue #132, string 104).")
    }

    /// "Share", the confirming button of the location confirmation (string 31b).
    static var shareAction: Text {
        Text("Share", tableName: "Honesty", bundle: .module, comment: "Button in the confirmation shown before sharing a file that holds its location: shares it as saved (issue #132, string 31b).")
    }

    /// "Cancel".
    static var cancel: Text {
        Text("Cancel", bundle: .module, comment: "Button that closes the share step or the location confirmation without sharing (issue #132).")
    }

    /// The location confirmation's title: one file (string 31b) or a pair (string 238).
    ///
    /// - Parameter fileCount: How many files are shared.
    /// - Returns: The title.
    static func locationTitle(fileCount: Int) -> Text {
        fileCount > 1
            ? Text("These files include their location.", tableName: "Honesty", bundle: .module, comment: "Confirmation before sharing a RAW pair as saved when its files hold where the photo was taken (issue #132, string 238). Share and Cancel follow.")
            : Text("This file includes its location.", tableName: "Honesty", bundle: .module, comment: "Confirmation before sharing a photo as saved when its file holds where the photo was taken (issue #132, string 31b). Share and Cancel follow.")
    }

    /// "Share a Copy", the share step's title (string 108).
    static var stepTitle: Text {
        Text("Share a Copy", bundle: .module, comment: "Title of the share step, where the person chooses what to share (issue #132, string 108).")
    }

    /// "Continue" (string 108).
    static var proceed: Text {
        Text("Continue", bundle: .module, comment: "Button in the share step and the summary that goes on to the system's share sheet (issue #132, string 108).")
    }

    /// "Choose one to continue.", under Continue before a choice (string 240).
    static var chooseOne: Text {
        Text("Choose one to continue.", bundle: .module, comment: "Under the dimmed Continue button of the share step before an option is chosen, and its VoiceOver hint (issue #132, string 240).")
    }

    /// "Share Without Optional Details", the first option of the step (string 31).
    static var withoutOptionalDetails: Text {
        Text("Share Without Optional Details", tableName: "Honesty", bundle: .module, comment: "First option of the share step: share a copy with the optional details removed (issue #132, string 31). \"Optional details\" are the details people choose on the Details in Each File page; use the same words. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0.")
    }

    /// What the first option shares (string 31).
    static var withoutOptionalDetailsExplanation: Text {
        Text("A copy with the optional details removed. It has no date and no signature.", tableName: "Honesty", bundle: .module, comment: "Under Share Without Optional Details in the share step (issue #132, string 31). Must not claim more than the English: the copy has no date and no signature. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0.")
    }

    /// "As Saved", the second option of the step (string 102's name).
    static var asSaved: Text {
        WhenSharingText.name(.asSaved)
    }

    /// What the second option shares (string 31).
    static var asSavedExplanation: Text {
        Text("Every detail in the file, and its signature.", tableName: "Honesty", bundle: .module, comment: "Under As Saved in the share step (issue #132, string 31): the file is shared as it is. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0.")
    }

    /// The note under the choices and on the summary (string 105).
    static var note: Text {
        Text("The app or place you send it to keeps its own copy. The photo in Photos is not changed.", tableName: "Honesty", bundle: .module, comment: "Note in the share step and the summary (issue #132, string 105). Photos is the system photo library app. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0.")
    }

    /// "File name", the row's title (string 51).
    static var fileName: Text {
        Text("File name", tableName: "Honesty", bundle: .module, comment: "Row title in the share step and the summary; its value is the name the shared file will have (issue #132, string 51).")
    }

    /// The note under the file name (string 51).
    static var fileNameNote: Text {
        Text("The name holds the date and time only when the file itself holds them.", tableName: "Honesty", bundle: .module, comment: "Note under the file name in the share step and the summary (issues #132 and #133, string 51). Must not claim more than the English. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0.")
    }

    /// The file name row's VoiceOver label (string 242): a random name read letter by letter is
    /// slow and of no use, so the label says which kind it is and the name is the value.
    ///
    /// - Parameter name: The name.
    /// - Returns: The label.
    static func fileNameLabel(_ name: ExportFileName) -> Text {
        name.isDated
            ? Text("File name, with the date and time", tableName: "Honesty", bundle: .module, comment: "VoiceOver label of the file name row when the name holds the photo's date and time (issue #133, string 242).")
            : Text("File name, random", tableName: "Honesty", bundle: .module, comment: "VoiceOver label of the file name row when the name is random (issue #133, string 242).")
    }

    /// The file names of a share: the name with each file's extension, such as
    /// `8F3K2QXD.dng, 8F3K2QXD.heic`.
    ///
    /// - Parameters:
    ///   - name: The name.
    ///   - formats: The files' formats.
    /// - Returns: The names, joined.
    static func fileNames(_ name: ExportFileName, formats: [PhotoFormat]) -> String {
        formats.map(name.fileName(for:)).joined(separator: ", ")
    }

    /// The summary's title (string 109).
    static var summaryTitle: Text {
        WhenSharingText.name(.withoutOptionalDetails)
    }

    /// "In the Copy", the heading of the rows (string 109).
    static var inTheCopy: Text {
        Text("In the Copy", tableName: "Honesty", bundle: .module, comment: "Heading of the summary's rows: what the copy without optional details holds (issue #132, string 109).")
    }

    /// "Removed" (string 109): the saved file held the detail and the copy doesn't.
    static var removed: Text {
        Text("Removed", tableName: "Honesty", bundle: .module, comment: "Value of a summary row: the saved file held this detail and the copy doesn't (issue #132, string 109).")
    }

    /// "Not in the file" (string 109): the saved file didn't hold the detail.
    static var notInTheFile: Text {
        Text("Not in the file", tableName: "Honesty", bundle: .module, comment: "Value of a summary row: the saved file didn't hold this detail, so there was nothing to remove (issue #132, string 109).")
    }

    /// "Signature", the summary's row after the details.
    static var signature: Text {
        Text("Signature", tableName: "Honesty", bundle: .module, comment: "Summary row: the Content Credentials signature of the saved file (issue #132).")
    }

    /// Why the copy isn't signed (string 32), when the saved file was.
    static var notSigned: Text {
        Text("The copy is not signed: a signature does not survive a change to the file.", tableName: "Honesty", bundle: .module, comment: "Under the summary's Signature row when the saved file was signed (issue #132, string 32). Must not claim more than the English. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0.")
    }

    /// "What Stays in the File" (string 109).
    static var whatStays: Text {
        Text("What Stays in the File", tableName: "Honesty", bundle: .module, comment: "Heading in the summary above what no copy can remove (issue #132, string 109).")
    }

    /// What stays (string 33).
    static var whatStaysBody: Text {
        Text("Color and size data that the file needs to open can point to the phone model, and possibly to the individual phone. Every camera sensor also leaves a faint, unique noise pattern in the picture. With enough of your photos, forensic tools can match them to the same camera. No app can fully remove it. The picture itself is not changed.", tableName: "Honesty", bundle: .module, comment: "Summary, under What Stays in the File (issue #132, string 33). The sensor sentences are the Honesty screen's wording of the same claim; translate them the same way. Must not claim more than the English. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0.")
    }

    /// "Making the copy…" (string 239).
    static var makingCopy: Text {
        Text("Making the copy…", tableName: "Honesty", bundle: .module, comment: "Shown with a progress ring while the copy without optional details is made (issue #132, string 239).")
    }

    /// "Close", the only action after a failure (string 239).
    static var close: Text {
        Text("Close", tableName: "Honesty", bundle: .module, comment: "The only button after a share failed: closes the screen (issue #132, string 239).")
    }

    /// Why Share… is unavailable (string 106): the viewer's note line on the photo and Share…'s
    /// VoiceOver hint.
    static var unavailableSentence: String {
        String(
            localized: "Photivra Nope Camera no longer holds this photo's file. Share it from Photos; When Sharing does not apply there.",
            table: "Honesty", bundle: .module,
            comment: "Note line on the photo in the Last Photo viewer while Share… is dimmed, and Share…'s VoiceOver hint (issue #132, string 106). Photos is the system photo library app; When Sharing is the setting's name. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0.")
    }
}

/// The summary of a copy without optional details: one row per optional detail in the order
/// of the Details in Each File page, "Removed" or "Not in the file"; Signature, with string 32
/// when the saved file was signed; the file name; and What Stays in the File
/// (docs/design/release-1.1.md, 7.4 and 7.7; figure `release-1.1/share-copy.svg`, panel C).
///
/// Each row reads as label and value ("Location, not in the file"), and goes label above value
/// at the largest text sizes (``DetailRow``).
struct ShareWithoutDetailsSummary: View {
    /// The summary.
    let summary: ShareWithoutDetails.Summary

    /// Creates the summary's sections.
    ///
    /// - Parameter summary: The summary.
    init(summary: ShareWithoutDetails.Summary) {
        self.summary = summary
    }

    /// The rows in the order of the Details in Each File page: Location, then the others.
    private var rows: [ShareWithoutDetails.Summary.Row] {
        MetadataItem.offeredInSettings.compactMap { item in summary.rows.first { $0.item == item } }
    }

    /// The sections.
    var body: some View {
        Section {
            ForEach(rows, id: \.item) { row in
                DetailRow(
                    title: Text(PrivacySettingsView.title(of: row.item)),
                    value: row.wasInSavedFile ? ShareText.removed : ShareText.notInTheFile)
                    .accessibilityIdentifier("share.summary.\(row.item.rawValue)")
            }
            DetailRow(
                title: ShareText.signature,
                value: summary.savedWasSigned ? ShareText.removed : ShareText.notInTheFile,
                note: summary.savedWasSigned ? ShareText.notSigned : nil)
                .accessibilityIdentifier("share.summary.signature")
            ShareFileNameRow(name: summary.name, formats: summary.formats)
        } header: {
            ShareText.inTheCopy
        }
        Section {
            ShareText.whatStaysBody
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("share.summary.whatStays")
            // Privacy rule (AGENTS.md, "An entry the policy doesn't name"): an entry the app doesn't
            // recognize is kept, so the summary names it, as Every Tag does for the saved file.
            if !summary.unrecognizedEntryNames.isEmpty {
                DetailRow(
                    title: TagRow.control(.notRecognized),
                    value: Text(verbatim: UnrecognizedEntryText.list(of: summary.unrecognizedEntryNames))
                        .typesettingLanguage(.explicit(Locale.Language(identifier: "zxx"))))
                    .accessibilityIdentifier("share.summary.notRecognized")
            }
        } header: {
            ShareText.whatStays
        }
    }
}

/// The file name row (string 51): "File name", the names, and the note. VoiceOver reads the
/// kind of name as the label and the name as the value (string 242).
struct ShareFileNameRow: View {
    /// The name.
    let name: ExportFileName

    /// The files' formats.
    let formats: [PhotoFormat]

    /// Creates the row.
    ///
    /// - Parameters:
    ///   - name: The name.
    ///   - formats: The files' formats.
    init(name: ExportFileName, formats: [PhotoFormat]) {
        self.name = name
        self.formats = formats
    }

    /// The row. A file name is not language ('zxx' is the BCP 47 code for no linguistic
    /// content), so the system must not hyphenate it: at the largest text sizes it showed
    /// hyphens that are not in the name ("KHDSGX-" / "UT.dng"). Marked as no language, the name
    /// breaks between characters instead.
    var body: some View {
        let names = ShareText.fileNames(name, formats: formats)
        DetailRow(
            title: ShareText.fileName,
            value: Text(verbatim: names).typesettingLanguage(.explicit(Locale.Language(identifier: "zxx"))),
            note: ShareText.fileNameNote)
            .accessibilityLabel(ShareText.fileNameLabel(name))
            .accessibilityValue(Text(verbatim: names))
            .accessibilityHint(ShareText.fileNameNote)
            .accessibilityIdentifier("share.fileName")
    }
}
