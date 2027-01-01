import NopeCore
import SwiftUI

/// The watch app's only screen (issue #63; one status at a time, issue #171): the phone camera's
/// status, the main button with its instruction, and a bottom bar with Delay and the last result
/// (docs/design/release-1.1.md, 26.2, layout A).
///
/// The view holds no rules: what is shown and enabled comes from ``WatchRemote``. Haptics confirm
/// the main button and the result, and VoiceOver announces the countdown, a burst's start and the
/// result, so the watch works without looking at it.
///
/// At an accessibility text size there is no bottom bar: the last result and Delay become
/// full-width rows at the end of the scrolling column (26.7), each a ``WatchRow``: the main
/// button's width and edges, the title's text edge for every secondary line (issue #226;
/// docs/design/release-1.1-final.md, 9).
struct RemoteShutterView: View {
    /// The watch app's model.
    @Bindable var remote: WatchRemote

    /// The text size, to move the bottom bar's items into the column at accessibility sizes.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Whether the wrist is down (Always On): the main button is drawn as its outline and a
    /// running burst shows no count, because the count isn't updated then.
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced

    /// Whether Reduce Motion is on: the column then jumps to Try Again instead of scrolling.
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Where the column is scrolled, so Try Again can be brought clear of the bottom bar when it
    /// appears.
    @State private var scrollPosition = ScrollPosition()

    /// Whether the Last Photo sheet is open.
    @State private var isShowingLastResult = false

    /// Whether the Delay list is shown.
    @State private var isChoosingDelay = false

    /// Whether the screen is as narrow as the 40 mm watch's, measured from the column.
    @State private var isSmallestWatch = false

    /// The warning that didn't fit above the bottom bar at the default spacing, and the text size it
    /// was measured at, or `nil` while every one fits. It is kept while that warning shows, so the
    /// tighter column that then fits doesn't switch back.
    @State private var tooTallWarning: MeasuredWarning?

    /// A warning at a text size, whose column was measured.
    private struct MeasuredWarning: Equatable {
        /// What the watch shows.
        let display: WatchRemote.Display
        /// The text size.
        let textSize: DynamicTypeSize
    }

    #if DEBUG
    /// Debug builds only: how the column fits the screen, for the UI tests.
    @State private var columnFit: ColumnFit?
    #endif

    /// The widest screen, in points, that counts as the smallest watch: the 40 mm is 162 points
    /// wide and the 41 mm 176 (docs/design/release-1.1.md, 26.7).
    static let smallestWatchWidth: CGFloat = 170

    /// The gap of the column in the compact fit: 4 points, where 8 are the default.
    static let compactGap = NopeSpace.xxs

    /// The unusable main button's height in the compact fit: 44 points, the smallest target.
    static let compactButtonHeight = NopeSize.minTarget

    /// The smallest height of the main button: 56 points, the tile minimum
    /// (docs/design/watch.html: "at least 56 pt tall and full width"). A label that wraps, in a
    /// long language or at a large text size, makes the button taller.
    static let buttonMinHeight = NopeSize.tileMin

    /// The padding under the column's last row: 8 points (docs/design/release-1.1-final.md, 9).
    static let rowsBottomPadding = NopeSpace.xs

    /// The room added under the last row at the default sizes, where the bottom bar is shown:
    /// 12 points. The bar's Delay item and result chip reach about 10 points above the bottom of
    /// the area the column scrolls in (measured on 40 mm and 46 mm, watchOS 27.2), so without it
    /// a row at the column's end comes to rest under the Delay item.
    static let bottomBarClearance = NopeSpace.s

