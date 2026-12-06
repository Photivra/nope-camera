import NopeCore
import SwiftUI

extension EnvironmentValues {
    /// Whether Help can be opened here (`docs/design/manual-1.1.md`, 20.4): `false` by default,
    /// so a "?" or Learn More is drawn only where the app turns it on. The app sets it for its own
    /// screens; the Lock Screen camera leaves it off, as it has no Help.
    @Entry public var offersHelp = false

    /// Pushes a Help topic onto the navigation stack the control is in, or `nil` where the
    /// control is on a sheet or popover, so the topic opens as a sheet of its own (5.2). Settings
    /// sets it once it registers Help's pages on its stack.
    @Entry var pushHelpTopic: PushHelpTopicAction?

    /// Presents a Help topic as a sheet from a stable view above the control
    /// (``SwiftUICore/View/helpTopicHost(as:)``), or `nil`, so the control presents it
    /// itself. A control in a list's footer or in a popover is rebuilt while a sheet covers it,
    /// which would end a sheet it presented.
    @Entry var presentHelpTopic: PresentHelpTopicAction?

    /// Presents a Help topic from the ready camera, for a warning chip's popover: the chip closes
    /// its popover, then calls this. `nil` outside the ready camera.
    @Entry var cameraHelpTopicHost: PresentHelpTopicAction?
}

/// Presents a Help topic as a sheet. Call it like a function with the manual, the topic and the
/// identifier of the screen whose control opened it.
struct PresentHelpTopicAction {
    /// Presents the topic.
    private let handler: @MainActor (HelpTopicRequest) -> Void

    /// Creates the action.
    ///
    /// - Parameter handler: Presents the topic, on the main actor.
    init(_ handler: @escaping @MainActor (HelpTopicRequest) -> Void) {
        self.handler = handler
    }

    /// Presents the topic.
    ///
    /// - Parameter request: The topic and where it was opened from.
    @MainActor func callAsFunction(_ request: HelpTopicRequest) {
        handler(request)
    }
}

/// A topic to show as a sheet, and the screen whose control opened it.
struct HelpTopicRequest: Identifiable {
    /// Identifies this request, so each opening presents its own sheet.
    let id = UUID()

    /// The manual.
    let manual: Manual

    /// The topic.
    let topic: Manual.Topic

    /// The screen whose "?" or Learn More opened it.
    let screen: String

    /// Makes a request with an identifier of its own.
    ///
    /// - Parameters:
    ///   - manual: The manual.
    ///   - topic: The topic.
    ///   - screen: The screen whose "?" or Learn More opened it.
    init(manual: Manual, topic: Manual.Topic, screen: String) {
        self.manual = manual
        self.topic = topic
        self.screen = screen
    }
}

/// Holds the sheet of a Help topic for the controls inside the view
/// (``SwiftUICore/View/helpTopicHost(as:)``).
struct HelpTopicHost: ViewModifier {
    /// The environment value the action is given to the view under.
    let key: WritableKeyPath<EnvironmentValues, PresentHelpTopicAction?>

    /// Makes the host.
    ///
    /// - Parameter key: The environment value the action is given to the view under.
    init(key: WritableKeyPath<EnvironmentValues, PresentHelpTopicAction?>) {
        self.key = key
    }

    /// The topic shown, or `nil`.
    @State private var shown: HelpTopicRequest?

    /// Whether Night Mode is on, for the sheet.
    @Environment(\.isNightMode) private var isNightMode

    /// Tells the app that a sheet opened or closed over the camera.
    @Environment(\.cameraPresentsSheet) private var presentsSheet

    /// Whether the topic is a sheet over the ready camera, which then is covered as by its other
    /// sheets: the sheet turns with the iPhone, the level's tap is held back and Keep Screen On
    /// isn't used. A topic over another sheet leaves that to the sheet below.
    private var coversCamera: Bool { key == \.cameraHelpTopicHost && shown != nil }

