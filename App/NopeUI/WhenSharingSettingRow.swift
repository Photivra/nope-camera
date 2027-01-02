import NopeCore
import SwiftUI

/// The words of When Sharing (issue #132; docs/design/release-1.1.md, 7.2; strings 101 to 103).
enum WhenSharingText {
    /// The name of a choice (string 102), shown on the page and as the row's value.
    ///
    /// - Parameter choice: The choice.
    /// - Returns: Its name.
    static func name(_ choice: WhenSharing) -> Text {
        switch choice {
        case .asSaved:
            Text(
                "As Saved", bundle: .module,
                comment: "When Sharing choice and the row's value: Share… in the app shares the file as it was saved, with every detail and its signature (issue #132). The default. Approved by the maintainer, 2026-12-31.")
        case .withoutOptionalDetails:
            Text(
                "Without Optional Details", bundle: .module,
                comment: "When Sharing choice and the row's value: Share… in the app shares a copy with the optional details removed (issue #132). \"Optional details\" are the details people choose on the Details in Each File page; use the same words. Approved by the maintainer, 2026-12-31.")
        case .askEachTime:
            Text(
                "Ask Each Time", bundle: .module,
                comment: "When Sharing choice and the row's value: Share… in the app asks each time whether to share the file as saved or a copy without optional details (issue #132). Approved by the maintainer, 2026-12-31.")
        }
    }

    /// The footer of the page (string 103): what each choice shares, and its limits.
    static let footer = Text(
        "As Saved shares the file as it is, with every detail in it and its signature. Without Optional Details shares a copy with those details removed. The copy has no date and no signature, so it suits publishing, not a record. Every camera sensor also leaves a faint, unique noise pattern in the picture. With enough of your photos, forensic tools can match them to the same camera. No app can fully remove it. This applies to Share in Photivra Nope Camera, not to sharing from the Photos app.",
        tableName: "Honesty", bundle: .module,
        comment: "Footer of the When Sharing page (issue #132, string 103). As Saved and Without Optional Details are the names of the choices; use their translations. The sensor sentences are the Honesty screen's wording of the same claim; translate them the same way. Share is the name of the app's button. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Must not claim more than the English: the copy has no date and no signature; the sensor pattern can't be removed by any app; the setting doesn't change sharing from the Photos app. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0.")
}

/// The When Sharing page: the three choices and the footer (docs/design/release-1.1.md, 7.2;
/// figure `release-1.1/share-copy.svg`, panel A).
///
/// The choices are an inline picker, so each is a button with the selected trait on the
/// current one and a checkmark, never color alone (7.6). The footer is one element after them,
/// in a row of its own so it follows Dynamic Type, as on the Fast Shutter page. The page renders
/// `NopeSettings.whenSharing` and changes it only through `NopeSettings.setWhenSharing(_:)`.
struct WhenSharingSettingsView: View {
    /// The person's settings.
    let settings: NopeSettings

    /// Where Settings is, to scroll to a row search opened, or `nil`.
    @Environment(SettingsNavigation.self) private var navigation: SettingsNavigation?

    /// Creates the page.
    ///
    /// - Parameter settings: The person's settings.
    init(settings: NopeSettings) {
        self.settings = settings
    }

    /// The choices and the footer.
    var body: some View {
        NopeForm {
            Section {
                // Only the choices: the page's title names them (issue #220, finding 3.1).
                SettingsChoiceGroup(
                    title: Text(SettingsText.whenSharing),
                    selection: Binding(get: { settings.whenSharing }, set: { settings.setWhenSharing($0) }),
                    choices: WhenSharing.allCases
                ) { choice in
                    WhenSharingText.name(choice)
                        .accessibilityIdentifier("settings.whenSharing.\(choice.rawValue)")
                }
            }
            Section {
                WhenSharingText.footer
                    .font(.footnote)
                    .accessibilityIdentifier("settings.whenSharing.footer")
            }
        }
        .navigationTitle(Text(SettingsText.whenSharing))
        .modifier(SettingsScrollTarget(navigation: navigation, page: .whenSharing))
    }
}
