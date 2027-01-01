import NopeCore
import SwiftUI

extension EnvironmentValues {
    /// The app's numeric App Store ID, from which the About screen builds its Rate or Review
    /// link, or `nil` while there is none, which hides the row and its search entry
    /// (`docs/store/STORE-PAGE-PLAN.md`, section 12). ``AboutScreen/appStoreID`` by default; the
    /// app's UI tests set a test id, or simulate none, in Debug builds
    /// (`-NopeSimulatedAppStoreID <digits>` or `none`).
    @Entry public var appStoreID: String? = AboutScreen.appStoreID

    /// The build About describes: the version, the build number and the recorded source commit
    /// (issue #203). ``AboutScreen/mainBuildInfo``, read from the app's Info.plist, by default;
    /// the app's UI tests simulate a build's commit in Debug builds
    /// (`-NopeSimulatedSourceCommit <hash>`, `modified` or `none`).
    @Entry public var buildInfo: BuildInfo = AboutScreen.mainBuildInfo
}

/// About and licenses: the version, the source commit the build was made from (issue #203), the
/// GPL-3.0-only license text, the project's notices
/// (including the Adobe DNG notice) and where the source code is.
///
/// The first section (`docs/design/release-1.1.md`, section 42) reads "1.1.0 (build 7)" in the
/// Version row, then Built from Commit with the short commit, a link that hands the commit's
/// `https` address to the system, and the full hash under it as selectable text, so the system's
/// own selection copies it (no clipboard code). With uncommitted changes the value says so; with
/// no commit recorded (a build started from Xcode) the row is plain text, "Not recorded". The
/// footer says what the value is, and that it is not proof that the app on the device matches
/// that source (AGENTS.md, "Honesty": the wording never claims more than is true). The
/// section ends with the copyright line, "© 2026–2027" and the holder (issue #209; design,
/// section 43): the holder from the bundled notice's own line, and the years from 2026 to the
/// current year on the device's clock when the screen is shown, so the line needs no new build in
/// a new year.
///
/// The license and notice texts are bundled copies of the repository's `LICENSE` and `NOTICE`
/// (`Resources/GPL-3.0.txt` and `Resources/NOTICE.txt`); a unit test keeps them identical. They
/// are legal texts, shown exactly as written and not translated (AGENTS.md, "Keep every
/// notice"). The privacy policy and the source address are links: tapping one hands its `https`
/// address to the system, which opens it in the browser. The app itself makes no network
/// request and has no web view (AGENTS.md, "Prevention first"). App Review Guideline 5.1.1(i)
/// asks for the privacy policy to be reachable within the app.
///
/// The Feedback section (issue #144; `docs/design/release-1.1.md`, section 14), between Source
/// Code and App Store, has two rows. Send Feedback hands the system one mail link to the project's
/// address (`FeedbackMessage`) when the person taps it: the mail app opens a draft with a subject
/// and two lines, the app's version and the system's version, which the person can edit or
/// delete. The app sends nothing itself and links no mail framework. If the system reports that
/// the link did not open (no mail app, or none set up to take it), the address appears under the
/// row as selectable text, with one sentence, until About is closed or a later tap opens the mail
/// app; copying is the system's own text selection, with no clipboard code (AGENTS.md,
/// "Prevention first"). Report a Problem on GitHub is a plain `https` link to the project's
/// issues, like the source code address.
///
/// The last section, App Store, has one link, Rate or Review, that hands the App Store's
/// write-review address to the system, which opens the App Store. It is a plain link the person
/// taps: the app never asks for a rating, uses no StoreKit review request, and stores nothing
/// about whether the row was tapped (`docs/store/STORE-PAGE-PLAN.md`, section 12). The section
/// shows only once ``appStoreID`` is set, so no dead link ships.
struct AboutScreen: View {
    /// The app's numeric App Store ID ("Apple ID" in App Store Connect, App Information), or
    /// `nil` until the app's App Store record exists. It is not secret. While it is `nil` the
    /// Rate or Review row is hidden, and `scripts/check-app-store-id.sh`, run before each release,
    /// fails.
    nonisolated static let appStoreID: String? = "6838151647"

    /// The App Store's write-review address for an App Store ID:
    /// `https://apps.apple.com/app/id<ID>?action=write-review`.
    ///
    /// The `action=write-review` form is not verified until it can be opened for a live app; it
    /// is a device check after the first release (`docs/TESTING.md`).
    ///
    /// - Parameter appStoreID: The numeric App Store ID, or `nil`.
    /// - Returns: The address, or `nil` without an id or for one that isn't all ASCII digits.
    static func rateAddress(appStoreID: String?) -> String? {
        guard let appStoreID, !appStoreID.isEmpty, appStoreID.allSatisfy({ ("0"..."9").contains($0) }) else { return nil }
        return "https://apps.apple.com/app/id\(appStoreID)?action=write-review"
    }

