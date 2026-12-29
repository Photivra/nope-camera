import NopeCore
import SwiftUI

// The forms of a notice (issue #221, part 1; docs/design/release-1.1-final.md, 3.3;
// docs/design/NOTICES.md). A form is chosen by what the person needs at that moment: find the
// need in NOTICES.md's inventory, and use its form. Every form is built from the shared parts in
// Notices.swift. The blocking state (form 4) keeps its own views, `StatusMessageView` and
// `SessionStatusView`, which take their severity symbols from ``NoticeSeverity``; the watch's
// status line and the system dialogs keep their forms.

/// Form 1, the status chip: a condition that lasts and may matter for coming photos (need A),
/// such as Storage Low or Not Signed, at the top of the picture.
///
/// The 28-point chip in a 44-point target: the mark and the title on the backing, with an outline
/// in the severity's color; in a theme other than Standard a warning or failure chip is a filled
/// mark (``WarningFilled``). A tap opens the explanation in a popover with the shared title,
/// sentence and Learn More. VoiceOver reads the severity's word and the title as the label and the
/// sentence as the value; Voice Control knows it by its title.
struct NoticeChip: View {
    /// The severity.
    let severity: NoticeSeverity

    /// The condition, in a few words.
    let title: String

    /// What it means for the next photo.
    let sentence: String

    /// The help map's identifier of Learn More's topic, or `nil` for none.
    let learnMore: String?

    /// Whether the explanation is shown.
    @State private var showsExplanation = false

    /// Whether night mode is on, for the outline and the popover.
    @Environment(\.isNightMode) private var isNightMode

    /// Whether Increase Contrast is on, for the outline.
    @Environment(\.colorSchemeContrast) private var contrast

    /// Whether the gallery draws Increase Contrast's look here.
    @Environment(\.drawsIncreasedContrast) private var drawsIncreasedContrast

    /// Presents a Help topic from the ready camera, or `nil` outside it.
    @Environment(\.cameraHelpTopicHost) private var cameraHelpTopicHost

    /// Whether the chip is in a part of the camera the app turned upright.
    @Environment(\.isInTurnedPopupHost) private var isInTurnedPopupHost

    /// How long the popover takes to close before Learn More's topic is presented: a popover
    /// can't stay under a sheet.
    static let popoverCloseDelay = Duration.milliseconds(400)

    /// Creates the chip.
    ///
    /// - Parameters:
    ///   - severity: The severity.
    ///   - title: The condition, in a few words.
    ///   - sentence: What it means for the next photo.
    ///   - learnMore: The help map's identifier of Learn More's topic, or `nil`.
    init(severity: NoticeSeverity, title: String, sentence: String, learnMore: String? = nil) {
        self.severity = severity
        self.title = title
        self.sentence = sentence
        self.learnMore = learnMore
    }

    /// The chip's look with Standard and in night mode.
    private var standard: NopeControlAppearance {
        let increased = NoticeContrast.isIncreased(contrast, drawsIncreased: drawsIncreasedContrast)
        let outline = isNightMode ? NopeColor.nightInk : increased ? NopeColor.label : severity.color
        return NopeControlAppearance(
            fill: .material(.backing), label: NopeColor.label, secondaryLabel: NopeColor.label, outline: outline,
            outlineWidth: NopeSize.warningOutline)
    }

    /// The chip's filled look in a theme other than Standard, or `nil` to keep ``standard``.
    private var filled: NopeControlAppearance? {
        switch severity {
        case .information: nil
        case .warning: .warningFilled
        case .failure: .stopFilled
        }
    }