    /// The screen: a scrolling column, so every control stays reachable at the largest text
    /// sizes; at the default sizes nothing scrolls on 40 mm to 49 mm (26.7), except while Try
    /// Again is shown (decision 144 (a)).
    ///
    /// While the phone records, the red recording screen takes its place (issue #22).
    var body: some View {
        Group {
            if case .recording(let recording) = remote.display {
                RecordingScreen(remote: remote, recording: recording) { mainButton }
            } else {
                remoteScreen
            }
        }
        .sheet(isPresented: $isShowingLastResult) { LastResultSheet(remote: remote) }
        .onChange(of: isShowingLastResult) { _, isShowing in
            if isShowing { remote.resultSeen() }
        }
        .sensoryFeedback(trigger: remote.display) { _, new in
            switch new {
            case .countingDown, .countingDownToBurst, .countingDownToRecording: .impact(weight: .light)
            default: nil
            }
        }
        .sensoryFeedback(trigger: remote.lastResult) { _, new in
            // A recording's end has the haptic the person chose on the phone, or none.
            guard let new, !new.endsRecording else { return nil }
            return WatchResultPresentation(new, unsignedReason: remote.lastUnsignedReason).mark == .warning ? .warning : .success
        }
        .sensoryFeedback(trigger: remote.hapticCue) { _, cue in
            cue.map { Self.feedback(for: $0.pattern) }
        }
        .onChange(of: remote.display) { old, new in announceChange(from: old, to: new) }
        .onChange(of: remote.lastResult) { _, new in
            if let new { announce(WatchText.announcement(for: new)) }
        }
    }

    /// The system haptic of a Watch Haptics pattern.
    ///
    /// - Parameter pattern: The pattern the phone sent.
    /// - Returns: The haptic.
    private static func feedback(for pattern: WatchRecordingHaptics.Pattern) -> SensoryFeedback {
        switch pattern {
        case .start: .start
        case .stop: .stop
        case .success: .success
        case .warning: .warning
        case .error: .error
        case .increase: .increase
        case .decrease: .decrease
        }
    }

    /// Announces a countdown, and once the start of a burst or a recording.
    ///
    /// - Parameters:
    ///   - old: What the watch showed.
    ///   - new: What it shows now.
    private func announceChange(from old: WatchRemote.Display, to new: WatchRemote.Display) {
        switch (old, new) {
        case (_, .countingDown(let seconds)): announce(WatchText.countdown(seconds))
        case (_, .countingDownToBurst(let seconds)): announce(WatchText.burstCountdown(seconds))
        case (_, .countingDownToRecording(let seconds)): announce(WatchText.recordingCountdown(seconds))
        // Once, when the watch's burst begins: from Burst ready or its countdown, not when the
        // burst shows again after the link came back.
        case (.burstReady, .burstRunning), (.countingDownToBurst, .burstRunning):
            if remote.isAwaitingBurst { announce(WatchText.burstStarted) }
        case (.videoReady, .recording), (.countingDownToRecording, .recording), (.startingRecording, .recording):
            announce(WatchText.recordingStarted)
        case (.recording(let before), .recording(let now)) where before.isPaused != now.isPaused:
            announce(now.isPaused ? WatchText.recordingPaused : WatchText.recordingResumed)
        default: break
        }
    }

