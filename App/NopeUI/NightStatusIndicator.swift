import NopeCore
import SwiftUI

/// Applies `SystemBarsRule` to a screen: hides the status bar and asks the Home indicator to
/// hide as the rule says, keeps the top inset the screen had with the bar so nothing moves, and
/// draws Night Mode's own time and battery (``NightStatusIndicator``) in the band the bar leaves
/// (issues #175, #176; `docs/design/release-1.1.md`, sections 30.2 and 31).
///
/// Apply it inside ``NightModeStyle``, so the indicator is drawn in the night red. The camera
/// screen applies it with `SystemBarsRule.Screen.camera`; the Last Photo viewer applies it with
/// `SystemBarsRule.Screen.viewer`.
///
/// - The Home indicator is only asked to hide (`persistentSystemOverlays(.hidden)`): iOS fades it
///   after the last touch, and the system's edge gestures are never deferred.
/// - The status bar hides only once the top inset it takes is known for the window
///   (`KeptTopInset.knowsInsetWithStatusBar`), so on a device whose safe area shrinks when the
///   bar hides, the first layout of Start in Clean View and the first after a turn in clean view
///   keep the bar for the one layout that measures it.
/// - Night Mode never shows the bar to measure it, so no pixel that isn't red appears: after a
///   turn or a resize to a window size not measured yet it borrows the inset measured with the
///   bar in a window of the same height class (`KeptTopInset.insetWithStatusBar(borrowing:)`).
///   The first layout after the app starts still measures it, as the launch screen shows the
///   system's bar.
/// - A sheet over the screen doesn't set the bars itself; on iPhone the system keeps the
///   screen's choice while a sheet is over it (`SystemBarsUITests`).
struct SystemBarsModifier: ViewModifier {
    /// What the screen does with the bars.
    let bars: SystemBarsRule.Bars

    /// The battery for the night status, or `nil` when unknown.
    let battery: BatteryReading?

    /// Creates the modifier.
    ///
    /// - Parameters:
    ///   - bars: What the screen does with the bars.
    ///   - battery: The battery for the night status, or `nil` when unknown.
    init(bars: SystemBarsRule.Bars, battery: BatteryReading?) {
        self.bars = bars
        self.battery = battery
    }

    /// The top inset kept while the status bar is hidden. A screen starts with the insets the
    /// screens before it measured with the bar to borrow (``MeasuredStatusBarInsets``).
    @State private var keptTopInset = KeptTopInset(borrowableInsets: MeasuredStatusBarInsets.last)

    /// The leading inset kept while the status bar is hidden: the same rule as the top inset's,
    /// for a window whose status bar stands beside the content. On the iPhone Duo's inner display
    /// held like a book the clock's strip is a side inset, measured at 84 points in the
    /// Simulator, and iOS frees it when the bar hides: the picture grew and the shutter moved.
    /// Never borrowed: a window not measured with the bar keeps the inset it has.
    @State private var keptLeadingInset = KeptTopInset()

    /// The trailing inset kept while the status bar is hidden (``keptLeadingInset``).
    @State private var keptTrailingInset = KeptTopInset()

    /// The horizontal size class, to tell a phone's window from an iPad's for the night status.
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    /// The vertical size class, as above.
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    /// Whether popovers are offered, which the app sets on iPad only: here it stands for iPad, so
    /// that ``hasNoTopBar(windowSize:isCompactHeight:isPhone:topInset:sideInset:)`` can tell a phone's window that is
    /// wider than tall from an iPad's.
    @Environment(\.offersPopovers) private var offersPopovers

