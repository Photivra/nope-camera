import NopeCore
import SwiftUI

extension EnvironmentValues {
    /// What assistants did since the app opened (issue #82), for the camera's Assistant Access
    /// hint, refusal card and tip and for the This Session list. `nil` where no assistant can
    /// reach the app: the Lock Screen camera, whose Settings then show Assistant Access read
    /// only, and previews. The app sets it.
    @Entry public var assistantSession: AssistantSession?
}

/// Settings › Privacy › Assistant Access (issue #82; `docs/design/assistant-access.md`,
/// section 3; figures `assistant-page-off`, `assistant-page-on`): while access is off, a line
/// that Ask First is not used now; the Assistant Access switch with its explanation; the three
/// Ask First choices, always shown and enabled; what assistants get; and the requests of this
/// session.
///
/// The page changes the settings only through `NopeSettings.setAssistantAccess(_:)` and
/// `NopeSettings.setAssistantAsk(_:)`; the rules are in `AssistantAccess` in `NopeCore`. No row appears or
/// disappears when the switch changes, except the line at the top, which is shown only while
/// access is off, as Fast Shutter's is while Manual Controls are on.
struct AssistantAccessSettingsView: View {
    /// The person's settings.
    let settings: NopeSettings

    /// The session's requests, or `nil` where there are none to show.
    let session: AssistantSession?

    /// Creates the page.
    ///
    /// - Parameters:
    ///   - settings: The person's settings.
    ///   - session: What assistants did since the app opened, or `nil`.
    init(settings: NopeSettings, session: AssistantSession?) {
        self.settings = settings
        self.session = session
    }

    /// The page.
    var body: some View {
        NopeForm {
            if !settings.assistantAccess {
                Section {
                    // A plain text row, as on Fast Shutter: with the information symbol of the
                    // drawing (a Label), the audit reported that sentence as clipped there.
                    Text(AssistantAccessText.offLine)
                        .accessibilityIdentifier("settings.assistantAccess.notUsedNow")
                }
            }
            Section {
                AssistantAccessSwitch(
                    isOn: Binding(get: { settings.assistantAccess }, set: { settings.setAssistantAccess($0) }))
                .settingsRow(.assistantAccessSwitch)
            }
            Section {
                SettingsChoiceGroup(
                    title: Text(SettingsText.askFirst),
                    selection: Binding(get: { settings.assistantAsk }, set: { settings.setAssistantAsk($0) }),
                    choices: AssistantAskLevel.allCases
                ) { level in
                        VStack(alignment: .leading, spacing: NopeSpace.xxs) {
                            Text(AssistantAccessText.name(of: level))
                            Text(AssistantAccessText.sentence(of: level))
                                .font(.footnote)
                                .foregroundStyle(CameraStyle.secondaryText)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityInputLabels([Text(AssistantAccessText.name(of: level))])
                        .accessibilityIdentifier("settings.assistantAccess.ask.\(level.rawValue)")
                }
                .settingsContainerRow(.assistantAsk)
            } header: {
                Text(SettingsText.askFirst)
            } footer: {
                Text(AssistantAccessText.askFooter)
            }
            // Rows rather than a section footer, as on Fast Shutter, so they follow Dynamic Type.
            Section {
                Text(AssistantAccessText.whatAssistantsGet1)
                Text(AssistantAccessText.whatAssistantsGet2)
                Text(AssistantAccessText.whatAssistantsGet3)
            } header: {
                Text(AssistantAccessText.whatAssistantsGetHeader)
            }
            Section {
                if let records = session?.records, !records.isEmpty {
                    ForEach(records) { record in
                        Text(AssistantAccessText.line(for: record))
                            .accessibilityIdentifier("settings.assistantAccess.session.line")
                    }
                } else {
                    Text(AssistantAccessText.noRequests)
                        .foregroundStyle(CameraStyle.secondaryText)
                        .accessibilityIdentifier("settings.assistantAccess.session.empty")
                }
            } header: {
                Text(AssistantAccessText.sessionHeader)
            } footer: {
                Text(AssistantAccessText.sessionFooter)
            }
        }
        .navigationTitle(Text(SettingsText.assistantAccess))
        .modifier(SettingsScrollTarget(navigation: navigation, page: .assistantAccess))
    }

    /// The Settings navigation, for search's scroll target.
    @Environment(SettingsNavigation.self) private var navigation: SettingsNavigation?

    /// The row's value: Off, or the Ask First choice while access is on.
    ///
    /// - Parameter settings: The settings.
    /// - Returns: The value.
    static func summary(of settings: NopeSettings) -> Text {
        guard settings.assistantAccess else { return Text(AssistantAccessText.valueOff) }
        return Text(AssistantAccessText.value(of: settings.assistantAsk))
    }
}

/// The Assistant Access switch with its explanation, as an ``ExplainedToggle``, except at the
/// accessibility text sizes: there the title is a line of its own above the switch, across the
/// row's full width. Beside the switch, "Assistant Access" wrapped into a narrow column that the
/// accessibility audit reported as "Dynamic Type font sizes are partially unsupported" (iPhone
/// 18 Pro Simulator, iOS 27.2). VoiceOver still reads one element: the switch, named
/// "Assistant Access", with its value, then the explanation.
struct AssistantAccessSwitch: View {
    /// Whether Assistant Access is on.
    let isOn: Binding<Bool>