    /// The chip.
    var body: some View {
        let isFilled = filled != nil && !NopeColor.isStandardTheme
        Button {
            showsExplanation = true
        } label: {
            HStack(spacing: NopeSpace.xxs) {
                NoticeMark(severity)
                Text(verbatim: title)
            }
            .font(NopeFont.pill)
            .padding(.leading, NopeSpace.xs)
            .padding(.trailing, NopeSpace.s)
            .frame(minHeight: NopeSize.pill)
            .foregroundStyle(isFilled ? NopeColor.markInk : NopeColor.label)
            .environment(\.isInWarningFill, isFilled)
            .modifier(NopeControlBackground(appearance: isFilled ? filled ?? standard : standard, shape: Capsule()))
            .nopeHitTarget()
            .contentShape(.hoverEffect, .capsule)
            .hoverEffect(.highlight)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: severity.spokenLabel(title)))
        .accessibilityValue(Text(verbatim: sentence))
        .accessibilityInputLabels([Text(verbatim: title)])
        .accessibilityShowsLargeContentViewer {
            Label {
                Text(verbatim: title)
            } icon: {
                Image(systemName: severity.systemImage)
            }
        }
        // On an iPhone held sideways the system's popover would open in portrait, so the app draws the
        // explanation there (``TurnedPopupHost``).
        .turnedPopup(isPresented: $showsExplanation) { explanation }
        .popover(isPresented: Binding(get: { showsExplanation && !isInTurnedPopupHost }, set: { showsExplanation = $0 })) {
            explanation
                .presentationCompactAdaptation(.popover)
                .nightModeStyle(isNightMode)
        }
    }

    /// The title, the sentence and Learn More.
    private var explanation: some View {
        VStack(alignment: .leading, spacing: NopeSpace.s) {
            HStack(alignment: .firstTextBaseline, spacing: NopeSpace.xs) {
                NoticeMark(severity)
                NoticeText(severity: severity, title: title, sentence: sentence)
            }
            if let learnMore {
                NoticeActions(primary: nil, learnMore: learnMore)
                    .font(.subheadline)
            }
        }
        .padding(NopeSpace.m)
        .frame(idealWidth: NopeSize.panelMaxWidth)
        // Learn More's topic opens from the ready camera once the popover has closed.
        .environment(\.presentHelpTopic, cameraHelpTopicHost.map { host in
            PresentHelpTopicAction { request in
                showsExplanation = false
                Task {
                    try? await Task.sleep(for: Self.popoverCloseDelay)
                    host(request)
                }
            }
        })
    }
}

/// Form 2, the camera banner: something happened to a photo and the person should know (need B),
/// such as "Photo Not Saved", over the picture's upper edge or in the viewer.
///
/// The mark, the title and the sentence in one column aligned on the text; Dismiss at the top
/// trailing corner; the actions in one row under the text, at its leading edge. On the solid
/// backing (``NopeMaterial/solid``) with the large radius and an outline in the severity's color
/// (``NopeSize/warningOutline``; the text color with Increase Contrast). 16 points of padding. A
/// failure takes VoiceOver focus; a warning is announced once, at low priority (`announces`,
/// `true` by default, as `FailureBanner` today; `false` when its owner announces it). At
/// accessibility text sizes the actions stack, and with a `maxHeight` the banner scrolls inside
/// it rather than grow past it.
struct NoticeBanner: View {
    /// The severity: ``NoticeSeverity/failure`` for a photo not saved or not taken.
    let severity: NoticeSeverity

    /// What happened.
    let title: String

    /// What it means or what to do, or `nil`.
    let sentence: String?

    /// The primary action, or `nil`.
    let primary: NoticeAction?

    /// The help map's identifier of Learn More's topic, or `nil`.
    let learnMore: String?

    /// Hides the banner, or `nil` for a banner that can't be dismissed.
    let dismiss: (@MainActor () -> Void)?

    /// The most height the banner may take, in points, or `nil` for no limit.
    let maxHeight: CGFloat?

    /// Whether the banner is announced when it arrives; `false` when its owner announces it.
    let announces: Bool

    /// Whether night mode is on, for the outline.
    @Environment(\.isNightMode) private var isNightMode

    /// Whether Increase Contrast is on, for the outline.
    @Environment(\.colorSchemeContrast) private var contrast

    /// Whether the gallery draws Increase Contrast's look here.
    @Environment(\.drawsIncreasedContrast) private var drawsIncreasedContrast

    /// The content's height, measured, for the height limit.
    @State private var contentHeight: CGFloat = 0

    /// Creates the banner.
    ///
    /// - Parameters:
    ///   - severity: The severity.
    ///   - title: What happened.
    ///   - sentence: What it means or what to do, or `nil`.
    ///   - primary: The primary action, or `nil`.
    ///   - learnMore: The help map's identifier of Learn More's topic, or `nil`.
    ///   - maxHeight: The most height the banner may take, in points, or `nil`.
    ///   - announces: Whether it is announced (a failure takes focus) when it arrives. Defaults
    ///     to `true`.
    ///   - dismiss: Hides the banner, or `nil`.
    init(
        severity: NoticeSeverity, title: String, sentence: String? = nil, primary: NoticeAction? = nil,
        learnMore: String? = nil, maxHeight: CGFloat? = nil, announces: Bool = true,
        dismiss: (@MainActor () -> Void)? = nil
    ) {
        self.severity = severity
        self.title = title
        self.sentence = sentence
        self.primary = primary
        self.learnMore = learnMore
        self.maxHeight = maxHeight
        self.announces = announces
        self.dismiss = dismiss
    }

