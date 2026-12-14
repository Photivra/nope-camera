#if DEBUG
// Debug-only: Shutter Sound in the UI tests (issue #128). The Simulator has no shutter sound, so
// the tests read what each simulated photo asked for, and can simulate a device where the system
// always plays the sound. Compiled only in the Debug configuration.

import Foundation
import NopeCore
import SwiftUI

/// The Shutter Sound launch arguments.
///
/// - `-NopeSimulatedShutterSoundRequired` simulates a device where the system requires the
///   sound (`DeviceCapabilities.allowsSilentCapture` is `false`): Settings › Camera and the
///   Accessibility page then have no Shutter Sound row, and the Honesty entry says why (issue
///   #233). It simulates hardware; it turns nothing on or off.
/// - `-NopeSimulatedSilenceLog` shows, at the top of the camera screen, each simulated photo
///   request's `CaptureRequest.silent` in order ("silent: yes, no"), for the `allow` scenario,
///   so a test can see that the setting reaches the capture.
///
/// A UI test's settings store starts empty (`SimulatedCameraLaunch.settingsStore()`), which is
/// how a fresh install and a store written by 1.0.0 both read Shutter Sound: on, the default
/// (issue #233). A stored choice is given in the arguments domain, `-NopeSettings.shutterSound NO`
/// or `YES`, which `NopeSettings` reads as it reads a stored value.
enum SimulatedShutterSound {
    /// The launch argument for a device where the system always plays the sound.
    static let requiredArgument = "-NopeSimulatedShutterSoundRequired"

    /// The launch argument that shows the requests' silence.
    static let logArgument = "-NopeSimulatedSilenceLog"

    /// Whether the system is simulated to require the sound.
    static var isRequired: Bool {
        ProcessInfo.processInfo.arguments.contains(requiredArgument)
    }

    /// The `allow` scenario's request log.
    static let requestLog = SimulatedRequestLog()

    /// The log's text: "silent:" and each request's answer, oldest first.
    ///
    /// - Parameter silences: Each request's `CaptureRequest.silent`.
    /// - Returns: For example "silent: yes, no".
    static func text(_ silences: [Bool]) -> String {
        "silent: " + silences.map { $0 ? "yes" : "no" }.joined(separator: ", ")
    }

    /// The log, read again whenever the capture status changes, with the identifier
    /// `SimulatedSilenceLog`; nothing without ``logArgument``.
    struct LogView: View {
        /// The camera, whose status changes after each photo.
        let model: CameraModel

        /// The text last read.
        @State private var text = SimulatedShutterSound.text([])

        var body: some View {
            if ProcessInfo.processInfo.arguments.contains(SimulatedShutterSound.logArgument) {
                Text(verbatim: text)
                    .padding(4)
                    .background(.background)
                    .accessibilityIdentifier("SimulatedSilenceLog")
                    .onChange(of: model.captureStatus, initial: true) {
                        text = SimulatedShutterSound.text(SimulatedShutterSound.requestLog.silentRequests)
                    }
            }
        }
    }
}
#endif
