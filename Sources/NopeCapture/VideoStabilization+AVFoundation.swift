import AVFoundation
import NopeCore

extension VideoStabilization {
    /// Converts an AVFoundation mode, such as a connection's `activeVideoStabilizationMode`.
    ///
    /// - Parameter mode: The AVFoundation mode.
    /// - Returns: `nil` for a mode the app never asks for and has no name for, a later iOS's included.
    init?(_ mode: AVCaptureVideoStabilizationMode) {
        guard let level = Self.allCases.first(where: { $0.captureMode == mode }) else { return nil }
        self = level
    }

    /// The AVFoundation mode for `AVCaptureConnection.preferredVideoStabilizationMode`.
    var captureMode: AVCaptureVideoStabilizationMode {
        switch self {
        case .off: .off
        case .standard: .standard
        case .cinematic: .cinematic
        case .cinematicExtended: .cinematicExtended
        case .cinematicExtendedEnhanced: .cinematicExtendedEnhanced
        }
    }

    /// What to say of a recording made through several connections: the strongest level any of them
    /// reports, so that a file is never said to be processed less than it may be.
    ///
    /// - Parameter modes: Each connection's `activeVideoStabilizationMode`.
    /// - Returns: The level, or `nil` when there is no connection or one reports a mode without a name here.
    static func reported(_ modes: [AVCaptureVideoStabilizationMode]) -> VideoStabilization? {
        let levels = modes.compactMap(VideoStabilization.init)
        return levels.count == modes.count ? levels.max() : nil
    }
}
