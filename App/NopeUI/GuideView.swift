import NopeCore
import SwiftUI

extension EnvironmentValues {
    /// The invitation to Quick Start, the short guide (issue #117), or `nil` where the camera
    /// shows no invitation card: the Lock Screen camera, previews and tests. The app sets it. The
    /// guide itself opens from Settings and Help either way.
    @Entry public var guideInvitation: GuideInvitation?

    /// Which page about video Quick Start has (issue #22). The app sets it for every screen that
    /// opens the guide; ``GuideVideo/none`` in the Lock Screen camera, previews and tests.
    @Entry public var guideVideo = GuideVideo.none
}

/// Which page about video Quick Start has (issue #22), from what the camera offers.
public enum GuideVideo: Equatable, Sendable {
    /// No page: the device records no video, or Camera Modes is Photo Only.
    case none
    /// The camera shows the button that changes between Photo and Video
    /// (`VideoModel/offersModeButton`): Record a Video follows the drive modes and names the button.
    case besidePhoto
    /// Camera Modes is Video Only: the camera has no such button and takes no photo by itself, so
    /// Record a Video is the first page, in Take a Photo's place (the maintainer's decision of
    /// 2026-12-28).
    case only

    /// What the guide shows for a camera.
    ///
    /// - Parameters:
    ///   - isAvailable: Whether this device and app have Video at all (`VideoModel/isAvailable`).
    ///   - offer: Which of Photo and Video the person chose in Camera Modes (`VideoModel/offer`).
    public init(isAvailable: Bool, offer: CameraModeOffer) {
        guard isAvailable else {
            self = .none
            return
        }
        self = switch offer {
        case .photoAndVideo: .besidePhoto
        case .photoOnly: .none
        case .videoOnly: .only
        }
    }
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
/// Release 1.2.0 adds LUTs after the drive modes, shown only where styles are offered
/// (``pages(offersPictureStyles:video:)``), and takes out release 1.1.0's last page, More in Help
/// (issue #237): the last page, Q and Settings, ends with a link to Help's home instead, where
/// Help is offered (the maintainer's decision of 2026-12-22).
///
/// Release 1.3.0 adds Record a Video after the drive modes, on a device that records video
/// (issue #22; docs/design/release-1.3-ux.md, section 11). With Camera Modes set to Video Only the
/// camera takes no photo by itself, so that page comes first, without the button it otherwise
/// names, and Take a Photo is left out (the maintainer's decision of 2026-12-28).
enum GuidePage: CaseIterable, Identifiable {
    /// Recording a video where the camera is in Video only: the first page, in Take a Photo's place.
    case recordVideoOnly
    /// How to take a photo. Left out where the camera is in Video only.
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
    /// Recording a video (issue #22), shown only where the camera offers Video beside Photo.
    case recordVideo
    /// LUTs: the person's own color looks (issue #362), shown only where they are
    /// offered.
    case pictureStyles
    /// Q and Settings. The last page, which ends with the link to Help where Help is offered.
    case quickMenu

    /// The page itself, so the pages can be listed with `ForEach`.
    var id: Self { self }

    /// The pages the guide shows: LUTs only where styles are offered (the Lock Screen
    /// camera applies none), and one page about video where the camera offers Video: after the
    /// drive modes beside Photo, or first, in Take a Photo's place, in Video only.
    ///
    /// - Parameters:
    ///   - offersPictureStyles: Whether picture styles are offered.
    ///   - video: Which page about video the guide has. Defaults to ``GuideVideo/none``.
    /// - Returns: The pages, in order; never empty.
    static func pages(offersPictureStyles: Bool, video: GuideVideo = .none) -> [GuidePage] {
        allCases.filter { page in
            switch page {
            case .pictureStyles: offersPictureStyles
            case .recordVideo: video == .besidePhoto
            case .recordVideoOnly: video == .only
            case .takePhoto: video != .only
            default: true
            }
        }
    }

    /// The page's number among the pages shown.
    ///
    /// - Parameter pages: The pages shown, in order.
    /// - Returns: The number, from 1; 1 for a page that isn't shown.
    func number(in pages: [GuidePage]) -> Int {
        (pages.firstIndex(of: self) ?? 0) + 1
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
        case .recordVideo, .recordVideoOnly: GuideText.recordVideoTitle
        case .pictureStyles: SettingsText.pictureStyles
        case .quickMenu: GuideText.quickMenuTitle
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
        case .recordVideo: GuideText.recordVideoText
        case .recordVideoOnly: GuideText.recordVideoOnlyText
        case .pictureStyles: GuideText.pictureStylesText
        case .quickMenu: GuideText.quickMenuText
        }
    }