    /// The outline's color: the severity's with Standard; the night red in night mode; the text
    /// color with Increase Contrast and in a theme other than Standard, where the severity's color
    /// can't be relied on against the theme's panel (the failure red measured 1.16:1 on Hot
    /// Pink's) and the mark's filled square carries the severity, as the filled marks' outline
    /// does (release-1.1.md, 13.11).
    ///
    /// - Parameters:
    ///   - severity: The severity.
    ///   - isNightMode: Whether night mode is on.
    ///   - increaseContrast: Whether Increase Contrast is on.
    ///   - isStandardTheme: Whether the theme drawn is Standard.
    /// - Returns: The color.
    static func outline(
        for severity: NoticeSeverity, isNightMode: Bool, increaseContrast: Bool, isStandardTheme: Bool
    ) -> Color {
        if isNightMode { return NopeColor.nightInk }
        return increaseContrast || !isStandardTheme ? NopeColor.label : severity.color
    }

    /// The banner.
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: NopeRadius.large)
        Group {
            if let maxHeight {
                ScrollView {
                    content
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
                }
                .scrollBounceBehavior(.basedOnSize)
                .frame(height: min(contentHeight, maxHeight))
            } else {
                content
            }
        }
        .foregroundStyle(NopeColor.label)
        .nopeBackground(.solid, in: shape)
        .overlay(
            shape.strokeBorder(
                Self.outline(
                    for: severity, isNightMode: isNightMode,
                    increaseContrast: NoticeContrast.isIncreased(contrast, drawsIncreased: drawsIncreasedContrast),
                    isStandardTheme: NopeColor.isStandardTheme),
                lineWidth: NopeSize.warningOutline)
        )
        .accessibilityElement(children: .contain)
    }

    /// The mark beside the text and the actions, with Dismiss at the top trailing corner.
    private var content: some View {
        HStack(alignment: .top, spacing: NopeSpace.xs) {
            HStack(alignment: .firstTextBaseline, spacing: NopeSpace.xs) {
                NoticeMark(severity)
                VStack(alignment: .leading, spacing: NopeSpace.s) {
                    NoticeText(severity: severity, title: title, sentence: sentence)
                        .modifier(
                            NoticeArrival(
                                severity: severity, announcement: severity.spokenLabel(title), announces: announces,
                                identity: title + (sentence ?? "")))
                    let actions = NoticeActions(primary: primary, learnMore: learnMore)
                    if !actions.isEmpty {
                        actions.font(.subheadline)
                    }
                }
            }
            if let dismiss {
                NoticeDismissButton(action: dismiss)
                    .fixedSize()
            }
        }
        .padding(NopeSpace.m)
    }
}

/// Form 3, the hint: advice for this moment (need C), such as "Hold it steady or use a tripod.".
///
/// One line of status type on the backing (``NopeMaterial/backing``, small radius) with the hint's
/// own symbol: no severity mark and no title, because nothing went wrong. A hint that offers an
/// action puts the shared action row under its sentence, and one that can be dismissed has the
/// shared close button: a hint shorter than the button's target is centered on it, and a taller
/// one keeps the button at its top corner. It is announced when it appears (today's `HintLabel`).
struct NoticeHint: View {
    /// The hint's own SF Symbol.
    let systemImage: String

    /// The advice.
    let sentence: String

    /// The action the hint offers, or `nil`.
    let primary: NoticeAction?

    /// The help map's identifier of Learn More's topic, or `nil`.
    let learnMore: String?

    /// Hides the hint, or `nil`.
    let dismiss: (@MainActor () -> Void)?

    /// The close button's spoken name, or `nil` for "Dismiss" (``NoticeDismissButton/title``).
    let dismissLabel: String?

    /// Shorter names Voice Control also answers to for the close button.
    let dismissInputLabels: [String]

    /// Whether the hint announces itself when it appears; `false` when its owner decides.
    let announces: Bool

