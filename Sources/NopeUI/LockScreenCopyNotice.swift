import NopeCore
import SwiftUI

extension EnvironmentValues {
    /// Whether the Lock Screen camera has the current settings copy (issue #134), for the notice in
    /// Settings; `nil` in the Lock Screen camera itself, which can't know a newer copy exists, and
    /// in previews.
    @Entry public var lockScreenCopyStatus: LockScreenCopyStatus? = nil
}

/// The words of the Lock Screen copy notice (design, release-1.1.md, 9 and 39.1: strings 111,
/// 112, 113, 191, 192 and 193).
enum LockScreenCopyText {
    /// String 111: a change that hasn't arrived.
    static let notReceived = LocalizedStringResource(
        "The Lock Screen camera hasn't received this change. It is still using your earlier settings.", table: "Honesty",
        bundle: SettingsText.bundle,
        comment: "Notice at the top of Settings while the Lock Screen camera's copy of the settings is out of date: the app handed it the change and read back that it didn't arrive (issue #134). Lock Screen is the name of an iOS feature: use its name in the language's iOS. Must not claim more than the English.")

    /// String 111, first-launch form: the Lock Screen camera has no copy it can use, so it opens
    /// with its first-launch settings (owner decision, 2026-12-05).
    static let noUsableCopy = LocalizedStringResource(
        "The Lock Screen camera hasn't received your settings. It is using its first-launch settings.", table: "Honesty",
        bundle: SettingsText.bundle,
        comment: "Notice at the top of Settings while the Lock Screen camera has no copy of the settings it can use (it never received one, or the copy is damaged), so it uses the settings the app has on a new install (issue #134). Lock Screen is the name of an iOS feature: use its name in the language's iOS. Must not claim more than the English.")

    /// String 112: a copy over the system's limit.
    static let tooLarge = LocalizedStringResource(
        "The Lock Screen camera can't receive these settings: together they are too large for iOS to pass on. It is still using your earlier settings.",
        table: "Honesty", bundle: SettingsText.bundle,
        comment: "Notice at the top of Settings when the copy of the settings is over the size iOS passes to the Lock Screen camera, so nothing was sent (issue #134). Lock Screen is the name of an iOS feature: use its name in the language's iOS. Must not claim more than the English.")

    /// String 112, first-launch form: a copy over the system's limit while the Lock Screen camera
    /// has no copy it can use (owner decision, 2026-12-05).
    static let tooLargeNoUsableCopy = LocalizedStringResource(
        "The Lock Screen camera can't receive these settings: together they are too large for iOS to pass on. It is using its first-launch settings.",
        table: "Honesty", bundle: SettingsText.bundle,
        comment: "Notice at the top of Settings when the copy of the settings is over the size iOS passes to the Lock Screen camera, so nothing was sent, and the Lock Screen camera has no copy it can use, so it uses the settings the app has on a new install (issue #134). Lock Screen is the name of an iOS feature: use its name in the language's iOS. Must not claim more than the English.")

    /// The notice's VoiceOver label: the warning first, then the sentence (design, 9.4).
    ///
    /// - Parameter sentence: String 111 or 112, or the first-launch form of either.
    /// - Returns: The label.
    static func warning(_ sentence: String) -> String {
        String(
            localized: "Lock Screen copy notice, VoiceOver: %@", defaultValue: "Warning. \(sentence)", bundle: .module,
            comment: "VoiceOver label of the notice at the top of Settings while the Lock Screen camera hasn't received a change: the word Warning, then the notice's sentence (issue #134).")
    }

    /// The button that hands the copy over again.
    static let tryAgain = LocalizedStringResource(
        "Lock Screen copy: Try Again", defaultValue: "Try Again", bundle: SettingsText.bundle,
        comment: "Button on the notice at the top of Settings while the Lock Screen camera hasn't received a change: hands the settings to it again (issue #134).")

    /// String 191: the button while its retry runs.
    static let trying = LocalizedStringResource(
        "Lock Screen copy: Trying…", defaultValue: "Trying…", bundle: SettingsText.bundle,
        comment: "The Try Again button on the Lock Screen camera notice in Settings while its retry runs; the button is disabled (issue #134).")

    /// String 192: Try Again's VoiceOver hint.
    static let tryAgainHint = LocalizedStringResource(
        "Sends your settings to the Lock Screen camera again.", bundle: SettingsText.bundle,
        comment: "VoiceOver hint of the Try Again button on the Lock Screen camera notice in Settings (issue #134). Lock Screen is the name of an iOS feature: use its name in the language's iOS.")

