import NopeCore
import SwiftUI

// The shared parts of every notice and error message (issue #221, part 1;
// docs/design/release-1.1-final.md, 3.2; docs/design/NOTICES.md): the severity and its mark, the
// title and sentence, the action row and the dismiss button. The six forms in NoticeForms.swift
// are built only from these, so no other view draws a severity mark or an action row of its own.

/// How serious a notice is: three severities, each with its own symbol, so a severity never rests
/// on color alone (AGENTS.md, "Vision settings"; decision 92 (a)).
///
/// Choose by what happened, not by how urgent it feels:
///
/// - ``information``: nothing went wrong.
/// - ``warning``: something may go wrong, or a limit applies.
/// - ``failure``: something did not happen or was not kept, such as a photo that was not taken
///   or not saved.
enum NoticeSeverity: CaseIterable, Sendable {
    /// Nothing went wrong.
    case information

    /// Something may go wrong, or a limit applies. Today's warning mark.
    case warning

    /// Something did not happen or was not kept.
    case failure

    /// The SF Symbol of the mark: a circled "i", a filled triangle or a filled octagon.
    var systemImage: String {
        switch self {
        case .information: "info.circle"
        case .warning: "exclamationmark.triangle.fill"
        case .failure: "exclamationmark.octagon.fill"
        }
    }

    /// The mark's color with Standard, and the color of a banner's outline: the text color for
    /// information, ``NopeColor/warning`` for a warning and ``NopeColor/destructive`` for a
    /// failure. In night mode every mark is drawn in the night red (``CameraColor``).
    var color: Color {
        switch self {
        case .information: NopeColor.label
        case .warning: NopeColor.warning
        case .failure: NopeColor.destructive
        }
    }

    /// The square behind the mark in a theme other than Standard (release-1.1.md, 13.11):
    /// ``NopeColor/warningFill`` or ``NopeColor/stopFill``; `nil` for information, which is drawn
    /// in the text color in every theme.
    var markFill: Color? {
        switch self {
        case .information: nil
        case .warning: NopeColor.warningFill
        case .failure: NopeColor.stopFill
        }
    }

    /// Whether the notice takes VoiceOver focus when it appears, as the failure banner does today;
    /// the other severities are announced at low priority instead, or not at all.
    var takesFocus: Bool { self == .failure }

    /// The haptic that goes with the severity: ``NopeHaptic/notSaved`` for a failure, none for the
    /// others. The forms don't play it: the place that reports the failure already does, and
    /// playing it twice would be two signals for one event.
    var haptic: SensoryFeedback? { self == .failure ? NopeHaptic.notSaved : nil }

    /// What VoiceOver reads for a notice's text: the severity's word, then the title (or the
    /// sentence alone where a form has no title). Information adds nothing. One whole string with
    /// a placeholder per severity, never joined fragments (AGENTS.md, "Localization").
    ///
    /// - Parameter title: The notice's title, or its sentence where it has no title.
    /// - Returns: "Warning. …", "Not done. …" (string 416), or the title unchanged.
    func spokenLabel(_ title: String) -> String {
        switch self {
        case .information:
            title
        case .warning:
            String(
                localized: "Notice, VoiceOver, warning: %@", defaultValue: "Warning. \(title)", bundle: .module,
                comment: "VoiceOver label of a warning notice (issue #221): the word Warning, then the notice's title, or its sentence when it has none. Something may go wrong, or a limit applies.")
        case .failure:
            String(
                localized: "Notice, VoiceOver, failure: %@", defaultValue: "Not done. \(title)", bundle: .module,
                comment: "VoiceOver label of a failure notice (issue #221, design string 416): the words Not done, then the notice's title, or its sentence when it has none. Something did not happen or was not kept, such as a photo that was not saved.")
        }
    }
}

/// A notice's severity mark: the severity's symbol drawn by the warning mark's rules
/// (``WarningMark``). It is hidden from VoiceOver: the severity's word is read in the notice's
/// text (``NoticeSeverity/spokenLabel(_:)``).
struct NoticeMark: View {
    /// The severity.
    let severity: NoticeSeverity

    /// Creates the mark.
    ///
    /// - Parameter severity: The severity.
    init(_ severity: NoticeSeverity) {
        self.severity = severity
    }

    /// The symbol.
    var body: some View {
        Image(systemName: severity.systemImage)
            .modifier(WarningMark(severity: severity))
            .accessibilityHidden(true)
    }
}

