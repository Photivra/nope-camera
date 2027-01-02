import NopeCore
import SwiftUI

/// One word of the drive strip: what the shutter does (docs/design/BUILD-SPEC.md, 3.5).
///
/// Four words are drive modes of `NopeCore` (`DriveMode`); Bracket is the exposure bracket
/// (`ManualControlsModel.bracket`) with the mode Single, or the self-timer for its start delay
/// (docs/design/BRACKETING.md, section 3). Astro has no word: it is a switch in Interval Shooting
/// (issue #214), and Interval is selected while it is on. The words are an interface's names for
/// existing intents; they hold no rules.
enum DriveWord: CaseIterable, Identifiable, Hashable, Sendable {
    /// One photo per press: `DriveMode/single`.
    case single

    /// The self-timer: `DriveMode/timer(_:)` with the last delay chosen.
    case timer

    /// A rapid run of separate photos: `DriveMode/burst`.
    case burst

    /// An exposure bracket: `ManualControlsModel.bracket`, with Single or the self-timer.
    case bracket

    /// An interval series: `DriveMode/interval`, and the astro helper while it is on.
    case interval

    /// The word itself, so the cases can be listed with `ForEach`.
    var id: Self { self }

    /// The word of a mode of the camera's row.
    ///
    /// - Parameter mode: The mode (`NopeCore`'s name for it, which Shooting Modes stores).
    init(_ mode: ShootingMode) {
        switch mode {
        case .single: self = .single
        case .timer: self = .timer
        case .burst: self = .burst
        case .bracket: self = .bracket
        case .interval: self = .interval
        }
    }

    /// The mode of the camera's row the word names.
    var shootingMode: ShootingMode {
        switch self {
        case .single: .single
        case .timer: .timer
        case .burst: .burst
        case .bracket: .bracket
        case .interval: .interval
        }
    }

    /// The word that shows what the shutter does now.
    ///
    /// - Parameters:
    ///   - mode: The drive mode.
    ///   - isAstroOn: Whether the astro helper is on; it takes over the shutter whatever the
    ///     mode, and Interval is selected (issue #214).
    ///   - isBracketOn: Whether a bracket is on (`CameraModel.isBracketOn`); Single and Timer
    ///     are then the bracket's start delay, so Bracket is selected.
    /// - Returns: The selected word.
    static func selected(mode: DriveMode, isAstroOn: Bool, isBracketOn: Bool = false) -> DriveWord {
        DriveWord(ShootingMode.current(mode: mode, isAstroOn: isAstroOn, isBracketOn: isBracketOn))
    }

    /// The words the strip offers: the four drive modes, and Bracket where the lens can take a
    /// bracket or one is on.
    ///
    /// - Parameter offersBracket: Whether Bracket is offered.
    /// - Returns: The words, in display order.
    static func offered(offersBracket: Bool = false) -> [DriveWord] {
        allCases.filter { word in
            switch word {
            case .bracket: offersBracket
            case .single, .timer, .burst, .interval: true
            }
        }
    }

    /// The drive mode the word chooses, or `nil` for Bracket, which is turned on with its own
    /// intent.
    ///
    /// - Parameter timerDelay: The self-timer's delay for ``timer``.
    /// - Returns: The mode, or `nil`.
    func mode(timerDelay: SelfTimerDelay) -> DriveMode? {
        switch self {
        case .single: .single
        case .timer: .timer(timerDelay)
        case .burst: .burst
        case .interval: .interval
        case .bracket: nil
        }
    }

    /// The SF Symbol shown in place of the word while the iPhone is held sideways.
    var systemImage: String {
        switch self {
        case .single: "square"
        case .timer: "clock"
        case .burst: "square.stack.3d.down.right"
        case .bracket: "square.3.layers.3d"
        case .interval: "timer"
        }
    }