    /// The write-review address as a URL, opened by the system when tapped.
    ///
    /// - Parameter appStoreID: The numeric App Store ID, or `nil`.
    /// - Returns: The URL, or `nil` when ``rateAddress(appStoreID:)`` is `nil`.
    static func rateURL(appStoreID: String?) -> URL? {
        rateAddress(appStoreID: appStoreID).flatMap { URL(string: $0) }
    }

    /// The write-review address for ``appStoreID``, or `nil` while it isn't set.
    static var rateAddress: String? { rateAddress(appStoreID: appStoreID) }

    /// The write-review URL for ``appStoreID``, or `nil` while it isn't set.
    static var rateURL: URL? { rateURL(appStoreID: appStoreID) }

    /// The App Store ID in use: ``appStoreID``, or the one the app's UI tests set.
    @Environment(\.appStoreID) private var currentAppStoreID

    /// The Settings navigation, or `nil` outside Settings: a search result for Rate or Review
    /// scrolls to the row, which is below the fold.
    @Environment(SettingsNavigation.self) private var navigation: SettingsNavigation?

    /// The address of the source code.
    static let sourceAddress = "https://github.com/Photivra/nope-camera"

    /// The source code address as a URL, opened by the system browser when tapped.
    static let sourceURL = URL(string: sourceAddress)!

    /// The project's mail address, the only recipient of Send Feedback's draft. The package names
    /// no address: About passes this one to `FeedbackMessage` (decision 209).
    static let feedbackAddress = "hello@photivra.com"

    /// The address of the privacy policy (`docs/store/privacy-policy-draft.md`).
    static let privacyPolicyAddress = "https://nope.photivra.com/privacy/"

    /// The privacy policy address as a URL, opened by the system browser when tapped.
    static let privacyPolicyURL = URL(string: privacyPolicyAddress)!

    /// The address of the project's issues on GitHub, which Report a Problem on GitHub opens.
    static let issuesAddress = "https://github.com/Photivra/nope-camera/issues"

    /// The issues address as a URL, opened by the system browser when tapped.
    static let issuesURL = URL(string: issuesAddress)!

    /// The issues address as Report a Problem on GitHub's VoiceOver value: without the scheme,
    /// as the design gives it (`docs/design/release-1.1.md`, section 14).
    static let issuesValue = "github.com/Photivra/nope-camera/issues"

    /// The notice Adobe's DNG specification patent license requires, quoted exactly
    /// (AGENTS.md, "Third-party licenses").
    static let dngNotice = "This product includes DNG technology under license by Adobe."

    /// The build the first section describes.
    @Environment(\.buildInfo) private var buildInfo

    /// Hands a link to the system; Send Feedback learns from its completion whether the mail app
    /// opened.
    @Environment(\.openURL) private var openURL

    /// Whether the system reported that the last tap on Send Feedback did not open the mail app.
    /// It shows the address and string 141 until About is closed (the view and its state go) or a
    /// later tap opens the mail app.
    @State private var mailDidNotOpen = false

    /// The identifier of About's Help row.
    static let helpID = "settings.about.help"

    /// Whether the license text is shown.
    @State private var showsLicense = false

    /// Whether the notices and trademarks are shown.
    @State private var showsNotices = false

    /// Creates the About screen. It has no Quick Start row (issue #228): the guide opens
    /// from Settings › More and from Help.
    init() {}

