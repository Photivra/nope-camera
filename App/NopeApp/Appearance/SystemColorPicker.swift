import NopeCore
import NopeUI
import UIKit

/// Opens UIKit's color picker for the Appearance sheet's Custom Colors rows, so that a tap
/// anywhere on a row opens it (docs/design/release-1.2.md, 9.2; issue #298). `NopeUI` can't
/// import UIKit, so the app passes ``presenter`` through the environment
/// (`EnvironmentValues.colorPickerPresenter`).
///
/// The picker has no opacity, starts on the stored color, and is titled with the row's name.
/// Each color the person picks is applied while the picker is open, as SwiftUI's `ColorPicker`
/// did: it is read in extended sRGB and clamped to 8-bit sRGB
/// (`NopeRGB.init(clampingRed:green:blue:)`), so a Display P3 pick outside sRGB is stored as the
/// nearest sRGB color.
@MainActor
final class SystemColorPicker: NSObject, UIColorPickerViewControllerDelegate {
    /// The one picker coordinator: one picker is open at a time.
    static let shared = SystemColorPicker()

    /// The presenter the app passes to `NopeUI`.
    static let presenter = ColorPickerPresenter { title, current, onPick in
        shared.present(title: title, current: current, onPick: onPick)
    }

    /// Called with each color picked in the open picker.
    private var onPick: (@MainActor @Sendable (NopeRGB) -> Void)?

    /// Opens the picker over the top-most presented screen of the active window, the Appearance
    /// sheet. Does nothing when there is no window to present from.
    ///
    /// - Parameters:
    ///   - title: The picker's title, the row's name.
    ///   - current: The color the picker starts on.
    ///   - onPick: Called with each color the person picks.
    func present(title: String, current: NopeRGB, onPick: @escaping @MainActor @Sendable (NopeRGB) -> Void) {
        guard let host = Self.topViewController() else { return }
        self.onPick = onPick
        let picker = UIColorPickerViewController()
        picker.supportsAlpha = false
        let components = current.components
        picker.selectedColor = UIColor(red: components.red, green: components.green, blue: components.blue, alpha: 1)
        picker.title = title
        picker.delegate = self
        // As SwiftUI's `ColorPicker` showed it: a half-height sheet that can grow, in the
        // Appearance sheet's light or dark appearance.
        picker.overrideUserInterfaceStyle = host.traitCollection.userInterfaceStyle
        if let sheet = picker.sheetPresentationController {
            sheet.detents = [.medium(), .large()]
            sheet.prefersGrabberVisible = true
        }
        // Where the system shows the picker as a popover, it points at the middle of the sheet.
        if let popover = picker.popoverPresentationController {
            popover.sourceView = host.view
            popover.sourceRect = CGRect(x: host.view.bounds.midX, y: host.view.bounds.midY, width: 0, height: 0)
        }
        host.present(picker, animated: true)
    }

    /// Applies each picked color while the picker is open.
    func colorPickerViewController(
        _ viewController: UIColorPickerViewController, didSelect color: UIColor, continuously: Bool
    ) {
        var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0, alpha: CGFloat = 0
        guard color.getRed(&red, green: &green, blue: &blue, alpha: &alpha) else { return }
        onPick?(NopeRGB(clampingRed: Double(red), green: Double(green), blue: Double(blue)))
    }

    /// Forgets the callback once the picker closes.
    func colorPickerViewControllerDidFinish(_ viewController: UIColorPickerViewController) {
        onPick = nil
    }

    /// The top-most presented view controller of the foreground window scene's key window.
    private static func topViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let scene = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
        var top = scene?.keyWindow?.rootViewController
        while let presented = top?.presentedViewController, !presented.isBeingDismissed {
            top = presented
        }
        return top
    }
}