    /// The word, as the strip shows it.
    @MainActor var title: Text {
        switch self {
        case .single:
            Text(String(localized: "Drive strip: Single", defaultValue: "Single", bundle: .module, comment: "Drive mode word in the strip above the shutter: each press takes one photo. A short word; the strip holds five."))
        case .timer:
            DriveText.timerName
        case .burst:
            Text("Burst", bundle: .module, comment: "Drive menu option on the camera: holding the shutter takes a rapid run of separate photos.")
        case .bracket:
            Text(verbatim: BracketText.word)
        case .interval:
            Text(String(localized: "Drive strip: Interval", defaultValue: "Interval", bundle: .module, comment: "Drive mode word in the strip above the shutter: a series of photos at a fixed interval. A short word; the strip holds five."))
        }
    }

    /// The VoiceOver hint of the selected Timer, Burst, Interval or Astro word, and of the cards
    /// that open the same settings: choosing it again opens its settings.
    @MainActor static var opensSettingsHint: Text {
        Text("Opens its settings.", bundle: .module, comment: "VoiceOver hint on the selected Timer, Burst, Interval or Astro word of the drive strip above the shutter, and on the Burst card: activating it opens that mode's settings.")
    }

    /// The word as a string, for the VoiceOver announcement of a new mode.
    @MainActor var string: String {
        switch self {
        case .single:
            String(localized: "Drive strip: Single", defaultValue: "Single", bundle: .module, comment: "Drive mode word in the strip above the shutter: each press takes one photo. A short word; the strip holds five.")
        case .timer:
            String(localized: "Drive strip: Timer", defaultValue: "Timer", bundle: .module, comment: "Drive mode word in the strip above the shutter: a self-timer of 3 or 10 seconds. A short word; the strip holds five.")
        case .burst:
            String(localized: "Burst", bundle: .module, comment: "Drive menu option on the camera: holding the shutter takes a rapid run of separate photos.")
        case .bracket:
            BracketText.word
        case .interval:
            String(localized: "Drive strip: Interval", defaultValue: "Interval", bundle: .module, comment: "Drive mode word in the strip above the shutter: a series of photos at a fixed interval. A short word; the strip holds five.")
        }
    }
}

/// The drive strip above the shutter: Single, Timer, Burst, Bracket and Interval, exactly one
/// selected (docs/design/BUILD-SPEC.md, 3.5). It replaces the Drive menu of the quick-controls
/// tray, and with it the Drive pill. Astro is a switch in Interval Shooting (issue #214): while it
/// is on, Interval is selected.
///
/// - Choosing a word sets that mode; choosing another word while Astro is on turns Astro off
///   first, and while Bracket is on turns the bracket off first. Choosing Interval only selects
///   it: the shutter starts the series. Choosing Bracket turns on the session's last bracket
///   with its start delay; it doesn't open Bracket Settings by itself.
/// - Tapping the selected word again opens the mode's options, as a tap on its card does (issue
///   #225; docs/design/release-1.1-final.md, section 8): Timer the Self-Timer sheet; Burst the
///   Burst sheet, where the lens offers more than one speed; Bracket and Interval their settings
///   (Interval Shooting shows Astro's while it is on). Single does nothing. No word opens a
///   pop-up menu (decision 95 (a)).
/// - While a countdown, burst, interval series or astro run is going, the other words are
///   disabled.
/// - It shows the modes the person keeps in Settings › Shooting Modes (issue #172,
///   `DriveModeVisibility`): a hidden mode leaves the row unless the camera is in it, Single is
///   always shown, and the order never changes. With only Single shown the row stays, with its
///   one word, so the layout doesn't change.
/// - It never truncates a word: the words get less padding, then scroll sideways, keeping the
///   selected word in view. Neighboring words are always ``NopeSpace/xs`` (8 points) apart, in
///   the fitted and the scrolling row, sideways and on iPad; the gap is never reduced to make
///   the row fit (docs/design/release-1.1.md, 25.2). A scrolling row fades toward an edge that
///   hides words (`View.edgeFade(axis:)`).
///
/// A selection haptic confirms each change, and VoiceOver announces the new mode.
///
/// A slide along the words selects a mode (issue #239; docs/design/release-1.1-final.md,
/// section 17; ``SelectionSlide``): an outline follows the finger from word to word, and the mode
/// changes once, on lift, as a tap on that word would. Lifting on the selected word changes
/// nothing and opens nothing. Where the words don't all fit, a slide selects too, and the row
/// moves under a finger held near one of its ends while words lie beyond it (decision 126); a
/// slide no longer scrolls the row freely. While the drive is busy no slide runs, and the
/// scrolling layout's rows have none.
struct DriveStrip: View {
    /// How the strip is drawn for its place on the camera.
    enum Presentation: Equatable {
        /// Words on the black row above the shutter (stacked layout).
        case words