    /// The form.
    var body: some View {
        NopeForm {
            Section {
                LabeledContent {
                    Text(verbatim: Self.versionText(buildInfo))
                } label: {
                    Text("Version", bundle: .module, comment: "Label for the app's version number.")
                }
                .accessibilityIdentifier(Self.versionID)
                commitRows
                // Help, as in Settings › More (`docs/design/manual-1.1.md`, 20.2).
                HelpRow(id: Self.helpID)
                copyrightRow
            } header: {
                VStack(alignment: .leading, spacing: NopeSpace.xxs) {
                    Text(verbatim: "Photivra Nope Camera")
                    // String 177, directly under the full name. Hidden from assistive
                    // technologies: the name is read on the line above (docs/design/release-1.1.md,
                    // section 35). The same line is on the site and in the store description;
                    // scripts/site_checks.py compares the three.
                    Text(verbatim: Self.pronunciation)
                        .textCase(nil)
                        .accessibilityHidden(true)
                }
            } footer: {
                commitFooter
            }
            Section {
                // A button that pushes the page, with every Settings row's mark on the title's
                // first line (issue #220, finding 3.2), where the system's link centered its
                // chevron on the row.
                Button {
                    showsLicense = true
                } label: {
                    SettingsValueRow(
                        title: Text(
                            "GNU General Public License, version 3 only (GPL-3.0-only)", bundle: .module,
                            comment: "Row that opens the full license text. GNU General Public License is the license's name; keep GPL-3.0-only unchanged."),
                        value: nil, mark: .chevron)
                }
                .foregroundStyle(.primary)
                .settingsRow(.license)
                Text(
                    "Photivra Nope Camera is free software: you can redistribute it and modify it under the terms of this license.", bundle: .module,
                    comment: "Plain summary of the GPL on the About screen. About sections use the app's full name: keep \"Photivra Nope Camera\" unchanged (AGENTS.md, \"Name and wordmark\").")
                    .foregroundStyle(CameraStyle.secondaryText)
            } header: {
                Text("License", bundle: .module, comment: "Title of the screen showing the full license text.")
            }
            Section {
                Text(verbatim: Self.dngNotice)
                Button {
                    showsNotices = true
                } label: {
                    SettingsValueRow(title: SettingsText.noticesAndTrademarks, value: nil, mark: .chevron)
                }
                .foregroundStyle(.primary)
                .settingsRow(.noticesAndTrademarks)
            } header: {
                Text("Third-Party Notices", bundle: .module, comment: "Section header for notices required by other licenses.")
            } footer: {
                Text(
                    "Photivra, Nope Camera, the app icon and the wordmark are trademarks and aren't covered by the GPL.", bundle: .module,
                    comment: "Trademark statement. Keep Photivra, Nope Camera and GPL unchanged.")
            }
            Section {
                Link(destination: Self.privacyPolicyURL) {
                    Text("Privacy Policy", tableName: "Honesty", bundle: .module, comment: "Row on the About screen that opens the privacy policy in the browser. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0.")
                }
                .accessibilityHint(Text("Opens in your browser.", tableName: "Honesty", bundle: .module, comment: "Footer under the Privacy Policy row on the About screen, and the row's VoiceOver hint: the policy opens in the browser, not in the app. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0."))
                .accessibilityValue(Text(verbatim: Self.privacyPolicyAddress))
                // A link, not a button, for VoiceOver: the iOS 26.5 Simulator reports a `Link` in
                // a `Form` as a button unless the button trait is removed; the same on the other
                // two links (docs/TESTING.md).
                .accessibilityAddTraits(.isLink)
                .accessibilityRemoveTraits(.isButton)
            } footer: {
                Text("Opens in your browser.", tableName: "Honesty", bundle: .module, comment: "Footer under the Privacy Policy row on the About screen, and the row's VoiceOver hint: the policy opens in the browser, not in the app. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0.")
            }
            Section {
                Link(destination: Self.sourceURL) {
                    Text(verbatim: Self.sourceAddress)
                }
                .accessibilityLabel(Text("Source code address", bundle: .module, comment: "VoiceOver name of the web address of the source code."))
                .accessibilityValue(Text(verbatim: Self.sourceAddress))
                .accessibilityAddTraits(.isLink)
                .accessibilityRemoveTraits(.isButton)
            } header: {
                Text("Source Code", bundle: .module, comment: "Section header for where to find the app's source code.")
            } footer: {
                Text(
                    "Opens in your browser. Photivra Nope Camera itself makes no network connections.", bundle: .module,
                    comment: "Footer under the source code link on the About screen. About sections use the app's full name: keep \"Photivra Nope Camera\" unchanged (AGENTS.md, \"Name and wordmark\").")
            }
            Section {
                // Issue #318, string 564: the site's Support answer without its first word. It
                // keeps apart who wrote the code and what the app does to photos.
                Text(Self.builtWithAI)
                    .foregroundStyle(CameraStyle.secondaryText)
                    .accessibilityIdentifier(Self.builtWithAIID)
            }
            feedbackSection
            reportProblemSection
            if let rateURL = Self.rateURL(appStoreID: currentAppStoreID) {
                rateSection(rateURL)
            }
        }
        .navigationTitle(Text(SettingsText.about))
        .modifier(SettingsScrollTarget(navigation: navigation, page: .about))
        .navigationDestination(isPresented: $showsLicense) {
            LegalTextView(resource: "GPL-3.0", title: Text(SettingsText.license))
                .nightBarBack()
        }
        .navigationDestination(isPresented: $showsNotices) {
            LegalTextView(resources: LegalTextView.noticeResources, title: Text(SettingsText.noticesAndTrademarks))
                .nightBarBack()
        }
    }

