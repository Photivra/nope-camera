import NopeCore
import SwiftUI

extension EnvironmentValues {
    /// The invitation to Quick Start, the short guide (issue #117), or `nil` where the camera
    /// shows no invitation card: the Lock Screen camera, previews and tests. The app sets it. The
    /// guide itself opens from Settings and Help either way.
    @Entry public var guideInvitation: GuideInvitation?
}

/// One page of Quick Start, the short guide (issue #117; `docs/design/finish-1.0.md`, section
/// 2.2): one idea, in a title, one or two short sentences and, for the two key ideas, a link to
/// the full explanation in Settings. Hide the Controls links to Start in Clean View, and the drive modes
/// page to Settings › Shooting Modes (issue #172; owner decision of 2026-12-05), which chooses
/// the modes the camera's row shows; its words are that page's title.
///
/// The pages follow the owner's list for 1.0.0 (2026-11-21): shooting, the two key ideas
/// (unprocessed photos and privacy) right after it, then lenses, Auto and manual, drive modes
/// and Q. Release 1.1.0 adds Hide the Controls after Lenses, so the two pages about the picture's
/// gestures are together (issue #174; docs/design/release-1.1.md, 30.3). The page order is the
/// enum's order; the raw values are not stored (`GuideInvitation` stores one Boolean). The words
/// describe only what ships, and name nothing a device may lack: the lens
/// sentence depends on the device's lenses, and the drive sentence names only Single, Timer
/// and Burst, which every device offers. Q is described as it is: a button that opens the
/// Quick Menu (its tiles are fixed; nothing here changes them).
///
/// Release 1.1.0 adds a ninth page, More in Help, whose one button opens Help's home (issue #237;
/// `docs/design/release-1.1-final.md`, section 15; decisions 121 and 122). It is shown only where
/// Help is offered and its file can be read (``pages(offersHelp:)``); elsewhere the guide has
/// eight pages, so no page ever shows a button that does nothing.
enum GuidePage: Int, CaseIterable, Identifiable {
    /// How to take a photo.
    case takePhoto
    /// The first key idea: as little processing as the camera allows.
    case unprocessed
    /// The second key idea: no internet, and the person chooses each photo's details.
    case privacy
    /// The lens buttons and Switch Camera.
    case lenses
    /// Hiding the controls: the clean-view swipe and its buttons (issue #174).
    case hideControls
    /// Auto and Manual.
    case autoAndManual
    /// The drive modes.
    case driveModes
    /// Q and Settings.
    case quickMenu
    /// More in Help: the way from the guide to Help's home (issue #237). The last page, shown
    /// only where Help is offered.
    case moreInHelp

    /// The page itself, so the pages can be listed with `ForEach`.
    var id: Self { self }

    /// The page's number, from 1. More in Help is the last page, so leaving it out changes no
    /// other page's number.
    var number: Int { rawValue + 1 }

    /// The pages the guide shows: all nine where Help is offered and its file can be read,
    /// otherwise the first eight, without More in Help.
    ///
    /// - Parameter offersHelp: Whether Help is offered and can be read.
    /// - Returns: The pages, in order.
    static func pages(offersHelp: Bool) -> [GuidePage] {
        offersHelp ? allCases : allCases.filter { $0 != .moreInHelp }
    }

    /// The page's title.
    var title: LocalizedStringResource {
        switch self {
        case .takePhoto: GuideText.takePhotoTitle
        case .unprocessed: GuideText.unprocessedTitle
        case .privacy: GuideText.privacyTitle
        case .lenses: GuideText.lensesTitle
        case .hideControls: GuideText.hideControlsTitle
        case .autoAndManual: GuideText.autoAndManualTitle
        case .driveModes: GuideText.driveModesTitle
        case .quickMenu: GuideText.quickMenuTitle
        case .moreInHelp: HelpText.moreInHelp
        }
    }

    /// The page's text.
    ///
    /// - Parameter lenses: What the device has, for the lens page.
    /// - Returns: The text.
    func text(lenses: GuideLenses) -> LocalizedStringResource {
        switch self {
        case .takePhoto: GuideText.takePhotoText
        case .unprocessed: GuideText.unprocessedText
        case .privacy: GuideText.privacyText
        case .lenses: GuideText.lensesText(lenses)
        case .hideControls: GuideText.hideControlsText
        case .autoAndManual: GuideText.autoAndManualText
        case .driveModes: GuideText.driveModesText
        case .quickMenu: GuideText.quickMenuText
        case .moreInHelp: GuideText.moreInHelpText
        }
    }

    /// The page's link into Settings: its words and the page it opens, or `nil`. Page 8 has no
    /// link: the way to Help is the ninth page's Open Help (issue #237), not a link on a page
    /// about something else.
    var link: (title: LocalizedStringResource, destination: SettingsID)? {
        switch self {
        case .unprocessed: (GuideText.aboutProcessing, .honesty)
        case .privacy: (SettingsText.details, .details)
        case .hideControls: (SettingsText.startInCleanView, .startInCleanView)
        case .driveModes: (SettingsText.shootingModes, .shootingModes)
        case .takePhoto, .lenses, .autoAndManual, .quickMenu, .moreInHelp: nil
        }
    }

    /// Whether the page's one primary action is Open Help, so Done is drawn as an outline
    /// (decision 121).
    var opensHelp: Bool { self == .moreInHelp }

    /// The page after this one among the pages shown, or `nil` on the last.
    ///
    /// - Parameter offersHelp: Whether Help is offered and can be read: without it, page 8 is
    ///   the last.
    /// - Returns: The next page, or `nil`.
    func next(offersHelp: Bool) -> GuidePage? {
        let pages = Self.pages(offersHelp: offersHelp)
        guard let index = pages.firstIndex(of: self), index + 1 < pages.count else { return nil }
        return pages[index + 1]
    }

