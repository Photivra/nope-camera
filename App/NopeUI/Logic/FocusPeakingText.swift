import Foundation
import NopeCore

// The words of focus peaking's color and strength, and which color its marks are drawn in. The marks
// are drawn by `FocusPeakingOverlay`; which edges they mark is decided by the package
// (`FocusPeakingMap`). App logic under the coverage gate (App/NopeUI/Logic/).

/// The words of Peaking Color and Peaking Strength.
enum FocusPeakingText {
    /// "Peaking Color": the color row's name.
    static var colorTitle: LocalizedStringResource {
        LocalizedStringResource("Peaking Color", bundle: .atURL(Bundle.module.bundleURL), comment: "Settings row under Focus Peaking: the color the sharpest edges are marked in. Choices: Magenta, Red, Green, Blue, White.")
    }

    /// "Peaking Strength": the strength row's name.
    static var strengthTitle: LocalizedStringResource {
        LocalizedStringResource("Peaking Strength", bundle: .atURL(Bundle.module.bundleURL), comment: "Settings row under Focus Peaking: how readily an edge is marked as sharp. Choices: Low, Medium, High.")
    }

    /// A color's name.
    ///
    /// - Parameter color: The color.
    static func name(of color: FocusPeakingColor) -> String {
        switch color {
        case .magenta:
            String(localized: "Peaking Color: Magenta", defaultValue: "Magenta", bundle: .module, comment: "Peaking Color choice, the default: focus peaking marks edges in magenta.")
        case .red:
            String(localized: "Peaking Color: Red", defaultValue: "Red", bundle: .module, comment: "Peaking Color choice: focus peaking marks edges in red.")
        case .green:
            String(localized: "Peaking Color: Green", defaultValue: "Green", bundle: .module, comment: "Peaking Color choice: focus peaking marks edges in green.")
        case .blue:
            String(localized: "Peaking Color: Blue", defaultValue: "Blue", bundle: .module, comment: "Peaking Color choice: focus peaking marks edges in blue.")
        case .white:
            String(localized: "Peaking Color: White", defaultValue: "White", bundle: .module, comment: "Peaking Color choice: focus peaking marks edges in white.")
        }
    }

    /// A strength's name.
    ///
    /// - Parameter strength: The strength.
    static func name(of strength: FocusPeakingStrength) -> String {
        switch strength {
        case .low:
            String(localized: "Peaking Strength: Low", defaultValue: "Low", bundle: .module, comment: "Peaking Strength choice: focus peaking marks only the sharpest edges.")
        case .medium:
            String(localized: "Peaking Strength: Medium", defaultValue: "Medium", bundle: .module, comment: "Peaking Strength choice, the default: between Low and High.")
        case .high:
            String(localized: "Peaking Strength: High", defaultValue: "High", bundle: .module, comment: "Peaking Strength choice: focus peaking marks softer edges too, so more of them.")
        }
    }

    /// The note under Peaking Color: in Night Mode everything on the screen is red, so the color
    /// chosen shows only outside it.
    ///
    /// - Parameter isNightMode: Whether Night Mode is on.
    /// - Returns: The note, or `nil` outside Night Mode.
    static func colorNote(isNightMode: Bool) -> String? {
        guard isNightMode else { return nil }
        return String(localized: "In Night Mode, the marks are always red.", bundle: .module, comment: "Note under the Peaking Color row, shown only while Night Mode is on: the whole screen is red then, so the color chosen for focus peaking has no effect. Night Mode is the name of a setting.")
    }

    /// What Peaking Strength does.
    static var strengthNote: String {
        String(localized: "Low marks only the sharpest edges. High marks more.", bundle: .module, comment: "Explains the Peaking Strength row. Low and High are two of its choices.")
    }

    /// The color to draw the marks in. In Night Mode everything drawn is multiplied by pure red
    /// (`NightModeStyle`), which would leave green or blue marks almost black, so they are drawn in
    /// magenta, which has full red.
    ///
    /// - Parameters:
    ///   - color: The person's color.
    ///   - isNightMode: Whether Night Mode is on.
    static func drawn(_ color: FocusPeakingColor, isNightMode: Bool) -> FocusPeakingColor {
        isNightMode ? .magenta : color
    }
}