/// A notice's words: a title that says what happened and a sentence that says what it means or
/// what to do (release-1.1-final.md, 3.2).
///
/// The title is ``NopeFont/status`` (subheadline semibold, title case, no period); the sentence is
/// subheadline, or footnote inside a Settings row. Either may be left out: a form with room for
/// one line uses the sentence alone. Both wrap and are never truncated. The two are one VoiceOver
/// element: the severity's word with the title as its label, and the sentence as its value.
struct NoticeText: View {
    /// The severity, for the word VoiceOver reads first.
    let severity: NoticeSeverity

    /// What happened, or `nil`.
    let title: String?

    /// What it means or what to do, or `nil`.
    let sentence: String?

    /// The sentence's font.
    let sentenceFont: Font

    /// The sentence's style.
    let sentenceStyle: AnyShapeStyle

    /// Creates the words.
    ///
    /// - Parameters:
    ///   - severity: The severity.
    ///   - title: What happened, or `nil`.
    ///   - sentence: What it means or what to do, or `nil`.
    ///   - sentenceFont: The sentence's font: subheadline by default, footnote inside a row.
    ///   - sentenceStyle: The sentence's style: the inherited foreground style by default.
    init(
        severity: NoticeSeverity, title: String?, sentence: String?, sentenceFont: Font = .subheadline,
        sentenceStyle: AnyShapeStyle = AnyShapeStyle(.foreground)
    ) {
        self.severity = severity
        self.title = title
        self.sentence = sentence
        self.sentenceFont = sentenceFont
        self.sentenceStyle = sentenceStyle
    }

    /// The title over the sentence.
    var body: some View {
        VStack(alignment: .leading, spacing: NopeSpace.xxs) {
            if let title {
                Text(verbatim: title)
                    .font(NopeFont.status)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let sentence {
                Text(verbatim: sentence)
                    .font(sentenceFont)
                    .foregroundStyle(sentenceStyle)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: severity.spokenLabel(title ?? sentence ?? "")))
        .accessibilityValue(Text(verbatim: title == nil ? "" : sentence ?? ""))
        .accessibilityAddTraits(.isStaticText)
    }
}

/// A notice's primary action: Try Again, Open Settings, or the one thing the notice offers.
///
/// While it runs (Try Again handing the settings over again), the button says ``runningTitle``
/// ("Trying…") and is disabled, in place, at the same width (release-1.1-final.md, 3.5).
struct NoticeAction {
    /// The button's words, which are also its Voice Control name.
    let title: String

    /// The words while the action runs, or `nil` for an action that doesn't run on.
    let runningTitle: String?

    /// Whether the action is running now.
    let isRunning: Bool

    /// Whether the action can be used now, apart from running.
    let isEnabled: Bool

    /// The VoiceOver hint, or `nil`.
    let hint: String?

    /// The accessibility identifier, for the UI tests, or `nil`.
    let identifier: String?

    /// What the button does.
    let perform: @MainActor () -> Void

    /// Creates the action.
    ///
    /// - Parameters:
    ///   - title: The button's words.
    ///   - runningTitle: The words while the action runs, or `nil`.
    ///   - isRunning: Whether the action is running now.
    ///   - isEnabled: Whether it can be used now, apart from running.
    ///   - hint: The VoiceOver hint, or `nil`.
    ///   - identifier: The accessibility identifier, or `nil`.
    ///   - perform: What the button does.
    init(
        _ title: String, runningTitle: String? = nil, isRunning: Bool = false, isEnabled: Bool = true,
        hint: String? = nil, identifier: String? = nil, perform: @escaping @MainActor () -> Void
    ) {
        self.title = title
        self.runningTitle = runningTitle
        self.isRunning = isRunning
        self.isEnabled = isEnabled
        self.hint = hint
        self.identifier = identifier
        self.perform = perform
    }

    /// The words shown now: ``runningTitle`` while running, otherwise ``title``.
    var shownTitle: String {
        isRunning ? runningTitle ?? title : title
    }

    /// Whether the button can be tapped now: enabled and not running.
    var canPerform: Bool { isEnabled && !isRunning }
}

/// The rule of the action row (release-1.1-final.md, 3.2 and 3.5): the actions sit side by side,
/// ``spacing`` apart, when their natural widths fit the width offered; otherwise, and at every
/// accessibility text size, they stack one per line at the same leading edge.
enum NoticeActionRow {
    /// 12 points between the two actions side by side, and between stacked ones
    /// (``NopeSpace/s``).
    static let spacing: CGFloat = NopeSpace.s