    /// The page before this one, or `nil` on the first.
    var previous: GuidePage? { GuidePage(rawValue: rawValue - 1) }
}

/// What the device's cameras are, for the lens page's sentence and picture: nothing a device
/// lacks is named.
struct GuideLenses: Equatable {
    /// The rear lenses, in display order.
    let rear: [Lens]

    /// Whether the device has a front camera, so Switch Camera is shown.
    let hasFrontCamera: Bool

    /// Whether the device offers a choice of front lens (`Lens.frontChoices(in:)`), such as the
    /// iPad Air (5th generation)'s two front cameras, so the page says how to choose one.
    let offersFrontChoice: Bool

    /// Whether any lens saves Bayer RAW, for the picture of the format status.
    let supportsBayerRAW: Bool

    /// Reads the device's lenses.
    ///
    /// - Parameter lenses: The device's lenses (`DeviceCapabilities/lenses`), or none when they
    ///   aren't known yet; the guide then describes a device with two or more rear lenses and a
    ///   front camera, as most have, and shows RAW.
    init(_ lenses: [Lens]) {
        guard !lenses.isEmpty else {
            rear = []
            hasFrontCamera = true
            offersFrontChoice = false
            supportsBayerRAW = true
            return
        }
        rear = lenses.filter { $0.kind != .front }
        hasFrontCamera = lenses.contains { $0.kind == .front }
        offersFrontChoice = !Lens.frontChoices(in: lenses).isEmpty
        supportsBayerRAW = lenses.contains(where: \.supportsBayerRAW)
    }

    /// Whether the lens buttons offer a choice: two or more rear lenses, or the lenses aren't
    /// known.
    var offersLensChoice: Bool { rear.isEmpty || rear.count > 1 }
}

/// Quick Start, the short guide (issue #117; `docs/design/finish-1.0.md`, section 2.2; renamed by
/// issue #237): nine short pages in a sheet (eight where Help is not offered), one idea each,
/// opened from the camera's invitation card, from the Quick Start row in Settings › More and from
/// the row at the foot of Help's home.
///
/// Each page has a picture, a title (a heading), its text and, for the two key ideas, Hide the
/// Controls and the drive modes, a link that closes the guide and opens Settings at the full
/// explanation or the row. The last page, More in Help, has one filled button, Open Help, above
/// the controls; on that page Done is an outline, so the page has one primary action (decision
/// 121).
/// The pictures are the camera's own controls (the shutter, the lens buttons, Auto, the drive
/// words, Q) or a symbol, drawn by
/// the same views the camera uses, so no picture carries baked-in text and each follows text size,
/// language and night mode. They are decoration: hidden from VoiceOver and not buttons.
///
/// Moving: Back and Next (Done on the last page) under the page, with the page number between
/// them, and Close in the bar. A horizontal swipe moves between pages too; the arrow keys and
/// Escape work from a keyboard. Nothing advances by itself. Pages cross-fade with Reduce Motion
/// and slide otherwise; Back and Next follow the layout direction. At large text sizes the page
/// scrolls and the buttons stay pinned under it. Moving to a page announces its number and title
/// to VoiceOver.
struct GuideView: View {
    /// What the device's cameras are.
    let lenses: GuideLenses

    /// Called with a page of Settings when a link or Open Help is chosen: the presenter closes the
    /// guide and opens Settings there (``SettingsID/help`` for Open Help, decision 122).
    let openLink: (SettingsID) -> Void

    /// The page shown.
    @State private var page = GuidePage.takePhoto

    /// Whether the last move went forward, for the slide's direction.
    @State private var movedForward = true

    /// Closes the sheet.
    @Environment(\.dismiss) private var dismiss

    /// Whether Help is offered, for the last page: not in the Lock Screen camera.
    @Environment(\.offersHelp) private var offersHelp

    /// Whether Reduce Motion is on: pages cross-fade.
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The layout direction: Back and Next swap sides in right-to-left layouts, and so do the
    /// arrow keys and the swipe.
    @Environment(\.layoutDirection) private var layoutDirection

    /// Whether Night Mode is on, for Close (rule of ``NightBarBack``).
    @Environment(\.isNightMode) private var isNightMode

    /// Creates the guide at its first page.
    ///
    /// - Parameters:
    ///   - lenses: The device's lenses (`DeviceCapabilities/lenses`), or none when not known.
    ///   - openLink: Called with a Settings page when a link is chosen.
    init(lenses: [Lens], openLink: @escaping (SettingsID) -> Void) {
        self.lenses = GuideLenses(lenses)
        self.openLink = openLink
    }