    /// The Feedback section's first part: Send Feedback, the address when the mail app did not
    /// open, and the footer that says what the draft holds and how mail to the address is
    /// handled (strings 134 to 137, 136b and 141).
    ///
    /// The row is a button, so its tap can learn whether the link opened, drawn and read as a
    /// link like the others on About: tinted text, the link trait instead of the button trait,
    /// the address as its value and "Opens Mail." as its hint. On iPad the footer's first
    /// paragraph says "iPadOS", a device variant in the catalog, not joined text.
    private var feedbackSection: some View {
        Section {
            Button(action: sendFeedback) {
                Text(SettingsText.sendFeedback)
            }
            .accessibilityHint(Text("Opens Mail.", bundle: .module, comment: "VoiceOver hint of the Send Feedback row on the About screen: tapping it leaves the app for the mail app. Mail is the name of Apple's mail app; use its name in the language's iOS."))
            .accessibilityValue(Text(verbatim: Self.feedbackAddress))
            .accessibilityAddTraits(.isLink)
            .accessibilityRemoveTraits(.isButton)
            .settingsRow(.sendFeedback)
            if mailDidNotOpen {
                // One element, "Email address" with the address as its value, as the source code
                // row reads, and no button trait; touch and hold selects it, so the system's own
                // menu copies it (no clipboard code).
                Text(verbatim: Self.feedbackAddress)
                    .textSelection(.enabled)
                    .accessibilityLabel(Text("Email address", bundle: .module, comment: "VoiceOver name of the project's email address, shown on the About screen when the mail link did not open; the address itself is read as its value."))
                    .accessibilityValue(Text(verbatim: Self.feedbackAddress))
                    .accessibilityIdentifier(Self.feedbackAddressID)
            }
        } header: {
            // Its own key: "Feedback" is also the Accessibility page's header for haptics and
            // spoken feedback, a different meaning for translators.
            Text(String(localized: "About section: Feedback", defaultValue: "Feedback", bundle: .module, comment: "Section header on the About screen above Send Feedback and Report a Problem on GitHub: comments and problem reports from the person to the project, not haptic feedback."))
        } footer: {
            VStack(alignment: .leading, spacing: NopeSpace.xs) {
                if mailDidNotOpen {
                    // The note line with the failure mark: the mail app didn't open (need F,
                    // form 6; docs/design/NOTICES.md).
                    NoticeLine(severity: .failure, sentence: String(localized: Self.mailDidNotOpenSentence))
                        .accessibilityIdentifier("settings.about.mailDidNotOpen")
                } else {
                    Text(
                        "Opens Mail with a message to hello@photivra.com. It starts with the app's version and your iOS version; you can edit or delete them. Photivra Nope Camera sends nothing itself.",
                        tableName: "Honesty", bundle: .module,
                        comment: "Footer under Send Feedback on the About screen. On iPad the English says \"iPadOS\" in place of \"iOS\"; translate each variant. Keep the address, Mail, iOS, iPadOS and \"Photivra Nope Camera\" unchanged. Must not claim more than the English: the app itself sends nothing. Honesty wording: a fluent speaker must review every translation before release.")
                }
                Text(Self.feedbackHandling)
            }
        }
    }

    /// The Feedback section's second part: Report a Problem on GitHub, a plain `https` link like
    /// the source code address, and its footer (strings 138 and 139). Its hint is the Privacy
    /// Policy row's "Opens in your browser.".
    private var reportProblemSection: some View {
        Section {
            Link(destination: Self.issuesURL) {
                Text(SettingsText.reportProblem)
            }
            .accessibilityHint(Text("Opens in your browser.", tableName: "Honesty", bundle: .module, comment: "Footer under the Privacy Policy row on the About screen, and the row's VoiceOver hint: the policy opens in the browser, not in the app. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0."))
            .accessibilityValue(Text(verbatim: Self.issuesValue))
            .accessibilityAddTraits(.isLink)
            .accessibilityRemoveTraits(.isButton)
            .settingsRow(.reportProblem)
        } footer: {
            Text(
                "Opens in your browser. Issues are public and need a free GitHub account. Don't include personal information, and attach a photo only if you're willing to make it public: a photo can carry its location and other details.",
                tableName: "Honesty", bundle: .module,
                comment: "Footer under Report a Problem on GitHub on the About screen: the support page's note. GitHub is a product name; keep it unchanged. Must not claim more than the English. Honesty wording: a fluent speaker must review every translation before release.")
        }
    }

    /// The identifier of the address shown when the mail app did not open.
    static let feedbackAddressID = "settings.about.feedbackAddress"

    /// The Send Feedback footer's second paragraph: how mail to the address is handled, the
    /// support page's sentence word for word (`site/content/support.json`, `emailNote`; issue
    /// #326), naming no service behind it.
    static let feedbackHandling = LocalizedStringResource(
        "If you write, we use your message and email address only to answer you. We delete messages after 1 year, or sooner if you ask.",
        table: "Honesty", bundle: SettingsText.bundle,
        comment: "Second paragraph of the footer under Send Feedback on the About screen: the support page's sentence, word for word, so one review covers both. Must not claim more than the English. Honesty wording: a fluent speaker must review every translation before release. Approved by the maintainer, 2026-12-21.")

