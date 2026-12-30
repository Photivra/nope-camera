import Foundation

// Low Light Noise Reduction, the switch on the Video page. App logic under the coverage gate
// (App/NopeUI/Logic/).

/// Where Settings offers Low Light Noise Reduction.
///
/// The camera's noise reduction for video in low light is the person's choice, off by default
/// (the maintainer's decision of 2026-12-29): it changes the picture, so it is processing.
public enum LowLightNoiseReductionRule {
    /// The first major version of iOS and iPadOS on which an app can turn it on and off: 27
    /// (`AVCaptureConnection.isLowLightVideoNoiseReductionEnabled` and
    /// `automaticallyEnablesLowLightVideoNoiseReduction`, iOS 27.0). Earlier versions have no such
    /// switch, so the row would change nothing there.
    public static let firstSystemVersion = 27

    /// Whether this system has the switch, so Settings offers the row.
    ///
    /// - Parameter systemMajorVersion: The system's major version. Defaults to the running system's.
    /// - Returns: `true` from ``firstSystemVersion`` on.
    public static func isOffered(
        systemMajorVersion: Int = ProcessInfo.processInfo.operatingSystemVersion.majorVersion
    ) -> Bool {
        systemMajorVersion >= firstSystemVersion
    }
}