    /// The page, the pinned buttons and the bar.
    var body: some View {
        NavigationStack {
            // The foot under the scrolling page, not inset over it: with a bottom inset, iPadOS
            // 26.5 kept the page from scrolling, and the end of a long page, such as Hide the
            // Controls' link, stayed under the foot (docs/TESTING.md, "The iOS 26.5 run of
            // 1.1.0").
            VStack(spacing: 0) {
                ScrollView {
                    pageContent(page)
                        .id(page)
                        .transition(transition)
                        .frame(maxWidth: NopeSize.pictureStackMaxWidth)
                        .padding(.horizontal, NopeSpace.l)
                        .padding(.vertical, NopeSpace.m)
                        .frame(maxWidth: .infinity)
                }
                .scrollBounceBehavior(.basedOnSize)
                .simultaneousGesture(swipe)
                foot
            }
            // The screen's own background, inside night mode's red multiply: the sheet's, which
            // the multiply can't reach, would show its gray.
            .background(.background, ignoresSafeAreaEdges: .all)
            .navigationTitle(Text(GuideText.title))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    // In Night Mode without the close role, whose mark the system may draw itself
                    // (an assumption: the role and the tint below were changed together, and
                    // together they made the X red on the device).
                    Button(role: isNightMode ? nil : .close) {
                        dismiss()
                    } label: {
                        Label { Text(GuideText.close) } icon: { Image(systemName: "xmark") }
                            .modifier(NightBarMark(isOn: isNightMode))
                    }
                    // As HelpButton: on a device the system draws a bar button's mark outside
                    // Night Mode's multiply and takes only the button's own tint; with the tint on
                    // the label alone the X was white on an iPad Air (5th generation) (item 50 of
                    // the 1.1 bug list).
                    .tint(isNightMode ? NopeColor.night : nil)
                    .keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier("guide.close")
                }
                // In Night Mode without the system's glass, which stayed gray outside Night
                // Mode's red (1424 pixels on the iPhone 18 Pro Simulator, iOS 27.2).
                .sharedBackgroundVisibility(isNightMode ? .hidden : .automatic)
            }
        }
        .accessibilityIdentifier("guide")
    }

    /// The pages shown: More in Help only where Help is offered and its file can be read.
    private var pages: [GuidePage] {
        GuidePage.pages(offersHelp: offersHelp && ManualLibrary.bundled != nil)
    }

    /// The page after the one shown, or `nil` on the last.
    private var nextPage: GuidePage? {
        page.next(offersHelp: pages.last == .moreInHelp)
    }

    /// How a page comes in: a cross-fade with Reduce Motion, otherwise a slide from the side the
    /// move went to.
    private var transition: AnyTransition {
        reduceMotion ? .opacity : .push(from: movedForward ? .trailing : .leading)
    }

    /// One page: the picture, the title, the text and the link.
    ///
    /// - Parameter page: The page.
    private func pageContent(_ page: GuidePage) -> some View {
        VStack(spacing: NopeSpace.m) {
            GuideFigure(page: page, lenses: lenses)
            Text(page.title)
                .font(.title2.bold())
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("guide.title")
            Text(page.text(lenses: lenses))
                .font(.body)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let link = page.link {
                Button {
                    openLink(link.destination)
                } label: {
                    HStack(spacing: NopeSpace.xxs) {
                        // Underlined, so the link isn't marked by color alone (night mode is red
                        // only).
                        Text(link.title)
                            .underline()
                            .multilineTextAlignment(.center)
                        Image(systemName: "chevron.forward")
                            .font(.footnote.weight(.semibold))
                            .accessibilityHidden(true)
                    }
                    .frame(minHeight: NopeSize.minTarget)
                    .contentShape(.rect)
                }
                .foregroundStyle(.primary)
                .accessibilityHint(Text(GuideText.linkHint))
                .accessibilityIdentifier("guide.link")
            }
        }
        .frame(maxWidth: .infinity)
    }

    /// What is pinned under the page: on More in Help, Open Help above the controls; the
    /// controls on every page.
    private var foot: some View {
        VStack(spacing: NopeSpace.s) {
            if page.opensHelp {
                openHelpButton
            }
            controls
        }
        .padding(.horizontal, NopeSpace.l)
        .padding(.vertical, NopeSpace.s)
        .frame(maxWidth: NopeSize.pictureStackMaxWidth + 2 * NopeSpace.l)
        .frame(maxWidth: .infinity)
        .background(NopeColor.pageStyle)
    }

    /// Open Help: the last page's one filled button, full width (decisions 121 and 122). It
    /// closes the guide and opens Help's home: from the camera through Settings, from Settings in
    /// place, as ``GuideSheet`` opens any link. The words wrap rather than truncate.
    private var openHelpButton: some View {
        Button {
            openLink(.help)
        } label: {
            Text(GuideText.openHelp)
                .multilineTextAlignment(.center)
        }
        .buttonStyle(NopePrimaryActionStyle())
        .accessibilityHint(Text(GuideText.openHelpHint))
        .accessibilityIdentifier("guide.openHelp")
    }

    /// Back, the page number and Next or Done: side by side; at large text sizes the page number
    /// over Back and Next; stacked when even those don't fit.
    private var controls: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: NopeSpace.s) {
                backButton
                    .frame(maxWidth: .infinity, alignment: .leading)
                pageNumber
                    .fixedSize()
                nextButton
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            // At large text sizes: the page number over Back and Next, which keep their sides.
            VStack(spacing: NopeSpace.xxs) {
                pageNumber
                HStack(spacing: NopeSpace.s) {
                    backButton
                    Spacer(minLength: 0)
                    nextButton
                }
            }
            VStack(spacing: NopeSpace.xs) {
                pageNumber
                nextButton
                backButton
            }
        }
    }

    /// "2 of 9", read as "Page, 2 of 9": the label "Page" and the number as its value. The total
    /// is the pages shown: 8 where Help is not offered.
    private var pageNumber: some View {
        Text(GuideText.pageNumber(page.number, of: pages.count))
            .font(.subheadline)
            .foregroundStyle(CameraStyle.secondaryText)
            .accessibilityLabel(Text(GuideText.page))
            .accessibilityValue(Text(GuideText.pageNumber(page.number, of: pages.count)))
            .accessibilityIdentifier("guide.pageNumber")
    }

    /// Back, or an empty space of the same size on the first page.
    @ViewBuilder private var backButton: some View {
        if page.previous != nil {
            Button(action: goBack) {
                Text(GuideText.back)
                    .fixedSize(horizontal: false, vertical: true)
            }
            // The camera's capsule, which has its night mode colors (the system's bordered
            // button nearly failed the contrast audit in night mode).
            .buttonStyle(NopeCapsuleStyle(size: NopeSize.capsuleLarge))
            .keyboardShortcut(layoutDirection == .rightToLeft ? .rightArrow : .leftArrow, modifiers: [])
            .accessibilityIdentifier("guide.back")
        } else {
            Color.clear
                .frame(width: 0, height: 0)
                .accessibilityHidden(true)
        }
    }

    /// Next, or Done on the last page, which closes the guide. On More in Help, Done is an
    /// outline, since Open Help is that page's one primary action (decision 121).
    @ViewBuilder private var nextButton: some View {
        if page.opensHelp {
            forwardButton.buttonStyle(NopeGuideOutlineStyle())
        } else {
            forwardButton.buttonStyle(NopeGuideNextStyle())
        }
    }

    /// Next or Done, before its style.
    private var forwardButton: some View {
        Button(action: goForward) {
            // On one line (issue #220, finding 3.5): a label that could wrap to any width let the
            // side-by-side layout always "fit", and at the largest size Next read one letter a
            // line. Unwrapped, it decides which layout of ``controls`` fits.
            Text(nextPage == nil ? GuideText.done : GuideText.next)
                .fixedSize()
        }
        .keyboardShortcut(layoutDirection == .rightToLeft ? .leftArrow : .rightArrow, modifiers: [])
        .accessibilityIdentifier(nextPage == nil ? "guide.done" : "guide.next")
    }

    /// A horizontal swipe moves a page: toward the leading edge goes forward. Vertical drags
    /// scroll the page as usual.
    private var swipe: some Gesture {
        DragGesture(minimumDistance: NopeSize.minTarget)
            .onEnded { value in
                let width = value.translation.width
                guard abs(width) > abs(value.translation.height) else { return }
                // A drag's translation is in the page's own coordinates, which a right-to-left
                // layout doesn't mirror: there, a drag to the right goes forward.
                let forward = layoutDirection == .rightToLeft ? width > 0 : width < 0
                if forward {
                    if nextPage != nil { goForward() }
                } else {
                    goBack()
                }
            }
    }

    /// Shows the next page, or closes the guide on the last.
    private func goForward() {
        guard let next = nextPage else {
            dismiss()
            return
        }
        move(to: next, forward: true)
    }

    /// Shows the page before, if any.
    private func goBack() {
        guard let previous = page.previous else { return }
        move(to: previous, forward: false)
    }

    /// Moves to a page and tells VoiceOver which.
    ///
    /// - Parameters:
    ///   - target: The page.
    ///   - forward: Whether the move goes forward.
    private func move(to target: GuidePage, forward: Bool) {
        movedForward = forward
        withAnimation(reduceMotion ? NopeMotion.fade : .snappy) { page = target }
        AccessibilityNotification.Announcement(GuideText.announcement(for: target, of: pages.count)).post()
    }
}