    /// The statement that the app was written with the help of an AI model (issue #318, string
    /// 564): the site's Support answer to "Was the app built with AI?" without its first word,
    /// "Yes." (`site/content/support.json`; claim C33 in `docs/store/README.md`). The site's
    /// wording is the source; the two change together.
    static let builtWithAI = LocalizedStringResource(
        "Most of the app's code and documentation was written with Claude, an AI model made by Anthropic, following the maintainer's planning direction and rules. Each change is checked by the project's automated tests before it is merged, and the history on GitHub shows which changes Claude helped write. The app itself adds no AI image processing to your photos.",
        table: "Honesty", bundle: SettingsText.bundle,
        comment: "Statement on the About screen: who wrote the app's code, and that the app does no AI processing of photos. The site's Support answer, word for word, so one review covers both. Keep Claude, Anthropic and GitHub unchanged. Must not claim more than the English: the code was written with an AI model's help; the app itself contains no AI and adds no AI processing to photos. Honesty wording: a fluent speaker must review every translation before release. Approved by the maintainer, 2026-12-21.")

    /// The identifier of the statement about how the app was written.
    static let builtWithAIID = "settings.about.builtWithAI"

    /// String 141: the sentence in place of the footer's first paragraph, and announced once,
    /// when the system reports that the mail link did not open.
    static let mailDidNotOpenSentence = LocalizedStringResource(
        "Mail didn't open. You can write to this address from any mail app. Touch and hold the address to copy it.", bundle: SettingsText.bundle,
        comment: "Shown on the About screen in place of the Send Feedback footer's first paragraph, and announced by VoiceOver, when iOS reports that the mail link did not open. The address is shown above it as selectable text. Mail is the name of Apple's mail app.")

    /// Hands the draft to the system. If the system reports that it did not open, the address
    /// and string 141 appear and VoiceOver announces the sentence once, with focus left on the
    /// row; when a later tap opens the mail app, they go.
    private func sendFeedback() {
        openURL(Self.feedbackMessage().url) { opened in
            mailDidNotOpen = !opened
            if !opened {
                AccessibilityNotification.Announcement(String(localized: Self.mailDidNotOpenSentence)).post()
            }
        }
    }

    /// The draft for this app on this system: the subject and the two lines, localized (string
    /// 140), joined into one mail link by `FeedbackMessage`.
    ///
    /// - Parameters:
    ///   - info: The app's Info.plist values; the main bundle's by default.
    ///   - system: The system's version; this device's by default.
    /// - Returns: The draft.
    static func feedbackMessage(
        info: [String: Any] = Bundle.main.infoDictionary ?? [:],
        system: OperatingSystemVersion = ProcessInfo.processInfo.operatingSystemVersion
    ) -> FeedbackMessage {
        let app = FeedbackMessage.appVersion(from: info)
        let systemVersion = FeedbackMessage.systemVersion(system)
        return FeedbackMessage(
            address: feedbackAddress,
            subject: String(localized: "Photivra Nope Camera feedback", bundle: .module, comment: "Subject of the mail message that Send Feedback on the About screen opens. Keep \"Photivra Nope Camera\" unchanged. Approved by the maintainer, 2026-12-31."),
            appLine: String(
                localized: "Photivra Nope Camera \(app.version) (\(app.build))", bundle: .module,
                comment: "First line of the mail message that Send Feedback opens: the app's version, then its build number in parentheses, such as \"Photivra Nope Camera 1.1.0 (57)\". Keep \"Photivra Nope Camera\" unchanged. Approved by the maintainer, 2026-12-31."),
            systemLine: String(
                localized: "iOS \(systemVersion)", bundle: .module,
                comment: "Second line of the mail message that Send Feedback opens: the system's version, such as \"iOS 27.2\". On iPad the English says iPadOS. Keep iOS and iPadOS unchanged. Approved by the maintainer, 2026-12-31."))
    }

    /// The App Store section: the Rate or Review link, last on the screen, drawn like the
    /// Privacy Policy link, with no symbol, badge or color of its own, so night mode turns it red
    /// like the other links.
    ///
    /// - Parameter url: The write-review URL.
    private func rateSection(_ url: URL) -> some View {
        Section {
            Link(destination: url) {
                Text(SettingsText.rateOrReview)
            }
            .accessibilityHint(Text("Opens the App Store.", bundle: .module, comment: "VoiceOver hint of the Rate or Review row on the About screen: tapping it leaves the app for the App Store. App Store is Apple's name; use its name in the language's iOS."))
            .accessibilityAddTraits(.isLink)
            .accessibilityRemoveTraits(.isButton)
            .settingsRow(.rateOrReview)
        } header: {
            Text("App Store", bundle: .module, comment: "Section header on the About screen above the Rate or Review row. App Store is Apple's name; use its name in the language's iOS.")
        } footer: {
            Text("Opens the App Store. Ratings and reviews there are public.", bundle: .module, comment: "Footer under the Rate or Review row on the About screen: the row leaves the app, and anything written there can be read by anyone. App Store is Apple's name; use its name in the language's iOS.")
        }
    }