    /// String 113: said once when a hand-off is confirmed while the notice shows.
    static let received = LocalizedStringResource(
        "The Lock Screen camera has your settings.", table: "Honesty", bundle: SettingsText.bundle,
        comment: "Said by VoiceOver when the app read back that the Lock Screen camera received the settings, after the notice in Settings said it hadn't (issue #134). Lock Screen is the name of an iOS feature: use its name in the language's iOS. Must not claim more than the English.")

    /// String 193: said once when Try Again didn't get through.
    static let stillNotReceived = LocalizedStringResource(
        "The Lock Screen camera still hasn't received your settings.", table: "Honesty", bundle: SettingsText.bundle,
        comment: "Said by VoiceOver when Try Again on the Lock Screen camera notice in Settings didn't get the settings through (issue #134). Lock Screen is the name of an iOS feature: use its name in the language's iOS. Must not claim more than the English.")

    /// The notice's sentence for a cause.
    ///
    /// - Parameter cause: Why the copy wasn't received.
    /// - Returns: String 112 for a copy over the limit, string 111 otherwise; each in its
    ///   first-launch form when the Lock Screen camera has no copy it can use.
    static func sentence(for cause: LockScreenCopyStatus.Cause) -> LocalizedStringResource {
        switch cause {
        case .tooLarge: tooLarge
        case .tooLargeNoUsableCopy: tooLargeNoUsableCopy
        case .noUsableCopy: noUsableCopy
        case .handOffFailed, .readBackDiffers: notReceived
        }
    }
}

/// The notice at the top of a Settings page while the Lock Screen camera hasn't received a change
/// (issue #134; design, release-1.1.md, 9.2 to 9.4; figure `settings-copy-and-cover.svg`, panel A).
///
/// An amber triangle and the sentence, Learn More (Help's topic `lock-screen-settings`), then
/// Try Again, on the row fill of Settings with the
/// warning chip's outline. It is not an alert and can't be dismissed: it goes when a hand-off is
/// confirmed. It takes at most ``maxHeight``; when the words need more, the sentence scrolls
/// inside it and the button stays in view, so a Settings row can always be reached. VoiceOver
/// reads it as one element, "Warning." then the sentence, followed by the button.
struct LockScreenCopyNotice: View {
    /// The status to show.
    let status: LockScreenCopyStatus

    /// Why the copy wasn't received.
    let cause: LockScreenCopyStatus.Cause

    /// The most height the notice may take, in points: half the page under the bar.
    let maxHeight: CGFloat

    /// Creates the notice.
    ///
    /// - Parameters:
    ///   - status: The status to show.
    ///   - cause: Why the copy wasn't received.
    ///   - maxHeight: The most height the notice may take, in points.
    init(status: LockScreenCopyStatus, cause: LockScreenCopyStatus.Cause, maxHeight: CGFloat) {
        self.status = status
        self.cause = cause
        self.maxHeight = maxHeight
    }

    /// Whether night mode is on: the row fill under night mode's multiply.
    @Environment(\.isNightMode) private var isNightMode

    /// The sentence's height at the notice's width, in points.
    @State private var messageHeight: CGFloat = 0

