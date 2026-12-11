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

    /// Closes the camera sheet a page is pushed in, so that page's Done closes the whole sheet
    /// (docs/design/release-1.1-final.md, 19): set by a sheet's root through
    /// ``SwiftUICore/View/sheetHelpButton(_:)``, `nil` elsewhere. A sheet presented from inside
    /// another starts again with `nil` (``HelpTopicHost``, `HelpOpener`).
    @Entry var closeSheet: DismissAction?

    /// Pushes Help's home page, with a search or none, onto the Settings stack: set by Settings
    /// for the Help row, the list's "?", About's Help row and "Search Help for". `nil` outside
    /// Settings, where those aren't drawn.
    @Entry var openHelpHome: OpenHelpHomeAction?
}

/// Pushes Help's home page. Call it like a function, with the search to show or none.
struct OpenHelpHomeAction {
    /// Pushes the page.
    private let handler: @MainActor (String) -> Void

    /// Creates the action.
    ///
    /// - Parameter handler: Pushes the page with the search, on the main actor.
    init(_ handler: @escaping @MainActor (String) -> Void) {
        self.handler = handler
    }

    /// Pushes the page.
    ///
    /// - Parameter search: The search to show on it, or none.
    @MainActor func callAsFunction(search: String = "") {
        handler(search)
    }
}

/// A Help topic pushed inside Settings from a "?" or Learn More, with the screen that opened it,
/// so the topic draws All Help Topics at its foot and no Open in Settings for that screen's
/// setting (`docs/design/manual-1.1.md`, 5.2).
struct HelpTopicPage: Hashable {
    /// The topic.
    let topic: ManualTopicID

    /// The identifier of the page or row whose control opened it.
    let screen: String

    /// Creates a page for a topic opened from a screen.
    ///
    /// - Parameters:
    ///   - topic: The topic.
    ///   - screen: The identifier of the page or row whose control opened it.
    init(topic: ManualTopicID, screen: String) {
        self.topic = topic
        self.screen = screen
    }
}

/// Help's home page pushed inside Settings, with a search to show or none.
struct HelpHomePage: Hashable {
    /// The search shown on the page.
    let search: String

    /// Creates Help's home page with a search.
    ///
    /// - Parameter search: The search shown on the page, or an empty string for none.
    init(search: String) {
        self.search = search
    }
}

extension View {
    /// Registers Help's pages on the Settings stack: Help's own pages, a topic opened from a "?"
    /// or Learn More, and the home page with a search. Call it once, on the stack's root.
    ///
    /// - Parameter manual: The manual, or `nil` when its file can't be read: nothing is
    ///   registered, and no control pushes a page of Help.
    @ViewBuilder
    func settingsHelpDestinations(_ manual: Manual?) -> some View {
        if let manual {
            manualDestinations(manual)
                .navigationDestination(for: HelpTopicPage.self) { page in
                    if let topic = manual.topic(page.topic) {
                        ManualTopicView(manual: manual, topic: topic, anchor: nil)
                            .environment(\.manualOpenedFrom, page.screen)
                            .nightBarBack()
                    } else {
                        ManualHomeView(manual: manual)
                            .nightBarBack()
                    }
                }
                .navigationDestination(for: HelpHomePage.self) { page in
                    ManualHomeView(manual: manual, searchText: page.search)
                        .nightBarBack()
                }
        } else {
            self
        }
    }

    /// Puts a sheet's "?" in its navigation bar, on the trailing side before Done
    /// (`docs/design/manual-1.1.md`, 5.1 and 20.4), and presents its topic as a sheet from here,
    /// over the sheet; Done returns to the sheet below, unchanged (5.2). Put it on the root of the
    /// sheet's navigation stack, or on a page pushed in it.
    ///
    /// - Parameter screen: The sheet's identifier in the help map, such as `sheet.manualTools`.
    func sheetHelpButton(_ screen: String) -> some View {
        modifier(SheetHelpButton(screen: screen))
    }