    /// The screen with the bars applied.
    ///
    /// - Parameter content: The screen.
    func body(content: Content) -> some View {
        content
            .environment(
                \.keptBarInsets,
                EdgeInsets(
                    top: CGFloat(keptTopInset.keptInset(borrowing: borrowsInset)), leading: CGFloat(keptLeadingInset.keptInset),
                    bottom: 0, trailing: CGFloat(keptTrailingInset.keptInset)))
            // The kept inset: what the hidden bar took from the safe area, given back.
            .safeAreaPadding(.top, CGFloat(keptTopInset.extraInset(borrowing: borrowsInset)))
            .safeAreaPadding(.leading, CGFloat(keptLeadingInset.extraInset))
            .safeAreaPadding(.trailing, CGFloat(keptTrailingInset.extraInset))
            .overlay(alignment: .top) {
                // Only once the bar is hidden, so the time is never shown twice: while the bar
                // stays for the layout that measures its inset, the band is still the system's.
                if showsNightStatus {
                    NightStatusIndicator(
                        battery: battery, bandHeight: CGFloat(keptTopInset.keptInset(borrowing: borrowsInset)), isPhone: isPhoneWindow)
                        .ignoresSafeArea(edges: .top)
                        .transition(.opacity)
                }
            }
            .animation(NopeMotion.fade, value: showsNightStatus)
            .statusBarHidden(hidesStatusBar)
            .persistentSystemOverlays(bars.hidesHomeIndicator ? .hidden : .automatic)
            // Measured outside the kept inset's padding: the window's own safe area.
            .onGeometryChange(for: WindowInsets.self) { proxy in
                WindowInsets(
                    size: KeptTopInset.Size(
                        width: Double(proxy.size.width + proxy.safeAreaInsets.leading + proxy.safeAreaInsets.trailing),
                        height: Double(proxy.size.height + proxy.safeAreaInsets.top + proxy.safeAreaInsets.bottom)),
                    top: Double(proxy.safeAreaInsets.top),
                    leading: Double(proxy.safeAreaInsets.leading),
                    trailing: Double(proxy.safeAreaInsets.trailing))
            } action: { measured in
                // Before the top inset's update, so that all three read the same state of the bar.
                keptLeadingInset.update(
                    windowSize: measured.size, inset: measured.leading, isStatusBarHidden: hidesStatusBar)
                keptTrailingInset.update(
                    windowSize: measured.size, inset: measured.trailing, isStatusBarHidden: hidesStatusBar)
                keptTopInset.update(
                    windowSize: measured.size, inset: measured.top, isStatusBarHidden: hidesStatusBar,
                    isCompactHeight: Self.hasNoTopBar(
                        windowSize: measured.size, isCompactHeight: verticalSizeClass == .compact,
                        isPhone: !offersPopovers,
                        topInset: measured.top,
                        // Also the kept ones: iOS frees the clock's strip once the bar is hidden.
                        sideInset: max(
                            measured.leading, measured.trailing, keptLeadingInset.keptInset, keptTrailingInset.keptInset)))
                MeasuredStatusBarInsets.last = keptTopInset.borrowableInsets
            }
    }

    /// Whether the system shows no status bar above the content in a window, so there is no inset
    /// of the bar's to keep: a vertically compact window (an iPhone held sideways), and a phone's
    /// window wider than tall, such as the iPhone Duo's inner display held like a book, where the
    /// system puts the time and battery beside the content (iOS 27.2 Simulator: a top inset of 0
    /// and a trailing one of 84 points). Without this, the 82 points of the upright window,
    /// measured once more while it turns, were kept above the content after the turn.
    ///
    /// The closed iPhone Duo is taller than wide and has the time and battery beside the content too
    /// (a top inset of 0 and a trailing one of 84 points). Its top inset of zero is therefore no
    /// measurement still to come: waiting for one, the app never hid the bar, and the white time
    /// stayed beside clean view and Night Mode.
    ///
    /// - Parameters:
    ///   - windowSize: The window's size, in points.
    ///   - isCompactHeight: Whether the window is vertically compact.
    ///   - isPhone: Whether the device is an iPhone.
    ///   - topInset: The safe area's top inset, in points.
    ///   - sideInset: The larger of its leading and trailing insets with the status bar, in points.
    /// - Returns: `true` when no status bar is above the content.
    static func hasNoTopBar(
        windowSize: KeptTopInset.Size, isCompactHeight: Bool, isPhone: Bool, topInset: Double, sideInset: Double
    ) -> Bool {
        isCompactHeight || (isPhone && (windowSize.width > windowSize.height || (topInset <= 0 && sideInset > 0)))
    }

    /// Whether the status bar is hidden now: the rule hides it and its inset is known, or, in
    /// Night Mode, borrowed.
    private var hidesStatusBar: Bool {
        keptTopInset.hidesStatusBar(bars)
    }

    /// Whether a window size not measured yet borrows the inset of another of the same height
    /// class instead of showing the bar to measure it (``KeptTopInset/borrows(for:)``).
    private var borrowsInset: Bool {
        KeptTopInset.borrows(for: bars)
    }

    /// Whether Night Mode's time and battery are drawn now
    /// (``showsNightStatus(_:isStatusBarHidden:bandHeight:)``).
    private var showsNightStatus: Bool {
        Self.showsNightStatus(
            bars, isStatusBarHidden: hidesStatusBar, bandHeight: keptTopInset.keptInset(borrowing: borrowsInset))
    }