    /// Creates the hint.
    ///
    /// - Parameters:
    ///   - systemImage: The hint's own SF Symbol.
    ///   - sentence: The advice.
    ///   - primary: The action the hint offers, or `nil`.
    ///   - learnMore: The help map's identifier of Learn More's topic, or `nil`.
    ///   - announces: Whether it is announced when it appears. Defaults to `true`.
    ///   - dismissLabel: The close button's spoken name, or `nil` for "Dismiss".
    ///   - dismissInputLabels: Shorter names Voice Control also answers to for the close button.
    ///   - dismiss: Hides the hint, or `nil`.
    init(
        systemImage: String, sentence: String, primary: NoticeAction? = nil, learnMore: String? = nil,
        announces: Bool = true, dismissLabel: String? = nil, dismissInputLabels: [String] = [],
        dismiss: (@MainActor () -> Void)? = nil
    ) {
        self.systemImage = systemImage
        self.sentence = sentence
        self.primary = primary
        self.learnMore = learnMore
        self.announces = announces
        self.dismissLabel = dismissLabel
        self.dismissInputLabels = dismissInputLabels
        self.dismiss = dismiss
    }

    /// The hint.
    var body: some View {
        HStack(alignment: .top, spacing: NopeSpace.xs) {
            VStack(alignment: .leading, spacing: NopeSpace.s) {
                Label {
                    Text(verbatim: sentence)
                        .fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: systemImage)
                }
                .font(NopeFont.status)
                .accessibilityElement(children: .combine)
                .modifier(
                    NoticeArrival(
                        severity: .information, announcement: sentence, announces: announces, identity: sentence))
                let actions = NoticeActions(primary: primary, learnMore: learnMore)
                if !actions.isEmpty {
                    actions.font(NopeFont.status)
                }
            }
            // At least as tall as the close button's target, so a short hint is centered on the
            // button; a taller one grows, and the button stays at its top corner.
            .frame(
                maxWidth: dismiss == nil ? nil : .infinity, minHeight: dismiss == nil ? nil : NopeSize.minTarget,
                alignment: .leading)
            if let dismiss {
                NoticeDismissButton(label: dismissLabel, inputLabels: dismissInputLabels, action: dismiss)
                    .fixedSize()
            }
        }
        .foregroundStyle(NopeColor.label)
        .padding(.horizontal, NopeSpace.s)
        .padding(.vertical, NopeSpace.xs)
        .nopeBackground(.backing, in: RoundedRectangle(cornerRadius: NopeRadius.small))
        .accessibilityElement(children: .contain)
    }
}

/// Form 5, the notice card: a lasting problem with a setting that needs an action (need E), such
/// as "Lock Screen Camera Not Updated".
///
/// The content of the first group of a Settings list: put it alone in a `Section` at the top of a
/// ``NopeForm`` or ``NopeList``, so it takes the grouped row's fill, radius and inset and the
/// standard gap to the next group, with no outline of its own, and scrolls with the list
/// (decision 101 (a)). The mark beside the title and the footnote sentence, then the primary
/// action and Learn More in one row. With a `maxHeight` (half the page) the words scroll inside it
/// and the actions stay in view.
///
/// Not announced by default: the card lasts, and is shown again each time Settings opens, so its
/// owner, which knows when the problem is new, announces it (NS's `LockScreenCopyAnnouncements`).
/// Pass `announces: true` for a card whose owner doesn't; it then arrives once per text for as
/// long as the card's view lasts (``NoticeArrival``).
struct NoticeCard: View {
    /// The severity.
    let severity: NoticeSeverity

    /// What is wrong.
    let title: String

    /// What it means.
    let sentence: String?

    /// The action that fixes it, such as Try Again, or `nil`.
    let primary: NoticeAction?

    /// The help map's identifier of Learn More's topic, or `nil`.
    let learnMore: String?

    /// The most height the words may take, in points, or `nil` for no limit.
    let maxHeight: CGFloat?

    /// Whether the card announces itself when it arrives; `false`, the default, when its owner does.
    let announces: Bool

    /// The words' height, measured, for the height limit.
    @State private var wordsHeight: CGFloat = 0

