import NopeCore
import SwiftUI

/// Which display of a foldable iPhone the camera screen is shown on, read from the hinge of the
/// screen's own view hierarchy (`View.onHingeChange(isEnabled:_:)`, iOS 27.1), for the front
/// camera beside it (`Lens.Display`; docs/plans/notes-1.1/FL.md).
///
/// Apple's article "Choosing a camera by the direction it faces" says that opening or closing an
/// iPhone Duo moves the app to the other display, and "Preparing your app for iPhone Duo" that a
/// partly folded device shows the app on the inner display, around the fold. So a closed hinge
/// means the outer display, and a partly or fully open one the inner display; no hinge means a
/// device with one display. That this matches the display the app is on is not yet checked on a
/// Duo; the Simulator checks the closed state only (docs/TESTING.md, "iPhone Duo (foldable) on a
/// device").
public enum CameraDisplay {
    /// The display for a hinge's status.
    ///
    /// - Parameter status: The status of the device's hinge, or `nil` when the view hierarchy
    ///   reports no hinge.
    /// - Returns: The outer display when the hinge is closed, the inner one when it is partly or
    ///   fully open, and `nil` without a hinge or for a status this version doesn't know.
    @available(iOS 27.1, *)
    public static func display(forHingeStatus status: DeviceHinge.Status?) -> Lens.Display? {
        switch status {
        case .closed?: return .outer
        case .partiallyOpen?, .fullyOpen?: return .inner
        default: return nil
        }
    }
}

/// Tells the camera which display it is shown on (``CameraDisplay``), with
/// `CameraIntent.setDisplay(_:)`, whenever the hinge reports its state. On the iPhone Duo
/// Simulator (iOS 27.2) it reports as the screen appears, closed
/// (`testOnTheDuoSimulatorTheClosedHingeTakesTheOuterFrontCamera`). Before iOS 27.1, which has
/// no hinge, it does nothing, as on a device with one display. Apply it to the camera screen
/// with `.modifier(CameraDisplayFollower(model:))`.
public struct CameraDisplayFollower: ViewModifier {
    /// The camera model.
    let model: CameraModel

    /// Creates the follower.
    ///
    /// - Parameter model: The camera model.
    public init(model: CameraModel) {
        self.model = model
    }

    /// The content, following the hinge where there is one.
    ///
    /// - Parameter content: The camera screen.
    public func body(content: Content) -> some View {
        if #available(iOS 27.1, *) {
            content.onHingeChange { _, context in
                let display = CameraDisplay.display(forHingeStatus: context.hinge?.status)
                Task { await model.send(.setDisplay(display)) }
            }
        } else {
            content
        }
    }
}
