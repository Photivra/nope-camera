import NopeCore
import SwiftUI
import Testing

@testable import NopeUI

/// Which display of a foldable iPhone the camera is shown on, from its hinge
/// (docs/plans/notes-1.1/FL.md): closed is the outer display, partly or fully open the inner one,
/// and no hinge a device with one display.
struct CameraDisplayTests {
    @Test func theHingeSaysWhichDisplay() throws {
        guard #available(iOS 27.1, *) else { return }
        #expect(CameraDisplay.display(forHingeStatus: .closed) == .outer)
        #expect(CameraDisplay.display(forHingeStatus: .partiallyOpen) == .inner)
        #expect(CameraDisplay.display(forHingeStatus: .fullyOpen) == .inner)
        #expect(CameraDisplay.display(forHingeStatus: nil) == nil)
    }
}