    /// Creates the card.
    ///
    /// - Parameters:
    ///   - severity: The severity.
    ///   - title: What is wrong.
    ///   - sentence: What it means, or `nil`.
    ///   - primary: The action that fixes it, or `nil`.
    ///   - learnMore: The help map's identifier of Learn More's topic, or `nil`.
    ///   - maxHeight: The most height the words may take, in points, or `nil`.
    ///   - announces: Whether it is announced (a failure takes focus) when it arrives. Defaults to
    ///     `false`: the owner announces it.
    init(
        severity: NoticeSeverity, title: String, sentence: String? = nil, primary: NoticeAction? = nil,
        learnMore: String? = nil, maxHeight: CGFloat? = nil, announces: Bool = false
    ) {
        self.severity = severity
        self.title = title
        self.sentence = sentence
        self.primary = primary
        self.learnMore = learnMore
        self.maxHeight = maxHeight
        self.announces = announces
    }

    /// The card.
    var body: some View {
        // The mark sits on the title's first line. While the words scroll inside their limit they
        // are in a scroll view, which has no text baseline, so a baseline alignment would put the
        // mark on the actions row instead: the mark is then aligned with the words' top edge.
        HStack(alignment: maxHeight == nil ? .firstTextBaseline : .top, spacing: NopeSpace.xs) {
            NoticeMark(severity)
            VStack(alignment: .leading, spacing: NopeSpace.s) {
                words
                let actions = NoticeActions(primary: primary, learnMore: learnMore)
                if !actions.isEmpty {
                    actions.font(.footnote)
                        .layoutPriority(1)
                }
            }
        }
        .padding(.vertical, NopeSpace.xxs)
        .accessibilityElement(children: .contain)
    }

    /// The title and sentence, scrolling inside the height limit when they need more.
    @ViewBuilder private var words: some View {
        let text = NoticeText(
            severity: severity, title: title, sentence: sentence, sentenceFont: .footnote,
            sentenceStyle: AnyShapeStyle(CameraStyle.secondaryText)
        )
        .modifier(
            NoticeArrival(
                severity: severity, announcement: severity.spokenLabel(title), announces: announces,
                identity: title + (sentence ?? "")))
        if let maxHeight {
            ScrollView {
                text.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { wordsHeight = $0 }
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(height: min(wordsHeight, maxHeight))
        } else {
            text
        }
    }
}

/// Form 6, the note line: a limit or a result that belongs to one control (need F), such as a
/// series' storage estimate, a "not used now" note or a share that failed.
///
/// Footnote text at the row's or sheet's text width, with a severity mark only when something is
/// limited or failed (a plain note passes `nil`). On a page it is in the secondary text color; on
/// the picture or a dark screen the same line sits on the backing, in the text color, at most
/// ``NopeSize/noticeLineMaxWidth`` (480 points) wide. Not announced: it changes with its control,
/// which is read with it.
struct NoticeLine: View {
    /// Where the line sits.
    enum Placement: Sendable {
        /// Under a control in a Settings row or a sheet.
        case page
        /// On the live picture or a dark screen, on the backing (``NopeMaterial/backing``).
        case picture
        /// On a saved photo in the Last Photo viewer, on the backing as it was before issue #250
        /// (``NopeMaterial/photoBacking``).
        case photo

        /// The material behind the line, or `nil` on a page.
        var material: NopeMaterial? {
            switch self {
            case .page: nil
            case .picture: .backing
            case .photo: .photoBacking
            }
        }
    }

    /// The severity, or `nil` for a plain note.
    let severity: NoticeSeverity?

    /// The note.
    let sentence: String

    /// Where the line sits.
    let placement: Placement

    /// Creates the line.
    ///
    /// - Parameters:
    ///   - severity: The severity, or `nil` for a plain note.
    ///   - sentence: The note.
    ///   - placement: Where the line sits. Defaults to a page.
    init(severity: NoticeSeverity?, sentence: String, placement: Placement = .page) {
        self.severity = severity
        self.sentence = sentence
        self.placement = placement
    }

    /// The line.
    var body: some View {
        if let material = placement.material {
            line
                .foregroundStyle(NopeColor.label)
                .padding(.horizontal, NopeSpace.s)
                .padding(.vertical, NopeSpace.xs)
                .frame(maxWidth: NopeSize.noticeLineMaxWidth, alignment: .leading)
                .nopeBackground(material, in: RoundedRectangle(cornerRadius: NopeRadius.small))
        } else {
            line
                .foregroundStyle(CameraStyle.secondaryText)
        }
    }