    /// The current text size.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Creates the switch.
    ///
    /// - Parameter isOn: Whether Assistant Access is on.
    init(isOn: Binding<Bool>) {
        self.isOn = isOn
    }

    /// The switch and its explanation.
    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: NopeSpace.xs) {
                Text(SettingsText.assistantAccess)
                    // Without it the row was laid out a few points short of the wrapped title,
                    // which the audit reported as clipped.
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityHidden(true)
                // No text inside the switch: its name is its accessibility label.
                Toggle(isOn: isOn) { EmptyView() }
                    .labelsHidden()
                    .accessibilityLabel(Text(SettingsText.assistantAccess))
                Text(AssistantAccessText.switchExplanation)
                    .font(.footnote)
                    .foregroundStyle(CameraStyle.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
        } else {
            ExplainedToggle(
                isOn: isOn, title: Text(SettingsText.assistantAccess),
                explanation: Text(AssistantAccessText.switchExplanation))
        }
    }
}

/// The Assistant Access hint and cards on the camera (`docs/design/assistant-access.md`,
/// section 10; figures `assistant-camera-notice`, `assistant-camera-refused`, `assistant-tip`):
/// after an action an assistant ran, "Siri or Shortcuts" and the sentence the assistant got,
/// with Dismiss; after a refusal, how many were refused, with Settings and Dismiss; once after
/// five confirmed requests, the tip. Each is a hint (issue #221, form 3). Nothing where the app
/// has no session (the Lock Screen camera).
///
/// No message here leaves on a timer (docs/design/ACCESSIBILITY.md): the hint stays until the
/// next action on the camera (`CameraModel.actionCount`) or Dismiss, so a person using
/// VoiceOver, Switch Control or the largest text size has as long as they need (third review of
/// 1.0.0, S7).
struct AssistantHints: View {
    /// The camera model, whose actions close the hint.
    let model: CameraModel

    /// What assistants did since the app opened.
    @Environment(\.assistantSession) private var session

    /// Opens Settings at a page.
    @Environment(\.openSettingsAt) private var openSettingsAt

    /// Creates the hints; they read the session from the environment.
    ///
    /// - Parameter model: The camera model.
    init(model: CameraModel) {
        self.model = model
    }