        /// Words in a capsule with the backing that fits them, centered under the mode card on
        /// the lower edge of the picture (column layout; issue #293).
        case backedWords

        /// Symbols only, each turned upright: the stacked layout with the iPhone held sideways,
        /// where the selected mode's name is a pill on the picture (``DriveModePill``).
        case symbols

        /// One full-width row per word: the scrolling layout at accessibility text sizes.
        case rows
    }

    /// The camera model.
    let model: CameraModel

    /// The person's settings: leaving Astro returns night mode to what it was, and Shooting
    /// Modes decides which words show.
    let settings: NopeSettings

    /// How the strip is drawn.
    let presentation: Presentation

    /// The self-timer delay Timer chooses: the camera's (`DriveModel.timerDelay`), which the
    /// Self-Timer sheet sets and the app stores (issue #265).
    private var timerDelay: SelfTimerDelay {
        model.drive.timerDelay
    }

    /// Opens the interval settings, which hold the Astro switch.
    let openIntervalSettings: () -> Void

    /// Opens Bracket Settings.
    let openBracketSettings: () -> Void

    /// Opens the Self-Timer sheet.
    let openTimerOptions: () -> Void

    /// Opens the Burst sheet.
    let openBurstOptions: () -> Void

    /// The scrolling row's position, moved by a slide near one of its ends (decision 126).
    @State private var scrollPosition = ScrollPosition()

    /// The scrolling row's offset from its leading end, its content's length and its visible
    /// length, along the row, in points.
    @State private var scrollGeometry = ScrollLengths(offset: 0, content: 0, visible: 0)

    /// The strip's layout direction: the scrolling row's offset is measured from its leading end.
    @Environment(\.layoutDirection) private var layoutDirection

    /// Creates the strip.
    ///
    /// - Parameters:
    ///   - model: The camera model.
    ///   - settings: The person's settings.
    ///   - presentation: How the strip is drawn.
    ///   - openIntervalSettings: Opens the interval settings.
    ///   - openBracketSettings: Opens Bracket Settings.
    ///   - openTimerOptions: Opens the Self-Timer sheet.
    ///   - openBurstOptions: Opens the Burst sheet.
    init(
        model: CameraModel, settings: NopeSettings, presentation: Presentation,
        openIntervalSettings: @escaping () -> Void, openBracketSettings: @escaping () -> Void = {},
        openTimerOptions: @escaping () -> Void = {}, openBurstOptions: @escaping () -> Void = {}
    ) {
        self.model = model
        self.settings = settings
        self.presentation = presentation
        self.openIntervalSettings = openIntervalSettings
        self.openBracketSettings = openBracketSettings
        self.openTimerOptions = openTimerOptions
        self.openBurstOptions = openBurstOptions
    }

    /// Whether the lens offers more than one burst speed, so the selected Burst word and the
    /// Burst card open the Burst sheet.
    private var offersBurstSpeeds: Bool {
        model.burstSpeeds.count > 1
    }

    /// The selected word.
    private var selected: DriveWord {
        DriveWord.selected(mode: model.drive.mode, isAstroOn: model.astro.isOn, isBracketOn: model.isBracketOn)
    }