    /// The mark, if any, and the note.
    private var line: some View {
        HStack(alignment: .firstTextBaseline, spacing: NopeSpace.xs) {
            if let severity {
                NoticeMark(severity)
            }
            // The words are the element, with the severity's word first; the mark is hidden. An
            // element made of the mark and the words was reported by the audit, in a Settings row,
            // as "Dynamic Type font sizes are partially unsupported" and as too small a hit area.
            Text(verbatim: sentence)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityLabel(Text(verbatim: (severity ?? .information).spokenLabel(sentence)))
        }
        .font(.footnote)
    }
}

#if DEBUG
/// Debug builds only: one of each notice form in its states, for review and for the UI tests'
/// audits (`NoticeGalleryUITests`; release-1.1-final.md, 3.5 and 3.6). The app shows it in place
/// of the camera when launched with `-NopeNoticeGallery` (`App/NopeApp/DebugTools/NoticeGallery.swift`
/// reads the arguments). Its words are fixed English samples, not interface text; the samples
/// are cases from NOTICES.md's inventory.
public struct NopeNoticeGallery: View {
    /// The gallery's pages.
    public enum Page: String, Sendable {
        /// The forms drawn on the camera's black: marks, chips, banners (one with a height limit),
        /// hints, a note line on the backing, Increase Contrast's look and the blocking state.
        case camera
        /// The forms drawn on a Settings page: the card as the first group, a card with a height
        /// limit, and note lines.
        case settings
    }

    /// The page shown.
    let page: Page

    /// Whether the gallery is in night mode.
    let isNightMode: Bool

    /// The height limit of the scrolling banner and card samples, in points: small enough that
    /// their words scroll at the largest text size.
    static let scrollingHeight: CGFloat = 120

    /// The sentence of the Increase Contrast samples.
    static let increasedContrastSentence = "Shown as Increase Contrast draws it."

    /// Whether the sample Try Again is running.
    @State private var isTrying = false

    /// Creates the gallery.
    ///
    /// - Parameters:
    ///   - page: The page to show.
    ///   - isNightMode: Whether to draw it in night mode.
    public init(page: Page, isNightMode: Bool) {
        self.page = page
        self.isNightMode = isNightMode
    }

    /// The page.
    public var body: some View {
        Group {
            switch page {
            case .camera: cameraPage
            case .settings: settingsPage
            }
        }
        // Learn More is drawn only where Help is offered, as on the camera and in Settings.
        .environment(\.offersHelp, true)
        .nightModeStyle(isNightMode)
    }

    /// A sample Try Again that runs until tapped again, to show "Trying…" in place.
    private var tryAgain: NoticeAction {
        NoticeAction(
            "Try Again", runningTitle: "Trying…", isRunning: isTrying, identifier: "noticeGallery.tryAgain"
        ) { isTrying.toggle() }
    }