    /// The triangle, the sentence and the button.
    var body: some View {
        VStack(alignment: .leading, spacing: NopeSpace.s) {
            // The sentence at its measured height, scrolling only when the height left above the
            // button is less. Not `ViewThatFits`: it measured the sentence at another width than
            // the one it was drawn at, and cut its second line by two points.
            ScrollView {
                message
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { messageHeight = $0 }
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(minHeight: 0, idealHeight: messageHeight, maxHeight: messageHeight)
            // Help's topic, between the sentence and the button (release-1.1.md, 9.2), kept in
            // view with the button when the sentence scrolls.
            LearnMoreLink(screen: .lockScreenNotice)
                .font(.subheadline)
                .layoutPriority(1)
            tryAgainButton
                .layoutPriority(1)
        }
        .padding(NopeSpace.s)
        .frame(maxWidth: .infinity, alignment: .leading)
        // Up to half the page, and no taller than its words: the scrolling sentence takes what is
        // left above the button only when it needs more.
        .modifier(HeightCap(maxHeight: maxHeight))
        .background(rowFill, in: RoundedRectangle(cornerRadius: NopeRadius.small))
        .overlay(
            RoundedRectangle(cornerRadius: NopeRadius.small).strokeBorder(CameraStyle.warning, lineWidth: NopeSize.warningOutline)
        )
        .padding(.horizontal, NopeSpace.m)
        .padding(.vertical, NopeSpace.xs)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("lockScreenCopyNotice")
    }

    /// The triangle and the sentence, one element for VoiceOver with the warning first.
    private var message: some View {
        HStack(alignment: .firstTextBaseline, spacing: NopeSpace.xs) {
            Image(systemName: "exclamationmark.triangle")
                .warningMark()
            Text(LockScreenCopyText.sentence(for: cause))
                .foregroundStyle(NopeColor.primaryStyle)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .font(.subheadline)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(LockScreenCopyText.warning(String(localized: LockScreenCopyText.sentence(for: cause))))
        .accessibilityIdentifier("lockScreenCopyNoticeMessage")
    }

    /// Try Again, or "Trying…" with the system's small progress ring while its retry runs.
    private var tryAgainButton: some View {
        Button {
            status.tryAgain()
        } label: {
            HStack(spacing: NopeSpace.xs) {
                if status.isTryingAgain {
                    ProgressView()
                        .controlSize(.small)
                    Text(LockScreenCopyText.trying)
                } else {
                    Text(LockScreenCopyText.tryAgain)
                }
            }
        }
        .buttonStyle(NopeCapsuleStyle(size: NopeSize.capsuleLarge))
        .disabled(status.isTryingAgain)
        .accessibilityHint(Text(LockScreenCopyText.tryAgainHint))
        .accessibilityInputLabels([Text(LockScreenCopyText.tryAgain)])
        .accessibilityIdentifier("lockScreenCopyTryAgain")
    }

    /// The fill: night mode's row under its multiply, the theme's row, or with Standard the
    /// system's page color, which is the grouped row's in the light appearance. In the dark
    /// appearance the system's grouped row (`#1C1C1E`) has no token yet, so the notice is drawn
    /// on the page's black, set apart by its outline (docs/plans/notes-1.1/H.md).
    private var rowFill: AnyShapeStyle {
        if isNightMode { return AnyShapeStyle(NopeColor.nightRowUnderMultiply) }
        return NopeColor.row.map { AnyShapeStyle($0) } ?? NopeColor.pageStyle
    }
}

/// Lays out its content at its own height, but never taller than ``maxHeight``: a
/// `frame(maxHeight:)` would take the whole height it is offered, so the notice would grow to half
/// the page even for one line.
struct HeightCap: ViewModifier {
    /// The most height, in points.
    let maxHeight: CGFloat

    /// Creates the cap.
    ///
    /// - Parameter maxHeight: The most height, in points.
    init(maxHeight: CGFloat) {
        self.maxHeight = maxHeight
    }

    /// The content in the capped layout.
    ///
    /// - Parameter content: The content.
    func body(content: Content) -> some View {
        HeightCapLayout(maxHeight: maxHeight) { content }
    }
}

/// The layout behind ``HeightCap``: offers its one subview at most ``maxHeight`` and takes the
/// size the subview asks for.
struct HeightCapLayout: Layout {
    /// The most height, in points.
    let maxHeight: CGFloat

    /// Creates the layout.
    ///
    /// - Parameter maxHeight: The most height, in points.
    init(maxHeight: CGFloat) {
        self.maxHeight = maxHeight
    }

    /// The subview's size for a height of at most ``maxHeight``.
    ///
    /// - Parameters:
    ///   - proposal: The size offered.
    ///   - subviews: The one subview.
    ///   - cache: Unused.
    /// - Returns: The size.
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let subview = subviews.first else { return .zero }
        return subview.sizeThatFits(capped(proposal))
    }

    /// Places the subview in the bounds.
    ///
    /// - Parameters:
    ///   - bounds: Where to place it.
    ///   - proposal: The size offered.
    ///   - subviews: The one subview.
    ///   - cache: Unused.
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }

    /// The proposal with its height at most ``maxHeight``.
    ///
    /// - Parameter proposal: The size offered.
    /// - Returns: The capped proposal.
    private func capped(_ proposal: ProposedViewSize) -> ProposedViewSize {
        ProposedViewSize(width: proposal.width, height: min(proposal.height ?? maxHeight, maxHeight))
    }
}

