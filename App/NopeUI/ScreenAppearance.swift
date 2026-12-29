import SwiftUI

/// The appearance of every screen of the app: dark, whatever the device's light or dark setting
/// (the maintainer's decision of 2026-12-29; before 1.3.0, Settings and the other screens that
/// aren't the camera followed the setting).
///
/// A camera is used in every light, and a dark frame doesn't change how a scene looks; the screens
/// opened from it are dark too, so none of them glares after the camera. Night mode is red on
/// black everywhere: its style is drawn on the dark appearance.
///
/// A theme other than Standard (issue #138) sets the appearance of every screen: light when its
/// text color is the darker of the two, so the system's sheets, menus and keyboard suit its
/// background (`NopeTheme.prefersLightAppearance`).
enum ScreenAppearance {
    /// The color scheme every screen asks for.
    ///
    /// - Parameters:
    ///   - isNightMode: Whether night mode is on: always dark.
    ///   - theme: The theme drawn outside night mode.
    /// - Returns: `ColorScheme.light` for a theme whose text is the darker of its colors, outside
    ///   night mode; otherwise `ColorScheme.dark`.
    static func colorScheme(isNightMode: Bool, theme: NopeTheme) -> ColorScheme {
        !isNightMode && theme.prefersLightAppearance ? .light : .dark
    }
}

/// Gives the window the app's appearance: through the app's
/// ``SwiftUICore/EnvironmentValues/windowAppearance`` when it sets one, otherwise with
/// `preferredColorScheme(_:)`.
struct WindowAppearanceModifier: ViewModifier {
    /// Whether night mode is on.
    let isNightMode: Bool

    /// Sets the window's appearance, from the app, or `nil`.
    @Environment(\.windowAppearance) private var windowAppearance

    /// Creates the modifier.
    ///
    /// - Parameter isNightMode: Whether night mode is on.
    init(isNightMode: Bool) {
        self.isNightMode = isNightMode
    }

    /// The content, with the window's appearance set.
    ///
    /// - Parameter content: The content.
    func body(content: Content) -> some View {
        let scheme = ScreenAppearance.colorScheme(isNightMode: isNightMode, theme: NopeThemeState.drawn.theme)
        if let windowAppearance {
            content.onChange(of: scheme, initial: true) { _, scheme in windowAppearance(scheme) }
        } else {
            content.preferredColorScheme(scheme)
        }
    }
}

/// Sets the appearance of the window the camera screen is in. Call it like a function with the
/// color scheme: dark, or light for a theme with dark text on a light background.
public struct WindowAppearanceAction: Sendable {
    /// Sets the scheme.
    private let handler: @MainActor @Sendable (ColorScheme) -> Void

    /// Creates an action.
    ///
    /// - Parameter handler: Sets the window's appearance, on the main actor.
    public init(_ handler: @escaping @MainActor @Sendable (ColorScheme) -> Void) {
        self.handler = handler
    }

    /// Sets the window's appearance.
    ///
    /// - Parameter scheme: The color scheme.
    @MainActor public func callAsFunction(_ scheme: ColorScheme) {
        handler(scheme)
    }
}

extension View {
    /// Asks the nearest sheet or popover for the app's appearance (``ScreenAppearance``): dark, or
    /// the theme's.
    ///
    /// - Parameter isNightMode: Whether night mode is on.
    func screenAppearance(isNightMode: Bool) -> some View {
        preferredColorScheme(ScreenAppearance.colorScheme(isNightMode: isNightMode, theme: NopeThemeState.drawn.theme))
    }

    /// Gives the window the app's appearance (``ScreenAppearance``): dark, or the theme's.
    ///
    /// - Parameter isNightMode: Whether night mode is on.
    func windowAppearance(isNightMode: Bool) -> some View {
        modifier(WindowAppearanceModifier(isNightMode: isNightMode))
    }
}
