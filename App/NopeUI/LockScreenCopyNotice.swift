import NopeCore
import SwiftUI

extension EnvironmentValues {
    /// Whether the Lock Screen camera has the current settings copy (issue #134), for the notice in
    /// Settings; `nil` in the Lock Screen camera itself, which can't know a newer copy exists, and
    /// in previews.
    @Entry public var lockScreenCopyStatus: LockScreenCopyStatus? = nil
}

/// The words of the Lock Screen copy notice (design, release-1.1.md, 9 and 39.1: strings 191, 192,
/// 113 and 193; release-1.1-final.md, 3.4: strings 412 to 415, the title and its sentences).
enum LockScreenCopyText {
    /// String 412: the card's title, what happened.
    static let title = LocalizedStringResource(
        "Lock Screen Camera Not Updated", table: "Honesty", bundle: SettingsText.bundle,
        comment: "Title of the notice at the top of Settings while the Lock Screen camera has not received the settings (issues #134, #221). Lock Screen is the name of an iOS feature: use its name in the language's iOS. Must not claim more than the English.")

    /// String 413: a change that hasn't arrived.
    static let notReceived = LocalizedStringResource(
        "It hasn't received this change and is still using your earlier settings.", table: "Honesty",
        bundle: SettingsText.bundle,
        comment: "Under \"Lock Screen Camera Not Updated\" at the top of Settings: the app handed the Lock Screen camera the change and read back that it didn't arrive (issues #134, #221). Must not claim more than the English.")

    /// String 414: the Lock Screen camera has no copy it can use, so it opens with its
    /// first-launch settings (owner decision, 2026-12-05).
    static let noUsableCopy = LocalizedStringResource(
        "It hasn't received your settings and is using its first-launch settings.", table: "Honesty",
        bundle: SettingsText.bundle,
        comment: "Under \"Lock Screen Camera Not Updated\" at the top of Settings, when the Lock Screen camera has no copy of the settings it can use (it never received one, or the copy is damaged), so it uses the settings the app has on a new install (issues #134, #221). Must not claim more than the English.")

    /// String 415: a copy over the system's limit, so nothing was sent.
    static let tooLarge = LocalizedStringResource(
        "These settings are too large for iOS to pass on. It is still using your earlier settings.",
        table: "Honesty", bundle: SettingsText.bundle,
        comment: "Under \"Lock Screen Camera Not Updated\" at the top of Settings, when the copy of the settings is over the size iOS passes to the Lock Screen camera, so nothing was sent (issues #134, #221). Must not claim more than the English.")

    /// String 415, first-launch form: a copy over the system's limit while the Lock Screen camera
    /// has no copy it can use (owner decision, 2026-12-05).
    static let tooLargeNoUsableCopy = LocalizedStringResource(
        "These settings are too large for iOS to pass on. It is using its first-launch settings.",
        table: "Honesty", bundle: SettingsText.bundle,
        comment: "Under \"Lock Screen Camera Not Updated\" at the top of Settings, when the copy of the settings is over the size iOS passes to the Lock Screen camera, so nothing was sent, and the Lock Screen camera has no copy it can use, so it uses the settings the app has on a new install (issues #134, #221). Must not claim more than the English.")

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

    /// The card's sentence for a cause.
    ///
    /// - Parameter cause: Why the copy wasn't received.
    /// - Returns: String 415 for a copy over the limit, string 413 otherwise; string 414, or the
    ///   first-launch form of 415, when the Lock Screen camera has no copy it can use.
    static func sentence(for cause: LockScreenCopyStatus.Cause) -> LocalizedStringResource {
        switch cause {
        case .tooLarge: tooLarge
        case .tooLargeNoUsableCopy: tooLargeNoUsableCopy
        case .noUsableCopy: noUsableCopy
        case .handOffFailed, .readBackDiffers: notReceived
        }
    }