    /// Whether the actions stack one per line.
    ///
    /// - Parameters:
    ///   - widths: Each action's natural width, in points.
    ///   - available: The width offered, in points, or `nil` when there is no limit.
    ///   - isAccessibilitySize: Whether the text size is an accessibility size.
    /// - Returns: `true` at accessibility sizes, or when the widths and the gaps between them are
    ///   wider than `available`.
    static func stacks(widths: [CGFloat], available: CGFloat?, isAccessibilitySize: Bool) -> Bool {
        if isAccessibilitySize { return widths.count > 1 }
        guard let available, widths.count > 1 else { return false }
        let needed = widths.reduce(0, +) + spacing * CGFloat(widths.count - 1)
        return needed > available
    }
}

/// Lays out the action row by ``NoticeActionRow``'s rule: one row, centered on a line, or one
/// action per line at the leading edge. A layout rather than `ViewThatFits`, which measured at
/// another width than it drew and switched forms while the accessibility audit enlarged the text
/// (see `NopeButtonGallery.flow`). Placement follows the layout direction, so in right-to-left
/// the primary action is at the right.
struct NoticeActionRowLayout: Layout {
    /// Whether the text size is an accessibility size.
    let isAccessibilitySize: Bool

    /// Creates the layout.
    ///
    /// - Parameter isAccessibilitySize: Whether the text size is an accessibility size, where the
    ///   actions stack one per line.
    init(isAccessibilitySize: Bool) {
        self.isAccessibilitySize = isAccessibilitySize
    }

    /// Whether the actions stack for this proposal.
    ///
    /// - Parameters:
    ///   - proposal: The size offered.
    ///   - subviews: The actions.
    private func stacks(_ proposal: ProposedViewSize, _ subviews: Subviews) -> Bool {
        NoticeActionRow.stacks(
            widths: subviews.map { $0.sizeThatFits(.unspecified).width }, available: proposal.width,
            isAccessibilitySize: isAccessibilitySize)
    }

    /// The row's size: the actions side by side, or stacked.
    ///
    /// - Parameters:
    ///   - proposal: The size offered.
    ///   - subviews: The actions.
    ///   - cache: Unused.
    /// - Returns: The size the actions need.
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard !subviews.isEmpty else { return .zero }
        let gaps = NoticeActionRow.spacing * CGFloat(subviews.count - 1)
        if stacks(proposal, subviews) {
            let sizes = subviews.map { $0.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil)) }
            let width = sizes.map(\.width).max() ?? 0
            return CGSize(width: width, height: sizes.map(\.height).reduce(0, +) + gaps)
        }
        let sizes = subviews.map { $0.sizeThatFits(Self.rowProposal(for: $0, width: proposal.width)) }
        return CGSize(width: sizes.map(\.width).reduce(0, +) + gaps, height: sizes.map(\.height).max() ?? 0)
    }

    /// What an action is offered side by side: its natural width, or the width offered when it
    /// is narrower, so that a lone action with a long label (at the largest text sizes) wraps
    /// within the notice instead of widening it. Two actions side by side always fit at their
    /// natural widths (``NoticeActionRow/stacks(widths:available:isAccessibilitySize:)``).
    ///
    /// - Parameters:
    ///   - subview: The action.
    ///   - width: The width offered, or `nil` when there is no limit.
    /// - Returns: The proposal for the action.
    private static func rowProposal(for subview: LayoutSubview, width: CGFloat?) -> ProposedViewSize {
        guard let width, subview.sizeThatFits(.unspecified).width > width else { return .unspecified }
        return ProposedViewSize(width: width, height: nil)
    }

    /// Places the actions from the leading edge.
    ///
    /// - Parameters:
    ///   - bounds: The row's frame.
    ///   - proposal: The size offered.
    ///   - subviews: The actions.
    ///   - cache: Unused.
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        if stacks(proposal, subviews) {
            var y = bounds.minY
            for subview in subviews {
                let size = subview.sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
                subview.place(at: CGPoint(x: bounds.minX, y: y), proposal: ProposedViewSize(width: bounds.width, height: nil))
                y += size.height + NoticeActionRow.spacing
            }
            return
        }
        var x = bounds.minX
        for subview in subviews {
            let offer = Self.rowProposal(for: subview, width: proposal.width ?? bounds.width)
            let size = subview.sizeThatFits(offer)
            subview.place(at: CGPoint(x: x, y: bounds.midY), anchor: .leading, proposal: offer)
            x += size.width + NoticeActionRow.spacing
        }
    }
}

/// A notice's actions: at most two, the primary action first as a compact capsule
/// (``NopeCapsuleStyle``, 36 points in a 44-point target) and Learn More second
/// (``LearnMoreLink``, underlined, in the sentence's size), laid out by ``NoticeActionRow``'s
/// rule. Dismiss is never here: it is the round close button at the notice's top trailing corner
/// (``NoticeDismissButton``). Nothing is drawn when there is neither.
struct NoticeActions: View {
    /// The primary action, or `nil`.
    let primary: NoticeAction?