    /// The screen while the phone doesn't record: the scrolling column and the bottom bar.
    private var remoteScreen: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: isCompact ? Self.compactGap : NopeSpace.xs) {
                    statusElement
                    mainButton
                    if let instruction {
                        // The button's hint, so VoiceOver doesn't read it twice (26.6).
                        Text(verbatim: instruction)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityHidden(true)
                    }
                    if remote.hasStoppedAsking {
                        TryAgainRow { await remote.tryAgain() }
                    }
                    if isAccessibilitySize {
                        lastResultRow
                        delayRow
                    }
                }
                // 8 points under the last row, so the screen's edge cuts nothing (design 9), and at
                // the default sizes room to clear the bottom bar. Only where there are rows:
                // otherwise the column ends at the instruction and nothing scrolls at the default
                // sizes (26.7).
                .padding(.bottom, rowsBottomInset)
            }
            .scrollPosition($scrollPosition)
            .onChange(of: remote.hasStoppedAsking) { _, hasStopped in
                guard hasStopped else { return }
                showTryAgain()
            }
            .onScrollGeometryChange(for: ColumnFit.self) { geometry in
                ColumnFit(geometry)
            } action: { _, fit in
                isSmallestWatch = CGFloat(fit.width) <= Self.smallestWatchWidth
                // With Try Again's row the column scrolls by design, so it isn't judged. Nor is it
                // before the first real layout: at launch the first geometry has a visible height
                // of 0, in which no warning fits.
                if allowsCompactFit, !remote.hasStoppedAsking, fit.visibleHeight > 0, !fit.fits {
                    tooTallWarning = MeasuredWarning(display: remote.display, textSize: dynamicTypeSize)
                }
                #if DEBUG
                columnFit = fit
                #endif
            }
            #if DEBUG
            .modifier(TextSizeProof(columnFit: columnFit))
            #endif
            .toolbar {
                if !isAccessibilitySize {
                    ToolbarItemGroup(placement: .bottomBar) {
                        delayItem
                        Spacer()
                        chip
                    }
                }
            }
            .navigationDestination(isPresented: $isChoosingDelay) { delayList }
            // No title: the accessibility audit flags "nope." as a label that isn't
            // human-readable, and the status line already starts the screen.
        }
    }

    /// The compact fit on the smallest watch (the owner, 2026-11-30): for a state whose main
    /// button can't be used and that has an instruction (a two-line warning with a two-line
    /// instruction), at the default text sizes, the column's gaps are 4 points and the button 44
    /// points tall, so the state fits above the bottom bar; if it still doesn't, the rest
    /// scrolls. The phone out of reach during a burst takes it on every watch (the owner,
    /// 2026-12-06): its instruction, then three lines, made the column 162 points in 151 on 46 mm at
    /// the xLarge text size. So does any other warning that was measured too tall: "Camera access
    /// needed" made the column 142 points in 135 on 42 mm, 142 in 131 on 41 mm and 146 in 140 on
    /// 44 mm.
    private var isCompact: Bool {
        let isBurstOutOfReach = remote.display == .phoneNotReachableDuringBurst
        let isTooTall = tooTallWarning == MeasuredWarning(display: remote.display, textSize: dynamicTypeSize)
        return allowsCompactFit && (isSmallestWatch || isBurstOutOfReach || isTooTall)
    }

    /// Whether the state may take the compact fit: a main button that can't be used and an
    /// instruction, at the default text sizes.
    private var allowsCompactFit: Bool {
        !isAccessibilitySize && instruction != nil && !remote.isMainActionEnabled
    }

    /// Whether the column ends in rows: Try Again, once the watch stopped asking the phone
    /// (decision 144 (a)), or the bottom bar's items at an accessibility text size.
    private var showsRows: Bool {
        remote.hasStoppedAsking || isAccessibilitySize
    }

    /// The space under the column: none without rows; 8 points under the last row (design 9),
    /// and at the default sizes ``bottomBarClearance`` more, so the row rests above the bar.
    private var rowsBottomInset: CGFloat {
        guard showsRows else { return 0 }
        return Self.rowsBottomPadding + (isAccessibilitySize ? 0 : Self.bottomBarClearance)
    }

    /// Brings Try Again into view as it appears, with nothing to do for the person.
    ///
    /// At the default sizes the column moves to its end, the rest position where the row lies
    /// above the bar's Delay item and result chip (``bottomBarClearance``); where it first
    /// appears, unscrolled, the bar's items drew over its icon and words (measured on 40 mm and
    /// 46 mm, watchOS 27.2). The move is animated unless Reduce Motion is on. At an accessibility
    /// size there is no bar, so the column stays where it is. VoiceOver says once why the row
    /// is there (string 513), for someone not looking at the screen.
    private func showTryAgain() {
        announce(TryAgainRow.reason)
        guard !isAccessibilitySize else { return }
        if reduceMotion {
            scrollPosition.scrollTo(edge: .bottom)
        } else {
            withAnimation { scrollPosition.scrollTo(edge: .bottom) }
        }
    }

    /// Whether the text size is an accessibility size, where the bottom bar's items become rows.
    private var isAccessibilitySize: Bool {
        dynamicTypeSize.isAccessibilitySize
    }

    /// The instruction under the main button, or `nil` for a state that needs none.
    private var instruction: String? {
        WatchText.instruction(for: remote.display, delay: remote.delay)
    }

    // MARK: The status

    /// The status line: the warning after a recording that stopped on an error takes the ready
    /// line's place until the last result was opened, so it is seen (issue #22).
    private var statusLine: StatusLine {
        if case .videoReady = remote.display, remote.showsRecordingStopped { return WatchText.recordingStopped }
        return WatchText.status(for: remote.display)
    }

    /// The status line, and a running burst's count under it: one element, marked as updating
    /// often, so a new count doesn't interrupt VoiceOver ("Burst, 12 photos").
    private var statusElement: some View {
        VStack(spacing: NopeSpace.xxs) {
            StatusLineView(line: statusLine)
            if case .burstRunning(let count) = remote.display, !isLuminanceReduced {
                Text(verbatim: WatchText.burstCount(count))
                    .font(.title2.bold().monospacedDigit())
                    .frame(maxWidth: .infinity)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.updatesFrequently)
        .accessibilityIdentifier("WatchStatus")
    }

    // MARK: The main button

    /// The main button, with its identifier for the UI tests and the manual: the shutter's, as in
    /// 1.0.0, for Take Photo, Start Burst and Start Recording.
    @ViewBuilder private var mainButton: some View {
        switch remote.mainAction {
        case .takePhoto, .startBurst, .startRecording, .startTimeLapse: mainButton(identifier: "WatchShutter")
        case .stopRecording: mainButton(identifier: "WatchStopRecording")
        case .stopBurst: mainButton(identifier: "WatchStopBurst")
        case .cancelTimer: mainButton(identifier: "WatchCancelTimer")
        }
    }

    /// Take Photo, Start Burst, Start Recording, Stop or Cancel Timer (26.3). When it can't be used it is drawn as
    /// an outline with a dimmed label, keeps its label, and has the instruction as its hint.
    ///
    /// - Parameter identifier: The accessibility identifier.
    private func mainButton(identifier: String) -> some View {
        let action = remote.mainAction
        return Button(role: action == .cancelTimer ? .cancel : nil) {
            Task { await remote.performMainAction() }
        } label: {
            Label {
                Text(verbatim: WatchText.label(for: action))
            } icon: {
                Image(systemName: WatchText.symbol(for: action))
            }
        }
        .buttonStyle(MainButtonStyle(
            isOutlineOnly: isLuminanceReduced, minHeight: isCompact ? Self.compactButtonHeight : Self.buttonMinHeight,
            recording: action == .stopRecording ? recordingStyle : nil))
        .disabled(!remote.isMainActionEnabled)
        .accessibilityLabel(Text(verbatim: WatchText.spokenLabel(for: action)))
        .accessibilityInputLabels([Text(verbatim: WatchText.label(for: action)), Text(verbatim: WatchText.spokenLabel(for: action))])
        .accessibilityHint(Text(verbatim: instruction ?? ""))
        .sensoryFeedback(.start, trigger: remote.isAwaitingResult) { _, isAwaiting in
            // In Video the haptic comes when the recording has started, as the person set it.
            isAwaiting && ![.startRecording, .startTimeLapse].contains(action)
        }
        .accessibilityIdentifier(identifier)
    }

    /// The red screen's look, which Stop takes too.
    private var recordingStyle: RecordingScreenStyle? {
        guard case .recording(let recording) = remote.display else { return nil }
        return RecordingScreenStyle(isNightMode: recording.isNightMode, isPaused: recording.isPaused)
    }

    // MARK: Delay

    /// Delay in the bottom bar: the timer symbol and its value; a tap opens the list.
    private var delayItem: some View {
        Button {
            isChoosingDelay = true
        } label: {
            Label {
                Text(verbatim: WatchText.shortName(of: remote.delay))
            } icon: {
                Image(systemName: "timer")
            }
            .labelStyle(.titleAndIcon)
        }
        .accessibilityLabel(Text(verbatim: WatchText.delay))
        .accessibilityValue(Text(verbatim: WatchText.name(of: remote.delay)))
        .accessibilityIdentifier("WatchDelay")
    }

    /// Delay as a row at the largest text sizes: the timer, "Delay", and the value under the
    /// title's text, with the forward mark (design 9). VoiceOver reads "Delay, Off".
    private var delayRow: some View {
        Button {
            isChoosingDelay = true
        } label: {
            WatchRow(
                symbol: "timer", title: WatchText.delay, lines: [WatchText.name(of: remote.delay)],
                opensSomething: true, proofName: "WatchDelay")
        }
        .buttonStyle(WatchRowStyle())
        .accessibilityLabel(Text(verbatim: WatchText.delay))
        .accessibilityValue(Text(verbatim: WatchText.name(of: remote.delay)))
        .accessibilityIdentifier("WatchDelay")
    }

    /// The delays as a pushed list with a checkmark on the chosen one; choosing one goes back.
    private var delayList: some View {
        List(WatchDelay.allCases, id: \.self) { delay in
            Button {
                remote.delay = delay
                isChoosingDelay = false
            } label: {
                HStack {
                    Text(verbatim: WatchText.name(of: delay))
                    Spacer(minLength: 0)
                    if delay == remote.delay {
                        Image(systemName: "checkmark")
                            .accessibilityHidden(true)
                    }
                }
            }
            .accessibilityAddTraits(delay == remote.delay ? .isSelected : [])
        }
        .navigationTitle(Text(verbatim: WatchText.delay))
    }

    // MARK: The last result

    /// The last result in the bottom bar: its symbol and age, colored by its mark; a tap opens
    /// the sheet. Gone 30 minutes after the photo (26.2).
    private var chip: some View {
        LastResultView(remote: remote) { result, presentation, age in
            Button {
                isShowingLastResult = true
            } label: {
                let style = WatchText.style(of: presentation.mark)
                HStack(spacing: NopeSpace.xxs) {
                    Image(systemName: style.symbol)
                    if let burst = presentation.burst {
                        // The count beside the age, or the age alone where it doesn't fit (26.7).
                        ChipWords([WatchText.burstChip(count: burst.saved, age: age), WatchText.age(age)])
                    } else if age == .justNow {
                        // "Just now", or "now" where it doesn't fit beside Delay (the owner,
                        // 2026-11-30); VoiceOver still says "just now".
                        ChipWords([WatchText.age(age), WatchText.nowAlone])
                    } else {
                        ChipWords([WatchText.age(age)])
                    }
                }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(StatusLineView.color(for: style.tone))
            }
            .accessibilityLabel(Text(verbatim: WatchText.spokenLastResult(result, burst: presentation.burst, age: age)))
            .accessibilityIdentifier("WatchResult")
        }
    }

    /// The last result as a row at the largest text sizes: its symbol in its tone, "Last photo"
    /// or "Last burst", then the age and the result, each on its own line under the title's text,
    /// with the forward mark (design 9). A part-saved series adds its second line, "Your iPhone
    /// shows why the others weren't." (string 516; design 29), under the result. VoiceOver reads
    /// it as one element: "Last photo, just now, Saved and signed".
    private var lastResultRow: some View {
        LastResultView(remote: remote) { result, presentation, age in
            Button {
                isShowingLastResult = true
            } label: {
                let style = WatchText.style(of: presentation.mark)
                WatchRow(
                    symbol: style.symbol, symbolColor: StatusLineView.color(for: style.tone),
                    title: WatchText.lastResultRowTitle(isBurst: presentation.burst != nil, isVideo: WatchText.isVideo(result)),
                    lines: [WatchText.ago(age, isSpelledOut: false), WatchText.words(for: result)]
                        + presentation.lines.filter { $0 == .othersShownOnPhone }.map(WatchText.sheetLine),
                    opensSomething: true, proofName: "WatchResult")
            }
            .buttonStyle(WatchRowStyle())
            .accessibilityLabel(Text(verbatim: WatchText.spokenLastResult(result, burst: presentation.burst, age: age)))
            .accessibilityIdentifier("WatchResult")
        }
    }

    /// Asks VoiceOver to speak a message.
    ///
    /// - Parameter text: The message.
    private func announce(_ text: String) {
        AccessibilityNotification.Announcement(text).post()
    }
}