    /// The words shown: the ones offered, less the modes hidden in Shooting Modes, except the
    /// selected one.
    private var words: [DriveWord] {
        let offered = DriveWord.offered(offersBracket: model.offersBracket)
        return DriveModeVisibility.shown(
            offered: offered.map(\.shootingMode), hidden: settings.hiddenDriveModes, current: selected.shootingMode
        ).map(DriveWord.init)
    }

    /// Whether a countdown, burst, bracket, interval series or astro run is going, so only the
    /// selected word stays enabled.
    private var isBusy: Bool {
        model.drive.isBusy || model.astro.isRunning || model.manual.intervalProgress != nil || model.bracketProgress != nil
            || model.bracketing.isRunning
    }

    /// The strip.
    var body: some View {
        content
            // The container is as large as the words' row: the track a skin draws behind them reaches past
            // it, and made the container 20 points wider and 8 higher (iPhone 18 Pro Simulator, iOS 27.2).
            .contentShape(.accessibility, .rect)
            .accessibilityElement(children: .contain)
            // For the UI tests that measure the strip against the mode card above it.
            .accessibilityIdentifier("driveStrip")
            .accessibilityLabel(Text("Drive", bundle: .module, comment: "Quick control on the camera: a menu that chooses what the shutter does: one photo, a self-timer, or a burst."))
            .sensoryFeedback(NopeHaptic.driveModeChanged, trigger: selected)
            .onChange(of: selected) { _, word in
                AccessibilityNotification.Announcement(word.string).post()
            }
    }

    /// The space between the first and last words' shapes and the backing's ends, in points: 6, the same as
    /// above and below a word's 32-point shape in the 44-point strip, so that the selected word has an even
    /// border (the maintainer's comment of 2026-12-31; it was 4 at the ends).
    static let backingInset: CGFloat = (NopeSize.minTarget - NopeSize.driveWord) / 2

    /// The skin the strip is drawn with, on the camera's body (issue #449).
    @ControlSkin private var skin

    /// The track the words lie in on the camera's body, as far past the first and last words' own shapes as
    /// above and below them. Behind them, so no word moves.
    @ViewBuilder private var track: some View {
        if let skin {
            SkinWell(palette: skin, shape: Capsule())
                .padding(.horizontal, -Self.backingInset)
        }
    }

    /// The words in the presentation's arrangement.
    @ViewBuilder private var content: some View {
        switch presentation {
        case .words:
            fittedWords
                .background { track }
        case .backedWords where skin != nil:
            // Beside the picture on the camera's body: the same place, in a track of the body.
            fittedWords
                .background { track }
                .padding(.horizontal, Self.backingInset)
        case .backedWords:
            // The capsule fits its words: it ends its padding past the first and last words'
            // own shapes, and the stack it is in centers it under the mode card, never wider
            // than the stack (docs/design/release-1.2.md, section 8; decision 173 (a), issue
            // #293). Where the words don't fit, the scrolling row takes the width it is given.
            fittedWords
                .padding(.horizontal, Self.backingInset)
                .nopeBackground(.backing, in: Capsule())
        case .symbols:
            // 8 points between the symbols' shapes, as between the words (design, 25.2); a
            // symbol's capsule can be narrower than its 44-point target, so this is the least gap.
            HStack(spacing: NopeSpace.xs) {
                ForEach(words) { word in control(for: word, padding: NopeSpace.xs).selectionSlideItem(word) }
            }
            .modifier(slide)
            .background { track }
        case .rows:
            // 12 points apart, as every row of the scrolling layout (docs/design/screens/ax-camera).
            VStack(spacing: NopeSpace.s) {
                ForEach(words) { word in control(for: word, padding: NopeSpace.s) }
            }
        }
    }