    /// What VoiceOver says when the card appears: the warning's word and the title, as the card's
    /// text element reads them (``NoticeSeverity/spokenLabel(_:)``); the sentence is that
    /// element's value, read when focus lands on it (docs/design/NOTICES.md, "Arrival").
    static var arrival: String {
        LockScreenCopyNotice.severity.spokenLabel(String(localized: title))
    }
}

/// The Lock Screen copy notice: a notice card (form 5; docs/design/NOTICES.md) while the Lock
/// Screen camera hasn't received a change (issues #134, #221; release-1.1-final.md, 3.3 and 3.4).
///
/// The warning mark, "Lock Screen Camera Not Updated", the sentence for the cause, then Try Again
/// and Learn More (Help's topic `lock-screen-settings`) in one row. It is not an alert and can't
/// be dismissed: it goes when a hand-off is confirmed. While Try Again runs the button says
/// "Trying…" and is disabled, in place, at the same width. The whole card is never taller than
/// ``maxHeight`` (half the page): when the words need more, they scroll inside the card and the
/// actions stay in view, so a Settings row can always be reached.
struct LockScreenCopyNotice: View {
    /// A copy that hasn't arrived is a warning: nothing was lost, and the Lock Screen camera
    /// keeps working with the settings the sentence names.
    nonisolated static let severity = NoticeSeverity.warning

    /// The status to show.
    let status: LockScreenCopyStatus

    /// Why the copy wasn't received.
    let cause: LockScreenCopyStatus.Cause

    /// The most height the card may take, in points, or `nil` before the page is measured.
    let maxHeight: CGFloat?

    /// The height the words may take, worked out from the card's measured height so that the
    /// whole card, actions and padding included, fits ``maxHeight``; `nil` while the card fits
    /// with its words whole. The words are given no limit unless they need one, because a limit
    /// puts them in a scroll view, which has no text baseline for the mark to align with.
    @State private var wordsLimit: CGFloat?

    /// Creates the notice.
    ///
    /// - Parameters:
    ///   - status: The status to show.
    ///   - cause: Why the copy wasn't received.
    ///   - maxHeight: The most height the card may take, in points, or `nil` for no limit yet.
    init(status: LockScreenCopyStatus, cause: LockScreenCopyStatus.Cause, maxHeight: CGFloat?) {
        self.status = status
        self.cause = cause
        self.maxHeight = maxHeight
    }

    /// The card.
    var body: some View {
        NoticeCard(
            severity: Self.severity, title: String(localized: LockScreenCopyText.title),
            sentence: String(localized: LockScreenCopyText.sentence(for: cause)), primary: tryAgain,
            learnMore: HelpScreen.lockScreenNotice.rawValue, maxHeight: maxHeight == nil ? nil : wordsLimit)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
            guard let maxHeight else { return }
            wordsLimit = Self.wordsLimit(current: wordsLimit, cardHeight: height, maxHeight: maxHeight)
        }
        .accessibilityIdentifier("lockScreenCopyNotice")
    }

    /// Try Again, "Trying…" while its retry runs.
    private var tryAgain: NoticeAction {
        NoticeAction(
            String(localized: LockScreenCopyText.tryAgain), runningTitle: String(localized: LockScreenCopyText.trying),
            isRunning: status.isTryingAgain, hint: String(localized: LockScreenCopyText.tryAgainHint),
            identifier: "lockScreenCopyTryAgain"
        ) { _ = status.tryAgain() }
    }

    /// The words' height limit that brings the card to at most `maxHeight`: the difference
    /// between the card's height and `maxHeight` is taken from, or given back to, the words'
    /// limit (from `maxHeight` when they had none), never below one touch target. A limit that
    /// would reach `maxHeight` is no limit: the card fits with its words whole. A card at its
    /// limit keeps it; half a point either way is layout rounding, not a change.
    ///
    /// Each step uses only the card's height, so the limit settles: once the words scroll, the
    /// card's height is the limit plus its actions and padding, and the next step makes it
    /// exactly `maxHeight`.
    ///
    /// - Parameters:
    ///   - current: The words' limit the card was measured with, in points, or `nil` for none.
    ///   - cardHeight: The card's measured height, in points.
    ///   - maxHeight: The most height the card may take, in points.
    /// - Returns: The new limit in points, or `nil` for none.
    static func wordsLimit(current: CGFloat?, cardHeight: CGFloat, maxHeight: CGFloat) -> CGFloat? {
        if cardHeight > maxHeight + 0.5 {
            return min(max((current ?? maxHeight) + maxHeight - cardHeight, NopeSize.minTarget), maxHeight)
        }
        guard let current, cardHeight < maxHeight - 0.5 else { return current }
        let given = current + maxHeight - cardHeight
        return given >= maxHeight ? nil : given
    }
}