    /// The build of the running app, read once from its Info.plist.
    nonisolated static let mainBuildInfo = BuildInfo(info: Bundle.main.infoDictionary ?? [:])

    /// How to say the name (issue #183, string 177), shown as written, not translated.
    static let pronunciation = "Photivra (foh-TIV-ruh, /foʊˈtɪvɹə/)"

    /// The Version row's accessibility identifier.
    static let versionID = "settings.about.version"

    /// Built from Commit's accessibility identifier, as a link or as plain text.
    static let commitID = "settings.about.commit"

    /// The identifier of the full hash under Built from Commit.
    static let fullCommitID = "settings.about.fullCommit"

    /// The copyright line's accessibility identifier.
    static let copyrightID = "settings.about.copyright"

    /// The bundled notice's text.
    static let noticeText = LegalTextView.text(named: "NOTICE")

    /// The copyright years and holder, read from the bundled notice, or `nil` when its line isn't
    /// in the expected form. Its last year is the release's; the screen shows the current year's.
    static let copyrightNotice = CopyrightNotice(notice: noticeText)

    /// The copyright line (string 306) in a year: "© 2026–2027" and the holder, or the notice's
    /// line as written when it can't be read in the expected form; `nil` without a copyright line.
    ///
    /// - Parameter year: The current year, from the device's clock.
    /// - Returns: The line.
    static func copyrightLine(inYear year: Int) -> String? {
        CopyrightNotice.displayLine(forNotice: noticeText, inYear: year)
    }