    /// Draws Learn More under a Settings row (`docs/design/manual-1.1.md`, 5.1 and 20.4): on a
    /// line of its own in the explanation's footnote style, its own element and target, while
    /// the row keeps its own action. The row's identifier goes on the row, and its scroll
    /// identity on the row and the link together, as ``SwiftUICore/View/settingsRow(_:)`` gives
    /// them to a row alone. Nothing is added where the topic isn't in the file.
    ///
    /// - Parameters:
    ///   - id: The row's identifier.
    ///   - screen: The identifier the help map knows the row by; the row's own by default.
    func settingsRow(_ id: SettingsID, learnMore screen: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            accessibilityIdentifier(id.rawValue)
            LearnMoreLink(screen: screen ?? id.rawValue)
                .font(.footnote)
        }
        .id(id)
    }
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
                    .environment(\.closeSheet, nil)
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
/// R27 and R28 are the guide's link and Settings search's last Help row. R3 (the row in place of
/// a "?" that doesn't fit) and R30 (the iPad menu command) aren't built: see
/// `docs/plans/notes-1.1/ML.md`.
enum HelpText {
    /// R27, "More in Help" (string 501 of `docs/design/release-1.1-final.md`): the title of the
    /// Quick Start guide's last page, whose Open Help button opens Help's home (issue #237).
    static let moreInHelp = LocalizedStringResource(
        "More in Help", bundle: SettingsText.bundle,
        comment: "Title of the Quick Start guide's last page, which leads to the app's Help. Help is the name of the app's user manual. A heading.")

    /// R28, "Search Help for “%@”": the last row of the Help section in Settings search.
    ///
    /// - Parameter search: The search text.
    /// - Returns: The row's words.
    static func searchHelpFor(_ search: String) -> LocalizedStringResource {
        LocalizedStringResource(
            "Search Help for “%@”", defaultValue: "Search Help for “\(search)”", bundle: SettingsText.bundle,
            comment: "Settings search: the last row of the Help section, which opens Help, the app's user manual, searching for the same text. The placeholder is the search text.")
    }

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
                    .environment(\.closeSheet, nil)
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

    /// Whether Night Mode is on: the symbol is then drawn in the night red, not in the system's
    /// blue, and the button takes the night red as its tint, for a real iPad, where the system
    /// draws the mark outside Night Mode's filter (``HelpMark``).
    @Environment(\.isNightMode) private var isNightMode

    /// Creates the button.
    ///
    /// - Parameter screen: The screen whose topic it opens.
    init(screen: HelpScreen) {
        self.screen = screen.rawValue
    }

    /// Creates the button for a Settings page or a sheet.
    ///
    /// - Parameter screen: The page's or sheet's identifier in the help map, such as
    ///   `settings.formats` or `sheet.bracket`.
    init(screen: String) {
        self.screen = screen
    }