/// Next and Done in the guide: the filled capsule of the screen's one primary action, at its
/// natural width (``NopePrimaryActionStyle`` is full width).
struct NopeGuideNextStyle: PrimitiveButtonStyle {
    /// Creates the style. It holds no state.
    init() {}

    /// The button, in the system's prominent style.
    ///
    /// - Parameter configuration: The button's label, role and action.
    func makeBody(configuration: Configuration) -> some View {
        Button(role: configuration.role, action: configuration.trigger) {
            configuration.label
                .foregroundStyle(NopeColor.primaryActionLabel)
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.capsule)
        .controlSize(.large)
        .tint(NopeColor.primaryActionFill)
    }
}

/// Done on More in Help: the outline capsule of a secondary action, at its natural width, so the
/// page's one filled button is Open Help (decision 121). The outline and the words are the page's
/// primary text color, as Back's words and the page's text are, so both meet the text contrast
/// the page is audited for (more than the 3:1 an outline needs); night mode's red multiply makes
/// both red. The capsule is ``NopeSize/capsuleLarge`` (44 points) high,
/// so the target is 44 points or more.
struct NopeGuideOutlineStyle: ButtonStyle {
    /// Creates the style. It holds no state.
    init() {}

    /// The label in an outlined capsule, faded while pressed.
    ///
    /// - Parameter configuration: The button's label and press state.
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .foregroundStyle(.primary)
            .padding(.horizontal, NopeSpace.m)
            .frame(minHeight: NopeSize.capsuleLarge)
            .overlay {
                Capsule().strokeBorder(.primary, lineWidth: NopeSize.warningOutline)
            }
            .contentShape(.capsule)
            .contentShape(.hoverEffect, .capsule)
            .hoverEffect(.highlight)
            .opacity(NopeMotion.opacity(isPressed: configuration.isPressed))
    }
}

/// A guide page's picture: the camera control the page talks about, drawn by the camera's own
/// view on a black panel, or a symbol. Decoration only: hidden from VoiceOver and not touchable.
struct GuideFigure: View {
    /// The page.
    let page: GuidePage

    /// What the device's cameras are.
    let lenses: GuideLenses

    /// Creates the picture.
    ///
    /// - Parameters:
    ///   - page: The page.
    ///   - lenses: What the device's cameras are.
    init(page: GuidePage, lenses: GuideLenses) {
        self.page = page
        self.lenses = lenses
    }