    /// The hint and cards that apply.
    var body: some View {
        if let session {
            if let notice = session.notice {
                AssistantNoticeHint(sentence: notice.sentence, close: { session.clearNotice(notice.id) })
                    .id(notice.id)
                    // The next action closes it. The assistant's own action came before the
                    // notice, so it isn't counted.
                    .onChange(of: model.actionCount) { session.clearNotice(notice.id) }
            }
            if session.showsRefusalCard {
                AssistantCard(
                    text: AssistantAccessText.refusals(session.refusedCount), identifier: "assistant.refusalCard",
                    openSettings: openSettingsAt.map { open in
                        { @MainActor in
                            session.dismissRefusalCard()
                            open(.assistantAccess)
                        }
                    },
                    close: { session.dismissRefusalCard() })
            } else if session.showsTip {
                AssistantCard(
                    text: AssistantAccessText.tip, identifier: "assistant.tip",
                    openSettings: openSettingsAt.map { open in
                        { @MainActor in
                            session.dismissTip()
                            open(.assistantAccess)
                        }
                    },
                    close: { session.dismissTip() })
            }
        }
    }
}

/// "Siri or Shortcuts." and the sentence the assistant got, as a hint (issue #221, form 3;
/// release-1.1-final.md, 3.3): the assistant's symbol and the words on the backing, with Dismiss.
/// Announced once at low priority, queued behind a capture result's announcement rather than
/// interrupting it.
struct AssistantNoticeHint: View {
    /// The sentence.
    let sentence: String

    /// Closes the hint.
    let close: @MainActor () -> Void

    /// The symbol of the assistant's hint and cards: one app's action run from another, as
    /// Shortcuts runs it.
    static let systemImage = "app.connected.to.app.below.fill"

    /// Creates the hint.
    ///
    /// - Parameters:
    ///   - sentence: The sentence the assistant got.
    ///   - close: Closes the hint.
    init(sentence: String, close: @escaping @MainActor () -> Void) {
        self.sentence = sentence
        self.close = close
    }

    /// The hint.
    var body: some View {
        // The words are the spoken ones, "Siri or Shortcuts." and the sentence: the hint has no
        // title (form 3), so who ran the action leads the one sentence.
        NoticeHint(systemImage: Self.systemImage, sentence: AssistantAccessText.hintText(sentence), dismiss: close)
            .accessibilityIdentifier("assistant.notice")
    }
}

/// A card on the camera with a sentence, a Settings button and Dismiss, which stays until one is
/// pressed: the refusals and the tip. Drawn as a hint with one action (issue #221, form 3;
/// release-1.1-final.md, 3.3), not announced: the refusals were answered to the assistant.
struct AssistantCard: View {
    /// The sentence.
    let text: String

    /// The card's accessibility identifier.
    let identifier: String

    /// Opens Settings at Assistant Access, or `nil` where Settings can't be opened.
    let openSettings: (@MainActor () -> Void)?

    /// Closes the card.
    let close: @MainActor () -> Void

    /// Creates the card.
    ///
    /// - Parameters:
    ///   - text: The sentence.
    ///   - identifier: The card's accessibility identifier.
    ///   - openSettings: Opens Settings at Assistant Access, or `nil`.
    ///   - close: Closes the card.
    init(text: String, identifier: String, openSettings: (@MainActor () -> Void)?, close: @escaping @MainActor () -> Void) {
        self.text = text
        self.identifier = identifier
        self.openSettings = openSettings
        self.close = close
    }

    /// The card.
    var body: some View {
        NoticeHint(
            systemImage: AssistantNoticeHint.systemImage, sentence: text, primary: settingsAction, announces: false,
            dismiss: close
        )
        .accessibilityIdentifier(identifier)
    }

    /// Settings, which opens Assistant Access, or `nil` where Settings can't be opened.
    private var settingsAction: NoticeAction? {
        openSettings.map { open in
            NoticeAction(
                String(localized: "Settings", bundle: .module, comment: "Title of the settings screen, and the camera button that opens it."),
                identifier: "\(identifier).settings"
            ) { open() }
        }
    }
}

/// The text of Assistant Access (`docs/design/assistant-access.md`, section 15). Drafts for the
/// Honesty review; all are in `Honesty.xcstrings`.
enum AssistantAccessText {
    /// The module's bundle, for the resources.
    static let bundle = SettingsText.bundle

