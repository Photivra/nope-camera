import NopeUI
import SwiftUI
import UIKit

/// Sets the appearance the camera screen asks for (`EnvironmentValues.windowAppearance`) on its
/// window and window scene: dark, whatever the device's light or dark setting, or light for a
/// theme with dark text on a light background.
///
/// The window's style (`overrideUserInterfaceStyle`) covers the camera screen and what it
/// presents. The scene's (`traitOverrides`) matches it, so sheets sit in a scene of their own
/// appearance: in a light scene the accessibility audit measured the camera sheets' navigation
/// titles against a light background.
struct SetsWindowAppearance: ViewModifier {
    /// The appearance the camera screen asked for. Dark until it asks, as the camera starts dark.
    @State private var scheme = ColorScheme.dark

    /// The content, with the window action in its environment.
    ///
    /// - Parameter content: The content.
    func body(content: Content) -> some View {
        content
            .environment(\.windowAppearance, WindowAppearanceAction { scheme = $0 })
            .background {
                WindowAppearanceBridge(scheme: scheme)
                    .frame(width: 0, height: 0)
                    .accessibilityHidden(true)
            }
    }
}

/// A zero-size view that sets its window's and window scene's appearance.
private struct WindowAppearanceBridge: UIViewRepresentable {
    /// The appearance.
    let scheme: ColorScheme

    /// Makes the bridging view.
    ///
    /// - Parameter context: The representable's context.
    /// - Returns: The view.
    func makeUIView(context: Context) -> WindowAppearanceView {
        WindowAppearanceView()
    }

    /// Updates the appearance.
    ///
    /// - Parameters:
    ///   - view: The view.
    ///   - context: The representable's context.
    func updateUIView(_ view: WindowAppearanceView, context: Context) {
        view.style = scheme == .light ? .light : .dark
    }
}

/// Sets its window's and window scene's interface styles.
///
/// No UIKit trait changes while SwiftUI updates its views: the style is applied on the next turn
/// of the main actor (`scheduleApply()`). Applied inside `updateUIView`, it made SwiftUI warn
/// "Modifying state during view update" on every Settings screen in the UI tests.
final class WindowAppearanceView: UIView {
    /// The style for the window and its scene.
    var style = UIUserInterfaceStyle.dark {
        didSet { if style != oldValue { scheduleApply() } }
    }

    /// Whether the style is to be applied on the next turn of the main actor.
    private var isApplyScheduled = false

    /// Creates the view.
    init() {
        super.init(frame: .zero)
        isUserInteractionEnabled = false
    }

    /// Not used: the view is made in code.
    ///
    /// - Parameter coder: Unused.
    required init?(coder: NSCoder) {
        nil
    }

    /// Sets the new window's style.
    override func didMoveToWindow() {
        super.didMoveToWindow()
        scheduleApply()
    }

    /// Applies the style on the next turn of the main actor, once however often it is asked.
    private func scheduleApply() {
        guard !isApplyScheduled else { return }
        isApplyScheduled = true
        Task { @MainActor [weak self] in
            guard let self else { return }
            isApplyScheduled = false
            applyStyle()
        }
    }

    /// Sets the window's interface style and the scene's override, where they differ.
    private func applyStyle() {
        guard let window else { return }
        if window.overrideUserInterfaceStyle != style {
            window.overrideUserInterfaceStyle = style
        }
        guard let scene = window.windowScene else { return }
        let isOverridden = scene.traitOverrides.contains(UITraitUserInterfaceStyle.self)
        if !isOverridden || scene.traitOverrides.userInterfaceStyle != style {
            scene.traitOverrides.userInterfaceStyle = style
        }
    }
}