    /// The view, with the action its controls call and the sheet.
    ///
    /// - Parameter content: The view.
    func body(content: Content) -> some View {
        content
            .environment(key, PresentHelpTopicAction { request in shown = request })
            .transformEnvironment(\.cameraIsCovered) { $0 = $0 || coversCamera }
            .transformPreference(CameraCoveredPreference.self) { $0 = $0 || coversCamera }
            .onChange(of: coversCamera) { _, isCovered in presentsSheet(isCovered) }
            .sheet(item: $shown) { request in
                HelpTopicReader(manual: request.manual, topic: request.topic, screen: request.screen)
                    .nightModeStyle(isNightMode)
                    .persistentSystemOverlays(isNightMode ? .hidden : .automatic)
                    .presentationBackground(NopeColor.pageStyle)
            }
    }
}

extension View {
    /// Presents the Help topics that the "?" and Learn More inside the view open, from this view:
    /// put it on a view that stays while a sheet covers it, such as a sheet's navigation stack.
    ///
    /// - Parameter key: The environment value the action is given as:
    ///   ``SwiftUICore/EnvironmentValues/presentHelpTopic`` for the controls inside, or
    ///   ``SwiftUICore/EnvironmentValues/cameraHelpTopicHost`` for the warning chips' popovers.
    func helpTopicHost(as key: WritableKeyPath<EnvironmentValues, PresentHelpTopicAction?> = \.presentHelpTopic)
        -> some View
    {
        modifier(HelpTopicHost(key: key))
    }
}

/// Pushes a Help topic onto the navigation stack that shows it. Call it like a function with the
/// topic and the identifier of the screen whose control opened it.
struct PushHelpTopicAction {
    /// Pushes the topic.
    private let handler: @MainActor (ManualTopicID, String) -> Void

    /// Creates the action.
    ///
    /// - Parameter handler: Pushes the topic opened from the screen, on the main actor.
    init(_ handler: @escaping @MainActor (ManualTopicID, String) -> Void) {
        self.handler = handler
    }

    /// Pushes the topic.
    ///
    /// - Parameters:
    ///   - topic: The topic.
    ///   - screen: The screen whose "?" or Learn More opened it.
    @MainActor func callAsFunction(_ topic: ManualTopicID, from screen: String) {
        handler(topic, screen)
    }
}

/// The words of the "?" and Learn More (`docs/design/manual-1.1.md`, 20.2, strings R23 to R26).
/// R3 and R27 to R30 come with the Help row, the guide's link and Settings search's Help section.
enum HelpText {
    /// R23, "Help: %@": the accessibility label of a "?", with the topic's title.
    ///
    /// - Parameter title: The topic's title, from the manual's file.
    /// - Returns: The label.
    static func helpWithTopic(_ title: String) -> LocalizedStringResource {
        LocalizedStringResource(
            "Help: %@", defaultValue: "Help: \(title)", bundle: SettingsText.bundle,
            comment: "VoiceOver label of the Help button (a question mark) on a page or sheet: the word Help, then the title of the Help topic it opens. Help is the name of the app's user manual.")
    }

    /// R24: the VoiceOver hint of a "?".
    static let opensTopic = LocalizedStringResource(
        "Opens Help at this topic.", bundle: SettingsText.bundle,
        comment: "VoiceOver hint of the Help button (a question mark) on a page or sheet. Help is the name of the app's user manual.")

    /// R25, "Learn More": the link's visible words.
    static let learnMore = LocalizedStringResource(
        "Learn More", bundle: SettingsText.bundle,
        comment: "Link under an explanation that opens the Help topic about it. Help is the name of the app's user manual. Use the words the system uses for such a link.")