    /// The row's note (text 1).
    static let rowNote = LocalizedStringResource("For Siri, Shortcuts and other assistants.", table: "Honesty", bundle: bundle, comment: "Note under the Assistant Access row in the app's Settings. Siri and Shortcuts are Apple's names. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0. Must not claim more than the English.")

    /// The note of the read-only row in the Lock Screen camera (text 24).
    static let unlockToChange = LocalizedStringResource("Unlock to change.", table: "Honesty", bundle: bundle, comment: "Note under the Assistant Access row in the Settings of the app's Lock Screen camera, where the setting can't be changed. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0.")

    /// The row's value while access is off (text 2).
    static let valueOff = LocalizedStringResource("Assistant Access: Off", defaultValue: "Off", table: "Honesty", bundle: bundle, comment: "Value of the Assistant Access row in the app's Settings: assistants can't use the app's actions.")

    /// The row's value for an Ask First choice while access is on (text 2).
    ///
    /// - Parameter level: The choice.
    /// - Returns: The value.
    static func value(of level: AssistantAskLevel) -> LocalizedStringResource {
        switch level {
        case .everyAction: LocalizedStringResource("Ask Every Action", table: "Honesty", bundle: bundle, comment: "Value of the Assistant Access row in the app's Settings: access is on and the app asks before every action.")
        case .beforePhoto: LocalizedStringResource("Ask Before a Photo", table: "Honesty", bundle: bundle, comment: "Value of the Assistant Access row in the app's Settings: access is on and the app asks only before an action that takes photos.")
        case .never: LocalizedStringResource("Never Ask", table: "Honesty", bundle: bundle, comment: "Value of the Assistant Access row in the app's Settings: access is on and the app never asks first.")
        }
    }

    /// The line at the top while access is off (text 3).
    static let offLine = LocalizedStringResource("Assistant Access is off, so Ask First is not used now.", table: "Honesty", bundle: bundle, comment: "First row of the Assistant Access page in the app's Settings while the switch is off. Assistant Access and Ask First are names on the page. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0. Must not claim more than the English.")

    /// The switch's explanation (text 4).
    static let switchExplanation = LocalizedStringResource("Lets Siri, Shortcuts and other assistants on this device use Photivra Nope Camera's actions, such as taking a photo or switching lenses. While this is off, the app refuses its actions.", table: "Honesty", bundle: bundle, comment: "Explains the Assistant Access switch in the app's Settings. Siri and Shortcuts are Apple's names. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0. Must not claim more than the English.")

    /// An Ask First choice's name (text 5).
    ///
    /// - Parameter level: The choice.
    /// - Returns: The name.
    static func name(of level: AssistantAskLevel) -> LocalizedStringResource {
        switch level {
        case .everyAction: LocalizedStringResource("Every Action", table: "Honesty", bundle: bundle, comment: "A choice of Ask First on the app's Assistant Access page: the app asks before every action. A name in the app's Settings.")
        case .beforePhoto: LocalizedStringResource("Only Before a Photo", table: "Honesty", bundle: bundle, comment: "A choice of Ask First on the app's Assistant Access page: the app asks only before an action that takes photos. A name in the app's Settings.")
        case .never: LocalizedStringResource("Ask First: Never", defaultValue: "Never", table: "Honesty", bundle: bundle, comment: "A choice of Ask First on the app's Assistant Access page: the app never asks first. A name in the app's Settings.")
        }
    }

    /// An Ask First choice's sentence (texts 6 to 8).
    ///
    /// - Parameter level: The choice.
    /// - Returns: The sentence.
    static func sentence(of level: AssistantAskLevel) -> LocalizedStringResource {
        switch level {
        case .everyAction: LocalizedStringResource("Photivra Nope Camera names each action and asks before it runs.", table: "Honesty", bundle: bundle, comment: "Explains the Every Action choice of Ask First on the app's Assistant Access page. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0. Must not claim more than the English.")
        case .beforePhoto: LocalizedStringResource("Changes run without asking. Photivra Nope Camera asks before an action that takes photos or records video.", table: "Honesty", bundle: bundle, comment: "Explains the Only Before a Photo choice of Ask First on the app's Assistant Access page. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Approved by the maintainer, 2026-12-23. Must not claim more than the English.")
        case .never: LocalizedStringResource("Actions run without asking.", table: "Honesty", bundle: bundle, comment: "Explains the Never choice of Ask First on the app's Assistant Access page. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0. Must not claim more than the English.")
        }
    }

