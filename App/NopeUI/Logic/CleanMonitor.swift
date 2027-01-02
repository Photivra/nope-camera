import Foundation
import NopeCore

// Clean Picture on Monitor, the switch on the Video page, and what a connected monitor shows while
// it is on. App logic under the coverage gate (App/NopeUI/Logic/).

/// When a connected monitor shows the camera's picture alone, and how the picture looks.
///
/// The monitor shows what the video holds, never what only the device's own screen adds: no controls,
/// no histogram, zebras, focus peaking, false color or frame guides, and never Night Mode's red
/// picture. A LUT that is recorded into the video is shown, because the file holds it. Log video is
/// shown as recorded, or through Normal Contrast LUT while that switch is on, as on the camera's own
/// screen, so the two pictures a crew looks at agree.
public enum CleanMonitorRule {
    /// The first major version of iOS and iPadOS on which the app shows the picture: 27, where an
    /// app registers its picture for a connected display (UIKit, "Presenting content on a connected
    /// display": `UISceneAccessory`, iOS 27). The app does not use the automatic scene of earlier
    /// versions, which it has no device to check on.
    public static let firstSystemVersion = 27

    /// Whether this system can show the picture, so Settings offers the switch.
    ///
    /// - Parameter systemMajorVersion: The system's major version. Defaults to the running system's.
    /// - Returns: `true` from ``firstSystemVersion`` on.
    public static func isOffered(
        systemMajorVersion: Int = ProcessInfo.processInfo.operatingSystemVersion.majorVersion
    ) -> Bool {
        systemMajorVersion >= firstSystemVersion
    }

    /// What a connected monitor shows.
    public enum Look: Equatable, Sendable {
        /// The device's own screen, mirrored by the system: the app shows nothing of its own.
        case mirrored
        /// The picture as it is recorded, with no table. `isLog` says that the frames hold a Log
        /// signal, which is then shown as it is, flat, with no color conversion.
        case asRecorded(isLog: Bool)
        /// The picture through the LUT that is recorded into the video.
        case recordedLUT(ColorLookupTable)
        /// Log video through the app's Normal Contrast table for its log format.
        case normalContrast(VideoFormat.LogCurve)
    }

    /// What a connected monitor shows.
    ///
    /// - Parameters:
    ///   - isOn: The person's Clean Picture on Monitor (`VideoSettings.showsCleanMonitorPicture`).
    ///   - isInVideo: Whether the camera is in Video (`VideoModel.isOn`). In Photo the system
    ///     mirrors the device's screen, as with the switch off.
    ///   - recordsLog: Whether the camera is configured to record a Log format.
    ///   - style: The LUT the camera applies to what it records (`CameraModel.appliedPictureStyle`),
    ///     or `nil`.
    ///   - preview: How the camera's screen shows Log video (``LogPreview``), or `nil` for as
    ///     recorded.
    /// - Returns: The look.
    public static func look(
        isOn: Bool, isInVideo: Bool, recordsLog: Bool, style: PictureStyle?, preview: LogPreview?
    ) -> Look {
        guard isOn, isInVideo else { return .mirrored }
        if let preview { return .normalContrast(preview.curve) }
        if let table = style?.table { return .recordedLUT(table) }
        return .asRecorded(isLog: recordsLog)
    }
}