/// The Lock Screen copy card as the first group of a Settings list (decision 101 (a);
/// release-1.1-final.md, 3.3, form 5): a `Section` of its own, with the grouped row's fill,
/// radius and inset and the standard gap to the next group, scrolling with the list. ``NopeForm``
/// and ``NopeList`` put it first; it draws nothing outside a Settings page
/// (``SwiftUICore/EnvironmentValues/lockScreenCopyNoticePageHeight``), in the Lock Screen camera
/// (no status) or while the copy is current.
struct LockScreenCopyNoticeSection: View {
    /// The status, or `nil` where there is no notice (the Lock Screen camera).
    @Environment(\.lockScreenCopyStatus) private var status

    /// The page's height, or `nil` outside a Settings page.
    @Environment(\.lockScreenCopyNoticePageHeight) private var pageHeight

    /// Creates the section; the status and the page come from the environment.
    init() {}

    /// The section, while the copy hasn't arrived on a Settings page.
    var body: some View {
        if let pageHeight, let status, case .notReceived(let cause) = status.state {
            Section {
                LockScreenCopyNotice(status: status, cause: cause, maxHeight: LockScreenCopyNoticeInset.maxHeight(onPage: pageHeight))
            }
        }
    }
}

extension EnvironmentValues {
    /// The height of the Settings page the Lock Screen copy card is shown on, in points (0 until
    /// measured), or `nil` outside the pages that show it. Set by ``LockScreenCopyNoticeInset``;
    /// read by ``LockScreenCopyNoticeSection``.
    @Entry var lockScreenCopyNoticePageHeight: CGFloat? = nil
}

/// Whether a page shows the Lock Screen copy card in its list: `true` from a ``NopeForm`` or a
/// ``NopeList``, whose first group it is. A page without one, such as the Honesty page or the
/// search's empty state, gets the card above it instead (``LockScreenCopyNoticeInset``).
struct LockScreenCopyNoticeListed: PreferenceKey {
    /// No list.
    static let defaultValue = false

    /// Creates the key; SwiftUI reads it by type.
    init() {}

    /// Any list on the page.
    ///
    /// - Parameters:
    ///   - value: The value so far.
    ///   - nextValue: The next view's value.
    static func reduce(value: inout Bool, nextValue: () -> Bool) {
        value = value || nextValue()
    }
}

/// Marks a ``NopeForm`` or ``NopeList`` as the list that shows the Lock Screen copy card as its
/// first group (``LockScreenCopyNoticeListed``).
struct LockScreenCopyNoticeList: ViewModifier {
    /// Creates the modifier.
    init() {}

    /// The list, marked.
    ///
    /// - Parameter content: The list.
    func body(content: Content) -> some View {
        content.preference(key: LockScreenCopyNoticeListed.self, value: true)
    }
}

/// The Lock Screen copy card on a Settings page (decision 101 (a)): the first group of the page's
/// list, which scrolls with it (``LockScreenCopyNoticeSection``). The page's own file is not
/// changed: this modifier tells the list it is on a Settings page and how tall the page is. A page
/// without a list gets the card above it, on the page's color, so it shows there too.
struct LockScreenCopyNoticeInset: ViewModifier {
    /// The status, or `nil` where there is no notice (the Lock Screen camera).
    @Environment(\.lockScreenCopyStatus) private var status