    /// The Ask First footer (text 9).
    static let askFooter = LocalizedStringResource("An automation that runs with no one there can’t answer, so it stops at the question.", table: "Honesty", bundle: bundle, comment: "Under the Ask First choices on the app's Assistant Access page: a Shortcuts automation that runs unattended stops at the app's question. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0. Must not claim more than the English.")

    /// The What Assistants Get header.
    static let whatAssistantsGetHeader = LocalizedStringResource("What Assistants Get", table: "Honesty", bundle: bundle, comment: "Section header on the app's Assistant Access page: what Siri, Shortcuts and other assistants can learn from nope.")

    /// What Assistants Get, 1 (text 10).
    static let whatAssistantsGet1 = LocalizedStringResource("After an action, the assistant gets one sentence about what happened, such as “Photo saved.” It never gets a photo, a video, a location or a file’s details from Photivra Nope Camera.", table: "Honesty", bundle: bundle, comment: "On the app's Assistant Access page. \"Photo saved.\" quotes Siri's answer; use its translation. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Approved by the maintainer, 2026-12-23. Must not claim more than the English: \"from nope.\" is part of the claim.")

    /// What Assistants Get, 2 (text 11).
    static let whatAssistantsGet2 = LocalizedStringResource("While access is on, assistants can see the names of your presets. No action changes a Privacy setting, and a preset applied this way leaves your privacy settings as they are.", table: "Honesty", bundle: bundle, comment: "On the app's Assistant Access page. Privacy is the name of the group in the app's Settings. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0. Must not claim more than the English.")

    /// What Assistants Get, 3 (text 12).
    static let whatAssistantsGet3 = LocalizedStringResource("This covers Photivra Nope Camera’s own actions. The shutter, the volume buttons, Camera Control, the Apple Watch app and the Control Center controls are not affected. Photos saved to Photos, and what Siri or other apps can see or do outside the app, are up to iOS.", table: "Honesty", bundle: bundle, comment: "On the app's Assistant Access page. Camera Control, Apple Watch, Control Center, Photos, Siri and iOS are Apple's names. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0. Must not claim more than the English.")

    /// The This Session header (text 13).
    static let sessionHeader = LocalizedStringResource("This Session", table: "Honesty", bundle: bundle, comment: "Section header on the app's Assistant Access page: the assistant requests since the app opened.")

    /// The This Session list while it is empty (text 13).
    static let noRequests = LocalizedStringResource("No requests since Photivra Nope Camera opened.", table: "Honesty", bundle: bundle, comment: "On the app's Assistant Access page when no assistant asked for anything since the app opened. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name.")

    /// The This Session footer (text 13).
    static let sessionFooter = LocalizedStringResource("Kept in memory only. Cleared when Photivra Nope Camera closes.", table: "Honesty", bundle: bundle, comment: "Under the This Session list on the app's Assistant Access page. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0. Must not claim more than the English.")

    /// The tip (text 22).
    static var tip: String {
        String(localized: "You’ve confirmed 5 assistant requests. You can change how Photivra Nope Camera asks.", table: "Honesty", bundle: .module, comment: "Tip on the app's camera, shown once after the person confirmed five Siri or Shortcuts requests. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0.")
    }

    /// The refusal card (text 21).
    ///
    /// - Parameter count: The requests refused since the app opened, at least 1.
    /// - Returns: The sentence.
    static func refusals(_ count: Int) -> String {
        String(localized: "Assistant Access is off. Photivra Nope Camera refused \(count) requests since it opened.", table: "Honesty", bundle: .module, comment: "Card on the app's camera after Siri, Shortcuts or another assistant asked for an action while Assistant Access was off. The number is how many requests were refused. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0.")
    }