    /// Whether Night Mode's time and battery are drawn: the rule draws them, the status bar is
    /// hidden, and there is a band above the content to draw them in. A window with no band, such
    /// as the iPhone Duo's inner display held like a book, has no room for them: half of the time
    /// was drawn past the window's top edge. Not drawn, they are no VoiceOver element either.
    ///
    /// - Parameters:
    ///   - bars: What the screen does with the bars.
    ///   - isStatusBarHidden: Whether the status bar is hidden now.
    ///   - bandHeight: The height of the band above the content, in points
    ///     (`KeptTopInset.keptInset(borrowing:)`).
    /// - Returns: `true` when they are drawn.
    static func showsNightStatus(_ bars: SystemBarsRule.Bars, isStatusBarHidden: Bool, bandHeight: Double) -> Bool {
        bars.showsNightStatus && isStatusBarHidden && bandHeight > 0
    }

    /// Whether the window is a phone's rather than a full-size iPad window, for where the night
    /// status sits (``NightStatus/placement(topInset:isPhone:)``).
    private var isPhoneWindow: Bool {
        !CameraLayout.isRegularSize(horizontal: horizontalSizeClass, vertical: verticalSizeClass)
    }
}

/// The top insets the app's screens last measured with the status bar showing, for each height
/// class (``KeptTopInset/borrowableInsets``). Each screen keeps its own ``KeptTopInset``, so a
/// screen opened in Night Mode (the Last Photo viewer over the camera) would start with nothing
/// to borrow and show the system's bar for the one layout that measures it; it starts with these
/// instead. Kept only while the app runs.
@MainActor
private enum MeasuredStatusBarInsets {
    /// The insets, in points, by height class (`true`: vertically compact).
    static var last: [Bool: Double] = [:]
}

/// A window's size and the top inset of its safe area, measured by ``SystemBarsModifier``.
private struct WindowInsets: Equatable {
    /// The window's size, safe area included.
    let size: KeptTopInset.Size

    /// The safe area's top inset, in points.
    let top: Double

    /// The safe area's leading inset, in points.
    let leading: Double

    /// The safe area's trailing inset, in points.
    let trailing: Double
}

extension View {
    /// Applies `SystemBarsRule` to the screen (`SystemBarsModifier`).
    ///
    /// - Parameters:
    ///   - bars: What the screen does with the bars, from `SystemBarsRule.bars(on:isCleanView:isNightMode:)`.
    ///   - battery: The battery for Night Mode's indicator, or `nil` when unknown.
    func systemBars(_ bars: SystemBarsRule.Bars, battery: BatteryReading?) -> some View {
        modifier(SystemBarsModifier(bars: bars, battery: battery))
    }
}

extension EnvironmentValues {
    /// A fixed moment for the Night Mode indicator to show in place of the clock, or `nil` for
    /// the clock. Only the app's Debug builds set it, for the UI tests (`-NopeSimulatedClock`), so
    /// the indicator's label and its screenshot don't change with the minute.
    @Entry public var nightStatusDate: Date?
}

/// Night Mode's own time and battery, drawn in red in the band the hidden status bar leaves
/// (issue #176; `docs/design/release-1.1.md`, section 31; figure `release-1.1/night-status.html`).
///
/// The time is at the leading side and the battery at the trailing side, where the system showed
/// them: on a phone with a Dynamic Island or a notch each part is centered in the outer third of
/// its side, otherwise each is 16 points from its edge (`NightStatus.placement(topInset:isPhone:)`).
/// Right to left the two sides swap, as in the system's bar. The parts are vertically centered in
/// the band, never cover the picture, a warning or a control, and never wrap: a part that would be
/// wider than its share or taller than the band is scaled down to fit.
///
/// It draws in the foreground style night mode sets (white, shown as the night red by
/// ``NightModeStyle``), so nothing in it can be another color, whatever theme is chosen.
///
/// VoiceOver reads one static element (string 175), with no value, hint or action, and isn't told
/// when the minute changes. At the accessibility text sizes a touch and hold shows the same words
/// in the Large Content Viewer.
///
/// The time is drawn by `TimelineView(.everyMinute)` only while the indicator is on screen, and
/// drawn again when the system's clock, time zone or 12- or 24-hour setting changes; the battery
/// is the reading the camera already keeps (`DeviceStatus`), refreshed on the system's change
/// notifications. Nothing polls (AGENTS.md, "Battery").
struct NightStatusIndicator: View {
    /// The battery as the device reports it, or `nil` when unknown.
    let battery: BatteryReading?