    /// The panel and its picture.
    var body: some View {
        figure
            .frame(maxWidth: .infinity, minHeight: NopeSize.shutter + 2 * NopeSpace.l)
            .padding(.vertical, NopeSpace.m)
            .padding(.horizontal, NopeSpace.s)
            .background(NopeColor.background, in: RoundedRectangle(cornerRadius: NopeRadius.large))
            // The camera's controls in the camera's colors, in both appearances.
            .environment(
                \.colorScheme,
                ScreenAppearance.camera.colorScheme(isNightMode: false, system: nil, theme: NopeThemeState.drawn.theme)
                    ?? .dark)
            .foregroundStyle(NopeColor.label)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    /// The picture for the page.
    @ViewBuilder private var figure: some View {
        switch page {
        case .takePhoto:
            ShutterButton(isEnabled: true) {}
                .frame(width: NopeSize.shutter, height: NopeSize.shutter)
        case .unprocessed:
            formatStatus
        case .privacy:
            Image(systemName: "lock")
                .font(.largeTitle)
        case .lenses:
            HStack(spacing: NopeSpace.m) {
                if !lenses.rear.isEmpty {
                    LensButtons(lenses: lenses.rear, selectedID: selectedLensID) { _ in }
                }
                if lenses.hasFrontCamera {
                    CameraFlipButton(isFrontInUse: false) {}
                }
            }
        case .hideControls:
            hideControlsFigure
        case .autoAndManual:
            ManualControlsButton(isOn: false) {}
        case .driveModes:
            HStack(spacing: NopeSpace.xs) {
                ForEach([DriveWord.single, .timer, .burst]) { word in
                    Button {} label: { word.title }
                        .buttonStyle(NopeCapsuleStyle(isSelected: word == .single, size: NopeSize.driveWord, idleFill: .none))
                }
            }
        case .quickMenu:
            QuickButton(isOpen: false) {}
        case .moreInHelp:
            helpHomeFigure
        }
    }

    /// More in Help's picture: a small Help home, its search field over three rows. The rows are
    /// drawn as bars rather than words, so the picture never names a task Help may not have; the
    /// field says "Search Help", Help's own prompt.
    private var helpHomeFigure: some View {
        VStack(spacing: NopeSpace.xs) {
            HStack(spacing: NopeSpace.xs) {
                Image(systemName: "magnifyingglass")
                Text(ManualText.searchHelp)
                Spacer(minLength: 0)
            }
            .font(.subheadline)
            .foregroundStyle(CameraStyle.secondaryText)
            .padding(.horizontal, NopeSpace.s)
            .frame(minHeight: NopeSize.minTarget * 0.7)
            .background(NopeColor.controlFill, in: RoundedRectangle(cornerRadius: NopeRadius.small))
            ForEach([0.7, 0.85, 0.45], id: \.self) { length in
                HStack(spacing: NopeSpace.xs) {
                    Capsule()
                        .fill(CameraStyle.secondaryText)
                        .frame(width: NopeSize.shutter * length * 1.6, height: NopeSpace.xs)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.forward")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(CameraStyle.secondaryText)
                }
                .padding(.horizontal, NopeSpace.s)
                .frame(minHeight: NopeSize.minTarget * 0.75)
                .background(NopeColor.controlFill, in: RoundedRectangle(cornerRadius: NopeRadius.small))
            }
        }
        .frame(maxWidth: NopeSize.shutter * 3.5)
    }

    /// Hide the Controls' picture: the picture with a downward arrow on it, and the shutter below
    /// it, as clean view leaves them.
    private var hideControlsFigure: some View {
        VStack(spacing: NopeSpace.s) {
            Image(systemName: "arrow.down")
                .font(.largeTitle.weight(.semibold))
                // The picture's upright 3:4 shape, at least; it grows with the arrow at large text
                // sizes rather than clipping it.
                .frame(minWidth: NopeSize.shutter * 1.2, minHeight: NopeSize.shutter * 1.6)
                .padding(NopeSpace.xs)
                .overlay {
                    RoundedRectangle(cornerRadius: NopeRadius.small)
                        .strokeBorder(CameraStyle.secondaryText, lineWidth: 1)
                }
            ShutterButton(isEnabled: true) {}
                .frame(width: NopeSize.shutter, height: NopeSize.shutter)
        }
    }

    /// The rear lens shown selected: the wide lens, or the first.
    private var selectedLensID: Lens.ID? {
        (lenses.rear.first { $0.kind == .wide } ?? lenses.rear.first)?.id
    }

    /// The camera's format status as it shows before a photo: RAW with its seal, or, on a device
    /// without Bayer RAW, the Processed marker.
    @ViewBuilder private var formatStatus: some View {
        if lenses.supportsBayerRAW {
            HStack(spacing: NopeSpace.xs) {
                Image(systemName: "checkmark.seal.fill")
                    .foregroundStyle(CameraStyle.fact)
                Text(verbatim: "RAW")
            }
            .font(NopeFont.status)
        } else {
            HStack(spacing: NopeSpace.xs) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .warningMark()
                Text(GuideText.processed)
            }
            .font(NopeFont.status)
        }
    }
}

/// Presents Quick Start as a sheet, and opens Settings at a link's page, or Help's home after
/// Open Help, once the guide has closed.
struct GuideSheet: ViewModifier {
    /// Whether the guide is shown.
    @Binding var isPresented: Bool

    /// The device's lenses, or none when not known.
    let lenses: [Lens]

    /// Creates the modifier.
    ///
    /// - Parameters:
    ///   - isPresented: Whether the guide is shown.
    ///   - lenses: The device's lenses, or none when not known.
    init(isPresented: Binding<Bool>, lenses: [Lens]) {
        _isPresented = isPresented
        self.lenses = lenses
    }

    /// Opens Settings at a page: from the camera it opens Settings; inside Settings it moves to
    /// the page.
    @Environment(\.openSettingsAt) private var openSettingsAt

    /// Whether night mode is on, so the guide is red too.
    @Environment(\.isNightMode) private var isNightMode

    /// The invitation, answered when the guide opens, or `nil`.
    @Environment(\.guideInvitation) private var invitation

    /// The link chosen, opened once the guide has closed, so two presentations never change at
    /// once.
    @State private var pendingLink: SettingsID?

