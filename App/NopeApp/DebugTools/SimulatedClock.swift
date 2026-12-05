#if DEBUG
// Debug-only: a fixed time for Night Mode's indicator (issue #176), so the UI tests can read a
// known label and a screenshot that doesn't change with the minute. Compiled only in the Debug
// configuration; it changes what the indicator shows, never whether it is shown.

import Foundation
import NopeUI
import SwiftUI

/// Reads `-NopeSimulatedClock <HH:mm>` from the launch arguments and gives the camera screen that
/// time of today, in the device's time zone, in place of the clock (``nightStatusDate``).
enum SimulatedClock {
    /// The launch argument: `-NopeSimulatedClock`.
    static let argument = "-NopeSimulatedClock"

    /// Today at the launch argument's hour and minute, or `nil` without a valid one.
    static var date: Date? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: argument), index + 1 < arguments.count else { return nil }
        let parts = arguments[index + 1].split(separator: ":").compactMap { Int($0) }
        guard parts.count == 2, (0..<24).contains(parts[0]), (0..<60).contains(parts[1]) else { return nil }
        return Calendar.current.date(bySettingHour: parts[0], minute: parts[1], second: 0, of: .now)
    }

    /// Sets the fixed time for the screens below, when the launch arguments give one.
    struct Override: ViewModifier {
        /// The screens, with the fixed time.
        ///
        /// - Parameter content: The screens.
        func body(content: Content) -> some View {
            content.environment(\.nightStatusDate, SimulatedClock.date)
        }
    }
}
#endif
