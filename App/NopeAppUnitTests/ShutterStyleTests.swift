import SwiftUI
import Testing

@testable import NopeUI

/// The shutter's colors: the text color while a photo can be taken, the disabled color while it
/// can't (issue #142; release-1.1.md, 18.1).
struct ShutterStyleTests {
    /// Enabled, the ring is the text color in every state.
    @Test(arguments: [false, true], [false, true])
    func anEnabledRingIsTheTextColor(isNightMode: Bool, increaseContrast: Bool) {
        #expect(
            ShutterStyle.ringColor(isEnabled: true, isNightMode: isNightMode, increaseContrast: increaseContrast)
                == NopeColor.label)
    }

    /// Disabled, the ring takes the disabled color for the same state.
    @Test(arguments: [false, true], [false, true])
    func aDisabledRingIsTheDisabledColor(isNightMode: Bool, increaseContrast: Bool) {
        #expect(
            ShutterStyle.ringColor(isEnabled: false, isNightMode: isNightMode, increaseContrast: increaseContrast)
                == NopeColor.disabledLabel(isNightMode: isNightMode, increaseContrast: increaseContrast))
    }

    /// The small shutter of a recording has the shutter's fill, and the ring's color while disabled.
    @Test func theSmallDiscHasTheShuttersColors() {
        #expect(SmallShutterStyle.discColor(isEnabled: true, ring: .red) == NopeColor.selectedFill)
        #expect(SmallShutterStyle.discColor(isEnabled: false, ring: .red) == .red)
    }
}
