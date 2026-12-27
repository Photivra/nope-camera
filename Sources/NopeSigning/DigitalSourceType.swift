import Foundation
import NopeCore

/// The IPTC digital source type a signed file's `c2pa.created` action carries: how the picture was
/// made (decision 211, question 9, decided by the maintainer on 2026-12-19).
///
/// The package chooses it from what the capture did, never from an app's wish:
/// ``computationalCapture`` for a file the device's camera processed from a capture that asked for
/// a quality prioritization of balanced or quality, at which the camera may merge several frames
/// (`PhotoFile.mayMergeFrames`); ``digitalCapture`` for every single-frame capture: every DNG, the
/// HEIF and JPEG copies developed from it, and every processed photo asked for at speed.
///
/// The terms are from the IPTC Digital Source Type NewsCodes vocabulary (CC BY 4.0, IPTC). Its
/// `computationalCapture` covers media whose several frames of a real-life source were merged into
/// one, including the HDR processing of smartphone camera apps
/// (<https://cv.iptc.org/newscodes/digitalsourcetype/computationalCapture>); its `digitalCapture`
/// covers media "captured from a real-life source using a digital camera or digital recording
/// device" (<https://cv.iptc.org/newscodes/digitalsourcetype/digitalCapture>). Both pages state the
/// identifiers in the `http` form written here.
enum DigitalSourceType: Equatable, Sendable, CaseIterable {
    /// A single frame captured from real life by a digital camera.
    case digitalCapture

    /// Several frames captured from real life and merged into one by the camera.
    case computationalCapture

    /// The source type of a file on its way to be signed.
    ///
    /// - Parameter file: The file. Only a file the device's camera processed can be
    ///   ``computationalCapture``: `PhotoFile.mayMergeFrames` is never `true` for a DNG or a
    ///   developed copy.
    init(_ file: PhotoFile) {
        self = file.mayMergeFrames ? .computationalCapture : .digitalCapture
    }

    /// The term's identifier, as the IPTC vocabulary states it.
    var uri: String {
        switch self {
        case .digitalCapture: "http://cv.iptc.org/newscodes/digitalsourcetype/digitalCapture"
        case .computationalCapture: "http://cv.iptc.org/newscodes/digitalsourcetype/computationalCapture"
        }
    }
}
