import AVFoundation
import NopeCore

extension CaptureQuality {
    /// The AVFoundation prioritization for the photo output's `maxPhotoQualityPrioritization` and
    /// each photo's `photoQualityPrioritization` (decision 211, item A1).
    var photoQualityPrioritization: AVCapturePhotoOutput.QualityPrioritization {
        switch self {
        case .speed: .speed
        case .balanced: .balanced
        case .quality: .quality
        }
    }
}
