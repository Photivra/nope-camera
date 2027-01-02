import Foundation
import NopeCore

/// The IPTC digital source type a signed file's `c2pa.created` action carries: how the picture was
/// made (decision 211, question 9, decided by the maintainer on 2026-12-19).
///
/// The package chooses it from what the capture did, never from an app's wish:
/// ``computationalCapture`` for a file the device's camera processed from a capture that asked for
/// a quality prioritization of balanced or quality, at which the camera may merge several frames
/// (`PhotoFile.mayMergeFrames`); ``digitalCapture`` for every single-frame capture: every DNG, the
/// HEIF and JPEG copies developed from it, and every processed photo asked for at speed. A photo
/// in a format the app added (`AddedPhotoFormat`) follows what the app says of the format
/// (`AddedPhotoFormat.mayMergeFrames`), and so do the copies developed from it.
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
    /// - Parameter file: The file. Of the package's own formats, only a file the device's camera
    ///   processed can be ``computationalCapture``: `PhotoFile.mayMergeFrames` is never `true` for
    ///   a DNG or a developed copy. A file of a format the app added, and a copy developed from
    ///   it, is ``computationalCapture`` when the format says the camera may merge frames
    ///   (`PhotoFile.holdsMergedFrames`).
    init(_ file: PhotoFile) {
        self = file.holdsMergedFrames ? .computationalCapture : .digitalCapture
    }

    /// The source type of a recording (docs/plans/1.3.0.md, 3.5).
    ///
    /// ProRes RAW and ProRes RAW HQ hold each frame as the sensor read it. In every other format the device's camera
    /// reduces noise and develops each frame.
    ///
    /// **Assumption:** that noise reduction uses neighbouring frames, which makes a frame a merge of
    /// several; device check VS1 and Apple's documentation settle it, and this follows what is true.
    ///
    /// - Parameter format: What was recorded.
    init(_ format: VideoFormat) {
        self = format.isRAW ? .digitalCapture : .computationalCapture
    }

    /// The term's identifier, as the IPTC vocabulary states it.
    var uri: String {
        switch self {
        case .digitalCapture: "http://cv.iptc.org/newscodes/digitalsourcetype/digitalCapture"
        case .computationalCapture: "http://cv.iptc.org/newscodes/digitalsourcetype/computationalCapture"
        }
    }
}