    /// The content with the guide's sheet.
    ///
    /// - Parameter content: The view that presents the guide.
    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $isPresented, onDismiss: openPendingLink) {
                GuideView(lenses: lenses) { link in
                    pendingLink = link
                    isPresented = false
                }
                .nightModeStyle(isNightMode)
                .presentationBackground(NopeColor.pageStyle)
                .presentationDetents([.large])
                // A form sheet on iPad and the iPhone Duo's inner display, with the text at a
                // readable width.
                .presentationSizing(.form)
            }
            // Opening the guide, from anywhere, answers the invitation.
            .onChange(of: isPresented) { _, isOpen in
                if isOpen { invitation?.guideOpened() }
            }
    }

    /// Opens Settings at the chosen link's page, once.
    private func openPendingLink() {
        guard let link = pendingLink else { return }
        pendingLink = nil
        openSettingsAt?(link)
    }
}

extension View {
    /// Presents Quick Start, the short guide, while `isPresented` is `true`.
    ///
    /// - Parameters:
    ///   - isPresented: Whether the guide is shown.
    ///   - lenses: The device's lenses, or none when not known.
    func guideSheet(isPresented: Binding<Bool>, lenses: [Lens]) -> some View {
        modifier(GuideSheet(isPresented: isPresented, lenses: lenses))
    }
}

/// The Quick Start row of Settings › More: opens the guide at its first page. About has no
/// such row (issue #228). Its mark is every Settings row's mark, from ``SettingsValueRow`` (issue
/// #220, finding 3.2).
///
/// The guide is presented by the screen that holds the row (``SwiftUICore/View/guideSheet(isPresented:lenses:)``
/// on Settings), not by the row: a sheet on a row of a lazy list closed when the row left the
/// list, which an accessibility audit's larger text sizes did behind the open guide.
struct GuideRow: View {
    /// The row's identifier, ``SettingsID/howToUse``.
    let id: SettingsID

    /// Whether the guide is shown.
    @Binding var showsGuide: Bool

    /// Creates the row.
    ///
    /// - Parameters:
    ///   - id: The row's identifier.
    ///   - showsGuide: Whether the guide is shown; the row sets it.
    init(id: SettingsID, showsGuide: Binding<Bool>) {
        self.id = id
        _showsGuide = showsGuide
    }

    /// The row: the guide's title and a chevron, as the page rows beside it.
    var body: some View {
        Button {
            showsGuide = true
        } label: {
            SettingsValueRow(title: SettingsText.howToUse, value: nil, mark: .chevron)
        }
        .foregroundStyle(.primary)
        .accessibilityHint(Text(GuideText.opensGuide))
        .settingsRow(id)
    }
}

/// The words of Quick Start, the short guide, as resources. Page 2 and 3 make the app's key
/// claims, so their titles and texts are in the `Honesty` table. Every string is a draft for the Honesty review
/// (`docs/design/finish-1.0.md`, section 8).
enum GuideText {
    /// The module's bundle, for the resources.
    static let bundle = SettingsText.bundle

    /// "Quick Start": the card's name on the camera, the guide's own name (string 500). Title
    /// case and sentence case are the same two words here, so the card and the guide share one
    /// string.
    static let cardTitle = title

    /// "Open".
    static let open = LocalizedStringResource(
        "Guide card: Open", defaultValue: "Open", bundle: bundle,
        comment: "Button on the camera's Quick Start card: opens the guide. A short word.")

    /// "Opens the guide.".
    static let opensGuide = LocalizedStringResource(
        "Opens the guide.", bundle: bundle,
        comment: "VoiceOver hint of the Open button on the camera's Quick Start card, and of the Quick Start rows in Settings and on Help's home page.")

    /// "Dismiss".
    static let dismiss = LocalizedStringResource(
        "Guide card: Dismiss", defaultValue: "Dismiss", bundle: bundle,
        comment: "VoiceOver and Voice Control name of the round ✕ button on the camera's Quick Start card. It hides the card for good; the guide stays in Settings.")

    /// "Hides this card.".
    static let hidesCard = LocalizedStringResource(
        "Hides this card. The guide stays in Settings.", bundle: bundle,
        comment: "VoiceOver hint of the Dismiss button on the camera's Quick Start card. Settings is the name of the app's settings screen.")

    /// "Quick Start" (string 500): the guide's title, the rows that open it in Settings › More and
    /// on Help's home, and the camera's card. It replaces "How to Use nope." (issue #237).
    static let title = LocalizedStringResource(
        "Quick Start", bundle: bundle,
        comment: "Name of the short guide to the camera: its title, the rows in Settings and on Help's home page that open it, and the small card on the camera that offers it. Replaces \"How to Use nope.\" and the card's \"How to use nope.\".")

    /// "Close".
    static let close = LocalizedStringResource(
        "Guide: Close", defaultValue: "Close", bundle: bundle,
        comment: "VoiceOver and Voice Control name of the ✕ button that closes the Quick Start guide.")

    /// "Next".
    static let next = LocalizedStringResource(
        "Guide: Next", defaultValue: "Next", bundle: bundle,
        comment: "Button under a page of the Quick Start guide: shows the next page.")

    /// "Back".
    static let back = LocalizedStringResource(
        "Guide: Back", defaultValue: "Back", bundle: bundle,
        comment: "Button under a page of the Quick Start guide: shows the page before.")

    /// "Done".
    static let done = LocalizedStringResource(
        "Guide: Done", defaultValue: "Done", bundle: bundle,
        comment: "Button under the last page of the Quick Start guide, in Next's place: closes the guide.")

    /// "Opens Settings.".
    static let linkHint = LocalizedStringResource(
        "Closes the guide and opens Settings.", bundle: bundle,
        comment: "VoiceOver hint of a link in the Quick Start guide: the guide closes and the app's Settings open at the page the link names.")

    /// "Open Help" (string 503): the one filled button on the last page.
    static let openHelp = LocalizedStringResource(
        "Open Help", bundle: bundle,
        comment: "The one filled button on the Quick Start guide's last page: closes the guide and opens Help's home page. Help is the name of the app's user manual.")