    /// The copyright line at the foot of the first section (string 306), shown as written and not
    /// translated, as the notice is. VoiceOver reads "Copyright 2026 to 2027" and the holder, since
    /// the sign and the en dash alone are read unevenly; a line that can't be read in the expected
    /// form is read as written. The words label the row's element, not the drawn text itself, so
    /// the audit doesn't take the longer words for clipped text.
    @ViewBuilder private var copyrightRow: some View {
        // The device's clock when the screen is drawn (issue #209), not the build's year.
        let year = CopyrightNotice.year(of: Date())
        if let line = Self.copyrightLine(inYear: year) {
            HStack(spacing: 0) {
                Text(verbatim: line)
                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(
                Self.copyrightSpokenLabel(Self.copyrightNotice?.through(year: year)) ?? Text(verbatim: line))
            .accessibilityAddTraits(.isStaticText)
            .accessibilityIdentifier(Self.copyrightID)
        }
    }

    /// The copyright line as VoiceOver reads it: "Copyright 2026 Holder", or "Copyright 2026 to
    /// 2027 Holder" for a range.
    ///
    /// - Parameter notice: The notice's years and holder, or `nil`.
    /// - Returns: The label, or `nil` without a notice.
    static func copyrightSpokenLabel(_ notice: CopyrightNotice?) -> Text? {
        notice.map { Text(copyrightSpokenText($0)) }
    }

    /// The words of ``copyrightSpokenLabel(_:)``. The years are passed as text, so they are never
    /// written with a group separator.
    ///
    /// - Parameter notice: The notice's years and holder.
    /// - Returns: The words.
    static func copyrightSpokenText(_ notice: CopyrightNotice) -> LocalizedStringResource {
        let first = String(notice.firstYear), last = String(notice.lastYear), holder = notice.holder
        if notice.firstYear == notice.lastYear {
            return LocalizedStringResource(
                "Copyright \(first) \(holder)", bundle: SettingsText.bundle,
                comment: "VoiceOver label of the copyright line at the foot of the About screen's first section, which shows \"© 2026\" and the copyright holder. The first value is the year, the second the holder's name as the notice gives it; keep both unchanged.")
        }
        return LocalizedStringResource(
            "Copyright \(first) to \(last) \(holder)", bundle: SettingsText.bundle,
            comment: "VoiceOver label of the copyright line at the foot of the About screen's first section, which shows \"© 2026–2027\" and the copyright holder. The first two values are the first and last years, the third the holder's name as the notice gives it; keep them unchanged.")
    }

    /// String 301: the row's title, also its VoiceOver label and its Voice Control name.
    static let commitTitle = LocalizedStringResource(
        "Built from Commit", bundle: SettingsText.bundle,
        comment: "Row on the About screen under Version: the source commit, in the project's Git repository, that this build was made from. Its value is a short code of letters and digits.")

    /// Built from Commit and, with a commit, the full hash under it (strings 301 to 303).
    ///
    /// With a commit the row is a link to the commit's address, drawn and read like the other
    /// links on About: one element, the title as its label, the short hash spelled out as its
    /// value (with "with uncommitted changes" after it when the tree had some), the link trait in
    /// place of the button trait, and the hint "Opens in your browser.". The full hash is one
    /// selectable element with no button trait. Without a commit the row is plain text, read as
    /// one element: "Built from Commit, Not recorded".
    @ViewBuilder private var commitRows: some View {
        if let short = buildInfo.shortCommit, let hash = buildInfo.commit, let url = buildInfo.commitURL(source: Self.sourceURL) {
            Link(destination: url) {
                LabeledContent {
                    Text(verbatim: commitValue(short: short))
                        .monospaced()
                } label: {
                    Text(Self.commitTitle)
                }
            }
            .accessibilityLabel(Text(Self.commitTitle))
            .accessibilityValue(commitSpokenValue(short: short))
            .accessibilityHint(Text("Opens in your browser.", tableName: "Honesty", bundle: .module, comment: "Footer under the Privacy Policy row on the About screen, and the row's VoiceOver hint: the policy opens in the browser, not in the app. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0."))
            .accessibilityInputLabels([Text(Self.commitTitle)])
            .accessibilityAddTraits(.isLink)
            .accessibilityRemoveTraits(.isButton)
            .accessibilityIdentifier(Self.commitID)
            // Touch and hold selects the hash, so the system's own menu copies it.
            Text(verbatim: hash)
                .font(.footnote.monospaced())
                .foregroundStyle(CameraStyle.secondaryText)
                .textSelection(.enabled)
                .accessibilityLabel(Text(verbatim: hash).speechSpellsOutCharacters())
                .accessibilityIdentifier(Self.fullCommitID)
        } else {
            LabeledContent {
                Text(Self.commitNotRecorded)
            } label: {
                Text(Self.commitTitle)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier(Self.commitID)
        }
    }

    /// String 303: the row's value when the build recorded no commit.
    static let commitNotRecorded = LocalizedStringResource(
        "Not recorded", bundle: SettingsText.bundle,
        comment: "Value of the Built from Commit row on the About screen when the build recorded no source commit, as for a build made in Xcode.")

    /// The row's visible value: the short hash, or string 302 when the tree had uncommitted
    /// changes.
    ///
    /// - Parameter short: The short hash.
    /// - Returns: The value.
    private func commitValue(short: String) -> String {
        guard buildInfo.isModified else { return short }
        return String(localized: Self.commitWithChanges(short))
    }

    /// The row's VoiceOver value: the short hash spelled out character by character, and string
    /// 302's words after it when the tree had uncommitted changes.
    ///
    /// - Parameter short: The short hash.
    /// - Returns: The value.
    private func commitSpokenValue(short: String) -> Text {
        let spelled = Text(verbatim: short).speechSpellsOutCharacters()
        guard buildInfo.isModified else { return spelled }
        return Text("\(spelled), with uncommitted changes", tableName: "Honesty", bundle: .module, comment: "Value of the Built from Commit row on the About screen when the build was made from a tree with changes that were not committed: the short commit code, such as \"1a2b3c4\", then these words. The link still opens the commit. Must not claim more than the English. Honesty wording: a fluent speaker must review every translation before release.")
    }

    /// String 302 for a short hash: "1a2b3c4, with uncommitted changes".
    ///
    /// - Parameter short: The short hash.
    /// - Returns: The string.
    static func commitWithChanges(_ short: String) -> LocalizedStringResource {
        LocalizedStringResource("\(short), with uncommitted changes", table: "Honesty", bundle: SettingsText.bundle, comment: "Value of the Built from Commit row on the About screen when the build was made from a tree with changes that were not committed: the short commit code, such as \"1a2b3c4\", then these words. The link still opens the commit. Must not claim more than the English. Honesty wording: a fluent speaker must review every translation before release.")
    }

    /// The first section's footer: what the commit is and what it is not (string 304), or, with
    /// no commit, that none was recorded (string 305).
    @ViewBuilder private var commitFooter: some View {
        if buildInfo.commit != nil {
            Text(
                "The source commit recorded when this build was made. It opens on GitHub in your browser. It is not proof that the app on your device matches that source.",
                tableName: "Honesty", bundle: .module,
                comment: "Footer of the first section of the About screen, under Built from Commit. GitHub is a product name; keep it unchanged. Must not claim more than the English: the commit is what the build recorded, not proof of what is installed. Honesty wording: a fluent speaker must review every translation before release.")
        } else {
            Text(
                "This build did not record a source commit.", tableName: "Honesty", bundle: .module,
                comment: "Footer of the first section of the About screen when the build recorded no source commit, as for a build made in Xcode. Honesty wording: a fluent speaker must review every translation before release.")
        }
    }

    /// The version and build number for the Version row, such as "1.1.0 (build 7)" (string 300),
    /// so the second number isn't taken for part of the version.
    ///
    /// - Parameter build: The build.
    /// - Returns: String 300 with both parts, the part present when only one is, or an empty
    ///   string with neither.
    static func versionText(_ build: BuildInfo) -> String {
        switch (build.version, build.build) {
        case let (version?, number?):
            return String(
                localized: "\(version) (build \(number))", bundle: .module,
                comment: "Value of the Version row on the About screen: the app's version, then its build number, such as \"1.1.0 (build 7)\". The first value is the version, the second the build number.")
        case let (version?, nil): return version
        case let (nil, number?): return number
        case (nil, nil): return ""
        }
    }
}

/// A bundled legal text, shown exactly as written, one paragraph at a time, in the body
/// font so it grows with Dynamic Type.
struct LegalTextView: View {
    /// The paragraphs of the text.
    let paragraphs: [String]

    /// The navigation title.
    let title: Text

    /// Creates the view for a bundled text file.
    ///
    /// - Parameters:
    ///   - resource: The name of a `.txt` file in the module's resources.
    ///   - title: The navigation title.
    init(resource: String, title: Text) {
        self.init(resources: [resource], title: title)
    }

    /// Creates the view for bundled text files shown one after another.
    ///
    /// - Parameters:
    ///   - resources: The names of `.txt` files in the module's resources, in order.
    ///   - title: The navigation title.
    init(resources: [String], title: Text) {
        paragraphs = resources.flatMap { Self.paragraphs(of: Self.text(named: $0)) }
        self.title = title
    }

    /// The texts of Notices and Trademarks: the project's notice, then the third-party license
    /// texts it refers to (written by `scripts/third_party_notices.py`), and those of the tables that
    /// preview Log video (`NormalContrastConfig`).
    static let noticeResources = ["NOTICE", "THIRD-PARTY-NOTICES", "ACES-TABLES-NOTICES", "C2PA-LIBRARY-LICENSES"]

    /// The text in a scrolling, selectable column.
    ///
    /// The column is lazy: only the paragraphs on screen are laid out and in the accessibility
    /// tree. The license is about 160,000 points tall at the largest text size; laid out whole,
    /// the CI test that audits this screen took 770 seconds and the audit's Dynamic Type check
    /// failed on the first paragraph (build 43786103024). Lazy, the audit at the largest size
    /// takes about 8 seconds on a local Simulator. VoiceOver still reads on through the text,
    /// which scrolls as it goes.
    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: NopeSpace.s) {
                ForEach(paragraphs.indices, id: \.self) { index in
                    Text(verbatim: paragraphs[index])
                        .font(.body)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .textSelection(.enabled)
            .padding(NopeSpace.m)
        }
        // For the UI tests, which read the text's order apart from the screen below a sheet.
        .accessibilityIdentifier("legalText")
        .navigationTitle(title)
        .toolbarTitleDisplayMode(.inline)
    }

    /// Reads a bundled text file.
    ///
    /// - Parameter name: The file name without `.txt`.
    /// - Returns: The file's text, or an empty string if it is missing.
    static func text(named name: String) -> String {
        guard let url = Bundle.module.url(forResource: name, withExtension: "txt"),
            let text = try? String(contentsOf: url, encoding: .utf8)
        else { return "" }
        return text
    }

    /// The shortest line, in characters, that counts as hard-wrapped running text. The license
    /// files wrap their prose at about 72 characters; shorter lines are headings, titles or
    /// list entries and keep their line breaks.
    static let wrappedLineLength = 60

    /// Splits a text into paragraphs at blank lines, removes the spaces that indent or center
    /// each line, and rejoins prose that the plain-text file wrapped by hand, so the text wraps
    /// to the screen at every text size. The words are unchanged.
    ///
    /// - Parameter text: The text.
    /// - Returns: The non-empty paragraphs, in order.
    static func paragraphs(of text: String) -> [String] {
        text.components(separatedBy: "\n\n")
            .map { paragraph in
                let lines = paragraph.components(separatedBy: "\n")
                    .map { $0.trimmingCharacters(in: .whitespaces) }
                    .filter { !$0.isEmpty }
                let isWrappedProse = lines.dropLast().allSatisfy { $0.count >= wrappedLineLength }
                return lines.joined(separator: isWrappedProse ? " " : "\n")
            }
            .filter { !$0.isEmpty }
    }
}
