import NopeCore
import SwiftUI

/// The first screen before camera access is asked (issue #68, "First run"; docs/design/BUILD-SPEC.md,
/// 3.8, figures `first-run` and `first-run-light`): the app's name, three statements about what it
/// does, and Continue, which shows the system camera prompt in context. A note says Photos access
/// is asked the first time a photo is saved, with Learn More under it (Help's topic
/// `camera-access`). It follows the system's light or dark appearance.
///
/// The statements are honesty claims, so they live in `Honesty.xcstrings`; the second says that
/// photos can be cryptographically signed, and that signing is the person's choice and off until
/// they turn it on (issues #80 and #139; `docs/design/release-1.1.md`, section 16). At large text sizes
/// the text scrolls and Continue stays pinned below it, full width, so nothing is clipped.
struct FirstRunView: View {
    /// Asks for camera access.
    let requestAccess: () -> Void

    /// Creates the first-run screen.
    ///
    /// - Parameter requestAccess: Asks for camera access; called by Continue.
    init(requestAccess: @escaping () -> Void) {
        self.requestAccess = requestAccess
    }

    /// The name, the statements and Continue.
    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: NopeSpace.xxl) {
                    // The app's name as a heading in the system font: interface text, not the
                    // wordmark (AGENTS.md, "Name and wordmark").
                    Text(verbatim: "nope.")
                        .font(.largeTitle.bold())
                        // Without the period for VoiceOver: the audit flags "nope." as not
                        // human-readable; the name is read the same way.
                        .accessibilityLabel(Text(verbatim: "nope"))
                        .accessibilityAddTraits(.isHeader)
                    VStack(alignment: .leading, spacing: NopeSpace.l) {
                        statement(
                            Text(
                                "Photos with as little processing as this phone allows.", tableName: "Honesty", bundle: .module,
                                comment: "First-run statement 1 of 3. Must not claim more than the English: as little processing as the phone allows, never zero. Honesty wording: a fluent speaker must review every translation before release. On iPad the English names the iPad, and on other devices it says \"device\"; translate each variant. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0."))
                        statement(
                            Text(
                                "You can cryptographically sign each photo and video, so anyone can check that the file hasn't changed since it was signed. Signing is off until you turn it on.",
                                tableName: "Honesty", bundle: .module,
                                comment: "First-run statement 2 of 3: signing is the person's choice and off by default. \"Cryptographically\" is said here, at the first mention of signing on the screen. Must not claim more than the English: the signature shows whether the file changed after it was signed, not who took the photo. Honesty wording: a fluent speaker must review every translation before release. Approved by the maintainer, 2026-12-23."))
                        statement(
                            Text(
                                "Photivra Nope Camera never connects to the internet and collects nothing about you.", tableName: "Honesty", bundle: .module,
                                comment: "First-run statement 3 of 3. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Must not claim more than the English. Honesty wording: a fluent speaker must review every translation before release. \"Collects\" matches the Honesty heading No Data Collected: the app keeps settings and presets on the device, but sends nothing. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0."))
                    }
                    VStack(alignment: .leading, spacing: 0) {
                        Text(
                            "Next, iOS asks for camera access. Photos access is asked the first time you save.", bundle: .module,
                            comment: "Note under Continue on the first-run screen. iOS is a product name; keep it unchanged.")
                            .foregroundStyle(CameraStyle.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                        // Help's topic `camera-access`, under the explanation (manual-1.1.md, 20.4).
                        LearnMoreLink(screen: .cameraAccess)
                    }
                    .font(.footnote)
                    Spacer(minLength: 0)
                }
                .padding(NopeSpace.l)
                .frame(maxWidth: NopeSize.pictureStackMaxWidth + 2 * NopeSpace.l, minHeight: proxy.size.height, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
            // Continue stays pinned below the scrolling text, so it is always in reach.
            .safeAreaInset(edge: .bottom, spacing: 0) {
                Button(action: requestAccess) {
                    Text("Continue", bundle: .module, comment: "Button on the first-run screen: goes on to the system camera access prompt.")
                }
                .buttonStyle(NopePrimaryActionStyle())
                .frame(maxWidth: NopeSize.pictureStackMaxWidth)
                .padding(.horizontal, NopeSpace.l)
                .padding(.vertical, NopeSpace.s)
                .frame(maxWidth: .infinity)
                .background(NopeColor.pageStyle)
            }
        }
    }

    /// One statement, with no symbol, as in the design.
    ///
    /// - Parameter text: The statement.
    private func statement(_ text: Text) -> some View {
        text
            .font(.title3.weight(.semibold))
            .fixedSize(horizontal: false, vertical: true)
    }
}
