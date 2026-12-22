import Foundation
import NopeCore

/// Opens the system's color picker for one of the Appearance sheet's custom colors, so that a tap
/// anywhere on a Custom Colors row opens it (docs/design/release-1.2.md, 9.2; issue #298).
///
/// SwiftUI's `ColorPicker` opens the picker only from its color well, not from its label, and
/// `NopeUI` imports no UIKit (AGENTS.md, "Architecture: interface separate from logic"). The app
/// target, which may, passes one of these through the environment
/// (`EnvironmentValues.colorPickerPresenter`); with none, the sheet keeps SwiftUI's `ColorPicker`.
///
/// Call it like a function with the row's name, the stored color and what to do with a pick.
public struct ColorPickerPresenter: Sendable {
    /// Opens the picker.
    private let handler: @MainActor @Sendable (String, NopeRGB, @escaping @MainActor @Sendable (NopeRGB) -> Void) -> Void

    /// Creates a presenter.
    ///
    /// - Parameter handler: Opens the picker, on the main actor, with the picker's title (the
    ///   row's name), the color it starts on, and the function to call with each color the
    ///   person picks while it is open, clamped to 8-bit sRGB.
    public init(
        _ handler: @escaping @MainActor @Sendable (
            _ title: String, _ current: NopeRGB, _ onPick: @escaping @MainActor @Sendable (NopeRGB) -> Void
        ) -> Void
    ) {
        self.handler = handler
    }

    /// Opens the picker.
    ///
    /// - Parameters:
    ///   - title: The picker's title: the row's name, "Background" or "Text and Buttons".
    ///   - current: The color the picker starts on.
    ///   - onPick: Called with each color the person picks while the picker is open.
    @MainActor public func callAsFunction(
        title: String, current: NopeRGB, onPick: @escaping @MainActor @Sendable (NopeRGB) -> Void
    ) {
        handler(title, current, onPick)
    }
}