    /// The help map's identifier of the topic Learn More opens, or `nil` for none.
    let learnMore: String?

    /// The text size, for the stacking rule.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Creates the actions.
    ///
    /// - Parameters:
    ///   - primary: The primary action, or `nil`.
    ///   - learnMore: The help map's identifier of Learn More's topic, or `nil`.
    init(primary: NoticeAction?, learnMore: String?) {
        self.primary = primary
        self.learnMore = learnMore
    }

    /// Whether there is anything to draw.
    var isEmpty: Bool { primary == nil && learnMore == nil }

    /// The row.
    var body: some View {
        NoticeActionRowLayout(isAccessibilitySize: dynamicTypeSize.isAccessibilitySize) {
            if let primary {
                NoticePrimaryButton(action: primary)
            }
            if let learnMore {
                LearnMoreLink(screen: learnMore)
            }
        }
    }
}

/// The primary action's capsule. While the action runs it shows its running words and is
/// disabled, at the width of the wider of its two labels, so nothing moves.
struct NoticePrimaryButton: View {
    /// The action.
    let action: NoticeAction

    /// Creates the button.
    ///
    /// - Parameter action: The action.
    init(action: NoticeAction) {
        self.action = action
    }

    /// The capsule.
    var body: some View {
        Button {
            action.perform()
        } label: {
            ZStack {
                // Both labels are laid out, and the one not shown is hidden, so the width is the
                // wider of the two in either state.
                Text(verbatim: action.title)
                    .opacity(action.isRunning ? 0 : 1)
                    .accessibilityHidden(action.isRunning)
                if let running = action.runningTitle {
                    Text(verbatim: running)
                        .opacity(action.isRunning ? 1 : 0)
                        .accessibilityHidden(!action.isRunning)
                }
            }
        }
        .buttonStyle(NopeCapsuleStyle(isCompact: true))
        .disabled(!action.canPerform)
        .accessibilityLabel(Text(verbatim: action.shownTitle))
        .accessibilityInputLabels([Text(verbatim: action.title)])
        .accessibilityHint(action.hint.map { Text(verbatim: $0) } ?? Text(verbatim: ""))
        .accessibilityIdentifier(action.identifier ?? "")
    }
}

/// The round close button at a notice's top trailing corner: the X, 36 points in a 44-point
/// target, named "Dismiss" for VoiceOver and Voice Control, with the Large Content Viewer.
struct NoticeDismissButton: View {
    /// Hides the notice.
    let action: @MainActor () -> Void

    /// The spoken name: ``title`` unless the notice names its own (the steady hint's "Close
    /// Hint", issue #258).
    let label: String

    /// The names Voice Control answers to, the spoken name last.
    let inputLabels: [String]

    /// Creates the button.
    ///
    /// - Parameters:
    ///   - label: The spoken name, or `nil` for ``title``.
    ///   - inputLabels: Shorter names Voice Control also answers to, such as "Close"; the spoken
    ///     name is always one.
    ///   - action: Hides the notice.
    init(label: String? = nil, inputLabels: [String] = [], action: @escaping @MainActor () -> Void) {
        self.action = action
        self.label = label ?? Self.title
        self.inputLabels = inputLabels + [self.label]
    }

    /// "Dismiss".
    static var title: String {
        String(
            localized: "Notice: Dismiss", defaultValue: "Dismiss", bundle: .module,
            comment: "Button at the top corner of a notice that closes it (issue #221). Its spoken and Voice Control name.")
    }

    /// The button.
    var body: some View {
        Button {
            action()
        } label: {
            Image(systemName: "xmark")
                .font(.body.weight(.semibold))
        }
        .buttonStyle(NopeIconButtonStyle(size: NopeSize.capsule))
        .accessibilityLabel(Text(verbatim: label))
        .accessibilityInputLabels(inputLabels.map { Text(verbatim: $0) })
        .accessibilityShowsLargeContentViewer {
            Label {
                Text(verbatim: label)
            } icon: {
                Image(systemName: "xmark")
            }
        }
    }
}