    /// The words at their roomiest padding that fits, then tighter, then scrolling sideways
    /// with the selected word kept in view, centered, so it is clear of the edge fade (design,
    /// 25.2: its filled capsule is never drawn half faded).
    private var fittedWords: some View {
        ViewThatFits(in: .horizontal) {
            wordRow(padding: NopeSpace.s)
                .modifier(slide)
            wordRow(padding: NopeSpace.xs)
                .modifier(slide)
            ScrollViewReader { proxy in
                ScrollView(.horizontal) {
                    wordRow(padding: NopeSpace.xs)
                }
                .scrollIndicators(.hidden)
                .scrollPosition($scrollPosition)
                .onScrollGeometryChange(for: ScrollLengths.self) { geometry in
                    ScrollLengths(
                        offset: geometry.contentOffset.x + geometry.contentInsets.leading,
                        content: geometry.contentSize.width,
                        visible: geometry.containerSize.width - geometry.contentInsets.leading - geometry.contentInsets.trailing)
                } action: { _, lengths in
                    scrollGeometry = lengths
                }
                .edgeFade(axis: .horizontal)
                .accessibilityIdentifier("driveStripScroll")
                .onAppear { proxy.scrollTo(selected, anchor: .center) }
                .onChange(of: selected) { _, word in proxy.scrollTo(word, anchor: .center) }
                // The slide is on the visible row, so the frames it reads are where the words are
                // drawn now, and the row moves under the finger near its ends. It comes after the
                // identifier, which must stay on the scroll view's own element.
                .modifier(scrollingSlide)
            }
        }
    }

    /// Whether a slide may run: more than one word shown, and the drive not busy.
    private var slides: Bool {
        words.count > 1 && !isBusy
    }

    /// The slide for a row that fits.
    private var slide: SelectionSlideRow<DriveWord> {
        SelectionSlideRow(axis: .horizontal, isEnabled: slides, selectedID: selected, space: "driveStripSlide") { word in
            chooseBySlide(word)
        }
    }

    /// The slide for the scrolling row, which moves the row near its ends.
    private var scrollingSlide: SelectionSlideRow<DriveWord> {
        SelectionSlideRow(
            axis: .horizontal, isEnabled: slides, selectedID: selected, space: "driveStripSlide",
            scroll: { edge, distance in scroll(toward: edge, by: distance) }
        ) { word in
            chooseBySlide(word)
        }
    }

    /// Moves the scrolling row by a distance so the words beyond an end come in, never past the
    /// row's ends. The offset is measured from the leading end, so in right-to-left layout the
    /// left end is the trailing one.
    ///
    /// - Parameters:
    ///   - edge: The end, on screen, whose words should come in.
    ///   - distance: How far to move, in points.
    private func scroll(toward edge: SelectionSlide.Edge, by distance: CGFloat) {
        let towardLeadingEnd = (edge == .minimum) == (layoutDirection == .leftToRight)
        let offset = scrollGeometry.offset + (towardLeadingEnd ? -distance : distance)
        scrollPosition.scrollTo(x: scrollGeometry.clamped(offset))
    }

    /// Chooses a word at the end of a slide: the mode changes as a tap on that word would, but the
    /// selected word opens nothing, and nothing changes while the drive is busy (design 17).
    ///
    /// - Parameter word: The word under the finger on lift.
    private func chooseBySlide(_ word: DriveWord) {
        guard word != selected, !isBusy else { return }
        choose(word)
    }

    /// The words in one row, ``NopeSpace/xs`` apart.
    ///
    /// - Parameter padding: The space on each side of a word, inside its capsule.
    private func wordRow(padding: CGFloat) -> some View {
        HStack(spacing: NopeSpace.xs) {
            ForEach(words) { word in
                control(for: word, padding: padding)
                    .id(word)
                    .selectionSlideItem(word)
            }
        }
    }