    /// The button.
    var body: some View {
        HelpOpener(screen: screen) { topic, open in
            Button(action: open) {
                HelpMark(isNightMode: isNightMode)
            }
            // On a real iPad the system draws a bar item's mark itself, outside Night Mode's
            // multiply, and takes only the tint (``HelpMark``).
            .tint(isNightMode ? NopeColor.night : nil)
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

    /// Creates the link for a Settings row.
    ///
    /// - Parameter screen: The row's identifier in the help map, such as
    ///   `settings.focusOnFaces`.
    init(screen: String) {
        self.screen = screen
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

/// A sheet's "?" in its bar, with the sheet's host for the topic
/// (``SwiftUICore/View/sheetHelpButton(_:)``), and on a page pushed inside the sheet the sheet's
/// Done after it (docs/design/release-1.1-final.md, 19; decision 128).
///
/// The root of the sheet has its own Done, and passes the action that closes the sheet to the
/// pages pushed from it (``SwiftUICore/EnvironmentValues/closeSheet``). A page that finds that
/// action is a pushed page, whose own dismiss would only go back, so it draws Done with the
/// sheet's action.
private struct SheetHelpButton: ViewModifier {
    /// The sheet's identifier in the help map.
    let screen: String

    /// Whether Night Mode is on, for the bar item's background.
    @Environment(\.isNightMode) private var isNightMode

    /// Closes the sheet, set by the sheet's root; `nil` on the root itself.
    @Environment(\.closeSheet) private var closeSheet

    /// Closes the sheet when this is its root (pops the page when it is pushed).
    @Environment(\.dismiss) private var dismiss

    /// The content with the "?", Done on a pushed page, and the host.
    ///
    /// - Parameter content: The sheet's root or pushed page.
    func body(content: Content) -> some View {
        content
            // Inside the content only: the pages pushed from it have it.
            .environment(\.closeSheet, closeSheet ?? dismiss)
            // A page pushed in the sheet (it has the sheet's close action) gets the night back
            // button, before its "?" and Done.
            .modifier(SheetPageNightBack(isPushed: closeSheet != nil))
            .toolbar { HelpToolbarItem(screen: screen, isNightMode: isNightMode, closeSheet: closeSheet) }
            .helpTopicHost()
    }
}

/// The night back button (``SwiftUICore/View/nightBarBack()``) on a page pushed inside a camera
/// sheet; the sheet's root is left as it is.
private struct SheetPageNightBack: ViewModifier {
    /// Whether the page is pushed inside the sheet.
    let isPushed: Bool

    /// The page, with the night back button when it is pushed.
    ///
    /// - Parameter content: The sheet's root or pushed page.
    func body(content: Content) -> some View {
        if isPushed {
            content.nightBarBack()
        } else {
            content
        }
    }
}

/// The "?" as a bar item on the trailing side, before Done. In Night Mode the system's glass
/// behind it is left out: the system draws it gray, outside the views Night Mode's red reaches
/// (Done is drawn in the tint, red). On a real iPad the system also draws the mark itself outside
/// that red and ignores the label's style, so the button takes the night red as its tint
/// (``HelpButton``, ``HelpHomeButton``; measured on an iPad Air 5, white without it).
///
/// On a page pushed inside a camera sheet (given the sheet's
/// ``SwiftUICore/EnvironmentValues/closeSheet``) it is followed by the sheet's Done, which
/// closes the whole sheet: a pushed page shows back, then "?" and Done
/// (docs/design/release-1.1-final.md, 19; decision 128).
struct HelpToolbarItem: ToolbarContent {
    /// The page's or sheet's identifier in the help map, or `nil` for the Settings list's "?",
    /// which opens Help's home page.
    let screen: String?

    /// Whether Night Mode is on.
    let isNightMode: Bool

    /// Closes the camera sheet this page is pushed in, or `nil` on a sheet's root and outside
    /// camera sheets.
    let closeSheet: DismissAction?

    /// Creates the item.
    ///
    /// - Parameters:
    ///   - screen: The page's or sheet's identifier, or `nil` for the Settings list.
    ///   - isNightMode: Whether Night Mode is on.
    ///   - closeSheet: Closes the camera sheet the page is pushed in, which adds the sheet's
    ///     Done after the "?"; `nil` for none.
    init(screen: String?, isNightMode: Bool, closeSheet: DismissAction? = nil) {
        self.screen = screen
        self.isNightMode = isNightMode
        self.closeSheet = closeSheet
    }

    /// The item.
    var body: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            if let screen {
                HelpButton(screen: screen)
            } else {
                HelpHomeButton()
            }
        }
        .sharedBackgroundVisibility(isNightMode ? .hidden : .automatic)
        if let closeSheet {
            ToolbarItem(placement: .confirmationAction) {
                DoneButton { closeSheet() }
            }
        }
    }
}

/// The Settings list's "?" (`docs/design/manual-1.1.md`, 20.4): opens Help's home page, pushed.
/// VoiceOver reads "Help" alone, with the hint "Opens Help at this topic." (20.2); its Voice
/// Control name is "Help". Nothing is drawn where Help isn't offered or its file can't be read.
struct HelpHomeButton: View {
    /// Pushes Help's home page.
    @Environment(\.openHelpHome) private var openHelpHome

    /// Whether Help is offered here.
    @Environment(\.offersHelp) private var offersHelp

    /// Whether Night Mode is on, for the symbol's color (as ``HelpButton``).
    @Environment(\.isNightMode) private var isNightMode

    /// Creates the button.
    init() {}

    /// The button.
    var body: some View {
        if offersHelp, ManualLibrary.bundled != nil, let openHelpHome {
            Button {
                openHelpHome()
            } label: {
                HelpMark(isNightMode: isNightMode)
            }
            // As ``HelpButton``: the night red, whether or not the multiply reaches the mark.
            .tint(isNightMode ? NopeColor.night : nil)
            .accessibilityHint(Text(HelpText.opensTopic))
            .accessibilityInputLabels([Text(ManualText.help)])
            .accessibilityShowsLargeContentViewer()
            .accessibilityIdentifier("help.button.settings")
        }
    }
}

/// The mark of a "?" (docs/design/release-1.1-final.md, 19; decision 129): the plain
/// `questionmark`, as the system's glass behind a bar item is already a circle, in the text
/// color of the screen it is on, as the back mark is drawn, not in the tint. With Standard that
/// is the system's primary color, white on the camera's dark sheets; in another theme the
/// theme's text color; in Night Mode the night red (``NopeColor/night``), as the night back
/// button (``NightBackButton``). Its frame is at least 44 by 44 points (issue #234).
///
/// That holds where the mark is drawn inside the filter, as on the Simulator. On a real iPad the
/// system draws a bar item's mark itself, outside Night Mode's multiply, and ignores this style
/// (measured on an iPad Air 5: white, and white even with a green style); there the button's tint,
/// the night red, colors it (``HelpButton``, ``HelpHomeButton``). A tint on the label alone, or a
/// white tint, left it white on the device.
///
/// The tint drew it dark on the dark glass of the camera's sheets and of Settings in the dark
/// setting, measured at 1.85:1 or less (`BarButtonUITests`; docs/plans/notes-1.1/HB.md).
struct HelpMark: View {
    /// Whether Night Mode is on.
    let isNightMode: Bool

    /// Creates the mark.
    ///
    /// - Parameter isNightMode: Whether Night Mode is on.
    init(isNightMode: Bool) {
        self.isNightMode = isNightMode
    }

    /// The mark, with its name for the Large Content Viewer.
    var body: some View {
        Label {
            Text(ManualText.help)
        } icon: {
            Image(systemName: "questionmark")
        }
        .labelStyle(.iconOnly)
        // In Night Mode the night red itself, not the night ink: on a device the system draws a
        // bar button's label outside Night Mode's multiply, and the ink stayed white there (item
        // 30). The pure red is the same with or without the multiply.
        .foregroundStyle(isNightMode ? AnyShapeStyle(NopeColor.night) : NopeColor.primaryStyle)
        .nopeHitTarget()
    }
}

/// The Help row of Settings › More and of About (`docs/design/manual-1.1.md`, 6.1 and 20.2,
/// R1): "Help" and a chevron, as the page rows beside it; it pushes Help's home page. Nothing is
/// drawn where Help isn't offered or its file can't be read.
struct HelpRow: View {
    /// The row's identifier: ``SettingsID/help``, or the About row's.
    let id: String

    /// Pushes Help's home page.
    @Environment(\.openHelpHome) private var openHelpHome

    /// Whether Help is offered here.
    @Environment(\.offersHelp) private var offersHelp

    /// Creates the row.
    ///
    /// - Parameter id: The row's identifier.
    init(id: String) {
        self.id = id
    }

    /// The row.
    var body: some View {
        if offersHelp, ManualLibrary.bundled != nil, let openHelpHome {
            Button {
                openHelpHome()
            } label: {
                SettingsValueRow(title: Text(ManualText.help), value: nil, mark: .chevron, details: [])
            }
            .foregroundStyle(.primary)
            .id(id)
            .accessibilityIdentifier(id)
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