    /// "Closes the guide and opens Help." (string 505): Open Help's VoiceOver hint.
    static let openHelpHint = LocalizedStringResource(
        "Closes the guide and opens Help.", bundle: bundle,
        comment: "VoiceOver hint of the Open Help button on the Quick Start guide's last page. Help is the name of the app's user manual.")

    /// "2 of 9".
    ///
    /// - Parameters:
    ///   - number: The page's number, from 1.
    ///   - total: The number of pages.
    /// - Returns: The page number as shown.
    static func pageNumber(_ number: Int, of total: Int) -> LocalizedStringResource {
        LocalizedStringResource(
            "\(number) of \(total)", bundle: bundle,
            comment: "Page number under the Quick Start guide, between Back and Next, such as \"2 of 9\": the page shown, of how many.")
    }

    /// "Page": what VoiceOver calls the page number, read before it as "Page, 2 of 9". The
    /// number is the element's value, so the label and the shown text don't differ in length:
    /// a shown "2 of 7" labelled "Page 2 of 7" was reported as clipped text by the accessibility
    /// audit on iPad.
    static let page = LocalizedStringResource(
        "Guide: Page", defaultValue: "Page", bundle: bundle,
        comment: "VoiceOver label of the Quick Start guide's page number; VoiceOver reads the number after it, such as \"Page, 2 of 9\".")

    /// What VoiceOver hears when a page shows: "Page 2 of 9: Photos as the camera took them".
    ///
    /// - Parameters:
    ///   - page: The page.
    ///   - total: The number of pages shown: 9, or 8 where Help is not offered.
    /// - Returns: The announcement.
    static func announcement(for page: GuidePage, of total: Int) -> String {
        String(
            localized: "Page \(page.number) of \(total): \(String(localized: page.title))", bundle: .module,
            comment: "What VoiceOver says when a page of the Quick Start guide shows: the page's number, of how many, then the page's title, such as \"Page 2 of 9: Photos as the camera took them\".")
    }

    // Page 1.

    /// "Take a photo".
    static let takePhotoTitle = LocalizedStringResource(
        "Take a photo", bundle: bundle, comment: "Title of page 1 of the Quick Start guide. A heading.")

    /// Page 1's text.
    static let takePhotoText = LocalizedStringResource(
        "Press the shutter or a volume button. Photos are saved to the Photos app.", bundle: bundle,
        comment: "Page 1 of the Quick Start guide. The shutter is the large round button; the volume buttons are the device's own. Photos is the name of Apple's app: use its name in the language's iOS.")

    // Page 2: the first key idea.

    /// "Photos as the camera took them".
    static let unprocessedTitle = LocalizedStringResource(
        "Photos as the camera took them", table: "Honesty", bundle: bundle,
        comment: "Title of page 2 of the Quick Start guide: photos are saved with as little processing as possible. A heading. Must not claim more than the English. Draft for the Honesty review.")

    /// Page 2's text.
    static let unprocessedText = LocalizedStringResource(
        "Photivra Nope Camera saves each photo with as little processing as the camera allows, so it can look flatter or noisier at first.",
        table: "Honesty", bundle: bundle,
        comment: "Page 2 of the Quick Start guide. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Must not claim more than the English: as little processing as the camera allows, never none. Draft for the Honesty review.")

    /// "About processing".
    static let aboutProcessing = LocalizedStringResource(
        "About processing", bundle: bundle,
        comment: "Link on page 2 of the Quick Start guide: closes the guide and opens the Honesty page in Settings, which explains what the app does and doesn't process.")

    // Page 3: the second key idea.

    /// "Private by design".
    static let privacyTitle = LocalizedStringResource(
        "Private by design", table: "Honesty", bundle: bundle,
        comment: "Title of page 3 of the Quick Start guide: the app's privacy. A heading. Must not claim more than the English. Draft for the Honesty review.")

    /// Page 3's text.
    static let privacyText = LocalizedStringResource(
        "Photivra Nope Camera never connects to the internet, and you choose which details each photo keeps.", table: "Honesty", bundle: bundle,
        comment: "Page 3 of the Quick Start guide. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Must not claim more than the English: the app makes no network connections, and the person chooses the photo's optional details in Details in Each Photo. Draft for the Honesty review.")

    // Page 4.

    /// "Lenses".
    static let lensesTitle = LocalizedStringResource(
        "Guide: Lenses", defaultValue: "Lenses", bundle: bundle,
        comment: "Title of page 4 of the Quick Start guide: the lens buttons. A heading.")

    /// Page 4's text for the device's lenses: only what the device has is named.
    ///
    /// - Parameter lenses: What the device has.
    /// - Returns: The text.
    static func lensesText(_ lenses: GuideLenses) -> LocalizedStringResource {
        if lenses.offersFrontChoice { return frontChoiceText(lenses) }
        return switch (lenses.offersLensChoice, lenses.hasFrontCamera) {
        case (true, true):
            LocalizedStringResource(
                "Tap a lens to switch to it. Switch Camera turns to the front camera and back.", bundle: bundle,
                comment: "Page 4 of the Quick Start guide, on a device with two or more rear lenses and a front camera. Switch Camera is the name of the round button with arrows; use its translation.")
        case (true, false):
            LocalizedStringResource(
                "Tap a lens to switch to it.", bundle: bundle,
                comment: "Page 4 of the Quick Start guide, on a device with two or more rear lenses and no front camera.")
        case (false, true):
            LocalizedStringResource(
                "Switch Camera turns to the front camera and back.", bundle: bundle,
                comment: "Page 4 of the Quick Start guide, on a device with one rear lens and a front camera. Switch Camera is the name of the round button with arrows; use its translation.")
        case (false, false):
            LocalizedStringResource(
                "Photivra Nope Camera uses this device's one camera.", bundle: bundle,
                comment: "Page 4 of the Quick Start guide, on a device with only one camera. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name.")
        }
    }