    /// One word's control: a button. VoiceOver hears the selected Timer's delay and the selected
    /// Burst's speed as the word's value ("Timer, 3 seconds"; design 8).
    ///
    /// - Parameters:
    ///   - word: The word.
    ///   - padding: The space on each side of the word, inside its capsule.
    @ViewBuilder private func control(for word: DriveWord, padding: CGFloat) -> some View {
        let isSelected = word == selected
        Button {
            choose(word)
        } label: {
            label(for: word)
        }
        .accessibilityValue(spokenValue(for: word, isSelected: isSelected))
        .modifier(DriveWordStyling(isSelected: isSelected, padding: padding, isRow: presentation == .rows))
        .disabled(isBusy && !isSelected)
        .accessibilityLabel(word.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        // The selected Interval opens its settings on a second tap, which nothing on the word
        // shows (docs/design/ACCESSIBILITY.md, the drive strip).
        .accessibilityHint(hint(for: word, isSelected: isSelected))
        .accessibilityShowsLargeContentViewer {
            Label { word.title } icon: { Image(systemName: word.systemImage) }
        }
    }

    /// The VoiceOver hint of a word: the selected Timer, Bracket and Interval open their
    /// settings, and the selected Burst where the lens offers more than one speed.
    ///
    /// - Parameters:
    ///   - word: The word.
    ///   - isSelected: Whether it is selected.
    private func hint(for word: DriveWord, isSelected: Bool) -> Text {
        guard isSelected else { return Text(verbatim: "") }
        switch word {
        case .bracket: return BracketText.opensSettingsHint
        case .interval, .timer: return DriveWord.opensSettingsHint
        case .burst: return offersBurstSpeeds ? DriveWord.opensSettingsHint : Text(verbatim: "")
        case .single: return Text(verbatim: "")
        }
    }

    /// The VoiceOver value of a word: the selected Timer's delay in words, the selected Burst's
    /// speed, nothing otherwise.
    ///
    /// - Parameters:
    ///   - word: The word.
    ///   - isSelected: Whether it is selected.
    private func spokenValue(for word: DriveWord, isSelected: Bool) -> Text {
        guard isSelected else { return Text(verbatim: "") }
        switch word {
        case .timer: return Text(verbatim: DriveText.spokenSeconds(timerDelay.seconds))
        case .burst: return BurstSpeedText.name(model.burstSpeed)
        case .single, .bracket, .interval: return Text(verbatim: "")
        }
    }

    /// A word's visible label for the presentation.
    ///
    /// - Parameter word: The word.
    @ViewBuilder private func label(for word: DriveWord) -> some View {
        switch presentation {
        case .words, .backedWords:
            word.title
                .lineLimit(1)
                .fixedSize()
        case .symbols:
            Image(systemName: word.systemImage)
                .uprightUnit()
        case .rows:
            CameraRowLabel(name: word.title, value: rowValue(for: word), systemImage: word.systemImage)
        }
    }

    /// The value under a word in the scrolling layout: the delay under Timer, the speed under
    /// the selected Burst, nothing otherwise.
    ///
    /// - Parameter word: The word.
    private func rowValue(for word: DriveWord) -> Text? {
        switch word {
        case .timer: Text(verbatim: DriveText.shortSeconds(timerDelay.seconds))
        case .burst where word == selected: BurstSpeedText.name(model.burstSpeed)
        default: nil
        }
    }

    /// Chooses a word: sets its mode, or for the selected word, opens what it opens.
    ///
    /// - Parameter word: The word chosen.
    private func choose(_ word: DriveWord) {
        guard word != selected else {
            switch word {
            case .interval: openIntervalSettings()
            case .bracket: openBracketSettings()
            case .timer: openTimerOptions()
            case .burst: if offersBurstSpeeds { openBurstOptions() }
            case .single: break
            }
            return
        }
        let model = model
        let settings = settings
        let delay = timerDelay
        Task {
            // Leaving Astro turns night mode off again if Astro turned it on (issue #60).
            if model.astro.isOn { await model.setAstro(false, settings: settings) }
            if word == .bracket {
                // The session's type: the last exposure bracket with its start delay, or the
                // focus bracket.
                await model.send(.bracket(.setOn(true)))
                return
            }
            // Another word turns the bracket off first (docs/design/BRACKETING.md, section 3).
            if model.isBracketOn { await model.send(.bracket(.setOn(false))) }
            if let mode = word.mode(timerDelay: delay) { await model.send(.drive(.setMode(mode))) }
        }
    }
}

/// The scrolling drive row's lengths along the row, in points, for moving it under a slide.
struct ScrollLengths: Equatable {
    /// How far the row is scrolled from its leading end.
    var offset: CGFloat