    /// Creates the modifier; the status comes from the environment.
    init() {}

    /// Whether Reduce Motion is on.
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The page's height under the bar, in points.
    @State private var pageHeight: CGFloat = 0

    /// Whether the page's list shows the card.
    @State private var isListed = false

    /// Whether the page is light or dark.
    @Environment(\.colorScheme) private var colorScheme

    /// The most height the card may take on a page: half the page, and at least one touch
    /// target (release-1.1-final.md, 3.5).
    ///
    /// - Parameter pageHeight: The page's height in points, 0 before it is measured.
    /// - Returns: The limit in points, or `nil` before the page is measured.
    static func maxHeight(onPage pageHeight: CGFloat) -> CGFloat? {
        pageHeight > 0 ? max(pageHeight / 2, NopeSize.minTarget) : nil
    }

    /// Behind the card above a page without a list, matching the page: the theme's page, or with
    /// Standard the system's grouped page, which is the secondary background in the light
    /// appearance and the background in the dark one (no token for the grouped page yet;
    /// docs/plans/notes-1.1/H.md).
    private var stripFill: AnyShapeStyle {
        if let page = NopeColor.page { return AnyShapeStyle(page) }
        return colorScheme == .light ? AnyShapeStyle(.background.secondary) : AnyShapeStyle(.background)
    }

    /// The page, with the card in its list, or above it without one.
    ///
    /// - Parameter content: The page.
    func body(content: Content) -> some View {
        VStack(spacing: 0) {
            if !isListed, let status, case .notReceived(let cause) = status.state {
                LockScreenCopyNotice(status: status, cause: cause, maxHeight: Self.maxHeight(onPage: pageHeight))
                    .padding(.horizontal, NopeSpace.m)
                    .padding(.vertical, NopeSpace.s)
                    .background(LockScreenCopyCardFill(), in: RoundedRectangle(cornerRadius: NopeRadius.small))
                    .padding(.horizontal, NopeSpace.m)
                    .padding(.vertical, NopeSpace.xs)
                    .background(stripFill)
                    .transition(.opacity)
            }
            content
                .frame(maxHeight: .infinity)
        }
        .environment(\.lockScreenCopyNoticePageHeight, pageHeight)
        .onPreferenceChange(LockScreenCopyNoticeListed.self) { isListed = $0 }
        .animation(reduceMotion ? nil : .default, value: status?.showsNotice)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { pageHeight = $0 }
    }
}

/// The grouped row's fill behind the card above a page without a list: night mode's row under
/// its multiply, the theme's row, or with Standard the system's page color, which is the grouped
/// row's in the light appearance. In the dark appearance the system's grouped row (`#1C1C1E`) has
/// no token yet, so the card is drawn on the page's black (docs/plans/notes-1.1/H.md).
struct LockScreenCopyCardFill: ShapeStyle {
    /// Creates the fill.
    init() {}

    /// The fill for the environment.
    ///
    /// - Parameter environment: The environment.
    /// - Returns: The style.
    func resolve(in environment: EnvironmentValues) -> AnyShapeStyle {
        if environment.isNightMode { return AnyShapeStyle(NopeColor.nightRowUnderMultiply) }
        return NopeColor.row.map { AnyShapeStyle($0) } ?? NopeColor.pageStyle
    }
}

/// What VoiceOver says about the Lock Screen copy, once for the whole Settings stack rather than
/// once a page (design, 9.4): the card when it appears, at low priority, with the warning's word
/// and its title (the card's owner announces it: docs/design/NOTICES.md, "Arrival"); string 113
/// when a change is confirmed after it, and string 193 when Try Again didn't get through.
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
                guard shows, let status, case .notReceived = status.state else { return }
                Self.announce(LockScreenCopyText.arrival, lowPriority: true)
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
    /// The Lock Screen copy card on a Settings page (``LockScreenCopyNoticeInset``).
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
