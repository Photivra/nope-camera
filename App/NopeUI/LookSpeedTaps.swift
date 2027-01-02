#if DEBUG
// Debug-only, for one device check: does by code what a tap on Q, a dial or Settings does, and says when Camera
// Body Look was first drawn. This file belongs to a test build and isn't merged.

import Foundation
import SwiftUI

/// What the speed test of the look "taps" on the camera screen.
public enum LookSpeedTap: String {
    case toggleQuickMenu, openDial, closeDial, openSettings, closeSettings

    static let name = Notification.Name("NopeLookSpeedTap")

    /// Does it, as the button does.
    @MainActor public func send() { NotificationCenter.default.post(name: Self.name, object: rawValue) }
}

/// When the look's body was first drawn in this process, in seconds since the device started.
public enum LookFirstDraw {
    @MainActor public private(set) static var time: Double?

    /// Notes the first draw. Later ones change nothing.
    @MainActor static func note() { if time == nil { time = ProcessInfo.processInfo.systemUptime } }
}

/// Answers ``LookSpeedTap`` where the screen's own buttons act.
struct AnswersLookSpeedTaps: ViewModifier {
    let perform: (LookSpeedTap) -> Void

    func body(content: Content) -> some View {
        content.onReceive(NotificationCenter.default.publisher(for: LookSpeedTap.name)) { note in
            if let tap = (note.object as? String).flatMap(LookSpeedTap.init) { perform(tap) }
        }
    }
}
#endif