/// Pins the Lock Screen copy notice under the navigation bar of a Settings page while it shows
/// (design, 9.3, "Where it sits"), above the page, which scrolls below it; the page's own file is
/// not changed. It fades in and out, at once with Reduce Motion, and never slides the page.
struct LockScreenCopyNoticeInset: ViewModifier {
    /// The status, or `nil` where there is no notice (the Lock Screen camera).
    @Environment(\.lockScreenCopyStatus) private var status

    /// Creates the modifier; the status comes from the environment.
    init() {}

    /// Whether Reduce Motion is on.
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The page's height under the bar, in points.
    @State private var pageHeight: CGFloat = 0

    /// Whether the page is light or dark.
    @Environment(\.colorScheme) private var colorScheme

    /// Behind the notice, matching the grouped page below it: the theme's page, or with Standard
    /// the system's grouped page, which is the secondary background in the light appearance and
    /// the background in the dark one (no token for the grouped page yet;
    /// docs/plans/notes-1.1/H.md).
    private var stripFill: AnyShapeStyle {
        if let page = NopeColor.page { return AnyShapeStyle(page) }
        return colorScheme == .light ? AnyShapeStyle(.background.secondary) : AnyShapeStyle(.background)
    }

    /// The page, with the notice above it while it shows.
    ///
    /// - Parameter content: The page.
    func body(content: Content) -> some View {
        // Above the page, not over it: with an inset or a bar, rows scrolled under the notice
        // took the accessibility hit test (XCTest found Try Again not hittable after a scroll),
        // so VoiceOver touch exploration there would have found a row instead.
        VStack(spacing: 0) {
            if let status, case .notReceived(let cause) = status.state {
                LockScreenCopyNotice(status: status, cause: cause, maxHeight: max(pageHeight / 2, NopeSize.minTarget))
                    .background(stripFill)
                    .transition(.opacity)
            }
            content
                .frame(maxHeight: .infinity)
        }
        .animation(reduceMotion ? nil : .default, value: status?.showsNotice)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { pageHeight = $0 }
    }
}

/// What VoiceOver says about the Lock Screen copy, once for the whole Settings stack rather than
/// once a page (design, 9.4): the notice when it appears (at low priority), string 113 when a
/// change is confirmed after it, and string 193 when Try Again didn't get through.
struct LockScreenCopyAnnouncements: ViewModifier {
    /// The status, or `nil` where there is no notice.
    @Environment(\.lockScreenCopyStatus) private var status

    /// Creates the modifier; the status comes from the environment.
    init() {}

    /// The Settings stack, announcing.
    ///
    /// - Parameter content: The navigation stack.
    func body(content: Content) -> some View {
        content
            .onChange(of: status?.showsNotice ?? false, initial: true) { _, shows in
                guard shows, let status, case .notReceived(let cause) = status.state else { return }
                Self.announce(LockScreenCopyText.warning(String(localized: LockScreenCopyText.sentence(for: cause))), lowPriority: true)
            }
            .onChange(of: status?.announcement) { _, announcement in
                guard let announcement else { return }
                switch announcement.kind {
                case .received: Self.announce(String(localized: LockScreenCopyText.received), lowPriority: false)
                case .stillNotReceived: Self.announce(String(localized: LockScreenCopyText.stillNotReceived), lowPriority: false)
                }
            }
    }

    /// Posts a VoiceOver announcement.
    ///
    /// - Parameters:
    ///   - words: What to say.
    ///   - lowPriority: Whether it may wait for speech already under way.
    private static func announce(_ words: String, lowPriority: Bool) {
        var announcement = AttributedString(words)
        if lowPriority { announcement.accessibilitySpeechAnnouncementPriority = .low }
        AccessibilityNotification.Announcement(announcement).post()
    }
}

extension View {
    /// The Lock Screen copy notice on a Settings page (``LockScreenCopyNoticeInset``).
    ///
    /// - Returns: The page with the notice.
    func lockScreenCopyNotice() -> some View {
        modifier(LockScreenCopyNoticeInset())
    }

    /// The Lock Screen copy announcements on the Settings stack
    /// (``LockScreenCopyAnnouncements``).
    ///
    /// - Returns: The stack, announcing.
    func lockScreenCopyAnnouncements() -> some View {
        modifier(LockScreenCopyAnnouncements())
    }
}