    /// The length of the words' row.
    var content: CGFloat

    /// The length of the visible part.
    var visible: CGFloat

    /// Creates the lengths.
    ///
    /// - Parameters:
    ///   - offset: How far the row is scrolled from its leading end.
    ///   - content: The length of the words' row.
    ///   - visible: The length of the visible part.
    init(offset: CGFloat, content: CGFloat, visible: CGFloat) {
        self.offset = offset
        self.content = content
        self.visible = visible
    }

    /// An offset kept between the row's two ends.
    ///
    /// - Parameter offset: The offset asked for, in points from the leading end.
    /// - Returns: The offset, at least 0 and at most the hidden length.
    func clamped(_ offset: CGFloat) -> CGFloat {
        min(max(0, offset), max(0, content - visible))
    }
}

/// Applies a drive word's style: ``DriveWordStyle`` in the strip, a tile row in the scrolling
/// layout.
struct DriveWordStyling: ViewModifier {
    /// Whether the word is selected.
    let isSelected: Bool

    /// The space on each side of the label, in points, in the strip.
    let padding: CGFloat

    /// Whether the word is a full-width row (scrolling layout).
    let isRow: Bool

    /// Creates the styling.
    ///
    /// - Parameters:
    ///   - isSelected: Whether the word is selected.
    ///   - padding: The space on each side of the label, in points, in the strip.
    ///   - isRow: Whether the word is a full-width row.
    init(isSelected: Bool, padding: CGFloat, isRow: Bool) {
        self.isSelected = isSelected
        self.padding = padding
        self.isRow = isRow
    }

    /// The control with its style.
    ///
    /// - Parameter content: The word's button or menu.
    @ViewBuilder func body(content: Content) -> some View {
        if isRow {
            content.buttonStyle(NopeTileStyle(isOn: isSelected, minHeight: NopeSize.scrollingRowButton))
        } else {
            content.buttonStyle(DriveWordStyle(isSelected: isSelected, padding: padding))
        }
    }
}

/// A drive word: a capsule ``NopeSize/driveWord`` high with a 44-point target, filled white
/// when selected and with no fill otherwise (docs/design/tokens.md, "Capsule"). It is
/// `NopeCapsuleStyle` with the padding the strip chooses, which tightens before the strip
/// scrolls (BUILD-SPEC.md, 3.5, "Fit"); `NopeCapsuleStyle` has a fixed padding.
struct DriveWordStyle: ButtonStyle {
    /// Whether the word is selected.
    let isSelected: Bool

    /// The space on each side of the label, in points.
    let padding: CGFloat

    /// Whether night mode is on.
    @Environment(\.isNightMode) private var isNightMode

    /// Whether Increase Contrast is on.
    @Environment(\.colorSchemeContrast) private var contrast

    /// What the word is drawn on: over the live picture (the backed words on iPad, the rows over
    /// the picture on the smallest iPhones) a disabled word takes the lighter disabled color
    /// (issue #250).
    @Environment(\.nopeSurface) private var surface

    /// Whether the word is drawn with the enabled look (``NopeDrawnEnabled``): the words that
    /// aren't selected take the disabled color while the drive is busy (issue #142).
    @NopeDrawnEnabled private var isDrawnEnabled

    /// The skin the word is drawn with, on the camera's body.
    @ControlSkin private var skin

    /// Creates the style.
    ///
    /// - Parameters:
    ///   - isSelected: Whether the word is selected.
    ///   - padding: The space on each side of the label, in points.
    init(isSelected: Bool, padding: CGFloat) {
        self.isSelected = isSelected
        self.padding = padding
    }