/// How a notice is made known to VoiceOver when it appears (release-1.1-final.md, 3.2): a failure
/// takes focus; another notice that asks for it is announced once at low priority.
///
/// A notice arrives once per identity (``arrives(identity:lastArrived:announces:)``): appearing
/// again with the same text, as a row of a lazy list does each time it scrolls back into view,
/// is not a new arrival. The memory lives as long as the view does, so a form that lasts past its
/// view, such as the Settings card shown again each time Settings opens, leaves the announcement
/// to its owner, which knows when the problem is new (`announces: false`).
struct NoticeArrival: ViewModifier {
    /// The severity.
    let severity: NoticeSeverity

    /// What is announced: the spoken label, the severity's word and the title (the sentence is
    /// the element's value, read when a failure takes focus).
    let announcement: String

    /// Whether the notice is announced at all (a chip and a note line are not; a card and a hint
    /// whose owner announces them pass `false`).
    let announces: Bool

    /// What makes a new arrival of the same notice: its text.
    let identity: String

    /// The camera's memory of announced notices, which outlasts this view, or `nil` elsewhere.
    @Environment(\.noticeArrivals) private var arrivals

    /// Whether VoiceOver focus is on the notice's text.
    @AccessibilityFocusState private var isFocused: Bool

    /// The identity this view last arrived for, so a repeated appearance isn't announced again.
    @State private var lastArrived: String?

    /// Creates the modifier.
    ///
    /// - Parameters:
    ///   - severity: The severity.
    ///   - announcement: What is announced.
    ///   - announces: Whether the notice is announced.
    ///   - identity: What makes a new arrival.
    init(severity: NoticeSeverity, announcement: String, announces: Bool, identity: String) {
        self.severity = severity
        self.announcement = announcement
        self.announces = announces
        self.identity = identity
    }

    /// Whether a notice appearing with `identity` is a new arrival to announce: only when it
    /// announces at all and its identity differs from the one it last arrived for.
    ///
    /// - Parameters:
    ///   - identity: The notice's identity now.
    ///   - lastArrived: The identity it last arrived for, or `nil` if it hasn't.
    ///   - announces: Whether the notice is announced.
    /// - Returns: `true` to take focus or post the announcement.
    static func arrives(identity: String, lastArrived: String?, announces: Bool) -> Bool {
        announces && identity != lastArrived
    }

    /// The content, focused or announced when it first appears and when its text changes.
    ///
    /// - Parameter content: The notice's text element.
    func body(content: Content) -> some View {
        content
            .accessibilityFocused($isFocused)
            .onAppear(perform: arrive)
            .onDisappear { leave(identity) }
            .onChange(of: identity) { old, _ in
                leave(old)
                arrive()
            }
    }

    /// Records that a notice's view, or its text, left.
    ///
    /// - Parameter identity: The notice's identity.
    private func leave(_ identity: String) {
        if announces { arrivals?.leave(identity) }
    }

    /// Takes focus for a failure, or posts the low-priority announcement, once per identity. On the
    /// camera a notice whose view was rebuilt (``NoticeArrivals``) isn't announced again; a failure
    /// takes focus again, because the focused element left with the old view.
    private func arrive() {
        let isNew = announces ? arrivals?.appear(identity) ?? true : false
        guard Self.arrives(identity: identity, lastArrived: lastArrived, announces: announces) else { return }
        lastArrived = identity
        if severity.takesFocus {
            isFocused = true
        } else if isNew {
            var words = AttributedString(announcement)
            words.accessibilitySpeechAnnouncementPriority = .low
            AccessibilityNotification.Announcement(words).post()
        }
    }
}

extension EnvironmentValues {
    /// The camera's memory of announced notices, or `nil` elsewhere: a notice then announces each
    /// time its view is made.
    @Entry var noticeArrivals: NoticeArrivals?

    /// Whether the notice parts draw Increase Contrast's look (the outlines in the text color, the
    /// mark's square outlined) whatever the system setting is. The Debug gallery's Increase
    /// Contrast samples set it, because the UI tests can't turn the system setting on: it has no
    /// launch argument (as the button gallery's "Show Controls, Increase Contrast"). The app never
    /// sets it. Read through ``NoticeContrast``.
    @Entry var drawsIncreasedContrast = false
}

/// Whether Increase Contrast's look is drawn: the system setting, or the gallery's samples
/// (``SwiftUICore/EnvironmentValues/drawsIncreasedContrast``).
enum NoticeContrast {
    /// Whether to draw Increase Contrast's look.
    ///
    /// - Parameters:
    ///   - contrast: The system's contrast setting.
    ///   - drawsIncreased: Whether the view is a sample of Increase Contrast's look.
    /// - Returns: `true` to draw it.
    static func isIncreased(_ contrast: ColorSchemeContrast, drawsIncreased: Bool) -> Bool {
        drawsIncreased || contrast == .increased
    }
}