    /// The band's height: the window's kept top inset (`KeptTopInset`), in points.
    let bandHeight: CGFloat

    /// Whether the window is a phone's, for the placement.
    let isPhone: Bool

    /// Creates the indicator.
    ///
    /// - Parameters:
    ///   - battery: The battery as the device reports it, or `nil` when unknown.
    ///   - bandHeight: The band's height, in points.
    ///   - isPhone: Whether the window is a phone's.
    init(battery: BatteryReading?, bandHeight: CGFloat, isPhone: Bool) {
        self.battery = battery
        self.bandHeight = bandHeight
        self.isPhone = isPhone
    }

    /// A fixed moment from the Debug builds' UI tests, or `nil` for the clock.
    @Environment(\.nightStatusDate) private var fixedDate

    /// The locale for the time, which carries the person's 12- or 24-hour setting.
    @Environment(\.locale) private var locale

    /// The time zone for the time.
    @Environment(\.timeZone) private var timeZone

    /// Counts the system's clock, time zone and locale changes, so the time is drawn again at once.
    @State private var clockChanges = 0

    /// The indicator.
    var body: some View {
        Group {
            if let fixedDate {
                content(at: fixedDate)
            } else {
                TimelineView(.everyMinute) { context in content(at: context.date) }
                    .id(clockChanges)
            }
        }
        .frame(height: bandHeight)
        .frame(maxWidth: .infinity)
        .task { await countChanges(of: .NSSystemClockDidChange) }
        .task { await countChanges(of: .NSSystemTimeZoneDidChange) }
        .task { await countChanges(of: NSLocale.currentLocaleDidChangeNotification) }
    }

    /// The two parts for a moment, placed across the band, as one accessibility element.
    ///
    /// - Parameter date: The moment to show.
    private func content(at date: Date) -> some View {
        let status = NightStatus(date: date, battery: battery, locale: locale, timeZone: timeZone)
        let label = Self.label(for: status)
        return NightStatusParts(status: status, bandHeight: bandHeight, placement: placement)
            // The element is the whole band, not the union of the drawn parts.
            .contentShape(.accessibility, Rectangle())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label)
            .accessibilityIdentifier("NightStatus")
            // Asked to come first in VoiceOver's order on the camera (design 31; read with
            // VoiceOver in device check 32).
            .accessibilitySortPriority(1)
            .accessibilityShowsLargeContentViewer { Text(label) }
    }

    /// Where the parts sit for this band and window.
    private var placement: NightStatus.Placement {
        NightStatus.placement(topInset: bandHeight, isPhone: isPhone)
    }

    /// The VoiceOver label (string 175): the time with the battery and whether it is charging,
    /// or the time alone while the level is unknown.
    ///
    /// - Parameter status: What the indicator shows.
    static func label(for status: NightStatus) -> String {
        switch status.spoken {
        case .time(let time):
            time
        case .battery(let time, let percent):
            String(
                localized: "\(time), battery \(percent) percent", bundle: .module,
                comment: "Night Mode indicator, VoiceOver: the time, then the battery level in percent. Replaces the status bar, which Night Mode hides.")
        case .charging(let time, let percent):
            String(
                localized: "\(time), battery \(percent) percent, charging", bundle: .module,
                comment: "Night Mode indicator, VoiceOver: the time, the battery level in percent, and that the device is plugged in. Replaces the status bar, which Night Mode hides.")
        }
    }

    /// Adds one to ``clockChanges`` each time the notification is posted, while on screen.
    ///
    /// - Parameter name: A clock, time zone or locale change notification.
    private func countChanges(of name: Notification.Name) async {
        for await _ in NotificationCenter.default.notifications(named: name) {
            clockChanges += 1
        }
    }
}

/// The time and the battery, placed across the band.
private struct NightStatusParts: View {
    /// What to show.
    let status: NightStatus

    /// The band's height, in points.
    let bandHeight: CGFloat

    /// Where the parts sit.
    let placement: NightStatus.Placement