    /// R26, "Learn more about %@": the link's accessibility label, with the topic's title.
    ///
    /// - Parameter title: The topic's title, from the manual's file.
    /// - Returns: The label.
    static func learnMoreAbout(_ title: String) -> LocalizedStringResource {
        LocalizedStringResource(
            "Learn more about %@", defaultValue: "Learn more about \(title)", bundle: SettingsText.bundle,
            comment: "VoiceOver label of the Learn More link: the placeholder is the title of the Help topic it opens.")
    }
}

/// How a "?" or Learn More finds and opens its topic (`docs/design/manual-1.1.md`, 5.2 and 20.4).
///
/// The help map in the manual's file is the only source: a screen whose identifier has no topic
/// there draws no control, and neither does a screen where Help isn't offered (the Lock Screen
/// camera).
enum HelpLink {
    /// How a topic opens.
    enum Presentation: Equatable {
        /// Pushed onto the navigation stack the control is in (inside Settings).
        case push
        /// As a sheet of its own, with Done, over the sheet, popover or screen below.
        case sheet
    }

    /// The topic a screen's control opens.
    ///
    /// - Parameters:
    ///   - screen: The screen's identifier, such as `screen.everyTag`.
    ///   - manual: The manual, or `nil` when its file can't be read.
    ///   - offersHelp: Whether Help is offered here.
    /// - Returns: The topic, or `nil` when no control is drawn.
    static func topic(forScreen screen: String, in manual: Manual?, offersHelp: Bool) -> Manual.Topic? {
        guard offersHelp else { return nil }
        return manual?.topic(forScreen: screen)
    }

    /// How a topic opens from a control.
    ///
    /// - Parameter canPush: Whether the control is on a navigation stack that has Help's pages.
    /// - Returns: Pushed inside such a stack, a sheet elsewhere.
    static func presentation(canPush: Bool) -> Presentation {
        canPush ? .push : .sheet
    }
}

/// What a "?" and a Learn More share: the topic their screen opens, and opening it, pushed or as
/// a sheet.
private struct HelpOpener<Control: View>: View {
    /// The screen's identifier.
    let screen: String

    /// Draws the control for the topic, given the action that opens it.
    let label: @MainActor (Manual.Topic, @escaping @MainActor () -> Void) -> Control

    /// Whether Help is offered here.
    @Environment(\.offersHelp) private var offersHelp

    /// Pushes the topic, inside Settings.
    @Environment(\.pushHelpTopic) private var pushHelpTopic

    /// Presents the topic from a host above the control, or `nil`.
    @Environment(\.presentHelpTopic) private var presentHelpTopic

    /// Whether Night Mode is on, for the sheet.
    @Environment(\.isNightMode) private var isNightMode

    /// Whether the topic is shown as a sheet.
    @State private var showsTopic = false

    /// The manual the screen is looked up in: the bundled file.
    private var manual: Manual? { ManualLibrary.bundled }

    /// The control, or nothing when the screen has no topic here.
    var body: some View {
        if let manual, let topic = HelpLink.topic(forScreen: screen, in: manual, offersHelp: offersHelp) {
            label(topic) {
                switch HelpLink.presentation(canPush: pushHelpTopic != nil) {
                case .push: pushHelpTopic?(topic.id, from: screen)
                case .sheet:
                    if let presentHelpTopic {
                        presentHelpTopic(HelpTopicRequest(manual: manual, topic: topic, screen: screen))
                    } else {
                        showsTopic = true
                    }
                }
            }
            .sheet(isPresented: $showsTopic) {
                HelpTopicReader(manual: manual, topic: topic, screen: screen)
                    .nightModeStyle(isNightMode)
                    .persistentSystemOverlays(isNightMode ? .hidden : .automatic)
                    .presentationBackground(NopeColor.pageStyle)
            }
        }
    }
}

/// The Help button, "?", for a page's or sheet's navigation bar (`docs/design/manual-1.1.md`, 5.1
/// and 20.4): `questionmark.circle`, on the trailing side. VoiceOver reads "Help: " and the
/// topic's title, with the hint "Opens Help at this topic."; its Voice Control name is "Help".
/// Nothing is drawn for a screen whose topic is not in the file, or where Help isn't offered.
struct HelpButton: View {
    /// The screen's identifier.
    let screen: String