    /// The styled word.
    ///
    /// - Parameter configuration: The word's label and press state.
    func makeBody(configuration: Configuration) -> some View {
        let appearance = NopeControlAppearance.resolve(
            isSelected: isSelected, idleFill: .none, isEnabled: isDrawnEnabled, isNightMode: isNightMode,
            increaseContrast: contrast == .increased, isOverPicture: surface == .picture)
            .onSkin(skin, isSelected: isSelected, idleFill: .none, isEnabled: isDrawnEnabled)
        configuration.label
            // While the slide's outline is on the word, the label color (issue #239).
            .selectionSlideLabel(isSelected: isSelected)
            .font(NopeFont.status)
            .foregroundStyle(appearance.label)
            .padding(.horizontal, padding)
            .frame(minHeight: NopeSize.driveWord)
            .modifier(NopeControlBackground(appearance: appearance, shape: Capsule()))
            .selectionSlideOutline(in: Capsule())
            .nopeHitTarget()
            .contentShape(.hoverEffect, .capsule)
            .hoverEffect(.highlight)
            .modifier(NopePressEffect(isPressed: configuration.isPressed))
    }
}

/// The selected drive mode's name as a pill on the picture, while the iPhone is held sideways
/// and the strip shows only symbols (BUILD-SPEC.md, 3.1). It is a label, not a control: the
/// strip changes the mode. While Astro is on it says Astro, as before Astro moved into Interval
/// Shooting (issue #214), so no state is hidden.
struct DriveModePill: View {
    /// The selected word.
    let word: DriveWord

    /// Whether the astro helper is on.
    let isAstroOn: Bool

    /// Creates the pill.
    ///
    /// - Parameters:
    ///   - word: The selected word.
    ///   - isAstroOn: Whether the astro helper is on.
    init(word: DriveWord, isAstroOn: Bool = false) {
        self.word = word
        self.isAstroOn = isAstroOn
    }

    /// The pill.
    var body: some View {
        Label {
            if isAstroOn { AstroText.title } else { word.title }
        } icon: {
            Image(systemName: isAstroOn ? "moon.stars" : word.systemImage)
        }
        .labelStyle(NopePillLabelStyle())
        .font(NopeFont.pill)
        .foregroundStyle(NopeColor.label)
        .padding(.horizontal, NopeSpace.s)
        .frame(minHeight: NopeSize.pill)
        .nopeBackground(.backing, in: Capsule())
        .accessibilityElement(children: .combine)
    }
}

/// The words for the burst speeds in the Burst sheet (docs/design/BURST.md, 6;
/// docs/design/release-1.1-final.md, section 8). No rate is promised: Fast is "as fast as the
/// camera is ready", and Slow is "up to" its figure.
@MainActor
enum BurstSpeedText {
    /// The speed's name: "Fast" or "Slow".
    ///
    /// - Parameter speed: The speed.
    static func name(_ speed: BurstSpeed) -> Text {
        switch speed {
        case .fast:
            Text(String(localized: "Burst speed: Fast", defaultValue: "Fast", bundle: .module, comment: "Burst speed in the Burst sheet, opened from the Burst card or the selected Burst word: photos are taken as fast as the camera is ready."))
        case .slow:
            Text(String(localized: "Burst speed: Slow", defaultValue: "Slow", bundle: .module, comment: "Burst speed in the Burst sheet, opened from the Burst card or the selected Burst word: up to 2 photos a second."))
        }
    }

    /// The line under the speed's name in the Burst sheet.
    ///
    /// - Parameter speed: The speed.
    static func detail(_ speed: BurstSpeed) -> Text {
        switch speed {
        case .fast:
            Text("As fast as the camera is ready", bundle: .module, comment: "Detail of the Fast burst speed in the Burst sheet. It makes no claim about a rate.")
        case .slow:
            Text("Up to \(speed.maximumPhotosPerSecond ?? 2) photos a second", bundle: .module, comment: "Detail of the Slow burst speed in the Burst sheet. The number is the most photos a second, 2; \"up to\": it can be fewer.")
        }
    }
}