    /// Page 4's text on a device with two front cameras (docs/plans/notes-1.1/FL.md): Switch
    /// Camera turns to them, and the lens buttons then choose between them.
    ///
    /// - Parameter lenses: What the device has; it offers a choice of front lens.
    /// - Returns: The text.
    static func frontChoiceText(_ lenses: GuideLenses) -> LocalizedStringResource {
        lenses.offersLensChoice
            ? LocalizedStringResource(
                "Tap a lens to switch to it. Switch Camera turns to the front cameras and back; on the front, the lens buttons choose between them.",
                bundle: bundle,
                comment: "Page 4 of the Quick Start guide, on a device with two or more rear lenses and two front cameras (such as some iPads). Switch Camera is the name of the round button with arrows; use its translation.")
            : LocalizedStringResource(
                "Switch Camera turns to the front cameras and back. On the front, tap a lens to choose between them.",
                bundle: bundle,
                comment: "Page 4 of the Quick Start guide, on a device with one rear lens and two front cameras (such as some iPads). Switch Camera is the name of the round button with arrows; use its translation.")
    }

    // Page 5 (issue #174).

    /// "Hide the Controls".
    static let hideControlsTitle = LocalizedStringResource(
        "Guide: Hide the Controls", defaultValue: "Hide the Controls", bundle: bundle,
        comment: "Title of page 5 of the Quick Start guide: hiding the camera's controls so only the picture and the shutter show. A heading. Use the same word for the controls as in Hide Controls and Show Controls.")

    /// Page 5's text (string 174 of docs/design/release-1.1.md, 39.2): the release has both the
    /// swipe in the empty area (issue #166) and the hidden status bar (issue #175), so the whole
    /// string names both; strings 213 and 214 are its forms for a release without one of them.
    static let hideControlsText = LocalizedStringResource(
        "Swipe down on the picture, or on the empty space below it, to hide everything except the shutter. Swipe up to bring the controls back. While the controls are hidden, the status bar is hidden too. Hide Controls in the Quick Menu and the Controls button do the same. Warnings about the photo always show. With VoiceOver or Switch Control, use the Hide Controls and Show Controls buttons.",
        bundle: bundle,
        comment: "Page 5 of the Quick Start guide. Hide Controls is the Quick Menu's tile and Controls the word on the button that replaces Last Photo while the controls are hidden; Show Controls is that button's VoiceOver name: use the same translations. The status bar is the system's time and battery at the top of the screen. VoiceOver and Switch Control are Apple's names: use their names in the language's iOS.")

    // Page 6.

    /// "Auto and manual".
    static let autoAndManualTitle = LocalizedStringResource(
        "Auto and manual", bundle: bundle,
        comment: "Title of page 6 of the Quick Start guide: full auto and the manual controls. A heading.")

    /// Page 6's text.
    static let autoAndManualText = LocalizedStringResource(
        "Tap Auto to set the exposure and focus yourself. Tap Manual to go back to full auto.", bundle: bundle,
        comment: "Page 6 of the Quick Start guide. Auto and Manual are the words the Manual Controls button shows on the camera; use the same translations.")

    // Page 7.

    /// "One photo or a series".
    static let driveModesTitle = LocalizedStringResource(
        "One photo or a series", bundle: bundle,
        comment: "Title of page 7 of the Quick Start guide: the drive modes. A heading.")

    /// Page 7's text.
    static let driveModesText = LocalizedStringResource(
        "Single, Timer, Burst and the other modes choose what a press does: one photo, a timer or a series.", bundle: bundle,
        comment: "Page 7 of the Quick Start guide. Single, Timer and Burst are drive mode words on the camera; use the same translations.")

    // Page 8.

    /// "Q and Settings".
    static let quickMenuTitle = LocalizedStringResource(
        "Q and Settings", bundle: bundle,
        comment: "Title of page 8 of the Quick Start guide. Q is the letter on the Quick Menu button, the same in every language; Settings is the app's settings screen.")

    /// Page 8's text (string 211 of docs/design/release-1.1.md, 39.2), with no link under it
    /// since issue #237: it names the one tile
    /// release 1.1.0 adds, Appearance (issue #138), and ships only with that tile.
    static let quickMenuText = LocalizedStringResource(
        "Tap Q to open the Quick Menu. Its last tile, Appearance, changes the app's colors. Everything else is in Settings.", bundle: bundle,
        comment: "Page 8 of the Quick Start guide. Q is the letter on the button, the same in every language; Quick Menu is the button's name; Appearance is the name of the Quick Menu's last tile, which opens the color themes: use the same translation; Settings is the app's settings screen. Describe Q only as a button that opens the menu.")

    // Page 9 (issue #237): its title is ``HelpText/moreInHelp`` (string 501).

    /// Page 9's text (string 502): what Help holds, and no more.
    static let moreInHelpText = LocalizedStringResource(
        "Help explains every control and setting. Search it, browse by task, or look up a word in the A to Z.", bundle: bundle,
        comment: "Page 9, the last page, of the Quick Start guide, under \"More in Help\". Help is the name of the app's user manual; \"A to Z\" is the name of Help's index: use the same translation. Must not promise more than Help holds.")

    /// "Processed", the camera's marker on a device without Bayer RAW, for page 2's picture.
    static let processed = LocalizedStringResource(
        "Guide picture: Processed", defaultValue: "Processed", table: "Honesty", bundle: bundle,
        comment: "The camera's format status, shown in the Quick Start guide's picture on a device whose lenses can't save RAW. Use the same translation as the camera's \"Processed\" marker. Must not claim more than the English.")
}