/// The row shown once the watch has stopped asking the phone again (decision 144 (a); plan
/// 1.1.0-final, 3.30, item 6): "Try Again" with "Can't reach your iPhone." under the title's
/// text, in the row structure of design 9 (strings 514 and 513). It opens nothing, so it has no
/// forward mark. VoiceOver reads "Try Again, Can't reach your iPhone."; Voice Control's name is
/// the visible "Try Again".
///
/// The column shows it while ``WatchRemote`` reports that the asking stopped
/// (``WatchRemote/hasStoppedAsking``), and a tap calls ``WatchRemote/tryAgain()``, which starts
/// the asking again and so takes the row away.
struct TryAgainRow: View {
    /// What a tap does: ask the phone again.
    let action: () async -> Void

    /// "Try Again" (string 514).
    static var title: String {
        String(localized: "Try Again", comment: "Watch remote, button: asks the phone for its status again after the watch stopped asking.")
    }

    /// "Can't reach your iPhone." (string 513).
    static var reason: String {
        String(localized: "Can't reach your iPhone.", comment: "Watch remote, under Try Again: shown when the phone has not answered and the watch stopped asking. iPhone is Apple's device name. Must not say why.")
    }

    /// The row as a button.
    var body: some View {
        Button {
            Task { await action() }
        } label: {
            WatchRow(
                symbol: "arrow.clockwise", title: Self.title, lines: [Self.reason], opensSomething: false,
                proofName: "WatchTryAgain")
        }
        .buttonStyle(WatchRowStyle())
        .accessibilityLabel(Text(verbatim: Self.title))
        .accessibilityValue(Text(verbatim: Self.reason))
        .accessibilityInputLabels([Text(verbatim: Self.title)])
        .accessibilityIdentifier("WatchTryAgain")
    }
}