    /// The page's link: its words, its VoiceOver hint and the page of Settings it opens, or `nil`.
    /// The last page's link opens Help's home.
    ///
    /// - Parameter offersHelp: Whether Help is offered and can be read; without it the last page
    ///   has no link, so no link does nothing.
    /// - Returns: The link, or `nil` on a page without one.
    func link(offersHelp: Bool) -> GuideLink? {
        switch self {
        case .unprocessed: GuideLink(title: GuideText.aboutProcessing, destination: .honesty)
        case .privacy: GuideLink(title: SettingsText.details, destination: .details)
        case .hideControls: GuideLink(title: SettingsText.startInCleanView, destination: .startInCleanView)
        case .driveModes: GuideLink(title: SettingsText.shootingModes, destination: .shootingModes)
        case .recordVideo, .recordVideoOnly: GuideLink(title: SettingsText.title(of: .video), destination: .video)
        case .pictureStyles: GuideLink(title: SettingsText.pictureStyles, destination: .pictureStyles)
        case .quickMenu: offersHelp ? GuideLink(title: GuideText.openHelp, hint: GuideText.openHelpHint, destination: .help) : nil
        case .takePhoto, .lenses, .autoAndManual: nil
        }
    }

    /// The page after this one among the pages shown, or `nil` on the last.
    ///
    /// - Parameter pages: The pages shown, in order.
    /// - Returns: The next page, or `nil`.
    func next(in pages: [GuidePage]) -> GuidePage? {
        pages.drop(while: { $0 != self }).dropFirst().first
    }

    /// The page before this one among the pages shown, or `nil` on the first.
    ///
    /// - Parameter pages: The pages shown, in order.
    /// - Returns: The page before, or `nil`.
    func previous(in pages: [GuidePage]) -> GuidePage? {
        pages.prefix(while: { $0 != self }).last
    }
}

/// The link at the end of a guide page: it closes the guide and opens a page of Settings, or Help.
struct GuideLink {
    /// The link's words.
    let title: LocalizedStringResource

    /// What VoiceOver says the link does.
    let hint: LocalizedStringResource

    /// The page of Settings it opens; ``SettingsID/help`` opens Help's home.
    let destination: SettingsID

    /// Creates a link.
    ///
    /// - Parameters:
    ///   - title: The link's words.
    ///   - hint: What VoiceOver says the link does: that it opens Settings, unless given.
    ///   - destination: The page of Settings it opens.
    init(title: LocalizedStringResource, hint: LocalizedStringResource = GuideText.linkHint, destination: SettingsID) {
        self.title = title
        self.hint = hint
        self.destination = destination
    }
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
/// issue #237): short pages in a sheet (``GuidePage/pages(offersPictureStyles:video:)``), one idea
/// each, opened from the camera's invitation card, from the Quick Start row in Settings › More and
/// from the row at the foot of Help's home.
///
/// Each page has a picture, a title (a heading), its text and, for the two key ideas, Hide the
/// Controls, the drive modes and LUTs, a link that closes the guide and opens Settings
/// at the full explanation or the row. The last page ends with such a link to Help's home, where
/// Help is offered.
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

    /// Called with a page of Settings when a link is chosen: the presenter closes the guide and
    /// opens Settings there (``SettingsID/help`` for Open Help, decision 122).
    let openLink: (SettingsID) -> Void

    /// The page moved to, or `nil` while the guide is on its first page and nothing has moved.
    @State private var shownPage: GuidePage?

    /// Whether the last move went forward, for the slide's direction.
    @State private var movedForward = true

    /// Closes the sheet.
    @Environment(\.dismiss) private var dismiss

    /// Whether Help is offered, for the last page's link: not in the Lock Screen camera.
    @Environment(\.offersHelp) private var offersHelp

    /// The person's picture styles, or `nil` where they aren't offered and their page is left out.
    @Environment(\.pictureStyles) private var pictureStyles

    /// Which page about video the guide has.
    @Environment(\.guideVideo) private var video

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
                // On iPad the arrows don't reach the shortcuts of Back and Next.
                .pagingArrowKeys { offset in
                    if offset > 0 { goForward() } else { goBack() }
                }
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

    /// The pages shown: LUTs and Record a Video only where they are offered.
    private var pages: [GuidePage] {
        GuidePage.pages(offersPictureStyles: pictureStyles != nil, video: video)
    }

