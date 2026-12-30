import NopeCore
import SwiftUI

extension EnvironmentValues {
    /// Whether the screens draw the privacy cover as if the scene were not active, while it is.
    /// The UI tests set it (Debug builds only, the app's `SimulatedSceneInactive`), because the
    /// app's elements can't be queried or captured while the scene really isn't active. It
    /// simulates the condition only: the cover is drawn by the same rule and the same view.
    @Entry public var simulatesInactiveScene = false
}

/// The privacy cover (issue #136; `docs/design/release-1.1.md`, section 10): the app's black with
/// the launch screen's mark in the middle, drawn over a screen that can show a photo while the
/// scene is not active, so the app switcher's snapshot shows what a start shows and no photo, live
/// picture or photo detail.
///
/// Privacy: it is what keeps photos out of the system's snapshot (AGENTS.md, "Photos never
/// linger"; `docs/SECURITY_AUDIT.md`, check 11).
///
/// - **The look:** ``NopeColor/privacyCover`` (black) with ``StartMark`` at ``NopeSize/startMark``,
///   centered in the space it covers, which for a full-screen screen is the window, as the launch
///   screen draws it (`docs/design/LAUNCH-SCREEN.md`, 5). No text, so no text size applies. The
///   cover is black in every Appearance theme (section 10.2); only the mark's period takes the
///   theme's color (``NopeColor/coverMarkPeriod(drawing:)``).
/// - **Night Mode:** drawn through ``NightModeStyle``, so the black stays black and the mark is the
///   night red; no other color is drawn.
/// - **Assistive technologies:** hidden, and it announces nothing (decision 46). The elements under
///   it keep their place, so VoiceOver focus is where it was when the app is active again.
/// - **Touches:** it takes them, so nothing under it can be reached while it shows.
/// - **Smart Invert:** not inverted, as the launch screen isn't.
struct PrivacyCover: View {
    /// Whether night mode is on: the mark is drawn in the night red.
    let isNightMode: Bool

    /// Creates the cover.
    ///
    /// - Parameter isNightMode: Whether night mode is on.
    init(isNightMode: Bool) {
        self.isNightMode = isNightMode
    }

    /// The black and the mark, over the whole area, safe areas included.
    var body: some View {
        ZStack {
            NopeColor.privacyCover
            StartMark(on: .cover)
                .frame(width: NopeSize.startMark, height: NopeSize.startMark)
        }
        .ignoresSafeArea()
        .contentShape(Rectangle())
        .nightModeStyle(isNightMode)
        .accessibilityIgnoresInvertColors()
        .accessibilityHidden(true)
    }
}

/// Draws `PrivacyCover` over its content whenever `PrivacyCoverRule` says the screen is
/// covered: while the scene is not active (``SwiftUICore/EnvironmentValues/sceneActivity``, the
/// system's scene phase in the app; never in the Lock Screen camera, issue #136), or
/// while the UI tests simulate that (``SwiftUICore/EnvironmentValues/simulatesInactiveScene``).
///
/// The cover appears and goes with no animation, whatever animation is running around it, so
/// nothing of the screen shows through a fade (section 10.2); Reduce Motion changes nothing.
struct PrivacyCoverModifier: ViewModifier {
    /// The screen the content is.
    let screen: PrivacyCoverRule.Screen

    /// Whether night mode is on.
    let isNightMode: Bool

    /// The scene's state.
    @Environment(\.sceneActivity) private var sceneActivity

    /// Whether the UI tests simulate a scene that isn't active.
    @Environment(\.simulatesInactiveScene) private var simulatesInactiveScene

    /// Where the scene's activity comes from, so a simulated inactive scene reads as the host
    /// would: the Lock Screen camera stays active.
    @Environment(\.sceneActivitySource) private var sceneActivitySource

    /// Creates the modifier.
    ///
    /// - Parameters:
    ///   - screen: The screen the content is.
    ///   - isNightMode: Whether night mode is on.
    init(screen: PrivacyCoverRule.Screen, isNightMode: Bool) {
        self.screen = screen
        self.isNightMode = isNightMode
    }

    /// The scene's state for the rule.
    private var phase: PrivacyCoverRule.ScenePhase {
        if simulatesInactiveScene { return sceneActivitySource.phase(reported: .inactive) }
        return sceneActivity
    }

    /// The content, with the cover over it while the rule says so.
    ///
    /// - Parameter content: The screen.
    func body(content: Content) -> some View {
        content
            .overlay {
                if PrivacyCoverRule.showsCover(on: screen, phase: phase) {
                    PrivacyCover(isNightMode: isNightMode)
                }
            }
            // No animation when the cover comes or goes, whatever animation is running around
            // it: a fade would show the screen through the cover in the system's snapshot, and
            // would leave the photo visible for a moment as the app leaves (release-1.1.md, 10.2
            // and 10.3).
            .transaction(value: phase) { transaction in
                transaction.animation = nil
                transaction.disablesAnimations = true
            }
    }

    /// The rule's scene state for SwiftUI's.
    ///
    /// Not isolated to the main actor: it only maps one value to another, and
    /// ``SwiftUICore/EnvironmentValues/sceneActivity`` calls it outside the main actor.
    ///
    /// - Parameter phase: SwiftUI's scene phase.
    /// - Returns: The same state; a phase a later SDK adds counts as not active, so the cover
    ///   fails closed.
    nonisolated static func phase(of phase: ScenePhase) -> PrivacyCoverRule.ScenePhase {
        switch phase {
        case .active: .active
        case .background: .background
        default: .inactive
        }
    }
}

extension View {
    /// Covers the view with ``PrivacyCover`` while the scene is not active, if the screen can show
    /// a photo (``PrivacyCoverModifier``).
    ///
    /// - Parameters:
    ///   - screen: The screen the view is.
    ///   - isNightMode: Whether night mode is on, so the mark is red.
    func privacyCover(_ screen: PrivacyCoverRule.Screen, isNightMode: Bool) -> some View {
        modifier(PrivacyCoverModifier(screen: screen, isNightMode: isNightMode))
    }
}
