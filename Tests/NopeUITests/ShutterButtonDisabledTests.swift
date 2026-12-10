import Testing

@testable import NopeUI

/// The shutter stays enabled while its reported touch is down (issue 29b of the 1.1 device
/// findings): a burst that ends by itself (a failure, the 50-photo limit, full storage) used to
/// disable the shutter under the finger, SwiftUI then reported the press as ended, and lifting the
/// finger ran the button's tap action, one extra photo that also replaced the failure message.
struct ShutterButtonDisabledTests {
    @Test(arguments: [false, true], [false, true])
    func theShutterIsDisabledOnlyWhenNotEnabledAndNoTouchIsDown(isEnabled: Bool, touchIsDown: Bool) {
        #expect(ShutterButton.isDisabled(isEnabled: isEnabled, touchIsDown: touchIsDown) == (!isEnabled && !touchIsDown))
    }
}