    /// The page shown: the first of the pages until the person moves, which is Record a Video
    /// where the camera is in Video only and Take a Photo otherwise.
    private var page: GuidePage {
        // The list always has pages: only three of them can be left out.
        shownPage ?? pages[0]
    }

    /// The page after the one shown, or `nil` on the last.
    private var nextPage: GuidePage? {
        page.next(in: pages)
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
            if let link = page.link(offersHelp: offersHelp && ManualLibrary.bundled != nil) {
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
                .accessibilityHint(Text(link.hint))
                .accessibilityIdentifier("guide.link")
            }
        }
        .frame(maxWidth: .infinity)
    }

    /// What is pinned under the page: the controls.
    private var foot: some View {
        controls
            .padding(.horizontal, NopeSpace.l)
            .padding(.vertical, NopeSpace.s)
            .frame(maxWidth: NopeSize.pictureStackMaxWidth + 2 * NopeSpace.l)
            .frame(maxWidth: .infinity)
            .background(NopeColor.pageStyle)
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
    /// is the pages shown: fewer where picture styles are not offered, more with Video.
    private var pageNumber: some View {
        Text(GuideText.pageNumber(page.number(in: pages), of: pages.count))
            .font(.subheadline)
            .foregroundStyle(CameraStyle.secondaryText)
            .accessibilityLabel(Text(GuideText.page))
            .accessibilityValue(Text(GuideText.pageNumber(page.number(in: pages), of: pages.count)))
            .accessibilityIdentifier("guide.pageNumber")
    }

    /// Back, or an empty space of the same size on the first page.
    @ViewBuilder private var backButton: some View {
        if page.previous(in: pages) != nil {
            Button(action: goBack) {
                // On one line, as Next below: when the iPhone Duo was unfolded on this page, the
                // label that could wrap was drawn as "Bac" over "k" with room beside it.
                Text(GuideText.back)
                    .fixedSize()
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

    /// Next, or Done on the last page, which closes the guide.
    private var nextButton: some View {
        Button(action: goForward) {
            // On one line (issue #220, finding 3.5): a label that could wrap to any width let the
            // side-by-side layout always "fit", and at the largest size Next read one letter a
            // line. Unwrapped, it decides which layout of ``controls`` fits.
            Text(nextPage == nil ? GuideText.done : GuideText.next)
                .fixedSize()
        }
        .buttonStyle(NopeGuideNextStyle())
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
        guard let previous = page.previous(in: pages) else { return }
        move(to: previous, forward: false)
    }

    /// Moves to a page and tells VoiceOver which.
    ///
    /// - Parameters:
    ///   - target: The page.
    ///   - forward: Whether the move goes forward.
    private func move(to target: GuidePage, forward: Bool) {
        movedForward = forward
        withAnimation(reduceMotion ? NopeMotion.fade : .snappy) { shownPage = target }
        AccessibilityNotification.Announcement(GuideText.announcement(for: target, in: pages)).post()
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
            // The camera's controls in the camera's colors.
            .environment(
                \.colorScheme,
                ScreenAppearance.colorScheme(isNightMode: false, theme: NopeThemeState.drawn.theme))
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
        case .recordVideo:
            HStack(spacing: NopeSpace.l) {
                Button {} label: {
                    Image(systemName: CameraModeButton.systemImage(in: .photo))
                        .font(.title3)
                }
                .buttonStyle(NopeIconButtonStyle())
                // The symbol stays inside its circle, which doesn't grow, and clear of the shutter.
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                ShutterButton(isEnabled: true, face: .record(isTimeLapse: false)) {}
                    .frame(width: NopeSize.shutter, height: NopeSize.shutter)
            }
        case .recordVideoOnly:
            // No button to change to Video: the camera is always in it.
            ShutterButton(isEnabled: true, face: .record(isTimeLapse: false)) {}
                .frame(width: NopeSize.shutter, height: NopeSize.shutter)
        case .pictureStyles:
            pictureStylesFigure
        case .quickMenu:
            QuickButton(isOpen: false) {}
        }
    }

    /// LUTs' picture: the picture with a color filter mark, between the arrows of the
    /// swipe that changes the style.
    private var pictureStylesFigure: some View {
        HStack(spacing: NopeSpace.s) {
            Image(systemName: "arrow.left")
                .font(.title2.weight(.semibold))
            Image(systemName: "camera.filters")
                .font(.largeTitle)
                // The upright shape of Hide the Controls' picture; it grows with the mark.
                .frame(minWidth: NopeSize.shutter * 1.2, minHeight: NopeSize.shutter * 1.6)
                .padding(NopeSpace.xs)
                .overlay {
                    RoundedRectangle(cornerRadius: NopeRadius.small)
                        .strokeBorder(CameraStyle.secondaryText, lineWidth: 1)
                }
            Image(systemName: "arrow.right")
                .font(.title2.weight(.semibold))
        }
        // Left and right are the hand's in every language, and the arrows don't mirror: in a
        // mirrored row they pointed at the picture instead of away from it.
        .environment(\.layoutDirection, .leftToRight)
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

/// Presents Quick Start as a sheet, and opens Settings at a link's page, or Help's home, once the guide has closed.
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
                .nightSheetStyle(isNightMode)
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

    /// "Open Help" (string 503): the link at the end of the last page.
    static let openHelp = LocalizedStringResource(
        "Open Help", bundle: bundle,
        comment: "Link at the end of the Quick Start guide's last page: closes the guide and opens Help's home page. Help is the name of the app's user manual.")

    /// "Closes the guide and opens Help." (string 505): Open Help's VoiceOver hint.
    static let openHelpHint = LocalizedStringResource(
        "Closes the guide and opens Help.", bundle: bundle,
        comment: "VoiceOver hint of the Open Help link on the Quick Start guide's last page. Help is the name of the app's user manual.")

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
    ///   - pages: The pages shown, in order.
    /// - Returns: The announcement.
    static func announcement(for page: GuidePage, in pages: [GuidePage]) -> String {
        String(
            localized: "Page \(page.number(in: pages)) of \(pages.count): \(String(localized: page.title))", bundle: .module,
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
        comment: "Title of page 2 of the Quick Start guide: photos are saved with as little processing as possible. A heading. Must not claim more than the English. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0.")

    /// Page 2's text.
    static let unprocessedText = LocalizedStringResource(
        "Photivra Nope Camera saves each photo with as little processing as the camera allows, so it can look flatter or noisier at first.",
        table: "Honesty", bundle: bundle,
        comment: "Page 2 of the Quick Start guide. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Must not claim more than the English: as little processing as the camera allows, never none. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0.")

    /// "About processing".
    static let aboutProcessing = LocalizedStringResource(
        "About processing", bundle: bundle,
        comment: "Link on page 2 of the Quick Start guide: closes the guide and opens the Honesty page in Settings, which explains what the app does and doesn't process.")

    // Page 3: the second key idea.

    /// "Private by design".
    static let privacyTitle = LocalizedStringResource(
        "Private by design", table: "Honesty", bundle: bundle,
        comment: "Title of page 3 of the Quick Start guide: the app's privacy. A heading. Must not claim more than the English. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0.")

    /// Page 3's text.
    static let privacyText = LocalizedStringResource(
        "Photivra Nope Camera never connects to the internet, and you choose which details each photo and video keeps.", table: "Honesty", bundle: bundle,
        comment: "Page 3 of the Quick Start guide. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Must not claim more than the English: the app makes no network connections, and the person chooses the files' optional details in Details in Each File. Approved by the maintainer, 2026-12-23.")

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

    /// Page 5's text: the swipe and the button, no more (the maintainer's decision of 2026-12-22).
    /// What else clean view does (the status bar, warnings, VoiceOver and Switch Control) is in
    /// Help's "Hide the controls".
    static let hideControlsText = LocalizedStringResource(
        "Swipe down to hide the controls. Swipe up or tap the Controls button to show them again.",
        bundle: bundle,
        comment: "Page 5 of the Quick Start guide. Controls is the word on the button that replaces Last Photo while the controls are hidden: use the same translation.")

    // Page 6.

    /// "Auto and manual".
    static let autoAndManualTitle = LocalizedStringResource(
        "Auto and manual", bundle: bundle,
        comment: "Title of page 6 of the Quick Start guide: full auto and the manual controls. A heading.")

    /// Page 6's text.
    static let autoAndManualText = LocalizedStringResource(
        "Tap Auto (A) to set the exposure and focus yourself. Tap Manual (M) to go back to full auto.", bundle: bundle,
        comment: "Page 6 of the Quick Start guide. Auto and Manual are the words the Manual Controls button shows on the camera, or the letters A and M where the row has no room for a word; use the same translations and keep the letters.")

    // Page 7.

    /// "One photo or a series".
    static let driveModesTitle = LocalizedStringResource(
        "One photo or a series", bundle: bundle,
        comment: "Title of page 7 of the Quick Start guide: the drive modes. A heading.")

    /// Page 7's text.
    static let driveModesText = LocalizedStringResource(
        "Single, Timer, Burst and the other modes choose what a press does: one photo, a timer or a series.", bundle: bundle,
        comment: "Page 7 of the Quick Start guide. Single, Timer and Burst are drive mode words on the camera; use the same translations.")

    // Record a Video (issue #22), where the camera offers Video.

    /// "Record a video".
    static let recordVideoTitle = LocalizedStringResource(
        "Record a video", bundle: bundle, comment: "Title of the Quick Start guide's page about video, shown on a device that records it (issue #22). A heading.")

    /// The page's text.
    static let recordVideoText = LocalizedStringResource(
        "Tap Switch to Video, then press the shutter to record, and again to stop. The format at the top says what is recorded; tap it to change it. ProRes files are large; choose HEVC · Processed for small ones.",
        bundle: bundle,
        comment: "Quick Start's page \"Record a video\" (issue #22). Switch to Video is the name of the round button with a video camera; use its translation. The shutter is the large round button, which is red in Video. The format at the top is the format's name at the start of the camera's status line. ProRes is a name; don't translate it. HEVC · Processed is the name of a video format; use its translation. Approved by the maintainer, 2026-12-28.")

    /// The page's text where the camera is in Video only: the same without the button, which
    /// that camera doesn't have.
    static let recordVideoOnlyText = LocalizedStringResource(
        "Press the shutter to record, and again to stop. The format at the top says what is recorded; tap it to change it. ProRes files are large; choose HEVC · Processed for small ones.",
        bundle: bundle,
        comment: "Quick Start's first page, \"Record a video\", where Camera Modes is set to Video Only (issue #22). The shutter is the large round button, which is red in Video. The format at the top is the format's name at the start of the camera's status line. ProRes is a name; don't translate it. HEVC · Processed is the name of a video format; use its translation. Approved by the maintainer, 2026-12-28.")

    // Page 8 (issue #362): its title is ``SettingsText/pictureStyles``.

    /// Page 8's text: how to add and change a style, and what a style never touches. A processing
    /// claim, so it is in the `Honesty` table; its last sentence is the LUTs page's.
    static let pictureStylesText = LocalizedStringResource(
        "Add your own LUTs (color looks in .cube files) in Settings, then swipe left or right on the camera to change the LUT. A LUT changes the HEIF and JPEG copies, and video in the formats marked Processed. The RAW data is never changed. With LUT in RAW Files on, the RAW file holds the LUT as settings a RAW editor can apply or turn off.",
        table: "Honesty", bundle: bundle,
        comment: "Page 8 of the Quick Start guide, under \"LUTs\". A color look is a LUT, a .cube file the person adds. Settings is the app's settings screen. HEIF, JPEG and RAW are file format names. Must not claim more than the English. LUT in RAW Files is a switch in Settings. Processed is the word at the end of the names of standard video's formats, such as HEVC · Processed; use its translation. The maintainer approved \"the formats marked Processed\" on 2026-12-28; it replaces \"the format HEVC · Processed\" since standard video in ProRes takes a LUT too.")

    // Page 9, the last.

    /// "Q and Settings".
    static let quickMenuTitle = LocalizedStringResource(
        "Q and Settings", bundle: bundle,
        comment: "Title of page 9 of the Quick Start guide. Q is the letter on the Quick Menu button, the same in every language; Settings is the app's settings screen.")

    /// Page 9's text (string 211 of docs/design/release-1.1.md, 39.2), with the link to Help
    /// under it: it names the one tile release 1.1.0 adds, Appearance (issue #138), and ships only with that tile.
    static let quickMenuText = LocalizedStringResource(
        "Tap Q to open the Quick Menu. Its last tile, Appearance, changes the app's colors and turns the camera's metal body on or off. Everything else is in Settings.", bundle: bundle,
        comment: "Page 9, the last page, of the Quick Start guide. Q is the letter on the button, the same in every language; Quick Menu is the button's name; Appearance is the name of the Quick Menu's last tile, which opens the color themes: use the same translation; Settings is the app's settings screen. Describe Q only as a button that opens the menu. The metal body is Camera Body Look, a switch in Appearance. Approved by the maintainer, 2027-01-01 (issue #449).")

    /// "Processed", the camera's marker on a device without Bayer RAW, for page 2's picture.
    static let processed = LocalizedStringResource(
        "Guide picture: Processed", defaultValue: "Processed", table: "Honesty", bundle: bundle,
        comment: "The camera's format status, shown in the Quick Start guide's picture on a device whose lenses can't save RAW. Use the same translation as the camera's \"Processed\" marker. Must not claim more than the English.")
}
