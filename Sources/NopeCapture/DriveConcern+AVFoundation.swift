import AVFoundation
import NopeCore

extension DriveConcern {
    /// Converts one of the system's reasons for not recommending a drive
    /// (https://developer.apple.com/documentation/avfoundation/avexternalstoragedevice/reasonnotrecommendedforcaptureuse).
    /// A reason added in a later iOS has no case, so it becomes `nil`: the interface then says only
    /// that the drive isn't recommended.
    ///
    /// Requires iOS 27, where the system first names its reasons.
    ///
    /// - Parameter reason: An element of `AVExternalStorageDevice.reasonsNotRecommendedForCaptureUse`.
    @available(iOS 27.0, *)
    init?(_ reason: AVExternalStorageDevice.ReasonNotRecommendedForCaptureUse) {
        switch reason {
        case .encrypted: self = .encrypted
        case .unsupportedFileSystem: self = .unsupportedFormat
        case .slowWritingSpeed: self = .slow
        case .unknownWritingSpeed: self = .speedUnknown
        default: return nil
        }
    }
}
