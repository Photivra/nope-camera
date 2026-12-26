import Foundation

/// Which processed copy, if any, is saved as one photo with the RAW (Paired with RAW, issues #50
/// and #362).
///
/// Stability: stable since 1.2.
///
/// A Photos asset holds one main resource and one alternate (`PHAssetResourceType.photo` and
/// `.alternatePhoto`), so a RAW can be paired with only one processed copy; any other file is
/// saved as its own asset. The choice changes nothing about how each file is developed, what
/// metadata it carries, or how it is signed. ``SaveSettings/rawPairing`` holds it.
public enum RAWPairing: String, CaseIterable, Codable, Hashable, Sendable {
    /// No copy is paired: every file is its own photo. The default.
    case separate
    /// The HEIF is paired with the RAW; a JPEG is its own photo.
    case heif
    /// The JPEG is paired with the RAW; a HEIF is its own photo.
    case jpeg

    /// The format of the paired copy, or `nil` when every file is its own photo.
    public var format: PhotoFormat? {
        switch self {
        case .separate: nil
        case .heif: .heif
        case .jpeg: .jpeg
        }
    }
}