    /// The forms on the camera's black.
    private var cameraPage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: NopeSpace.l) {
                section("Marks") {
                    ForEach(NoticeSeverity.allCases, id: \.self) { severity in
                        NoticeLine(severity: severity, sentence: "\(severity) mark", placement: .picture)
                    }
                }
                section("Status chip") {
                    NoticeChip(
                        severity: .warning, title: "Storage Low", sentence: "About 40 more photos fit on this iPhone.",
                        learnMore: HelpScreen.warning.rawValue)
                    NoticeChip(severity: .information, title: "Location On", sentence: "New photos record where they were taken.")
                }
                section("Camera banner") {
                    NoticeBanner(
                        severity: .failure, title: "Photo Not Saved", sentence: "The photo library couldn't add it. Try again.",
                        primary: NoticeAction("Try Again") {}, dismiss: {})
                    .accessibilityIdentifier("noticeGallery.failureBanner")
                    NoticeBanner(
                        severity: .failure, title: "2 of 3 Photos Not Saved",
                        sentence: "Photivra Nope Camera couldn't confirm that the photo holds only the details you chose.",
                        primary: NoticeAction("Open Settings", identifier: "noticeGallery.openSettings") {}, learnMore: HelpScreen.warning.rawValue, dismiss: {})
                    NoticeBanner(severity: .warning, title: "Photos Couldn't Be Opened", dismiss: {})
                    NoticeBanner(severity: .failure, title: "Photo Not Saved")
                }
                section("Hint") {
                    NoticeHint(
                        systemImage: "hand.raised", sentence: "Hold it steady or use a tripod.", announces: false,
                        dismissLabel: "Close Hint", dismissInputLabels: ["Close"], dismiss: {})
                    NoticeHint(
                        systemImage: "camera.macro", sentence: "The subject may be too close to focus.",
                        primary: NoticeAction("Switch to 0.5×") {}, announces: false, dismiss: {})
                }
                section("Note line") {
                    NoticeLine(
                        severity: .information,
                        sentence: "Photivra Nope Camera no longer holds this photo's file. Share it from Photos.",
                        placement: .picture)
                }
                section("Scrolling banner") {
                    // A banner with a height limit, as on the camera at accessibility sizes (half
                    // the picture): it scrolls inside the limit rather than grow past it.
                    NoticeBanner(
                        severity: .failure, title: "No Photos Taken",
                        sentence: "The camera wasn't ready for the bracket. Try again.",
                        primary: NoticeAction("Try Again", identifier: "noticeGallery.scrollingBanner.tryAgain") {},
                        maxHeight: Self.scrollingHeight, announces: false, dismiss: {})
                    .accessibilityIdentifier("noticeGallery.scrollingBanner")
                }
                section("Increase Contrast") {
                    // Increase Contrast's look, which the UI tests can't turn on: the system
                    // setting has no launch argument. The outlines are the text color, and in a
                    // theme other than Standard the mark's square has its outline.
                    VStack(alignment: .leading, spacing: NopeSpace.xs) {
                        ForEach(NoticeSeverity.allCases, id: \.self) { severity in
                            NoticeLine(
                                severity: severity, sentence: "\(severity) mark, Increase Contrast", placement: .picture)
                        }
                        NoticeChip(severity: .warning, title: "Battery Low", sentence: Self.increasedContrastSentence)
                        NoticeBanner(
                            severity: .failure, title: "Photo Not Saved", sentence: Self.increasedContrastSentence,
                            announces: false, dismiss: {})
                        .accessibilityIdentifier("noticeGallery.increasedContrastBanner")
                    }
                    .environment(\.drawsIncreasedContrast, true)
                }
                section("Blocking state") {
                    StatusMessageView(
                        title: Text(verbatim: "Camera Access Is Off"), systemImage: NoticeSeverity.warning.systemImage,
                        message: Text(verbatim: "To take photos, turn on camera access in the Settings app.")
                    ) {
                        Button {} label: { Text(verbatim: "Open Settings") }
                    }
                    .frame(height: NopeSize.scrollingPicture)
                }
            }
            .padding(NopeSpace.m)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .foregroundStyle(NopeColor.label)
        .background(NopeColor.background)
        .environment(
            \.colorScheme,
            ScreenAppearance.camera.colorScheme(isNightMode: false, system: nil, theme: NopeThemeState.drawn.theme)
                ?? .dark)
    }

    /// The forms on a Settings page.
    private var settingsPage: some View {
        NopeForm {
            Section {
                NoticeCard(
                    severity: .warning, title: "Lock Screen Camera Not Updated",
                    sentence: "It hasn't received your settings and is using its first-launch settings.",
                    primary: tryAgain, learnMore: HelpScreen.lockScreenNotice.rawValue)
            }
            // A card with a height limit (half the page in the app): its words scroll inside it
            // and the actions stay in view.
            Section {
                NoticeCard(
                    severity: .failure, title: "Lock Screen Camera Not Updated",
                    sentence: "These settings are too large for iOS to pass on. It is still using your earlier settings.",
                    primary: NoticeAction("Try Again", identifier: "noticeGallery.scrollingCard.tryAgain") {},
                    maxHeight: Self.scrollingHeight)
            }
            // Each note line as a row of its own: in the app it sits under its control's title,
            // in the row the control's own file draws.
            Section {
                NoticeLine(severity: nil, sentence: "Manual Controls are on, so this choice is not used now.")
                NoticeLine(severity: .warning, sentence: "About 310 photos fit. The series stops when storage is full.")
                NoticeLine(severity: .failure, sentence: "The copy couldn't be made. Try again.")
            }
        }
    }

    /// One titled section.
    ///
    /// - Parameters:
    ///   - title: The section's title.
    ///   - content: The samples.
    private func section(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: NopeSpace.xs) {
            Text(verbatim: title)
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            content()
        }
    }
}
#endif