/// Draws its content for the last result while it is shown: there is one, and it arrived less
/// than 30 minutes ago. It redraws each minute from the result's arrival, so its age stays
/// current; Always On allows a change a minute.
struct LastResultView<Content: View>: View {
    /// The watch app's model.
    let remote: WatchRemote

    /// The content, from the result, its presentation and its age.
    @ViewBuilder let content: (WatchResult, WatchResultPresentation, WatchRemote.ResultAge) -> Content

    /// The content while there is a result to show, otherwise nothing.
    var body: some View {
        if let result = remote.lastResult, let arrived = remote.lastResultTime {
            TimelineView(.periodic(from: remote.clock.date(of: arrived), by: 60)) { _ in
                if let age = remote.lastResultAge(at: remote.clock.now()) {
                    content(result, WatchResultPresentation(result, unsignedReason: remote.lastUnsignedReason), age)
                }
            }
        }
    }
}

/// The main button's look: filled while it can be used, an outline with a dimmed label when it
/// can't (26.2), and an outline in every state while the wrist is down, so no large filled area
/// stays lit (26.7). Custom, because no system button style draws the unavailable outline.
struct MainButtonStyle: ButtonStyle {
    /// Whether to draw only the outline: Always On, with the wrist down.
    let isOutlineOnly: Bool