    /// The camera hint's text (text 20), shown and spoken: who ran the action, then what
    /// happened.
    ///
    /// - Parameter sentence: The sentence the assistant got.
    /// - Returns: "Siri or Shortcuts." and the sentence.
    static func hintText(_ sentence: String) -> String {
        String(localized: "Siri or Shortcuts. \(sentence)", table: "Honesty", bundle: .module, comment: "The hint on the app's camera after Siri, Shortcuts or another assistant ran an action, shown on screen and read by VoiceOver. The app can't tell which one asked. Siri and Shortcuts are Apple's names. The placeholder is the sentence the assistant got, such as \"Now using the telephoto camera.\".")
    }

    /// One line of the This Session list: the action's name and what happened.
    ///
    /// - Parameter record: The request.
    /// - Returns: For example "Take Photo. Asked, allowed."
    static func line(for record: AssistantRequestRecord) -> String {
        let action = String(localized: name(of: record.action))
        let result = String(localized: name(of: record.result))
        return String(localized: "Assistant session line", defaultValue: "\(action). \(result)", table: "Honesty", bundle: .module, comment: "One line of the This Session list on the app's Assistant Access page: an action's name, then what happened, such as \"Take Photo. Asked, allowed.\".")
    }

    /// What happened to a request (text 14).
    ///
    /// - Parameter result: The result.
    /// - Returns: The words.
    static func name(of result: AssistantRequestResult) -> LocalizedStringResource {
        switch result {
        case .askedAllowed: LocalizedStringResource("Asked, allowed.", table: "Honesty", bundle: bundle, comment: "In the This Session list on the app's Assistant Access page: the app asked and the person allowed the action.")
        case .askedCancelled: LocalizedStringResource("Asked, canceled.", table: "Honesty", bundle: bundle, comment: "In the This Session list on the app's Assistant Access page: the app asked and the person cancelled.")
        case .ranWithoutAsking: LocalizedStringResource("Ran without asking.", table: "Honesty", bundle: bundle, comment: "In the This Session list on the app's Assistant Access page: the action ran without a question.")
        case .refused: LocalizedStringResource("Refused.", table: "Honesty", bundle: bundle, comment: "In the This Session list on the app's Assistant Access page: the app refused the action.")
        }
    }

