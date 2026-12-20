import SwiftUI

/// The top bar's back button in Night Mode (items 30 and 35 of the 1.1 bug list).
///
/// Night Mode is one red multiply over the app's views (``NightModeStyle``). The system draws a
/// bar item's glass outside what that multiply reaches, so the system back button of every pushed
/// page stayed a gray disc with a light rim: 1448 to 1452 non-red pixels on the iPad Air 11-inch
/// (M4) Simulator and 1451 on the iPhone 18 Pro Simulator (iOS 27.2), and 1530 on an iPad Air
/// (5th generation). In Night Mode each pushed page hides the system back button and draws this
/// one: the chevron in ``NopeColor/night``, which is the same with or without the multiply, with
/// the bar's glass hidden and a 44 by 44 point target. Outside Night Mode nothing changes.
///
/// Hiding the system back button also turns off its swipe from the leading edge, so a drag that
/// starts within ``edgeWidth`` of the leading edge and travels ``swipeDistance`` toward the
/// trailing side goes back too, when it ends. VoiceOver's escape gesture (a two-finger Z) goes
/// back in either mode. There is no long-press menu of earlier pages in Night Mode.
struct NightBarBack: ViewModifier {
    /// How far from the page's leading edge a back swipe may start, in points.
    static let edgeWidth: CGFloat = 24

    /// How far a back swipe must travel toward the trailing side, in points.
    static let swipeDistance: CGFloat = 80

    /// The least travel before the drag is recognized, in points, so a tap or a scroll that
    /// starts at the edge isn't taken for a swipe.
    static let minimumDrag: CGFloat = 10

    /// Whether Night Mode is on.
    @Environment(\.isNightMode) private var isNightMode

    /// Goes back.
    @Environment(\.dismiss) private var dismiss

    /// The layout direction, for the edge a swipe back starts from.
    @Environment(\.layoutDirection) private var layoutDirection

    /// The page's width, in points, for the trailing edge in right-to-left layout.
    @State private var width: CGFloat = 0

    /// Creates the modifier.
    init() {}

    /// The page, with the night back button in Night Mode.
    ///
    /// - Parameter content: A pushed page.
    func body(content: Content) -> some View {
        content
            .navigationBarBackButtonHidden(isNightMode)
            .toolbar {
                if isNightMode {
                    // XCTest lists the bar's trailing items before this one, with this placement
                    // or `.navigation` (measured, iPhone 18 Pro Simulator, iOS 27.2); its place
                    // on screen is the system back button's.
                    ToolbarItem(placement: .topBarLeading) {
                        NightBackButton { dismiss() }
                    }
                    .sharedBackgroundVisibility(.hidden)
                }
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            .simultaneousGesture(
                DragGesture(minimumDistance: Self.minimumDrag).onEnded { drag in
                    let isBack = Self.isBackSwipe(
                        start: drag.startLocation, translation: drag.translation, width: width,
                        isRightToLeft: layoutDirection == .rightToLeft)
                    if isBack { dismiss() }
                },
                including: isNightMode ? .all : .subviews)
            // Always attached, so the page keeps one identity when Night Mode is switched while
            // it shows (Siri, Shortcuts, the Night Mode control): a conditional around the page
            // would rebuild it and drop what it holds, such as a name being typed. Outside Night
            // Mode it does what the system back button's escape does: goes back one page.
            .accessibilityAction(.escape) { dismiss() }
    }

    /// Whether a drag on the page is a swipe back: it starts within ``edgeWidth`` of the leading
    /// edge and travels at least ``swipeDistance`` toward the trailing side, more across than
    /// down. The drag is given from the left edge in either layout direction, so in right to left
    /// the leading edge is the right one and the swipe moves left
    /// (`testNightBarsRightToLeftAndLargestText` swipes from the right edge).
    ///
    /// - Parameters:
    ///   - start: Where the drag started, from the page's left edge (points).
    ///   - translation: How far it moved, positive to the right (points).
    ///   - width: The page's width (points).
    ///   - isRightToLeft: Whether the layout is right to left.
    /// - Returns: Whether the drag goes back.
    static func isBackSwipe(start: CGPoint, translation: CGSize, width: CGFloat, isRightToLeft: Bool) -> Bool {
        let fromLeading = isRightToLeft ? width - start.x : start.x
        let towardTrailing = isRightToLeft ? -translation.width : translation.width
        return fromLeading <= edgeWidth && towardTrailing >= swipeDistance && abs(translation.height) < towardTrailing
    }
}

/// The night back button: `chevron.backward` in the night red, named "Back", with a 44 by 44
/// point target. Its identifier is the system back button's, `BackButton`, so the UI tests find
/// either. Command-[ on a hardware keyboard goes back too, as Back does in Safari and the Finder.
struct NightBackButton: View {
    /// Goes back.
    let action: () -> Void

    /// Creates the button.
    ///
    /// - Parameter action: Goes back.
    init(action: @escaping () -> Void) {
        self.action = action
    }

    /// The button.
    var body: some View {
        Button(action: action) {
            Label {
                Text(NightBarText.back)
            } icon: {
                Image(systemName: "chevron.backward")
                    .fontWeight(.semibold)
            }
            .labelStyle(.iconOnly)
            .foregroundStyle(NopeColor.night)
            .nopeHitTarget()
        }
        .buttonStyle(.plain)
        .tint(NopeColor.night)
        .keyboardShortcut("[", modifiers: .command)
        .accessibilityShowsLargeContentViewer()
        .accessibilityIdentifier("BackButton")
    }
}

/// A bar button's mark in Night Mode, where its glass is hidden: the night red, in the icon only,
/// with a 44 by 44 point target, as ``NightBackButton``. Outside Night Mode the mark is left to
/// the system.
///
/// On a device the system draws a default-style bar button's mark outside Night Mode's multiply
/// and takes only the button's own tint, so the button must also carry `.tint(NopeColor.night)`
/// in Night Mode: with this modifier alone the Quick Start guide's close X was white on an iPad
/// Air (5th generation).
struct NightBarMark: ViewModifier {
    /// Whether Night Mode is on.
    let isOn: Bool

    /// Creates the modifier.
    ///
    /// - Parameter isOn: Whether Night Mode is on.
    init(isOn: Bool) {
        self.isOn = isOn
    }

    /// The mark.
    ///
    /// - Parameter content: The button's label.
    func body(content: Content) -> some View {
        if isOn {
            content
                .labelStyle(.iconOnly)
                .foregroundStyle(NopeColor.night)
                .tint(NopeColor.night)
                .nopeHitTarget()
        } else {
            content
        }
    }
}

/// The night bar's text.
enum NightBarText {
    /// "Back".
    static let back = LocalizedStringResource(
        "Navigation: Back", defaultValue: "Back", bundle: SettingsText.bundle,
        comment: "VoiceOver and Voice Control name of the back button at the leading end of the top bar in Night Mode: returns to the page before.")
}

extension View {
    /// In Night Mode, replaces the system back button of a pushed page with the night one
    /// (``NightBarBack``). Put it on every page pushed on a navigation stack, before the page's
    /// other bar items; outside Night Mode it changes nothing.
    func nightBarBack() -> some View {
        modifier(NightBarBack())
    }
}