    /// The button's smallest height, in points.
    let minHeight: CGFloat

    /// The red recording screen's look, for its Stop button, or `nil` elsewhere.
    var recording: RecordingScreenStyle?

    /// Whether the button can be used.
    @Environment(\.isEnabled) private var isEnabled

    /// The outline's width, in points.
    static let outlineWidth: CGFloat = 1.5

    /// The dashes of an unavailable button's outline, in points: drawn and skipped.
    static let unavailableDash: [CGFloat] = [4, 3]

    /// The label, full width, at least ``minHeight`` tall, on its fill or in its outline.
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .multilineTextAlignment(.center)
            // Dimmed, at least 3:1 on black (decision 51): the secondary label measures about 9:1.
            .foregroundStyle(isEnabled ? recording?.buttonLabel ?? NopeColor.label : NopeColor.labelSecondary)
            .padding(.horizontal, NopeSpace.s)
            .frame(maxWidth: .infinity, minHeight: minHeight)
            .background {
                if isEnabled, !isOutlineOnly {
                    Capsule().fill(recording?.buttonFill ?? NopeColor.controlFill)
                    if let outline = recording?.buttonOutline {
                        Capsule().strokeBorder(outline, lineWidth: Self.outlineWidth)
                    }
                } else {
                    Capsule().strokeBorder(
                        NopeColor.labelSecondary,
                        style: StrokeStyle(lineWidth: Self.outlineWidth, dash: isEnabled ? [] : Self.unavailableDash))
                }
            }
            .contentShape(Capsule())
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

/// One status line: an SF Symbol and words, in `headline`, amber for a warning (26.2). VoiceOver
/// reads it as one element.
struct StatusLineView: View {
    /// The line.
    let line: StatusLine