    /// An action's name, as the Shortcuts app shows it.
    ///
    /// - Parameter action: The action.
    /// - Returns: The name.
    static func name(of action: AssistantAction) -> LocalizedStringResource {
        switch action {
        case .takePhoto: LocalizedStringResource("Assistant action: Take Photo", defaultValue: "Take Photo", bundle: bundle, comment: "The name of the app's Take Photo action, in the This Session list on the Assistant Access page.")
        case .takeBracket: LocalizedStringResource("Assistant action: Take Bracket", defaultValue: "Take Bracket", bundle: bundle, comment: "The name of the app's Take Bracket action, in the This Session list on the Assistant Access page.")
        case .startInterval: LocalizedStringResource("Assistant action: Start Interval Shooting", defaultValue: "Start Interval Shooting", bundle: bundle, comment: "The name of the app's Start Interval Shooting action, in the This Session list on the Assistant Access page.")
        case .stopInterval: LocalizedStringResource("Assistant action: Stop Interval Shooting", defaultValue: "Stop Interval Shooting", bundle: bundle, comment: "The name of the app's Stop Interval Shooting action, in the This Session list on the Assistant Access page.")
        case .switchLens: LocalizedStringResource("Assistant action: Switch Lens", defaultValue: "Switch Lens", bundle: bundle, comment: "The name of the app's Switch Lens action, in the This Session list on the Assistant Access page.")
        case .turnOnLight: LocalizedStringResource("Assistant action: Turn On the Light", defaultValue: "Turn On the Light", bundle: bundle, comment: "The name of the app's Turn On the Light action, in the This Session list on the Assistant Access page.")
        case .turnOffLight: LocalizedStringResource("Assistant action: Turn Off the Light", defaultValue: "Turn Off the Light", bundle: bundle, comment: "The name of the app's Turn Off the Light action, in the This Session list on the Assistant Access page.")
        case .setNightMode: LocalizedStringResource("Assistant action: Set Night Mode", defaultValue: "Set Night Mode", bundle: bundle, comment: "The name of the app's Set Night Mode action, in the This Session list on the Assistant Access page.")
        case .setFocusRange: LocalizedStringResource("Assistant action: Set Focus Range", defaultValue: "Set Focus Range", bundle: bundle, comment: "The name of the app's Set Focus Range action, in the This Session list on the Assistant Access page.")
        case .measureWhiteBalance: LocalizedStringResource("Assistant action: Measure White Balance", defaultValue: "Measure White Balance", bundle: bundle, comment: "The name of the app's Measure White Balance action, in the This Session list on the Assistant Access page.")
        case .setPhotoSize: LocalizedStringResource("Assistant action: Set Photo Size", defaultValue: "Set Photo Size", bundle: bundle, comment: "The name of the app's Set Photo Size action, in the This Session list on the Assistant Access page.")
        case .setFastShutter: LocalizedStringResource("Assistant action: Set Fast Shutter", defaultValue: "Set Fast Shutter", bundle: bundle, comment: "The name of the app's Set Fast Shutter action, in the This Session list on the Assistant Access page.")
        case .setFocusOnFaces: LocalizedStringResource("Assistant action: Set Focus on Faces", defaultValue: "Set Focus on Faces", bundle: bundle, comment: "The name of the app's Set Focus on Faces action, in the This Session list on the Assistant Access page.")
        case .applyPreset: LocalizedStringResource("Assistant action: Apply Preset", defaultValue: "Apply Preset", bundle: bundle, comment: "The name of the app's Apply Preset action, in the This Session list on the Assistant Access page.")
        case .choosePictureStyle: LocalizedStringResource("Assistant action: Choose LUT", defaultValue: "Choose LUT", bundle: bundle, comment: "The name of the app's Choose LUT action, in the This Session list on the Assistant Access page.")
        case .startRecording: LocalizedStringResource("Assistant action: Start Recording", defaultValue: "Start Recording", bundle: bundle, comment: "The name of the app's Start Recording action, in the This Session list on its Assistant Access page and in Help. The same name as in the Shortcuts app (issue #22).")
        case .stopRecording: LocalizedStringResource("Assistant action: Stop Recording", defaultValue: "Stop Recording", bundle: bundle, comment: "The name of the app's Stop Recording action, in the This Session list on its Assistant Access page and in Help. The same name as in the Shortcuts app (issue #22).")
        case .setCameraMode: LocalizedStringResource("Assistant action: Set Camera Mode", defaultValue: "Set Camera Mode", bundle: bundle, comment: "The name of the app's Set Camera Mode action, in the This Session list on its Assistant Access page and in Help. The same name as in the Shortcuts app (issue #22).")
        case .setSound: LocalizedStringResource("Assistant action: Set Sound", defaultValue: "Set Sound", bundle: bundle, comment: "The name of the app's Set Sound action, in the This Session list on its Assistant Access page and in Help. The same name as in the Shortcuts app (issue #22).")
        case .setVideoSwitch: LocalizedStringResource("Assistant action: Set Video Option", defaultValue: "Set Video Option", bundle: bundle, comment: "The name of the app's Set Video Option action, in the This Session list on its Assistant Access page and in Help. The same name as in the Shortcuts app (issue #22).")
        case .openCamera: LocalizedStringResource("Assistant action: Open the Camera", defaultValue: "Open the Camera", bundle: bundle, comment: "The name of the app's Open the Camera action.")
        case .openAssistantAccess: LocalizedStringResource("Assistant action: Open Assistant Access", defaultValue: "Open Assistant Access", bundle: bundle, comment: "The name of the app's Open Assistant Access action.")
        case .nightModeControl: SettingsText.nightMode
        case .liveActivityStop: LocalizedStringResource("Stop", bundle: bundle, comment: "Button that stops interval shooting.")
        }
    }
}