    /// Creates the button.
    ///
    /// - Parameter screen: The screen whose topic it opens.
    init(screen: HelpScreen) {
        self.screen = screen.rawValue
    }

    /// The button.
    var body: some View {
        HelpOpener(screen: screen) { topic, open in
            Button(action: open) {
                Label {
                    Text(ManualText.help)
                } icon: {
                    Image(systemName: "questionmark.circle")
                }
                .labelStyle(.iconOnly)
            }
            .accessibilityLabel(Text(HelpText.helpWithTopic(topic.title)))
            .accessibilityHint(Text(HelpText.opensTopic))
            .accessibilityInputLabels([Text(ManualText.help)])
            .accessibilityShowsLargeContentViewer()
            .accessibilityIdentifier("help.button.\(screen)")
        }
    }
}

/// Learn More, on a line of its own under an explanation (`docs/design/manual-1.1.md`, 5.1 and
/// 20.4): in the explanation's text style, underlined, in the text color, with a target at least
/// 44 points high. It is its own element, a link for VoiceOver, read "Learn more about " and the
/// topic's title. Nothing is drawn for a screen whose topic is not in the file, or where Help
/// isn't offered.
struct LearnMoreLink: View {
    /// The screen's identifier.
    let screen: String

    /// Creates the link.
    ///
    /// - Parameter screen: The screen whose topic it opens.
    init(screen: HelpScreen) {
        self.screen = screen.rawValue
    }

    /// The link.
    var body: some View {
        HelpOpener(screen: screen) { topic, open in
            Button(action: open) {
                Text(HelpText.learnMore)
                    .underline()
                    .foregroundStyle(NopeColor.primaryStyle)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(minHeight: NopeSize.minTarget)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(HelpText.learnMoreAbout(topic.title)))
            .accessibilityAddTraits(.isLink)
            .accessibilityRemoveTraits(.isButton)
            .accessibilityInputLabels([Text(HelpText.learnMore)])
            .accessibilityIdentifier("help.learnMore.\(screen)")
        }
    }
}

/// A topic opened from a "?" or Learn More on a sheet, a popover or a screen outside Settings:
/// Help in its own navigation stack, at the topic, with Done (`docs/design/manual-1.1.md`, 5.2).
/// Done returns to what was below, unchanged; the topic's last row, All Help Topics, leads to
/// Help's home page.
///
/// Opening a setting from here would need Settings over a stack of sheets, so the topic's Open in
/// Settings buttons are left out; they are drawn where Help is pushed inside Settings.
struct HelpTopicReader: View {
    /// The manual.
    let manual: Manual

    /// The topic.
    let topic: Manual.Topic

    /// The screen whose control opened it.
    let screen: String

    /// The pages pushed above the topic.
    @State private var path: [ManualPage] = []

    /// Closes the sheet.
    @Environment(\.dismiss) private var dismiss

    /// Creates the reader.
    ///
    /// - Parameters:
    ///   - manual: The manual.
    ///   - topic: The topic.
    ///   - screen: The screen whose control opened it.
    init(manual: Manual, topic: Manual.Topic, screen: String) {
        self.manual = manual
        self.topic = topic
        self.screen = screen
    }

    /// The topic, in its navigation stack.
    var body: some View {
        NavigationStack(path: $path) {
            ManualTopicView(manual: manual, topic: topic, anchor: nil)
                .manualDestinations(manual)
                .environment(\.manualOpenedFrom, screen)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        DoneButton { dismiss() }
                    }
                }
        }
        .environment(\.openSettingsAt, nil)
        .environment(\.pushHelpTopic, nil)
        .environment(\.presentHelpTopic, nil)
    }
}