    /// The symbol and the words, wrapping at any text size.
    var body: some View {
        Label {
            Text(verbatim: line.text)
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: line.symbol)
        }
        .font(.headline)
        .foregroundStyle(Self.color(for: line.tone))
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Teal for a verified fact, orange (amber) for a warning, the primary color otherwise. Never
    /// yellow (issue #68).
    ///
    /// - Parameter tone: The tone.
    /// - Returns: The color.
    static func color(for tone: StatusLine.Tone) -> Color {
        switch tone {
        case .plain: .primary
        case .verified: NopeColor.fact
        case .warning: NopeColor.warning
        }
    }
}

#if DEBUG
/// Debug builds only: names the text size in use as the screen's accessibility value, so the UI
/// tests can prove that a launch at the largest size really used it (issue #198;
/// docs/design/release-1.1.md, 26.8).
struct TextSizeProof: ViewModifier {
    /// How the column fits the screen, or `nil` before it is measured.
    let columnFit: ColumnFit?

    /// The text size in use.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// The content, with the size, whether the column fits, and the rows' layouts (issue #226),
    /// as the value of an identified element: "accessibility5, fits, content …, rows
    /// WatchResult{…} WatchDelay{…}" or "large, scrolls, content …, rows".
    func body(content: Content) -> some View {
        content
            .accessibilityIdentifier("WatchScreen")
            .accessibilityValue(Text(verbatim: "\(sizeName), \(fitDescription), \(rowsDescription)"))
    }

    /// The rows' layouts: "rows" and each row's ``WatchRowLayout/description(named:)``.
    private var rowsDescription: String {
        let layouts = WatchRowReport.shared.layouts
        return (["rows"] + layouts.keys.sorted().map { layouts[$0]?.description(named: $0) ?? $0 }).joined(separator: " ")
    }