    /// The parts.
    var body: some View {
        GeometryReader { proxy in
            let share = max(placement == .outerThirds ? proxy.size.width / 3 : (proxy.size.width - 2 * NopeSpace.m) / 2, 0)
            HStack(spacing: 0) {
                Text(status.time)
                    .modifier(FitsTheBand())
                    .frame(maxWidth: share, maxHeight: bandHeight)
                    .frame(width: share, alignment: placement == .outerThirds ? .center : .leading)
                Spacer(minLength: 0)
                if let percent = status.batteryPercent {
                    NightBattery(percent: percent, isCharging: status.isCharging, bandHeight: bandHeight)
                        .frame(maxWidth: share, maxHeight: bandHeight)
                        .frame(width: share, alignment: placement == .outerThirds ? .center : .trailing)
                }
            }
            .padding(.horizontal, placement == .margins ? NopeSpace.m : 0)
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .font(.caption.weight(.semibold).monospacedDigit())
    }
}

/// Text that follows Dynamic Type on one line and is made smaller rather than wrapped or cut when
/// it doesn't fit its part of the band: the band's height is the system's and doesn't grow, and at
/// the accessibility sizes the Large Content Viewer shows it larger.
private struct FitsTheBand: ViewModifier {
    /// The smallest the text is drawn, as a share of its size.
    static let minimumScale = 0.25

    /// The text, fitted.
    ///
    /// - Parameter content: The text.
    func body(content: Content) -> some View {
        content
            .lineLimit(1)
            .minimumScaleFactor(Self.minimumScale)
            .accessibilityHidden(true)
    }
}

/// The battery part: the percentage, a bolt while plugged in, and an outline filled to the level
/// (the design's section 31, "The battery outline").
private struct NightBattery: View {
    /// The level shown, in percent.
    let percent: Int

    /// Whether the device is plugged in.
    let isCharging: Bool

    /// The band's height, which the symbols never pass.
    let bandHeight: CGFloat

    /// The outline's width without its cap: 24 points at the default text size.
    @ScaledMetric(relativeTo: .caption) private var outlineWidth: CGFloat = 24

    /// The outline's height: 12 points at the default text size.
    @ScaledMetric(relativeTo: .caption) private var outlineHeight: CGFloat = 12

    /// The bolt's height: 11 points at the default text size, about the caption's capitals.
    @ScaledMetric(relativeTo: .caption) private var boltHeight: CGFloat = 11

    /// The part.
    var body: some View {
        // The symbols grow with the text up to what the band holds (half its height for the
        // outline, which is twice as wide as tall), so they never leave it.
        let scale = min(1, bandHeight / 2 / outlineHeight)
        HStack(spacing: NopeSpace.xxs) {
            Text(percent, format: .percent)
                .modifier(FitsTheBand())
                .layoutPriority(1)
            if isCharging {
                Image(systemName: "bolt.fill")
                    .resizable()
                    .scaledToFit()
                    .frame(height: boltHeight * scale)
            }
            BatteryOutline(percent: percent, scale: outlineHeight / 12 * scale)
                .frame(width: (outlineWidth + outlineHeight / 6) * scale, height: outlineHeight * scale)
        }
    }
}

/// The battery outline: 24 by 12 points with a 3.5-point corner and a 1-point line, a 2 by 4 point
/// cap on its end, and an inner bar inset 2 points whose width is the level's share of the inside,
/// never under 2 points while the level is above 0 (``NightStatus/barWidth(percent:insideWidth:minimumWidth:)``).
/// Every measure is multiplied by the scale, so it grows and shrinks with the text.
private struct BatteryOutline: View {
    /// The level shown, in percent.
    let percent: Int

    /// The scale of every measure: 1 at the default text size.
    let scale: CGFloat

    /// The outline.
    var body: some View {
        let inset = 2 * scale
        let line = max(1 * scale, 1)
        let capWidth = 2 * scale
        HStack(spacing: 0) {
            GeometryReader { proxy in
                let inside = max(proxy.size.width - 2 * inset, 0)
                let bar = NightStatus.barWidth(percent: percent, insideWidth: Double(inside), minimumWidth: NightStatus.minimumBarWidth * Double(scale))
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 3.5 * scale)
                        .strokeBorder(.foreground, lineWidth: line)
                    RoundedRectangle(cornerRadius: max(1.5 * scale, 0))
                        .fill(.foreground)
                        .frame(width: CGFloat(bar), height: max(proxy.size.height - 2 * inset, 0))
                        .padding(.leading, inset)
                }
            }
            Rectangle()
                .fill(.foreground)
                .frame(width: capWidth, height: 4 * scale)
        }
        .accessibilityHidden(true)
    }
}