    /// The text size's name, as `DynamicTypeSize` names its cases: "large", "accessibility5".
    private var sizeName: String {
        switch dynamicTypeSize {
        case .xSmall: "xSmall"
        case .small: "small"
        case .medium: "medium"
        case .large: "large"
        case .xLarge: "xLarge"
        case .xxLarge: "xxLarge"
        case .xxxLarge: "xxxLarge"
        case .accessibility1: "accessibility1"
        case .accessibility2: "accessibility2"
        case .accessibility3: "accessibility3"
        case .accessibility4: "accessibility4"
        case .accessibility5: "accessibility5"
        @unknown default: "unknown"
        }
    }

    /// "fits" or "scrolls", with the measures: "fits, content 84 in 124".
    private var fitDescription: String {
        guard let fit = columnFit else { return "not measured" }
        let measures = "content \(fit.contentHeight) in \(fit.visibleHeight)"
        return "\(fit.fits ? "fits" : "scrolls"), \(measures)"
    }
}
#endif

/// Whether the column fits its scroll view: its content no taller than the space between the
/// bars. Measures are rounded to whole points, so a change of a fraction doesn't redraw the view.
struct ColumnFit: Equatable {
    /// The scroll view's width, in whole points.
    let width: Int

    /// The content's height, in whole points.
    let contentHeight: Int

    /// The height the content is seen in, between the bars, in whole points.
    let visibleHeight: Int

    /// Whether the content fits without scrolling.
    var fits: Bool {
        contentHeight <= visibleHeight
    }

    /// The fit of a scroll view's geometry.
    ///
    /// - Parameter geometry: The scroll geometry.
    init(_ geometry: ScrollGeometry) {
        width = Int(geometry.containerSize.width.rounded())
        // On watchOS the container is already the area between the bars: the 40 mm watch
        // measured a container of 124 points with insets of 32 and 40 in its 197-point window.
        visibleHeight = Int(geometry.containerSize.height.rounded())
        contentHeight = Int(geometry.contentSize.height.rounded())
    }
}

/// The chip's words, on one line: the first of the options that fits the width given, or the
/// last, cut short, where none does. In Debug builds it reports whether the words drawn are cut
/// short, as its accessibility value, so the UI tests can check the chip (issue #171).
///
/// The fit is measured here, where the choice is known, and not in each option: a
/// `ViewThatFits` also lays out the options it doesn't draw, at a few points wide, so an option
/// measured on its own reported "cut" for words never drawn (CI run 50742325904; measured on
/// a Series 12 Simulator: "now" given 1.5 to 4 points while "Just now" was drawn whole).
struct ChipWords: View {
    /// The words to choose from, most preferred first.
    let options: [String]

    #if DEBUG
    /// The width each option needs on one line, by its words.
    @State private var needed: [String: Double] = [:]

    /// The width the chosen words take, and the options it was measured for.
    @State private var given: ChipSpace?
    #endif

    /// The chip's words.
    ///
    /// - Parameter options: The words to choose from, most preferred first.
    init(_ options: [String]) {
        self.options = options
    }

    /// The first option that fits, on one line.
    var body: some View {
        ViewThatFits(in: .horizontal) {
            ForEach(options, id: \.self) { words in
                Text(verbatim: words)
                    .lineLimit(1)
            }
        }
        #if DEBUG
        // The width the chosen words take: an option's own width when it fits, or the width
        // given when none does and the last is cut short.
        .onGeometryChange(for: ChipSpace.self) { ChipSpace(options: options, width: Double($0.size.width)) } action: {
            given = $0
        }
        .background {
            ZStack {
                ForEach(options, id: \.self) { words in
                    Text(verbatim: words)
                        .fixedSize()
                        .hidden()
                        .onGeometryChange(for: Double.self) { Double($0.size.width) } action: {
                            needed[words] = $0
                        }
                }
            }
        }
        // Set here, not passed up as a preference: in the bottom bar, a preference's later
        // changes didn't reach the button, so a first "cut" from the bar's first, narrow layout
        // stayed (measured on a Series 12 Simulator).
        .accessibilityValue(Text(verbatim: ChipFit(options: options, needed: needed, given: given).rawValue))
        #endif
    }
}
